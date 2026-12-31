import Foundation
import Combine
import AppKit
import CoreImage
import Security

public final class AppStateStore: ObservableObject {
    public static let shared = AppStateStore()

    @Published public var config: AppConfig {
        didSet {
            saveConfig()
            onConfigChanged?()
        }
    }

    @Published public var pairingPin: String = "482910"
    @Published public var pinExpiresAt: Date = Date().addingTimeInterval(300)
    @Published public var serverRunning: Bool = false
    @Published public var activePort: UInt16 = 7341
    @Published public var companionPortActive: Bool = false
    @Published public var activeWebSocketCount: Int = 0
    @Published public var lastActionLog: String = "Listo"
    @Published public var liveState: LiveSystemState = LiveSystemState()
    @Published public var selectedPageId: UUID? = nil
    @Published public var selectedItemId: UUID? = nil
    @Published public var launchAtLoginEnabled: Bool = false

    /// Unique build/process stamp so open tablet tabs auto-reload smoothly when Tacto.app updates
    public let serverBuildId: String = "v5-\(Int(Date().timeIntervalSince1970))"

    /// One-time local preview token (256-bit CSPRNG) so clicking "Abrir Pad Web" on the Mac works immediately
    public let localPreviewToken: String = AppStateStore.generateSecureTokenHex(byteCount: 32)

    public var onConfigChanged: (() -> Void)?
    public var onLiveStateChanged: ((LiveSystemState) -> Void)?

    private let configFileURL: URL
    private var telemetryTimer: Timer?
    private var appActivateObserver: NSObjectProtocol?
    private var lastAutoSwitchedHUDPageId: UUID? = nil

    private init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("Tacto", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let newConfigURL = dir.appendingPathComponent("config.json")
        self.configFileURL = newConfigURL

        if let data = try? Data(contentsOf: configFileURL),
           var loaded = try? JSONDecoder().decode(AppConfig.self, from: data),
           !loaded.pages.isEmpty,
           (loaded.schemaVersion ?? 1) >= 3 {
            var changed = false

            // v4 upgrade: ensure PhotoCraft page exists
            if (loaded.schemaVersion ?? 1) < 4 {
                loaded.schemaVersion = 4
                changed = true
                if !loaded.pages.contains(where: { $0.name.localizedCaseInsensitiveContains("PhotoCraft") }) {
                    let pcPage = LibrariesAndDefaults.photoCraftLibrary.buildPage(nil)
                    let insertIdx = min(1, loaded.pages.count)
                    loaded.pages.insert(pcPage, at: insertIdx)
                    if var home = loaded.pages.first {
                        let btn = LibrariesAndDefaults.folderButton(col: 0, row: 2, label: "PhotoCraft", subtitle: "APP ›", icon: "app:/Applications/PhotoCraft.app", targetPageId: pcPage.id)
                        if let existingIdx = home.items.firstIndex(where: { $0.col == 0 && $0.row == 2 && $0.colSpan == 1 && $0.rowSpan == 1 }) {
                            home.items[existingIdx] = btn
                        } else {
                            home.items.append(btn)
                        }
                        loaded.pages[0] = home
                    }
                }
            }

            // Non-destructive v5 upgrade: link PhotoCraft Auto-Profile + add Trackpad, Dial & Clipboard, and Window Manager pages!
            if (loaded.schemaVersion ?? 1) < 5 {
                loaded.schemaVersion = 5
                if loaded.autoSwitchPagesByApp == nil { loaded.autoSwitchPagesByApp = true }
                if loaded.standbyEnabled == nil { loaded.standbyEnabled = true }
                if loaded.standbyTimeoutMinutes == nil { loaded.standbyTimeoutMinutes = 10 }
                if loaded.soundPack == nil { loaded.soundPack = .thock }

                for idx in loaded.pages.indices {
                    if loaded.pages[idx].name.localizedCaseInsensitiveContains("PhotoCraft") && loaded.pages[idx].parentId == nil {
                        if (loaded.pages[idx].autoSwitchAppPath ?? "").isEmpty {
                            loaded.pages[idx].autoSwitchAppPath = "/Applications/PhotoCraft.app"
                        }
                    }
                }

                if !loaded.pages.contains(where: { $0.items.contains(where: { $0.widget?.type == .remoteTrackpad }) }) {
                    let sofa = LibrariesAndDefaults.sofaTrackpadLibrary.buildPage(nil)
                    loaded.pages.insert(sofa, at: min(2, loaded.pages.count))
                }
                if !loaded.pages.contains(where: { $0.items.contains(where: { $0.widget?.type == .rotaryDial }) }) {
                    let dial = LibrariesAndDefaults.dialAndClipboardLibrary.buildPage(nil)
                    loaded.pages.insert(dial, at: min(3, loaded.pages.count))
                }
                if !loaded.pages.contains(where: { $0.items.contains(where: { $0.action?.type == .windowSnap }) }) {
                    let win = LibrariesAndDefaults.windowManagerLibrary.buildPage(nil)
                    loaded.pages.insert(win, at: min(4, loaded.pages.count))
                }
                changed = true
            }

            // Non-destructive v6 upgrade: add Live Monitor, qBittorrent Live & Plex Cinema pages + auto-discover local ports!
            if (loaded.schemaVersion ?? 1) < 6 {
                loaded.schemaVersion = 6
                let discQBit = MacSystemEngine.shared.discoverDefaultQBitSettings()
                if (loaded.qbitURL ?? "").isEmpty { loaded.qbitURL = discQBit.url }
                if (loaded.qbitUsername ?? "").isEmpty { loaded.qbitUsername = discQBit.username }
                if (loaded.plexURL ?? "").isEmpty { loaded.plexURL = "http://127.0.0.1:32400" }

                if !loaded.pages.contains(where: { $0.items.contains(where: { $0.widget?.type == .screenMirror }) }) {
                    let mon = LibrariesAndDefaults.liveMonitorLibrary.buildPage(nil)
                    loaded.pages.insert(mon, at: min(1, loaded.pages.count))
                }
                if !loaded.pages.contains(where: { $0.items.contains(where: { $0.widget?.type == .qbittorrent }) }) {
                    let qb = LibrariesAndDefaults.qbittorrentLibrary.buildPage(nil)
                    loaded.pages.insert(qb, at: min(2, loaded.pages.count))
                }
                if !loaded.pages.contains(where: { $0.items.contains(where: { $0.widget?.type == .plexNowPlaying }) }) {
                    let px = LibrariesAndDefaults.plexCinemaLibrary.buildPage(nil)
                    loaded.pages.insert(px, at: min(3, loaded.pages.count))
                }
                changed = true
            }

            // Non-destructive v7 upgrade: add Discos & Drop + Dual-Monitor Dimmer + Auto-Plex controls!
            if (loaded.schemaVersion ?? 1) < 7 {
                loaded.schemaVersion = 7
                if loaded.autoScanPlexOnTorrentComplete == nil { loaded.autoScanPlexOnTorrentComplete = true }
                if !loaded.pages.contains(where: { $0.items.contains(where: { $0.widget?.type == .storageDisks || $0.widget?.type == .dropAndSearch }) }) {
                    let dd = LibrariesAndDefaults.disksAndDropLibrary.buildPage(nil)
                    loaded.pages.insert(dd, at: min(4, loaded.pages.count))
                }
                // Also upgrade qBittorrent page button (4,1) / (4,2) with Auto->Plex if still default
                for pIdx in loaded.pages.indices where loaded.pages[pIdx].name == "qBittorrent" {
                    if !loaded.pages[pIdx].items.contains(where: { $0.action?.systemCommand == .toggleAutoPlexScan }) {
                        if let webIdx = loaded.pages[pIdx].items.firstIndex(where: { $0.col == 4 && $0.row == 1 }) {
                            loaded.pages[pIdx].items[webIdx] = LibrariesAndDefaults.systemButton(col: 4, row: 1, label: "Auto→Plex", subtitle: "SCAN 100%", icon: "svg:refresh", color: "#3DDC84", cmd: .toggleAutoPlexScan)
                        }
                    }
                }
                changed = true
            }

            if (loaded.qbitURL ?? "").hasSuffix(":5560") {
                loaded.qbitURL = MacSystemEngine.shared.discoverDefaultQBitSettings().url
                changed = true
            }

            // Non-destructive v8 upgrade: add dedicated Spotify & YouTube Studio page!
            if (loaded.schemaVersion ?? 1) < 8 {
                loaded.schemaVersion = 8
                if !loaded.pages.contains(where: { $0.items.contains(where: { $0.widget?.type == .mediaHub }) }) {
                    let mediaHubPage = LibrariesAndDefaults.spotifyYouTubeLibrary.buildPage(nil)
                    loaded.pages.insert(mediaHubPage, at: min(1, loaded.pages.count))
                }
                changed = true
            }

            // Non-destructive v9 (v1.2.0) upgrade: add Agenda+Reminders+Siri page, OBS Studio page (auto-hidden if OBS not installed), and live CPU+RAM telemetry key!
            if (loaded.schemaVersion ?? 1) < 9 {
                loaded.schemaVersion = 9
                if loaded.standbyTriggerMode == nil { loaded.standbyTriggerMode = "pad" }

                if !loaded.pages.contains(where: { $0.items.contains(where: { $0.widget?.type == .calendarAgenda || $0.widget?.type == .macReminders }) }) {
                    let agendaPage = LibrariesAndDefaults.agendaRemindersSiriLibrary.buildPage(nil)
                    loaded.pages.insert(agendaPage, at: min(2, loaded.pages.count))
                }
                if !loaded.pages.contains(where: { $0.items.contains(where: { $0.widget?.type == .obsStudio }) }) {
                    var obsPage = LibrariesAndDefaults.obsStudioLibrary.buildPage(nil)
                    if !FileManager.default.fileExists(atPath: "/Applications/OBS.app") {
                        obsPage.effectiveIsHidden = true
                    }
                    loaded.pages.insert(obsPage, at: min(3, loaded.pages.count))
                }
                changed = true
            }

            if changed, let encoded = try? JSONEncoder().encode(loaded) {
                try? encoded.write(to: configFileURL, options: .atomic)
            }
            self.config = loaded
        } else {
            let initial = LibrariesAndDefaults.createDefaultConfig()
            self.config = initial
            if let encoded = try? JSONEncoder().encode(initial) {
                try? encoded.write(to: configFileURL, options: .atomic)
            }
        }

        self.selectedPageId = self.config.pages.first?.id
        self.launchAtLoginEnabled = MacSystemEngine.shared.isLaunchAtLoginEnabled()
        regeneratePin()
        startTimersAndAppWatcher()
        GitHubUpdater.shared.startAutoCheckScheduler()

        let bootCfg = self.config
        let buildStamp = self.serverBuildId
        DispatchQueue.global(qos: .userInitiated).async {
            MacSystemEngine.shared.resolveAutoLocationIfNeeded()
            var snap = MacSystemEngine.shared.collectLiveState(config: bootCfg)
            snap.serverBuildId = buildStamp
            DispatchQueue.main.async {
                self.liveState = snap
            }
        }
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        MacSystemEngine.shared.setLaunchAtLogin(enabled)
        launchAtLoginEnabled = MacSystemEngine.shared.isLaunchAtLoginEnabled()
    }

    public func saveConfig() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        if let data = try? encoder.encode(config) {
            try? data.write(to: configFileURL, options: .atomic)
        }
    }

    public func regeneratePin() {
        var val: UInt32 = 0
        let status = withUnsafeMutableBytes(of: &val) { ptr in
            SecRandomCopyBytes(kSecRandomDefault, 4, ptr.baseAddress!)
        }
        let num: Int
        if status == errSecSuccess {
            num = 100_000 + Int(val % 900_000)
        } else {
            num = Int.random(in: 100_000...999_999)
        }
        pairingPin = String(num)
        pinExpiresAt = Date().addingTimeInterval(300)
    }

    public static func generateSecureTokenHex(byteCount: Int = 32) -> String {
        var bytes = [UInt8](repeating: 0, count: byteCount)
        if SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess {
            return bytes.map { String(format: "%02x", $0) }.joined()
        }
        return UUID().uuidString.replacingOccurrences(of: "-", with: "") + UUID().uuidString.replacingOccurrences(of: "-", with: "")
    }

    public static func constantTimeEquals(_ a: String, _ b: String) -> Bool {
        let aBytes = Array(a.utf8)
        let bBytes = Array(b.utf8)
        guard aBytes.count == bBytes.count && !aBytes.isEmpty else { return false }
        var diff: UInt8 = 0
        for i in 0..<aBytes.count {
            diff |= (aBytes[i] ^ bBytes[i])
        }
        return diff == 0
    }

    private func startTimersAndAppWatcher() {
        // Instant (<15ms) Auto-Profile broadcast the moment user switches Mac applications (e.g. PhotoCraft)!
        appActivateObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self = self else { return }
            if let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication {
                let appName = app.localizedName ?? "macOS"
                let appPath = app.bundleURL?.path ?? ""
                var snap = self.liveState
                snap.frontmostApp = appName
                snap.frontmostAppPath = appPath
                snap.serverBuildId = self.serverBuildId
                snap.serverTimestamp = Date().timeIntervalSince1970
                self.liveState = snap
                self.onLiveStateChanged?(snap)

                // Show subtle Apple OSD HUD when an active Auto-Profile matches the focused Mac app (and tablet is connected)
                if self.config.effectiveAutoSwitch,
                   self.activeWebSocketCount > 0,
                   app.bundleIdentifier != Bundle.main.bundleIdentifier,
                   let matched = self.findMatchingAutoProfilePage(appName: appName, appPath: appPath) {
                    if self.lastAutoSwitchedHUDPageId != matched.id {
                        self.lastAutoSwitchedHUDPageId = matched.id
                        MacFloatingHUD.shared.show(icon: "🎛️", title: "Perfil: \(matched.name)", subtitle: "Auto-cambio por \(appName)")
                    }
                }
            }
        }

        telemetryTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if Date() >= self.pinExpiresAt {
                self.regeneratePin()
            }
            MacSystemEngine.shared.advanceSleepTimer(bySeconds: 1.5)
            let currentConfig = self.config
            let buildStamp = self.serverBuildId
            DispatchQueue.global(qos: .utility).async {
                var snap = MacSystemEngine.shared.collectLiveState(config: currentConfig)
                snap.serverBuildId = buildStamp
                DispatchQueue.main.async {
                    self.liveState = snap
                    self.onLiveStateChanged?(snap)
                }
            }
        }
    }

    // MARK: - Pairing Validation (Constant-Time CSPRNG Tokens)

    public func isTokenAuthorized(_ token: String?, forceRequirePin: Bool = false) -> Bool {
        if !config.requirePairingPin && !forceRequirePin { return true }
        guard let token = token, token.count >= 24 else { return false }
        if Self.constantTimeEquals(token, localPreviewToken) { return true }
        for dev in config.pairedDevices {
            if Self.constantTimeEquals(token, dev.token) {
                return true
            }
        }
        return false
    }

    public func verifyPinAndPair(pin: String, deviceName: String, remoteAddr: String, userAgent: String) -> String? {
        let clean = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Date() < pinExpiresAt, Self.constantTimeEquals(clean, pairingPin) else { return nil }
        let token = Self.generateSecureTokenHex(byteCount: 32)
        let device = PairedDevice(
            name: deviceName.isEmpty ? inferDeviceName(from: userAgent) : String(deviceName.prefix(48)),
            remoteAddress: remoteAddr,
            userAgent: String(userAgent.prefix(120)),
            token: token
        )
        config.pairedDevices.append(device)
        regeneratePin()
        return token
    }

    public func revokeDevice(id: UUID) {
        config.pairedDevices.removeAll { $0.id == id }
    }

    public func revokeAllDevices() {
        config.pairedDevices.removeAll()
        regeneratePin()
    }

    private func inferDeviceName(from ua: String) -> String {
        if ua.contains("iPad") { return "iPad" }
        if ua.contains("iPhone") { return "iPhone" }
        if ua.contains("Android") { return "Android Tablet" }
        if ua.contains("Macintosh") { return "Mac Browser" }
        return "Tablet Browser"
    }

    // MARK: - Network URL & QR Code Helpers

    public func localIPv4Addresses() -> [String] {
        var addresses: [String] = []
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return ["127.0.0.1"] }
        defer { freeifaddrs(ifaddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let cur = ptr {
            let interface = cur.pointee
            if let addr = interface.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                let name = String(cString: interface.ifa_name)
                if !name.hasPrefix("lo") {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    getnameinfo(
                        addr,
                        socklen_t(addr.pointee.sa_len),
                        &hostname,
                        socklen_t(hostname.count),
                        nil,
                        0,
                        NI_NUMERICHOST
                    )
                    let ip = String(cString: hostname)
                    if !ip.isEmpty && !ip.hasPrefix("169.254") && !MacSystemEngine.isTailscaleCGNATAddress(ip) {
                        if name == "en0" {
                            addresses.insert(ip, at: 0)
                        } else {
                            addresses.append(ip)
                        }
                    }
                }
            }
            ptr = interface.ifa_next
        }
        return addresses.isEmpty ? ["127.0.0.1"] : addresses
    }

    public func primaryPadURLString() -> String {
        let ip = localIPv4Addresses().first ?? "127.0.0.1"
        return "http://\(ip):\(activePort)"
    }

    public func bonjourPadURLString() -> String {
        let rawHost = Host.current().localizedName ?? ProcessInfo.processInfo.hostName
        let clean = rawHost
            .replacingOccurrences(of: ".local", with: "")
            .replacingOccurrences(of: " ", with: "-")
            .lowercased()
        return "http://\(clean).local:\(activePort)"
    }

    public func tailscalePadURLString() -> String? {
        let ip = liveState.tailscaleIP.isEmpty ? MacSystemEngine.shared.readTailscaleSnapshot().ip : liveState.tailscaleIP
        guard !ip.isEmpty else { return nil }
        return "http://\(ip):\(activePort)"
    }

    public func tailscaleMagicURLString() -> String? {
        let dns = liveState.tailscaleDNS
        guard !dns.isEmpty else { return nil }
        return "http://\(dns):\(activePort)"
    }

    public func generateQRCodeImage(for urlString: String) -> NSImage? {
        guard let data = urlString.data(using: .utf8),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let ciImage = filter.outputImage else { return nil }
        let scaled = ciImage.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        guard let cg = CIContext().createCGImage(scaled, from: scaled.extent) else { return nil }
        let rep = NSBitmapImageRep(cgImage: cg)
        let nsImage = NSImage(size: rep.size)
        nsImage.addRepresentation(rep)
        return nsImage
    }

    // MARK: - Page & Grid Editing Helpers

    public func page(for id: UUID?) -> PadPage? {
        guard let id = id else { return nil }
        return config.pages.first(where: { $0.id == id })
    }

    public func updatePage(_ updated: PadPage) {
        if let idx = config.pages.firstIndex(where: { $0.id == updated.id }) {
            config.pages[idx] = updated
        }
    }

    public func addBlankPage(name: String, icon: String = "🎛️", parentId: UUID? = nil) -> PadPage {
        var items: [PadItem] = []
        if parentId != nil {
            items.append(LibrariesAndDefaults.backButton(col: 0, row: 0))
        }
        let page = PadPage(name: name, icon: icon, parentId: parentId, columns: 5, rows: 3, items: items)
        config.pages.append(page)
        selectedPageId = page.id
        return page
    }

    public func findMatchingAutoProfilePage(appName: String, appPath: String) -> PadPage? {
        let pLow = appPath.lowercased()
        let nLow = appName.lowercased()
        guard !pLow.isEmpty || !nLow.isEmpty else { return nil }
        for pg in config.pages where pg.parentId == nil && !pg.effectiveIsHidden {
            let rule = pg.effectiveAutoSwitchAppPath.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !rule.isEmpty else { continue }
            let tokens = rule.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }.filter { !$0.isEmpty }
            for tok in tokens {
                if !pLow.isEmpty && (pLow == tok || pLow.hasSuffix("/" + tok) || pLow.contains(tok)) {
                    return pg
                }
                let cleanTok = tok.replacingOccurrences(of: ".app", with: "").split(separator: "/").last.map(String.init) ?? tok
                if !nLow.isEmpty && !cleanTok.isEmpty && (nLow == cleanTok || nLow.contains(cleanTok)) {
                    return pg
                }
            }
        }
        return nil
    }

    public func importLibraryPage(_ template: ShortcutLibraryTemplate, parentId: UUID? = nil) -> PadPage {
        var page = template.buildPage(parentId)
        if parentId == nil && !template.appPath.isEmpty && (page.autoSwitchAppPath ?? "").isEmpty {
            page.autoSwitchAppPath = template.appPath
        }
        config.pages.append(page)
        selectedPageId = page.id
        return page
    }

    public func deletePage(id: UUID) {
        guard config.pages.count > 1 else { return }
        config.pages.removeAll { $0.id == id || $0.parentId == id }
        if selectedPageId == id || !config.pages.contains(where: { $0.id == selectedPageId }) {
            selectedPageId = config.pages.first?.id
        }
    }

    public func togglePageHidden(id: UUID) {
        guard let idx = config.pages.firstIndex(where: { $0.id == id }) else { return }
        let visibleTopCount = config.pages.filter { $0.parentId == nil && !$0.effectiveIsHidden }.count
        if !config.pages[idx].effectiveIsHidden && config.pages[idx].parentId == nil && visibleTopCount <= 1 {
            return // Always keep at least 1 visible root page
        }
        config.pages[idx].effectiveIsHidden.toggle()
    }

    public func movePage(id: UUID, direction: Int) {
        guard let idx = config.pages.firstIndex(where: { $0.id == id }) else { return }
        let parent = config.pages[idx].parentId
        let siblingIndices = config.pages.indices.filter { config.pages[$0].parentId == parent }
        guard let posInSiblings = siblingIndices.firstIndex(of: idx) else { return }
        let targetSiblingPos = posInSiblings + direction
        guard siblingIndices.indices.contains(targetSiblingPos) else { return }
        let swapIdx = siblingIndices[targetSiblingPos]
        config.pages.swapAt(idx, swapIdx)
    }

    public func isCellOccupied(in page: PadPage, col: Int, row: Int, ignoringItemId: UUID? = nil) -> PadItem? {
        for item in page.items where item.id != ignoringItemId {
            let cRange = item.col..<(item.col + max(1, item.colSpan))
            let rRange = item.row..<(item.row + max(1, item.rowSpan))
            if cRange.contains(col) && rRange.contains(row) {
                return item
            }
        }
        return nil
    }

    // MARK: - Portable Cross-Platform Profile Export / Import (.tactoprofile.json for macOS & Linux)

    public func exportPortableWorkspaceData(includeSecrets: Bool = false) -> Data? {
        let sanitized = config.sanitizedForPortableExport(includeSecrets: includeSecrets)
        let bundle = TactoPortableProfile(kind: "workspace", workspace: sanitized, singlePage: nil)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? enc.encode(bundle)
    }

    public func exportSinglePagePortableData(pageId: UUID) -> Data? {
        guard var pg = page(for: pageId) else { return nil }
        let slug = pg.effectiveCrossPlatformSlug
        if !slug.isEmpty { pg.crossPlatformAppSlug = slug }
        pg.parentId = nil
        pg.isHidden = nil
        let bundle = TactoPortableProfile(kind: "singlePage", workspace: nil, singlePage: pg)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? enc.encode(bundle)
    }

    @discardableResult
    public func importPortableProfileData(_ data: Data) -> String {
        let dec = JSONDecoder()
        if let bundle = try? dec.decode(TactoPortableProfile.self, from: data),
           bundle.format == "tacto-portable-profile" {
            if bundle.kind == "singlePage", var single = bundle.singlePage {
                single.id = UUID()
                single.parentId = nil
                single.isHidden = nil
                config.pages.append(single)
                selectedPageId = single.id
                return "Perfil importado: \(single.name)"
            } else if var ws = bundle.workspace {
                // Preserve local paired devices and local tokens if imported bundle was sanitized
                if ws.pairedDevices.isEmpty { ws.pairedDevices = config.pairedDevices }
                if (ws.qbitPassword ?? "").isEmpty { ws.qbitPassword = config.qbitPassword }
                if (ws.plexToken ?? "").isEmpty { ws.plexToken = config.plexToken }
                if (ws.obsPassword ?? "").isEmpty { ws.obsPassword = config.obsPassword }
                if (ws.haToken ?? "").isEmpty { ws.haToken = config.haToken }
                config = ws
                selectedPageId = config.pages.first?.id
                return "Espacio de trabajo Tacto importado (\(ws.pages.count) páginas)"
            }
        }

        // Backwards-compatible fallback: raw AppConfig JSON
        if var rawCfg = try? dec.decode(AppConfig.self, from: data) {
            if rawCfg.pairedDevices.isEmpty { rawCfg.pairedDevices = config.pairedDevices }
            config = rawCfg
            selectedPageId = config.pages.first?.id
            return "Configuración JSON importada (\(rawCfg.pages.count) páginas)"
        }
        return "Error: formato de perfil no válido"
    }
}
