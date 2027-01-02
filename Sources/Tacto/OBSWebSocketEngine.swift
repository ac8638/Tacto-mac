import Foundation
import AppKit
import CommonCrypto

// MARK: - Native OBS Studio WebSocket v5 Engine (Port 4455 · SHA-256 Challenge Auth · Scenes, Sources, Stream & Record)

public final class OBSWebSocketEngine {
    public static let shared = OBSWebSocketEngine()

    private let stateLock = NSLock()
    private var wsTask: URLSessionWebSocketTask? = nil
    private var wsSession: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 4.0
        return URLSession(configuration: cfg)
    }()

    private var connectedEndpoint: String = ""
    private var isConnecting: Bool = false
    private var lastConnectAttempt: TimeInterval = 0
    private var lastStatusPoll: TimeInterval = 0
    private var lastPreviewPoll: TimeInterval = 0
    private var reqCounter: Int = 100

    private var isIdentified: Bool = false
    private var authFailed: Bool = false
    private var streaming: Bool = false
    private var streamTimecode: String = ""
    private var recording: Bool = false
    private var recordPaused: Bool = false
    private var recordTimecode: String = ""
    private var virtualCam: Bool = false
    private var currentScene: String = ""
    private var previewDataURL: String = ""
    private var scenes: [String] = []
    private var sources: [OBSSourceItem] = []
    private var cachedOBSInstalled: (val: Bool, ts: TimeInterval) = (false, 0)

    private init() {}

    // MARK: - Auto-Discover Local OBS WebSocket v5 Config on macOS

    public func discoverLocalOBSConfig() -> (enabled: Bool, port: Int, password: String, configExists: Bool) {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let wsCfgPath = "\(home)/Library/Application Support/obs-studio/plugin_config/obs-websocket/config.json"
        if let data = try? Data(contentsOf: URL(fileURLWithPath: wsCfgPath)),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let enabled = (json["server_enabled"] as? Bool) ?? false
            let port = (json["server_port"] as? Int) ?? 4455
            let pass = (json["server_password"] as? String) ?? ""
            return (enabled, port, pass, true)
        }
        return (false, 4455, "", false)
    }

    public func enableOBSWebSocketAutomatically() {
        DispatchQueue.global(qos: .userInitiated).async {
            let home = FileManager.default.homeDirectoryForCurrentUser.path
            let dirPath = "\(home)/Library/Application Support/obs-studio/plugin_config/obs-websocket"
            let cfgPath = "\(dirPath)/config.json"

            // Quit OBS cleanly if running so it doesn't overwrite config.json on exit
            let running = NSWorkspace.shared.runningApplications.filter {
                $0.bundleIdentifier == "com.obsproject.obs-studio" || ($0.localizedName?.lowercased() == "obs")
            }
            let wasRunning = !running.isEmpty
            for app in running { app.terminate() }
            var waited = 0
            while waited < 60 {
                let stillUp = NSWorkspace.shared.runningApplications.contains {
                    $0.bundleIdentifier == "com.obsproject.obs-studio"
                }
                if !stillUp { break }
                usleep(100_000)
                waited += 1
            }

            try? FileManager.default.createDirectory(atPath: dirPath, withIntermediateDirectories: true)
            var dict: [String: Any] = [:]
            if let data = try? Data(contentsOf: URL(fileURLWithPath: cfgPath)),
               let existing = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                dict = existing
            }
            let port = (dict["server_port"] as? Int) ?? 4455
            let pass = (dict["server_password"] as? String) ?? AppStateStore.generateSecureTokenHex(byteCount: 8)
            dict["server_enabled"] = true
            dict["server_port"] = port
            dict["server_password"] = pass
            dict["auth_required"] = !pass.isEmpty
            dict["first_load"] = false

            if let out = try? JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted]) {
                try? out.write(to: URL(fileURLWithPath: cfgPath), options: .atomic)
            }

            DispatchQueue.main.async {
                AppStateStore.shared.config.effectiveOBSEnabled = true
                AppStateStore.shared.config.effectiveOBSPort = port
                AppStateStore.shared.config.effectiveOBSPassword = pass
            }

            if wasRunning || FileManager.default.fileExists(atPath: "/Applications/OBS.app") {
                MacSystemEngine.shared.launchOrFocusApplication(pathOrName: "/Applications/OBS.app")
            }
            MacSystemEngine.shared.emitToast("🎬 OBS WebSocket activado en :\(port)")
        }
    }

    // MARK: - Telemetry Snapshot & Background Maintain

    public func pollAndCollectSnapshot(config: AppConfig) -> (
        installed: Bool, connected: Bool, authFailed: Bool,
        streaming: Bool, streamTime: String,
        recording: Bool, recordPaused: Bool, recordTime: String,
        virtualCam: Bool, currentScene: String, previewDataURL: String,
        scenes: [String], sources: [OBSSourceItem]
    ) {
        let nowInst = Date().timeIntervalSince1970
        if nowInst - cachedOBSInstalled.ts >= 30.0 {
            cachedOBSInstalled = (FileManager.default.fileExists(atPath: "/Applications/OBS.app"), nowInst)
        }
        let installed = cachedOBSInstalled.val
        guard config.effectiveOBSEnabled else {
            disconnect()
            return (installed, false, false, false, "", false, false, "", false, "", "", [], [])
        }

        let obsRunning = NSWorkspace.shared.runningApplications.contains {
            $0.bundleIdentifier == "com.obsproject.obs-studio" || ($0.localizedName?.lowercased() == "obs")
        }
        let isRemoteHost = config.effectiveOBSHost != "127.0.0.1" && config.effectiveOBSHost.lowercased() != "localhost"

        if !obsRunning && !isRemoteHost {
            disconnect()
            return (installed, false, false, false, "", false, false, "", false, "", "", [], [])
        }

        ensureConnectedIfNeeded(config: config)

        let hasVisibleOBSWidget = config.pages.contains { !$0.effectiveIsHidden && $0.items.contains { $0.widget?.type == .obsStudio } }
        let now = Date().timeIntervalSince1970
        stateLock.lock()
        let conn = isIdentified
        let activeScene = currentScene
        let needTimerRefresh = conn && (streaming || recording) && (now - lastStatusPoll >= 1.5)
        let needPeriodicRefresh = conn && (now - lastStatusPoll >= 8.0)
        let needPreviewRefresh = conn && hasVisibleOBSWidget && !activeScene.isEmpty && (now - lastPreviewPoll >= 3.0)
        if needTimerRefresh || needPeriodicRefresh {
            lastStatusPoll = now
        }
        if needPreviewRefresh {
            lastPreviewPoll = now
        }
        let snap = (
            installed, isIdentified, authFailed,
            streaming, streamTimecode,
            recording, recordPaused, recordTimecode,
            virtualCam, currentScene, previewDataURL, scenes, sources
        )
        stateLock.unlock()

        if needTimerRefresh {
            sendOBSRequest(type: "GetStreamStatus")
            sendOBSRequest(type: "GetRecordStatus")
        } else if needPeriodicRefresh {
            refreshAllOBSState()
        }
        if needPreviewRefresh {
            requestScenePreviewScreenshot(sceneName: activeScene)
        }

        return snap
    }

    public func disconnect() {
        stateLock.lock()
        let task = wsTask
        wsTask = nil
        isIdentified = false
        isConnecting = false
        stateLock.unlock()
        task?.cancel(with: .goingAway, reason: nil)
    }

    private func ensureConnectedIfNeeded(config: AppConfig) {
        let now = Date().timeIntervalSince1970
        var port = config.effectiveOBSPort
        var pass = config.effectiveOBSPassword
        if pass.isEmpty && (config.effectiveOBSHost == "127.0.0.1" || config.effectiveOBSHost == "localhost") {
            let disc = discoverLocalOBSConfig()
            if disc.configExists {
                port = disc.port
                pass = disc.password
            }
        }
        let endpoint = "ws://\(config.effectiveOBSHost):\(port)"

        stateLock.lock()
        if (isIdentified || isConnecting) && connectedEndpoint == endpoint {
            stateLock.unlock()
            return
        }
        if now - lastConnectAttempt < 3.5 && connectedEndpoint == endpoint {
            stateLock.unlock()
            return
        }
        lastConnectAttempt = now
        isConnecting = true
        isIdentified = false
        connectedEndpoint = endpoint
        let oldTask = wsTask
        wsTask = nil
        stateLock.unlock()

        oldTask?.cancel()
        guard let url = URL(string: endpoint) else {
            stateLock.lock(); isConnecting = false; stateLock.unlock()
            return
        }

        let task = wsSession.webSocketTask(with: url)
        stateLock.lock()
        wsTask = task
        stateLock.unlock()
        task.resume()
        receiveNextMessage(on: task, password: pass)
    }

    private func receiveNextMessage(on task: URLSessionWebSocketTask, password: String) {
        task.receive { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .failure:
                self.stateLock.lock()
                if self.wsTask === task {
                    self.wsTask = nil
                    self.isIdentified = false
                    self.isConnecting = false
                }
                self.stateLock.unlock()

            case .success(let msg):
                let text: String
                switch msg {
                case .string(let s): text = s
                case .data(let d): text = String(data: d, encoding: .utf8) ?? ""
                @unknown default: text = ""
                }
                if !text.isEmpty {
                    self.handleOBSFrame(text, on: task, password: password)
                }
                self.receiveNextMessage(on: task, password: password)
            }
        }
    }

    private func handleOBSFrame(_ text: String, on task: URLSessionWebSocketTask, password: String) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let op = (json["op"] as? NSNumber)?.intValue else { return }
        let d = (json["d"] as? [String: Any]) ?? [:]

        switch op {
        case 0: // Hello -> send Op 1 Identify
            var identifyD: [String: Any] = [
                "rpcVersion": 1,
                "eventSubscriptions": 1023
            ]
            if let authObj = d["authentication"] as? [String: Any],
               let challenge = authObj["challenge"] as? String,
               let salt = authObj["salt"] as? String {
                if password.isEmpty {
                    stateLock.lock()
                    authFailed = true
                    isConnecting = false
                    stateLock.unlock()
                    task.cancel()
                    return
                }
                identifyD["authentication"] = Self.computeOBSv5Auth(password: password, salt: salt, challenge: challenge)
            }
            sendRawJSON(["op": 1, "d": identifyD], on: task)

        case 2: // Identified!
            stateLock.lock()
            isIdentified = true
            isConnecting = false
            authFailed = false
            stateLock.unlock()
            refreshAllOBSState()

        case 5: // Event
            let eventType = (d["eventType"] as? String) ?? ""
            let evData = (d["eventData"] as? [String: Any]) ?? [:]
            switch eventType {
            case "CurrentProgramSceneChanged":
                if let sc = evData["sceneName"] as? String {
                    stateLock.lock(); currentScene = sc; stateLock.unlock()
                    sendOBSRequest(type: "GetSceneItemList", data: ["sceneName": sc])
                    requestScenePreviewScreenshot(sceneName: sc)
                }
            case "SceneListChanged":
                sendOBSRequest(type: "GetSceneList")
            case "SceneItemEnableStateChanged", "SceneItemCreated", "SceneItemRemoved":
                stateLock.lock(); let sc = currentScene; stateLock.unlock()
                if !sc.isEmpty {
                    sendOBSRequest(type: "GetSceneItemList", data: ["sceneName": sc])
                }
            case "StreamStateChanged":
                if let act = evData["outputActive"] as? Bool {
                    stateLock.lock()
                    streaming = act
                    if !act { streamTimecode = "" }
                    stateLock.unlock()
                }
                sendOBSRequest(type: "GetStreamStatus")
            case "RecordStateChanged":
                if let act = evData["outputActive"] as? Bool {
                    stateLock.lock()
                    recording = act
                    if !act { recordTimecode = ""; recordPaused = false }
                    stateLock.unlock()
                }
                sendOBSRequest(type: "GetRecordStatus")
            case "VirtualcamStateChanged":
                if let act = evData["outputActive"] as? Bool {
                    stateLock.lock(); virtualCam = act; stateLock.unlock()
                }
            default:
                break
            }

        case 7: // RequestResponse
            let reqType = (d["requestType"] as? String) ?? ""
            let ok = ((d["requestStatus"] as? [String: Any])?["result"] as? Bool) ?? false
            guard ok else { return }
            let resp = (d["responseData"] as? [String: Any]) ?? [:]

            switch reqType {
            case "GetSceneList":
                let cur = (resp["currentProgramSceneName"] as? String) ?? ""
                var list: [String] = []
                if let arr = resp["scenes"] as? [[String: Any]] {
                    // OBS returns scenes bottom-to-top; reversed matches OBS Studio UI order!
                    for item in arr.reversed() {
                        if let n = item["sceneName"] as? String { list.append(n) }
                    }
                }
                stateLock.lock()
                currentScene = cur
                scenes = list
                stateLock.unlock()
                if !cur.isEmpty {
                    sendOBSRequest(type: "GetSceneItemList", data: ["sceneName": cur])
                    requestScenePreviewScreenshot(sceneName: cur)
                }

            case "GetSceneItemList":
                var items: [OBSSourceItem] = []
                if let arr = resp["sceneItems"] as? [[String: Any]] {
                    for row in arr.reversed() {
                        let id = (row["sceneItemId"] as? NSNumber)?.intValue ?? 0
                        let name = (row["sourceName"] as? String) ?? "Fuente"
                        let en = (row["sceneItemEnabled"] as? Bool) ?? true
                        if id > 0 {
                            items.append(OBSSourceItem(itemId: id, name: name, enabled: en))
                        }
                    }
                }
                stateLock.lock()
                sources = items
                stateLock.unlock()

            case "GetStreamStatus":
                let act = (resp["outputActive"] as? Bool) ?? false
                let tc = Self.shortTimecode((resp["outputTimecode"] as? String) ?? "")
                stateLock.lock()
                streaming = act
                streamTimecode = act ? tc : ""
                stateLock.unlock()

            case "GetRecordStatus":
                let act = (resp["outputActive"] as? Bool) ?? false
                let paused = (resp["outputPaused"] as? Bool) ?? false
                let tc = Self.shortTimecode((resp["outputTimecode"] as? String) ?? "")
                stateLock.lock()
                recording = act
                recordPaused = paused
                recordTimecode = act ? tc : ""
                stateLock.unlock()

            case "GetVirtualCamStatus":
                let act = (resp["outputActive"] as? Bool) ?? false
                stateLock.lock(); virtualCam = act; stateLock.unlock()

            case "GetSourceScreenshot":
                if let img = resp["imageData"] as? String, img.hasPrefix("data:image/") {
                    stateLock.lock()
                    previewDataURL = img
                    stateLock.unlock()
                }

            default:
                break
            }

        default:
            break
        }
    }

    public func refreshAllOBSState() {
        sendOBSRequest(type: "GetSceneList")
        sendOBSRequest(type: "GetStreamStatus")
        sendOBSRequest(type: "GetRecordStatus")
        sendOBSRequest(type: "GetVirtualCamStatus")
    }

    public func requestScenePreviewScreenshot(sceneName: String) {
        guard !sceneName.isEmpty else { return }
        sendOBSRequest(type: "GetSourceScreenshot", data: [
            "sourceName": sceneName,
            "imageFormat": "jpg",
            "imageWidth": 320,
            "imageCompressionQuality": 55
        ])
    }

    // MARK: - Execute OBS Actions (From 1x1 Buttons or Live OBS Widget)

    @discardableResult
    public func executeAction(action: PadAction, config: AppConfig) -> String {
        switch action.obsCommand {
        case .openOBSApp:
            if FileManager.default.fileExists(atPath: "/Applications/OBS.app") {
                MacSystemEngine.shared.launchOrFocusApplication(pathOrName: "/Applications/OBS.app")
                return "OBS Studio abierto"
            }
            return "OBS Studio no está instalado en /Applications"
        case .toggleStream:
            return executeWidgetOp(op: "toggleStream", scene: "", itemId: 0, enabled: false, sourceName: "", config: config)
        case .toggleRecord:
            return executeWidgetOp(op: "toggleRecord", scene: "", itemId: 0, enabled: false, sourceName: "", config: config)
        case .toggleRecordPause:
            return executeWidgetOp(op: "toggleRecordPause", scene: "", itemId: 0, enabled: false, sourceName: "", config: config)
        case .saveReplayBuffer:
            return executeWidgetOp(op: "saveReplay", scene: "", itemId: 0, enabled: false, sourceName: "", config: config)
        case .toggleVirtualCam:
            return executeWidgetOp(op: "toggleVirtualCam", scene: "", itemId: 0, enabled: false, sourceName: "", config: config)
        case .switchScene:
            return executeWidgetOp(op: "setScene", scene: action.obsSceneName, itemId: 0, enabled: false, sourceName: "", config: config)
        case .toggleSource:
            return executeWidgetOp(op: "toggleSourceByName", scene: action.obsSceneName, itemId: 0, enabled: false, sourceName: action.obsSourceName, config: config)
        }
    }

    @discardableResult
    public func executeWidgetOp(
        op: String,
        scene: String = "",
        itemId: Int = 0,
        enabled: Bool = true,
        sourceName: String = "",
        config: AppConfig
    ) -> String {
        if op == "openOBS" {
            MacSystemEngine.shared.launchOrFocusApplication(pathOrName: "/Applications/OBS.app")
            return "Abriendo OBS Studio..."
        }
        if op == "autoEnableWS" {
            enableOBSWebSocketAutomatically()
            return "Configurando OBS WebSocket (:4455)..."
        }

        ensureConnectedIfNeeded(config: config)

        switch op {
        case "toggleStream":
            sendOBSRequest(type: "ToggleStream")
            return "OBS: Directo alternado"
        case "toggleRecord":
            sendOBSRequest(type: "ToggleRecord")
            return "OBS: Grabación alternada"
        case "toggleRecordPause":
            sendOBSRequest(type: "ToggleRecordPause")
            return "OBS: Pausa de grabación alternada"
        case "saveReplay":
            sendOBSRequest(type: "SaveReplayBuffer")
            MacSystemEngine.shared.emitToast("💾 OBS: Replay Buffer guardado")
            return "OBS: Replay guardado"
        case "toggleVirtualCam":
            sendOBSRequest(type: "ToggleVirtualCam")
            return "OBS: Cámara Virtual alternada"
        case "setScene":
            guard !scene.isEmpty else { return "OBS: Indica el nombre de la escena" }
            stateLock.lock(); currentScene = scene; stateLock.unlock()
            sendOBSRequest(type: "SetCurrentProgramScene", data: ["sceneName": scene])
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.22) { [weak self] in
                self?.requestScenePreviewScreenshot(sceneName: scene)
            }
            return "OBS Escena → \(scene)"
        case "setSourceEnabled":
            stateLock.lock()
            let targetScene = scene.isEmpty ? currentScene : scene
            if let idx = sources.firstIndex(where: { $0.itemId == itemId }) {
                sources[idx].enabled = enabled
            }
            stateLock.unlock()
            guard !targetScene.isEmpty && itemId > 0 else { return "OBS: Fuente no encontrada" }
            sendOBSRequest(type: "SetSceneItemEnabled", data: [
                "sceneName": targetScene,
                "sceneItemId": itemId,
                "sceneItemEnabled": enabled
            ])
            return enabled ? "OBS: Fuente visible" : "OBS: Fuente oculta"
        case "toggleSourceByName":
            stateLock.lock()
            let targetScene = scene.isEmpty ? currentScene : scene
            let found = sources.first(where: { $0.name.localizedCaseInsensitiveContains(sourceName) })
            stateLock.unlock()
            if let item = found, !targetScene.isEmpty {
                return executeWidgetOp(op: "setSourceEnabled", scene: targetScene, itemId: item.itemId, enabled: !item.enabled, config: config)
            }
            return "OBS: Fuente '\(sourceName)' no encontrada en la escena activa"
        default:
            return "OBS: \(op)"
        }
    }

    // MARK: - Low-Level OBS v5 RPC & SHA-256 Challenge Hasher

    private func sendOBSRequest(type: String, data: [String: Any]? = nil) {
        stateLock.lock()
        guard isIdentified, let task = wsTask else {
            stateLock.unlock()
            return
        }
        reqCounter += 1
        let reqId = "tacto-\(reqCounter)"
        stateLock.unlock()

        var d: [String: Any] = [
            "requestType": type,
            "requestId": reqId
        ]
        if let data = data {
            d["requestData"] = data
        }
        sendRawJSON(["op": 6, "d": d], on: task)
    }

    private func sendRawJSON(_ obj: [String: Any], on task: URLSessionWebSocketTask) {
        guard let data = try? JSONSerialization.data(withJSONObject: obj),
              let str = String(data: data, encoding: .utf8) else { return }
        task.send(.string(str)) { _ in }
    }

    private static func sha256Base64(_ input: String) -> String {
        let bytes = Array(input.utf8)
        var digest = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        CC_SHA256(bytes, CC_LONG(bytes.count), &digest)
        return Data(digest).base64EncodedString()
    }

    private static func computeOBSv5Auth(password: String, salt: String, challenge: String) -> String {
        let secret = sha256Base64(password + salt)
        return sha256Base64(secret + challenge)
    }

    private static func shortTimecode(_ raw: String) -> String {
        if let dot = raw.firstIndex(of: ".") {
            return String(raw[..<dot])
        }
        return raw
    }

    // MARK: - Explicit Connection Probe for Tab 04 ("Probar conexión")

    public func testConnection(config: AppConfig, completion: @escaping (_ ok: Bool, _ message: String) -> Void) {
        let host = config.effectiveOBSHost
        var port = config.effectiveOBSPort
        var pass = config.effectiveOBSPassword
        if pass.isEmpty && (host == "127.0.0.1" || host.lowercased() == "localhost") {
            let disc = discoverLocalOBSConfig()
            if disc.configExists {
                if config.obsPort == nil { port = disc.port }
                pass = disc.password
            }
        }
        let endpoint = "ws://\(host):\(port)"
        guard let url = URL(string: endpoint) else {
            DispatchQueue.main.async {
                completion(false, "URL de OBS inválida (\(endpoint))")
            }
            return
        }

        final class ProbeState {
            let lock = NSLock()
            var finished = false
            var sawHello = false
            var usedAuth = false
        }
        let probe = ProbeState()
        let probeCfg = URLSessionConfiguration.ephemeral
        probeCfg.timeoutIntervalForRequest = 3.0
        let session = URLSession(configuration: probeCfg)
        let task = session.webSocketTask(with: url)

        let finish: (_ ok: Bool, _ msg: String) -> Void = { [weak self] ok, msg in
            probe.lock.lock()
            if probe.finished {
                probe.lock.unlock()
                return
            }
            probe.finished = true
            probe.lock.unlock()

            task.cancel(with: .normalClosure, reason: nil)
            session.invalidateAndCancel()
            if ok {
                self?.disconnect()
                if config.effectiveOBSEnabled {
                    self?.ensureConnectedIfNeeded(config: config)
                }
            }
            DispatchQueue.main.async {
                completion(ok, msg)
            }
        }

        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 2.8) {
            probe.lock.lock()
            let afterHello = probe.sawHello
            probe.lock.unlock()
            if afterHello {
                finish(false, "OBS respondió en \(endpoint), pero expiró la autenticación WebSocket v5 (revisa contraseña)")
            } else {
                finish(false, "No responde OBS WebSocket en \(endpoint) (abre OBS → Herramientas → Ajustes del servidor WebSocket)")
            }
        }

        func readLoop() {
            task.receive { result in
                switch result {
                case .failure(let err):
                    probe.lock.lock()
                    let afterHello = probe.sawHello
                    probe.lock.unlock()
                    if afterHello {
                        finish(false, "OBS conectado en \(endpoint), pero contraseña WebSocket incorrecta (auth SHA-256 rechazada)")
                    } else {
                        finish(false, "No se pudo conectar con OBS en \(endpoint) (\(err.localizedDescription))")
                    }

                case .success(let msg):
                    let text: String
                    switch msg {
                    case .string(let s): text = s
                    case .data(let d): text = String(data: d, encoding: .utf8) ?? ""
                    @unknown default: text = ""
                    }
                    guard let data = text.data(using: .utf8),
                          let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let op = (json["op"] as? NSNumber)?.intValue else {
                        readLoop()
                        return
                    }
                    let d = (json["d"] as? [String: Any]) ?? [:]
                    switch op {
                    case 0: // Hello
                        probe.lock.lock()
                        probe.sawHello = true
                        probe.lock.unlock()

                        var identifyD: [String: Any] = ["rpcVersion": 1, "eventSubscriptions": 0]
                        if let authObj = d["authentication"] as? [String: Any],
                           let challenge = authObj["challenge"] as? String,
                           let salt = authObj["salt"] as? String,
                           !challenge.isEmpty, !salt.isEmpty {
                            if pass.isEmpty {
                                finish(false, "OBS en \(endpoint) exige contraseña WebSocket (introdúcela o pulsa Auto-activar)")
                                return
                            }
                            probe.lock.lock(); probe.usedAuth = true; probe.lock.unlock()
                            identifyD["authentication"] = Self.computeOBSv5Auth(password: pass, salt: salt, challenge: challenge)
                        }
                        if let outData = try? JSONSerialization.data(withJSONObject: ["op": 1, "d": identifyD]),
                           let outStr = String(data: outData, encoding: .utf8) {
                            task.send(.string(outStr)) { _ in }
                        }
                        readLoop()

                    case 2: // Identified -> fetch scenes!
                        let reqObj: [String: Any] = [
                            "op": 6,
                            "d": [
                                "requestType": "GetSceneList",
                                "requestId": "probe-scenes"
                            ]
                        ]
                        if let outData = try? JSONSerialization.data(withJSONObject: reqObj),
                           let outStr = String(data: outData, encoding: .utf8) {
                            task.send(.string(outStr)) { _ in }
                        }
                        readLoop()

                    case 7: // RequestResponse
                        if (d["requestId"] as? String) == "probe-scenes" {
                            let resp = (d["responseData"] as? [String: Any]) ?? [:]
                            let cur = (resp["currentProgramSceneName"] as? String) ?? "—"
                            let count = (resp["scenes"] as? [[String: Any]])?.count ?? 0
                            probe.lock.lock(); let authUsed = probe.usedAuth; probe.lock.unlock()
                            let authTag = authUsed ? "Auth SHA-256 OK" : "Sin clave"
                            finish(true, "OBS OK (\(authTag)) · \(count) escenas · Actual: \(cur.isEmpty ? "—" : cur)")
                            return
                        }
                        readLoop()

                    default:
                        readLoop()
                    }
                }
            }
        }

        task.resume()
        readLoop()
    }
}
