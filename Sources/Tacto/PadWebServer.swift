import Foundation
import Network
import CommonCrypto

// MARK: - Dual-Port Local HTTP/1.1 + RFC 6455 WebSocket Server (Bonjour + 6-Digit PIN Auth + Ping Keep-Alive)

public final class PadWebServer {
    public static let shared = PadWebServer()

    private var listener: NWListener?
    private var secondaryListener: NWListener?
    private var pingTimer: DispatchSourceTimer?
    private var pendingTelemetryWork: DispatchWorkItem?
    private let serverQueue = DispatchQueue(label: "app.tacto.server", qos: .userInteractive)
    private var wsClients: [UUID: WebSocketSession] = [:]
    private let clientsLock = NSLock()
    private var failedPinAttempts: [String: (count: Int, lockedUntil: TimeInterval)] = [:]
    private let pinAttemptLock = NSLock()

    private init() {
        AppStateStore.shared.onConfigChanged = { [weak self] in
            self?.broadcastBootstrap()
        }
        AppStateStore.shared.onLiveStateChanged = { [weak self] state in
            self?.broadcastState(state)
        }
    }

    public func start(port: UInt16? = nil) {
        stop()
        let desiredPort = port ?? AppStateStore.shared.config.serverPort
        let chosenPort = Self.findAvailableTCPPort(startingAt: desiredPort)
        DispatchQueue.main.async {
            AppStateStore.shared.activePort = chosenPort
        }
        guard let nwPort = NWEndpoint.Port(rawValue: chosenPort) else { return }

        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true

        do {
            let newListener = try NWListener(using: params, on: nwPort)
            newListener.service = NWListener.Service(name: "Tacto", type: "_http._tcp")

            newListener.stateUpdateHandler = { state in
                DispatchQueue.main.async {
                    switch state {
                    case .ready:
                        AppStateStore.shared.serverRunning = true
                    case .failed, .cancelled:
                        AppStateStore.shared.serverRunning = false
                    default:
                        break
                    }
                }
            }

            newListener.newConnectionHandler = { [weak self] conn in
                self?.handleNewConnection(conn)
            }

            newListener.start(queue: serverQueue)
            self.listener = newListener

            // Also listen on companion port 7342 when primary is 7341 (and free) so tablets paired on either port reconnect instantaneously!
            if port == nil && chosenPort == 7341 && !Self.isTCPPortActivelyListening(7342),
               let compPort = NWEndpoint.Port(rawValue: 7342) {
                let compParams = NWParameters.tcp
                compParams.allowLocalEndpointReuse = true
                if let comp = try? NWListener(using: compParams, on: compPort) {
                    comp.newConnectionHandler = { [weak self] conn in
                        self?.handleNewConnection(conn)
                    }
                    comp.stateUpdateHandler = { state in
                        DispatchQueue.main.async {
                            if case .ready = state {
                                AppStateStore.shared.companionPortActive = true
                            }
                        }
                    }
                    comp.start(queue: serverQueue)
                    self.secondaryListener = comp
                }
            }

            startPingKeepAliveTimer()
        } catch {
            DispatchQueue.main.async {
                AppStateStore.shared.serverRunning = false
                AppStateStore.shared.lastActionLog = "Server error: \(error.localizedDescription)"
            }
        }
    }

    public func stop() {
        pingTimer?.cancel()
        pingTimer = nil
        listener?.cancel()
        listener = nil
        secondaryListener?.cancel()
        secondaryListener = nil
        clientsLock.lock()
        let all = Array(wsClients.values)
        wsClients.removeAll()
        clientsLock.unlock()
        for c in all { c.connection.cancel() }
        DispatchQueue.main.async {
            AppStateStore.shared.serverRunning = false
            AppStateStore.shared.companionPortActive = false
            AppStateStore.shared.activeWebSocketCount = 0
        }
    }

    private func startPingKeepAliveTimer() {
        pingTimer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: serverQueue)
        timer.schedule(deadline: .now() + 15, repeating: 15)
        timer.setEventHandler { [weak self] in
            guard let self = self else { return }
            let pingFrame = Self.encodeWebSocketFrame(opcode: 0x9, payload: Data("tacto".utf8))
            self.clientsLock.lock()
            let sessions = Array(self.wsClients.values)
            self.clientsLock.unlock()
            for session in sessions {
                session.connection.send(content: pingFrame, completion: .contentProcessed { [weak self] err in
                    if err != nil {
                        self?.removeWebSocketSession(id: session.id)
                    }
                })
            }
        }
        timer.resume()
        self.pingTimer = timer
    }

    // MARK: - Broadcast to Connected Tablets

    public func broadcastBootstrap() {
        let store = AppStateStore.shared
        let cfg = store.config
        let baseSt = store.liveState
        let buildId = store.serverBuildId

        serverQueue.async { [weak self] in
            guard let self = self else { return }
            self.clientsLock.lock()
            let sessions = Array(self.wsClients.values)
            self.clientsLock.unlock()
            guard !sessions.isEmpty else { return }

            // Serialize JSON once per LAN/WAN class instead of re-encoding per connected client
            func buildBootstrapFrame(isLAN: Bool) -> Data? {
                var st = baseSt
                st.serverBuildId = buildId
                st.clientOnLocalLAN = isLAN
                let payload = BootstrapPayload(authorized: true, config: cfg, state: st)
                guard let data = try? JSONEncoder().encode(WSEnvelope(type: "bootstrap", bootstrap: payload, state: nil)),
                      let json = String(data: data, encoding: .utf8) else { return nil }
                return Self.encodeWebSocketTextFrame(json)
            }
            var lanFrame: Data? = nil
            var wanFrame: Data? = nil

            for session in sessions {
                let frame: Data?
                if session.isLocalLAN {
                    if lanFrame == nil { lanFrame = buildBootstrapFrame(isLAN: true) }
                    frame = lanFrame
                } else {
                    if wanFrame == nil { wanFrame = buildBootstrapFrame(isLAN: false) }
                    frame = wanFrame
                }
                guard let frame = frame else { continue }
                session.connection.send(content: frame, completion: .contentProcessed { [weak self] err in
                    if err != nil {
                        self?.removeWebSocketSession(id: session.id)
                    }
                })
            }
        }
    }

    public func broadcastState(_ state: LiveSystemState) {
        let buildId = AppStateStore.shared.serverBuildId
        serverQueue.async { [weak self] in
            guard let self = self else { return }
            self.clientsLock.lock()
            let sessions = Array(self.wsClients.values)
            self.clientsLock.unlock()
            guard !sessions.isEmpty else { return }

            func buildStateFrame(isLAN: Bool) -> Data? {
                var st = state
                if st.serverBuildId.isEmpty { st.serverBuildId = buildId }
                st.clientOnLocalLAN = isLAN
                guard let data = try? JSONEncoder().encode(WSEnvelope(type: "state", bootstrap: nil, state: st)),
                      let json = String(data: data, encoding: .utf8) else { return nil }
                return Self.encodeWebSocketTextFrame(json)
            }
            var lanFrame: Data? = nil
            var wanFrame: Data? = nil

            for session in sessions {
                let frame: Data?
                if session.isLocalLAN {
                    if lanFrame == nil { lanFrame = buildStateFrame(isLAN: true) }
                    frame = lanFrame
                } else {
                    if wanFrame == nil { wanFrame = buildStateFrame(isLAN: false) }
                    frame = wanFrame
                }
                guard let frame = frame else { continue }
                session.connection.send(content: frame, completion: .contentProcessed { [weak self] err in
                    if err != nil {
                        self?.removeWebSocketSession(id: session.id)
                    }
                })
            }
        }
    }

    private func addWebSocketSession(_ session: WebSocketSession) {
        clientsLock.lock()
        wsClients[session.id] = session
        let count = wsClients.count
        clientsLock.unlock()
        DispatchQueue.main.async {
            AppStateStore.shared.activeWebSocketCount = count
            AppStateStore.shared.wakeTelemetryImmediately()
        }
    }

    private func removeWebSocketSession(id: UUID) {
        clientsLock.lock()
        let removed = wsClients.removeValue(forKey: id)
        let count = wsClients.count
        clientsLock.unlock()
        removed?.connection.cancel()
        DispatchQueue.main.async {
            AppStateStore.shared.activeWebSocketCount = count
        }
    }

    // MARK: - Connection Lifecycle

    private func handleNewConnection(_ connection: NWConnection) {
        let remoteAddr = Self.describeEndpoint(connection.endpoint)
        let netClass = Self.classifyRemoteAddress(remoteAddr)
        // Drop any public WAN IP immediately at TCP accept level!
        guard netClass != .publicUntrusted else {
            connection.cancel()
            return
        }
        var scope: NetworkSecurityScope = .lanAndTailscale
        DispatchQueue.main.sync {
            scope = AppStateStore.shared.config.effectiveNetworkScope
        }
        if !Self.isAddressClassAllowed(netClass, under: scope) {
            connection.cancel()
            return
        }
        connection.start(queue: serverQueue)
        readHTTPRequest(on: connection, accumulated: Data())
    }

    private func readHTTPRequest(on connection: NWConnection, accumulated: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] chunk, _, isComplete, error in
            guard let self = self else { return }
            if error != nil {
                connection.cancel()
                return
            }
            var buffer = accumulated
            if let chunk = chunk {
                buffer.append(chunk)
            }

            let separator = Data([13, 10, 13, 10]) // \r\n\r\n
            if let sepRange = buffer.range(of: separator) {
                let headerData = buffer.subdata(in: 0..<sepRange.lowerBound)
                let bodyStart = sepRange.upperBound
                let headerStr = String(data: headerData, encoding: .utf8) ?? ""
                let parsedHeader = Self.parseHTTPHead(headerStr)
                let expectedLen = Int(parsedHeader.headers["content-length"] ?? "0") ?? 0
                let currentBodyLen = buffer.count - bodyStart

                if currentBodyLen < expectedLen && !isComplete {
                    self.readHTTPRequest(on: connection, accumulated: buffer)
                    return
                }

                let bodyData = buffer.subdata(in: bodyStart..<min(buffer.count, bodyStart + expectedLen))
                let leftover = buffer.count > (bodyStart + expectedLen)
                    ? buffer.subdata(in: (bodyStart + expectedLen)..<buffer.count)
                    : Data()

                self.routeHTTPRequest(
                    connection: connection,
                    method: parsedHeader.method,
                    rawTarget: parsedHeader.target,
                    headers: parsedHeader.headers,
                    body: bodyData,
                    leftover: leftover
                )
            } else if isComplete || buffer.count > 45_000_000 {
                connection.cancel()
            } else {
                self.readHTTPRequest(on: connection, accumulated: buffer)
            }
        }
    }

    // MARK: - HTTP & WebSocket Router

    private func routeHTTPRequest(
        connection: NWConnection,
        method: String,
        rawTarget: String,
        headers: [String: String],
        body: Data,
        leftover: Data
    ) {
        let (path, query) = Self.splitPathAndQuery(rawTarget)
        let remoteAddr = Self.describeEndpoint(connection.endpoint)
        let netClass = Self.classifyRemoteAddress(remoteAddr)
        let isLocalLANClient = (netClass == .loopback || netClass == .privateLAN)
        let forcePinForRemote = (netClass == .tailscale)

        // Anti-DNS-Rebinding: validate Host header
        if !Self.isAllowedHostHeader(headers["host"]) {
            sendHTTPResponse(connection: connection, status: "403 Forbidden", contentType: "text/plain", body: Data("Invalid Host Header".utf8))
            return
        }

        // Anti-CSRF / Anti-CSWSH: validate Origin header on state-changing POSTs and WebSocket upgrade
        let isWebSocketUpgrade = (path == "/ws" && headers["upgrade"]?.lowercased().contains("websocket") == true)
        if (method == "POST" || isWebSocketUpgrade) && !Self.isAllowedOriginHeader(origin: headers["origin"], host: headers["host"]) {
            sendHTTPResponse(connection: connection, status: "403 Forbidden", contentType: "text/plain", body: Data("Cross-Origin Request Blocked".utf8))
            return
        }

        // Check WebSocket Upgrade
        if path == "/ws",
           headers["upgrade"]?.lowercased().contains("websocket") == true,
           let wsKey = headers["sec-websocket-key"] {
            let token = query["token"]
            var authorized = false
            var initialFrame: Data? = nil
            DispatchQueue.main.sync {
                let store = AppStateStore.shared
                authorized = store.isTokenAuthorized(token, forceRequirePin: forcePinForRemote)
                if authorized {
                    store.noteClientActivity()
                    var st = store.liveState
                    st.serverBuildId = store.serverBuildId
                    st.clientOnLocalLAN = isLocalLANClient
                    let payload = BootstrapPayload(authorized: true, config: store.config, state: st)
                    if let data = try? JSONEncoder().encode(WSEnvelope(type: "bootstrap", bootstrap: payload, state: nil)),
                       let json = String(data: data, encoding: .utf8) {
                        initialFrame = Self.encodeWebSocketTextFrame(json)
                    }
                }
            }
            guard authorized else {
                sendHTTPResponse(connection: connection, status: "401 Unauthorized", contentType: "application/json", body: Data("{\"authorized\":false}".utf8))
                return
            }

            let accept = Self.computeWebSocketAccept(key: wsKey)
            let handshake = "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: \(accept)\r\n\r\n"
            connection.send(content: Data(handshake.utf8), completion: .contentProcessed { [weak self] err in
                guard let self = self, err == nil else {
                    connection.cancel()
                    return
                }
                let session = WebSocketSession(id: UUID(), connection: connection, isLocalLAN: isLocalLANClient)
                self.addWebSocketSession(session)

                if let frame = initialFrame {
                    connection.send(content: frame, completion: .contentProcessed { _ in })
                }

                self.readWebSocketFrames(session: session, buffer: leftover)
            })
            return
        }

        // Standard HTTP Endpoints
        if method == "OPTIONS" {
            sendHTTPResponse(connection: connection, status: "204 No Content", contentType: "text/plain", body: Data())
            return
        }

        switch (method, path) {
        case ("GET", "/"), ("GET", "/index.html"):
            sendHTTPResponse(
                connection: connection,
                status: "200 OK",
                contentType: "text/html; charset=utf-8",
                body: WebClientHTML.indexHTMLData
            )

        case ("GET", "/modular"):
            sendHTTPResponse(
                connection: connection,
                status: "200 OK",
                contentType: "text/html; charset=utf-8",
                body: WebClientHTML.modularIndexHTMLData
            )

        case ("GET", "/themes.css"):
            sendHTTPResponse(
                connection: connection,
                status: "200 OK",
                contentType: "text/css; charset=utf-8",
                body: WebClientHTML.themesCSSData
            )

        case ("GET", "/pad.js"):
            sendHTTPResponse(
                connection: connection,
                status: "200 OK",
                contentType: "application/javascript; charset=utf-8",
                body: WebClientHTML.padJSData
            )

        case ("GET", "/manifest.json"):
            let manifest = """
            {
              "name": "Tacto",
              "short_name": "Tacto",
              "display": "standalone",
              "orientation": "any",
              "background_color": "#0A0A0A",
              "theme_color": "#0A80FF",
              "start_url": "/",
              "icons": [
                { "src": "/icon-512.png", "sizes": "512x512", "type": "image/png" }
              ]
            }
            """
            sendHTTPResponse(connection: connection, status: "200 OK", contentType: "application/manifest+json", body: Data(manifest.utf8))

        case ("GET", "/apple-touch-icon.png"), ("GET", "/icon-512.png"), ("GET", "/favicon.png"):
            let candidates: [URL?] = [
                Bundle.main.url(forResource: "tacto-icon", withExtension: "png"),
                URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Assets/tacto-icon.png")
            ]
            if let validURL = candidates.compactMap({ $0 }).first(where: { FileManager.default.fileExists(atPath: $0.path) }),
               let pngData = try? Data(contentsOf: validURL) {
                sendHTTPResponse(connection: connection, status: "200 OK", contentType: "image/png", body: pngData)
            } else {
                sendHTTPResponse(connection: connection, status: "404 Not Found", contentType: "text/plain", body: Data())
            }

        case ("POST", "/api/pair"):
            let ua = headers["user-agent"] ?? "Tablet"
            let nowTs = Date().timeIntervalSince1970
            pinAttemptLock.lock()
            let rec = failedPinAttempts[remoteAddr] ?? (0, 0)
            pinAttemptLock.unlock()
            if nowTs < rec.lockedUntil {
                let waitSec = Int(ceil(rec.lockedUntil - nowTs))
                sendJSON(connection: connection, status: "429 Too Many Requests", dict: ["ok": false, "error": "Demasiados intentos. Espera \(waitSec)s"])
                return
            }

            guard let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
                  let pin = json["pin"] as? String else {
                sendJSON(connection: connection, status: "400 Bad Request", dict: ["ok": false, "error": "Missing PIN"])
                return
            }
            let devName = (json["deviceName"] as? String) ?? ""
            var token: String? = nil
            DispatchQueue.main.sync {
                token = AppStateStore.shared.verifyPinAndPair(pin: pin, deviceName: devName, remoteAddr: remoteAddr, userAgent: ua)
            }
            if let token = token {
                pinAttemptLock.lock()
                failedPinAttempts.removeValue(forKey: remoteAddr)
                pinAttemptLock.unlock()
                sendJSON(connection: connection, status: "200 OK", dict: ["ok": true, "token": token])
            } else {
                pinAttemptLock.lock()
                let nextCount = rec.count + 1
                let lockUntil = nextCount >= 5 ? (nowTs + 60.0) : 0
                failedPinAttempts[remoteAddr] = (nextCount >= 5 ? 0 : nextCount, lockUntil)
                pinAttemptLock.unlock()
                sendJSON(connection: connection, status: "403 Forbidden", dict: ["ok": false, "error": "Código PIN incorrecto"])
            }

        case ("GET", "/api/bootstrap"):
            let token = extractToken(headers: headers, query: query)
            var responseData: Data? = nil
            var authorized = false
            DispatchQueue.main.sync {
                let store = AppStateStore.shared
                authorized = store.isTokenAuthorized(token, forceRequirePin: forcePinForRemote)
                if authorized {
                    store.noteClientActivity()
                    var st = store.liveState
                    st.serverBuildId = store.serverBuildId
                    st.clientOnLocalLAN = isLocalLANClient
                    let payload = BootstrapPayload(authorized: true, config: store.config, state: st)
                    responseData = try? JSONEncoder().encode(payload)
                }
            }
            if authorized, let data = responseData {
                sendHTTPResponse(connection: connection, status: "200 OK", contentType: "application/json; charset=utf-8", body: data)
            } else {
                sendJSON(connection: connection, status: "401 Unauthorized", dict: ["authorized": false, "pinRequired": true])
            }

        case ("GET", "/api/state"):
            let token = extractToken(headers: headers, query: query)
            var stateData: Data? = nil
            var authorized = false
            DispatchQueue.main.sync {
                let store = AppStateStore.shared
                authorized = store.isTokenAuthorized(token, forceRequirePin: forcePinForRemote)
                if authorized {
                    store.noteClientActivity()
                    var st = store.liveState
                    st.serverBuildId = store.serverBuildId
                    st.clientOnLocalLAN = isLocalLANClient
                    stateData = try? JSONEncoder().encode(st)
                }
            }
            if authorized, let data = stateData {
                sendHTTPResponse(connection: connection, status: "200 OK", contentType: "application/json; charset=utf-8", body: data)
            } else {
                sendJSON(connection: connection, status: "401 Unauthorized", dict: ["authorized": false])
            }

        case ("POST", "/api/action"):
            let token = extractToken(headers: headers, query: query)
            var authorized = false
            DispatchQueue.main.sync {
                authorized = AppStateStore.shared.isTokenAuthorized(token, forceRequirePin: forcePinForRemote)
                if authorized { AppStateStore.shared.noteClientActivity() }
            }
            guard authorized else {
                sendJSON(connection: connection, status: "401 Unauthorized", dict: ["ok": false, "authorized": false])
                return
            }
            let resultMsg = handleIncomingCommandJSON(body)
            sendJSON(connection: connection, status: "200 OK", dict: ["ok": true, "result": resultMsg])

        case ("GET", "/api/app-icon"):
            let token = extractToken(headers: headers, query: query)
            var authorized = false
            DispatchQueue.main.sync {
                authorized = AppStateStore.shared.isTokenAuthorized(token, forceRequirePin: forcePinForRemote)
            }
            guard authorized else {
                sendHTTPResponse(connection: connection, status: "401 Unauthorized", contentType: "text/plain", body: Data("Unauthorized".utf8))
                return
            }
            let appPath = query["path"] ?? ""
            if let png = MacSystemEngine.shared.appIconPNGData(forPath: appPath) {
                sendHTTPResponse(connection: connection, status: "200 OK", contentType: "image/png", body: png, cacheSeconds: 3600)
            } else {
                sendHTTPResponse(connection: connection, status: "404 Not Found", contentType: "text/plain", body: Data("Not Found".utf8))
            }

        case ("GET", "/api/photo"):
            let token = extractToken(headers: headers, query: query)
            var authorized = false
            var folder = ""
            DispatchQueue.main.sync {
                authorized = AppStateStore.shared.isTokenAuthorized(token, forceRequirePin: forcePinForRemote)
                folder = AppStateStore.shared.config.photoSlideshowFolder
            }
            guard authorized else {
                sendHTTPResponse(connection: connection, status: "401 Unauthorized", contentType: "text/plain", body: Data("Unauthorized".utf8))
                return
            }
            let idx = Int(query["i"] ?? "0") ?? 0
            if let jpg = MacSystemEngine.shared.slideshowPhotoJPEGData(folderPath: folder, index: idx) {
                sendHTTPResponse(connection: connection, status: "200 OK", contentType: "image/jpeg", body: jpg, cacheSeconds: 60)
            } else {
                sendHTTPResponse(connection: connection, status: "404 Not Found", contentType: "text/plain", body: Data("No Photo".utf8))
            }

        case ("GET", "/api/screen"):
            let token = extractToken(headers: headers, query: query)
            var authorized = false
            DispatchQueue.main.sync {
                authorized = AppStateStore.shared.isTokenAuthorized(token, forceRequirePin: forcePinForRemote)
            }
            guard authorized else {
                sendJSON(connection: connection, status: "401 Unauthorized", dict: ["authorized": false])
                return
            }
            let dispIdx = Int(query["d"] ?? "0") ?? 0
            let maxW = CGFloat(Int(query["w"] ?? "1120") ?? 1120)
            let qual = CGFloat(Double(query["q"] ?? "0.64") ?? 0.64)
            DispatchQueue.global(qos: .userInteractive).async { [weak self] in
                guard let self = self else { return }
                if let jpg = MacSystemEngine.shared.captureDisplayJPEGData(displayIndex: dispIdx, maxWidth: maxW, quality: qual) {
                    self.sendHTTPResponse(connection: connection, status: "200 OK", contentType: "image/jpeg", body: jpg, cacheSeconds: 0)
                } else {
                    self.sendHTTPResponse(connection: connection, status: "503 Service Unavailable", contentType: "text/plain", body: Data("Screen Capture Permission Needed".utf8))
                }
            }

        case ("GET", "/api/screen-stream"):
            let token = extractToken(headers: headers, query: query)
            var authorized = false
            DispatchQueue.main.sync {
                authorized = AppStateStore.shared.isTokenAuthorized(token, forceRequirePin: forcePinForRemote)
            }
            guard authorized else {
                sendJSON(connection: connection, status: "401 Unauthorized", dict: ["authorized": false])
                return
            }
            let dispIdx = Int(query["d"] ?? "0") ?? 0
            let maxW = CGFloat(Int(query["w"] ?? (isLocalLANClient ? "1280" : "800")) ?? 1120)
            let qual = CGFloat(Double(query["q"] ?? (isLocalLANClient ? "0.60" : "0.42")) ?? 0.56)
            let fps = max(2, min(18, Int(query["fps"] ?? (isLocalLANClient ? "12" : "5")) ?? 10))
            startMJPEGScreenStream(connection: connection, displayIndex: dispIdx, maxWidth: maxW, quality: qual, fps: fps)

        case ("POST", "/api/upload"):
            let token = extractToken(headers: headers, query: query)
            var authorized = false
            var cfg = AppConfig()
            DispatchQueue.main.sync {
                authorized = AppStateStore.shared.isTokenAuthorized(token)
                cfg = AppStateStore.shared.config
            }
            guard authorized else {
                sendJSON(connection: connection, status: "401 Unauthorized", dict: ["ok": false, "authorized": false])
                return
            }
            guard let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
                  let filename = json["filename"] as? String,
                  var b64 = json["base64"] as? String else {
                sendJSON(connection: connection, status: "400 Bad Request", dict: ["ok": false, "error": "Datos de archivo inválidos"])
                return
            }
            if let comma = b64.firstIndex(of: ",") {
                b64 = String(b64[b64.index(after: comma)...])
            }
            let mode = (json["mode"] as? String) ?? "auto"
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                guard let self = self else { return }
                guard let fileData = Data(base64Encoded: b64, options: .ignoreUnknownCharacters) else {
                    self.sendJSON(connection: connection, status: "400 Bad Request", dict: ["ok": false, "error": "Base64 inválido"])
                    return
                }
                let msg = MacSystemEngine.shared.handleUploadedFile(filename: filename, data: fileData, mode: mode, config: cfg)
                self.scheduleCoalescedTelemetryBroadcast(logMsg: msg)
                self.sendJSON(connection: connection, status: "200 OK", dict: ["ok": true, "message": msg])
            }

        case ("GET", "/api/search"):
            let token = extractToken(headers: headers, query: query)
            var authorized = false
            DispatchQueue.main.sync {
                authorized = AppStateStore.shared.isTokenAuthorized(token)
            }
            guard authorized else {
                sendJSON(connection: connection, status: "401 Unauthorized", dict: ["ok": false])
                return
            }
            let q = query["q"] ?? ""
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let hits = MacSystemEngine.shared.searchSpotlightFiles(query: q)
                self?.sendJSON(connection: connection, status: "200 OK", dict: ["ok": true, "results": hits])
            }

        case ("GET", "/api/grab-finder"):
            let token = extractToken(headers: headers, query: query)
            var authorized = false
            DispatchQueue.main.sync {
                authorized = AppStateStore.shared.isTokenAuthorized(token)
            }
            guard authorized else {
                sendHTTPResponse(connection: connection, status: "401 Unauthorized", contentType: "text/plain", body: Data("No autorizado".utf8))
                return
            }
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                if let picked = MacSystemEngine.shared.selectedFinderFileForDownload() {
                    let cleanName = picked.url.lastPathComponent.replacingOccurrences(of: "\"", with: "")
                    self?.sendHTTPResponse(
                        connection: connection,
                        status: "200 OK",
                        contentType: picked.mime,
                        body: picked.data,
                        extraHeaders: ["Content-Disposition: attachment; filename=\"\(cleanName)\""]
                    )
                } else {
                    self?.sendHTTPResponse(
                        connection: connection,
                        status: "404 Not Found",
                        contentType: "text/plain; charset=utf-8",
                        body: Data("Selecciona primero un archivo (menor de 160 MB) en el Finder de tu Mac.".utf8)
                    )
                }
            }

        case ("GET", "/api/grab-screenshot"):
            let token = extractToken(headers: headers, query: query)
            var authorized = false
            DispatchQueue.main.sync {
                authorized = AppStateStore.shared.isTokenAuthorized(token)
            }
            guard authorized else {
                sendHTTPResponse(connection: connection, status: "401 Unauthorized", contentType: "text/plain", body: Data("No autorizado".utf8))
                return
            }
            let dispIdx = Int(query["d"] ?? "0") ?? 0
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                if let jpg = MacSystemEngine.shared.captureDisplayJPEGData(displayIndex: dispIdx, maxWidth: 1920, quality: 0.88) {
                    let fname = "Captura-Mac-\(Int(Date().timeIntervalSince1970)).jpg"
                    self?.sendHTTPResponse(
                        connection: connection,
                        status: "200 OK",
                        contentType: "image/jpeg",
                        body: jpg,
                        extraHeaders: ["Content-Disposition: attachment; filename=\"\(fname)\""]
                    )
                } else {
                    self?.sendHTTPResponse(connection: connection, status: "503 Service Unavailable", contentType: "text/plain; charset=utf-8", body: Data("Activa el permiso de Grabación de Pantalla en el Mac.".utf8))
                }
            }

        case ("GET", "/api/download-file"):
            let token = extractToken(headers: headers, query: query)
            var authorized = false
            var allowDownloads = true
            DispatchQueue.main.sync {
                authorized = AppStateStore.shared.isTokenAuthorized(token, forceRequirePin: forcePinForRemote)
                allowDownloads = AppStateStore.shared.config.effectiveAllowFileDownloads
            }
            guard authorized else {
                sendHTTPResponse(connection: connection, status: "401 Unauthorized", contentType: "text/plain", body: Data("No autorizado".utf8))
                return
            }
            guard allowDownloads else {
                sendHTTPResponse(connection: connection, status: "403 Forbidden", contentType: "text/plain; charset=utf-8", body: Data("Descargas remotas desactivadas en Seguridad.".utf8))
                return
            }
            let path = query["path"] ?? ""
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                if let file = MacSystemEngine.shared.readDownloadableFile(atPath: path, requireSafePath: true) {
                    let cleanName = file.url.lastPathComponent.replacingOccurrences(of: "\"", with: "")
                    self?.sendHTTPResponse(
                        connection: connection,
                        status: "200 OK",
                        contentType: file.mime,
                        body: file.data,
                        extraHeaders: ["Content-Disposition: attachment; filename=\"\(cleanName)\""]
                    )
                } else {
                    self?.sendHTTPResponse(connection: connection, status: "404 Not Found", contentType: "text/plain; charset=utf-8", body: Data("Archivo no disponible para descarga directa.".utf8))
                }
            }

        default:
            sendHTTPResponse(connection: connection, status: "404 Not Found", contentType: "text/plain", body: Data("Not Found".utf8))
        }
    }

    // MARK: - Unified Command Handler (HTTP POST /api/action & WebSocket)

    @discardableResult
    private func handleIncomingCommandJSON(_ data: Data) -> String {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return "Invalid JSON"
        }
        let kind = (json["kind"] as? String) ?? "button"
        MacSystemEngine.shared.recordPadInteraction()

        // High-frequency 60Hz Trackpad / Scroll fast-paths (zero telemetry overhead!)
        switch kind {
        case "mouseMove":
            let dx = (json["dx"] as? NSNumber)?.doubleValue ?? 0
            let dy = (json["dy"] as? NSNumber)?.doubleValue ?? 0
            let drag = (json["drag"] as? Bool) ?? false
            MacSystemEngine.shared.moveMouseRelative(dx: dx, dy: dy, dragging: drag)
            return "Mouse Move"
        case "mouseDragEnd":
            MacSystemEngine.shared.endMouseDragIfNeeded()
            return "Mouse Drag End"
        case "mouseScroll":
            let dx = Int32(clamping: (json["dx"] as? NSNumber)?.intValue ?? 0)
            let dy = Int32(clamping: (json["dy"] as? NSNumber)?.intValue ?? 0)
            MacSystemEngine.shared.scrollMouse(dx: dx, dy: dy)
            return "Mouse Scroll"
        case "mouseClick":
            let btn = (json["button"] as? String) ?? "left"
            let dbl = (json["double"] as? Bool) ?? false
            MacSystemEngine.shared.clickMouse(button: btn, doubleClick: dbl)
            return "Clic \(btn)"
        case "screenInput":
            let disp = (json["display"] as? NSNumber)?.intValue ?? 0
            let nx = (json["x"] as? NSNumber)?.doubleValue ?? 0.5
            let ny = (json["y"] as? NSNumber)?.doubleValue ?? 0.5
            let act = (json["act"] as? String) ?? "click"
            let sdx = Int32(clamping: (json["dx"] as? NSNumber)?.intValue ?? 0)
            let sdy = Int32(clamping: (json["dy"] as? NSNumber)?.intValue ?? 0)
            MacSystemEngine.shared.handleScreenMirrorInput(
                displayIndex: disp,
                normX: nx,
                normY: ny,
                action: act,
                scrollDX: sdx,
                scrollDY: sdy
            )
            return "Monitor: \(act)"
        default:
            break
        }

        var logMsg = "Ejecutado"

        switch kind {
        case "button":
            if let idStr = json["itemId"] as? String, let uuid = UUID(uuidString: idStr) {
                let isLongPress = (json["longPress"] as? Bool) ?? false
                var matchedAction: PadAction? = nil
                var matchedLabel = ""
                var cfgSnapshot = AppConfig()
                var effectiveAction: PadAction? = nil

                DispatchQueue.main.sync {
                    let store = AppStateStore.shared
                    for pIdx in store.config.pages.indices {
                        if let iIdx = store.config.pages[pIdx].items.firstIndex(where: { $0.id == uuid }) {
                            let item = store.config.pages[pIdx].items[iIdx]
                            if isLongPress, let holdAct = item.holdAction {
                                matchedAction = holdAct
                                let hLbl = item.effectiveHoldLabel
                                matchedLabel = hLbl.isEmpty ? "\(item.label) (Mantener)" : hLbl
                            } else {
                                var act = item.action
                                matchedLabel = item.label
                                if var a = act, a.isToggleButton {
                                    a.toggleStateOn.toggle()
                                    store.config.pages[pIdx].items[iIdx].action = a
                                    act = a
                                }
                                matchedAction = act
                            }
                            break
                        }
                    }
                    cfgSnapshot = store.config
                }

                if let act = matchedAction {
                    if !isLongPress && act.isToggleButton && !act.toggleStateOn {
                        if !act.offShortcutName.isEmpty {
                            var offAct = PadAction(type: .runShortcut)
                            offAct.shortcutName = act.offShortcutName
                            effectiveAction = offAct
                        } else if !act.offKey.isEmpty {
                            var offAct = PadAction(type: .keyboardShortcut)
                            offAct.key = act.offKey
                            offAct.modifiers = act.offModifiers
                            effectiveAction = offAct
                        } else {
                            effectiveAction = act
                        }
                    } else {
                        effectiveAction = act
                    }
                    if let runAct = effectiveAction {
                        let prevToastId = AppStateStore.shared.liveState.latestToastId
                        let res = MacSystemEngine.shared.execute(action: runAct, config: cfgSnapshot)
                        logMsg = "\(matchedLabel): \(res)"
                        // Show minimalist Apple OSD HUD for discrete actions if execute() didn't already show an emitToast HUD
                        if runAct.type != .switchAudioOutput && runAct.type != .runShortcut && AppStateStore.shared.liveState.latestToastId == prevToastId {
                            MacFloatingHUD.shared.show(
                                icon: isLongPress ? "⏱️" : "⚡",
                                title: matchedLabel,
                                subtitle: isLongPress ? "Pulsación larga · \(res)" : res
                            )
                        }
                    }
                }
            }

        case "appVolume":
            let app = (json["app"] as? String) ?? "spotify"
            let pct = (json["value"] as? NSNumber)?.intValue ?? 80
            logMsg = MacSystemEngine.shared.setAppIndependentVolume(app: app, percent: pct)

        case "quickNote":
            let txt = (json["text"] as? String) ?? ""
            let target = (json["target"] as? String) ?? "appleNotes"
            logMsg = MacSystemEngine.shared.saveQuickNoteFromPad(text: txt, target: target)

        case "seekTrack":
            if let frac = (json["fraction"] as? NSNumber)?.doubleValue {
                MacSystemEngine.shared.seekMediaTrack(fraction: frac)
                logMsg = "Posición canción: \(Int(round(frac * 100)))%"
            }

        case "numpad":
            if let key = json["key"] as? String {
                MacSystemEngine.shared.sendNumpadKey(key)
                logMsg = "Numpad: \(key)"
            }

        case "volume":
            if let num = json["value"] as? NSNumber {
                let pct = Int(round(num.doubleValue))
                MacSystemEngine.shared.setOutputVolume(pct)
                logMsg = "Volumen: \(pct)%"
            } else if let str = json["value"] as? String, let d = Double(str) {
                let pct = Int(round(d))
                MacSystemEngine.shared.setOutputVolume(pct)
                logMsg = "Volumen: \(pct)%"
            }

        case "volumeStep":
            let delta = (json["delta"] as? NSNumber)?.intValue ?? 5
            let next = MacSystemEngine.shared.stepOutputVolume(delta: delta)
            logMsg = "Volumen: \(next)%"

        case "muteOutput":
            MacSystemEngine.shared.executeMediaCommand(.muteOutput)
            logMsg = "Silenciar Altavoz"

        case "micVolume":
            if let num = json["value"] as? NSNumber {
                let pct = Int(round(num.doubleValue))
                MacSystemEngine.shared.setInputVolume(pct)
                logMsg = "Micro: \(pct)%"
            } else if let str = json["value"] as? String, let d = Double(str) {
                let pct = Int(round(d))
                MacSystemEngine.shared.setInputVolume(pct)
                logMsg = "Micro: \(pct)%"
            }

        case "muteMic":
            MacSystemEngine.shared.toggleMicrophoneMute()
            logMsg = "Alternar Micro"

        case "media":
            if let raw = json["cmd"] as? String, let cmd = MediaCommand(rawValue: raw) {
                MacSystemEngine.shared.executeMediaCommand(cmd)
                logMsg = "Media: \(cmd.displayName)"
            }

        case "mediaHub":
            let source = (json["source"] as? String) ?? "auto"
            let op = (json["op"] as? String) ?? "playPause"
            let val = (json["value"] as? NSNumber)?.doubleValue ?? 0
            logMsg = MacSystemEngine.shared.executeMediaHubAction(source: source, op: op, value: val)

        case "switchAudio":
            let dev = (json["device"] as? String) ?? ""
            let switched = MacSystemEngine.shared.switchAudioOutputDevice(preferredName: dev)
            logMsg = "Salida Audio → \(switched)"

        case "dialTick":
            let mode = (json["mode"] as? String) ?? "brush"
            let dir = (json["dir"] as? NSNumber)?.intValue ?? 1
            let steps = (json["steps"] as? NSNumber)?.intValue ?? 1
            let targetApp = (json["targetAppPath"] as? String) ?? ""
            let leftKey = (json["leftKey"] as? String) ?? ""
            let leftMods = (json["leftMods"] as? [String]) ?? []
            let rightKey = (json["rightKey"] as? String) ?? ""
            let rightMods = (json["rightMods"] as? [String]) ?? []
            logMsg = MacSystemEngine.shared.executeDialTick(
                mode: mode,
                direction: dir,
                steps: steps,
                targetAppPath: targetApp,
                leftKey: leftKey,
                leftMods: leftMods,
                rightKey: rightKey,
                rightMods: rightMods
            )

        case "typeRemoteText":
            if let txt = json["text"] as? String, !txt.isEmpty {
                MacSystemEngine.shared.typeUnicodeText(txt)
                if (json["submit"] as? Bool) == true {
                    usleep(22_000)
                    MacSystemEngine.shared.sendKeyboardShortcut(key: "return", modifiers: [])
                }
                logMsg = "Texto remoto enviado"
            } else if let special = json["specialKey"] as? String {
                MacSystemEngine.shared.sendKeyboardShortcut(key: special, modifiers: [])
                logMsg = "Tecla: \(special)"
            }

        case "pasteClipboard":
            if let entryId = json["entryId"] as? String {
                let plain = (json["plain"] as? Bool) ?? false
                logMsg = MacSystemEngine.shared.pasteClipboardEntry(id: entryId, plainText: plain)
            }

        case "clearClipboard":
            MacSystemEngine.shared.clearClipboardHistory()
            logMsg = "Portapapeles vaciado"

        case "wakeMac":
            MacSystemEngine.shared.wakeMacDisplay()
            logMsg = "Mac activo"

        case "requestScreenPerm":
            _ = MacSystemEngine.shared.requestScreenCapturePermission()
            logMsg = "Abiertos ajustes de Grabación de Pantalla"

        case "requestAccessibilityPerm":
            MacSystemEngine.shared.openAccessibilitySettings()
            logMsg = "Abiertos ajustes de Accesibilidad"

        case "enableQBitWebUI":
            MacSystemEngine.shared.enableQBittorrentWebUIAutomatically()
            logMsg = "Activando WebUI en qBittorrent (:8080)..."

        case "qbitToggleHash":
            if let hash = json["hash"] as? String, !hash.isEmpty {
                let paused = (json["paused"] as? Bool) ?? false
                var cfg = AppConfig()
                DispatchQueue.main.sync { cfg = AppStateStore.shared.config }
                MacSystemEngine.shared.qbitToggleSingleTorrent(hash: hash, currentlyPaused: paused, config: cfg)
                logMsg = paused ? "qBit: Torrent reanudado" : "qBit: Torrent pausado"
            }

        case "qbitAddMagnet":
            if let mag = json["magnet"] as? String, !mag.isEmpty {
                var cfg = AppConfig()
                DispatchQueue.main.sync { cfg = AppStateStore.shared.config }
                MacSystemEngine.shared.qbitAddMagnet(mag, config: cfg)
                logMsg = "qBit: Magnet añadido"
            }

        case "qbitAction":
            if let raw = json["cmd"] as? String, let cmd = QBitCommand(rawValue: raw) {
                var cfg = AppConfig()
                DispatchQueue.main.sync { cfg = AppStateStore.shared.config }
                logMsg = MacSystemEngine.shared.executeQBitCommand(cmd, config: cfg)
            }

        case "plexAction":
            if let raw = json["cmd"] as? String, let cmd = PlexCommand(rawValue: raw) {
                var cfg = AppConfig()
                DispatchQueue.main.sync { cfg = AppStateStore.shared.config }
                logMsg = MacSystemEngine.shared.executePlexCommand(cmd, config: cfg)
            }

        case "monitorBrightness":
            if let num = json["value"] as? NSNumber {
                let pct = Int(round(num.doubleValue))
                MacSystemEngine.shared.setMonitorSoftwareBrightness(pct)
                logMsg = "Brillo monitores: \(pct)%"
            }

        case "toggleMonitor2Blackout":
            MacSystemEngine.shared.toggleSecondMonitorBlackout()
            logMsg = "Alternado oscurecimiento 2º monitor"

        case "setSleepTimer":
            if let mins = (json["minutes"] as? NSNumber)?.intValue {
                MacSystemEngine.shared.setCinemaSleepTimer(minutes: mins)
                logMsg = mins > 0 ? "Sleep Timer: \(mins) min" : "Sleep Timer desactivado"
            } else {
                let m = MacSystemEngine.shared.cycleCinemaSleepTimer()
                logMsg = m > 0 ? "Sleep Timer: \(m) min" : "Sleep Timer desactivado"
            }

        case "ejectDisk":
            if let path = json["path"] as? String, !path.isEmpty {
                logMsg = MacSystemEngine.shared.ejectDiskVolume(path: path)
            }

        case "openRemoteFile":
            if let path = json["path"] as? String, !path.isEmpty {
                let inPC = (json["photocraft"] as? Bool) ?? false
                logMsg = MacSystemEngine.shared.openRemoteFileOnMac(path: path, inPhotoCraft: inPC)
            }

        case "obsOp":
            let op = (json["op"] as? String) ?? ""
            let scene = (json["scene"] as? String) ?? ""
            let itemId = (json["itemId"] as? NSNumber)?.intValue ?? 0
            let enabled = (json["enabled"] as? Bool) ?? true
            let sourceName = (json["sourceName"] as? String) ?? ""
            var cfg = AppConfig()
            DispatchQueue.main.sync { cfg = AppStateStore.shared.config }
            logMsg = OBSWebSocketEngine.shared.executeWidgetOp(
                op: op,
                scene: scene,
                itemId: itemId,
                enabled: enabled,
                sourceName: sourceName,
                config: cfg
            )

        case "haOp":
            let entityId = (json["entityId"] as? String) ?? ""
            let op = (json["op"] as? String) ?? "toggle"
            let bri = (json["brightnessPct"] as? NSNumber)?.intValue
            var cfg = AppConfig()
            DispatchQueue.main.sync { cfg = AppStateStore.shared.config }
            logMsg = HomeAssistantEngine.shared.executeEntityService(
                entityId: entityId,
                op: op,
                brightnessPct: bri,
                config: cfg
            )

        case "agendaOp":
            let op = (json["op"] as? String) ?? ""
            switch op {
            case "requestCalPerm":
                MacAgendaEngine.shared.requestCalendarPermissionExplicitly()
                logMsg = "Calendario: solicitando permiso en macOS"
            case "requestRemPerm":
                MacAgendaEngine.shared.requestRemindersPermissionExplicitly()
                logMsg = "Recordatorios: solicitando permiso en macOS"
            case "completeReminder":
                let remId = (json["id"] as? String) ?? ""
                logMsg = MacAgendaEngine.shared.completeReminder(id: remId)
            case "addReminder":
                let title = (json["title"] as? String) ?? ""
                logMsg = MacAgendaEngine.shared.addQuickReminder(title: title)
            case "openCalendarApp":
                MacSystemEngine.shared.launchOrFocusApplication(pathOrName: "/System/Applications/Calendar.app")
                logMsg = "Abierto Calendario"
            case "openRemindersApp":
                MacSystemEngine.shared.launchOrFocusApplication(pathOrName: "/System/Applications/Reminders.app")
                logMsg = "Abierto Recordatorios"
            case "openMeetingURL":
                let urlStr = (json["url"] as? String) ?? ""
                if !urlStr.isEmpty {
                    MacSystemEngine.shared.openURLOrPath(urlStr)
                    logMsg = "Abriendo enlace de reunión"
                }
            default:
                break
            }

        case "runningAppOp":
            let path = (json["path"] as? String) ?? ""
            let bid = (json["bundleId"] as? String) ?? ""
            let op = (json["op"] as? String) ?? "focus"
            logMsg = MacSystemEngine.shared.controlRunningApp(path: path, bundleId: bid, op: op)

        case "midiOp":
            let op = (json["op"] as? String) ?? "cc"
            let ch = (json["channel"] as? NSNumber)?.intValue ?? 1
            let num = (json["number"] as? NSNumber)?.intValue ?? 1
            let val = (json["value"] as? NSNumber)?.intValue ?? 100
            if op == "note" {
                MacMIDIEngine.shared.sendNoteTrigger(channel: ch, note: num, velocity: val)
                logMsg = "MIDI Nota \(num) (Ch \(ch))"
            } else {
                MacMIDIEngine.shared.sendControlChange(channel: ch, cc: num, value: val)
                return "MIDI CC \(num)=\(val)" // Fast-path without redundant full telemetry poll on 30Hz fader drag
            }

        case "pinnedButton":
            let slotIdx = (json["slot"] as? NSNumber)?.intValue ?? 0
            let isLongPress = (json["longPress"] as? Bool) ?? false
            var matchedAction: PadAction? = nil
            var matchedLabel = ""
            var cfgSnapshot = AppConfig()
            DispatchQueue.main.sync {
                let store = AppStateStore.shared
                let pinned = store.config.effectivePinnedItems
                if pinned.indices.contains(slotIdx) {
                    let item = pinned[slotIdx]
                    if isLongPress, let hold = item.holdAction {
                        matchedAction = hold
                        matchedLabel = item.effectiveHoldLabel.isEmpty ? "\(item.label) (Mantener)" : item.effectiveHoldLabel
                    } else {
                        matchedAction = item.action
                        matchedLabel = item.label
                    }
                }
                cfgSnapshot = store.config
            }
            if let act = matchedAction {
                let res = MacSystemEngine.shared.execute(action: act, config: cfgSnapshot)
                logMsg = "📌 \(matchedLabel): \(res)"
            }

        case "setMirrorQuality":
            let qMode = (json["mode"] as? String) ?? "auto"
            DispatchQueue.main.sync {
                AppStateStore.shared.config.effectiveMirrorQualityMode = qMode
            }
            logMsg = "Calidad Monitor: \(qMode.uppercased())"

        default:
            break
        }

        // Coalesced telemetry refresh: use longer settle window (0.28s) on continuous 30Hz faders so drags never trigger heavy polling mid-slide
        let isContinuousFader = (kind == "volume" || kind == "micVolume" || kind == "monitorBrightness" || kind == "appVolume" || kind == "seekTrack")
        scheduleCoalescedTelemetryBroadcast(logMsg: logMsg, delay: isContinuousFader ? 0.28 : 0.07)
        return logMsg
    }

    private func scheduleCoalescedTelemetryBroadcast(logMsg: String, delay: TimeInterval = 0.07) {
        serverQueue.async { [weak self] in
            guard let self = self else { return }
            self.pendingTelemetryWork?.cancel()
            let work = DispatchWorkItem {
                var cfg = AppConfig()
                var buildId = ""
                DispatchQueue.main.sync {
                    AppStateStore.shared.lastActionLog = logMsg
                    cfg = AppStateStore.shared.config
                    buildId = AppStateStore.shared.serverBuildId
                }
                var snap = MacSystemEngine.shared.collectLiveState(config: cfg)
                snap.serverBuildId = buildId
                DispatchQueue.main.async {
                    AppStateStore.shared.liveState = snap
                    AppStateStore.shared.onLiveStateChanged?(snap)
                }
            }
            self.pendingTelemetryWork = work
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + delay, execute: work)
        }
    }

    // MARK: - RFC 6455 WebSocket Frame Reader & Encoder

    private func readWebSocketFrames(session: WebSocketSession, buffer: Data) {
        var working = buffer
        while let parsed = Self.decodeNextWebSocketFrame(from: working) {
            working = parsed.remaining
            switch parsed.opcode {
            case 0x1: // Text frame
                handleIncomingCommandJSON(parsed.payload)
            case 0x8: // Close
                removeWebSocketSession(id: session.id)
                return
            case 0x9: // Ping -> Pong
                let pong = Self.encodeWebSocketFrame(opcode: 0xA, payload: parsed.payload)
                session.connection.send(content: pong, completion: .contentProcessed { _ in })
            default:
                break
            }
        }

        // CRITICAL: minimumIncompleteLength MUST be 1 so trailing 1-byte TCP chunks never stall the WebSocket reader!
        session.connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] chunk, _, isComplete, err in
            guard let self = self else { return }
            if err != nil || (isComplete && (chunk == nil || chunk!.isEmpty)) {
                self.removeWebSocketSession(id: session.id)
                return
            }
            var next = working
            if let chunk = chunk { next.append(chunk) }
            self.readWebSocketFrames(session: session, buffer: next)
        }
    }

    private static func decodeNextWebSocketFrame(from buffer: Data) -> (opcode: UInt8, payload: Data, remaining: Data)? {
        let bytes = [UInt8](buffer)
        guard bytes.count >= 2 else { return nil }
        let opcode = bytes[0] & 0x0F
        let masked = (bytes[1] & 0x80) != 0
        var payloadLen = Int(bytes[1] & 0x7F)
        var offset = 2

        if payloadLen == 126 {
            guard bytes.count >= 4 else { return nil }
            payloadLen = (Int(bytes[2]) << 8) | Int(bytes[3])
            offset = 4
        } else if payloadLen == 127 {
            guard bytes.count >= 10 else { return nil }
            var len64: UInt64 = 0
            for i in 2..<10 { len64 = (len64 << 8) | UInt64(bytes[i]) }
            if len64 > 1_048_576 { return nil }
            payloadLen = Int(len64)
            offset = 10
        }

        var maskKey: [UInt8] = [0, 0, 0, 0]
        if masked {
            guard bytes.count >= offset + 4 else { return nil }
            maskKey = Array(bytes[offset..<(offset + 4)])
            offset += 4
        }

        guard bytes.count >= offset + payloadLen else { return nil }
        var payload = Array(bytes[offset..<(offset + payloadLen)])
        if masked {
            for i in 0..<payload.count {
                payload[i] ^= maskKey[i % 4]
            }
        }

        let remaining = Data(bytes[(offset + payloadLen)..<bytes.count])
        return (opcode, Data(payload), remaining)
    }

    private static func encodeWebSocketTextFrame(_ text: String) -> Data {
        return encodeWebSocketFrame(opcode: 0x1, payload: Data(text.utf8))
    }

    private static func encodeWebSocketFrame(opcode: UInt8, payload: Data) -> Data {
        var frame = Data()
        frame.append(0x80 | opcode)
        let len = payload.count
        if len < 126 {
            frame.append(UInt8(len))
        } else if len <= 65535 {
            frame.append(126)
            frame.append(UInt8((len >> 8) & 0xFF))
            frame.append(UInt8(len & 0xFF))
        } else {
            frame.append(127)
            let len64 = UInt64(len)
            for shift in stride(from: 56, through: 0, by: -8) {
                frame.append(UInt8((len64 >> shift) & 0xFF))
            }
        }
        frame.append(payload)
        return frame
    }

    private static func computeWebSocketAccept(key: String) -> String {
        let combined = key.trimmingCharacters(in: .whitespacesAndNewlines) + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
        let bytes = Array(combined.utf8)
        var digest = [UInt8](repeating: 0, count: Int(CC_SHA1_DIGEST_LENGTH))
        CC_SHA1(bytes, CC_LONG(bytes.count), &digest)
        return Data(digest).base64EncodedString()
    }

    // MARK: - Continuous Multipart MJPEG Live Screen Stream (/api/screen-stream)

    private func startMJPEGScreenStream(
        connection: NWConnection,
        displayIndex: Int,
        maxWidth: CGFloat,
        quality: CGFloat,
        fps: Int
    ) {
        let head = [
            "HTTP/1.1 200 OK",
            "Content-Type: multipart/x-mixed-replace; boundary=tactoframe",
            "Cache-Control: no-store, no-cache, must-revalidate",
            "Pragma: no-cache",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")

        let interval = 1.0 / Double(max(2, min(18, fps)))

        connection.send(content: Data(head.utf8), completion: .contentProcessed { [weak self] err in
            guard let self = self, err == nil else {
                connection.cancel()
                return
            }
            self.sendNextMJPEGFrame(
                connection: connection,
                displayIndex: displayIndex,
                maxWidth: maxWidth,
                quality: quality,
                interval: interval
            )
        })
    }

    private func sendNextMJPEGFrame(
        connection: NWConnection,
        displayIndex: Int,
        maxWidth: CGFloat,
        quality: CGFloat,
        interval: TimeInterval
    ) {
        DispatchQueue.global(qos: .userInteractive).async { [weak self] in
            guard let self = self else { return }
            let t0 = Date().timeIntervalSince1970
            guard let jpg = MacSystemEngine.shared.captureDisplayJPEGData(displayIndex: displayIndex, maxWidth: maxWidth, quality: quality) else {
                connection.cancel()
                return
            }
            var chunk = Data("--tactoframe\r\nContent-Type: image/jpeg\r\nContent-Length: \(jpg.count)\r\n\r\n".utf8)
            chunk.append(jpg)
            chunk.append(Data("\r\n".utf8))

            connection.send(content: chunk, completion: .contentProcessed { [weak self] err in
                guard let self = self, err == nil else {
                    connection.cancel()
                    return
                }
                let elapsed = Date().timeIntervalSince1970 - t0
                let waitSec = max(0.02, interval - elapsed)
                DispatchQueue.global(qos: .userInteractive).asyncAfter(deadline: .now() + waitSec) {
                    self.sendNextMJPEGFrame(
                        connection: connection,
                        displayIndex: displayIndex,
                        maxWidth: maxWidth,
                        quality: quality,
                        interval: interval
                    )
                }
            })
        }
    }

    // MARK: - HTTP Helpers

    private func extractToken(headers: [String: String], query: [String: String]) -> String? {
        if let auth = headers["authorization"], auth.lowercased().hasPrefix("bearer ") {
            return String(auth.dropFirst(7)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let qToken = query["token"], !qToken.isEmpty {
            return qToken
        }
        return headers["x-pad-token"]
    }

    private func sendJSON(connection: NWConnection, status: String, dict: [String: Any]) {
        let data = (try? JSONSerialization.data(withJSONObject: dict)) ?? Data("{}".utf8)
        sendHTTPResponse(connection: connection, status: status, contentType: "application/json; charset=utf-8", body: data)
    }

    private func sendHTTPResponse(
        connection: NWConnection,
        status: String,
        contentType: String,
        body: Data,
        cacheSeconds: Int = 0,
        extraHeaders: [String] = []
    ) {
        let cacheHeader = cacheSeconds > 0 ? "private, max-age=\(cacheSeconds)" : "no-store, no-cache, must-revalidate"
        var headerLines = [
            "HTTP/1.1 \(status)",
            "Content-Type: \(contentType)",
            "Content-Length: \(body.count)",
            "Cache-Control: \(cacheHeader)",
            "X-Frame-Options: DENY",
            "X-Content-Type-Options: nosniff",
            "Referrer-Policy: no-referrer",
            "Content-Security-Policy: default-src 'self' 'unsafe-inline' https://fonts.googleapis.com https://fonts.gstatic.com data: blob:; img-src 'self' https: http: data: blob:; connect-src 'self' ws: wss:",
            "Connection: close"
        ]
        headerLines.append(contentsOf: extraHeaders)
        headerLines.append("")
        headerLines.append("")
        let head = headerLines.joined(separator: "\r\n")

        var packet = Data(head.utf8)
        packet.append(body)
        connection.send(content: packet, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    private static func parseHTTPHead(_ raw: String) -> (method: String, target: String, headers: [String: String]) {
        let lines = raw.components(separatedBy: "\r\n")
        guard let first = lines.first else { return ("GET", "/", [:]) }
        let reqParts = first.split(separator: " ", maxSplits: 2).map(String.init)
        let method = reqParts.count > 0 ? reqParts[0].uppercased() : "GET"
        let target = reqParts.count > 1 ? reqParts[1] : "/"
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            if let colon = line.firstIndex(of: ":") {
                let k = line[..<colon].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                let v = line[line.index(after: colon)...].trimmingCharacters(in: .whitespacesAndNewlines)
                headers[k] = v
            }
        }
        return (method, target, headers)
    }

    private static func splitPathAndQuery(_ rawTarget: String) -> (String, [String: String]) {
        guard let qIdx = rawTarget.firstIndex(of: "?") else {
            return (rawTarget, [:])
        }
        let path = String(rawTarget[..<qIdx])
        let qStr = String(rawTarget[rawTarget.index(after: qIdx)...])
        var params: [String: String] = [:]
        for pair in qStr.split(separator: "&") {
            let kv = pair.split(separator: "=", maxSplits: 1).map(String.init)
            if kv.count == 2 {
                params[kv[0].removingPercentEncoding ?? kv[0]] = kv[1].removingPercentEncoding ?? kv[1]
            } else if kv.count == 1 {
                params[kv[0]] = ""
            }
        }
        return (path, params)
    }

    private static func describeEndpoint(_ endpoint: NWEndpoint) -> String {
        switch endpoint {
        case .hostPort(let host, _):
            return "\(host)"
        default:
            return "Local Network"
        }
    }

    /// True active-listener check (ignores dead TIME_WAIT sockets after restarting Tacto, only detects live LISTEN processes)
    private static func isTCPPortActivelyListening(_ port: UInt16) -> Bool {
        // Test IPv4 127.0.0.1
        let fd4 = socket(AF_INET, SOCK_STREAM, 0)
        if fd4 >= 0 {
            defer { close(fd4) }
            var addr4 = sockaddr_in()
            addr4.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr4.sin_family = sa_family_t(AF_INET)
            addr4.sin_port = port.bigEndian
            addr4.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
            let rc = withUnsafePointer(to: &addr4) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.connect(fd4, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            if rc == 0 { return true }
        }

        // Test IPv6 ::1
        let fd6 = socket(AF_INET6, SOCK_STREAM, 0)
        if fd6 >= 0 {
            defer { close(fd6) }
            var addr6 = sockaddr_in6()
            addr6.sin6_len = UInt8(MemoryLayout<sockaddr_in6>.size)
            addr6.sin6_family = sa_family_t(AF_INET6)
            addr6.sin6_port = port.bigEndian
            inet_pton(AF_INET6, "::1", &addr6.sin6_addr)
            let rc = withUnsafePointer(to: &addr6) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.connect(fd6, $0, socklen_t(MemoryLayout<sockaddr_in6>.size))
                }
            }
            if rc == 0 { return true }
        }
        return false
    }

    private static func findAvailableTCPPort(startingAt basePort: UInt16) -> UInt16 {
        for offset in UInt16(0)..<UInt16(20) {
            let candidate = basePort &+ offset
            if !isTCPPortActivelyListening(candidate) {
                return candidate
            }
        }
        return basePort
    }

    // MARK: - Network Firewall, Anti-DNS-Rebinding & Anti-CSRF Validators

    private enum RemoteAddressClass {
        case loopback
        case privateLAN
        case tailscale
        case publicUntrusted
    }

    private static func classifyRemoteAddress(_ rawEndpointHost: String) -> RemoteAddressClass {
        var host = rawEndpointHost.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let pct = host.firstIndex(of: "%") {
            host = String(host[..<pct])
        }
        if host.hasPrefix("[") && host.hasSuffix("]") {
            host = String(host.dropFirst().dropLast())
        }
        if host.hasPrefix("::ffff:") {
            host = String(host.dropFirst("::ffff:".count))
        }
        if host == "127.0.0.1" || host == "::1" || host == "localhost" || host.hasPrefix("127.") {
            return .loopback
        }
        // IPv4 classification
        let parts = host.split(separator: ".").compactMap { Int($0) }
        if parts.count == 4 && parts.allSatisfy({ (0...255).contains($0) }) {
            if parts[0] == 127 { return .loopback }
            if parts[0] == 10 { return .privateLAN }
            if parts[0] == 192 && parts[1] == 168 { return .privateLAN }
            if parts[0] == 172 && (16...31).contains(parts[1]) { return .privateLAN }
            if parts[0] == 169 && parts[1] == 254 { return .privateLAN }
            if parts[0] == 100 && (64...127).contains(parts[1]) { return .tailscale }
            return .publicUntrusted
        }
        // IPv6 classification
        if host.contains(":") {
            if host == "::1" { return .loopback }
            if host.hasPrefix("fd7a:115c:a1e0:") { return .tailscale }
            if host.hasPrefix("fe80:") || host.hasPrefix("fc") || host.hasPrefix("fd") {
                return .privateLAN
            }
            return .publicUntrusted
        }
        if host == "local network" { return .privateLAN }
        return .publicUntrusted
    }

    private static func isAddressClassAllowed(_ cls: RemoteAddressClass, under scope: NetworkSecurityScope) -> Bool {
        switch scope {
        case .localhostOnly:
            return cls == .loopback
        case .lanOnly:
            return cls == .loopback || cls == .privateLAN
        case .lanAndTailscale:
            return cls == .loopback || cls == .privateLAN || cls == .tailscale
        }
    }

    private static func extractHostnameOnly(_ rawHostHeader: String) -> String {
        let trimmed = rawHostHeader.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.hasPrefix("[") {
            if let close = trimmed.firstIndex(of: "]") {
                return String(trimmed[trimmed.index(after: trimmed.startIndex)..<close])
            }
        }
        if let colon = trimmed.lastIndex(of: ":"), !trimmed.contains("::") {
            return String(trimmed[..<colon])
        }
        return trimmed
    }

    /// Blocks DNS Rebinding attacks (e.g. evil-attacker.com resolving to 127.0.0.1:7341)
    private static func isAllowedHostHeader(_ rawHost: String?) -> Bool {
        guard let rawHost = rawHost, !rawHost.isEmpty else { return true }
        let h = extractHostnameOnly(rawHost)
        if h == "localhost" || h.hasSuffix(".local") || h.hasSuffix(".ts.net") || h.hasSuffix(".lan") || h.hasSuffix(".home") {
            return true
        }
        // Check IPv4 literal
        let parts = h.split(separator: ".").compactMap { Int($0) }
        if parts.count == 4 && parts.allSatisfy({ (0...255).contains($0) }) {
            return classifyRemoteAddress(h) != .publicUntrusted
        }
        // Check IPv6 literal
        if h.contains(":") {
            return classifyRemoteAddress(h) != .publicUntrusted
        }
        return false
    }

    /// Blocks cross-origin POST / WebSocket hijacking from third-party websites
    private static func isAllowedOriginHeader(origin: String?, host: String?) -> Bool {
        guard let origin = origin, !origin.isEmpty else {
            return true // Native CLI or same-origin GET without Origin
        }
        guard let url = URL(string: origin), let originHost = url.host?.lowercased() else {
            return false
        }
        guard let host = host, !host.isEmpty else { return false }
        let reqHost = extractHostnameOnly(host)
        return originHost == reqHost
    }
}

private struct WebSocketSession {
    let id: UUID
    let connection: NWConnection
    let isLocalLAN: Bool
}

private struct BootstrapPayload: Codable {
    let authorized: Bool
    let config: AppConfig
    let state: LiveSystemState
}

private struct WSEnvelope: Codable {
    let type: String
    let bootstrap: BootstrapPayload?
    let state: LiveSystemState?
}
