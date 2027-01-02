import Foundation
import Combine
import AppKit
import CoreImage
import Security

public struct ProfileImportPreview: Identifiable {
    public let id: UUID = UUID()
    public let kind: String // "workspace" or "singlePage"
    public let title: String
    public let sourcePlatform: String
    public let appVersion: String
    public let pageSummaries: [String]
    public let totalItems: Int
    public let rawData: Data
}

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
    @Published public var studioWindowVisible: Bool = false
    @Published public var isIdleSleeping: Bool = false
    @Published public var canUndo: Bool = false
    @Published public var canRedo: Bool = false

    /// Unique build/process stamp so open tablet tabs auto-reload smoothly when Tacto.app updates
    public let serverBuildId: String = "v6-\(Int(Date().timeIntervalSince1970))"

    /// One-time local preview token (256-bit CSPRNG) so clicking "Abrir Pad Web" on the Mac works immediately
    public let localPreviewToken: String = AppStateStore.generateSecureTokenHex(byteCount: 32)

    public var onConfigChanged: (() -> Void)?
    public var onLiveStateChanged: ((LiveSystemState) -> Void)?

    private let configFileURL: URL
    private let backupsDirURL: URL
    private var telemetryTimer: Timer?
    private var appActivateObserver: NSObjectProtocol?
    private var lastAutoSwitchedHUDPageId: UUID? = nil
    private var lastClientActivityTimestamp: TimeInterval = Date().timeIntervalSince1970
    private var undoStack: [[PadPage]] = []
    private var redoStack: [[PadPage]] = []
    private var lastUndoSnapshotTime: TimeInterval = 0
    private var lastUndoTag: String = ""
    private var lastTelemetryRunTime: TimeInterval = 0

    private init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("Tacto", isDirectory: true)
        let bDir = dir.appendingPathComponent("backups", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: bDir, withIntermediateDirectories: true)
        let newConfigURL = dir.appendingPathComponent("config.json")
        self.configFileURL = newConfigURL
        self.backupsDirURL = bDir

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

            // Non-destructive v10 (v1.3.0) upgrade: automatic backup before upgrading + mark onboarding complete for already-paired users
            if (loaded.schemaVersion ?? 1) < 10 {
                if let rawExisting = try? Data(contentsOf: newConfigURL) {
                    Self.writeBackupData(rawExisting, into: bDir, reason: "pre-v1.3.0")
                }
                loaded.schemaVersion = 10
                if loaded.onboardingCompleted == nil && !loaded.pairedDevices.isEmpty {
                    loaded.onboardingCompleted = true
                }
                if loaded.dockVisibilityMode == nil {
                    loaded.dockVisibilityMode = "whenStudioOpen"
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

    public func applyDockVisibilityPolicyNow() {
        let mode = config.effectiveDockMode
        if mode == "menuBarOnly" {
            NSApp.setActivationPolicy(.accessory)
        } else if mode == "always" {
            NSApp.setActivationPolicy(.regular)
        } else {
            NSApp.setActivationPolicy(studioWindowVisible ? .regular : .accessory)
        }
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

            // 0% CPU Idle Sleep Mode: when no tablet WebSocket is connected, Studio is closed, and no HTTP client polled recently,
            // pause background telemetry / AppleScript / subprocess polling completely.
            let now = Date().timeIntervalSince1970
            let hasActiveConsumer = (self.activeWebSocketCount > 0)
                || self.studioWindowVisible
                || (now - self.lastClientActivityTimestamp < 8.0)

            guard hasActiveConsumer else {
                if !self.isIdleSleeping {
                    self.isIdleSleeping = true
                }
                return
            }
            if self.isIdleSleeping {
                self.isIdleSleeping = false
            }

            // Adaptive cadence: 1.5s when a tablet/phone is actively connected; relaxed 4.5s when only Studio is open on Mac
            let minInterval: TimeInterval = (self.activeWebSocketCount > 0 || (now - self.lastClientActivityTimestamp < 6.0)) ? 1.4 : 4.5
            guard now - self.lastTelemetryRunTime >= minInterval else { return }
            self.lastTelemetryRunTime = now

            let currentConfig = self.config
            let buildStamp = self.serverBuildId
            DispatchQueue.global(qos: .utility).async {
                var snap = MacSystemEngine.shared.collectLiveState(config: currentConfig)
                snap.serverBuildId = buildStamp
                DispatchQueue.main.async {
                    var prevCmp = self.liveState
                    prevCmp.serverTimestamp = snap.serverTimestamp
                    if prevCmp != snap {
                        self.liveState = snap
                    }
                    if self.activeWebSocketCount > 0 {
                        self.onLiveStateChanged?(snap)
                    }
                }
            }
        }
    }

    public func noteClientActivity() {
        lastClientActivityTimestamp = Date().timeIntervalSince1970
        if isIdleSleeping {
            wakeTelemetryImmediately()
        }
    }

    public func wakeTelemetryImmediately() {
        lastClientActivityTimestamp = Date().timeIntervalSince1970
        let wasSleeping = isIdleSleeping
        isIdleSleeping = false
        guard wasSleeping else { return }
        let currentConfig = self.config
        let buildStamp = self.serverBuildId
        DispatchQueue.global(qos: .userInitiated).async {
            var snap = MacSystemEngine.shared.collectLiveState(config: currentConfig)
            snap.serverBuildId = buildStamp
            DispatchQueue.main.async {
                self.liveState = snap
                self.onLiveStateChanged?(snap)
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
        if config.onboardingCompleted == nil {
            config.onboardingCompleted = true
        }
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

    public func updatePage(_ updated: PadPage, undoTag: String = "edit") {
        if let idx = config.pages.firstIndex(where: { $0.id == updated.id }) {
            if config.pages[idx] != updated {
                recordUndoSnapshot(tag: undoTag)
                config.pages[idx] = updated
            }
        }
    }

    // MARK: - Visual Editor Undo / Redo (⌘Z / ⇧⌘Z), Duplicate (⌘D) & Direct Drag-Swap

    public func recordUndoSnapshot(tag: String = "discrete") {
        let now = Date().timeIntervalSince1970
        let shouldCoalesce = (tag == "edit" && lastUndoTag == "edit" && (now - lastUndoSnapshotTime < 1.15) && !undoStack.isEmpty)
        if !shouldCoalesce {
            undoStack.append(config.pages)
            if undoStack.count > 40 {
                undoStack.removeFirst(undoStack.count - 40)
            }
        }
        lastUndoSnapshotTime = now
        lastUndoTag = tag
        redoStack.removeAll()
        canUndo = !undoStack.isEmpty
        canRedo = false
    }

    public func undo() {
        guard let prev = undoStack.popLast() else { return }
        redoStack.append(config.pages)
        config.pages = prev
        if !config.pages.contains(where: { $0.id == selectedPageId }) {
            selectedPageId = config.pages.first?.id
        }
        lastUndoTag = ""
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
        lastActionLog = "↩ Deshacer aplicado"
    }

    public func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(config.pages)
        config.pages = next
        if !config.pages.contains(where: { $0.id == selectedPageId }) {
            selectedPageId = config.pages.first?.id
        }
        lastUndoTag = ""
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
        lastActionLog = "↪ Rehacer aplicado"
    }

    @discardableResult
    public func duplicateItem(pageId: UUID, itemId: UUID) -> UUID? {
        guard var pg = page(for: pageId),
              let src = pg.items.first(where: { $0.id == itemId }) else { return nil }
        let spanC = max(1, src.colSpan)
        let spanR = max(1, src.rowSpan)

        // Find nearest free slot that fits (colSpan x rowSpan), expanding rows by +1 if full
        var foundSlot: (Int, Int)? = nil
        outer: for r in 0..<pg.rows {
            for c in 0..<pg.columns {
                if c + spanC <= pg.columns && r + spanR <= pg.rows {
                    var fits = true
                    for rr in r..<(r + spanR) {
                        for cc in c..<(c + spanC) {
                            if isCellOccupied(in: pg, col: cc, row: rr) != nil {
                                fits = false
                                break
                            }
                        }
                        if !fits { break }
                    }
                    if fits {
                        foundSlot = (c, r)
                        break outer
                    }
                }
            }
        }

        if foundSlot == nil && pg.rows < 8 {
            let newRow = pg.rows
            pg.rows = min(8, pg.rows + spanR)
            if spanC <= pg.columns && newRow + spanR <= pg.rows {
                foundSlot = (0, newRow)
            }
        }

        guard let (destCol, destRow) = foundSlot else {
            lastActionLog = "No hay hueco libre en la cuadrícula para duplicar (amplía filas o columnas)"
            return nil
        }

        var copy = src
        copy.id = UUID()
        copy.col = destCol
        copy.row = destRow
        pg.items.append(copy)
        updatePage(pg, undoTag: "duplicate")
        selectedItemId = copy.id
        lastActionLog = "⧉ Duplicado: \(copy.label)"
        return copy.id
    }

    public func duplicateSelectedItem() {
        guard let pid = selectedPageId, let iid = selectedItemId else { return }
        _ = duplicateItem(pageId: pid, itemId: iid)
    }

    /// Moves dragged item to (targetCol, targetRow) if free, OR swaps positions directly when dropped onto an occupied item!
    public func moveOrSwapItem(pageId: UUID, draggedId: UUID, targetCol: Int, targetRow: Int) {
        guard var pg = page(for: pageId),
              let srcIdx = pg.items.firstIndex(where: { $0.id == draggedId }) else { return }
        let src = pg.items[srcIdx]

        if let targetOccupant = isCellOccupied(in: pg, col: targetCol, row: targetRow, ignoringItemId: draggedId),
           let dstIdx = pg.items.firstIndex(where: { $0.id == targetOccupant.id }) {
            // Direct swap between dragged item and target item!
            let dst = pg.items[dstIdx]
            let swappedSrcCol = min(max(0, pg.columns - src.colSpan), dst.col)
            let swappedSrcRow = min(max(0, pg.rows - src.rowSpan), dst.row)
            let swappedDstCol = min(max(0, pg.columns - dst.colSpan), src.col)
            let swappedDstRow = min(max(0, pg.rows - dst.rowSpan), src.row)

            // Verify neither collides with a third item after swapping
            var collidesWithThird = false
            for item in pg.items where item.id != src.id && item.id != dst.id {
                let iCols = item.col..<(item.col + max(1, item.colSpan))
                let iRows = item.row..<(item.row + max(1, item.rowSpan))
                let sCols = swappedSrcCol..<(swappedSrcCol + max(1, src.colSpan))
                let sRows = swappedSrcRow..<(swappedSrcRow + max(1, src.rowSpan))
                let dCols = swappedDstCol..<(swappedDstCol + max(1, dst.colSpan))
                let dRows = swappedDstRow..<(swappedDstRow + max(1, dst.rowSpan))
                if (iCols.overlaps(sCols) && iRows.overlaps(sRows)) || (iCols.overlaps(dCols) && iRows.overlaps(dRows)) {
                    collidesWithThird = true
                    break
                }
            }
            if !collidesWithThird {
                pg.items[srcIdx].col = swappedSrcCol
                pg.items[srcIdx].row = swappedSrcRow
                pg.items[dstIdx].col = swappedDstCol
                pg.items[dstIdx].row = swappedDstRow
                updatePage(pg, undoTag: "swap")
                selectedItemId = draggedId
                lastActionLog = "⇄ Intercambiados: \(src.label) ↔ \(dst.label)"
            }
            return
        }

        // Move into empty cell(s)
        let clampedC = min(max(0, pg.columns - max(1, src.colSpan)), targetCol)
        let clampedR = min(max(0, pg.rows - max(1, src.rowSpan)), targetRow)
        for rr in clampedR..<(clampedR + max(1, src.rowSpan)) {
            for cc in clampedC..<(clampedC + max(1, src.colSpan)) {
                if isCellOccupied(in: pg, col: cc, row: rr, ignoringItemId: draggedId) != nil {
                    return
                }
            }
        }
        pg.items[srcIdx].col = clampedC
        pg.items[srcIdx].row = clampedR
        updatePage(pg, undoTag: "move")
        selectedItemId = draggedId
    }

    public func addBlankPage(name: String, icon: String = "🎛️", parentId: UUID? = nil) -> PadPage {
        recordUndoSnapshot(tag: "addPage")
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
        let activeSlug = PadPage.inferCrossPlatformSlug(from: "\(appName) \(appPath)")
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
            // Cross-platform slug fallback when autoSwitchAppPath carries Linux binary names (e.g. "firefox,chrome")
            if !activeSlug.isEmpty,
               let pageSlug = pg.crossPlatformAppSlug?.lowercased(),
               pageSlug == activeSlug {
                return pg
            }
        }
        return nil
    }

    public func importLibraryPage(_ template: ShortcutLibraryTemplate, parentId: UUID? = nil) -> PadPage {
        recordUndoSnapshot(tag: "importTemplate")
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
        recordUndoSnapshot(tag: "deletePage")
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
        _ = createTimestampedBackup(reason: "pre-import")
        recordUndoSnapshot(tag: "importProfile")
        let dec = JSONDecoder()
        if let bundle = try? dec.decode(TactoPortableProfile.self, from: data),
           bundle.format == "tacto-portable-profile" {
            let fromLinux = bundle.sourcePlatform.lowercased().contains("linux")
            if bundle.kind == "singlePage", var single = bundle.singlePage {
                let converted = fromLinux ? TactoPortableProfile.convertLinuxPageToMac(&single) : 0
                single.id = UUID()
                single.parentId = nil
                single.isHidden = nil
                config.pages.append(single)
                selectedPageId = single.id
                let suffix = converted > 0 ? " (\(converted) atajos Ctrl→⌘)" : ""
                return "Perfil importado: \(single.name)\(suffix)"
            } else if var ws = bundle.workspace {
                let converted = fromLinux ? TactoPortableProfile.convertLinuxConfigToMac(&ws) : 0
                // Preserve local paired devices and local tokens if imported bundle was sanitized
                if ws.pairedDevices.isEmpty { ws.pairedDevices = config.pairedDevices }
                if (ws.qbitPassword ?? "").isEmpty { ws.qbitPassword = config.qbitPassword }
                if (ws.plexToken ?? "").isEmpty { ws.plexToken = config.plexToken }
                if (ws.obsPassword ?? "").isEmpty { ws.obsPassword = config.obsPassword }
                if (ws.haToken ?? "").isEmpty { ws.haToken = config.haToken }
                config = ws
                selectedPageId = config.pages.first?.id
                let suffix = converted > 0 ? " · \(converted) atajos Ctrl→⌘" : ""
                return "Espacio de trabajo Tacto importado (\(ws.pages.count) páginas\(suffix))"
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

    // MARK: - Profile Preview (Local File or Shared URL) Before Applying

    public func previewPortableProfileData(_ data: Data) -> ProfileImportPreview? {
        let dec = JSONDecoder()
        if let bundle = try? dec.decode(TactoPortableProfile.self, from: data),
           bundle.format == "tacto-portable-profile" {
            if bundle.kind == "singlePage", let pg = bundle.singlePage {
                let summary = "\(pg.icon) \(pg.name) (\(pg.columns)×\(pg.rows) · \(pg.items.count) elementos)"
                return ProfileImportPreview(
                    kind: "singlePage",
                    title: pg.name,
                    sourcePlatform: bundle.sourcePlatform,
                    appVersion: bundle.appVersion,
                    pageSummaries: [summary],
                    totalItems: pg.items.count,
                    rawData: data
                )
            } else if let ws = bundle.workspace, !ws.pages.isEmpty {
                let summaries = ws.pages.map { "\($0.icon) \($0.name) (\($0.columns)×\($0.rows) · \($0.items.count) elem.)" }
                let total = ws.pages.reduce(0) { $0 + $1.items.count }
                return ProfileImportPreview(
                    kind: "workspace",
                    title: "Espacio Completo (\(ws.pages.count) páginas · Tema \(ws.activeTheme.displayName))",
                    sourcePlatform: bundle.sourcePlatform,
                    appVersion: bundle.appVersion,
                    pageSummaries: summaries,
                    totalItems: total,
                    rawData: data
                )
            }
        }
        if let rawCfg = try? dec.decode(AppConfig.self, from: data), !rawCfg.pages.isEmpty {
            let summaries = rawCfg.pages.map { "\($0.icon) \($0.name) (\($0.columns)×\($0.rows) · \($0.items.count) elem.)" }
            let total = rawCfg.pages.reduce(0) { $0 + $1.items.count }
            return ProfileImportPreview(
                kind: "workspace",
                title: "Configuración Tacto (\(rawCfg.pages.count) páginas)",
                sourcePlatform: "macos",
                appVersion: "1.x",
                pageSummaries: summaries,
                totalItems: total,
                rawData: data
            )
        }
        return nil
    }

    public func fetchProfilePreviewFromURL(_ rawURL: String, completion: @escaping (Result<ProfileImportPreview, Error>) -> Void) {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              (scheme == "https" || scheme == "http") else {
            completion(.failure(NSError(domain: "Tacto", code: 400, userInfo: [NSLocalizedDescriptionKey: "Introduce un enlace http:// o https:// válido"])))
            return
        }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.setValue("Tacto-macOS/1.3.1", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { [weak self] data, resp, err in
            DispatchQueue.main.async {
                if let err = err {
                    completion(.failure(err))
                    return
                }
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                guard (200...299).contains(code), let data = data, data.count <= 8_000_000 else {
                    completion(.failure(NSError(domain: "Tacto", code: code, userInfo: [NSLocalizedDescriptionKey: "No se pudo descargar el perfil (HTTP \(code))"])))
                    return
                }
                guard let preview = self?.previewPortableProfileData(data) else {
                    completion(.failure(NSError(domain: "Tacto", code: 422, userInfo: [NSLocalizedDescriptionKey: "El enlace no contiene un archivo .tactoprofile.json válido"])))
                    return
                }
                completion(.success(preview))
            }
        }.resume()
    }

    @discardableResult
    public func applyPreviewedProfile(_ preview: ProfileImportPreview, appendPagesOnly: Bool) -> String {
        if !appendPagesOnly || preview.kind == "singlePage" {
            return importPortableProfileData(preview.rawData)
        }
        // Append workspace pages onto current workspace without overwriting existing pages or theme!
        _ = createTimestampedBackup(reason: "pre-append-import")
        recordUndoSnapshot(tag: "appendProfile")
        let dec = JSONDecoder()
        var importedPages: [PadPage]
        var convertedCount = 0
        if let bundle = try? dec.decode(TactoPortableProfile.self, from: preview.rawData), var ws = bundle.workspace {
            if bundle.sourcePlatform.lowercased().contains("linux") {
                convertedCount = TactoPortableProfile.convertLinuxConfigToMac(&ws)
            }
            importedPages = ws.pages
        } else if let rawCfg = try? dec.decode(AppConfig.self, from: preview.rawData) {
            importedPages = rawCfg.pages
        } else {
            return "Error al añadir páginas del perfil"
        }

        var idRemap: [UUID: UUID] = [:]
        for p in importedPages { idRemap[p.id] = UUID() }
        var firstAddedId: UUID? = nil
        for var p in importedPages {
            p.id = idRemap[p.id] ?? UUID()
            if let oldParent = p.parentId {
                p.parentId = idRemap[oldParent]
            }
            for iIdx in p.items.indices {
                p.items[iIdx].id = UUID()
                if let oldTarget = p.items[iIdx].action?.targetPageId, let mapped = idRemap[oldTarget] {
                    p.items[iIdx].action?.targetPageId = mapped
                }
            }
            if firstAddedId == nil && p.parentId == nil { firstAddedId = p.id }
            config.pages.append(p)
        }
        if let fid = firstAddedId { selectedPageId = fid }
        let convSuffix = convertedCount > 0 ? " (\(convertedCount) atajos Ctrl→⌘)" : ""
        let msg = "Añadidas \(importedPages.count) páginas a tu espacio actual\(convSuffix)"
        lastActionLog = msg
        return msg
    }

    @discardableResult
    public func addQuickAlexaWebhookExampleButton() -> (pageId: UUID, itemId: UUID) {
        recordUndoSnapshot(tag: "addAlexaWebhookExample")
        var act = PadAction(type: .httpWebhook)
        act.webhookMethod = "POST"
        let baseHA = config.effectiveHAURL.isEmpty ? "http://homeassistant.local:8123" : config.effectiveHAURL
        act.webhookURL = "\(baseHA)/api/webhook/tacto_alexa_modo_cine"
        act.webhookHeadersJSON = "{\"Content-Type\":\"application/json\"}"
        act.webhookBody = "{\"routine\":\"modo_cine\",\"source\":\"tacto-mac\"}"

        let targetIdx: Int
        if let curId = selectedPageId, let idx = config.pages.firstIndex(where: { $0.id == curId }) {
            targetIdx = idx
        } else if !config.pages.isEmpty {
            targetIdx = 0
        } else {
            let p = LibrariesAndDefaults.alexaWebhookLibrary.buildPage(nil)
            config.pages.append(p)
            selectedPageId = p.id
            let firstItemId = p.items.first?.id ?? UUID()
            selectedItemId = firstItemId
            return (p.id, firstItemId)
        }

        let page = config.pages[targetIdx]
        var freeSlot: (col: Int, row: Int)? = nil
        outer: for r in 0..<page.rows {
            for c in 0..<page.columns {
                if isCellOccupied(in: page, col: c, row: r) == nil {
                    freeSlot = (c, r)
                    break outer
                }
            }
        }

        if let slot = freeSlot {
            let item = PadItem(
                col: slot.col, row: slot.row, colSpan: 1, rowSpan: 1,
                kind: .button, label: "Alexa Rutina", subtitle: "WEBHOOK",
                icon: "svg:webhook", colorOverride: "#00CAFF", action: act
            )
            config.pages[targetIdx].items.append(item)
            selectedPageId = config.pages[targetIdx].id
            selectedItemId = item.id
            return (config.pages[targetIdx].id, item.id)
        } else {
            // Current page is full -> append the ready-made Alexa & HTTP Webhooks page!
            let newPage = importLibraryPage(LibrariesAndDefaults.alexaWebhookLibrary)
            let firstBtnId = newPage.items.first(where: { $0.action?.type == .httpWebhook })?.id ?? newPage.items.first?.id ?? UUID()
            selectedItemId = firstBtnId
            return (newPage.id, firstBtnId)
        }
    }

    // MARK: - Automatic Timestamped Config Backups (~/Library/Application Support/Tacto/backups/)

    @discardableResult
    private static func writeBackupData(_ data: Data, into dir: URL, reason: String) -> URL? {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let cleanReason = reason.replacingOccurrences(of: " ", with: "-").lowercased()
        let fileURL = dir.appendingPathComponent("config-\(df.string(from: Date()))-\(cleanReason).json")
        do {
            try data.write(to: fileURL, options: .atomic)
            // Keep latest 12 backups
            if let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey]) {
                let jsons = files.filter { $0.pathExtension == "json" }.sorted { a, b in
                    let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    return da > db
                }
                if jsons.count > 12 {
                    for old in jsons.dropFirst(12) {
                        try? FileManager.default.removeItem(at: old)
                    }
                }
            }
            return fileURL
        } catch {
            return nil
        }
    }

    @discardableResult
    public func createTimestampedBackup(reason: String = "manual") -> URL? {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted]
        guard let data = try? enc.encode(config) else { return nil }
        return Self.writeBackupData(data, into: backupsDirURL, reason: reason)
    }

    public func listBackups() -> [(url: URL, label: String, date: Date)] {
        guard let files = try? FileManager.default.contentsOfDirectory(at: backupsDirURL, includingPropertiesForKeys: [.contentModificationDateKey]) else {
            return []
        }
        let df = DateFormatter()
        df.dateFormat = "dd/MM/yyyy HH:mm:ss"
        return files
            .filter { $0.pathExtension == "json" }
            .compactMap { url -> (URL, String, Date)? in
                let d = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
                let stem = url.deletingPathExtension().lastPathComponent
                let reasonPart = stem.components(separatedBy: "-").suffix(2).joined(separator: "-")
                return (url, "\(df.string(from: d)) · \(reasonPart)", d)
            }
            .sorted { $0.2 > $1.2 }
    }

    @discardableResult
    public func restoreBackup(from url: URL) -> Bool {
        guard let data = try? Data(contentsOf: url),
              var restored = try? JSONDecoder().decode(AppConfig.self, from: data),
              !restored.pages.isEmpty else {
            return false
        }
        _ = createTimestampedBackup(reason: "before-restore")
        recordUndoSnapshot(tag: "restoreBackup")
        if restored.pairedDevices.isEmpty {
            restored.pairedDevices = config.pairedDevices
        }
        config = restored
        selectedPageId = config.pages.first?.id
        lastActionLog = "✓ Copia de seguridad restaurada"
        return true
    }

    // MARK: - 1-Click Privacy-Safe Exportable Diagnostics Report (Zero PINs, Zero Tokens, Zero Personal Paths/IPs)

    public func generateDiagnosticsReport() -> String {
        let osVer = ProcessInfo.processInfo.operatingSystemVersionString
        let ver = GitHubUpdater.shared.currentVersion
        let buildNum = (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "4"
        #if arch(arm64)
        let arch = "arm64 (Apple Silicon)"
        #else
        let arch = "x86_64"
        #endif

        let rootPages = config.pages.filter { $0.parentId == nil }.count
        let hiddenPages = config.pages.filter { $0.effectiveIsHidden }.count
        let totalItems = config.pages.reduce(0) { $0 + $1.items.count }
        let widgetTypes = Set(config.pages.flatMap { $0.items }.compactMap { $0.widget?.type.rawValue }).sorted().joined(separator: ", ")

        let iso = ISO8601DateFormatter().string(from: Date())
        let lines: [String] = [
            "=== TACTO MACOS DIAGNOSTICS REPORT (PRIVACY-SAFE) ===",
            "Generated: \(iso)",
            "App Version: v\(ver) (build \(buildNum))",
            "Architecture: \(arch)",
            "macOS: \(osVer)",
            "",
            "[Server & Network Policy]",
            "HTTP/WebSocket Running: \(serverRunning)",
            "Primary Port: \(activePort) | Companion Port 7342: \(companionPortActive)",
            "Network Firewall Scope: \(config.effectiveNetworkScope.rawValue)",
            "Require 6-Digit Pairing PIN: \(config.requirePairingPin)",
            "Paired Devices Count: \(config.pairedDevices.count) (tokens/IPs redacted)",
            "Active Live WebSockets: \(activeWebSocketCount)",
            "0% CPU Idle Sleep Active: \(isIdleSleeping)",
            "Tailscale Detected: installed=\(liveState.tailscaleInstalled), connected=\(liveState.tailscaleConnected) (IP/DNS redacted)",
            "",
            "[macOS Permissions & Hardware Engines]",
            "Accessibility (AXIsProcessTrusted): \(MacSystemEngine.shared.isAccessibilityTrusted(prompt: false))",
            "ScreenCaptureKit Authorized: \(liveState.screenCaptureAuthorized)",
            "Displays Connected: \(liveState.displayCount)",
            "CoreMIDI Virtual Source ('Tacto Virtual MIDI'): ready=\(MacMIDIEngine.shared.isReady)",
            "Calendar Auth: \(liveState.calendarAuthState) | Reminders Auth: \(liveState.remindersAuthState)",
            "Dock Visibility Policy: \(config.effectiveDockMode)",
            "Launch at Login: \(launchAtLoginEnabled)",
            "",
            "[Optional Local Modules (Credentials Redacted)]",
            "OBS Studio: installed=\(liveState.obsInstalled), enabled=\(config.effectiveOBSEnabled), wsConnected=\(liveState.obsConnected), authFailed=\(liveState.obsAuthFailed)",
            "Home Assistant: enabled=\(config.effectiveHAEnabled), configured=\(liveState.haConfigured), online=\(liveState.haOnline)",
            "qBittorrent: installed=\(liveState.qbitInstalled), enabled=\(config.effectiveQBitEnabled), online=\(liveState.qbitOnline), webUIDisabledInIni=\(liveState.qbitWebUIDisabledInIni)",
            "Plex Server: enabled=\(config.effectivePlexEnabled), online=\(liveState.plexOnline), tokenFound=\(liveState.plexTokenFound)",
            "Spotify Running: \(liveState.spotifyRunning) | Apple Music Running: \(liveState.musicRunning) | Obsidian Installed: \(liveState.obsidianInstalled)",
            "",
            "[Workspace Layout Summary]",
            "Active Theme: \(config.activeTheme.rawValue)",
            "Global Pinned Column (Split Deck): \(config.effectivePinnedColumnEnabled)",
            "Mirror Quality Mode: \(config.effectiveMirrorQualityMode)",
            "Pages: \(config.pages.count) total (\(rootPages) root, \(hiddenPages) hidden) | Total Items: \(totalItems)",
            "Active Widget Types: \(widgetTypes.isEmpty ? "none" : widgetTypes)",
            "Backups Available: \(listBackups().count)",
            "Last Action Status: \(lastActionLog)",
            "====================================================="
        ]
        return lines.joined(separator: "\n")
    }
}
