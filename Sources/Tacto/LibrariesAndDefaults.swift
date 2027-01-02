import Foundation

public struct ShortcutLibraryTemplate: Identifiable {
    public let id: String
    public let name: String
    public let category: String
    public let icon: String
    public let appPath: String
    public let description: String
    public let buildPage: (_ parentId: UUID?) -> PadPage

    public init(
        id: String,
        name: String,
        category: String,
        icon: String,
        appPath: String = "",
        description: String,
        buildPage: @escaping (_ parentId: UUID?) -> PadPage
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.icon = icon
        self.appPath = appPath
        self.description = description
        self.buildPage = buildPage
    }

    public var isInstalledOnMac: Bool {
        guard !appPath.isEmpty else { return false }
        return FileManager.default.fileExists(atPath: appPath)
    }
}

public enum LibrariesAndDefaults {

    // MARK: - Helper Builders

    public static func shortcutButton(
        col: Int, row: Int,
        label: String, subtitle: String = "",
        icon: String, color: String = "",
        key: String, modifiers: [String] = [],
        targetAppPath: String = ""
    ) -> PadItem {
        var act = PadAction(type: .keyboardShortcut)
        act.key = key
        act.modifiers = modifiers
        act.targetAppPath = targetAppPath
        return PadItem(
            col: col, row: row, colSpan: 1, rowSpan: 1,
            kind: .button, label: label, subtitle: subtitle,
            icon: icon, colorOverride: color, action: act
        )
    }

    public static func mediaButton(
        col: Int, row: Int,
        label: String, subtitle: String = "",
        icon: String, color: String = "",
        cmd: MediaCommand
    ) -> PadItem {
        var act = PadAction(type: .mediaControl)
        act.mediaCommand = cmd
        return PadItem(
            col: col, row: row, colSpan: 1, rowSpan: 1,
            kind: .button, label: label, subtitle: subtitle,
            icon: icon, colorOverride: color, action: act
        )
    }

    public static func systemButton(
        col: Int, row: Int,
        label: String, subtitle: String = "",
        icon: String, color: String = "",
        cmd: SystemCommand
    ) -> PadItem {
        var act = PadAction(type: .systemAction)
        act.systemCommand = cmd
        return PadItem(
            col: col, row: row, colSpan: 1, rowSpan: 1,
            kind: .button, label: label, subtitle: subtitle,
            icon: icon, colorOverride: color, action: act
        )
    }

    public static func windowButton(
        col: Int, row: Int,
        label: String, subtitle: String = "VENTANA",
        icon: String, color: String = "",
        cmd: WindowSnapCommand
    ) -> PadItem {
        var act = PadAction(type: .windowSnap)
        act.windowSnapCommand = cmd
        return PadItem(
            col: col, row: row, colSpan: 1, rowSpan: 1,
            kind: .button, label: label, subtitle: subtitle,
            icon: icon, colorOverride: color, action: act
        )
    }

    public static func qbitButton(
        col: Int, row: Int,
        label: String, subtitle: String = "QBIT",
        icon: String, color: String = "",
        cmd: QBitCommand
    ) -> PadItem {
        var act = PadAction(type: .qbitControl)
        act.qbitCommand = cmd
        return PadItem(
            col: col, row: row, colSpan: 1, rowSpan: 1,
            kind: .button, label: label, subtitle: subtitle,
            icon: icon, colorOverride: color, action: act
        )
    }

    public static func plexButton(
        col: Int, row: Int,
        label: String, subtitle: String = "PLEX",
        icon: String, color: String = "",
        cmd: PlexCommand
    ) -> PadItem {
        var act = PadAction(type: .plexControl)
        act.plexCommand = cmd
        return PadItem(
            col: col, row: row, colSpan: 1, rowSpan: 1,
            kind: .button, label: label, subtitle: subtitle,
            icon: icon, colorOverride: color, action: act
        )
    }

    public static func folderButton(
        col: Int, row: Int,
        label: String, subtitle: String = "Folder",
        icon: String, color: String = "",
        targetPageId: UUID
    ) -> PadItem {
        var act = PadAction(type: .openPage)
        act.targetPageId = targetPageId
        return PadItem(
            col: col, row: row, colSpan: 1, rowSpan: 1,
            kind: .button, label: label, subtitle: subtitle,
            icon: icon, colorOverride: color, action: act
        )
    }

    public static func backButton(col: Int = 0, row: Int = 0) -> PadItem {
        let act = PadAction(type: .goBack)
        return PadItem(
            col: col, row: row, colSpan: 1, rowSpan: 1,
            kind: .button, label: "Back", subtitle: "Parent",
            icon: "svg:back", action: act
        )
    }

    public static func widgetItem(
        col: Int, row: Int, colSpan: Int, rowSpan: Int,
        type: WidgetType, label: String = ""
    ) -> PadItem {
        let cfg = WidgetConfig(type: type)
        return PadItem(
            col: col, row: row, colSpan: colSpan, rowSpan: rowSpan,
            kind: .widget, label: label.isEmpty ? type.displayName : label,
            icon: "📊", widget: cfg
        )
    }

    // MARK: - Rich Default Starter Config (Multi-Page + Nested Folders + Pro Widgets)

    public static func createDefaultConfig() -> AppConfig {
        var config = AppConfig()
        config.schemaVersion = 7
        config.activeTheme = .obsidian

        let homeId = UUID()
        let numpadFolderId = UUID()
        let meetingsFolderId = UUID()
        let glancesId = UUID()
        let studioId = UUID()
        let photoCraftPage = photoCraftLibrary.buildPage(nil)

        let hasPhotoCraft = FileManager.default.fileExists(atPath: "/Applications/PhotoCraft.app")
        let hasQBit = FileManager.default.fileExists(atPath: "/Applications/qbittorrent.app")
        let hasPlex = FileManager.default.fileExists(atPath: "/Applications/Plex Media Server.app")
            || FileManager.default.fileExists(atPath: "/Applications/Plex.app")

        let firstRow2Button: PadItem = hasPhotoCraft
            ? folderButton(col: 0, row: 2, label: "PhotoCraft", subtitle: "APP ›", icon: "app:/Applications/PhotoCraft.app", targetPageId: photoCraftPage.id)
            : systemButton(col: 0, row: 2, label: "Captura", subtitle: "CLIPBOARD", icon: "svg:camera", cmd: .screenshotClipboard)

        // Universal Portable Starter Layout (Auto-adapts to whichever apps are installed on any friend's Mac!)
        let homePage = PadPage(
            id: homeId,
            name: "Principal",
            icon: "●",
            parentId: nil,
            columns: 4,
            rows: 3,
            items: [
                widgetItem(col: 0, row: 0, colSpan: 2, rowSpan: 1, type: .clock),
                widgetItem(col: 2, row: 0, colSpan: 1, rowSpan: 1, type: .weather),
                widgetItem(col: 3, row: 0, colSpan: 1, rowSpan: 3, type: .volume),

                widgetItem(col: 0, row: 1, colSpan: 2, rowSpan: 1, type: .nowPlaying),
                mediaButton(col: 2, row: 1, label: "Silenciar", subtitle: "⌃⌥M", icon: "svg:mic", color: "#FF3B1F", cmd: .muteMic),

                firstRow2Button,
                systemButton(col: 1, row: 2, label: "Despierto", subtitle: "SÍ/NO", icon: "svg:coffee", cmd: .keepMacAwake),
                folderButton(col: 2, row: 2, label: "Numpad", subtitle: "DIR ›", icon: "svg:numpad", targetPageId: numpadFolderId)
            ]
        )

        var calcAct = PadAction(type: .launchApp)
        calcAct.appName = "Calculator"
        calcAct.appPath = "/System/Applications/Calculator.app"

        let numpadSubPage = PadPage(
            id: numpadFolderId,
            name: "Numpad & Focus",
            icon: "🔢",
            parentId: homeId,
            columns: 5,
            rows: 3,
            items: [
                backButton(col: 0, row: 0),
                PadItem(col: 0, row: 1, kind: .button, label: "Calculator", subtitle: "macOS App", icon: "app:/System/Applications/Calculator.app", action: calcAct),
                shortcutButton(col: 0, row: 2, label: "Copy", subtitle: "⌘C", icon: "📋", key: "c", modifiers: ["cmd"]),
                widgetItem(col: 1, row: 0, colSpan: 2, rowSpan: 3, type: .numpad),
                widgetItem(col: 3, row: 0, colSpan: 2, rowSpan: 2, type: .pomodoro),
                shortcutButton(col: 3, row: 2, label: "Paste", subtitle: "⌘V", icon: "📥", key: "v", modifiers: ["cmd"]),
                shortcutButton(col: 4, row: 2, label: "Undo", subtitle: "⌘Z", icon: "↩️", key: "z", modifiers: ["cmd"])
            ]
        )

        var meetingsSubPage = meetingsUnifiedLibrary.buildPage(homeId)
        meetingsSubPage.id = meetingsFolderId
        meetingsSubPage.name = "Video Calls"

        let glancesPage = PadPage(
            id: glancesId,
            name: "Telemetría",
            icon: "📡",
            parentId: nil,
            columns: 5,
            rows: 3,
            items: [
                widgetItem(col: 0, row: 0, colSpan: 2, rowSpan: 2, type: .systemStats),
                widgetItem(col: 2, row: 0, colSpan: 2, rowSpan: 2, type: .worldClock),
                widgetItem(col: 4, row: 0, colSpan: 1, rowSpan: 2, type: .photoSlideshow),
                widgetItem(col: 0, row: 2, colSpan: 2, rowSpan: 1, type: .levelMeter),
                widgetItem(col: 2, row: 2, colSpan: 2, rowSpan: 1, type: .timer),
                systemButton(col: 4, row: 2, label: "Concentr.", subtitle: "SÍ/NO", icon: "svg:moon", cmd: .toggleFocusDND)
            ]
        )

        let studioPage = PadPage(
            id: studioId,
            name: "Media & Edit",
            icon: "🎬",
            parentId: nil,
            columns: 5,
            rows: 3,
            items: [
                mediaButton(col: 0, row: 0, label: "Prev", subtitle: "Rewind", icon: "svg:prev", cmd: .previousTrack),
                mediaButton(col: 1, row: 0, label: "Play/Pause", subtitle: "Universal", icon: "svg:play", color: "#10B981", cmd: .playPause),
                mediaButton(col: 2, row: 0, label: "Next", subtitle: "Skip", icon: "svg:next", cmd: .nextTrack),
                mediaButton(col: 3, row: 0, label: "Bright -", subtitle: "Display", icon: "svg:sun-down", cmd: .brightnessDown),
                mediaButton(col: 4, row: 0, label: "Bright +", subtitle: "Display", icon: "svg:sun-up", cmd: .brightnessUp),

                shortcutButton(col: 0, row: 1, label: "Cut", subtitle: "⌘X", icon: "svg:scissors", key: "x", modifiers: ["cmd"]),
                shortcutButton(col: 1, row: 1, label: "Copy", subtitle: "⌘C", icon: "svg:copy", key: "c", modifiers: ["cmd"]),
                shortcutButton(col: 2, row: 1, label: "Paste", subtitle: "⌘V", icon: "svg:paste", key: "v", modifiers: ["cmd"]),
                shortcutButton(col: 3, row: 1, label: "Undo", subtitle: "⌘Z", icon: "svg:undo", key: "z", modifiers: ["cmd"]),
                shortcutButton(col: 4, row: 1, label: "Redo", subtitle: "⇧⌘Z", icon: "svg:redo", key: "z", modifiers: ["cmd", "shift"]),

                shortcutButton(col: 0, row: 2, label: "Spotlight", subtitle: "⌘Space", icon: "svg:search", key: "space", modifiers: ["cmd"]),
                shortcutButton(col: 1, row: 2, label: "Save", subtitle: "⌘S", icon: "svg:save", key: "s", modifiers: ["cmd"]),
                shortcutButton(col: 2, row: 2, label: "Fullscreen", subtitle: "⌃⌘F", icon: "svg:fullscreen", key: "f", modifiers: ["ctrl", "cmd"]),
                systemButton(col: 3, row: 2, label: "Clip Shot", subtitle: "Clipboard", icon: "svg:camera", cmd: .screenshotClipboard),
                mediaButton(col: 4, row: 2, label: "Mic Air", subtitle: "System Mic", icon: "svg:mic", color: "#EF4444", cmd: .muteMic)
            ]
        )

        let spotifyYTPage = spotifyYouTubeLibrary.buildPage(nil)
        let agendaPage = agendaRemindersSiriLibrary.buildPage(nil)
        var obsPage = obsStudioLibrary.buildPage(nil)
        let monitorPage = liveMonitorLibrary.buildPage(nil)
        var qbitPage = qbittorrentLibrary.buildPage(nil)
        var plexPage = plexCinemaLibrary.buildPage(nil)
        let disksDropPage = disksAndDropLibrary.buildPage(nil)
        let sofaPage = sofaTrackpadLibrary.buildPage(nil)
        let dialClipPage = dialAndClipboardLibrary.buildPage(nil)
        let winPage = windowManagerLibrary.buildPage(nil)

        let hasOBS = FileManager.default.fileExists(atPath: "/Applications/OBS.app")
        // If a friend's Mac doesn't have OBS, qBittorrent or Plex installed, keep those pages hidden by default (1-click 👁️ to enable anytime!)
        if !hasOBS { obsPage.effectiveIsHidden = true }
        if !hasQBit { qbitPage.effectiveIsHidden = true }
        if !hasPlex { plexPage.effectiveIsHidden = true }

        config.schemaVersion = 10
        var starterPages: [PadPage] = [homePage, spotifyYTPage, agendaPage, monitorPage, obsPage]
        starterPages.append(qbitPage)
        starterPages.append(plexPage)
        starterPages.append(disksDropPage)
        if hasPhotoCraft {
            starterPages.append(photoCraftPage)
        }
        starterPages.append(contentsOf: [sofaPage, dialClipPage, winPage, numpadSubPage, meetingsSubPage, glancesPage, studioPage])
        config.pages = starterPages
        config.qbitIntegrationEnabled = hasQBit
        config.plexIntegrationEnabled = hasPlex
        return config
    }

    // MARK: - Ready-Made Shortcut & Hardware Templates

    public static let allLibraries: [ShortcutLibraryTemplate] = [
        obsStudioLibrary,
        homeAssistantLibrary,
        alexaWebhookLibrary,
        coreMIDILibrary,
        runningAppsLibrary,
        agendaRemindersSiriLibrary,
        spotifyYouTubeLibrary,
        disksAndDropLibrary,
        liveMonitorLibrary,
        qbittorrentLibrary,
        plexCinemaLibrary,
        photoCraftLibrary,
        sofaTrackpadLibrary,
        dialAndClipboardLibrary,
        windowManagerLibrary,
        meetingsUnifiedLibrary,
        slackLibrary,
        obsidianLibrary,
        affinityLibrary,
        davinciResolveLibrary,
        zoomLibrary,
        googleMeetLibrary,
        teamsLibrary,
        loomLibrary,
        vscodeLibrary,
        lightroomLibrary,
        photoshopLibrary,
        finalCutProLibrary,
        premiereProLibrary,
        afterEffectsLibrary,
        logicProLibrary,
        abletonLiveLibrary,
        figmaLibrary,
        browserNotionLibrary,
        numpadProLibrary,
        macDesktopProLibrary
    ]

    public static let coreMIDILibrary = ShortcutLibraryTemplate(
        id: "coremidi_studio_desk",
        name: "Mesa CoreMIDI Virtual (Logic / Ableton / DJ)",
        category: "Media & Audio",
        icon: "🎹",
        appPath: "",
        description: "Puerto nativo 'Tacto Virtual MIDI' sin drivers: 4 faders CC continuos, Jog Dial MIDI CC1 y pads de disparo de notas/escenas para cualquier DAW",
        buildPage: { parentId in
            var dialCfg = WidgetConfig(type: .rotaryDial)
            dialCfg.effectiveDialMode = "midi"
            let dialItem = PadItem(col: 3, row: 0, colSpan: 2, rowSpan: 2, kind: .widget, label: "Dial MIDI CC1", icon: "svg:dial", widget: dialCfg)

            func midiPad(col: Int, row: Int, label: String, sub: String, note: Int, color: String) -> PadItem {
                var act = PadAction(type: .midiMessage)
                act.midiKind = "note"
                act.midiChannel = 1
                act.midiNumber = note
                act.midiValue = 115
                return PadItem(col: col, row: row, kind: .button, label: label, subtitle: sub, icon: "svg:piano", colorOverride: color, action: act)
            }

            var items: [PadItem] = [
                widgetItem(col: 0, row: 0, colSpan: 3, rowSpan: 2, type: .midiFaderBank, label: "Tacto Virtual MIDI"),
                dialItem,
                midiPad(col: 0, row: 2, label: "Pad C3", sub: "NOTA 60", note: 60, color: "#0A84FF"),
                midiPad(col: 1, row: 2, label: "Pad D3", sub: "NOTA 62", note: 62, color: "#2EE6D6"),
                midiPad(col: 2, row: 2, label: "Pad E3", sub: "NOTA 64", note: 64, color: "#3DDC84"),
                midiPad(col: 3, row: 2, label: "Pad G3", sub: "NOTA 67", note: 67, color: "#FFB000"),
                parentId != nil
                    ? backButton(col: 4, row: 2)
                    : midiPad(col: 4, row: 2, label: "Pad A3", sub: "NOTA 69", note: 69, color: "#FF4D2A")
            ]
            return PadPage(name: "CoreMIDI", icon: "🎹", parentId: parentId, columns: 5, rows: 3, items: items)
        }
    )

    public static let runningAppsLibrary = ShortcutLibraryTemplate(
        id: "running_apps_switcher",
        name: "Apps Abiertas en el Mac (Conmutador Dinámico)",
        category: "macOS",
        icon: "🚀",
        appPath: "",
        description: "Muestra en tiempo real las aplicaciones abiertas con sus iconos reales: toca para enfocar al instante o mantén pulsado para ocultar/cerrar",
        buildPage: { parentId in
            let items: [PadItem] = [
                widgetItem(col: 0, row: 0, colSpan: 4, rowSpan: 2, type: .runningApps, label: "Apps Abiertas"),
                widgetItem(col: 4, row: 0, colSpan: 1, rowSpan: 3, type: .volume),

                windowButton(col: 0, row: 2, label: "Mitad Izq.", subtitle: "50% ←", icon: "svg:win-left", color: "#38BDF8", cmd: .leftHalf),
                windowButton(col: 1, row: 2, label: "Maximizar", subtitle: "100%", icon: "svg:win-max", color: "#10B981", cmd: .maximize),
                windowButton(col: 2, row: 2, label: "Mitad Der.", subtitle: "→ 50%", icon: "svg:win-right", color: "#38BDF8", cmd: .rightHalf),
                parentId != nil
                    ? backButton(col: 3, row: 2)
                    : systemButton(col: 3, row: 2, label: "Concentrar", subtitle: "SOLO 1 APP", icon: "svg:eye", color: "#FFB000", cmd: .singleAppFocusMode)
            ]
            return PadPage(name: "Apps Activas", icon: "🚀", parentId: parentId, columns: 5, rows: 3, items: items)
        }
    )

    public static func obsButton(
        col: Int, row: Int,
        label: String, subtitle: String = "OBS",
        icon: String, color: String = "",
        cmd: OBSCommand,
        sceneName: String = "",
        sourceName: String = "",
        liveBadge: LiveKeyBadgeMode = .auto
    ) -> PadItem {
        var act = PadAction(type: .obsControl)
        act.obsCommand = cmd
        act.obsSceneName = sceneName
        act.obsSourceName = sourceName
        var item = PadItem(
            col: col, row: row, colSpan: 1, rowSpan: 1,
            kind: .button, label: label, subtitle: subtitle,
            icon: icon, colorOverride: color, action: act
        )
        if liveBadge != .auto { item.liveBadgeMode = liveBadge }
        return item
    }

    public static func haButton(
        col: Int, row: Int,
        label: String, subtitle: String = "CASA",
        icon: String, color: String = "#FFB000",
        entityId: String,
        op: HomeAssistantOperation = .toggle
    ) -> PadItem {
        var act = PadAction(type: .homeAssistant)
        act.haEntityId = entityId
        act.haOperation = op
        return PadItem(
            col: col, row: row, colSpan: 1, rowSpan: 1,
            kind: .button, label: label, subtitle: subtitle,
            icon: icon, colorOverride: color, action: act
        )
    }

    public static func webhookButton(
        col: Int, row: Int,
        label: String, subtitle: String = "WEBHOOK",
        icon: String = "svg:webhook", color: String = "#00CAFF",
        method: String = "POST",
        url: String,
        headersJSON: String = "",
        body: String = ""
    ) -> PadItem {
        var act = PadAction(type: .httpWebhook)
        act.webhookMethod = method
        act.webhookURL = url
        act.webhookHeadersJSON = headersJSON
        act.webhookBody = body
        return PadItem(
            col: col, row: row, colSpan: 1, rowSpan: 1,
            kind: .button, label: label, subtitle: subtitle,
            icon: icon, colorOverride: color, action: act
        )
    }

    public static let alexaWebhookLibrary = ShortcutLibraryTemplate(
        id: "alexa_webhooks_domotica",
        name: "Alexa & Webhooks HTTP (Voice Monkey / HA)",
        category: "Smart Home & IoT",
        icon: "🗣️",
        appPath: "",
        description: "Plantilla lista para disparar rutinas de Alexa y automatizaciones vía Webhook HTTP (Voice Monkey, Home Assistant /api/webhook y TriggerCMD) o scripts de HA",
        buildPage: { parentId in
            var items: [PadItem] = [
                widgetItem(col: 0, row: 0, colSpan: 3, rowSpan: 2, type: .homeAssistant),

                webhookButton(
                    col: 3, row: 0,
                    label: "Alexa Cine", subtitle: "VOICE MONKEY",
                    icon: "svg:film", color: "#00CAFF",
                    method: "GET",
                    url: "https://api-v2.voicemonkey.io/trigger?token=TU_TOKEN&device=rutina-modo-cine"
                ),
                webhookButton(
                    col: 4, row: 0,
                    label: "Alexa Noche", subtitle: "VOICE MONKEY",
                    icon: "svg:moon", color: "#6366F1",
                    method: "GET",
                    url: "https://api-v2.voicemonkey.io/trigger?token=TU_TOKEN&device=rutina-buenas-noches"
                ),

                webhookButton(
                    col: 3, row: 1,
                    label: "HA Webhook", subtitle: "POST LOCAL",
                    icon: "svg:webhook", color: "#3DDC84",
                    method: "POST",
                    url: "http://homeassistant.local:8123/api/webhook/tacto_alexa_rutina",
                    headersJSON: "{\"Content-Type\":\"application/json\"}",
                    body: "{\"routine\":\"estudio\",\"announce\":\"Modo estudio activado\"}"
                ),
                webhookButton(
                    col: 4, row: 1,
                    label: "TriggerCMD", subtitle: "ALEXA SKILL",
                    icon: "svg:bolt", color: "#F59E0B",
                    method: "POST",
                    url: "https://www.triggercmd.com/api/run/triggerSave",
                    headersJSON: "{\"Authorization\":\"Bearer TU_TOKEN_TRIGGERCMD\",\"Content-Type\":\"application/json\"}",
                    body: "{\"computer\":\"Mac\",\"trigger\":\"AlexaRutina\"}"
                ),

                haButton(col: 0, row: 2, label: "Script Alexa", subtitle: "HA SCRIPT", icon: "svg:sparkles", color: "#00CAFF", entityId: "script.alexa_modo_cine", op: .activateScene),
                haButton(col: 1, row: 2, label: "Aviso En Aire", subtitle: "HA ALEXA", icon: "svg:bell", color: "#FF3B1F", entityId: "script.alexa_aviso_grabando", op: .activateScene),
                haButton(col: 2, row: 2, label: "Luz Estudio", subtitle: "HA TOGGLE", icon: "svg:sun-up", color: "#FFB000", entityId: "light.estudio"),
                haButton(col: 3, row: 2, label: "Enchufe Setup", subtitle: "HA SWITCH", icon: "svg:power", color: "#3DDC84", entityId: "switch.enchufe_setup"),
                parentId != nil
                    ? backButton(col: 4, row: 2)
                    : haButton(col: 4, row: 2, label: "Apagar Casa", subtitle: "HA ESCENA", icon: "svg:moon", color: "#A855F7", entityId: "scene.apagar_todo", op: .activateScene)
            ]
            var page = PadPage(name: "Alexa & Webhooks", icon: "🗣️", parentId: parentId, columns: 5, rows: 3, items: items)
            page.crossPlatformAppSlug = "homeassistant"
            return page
        }
    )

    public static let obsStudioLibrary = ShortcutLibraryTemplate(
        id: "obs_studio_live",
        name: "OBS Studio (Stream & Escenas)",
        category: "Streaming & Video",
        icon: "🎥",
        appPath: "/Applications/OBS.app",
        description: "Auto-Perfil OBS WebSocket v5 (:4455): cambio de escenas, mostrar/ocultar fuentes, Directo, Grabación con cronómetro en vivo, Replay Buffer y CPU",
        buildPage: { parentId in
            var cpuItem: PadItem = {
                var act = PadAction(type: .launchApp)
                act.appName = "Activity Monitor"
                act.appPath = "/System/Applications/Utilities/Activity Monitor.app"
                var it = PadItem(col: 4, row: 2, kind: .button, label: "CPU · RAM", subtitle: "EN VIVO", icon: "svg:cpu", colorOverride: "#2EE6D6", action: act)
                it.liveBadgeMode = .cpuRam
                return it
            }()

            var items: [PadItem] = [
                widgetItem(col: 0, row: 0, colSpan: 3, rowSpan: 3, type: .obsStudio),

                obsButton(col: 3, row: 0, label: "Directo", subtitle: "STREAM", icon: "svg:wifi", color: "#FF3B1F", cmd: .toggleStream, liveBadge: .obsRecStream),
                obsButton(col: 4, row: 0, label: "Grabar", subtitle: "REC", icon: "svg:record", color: "#FF3B1F", cmd: .toggleRecord, liveBadge: .obsRecStream),

                obsButton(col: 3, row: 1, label: "Replay", subtitle: "CLIP", icon: "svg:save", color: "#FFB000", cmd: .saveReplayBuffer),
                obsButton(col: 4, row: 1, label: "Cam Virtual", subtitle: "OBS CAM", icon: "svg:video", color: "#B388FF", cmd: .toggleVirtualCam),

                mediaButton(col: 3, row: 2, label: "Micro", subtitle: "MUTE", icon: "svg:mic", color: "#FF3B1F", cmd: .muteMic),
                cpuItem
            ]
            if parentId != nil {
                items[4] = backButton(col: 3, row: 2)
            }
            var page = PadPage(
                name: "OBS Studio",
                icon: "🎥",
                parentId: parentId,
                columns: 5,
                rows: 3,
                autoSwitchAppPath: parentId == nil ? "/Applications/OBS.app" : nil,
                items: items
            )
            page.crossPlatformAppSlug = "obs"
            return page
        }
    )

    public static let homeAssistantLibrary = ShortcutLibraryTemplate(
        id: "home_assistant_domotica",
        name: "Home Assistant (Luces y Enchufes)",
        category: "Smart Home & IoT",
        icon: "💡",
        appPath: "",
        description: "Panel de domótica conectado a Home Assistant: luces con regulador de brillo, enchufes inteligentes y escenas de habitación con estado real",
        buildPage: { parentId in
            var items: [PadItem] = [
                widgetItem(col: 0, row: 0, colSpan: 3, rowSpan: 3, type: .homeAssistant),

                haButton(col: 3, row: 0, label: "Luz Estudio", subtitle: "TOGGLE", icon: "svg:sun-up", color: "#FFB000", entityId: "light.estudio"),
                haButton(col: 4, row: 0, label: "Luz Salón", subtitle: "TOGGLE", icon: "svg:sun-up", color: "#FFB000", entityId: "light.salon"),

                haButton(col: 3, row: 1, label: "Enchufe Setup", subtitle: "SWITCH", icon: "svg:power", color: "#3DDC84", entityId: "switch.enchufe_setup"),
                haButton(col: 4, row: 1, label: "Modo Cine", subtitle: "ESCENA", icon: "svg:film", color: "#B388FF", entityId: "scene.modo_cine", op: .activateScene),

                widgetItem(col: 3, row: 2, colSpan: 2, rowSpan: 1, type: .weather)
            ]
            if parentId != nil {
                items.append(backButton(col: 4, row: 2))
            }
            var page = PadPage(
                name: "Domótica",
                icon: "💡",
                parentId: parentId,
                columns: 5,
                rows: 3,
                items: items
            )
            page.crossPlatformAppSlug = "homeassistant"
            return page
        }
    )

    public static let agendaRemindersSiriLibrary = ShortcutLibraryTemplate(
        id: "agenda_reminders_siri",
        name: "Calendario, Recordatorios y Siri",
        category: "Productivity",
        icon: "📅",
        appPath: "/System/Applications/Calendar.app",
        description: "Tus próximos eventos de Calendario (con botón directo a Zoom/Meet/Teams), checklist interactivo de Recordatorios de macOS, Atajos de Siri y CPU/RAM en vivo",
        buildPage: { parentId in
            var siriBtn: PadItem = {
                let firstShortcut = MacSystemEngine.shared.listMacShortcuts().first ?? ""
                var act = PadAction(type: .runShortcut)
                act.shortcutName = firstShortcut
                var holdAct = PadAction(type: .launchApp)
                holdAct.appName = "Shortcuts"
                holdAct.appPath = "/System/Applications/Shortcuts.app"
                var item = PadItem(
                    col: 4, row: 0, kind: .button,
                    label: firstShortcut.isEmpty ? "Atajo Siri" : String(firstShortcut.prefix(12)),
                    subtitle: "ATAJOS",
                    icon: "svg:sparkles",
                    colorOverride: "#B388FF",
                    action: act
                )
                item.holdAction = holdAct
                item.holdLabel = "Abrir Shortcuts"
                return item
            }()

            var cpuKey: PadItem = {
                var act = PadAction(type: .launchApp)
                act.appName = "Activity Monitor"
                act.appPath = "/System/Applications/Utilities/Activity Monitor.app"
                var it = PadItem(col: 4, row: 1, kind: .button, label: "CPU · RAM", subtitle: "MONITOR", icon: "svg:cpu", colorOverride: "#2EE6D6", action: act)
                it.liveBadgeMode = .cpuRam
                return it
            }()

            var openShortcutsApp: PadItem = {
                let hasObsidian = FileManager.default.fileExists(atPath: "/Applications/Obsidian.app")
                var noteAct = PadAction(type: .quickNote)
                noteAct.noteTarget = hasObsidian ? "obsidian" : "appleNotes"
                var holdNote = PadAction(type: .quickNote)
                holdNote.noteTarget = hasObsidian ? "appleNotes" : "obsidian"
                var item = PadItem(
                    col: 4, row: 2, kind: .button,
                    label: "Nota / Voz",
                    subtitle: hasObsidian ? "OBSIDIAN" : "NOTAS MAC",
                    icon: "svg:pen",
                    colorOverride: "#0A84FF",
                    action: noteAct
                )
                item.holdAction = holdNote
                item.holdLabel = hasObsidian ? "Notas de Apple" : "Obsidian"
                return item
            }()

            var items: [PadItem] = [
                widgetItem(col: 0, row: 0, colSpan: 2, rowSpan: 3, type: .calendarAgenda),
                widgetItem(col: 2, row: 0, colSpan: 2, rowSpan: 3, type: .macReminders),
                siriBtn,
                cpuKey,
                openShortcutsApp
            ]
            if parentId != nil {
                items[4] = backButton(col: 4, row: 2)
            }
            return PadPage(
                name: "Agenda y Siri",
                icon: "📅",
                parentId: parentId,
                columns: 5,
                rows: 3,
                items: items
            )
        }
    )

    public static let spotifyYouTubeLibrary = ShortcutLibraryTemplate(
        id: "spotify_youtube_studio",
        name: "Spotify & YouTube Studio",
        category: "Media & Audio",
        icon: "🎵",
        appPath: "/Applications/Spotify.app",
        description: "Control directo de Spotify (Play, Siguiente, Aleatorio, Repetir, Volumen propio) y YouTube en navegador (Salto ±10s, Subtítulos, Teatro, Velocidad)",
        buildPage: { parentId in
            var openSpotify = PadAction(type: .launchApp)
            openSpotify.appName = "Spotify"
            openSpotify.appPath = "/Applications/Spotify.app"

            var openYT = PadAction(type: .openURL)
            openYT.urlOrPath = "https://www.youtube.com"

            var openYTMusic = PadAction(type: .openURL)
            openYTMusic.urlOrPath = "https://music.youtube.com"

            var items: [PadItem] = [
                widgetItem(col: 0, row: 0, colSpan: 4, rowSpan: 2, type: .mediaHub),
                widgetItem(col: 4, row: 0, colSpan: 1, rowSpan: 3, type: .volume),

                PadItem(col: 0, row: 2, kind: .button, label: "Spotify", subtitle: "ABRIR APP", icon: "app:/Applications/Spotify.app", colorOverride: "#1ED760", action: openSpotify),
                PadItem(col: 1, row: 2, kind: .button, label: "YouTube", subtitle: "ABRIR WEB", icon: "svg:video", colorOverride: "#FF3B1F", action: openYT),
                PadItem(col: 2, row: 2, kind: .button, label: "YT Music", subtitle: "MÚSICA WEB", icon: "svg:music", colorOverride: "#FF4D2A", action: openYTMusic),
                PadItem(col: 3, row: 2, kind: .button, label: "Salida Audio", subtitle: "CAMBIAR ↻", icon: "svg:headphones", colorOverride: "#2EE6D6", action: PadAction(type: .switchAudioOutput))
            ]
            if parentId != nil {
                items[2] = backButton(col: 0, row: 2)
            }
            var page = PadPage(
                name: "Spotify & YT",
                icon: "🎵",
                parentId: parentId,
                columns: 5,
                rows: 3,
                items: items
            )
            page.crossPlatformAppSlug = "spotify"
            return page
        }
    )

    public static let photoCraftLibrary = ShortcutLibraryTemplate(
        id: "photocraft",
        name: "PhotoCraft",
        category: "Photo & Design",
        icon: "🎨",
        appPath: "/Applications/PhotoCraft.app",
        description: "15 botones para PhotoCraft (compatible con Tacto-linux photo-editor): herramientas, capas, niveles, curvas, guardar y exportar",
        buildPage: { parentId in
            let pcPath = "/Applications/PhotoCraft.app"
            let targetPath = FileManager.default.fileExists(atPath: pcPath) ? pcPath : ""

            let firstTile: PadItem = (parentId != nil)
                ? backButton(col: 0, row: 0)
                : shortcutButton(col: 0, row: 0, label: "Mover", subtitle: "V", icon: "svg:grid", color: "#38BDF8", key: "v", targetAppPath: targetPath)

            let items: [PadItem] = [
                firstTile,
                shortcutButton(col: 1, row: 0, label: "Pincel", subtitle: "B", icon: "svg:pen", color: "#3B82F6", key: "b", targetAppPath: targetPath),
                shortcutButton(col: 2, row: 0, label: "Borrador", subtitle: "E", icon: "svg:wand", key: "e", targetAppPath: targetPath),
                shortcutButton(col: 3, row: 0, label: "Lazo", subtitle: "L", icon: "svg:scissors", key: "l", targetAppPath: targetPath),
                shortcutButton(col: 4, row: 0, label: "Varita", subtitle: "W", icon: "svg:sparkles", key: "w", targetAppPath: targetPath),

                shortcutButton(col: 0, row: 1, label: "Cuentagotas", subtitle: "I", icon: "svg:palette", key: "i", targetAppPath: targetPath),
                shortcutButton(col: 1, row: 1, label: "Texto", subtitle: "T", icon: "svg:type", key: "t", targetAppPath: targetPath),
                shortcutButton(col: 2, row: 1, label: "Recortar", subtitle: "C", icon: "svg:crop", key: "c", targetAppPath: targetPath),
                shortcutButton(col: 3, row: 1, label: "Niveles", subtitle: "⌘L", icon: "svg:sliders", key: "l", modifiers: ["cmd"], targetAppPath: targetPath),
                shortcutButton(col: 4, row: 1, label: "Curvas", subtitle: "⌘M", icon: "svg:activity", color: "#F59E0B", key: "m", modifiers: ["cmd"], targetAppPath: targetPath),

                shortcutButton(col: 0, row: 2, label: "Deshacer", subtitle: "⌘Z", icon: "svg:undo", key: "z", modifiers: ["cmd"], targetAppPath: targetPath),
                shortcutButton(col: 1, row: 2, label: "Rehacer", subtitle: "⇧⌘Z", icon: "svg:redo", key: "z", modifiers: ["cmd", "shift"], targetAppPath: targetPath),
                shortcutButton(col: 2, row: 2, label: "Nueva Capa", subtitle: "⇧⌘N", icon: "svg:layers", key: "n", modifiers: ["cmd", "shift"], targetAppPath: targetPath),
                shortcutButton(col: 3, row: 2, label: "Guardar", subtitle: "⌘S", icon: "svg:save", key: "s", modifiers: ["cmd"], targetAppPath: targetPath),
                shortcutButton(col: 4, row: 2, label: "Exportar", subtitle: "⇧⌘E", icon: "svg:export", color: "#10B981", key: "e", modifiers: ["cmd", "shift"], targetAppPath: targetPath)
            ]
            var page = PadPage(name: "PhotoCraft", icon: "🎨", parentId: parentId, columns: 5, rows: 3, autoSwitchAppPath: parentId == nil ? pcPath : nil, items: items)
            page.crossPlatformAppSlug = "photo-editor"
            return page
        }
    )

    public static let liveMonitorLibrary = ShortcutLibraryTemplate(
        id: "live_monitor",
        name: "Monitor Mac en Vivo",
        category: "Pantalla Remota",
        icon: "🖥️",
        description: "Ve y controla tus 2 monitores del Mac en tiempo real desde la tablet o el móvil con zoom, clic táctil y volumen",
        buildPage: { parentId in
            let mirror = widgetItem(col: 0, row: 0, colSpan: 4, rowSpan: 3, type: .screenMirror, label: "Monitor en Vivo")
            let items: [PadItem] = [
                mirror,
                widgetItem(col: 4, row: 0, colSpan: 1, rowSpan: 3, type: .volume)
            ]
            return PadPage(name: "Monitor", icon: "🖥️", parentId: parentId, columns: 5, rows: 3, items: items)
        }
    )

    public static let qbittorrentLibrary = ShortcutLibraryTemplate(
        id: "qbittorrent_live",
        name: "qBittorrent en Vivo",
        category: "Descargas & Red",
        icon: "⬇️",
        appPath: "/Applications/qbittorrent.app",
        description: "Velocímetro ↓/↑ en tiempo real, torrents activos con %, Modo Tortuga, Pausar/Reanudar y añadir Magnets",
        buildPage: { parentId in
            let qbitW = widgetItem(col: 0, row: 0, colSpan: 3, rowSpan: 3, type: .qbittorrent, label: "qBittorrent")
            let items: [PadItem] = [
                qbitW,
                qbitButton(col: 3, row: 0, label: "Modo Tortuga", subtitle: "VEL. SÍ/NO", icon: "svg:turtle", color: "#3DDC84", cmd: .toggleAltSpeed),
                qbitButton(col: 3, row: 1, label: "Pausar Todo", subtitle: "STOP ALL", icon: "svg:pause", color: "#F59E0B", cmd: .pauseAll),
                qbitButton(col: 3, row: 2, label: "Reanudar Todo", subtitle: "START ALL", icon: "svg:play", color: "#10B981", cmd: .resumeAll),

                qbitButton(col: 4, row: 0, label: "Pegar Magnet", subtitle: "PORTAPAPEL.", icon: "svg:magnet", color: "#38BDF8", cmd: .addClipboardMagnet),
                systemButton(col: 4, row: 1, label: "Auto→Plex", subtitle: "SCAN 100%", icon: "svg:refresh", color: "#3DDC84", cmd: .toggleAutoPlexScan),
                parentId != nil
                    ? backButton(col: 4, row: 2)
                    : systemButton(col: 4, row: 2, label: "Fin→Dormir", subtitle: "AL ACABAR", icon: "svg:moon", cmd: .toggleSleepOnDownloadsDone)
            ]
            var page = PadPage(name: "qBittorrent", icon: "⬇️", parentId: parentId, columns: 5, rows: 3, items: items)
            page.crossPlatformAppSlug = "qbittorrent"
            return page
        }
    )

    public static let disksAndDropLibrary = ShortcutLibraryTemplate(
        id: "disks_drop_hub",
        name: "Discos, Drop & Pantallas",
        category: "Servidor & Archivos",
        icon: "💾",
        description: "Discos duros y espacio libre, subir .torrent/fotos del móvil, buscador Spotlight, brillo de monitores y Sleep Timer",
        buildPage: { parentId in
            let disksW = widgetItem(col: 0, row: 0, colSpan: 3, rowSpan: 2, type: .storageDisks, label: "Discos Mac")
            let dimmerW = widgetItem(col: 0, row: 2, colSpan: 2, rowSpan: 1, type: .monitorDimmer, label: "Brillo Monitores")
            let dropW = widgetItem(col: 3, row: 0, colSpan: 2, rowSpan: 3, type: .dropAndSearch, label: "Tacto Drop & Buscar")

            let items: [PadItem] = [
                disksW,
                dimmerW,
                parentId != nil
                    ? backButton(col: 2, row: 2)
                    : systemButton(col: 2, row: 2, label: "Sleep Cine", subtitle: "TEMPORIZ.", icon: "svg:timer", color: "#FFB000", cmd: .cycleSleepTimer),
                dropW
            ]
            return PadPage(name: "Discos & Drop", icon: "💾", parentId: parentId, columns: 5, rows: 3, items: items)
        }
    )

    public static let plexCinemaLibrary = ShortcutLibraryTemplate(
        id: "plex_cinema",
        name: "Plex & Modo Cine",
        category: "Multimedia & Cine",
        icon: "🍿",
        appPath: "/Applications/Plex Media Server.app",
        description: "Sesiones activas de tu Plex Server, Escanear Bibliotecas con 1 toque, Modo Cine y mando completo",
        buildPage: { parentId in
            let plexW = widgetItem(col: 0, row: 0, colSpan: 3, rowSpan: 2, type: .plexNowPlaying, label: "Plex Server")
            let items: [PadItem] = [
                plexW,
                plexButton(col: 3, row: 0, label: "Modo Cine", subtitle: "TORTUGA+PLEX", icon: "svg:film", color: "#FFB000", cmd: .cinemaMode),
                plexButton(col: 3, row: 1, label: "Escanear Plex", subtitle: "BIBLIOTECAS", icon: "svg:refresh", color: "#3DDC84", cmd: .scanAllLibraries),

                plexButton(col: 0, row: 2, label: "−10 seg", subtitle: "ATRÁS", icon: "svg:prev", cmd: .skipBack10),
                mediaButton(col: 1, row: 2, label: "Play/Pausa", subtitle: "PLEX", icon: "svg:play", color: "#FFB000", cmd: .playPause),
                plexButton(col: 2, row: 2, label: "+30 seg", subtitle: "SALTAR", icon: "svg:next", cmd: .skipForward30),
                plexButton(col: 3, row: 2, label: "Subtítulos", subtitle: "AUDIO / SUB", icon: "svg:chat", cmd: .toggleSubtitles),

                widgetItem(col: 4, row: 0, colSpan: 1, rowSpan: 3, type: .volume)
            ]
            var page = PadPage(name: "Plex & Cine", icon: "🍿", parentId: parentId, columns: 5, rows: 3, items: items)
            page.crossPlatformAppSlug = "plex"
            return page
        }
    )

    public static let sofaTrackpadLibrary = ShortcutLibraryTemplate(
        id: "sofa_trackpad",
        name: "Trackpad & Mando Sofá",
        category: "Control Remoto",
        icon: "🖱️",
        appPath: "/Applications/Plex.app",
        description: "Trackpad multitáctil en vivo + Teclado remoto para buscar pelis/series, pantalla completa y fader de volumen",
        buildPage: { parentId in
            var tpWidget = WidgetConfig(type: .remoteTrackpad)
            tpWidget.effectiveTrackpadSensitivity = 1.6
            let tpItem = PadItem(col: 0, row: 0, colSpan: 3, rowSpan: 3, kind: .widget, label: "Trackpad Remoto", icon: "svg:trackpad", widget: tpWidget)

            let items: [PadItem] = [
                tpItem,
                mediaButton(col: 3, row: 0, label: "Play/Pausa", subtitle: "MEDIA", icon: "svg:play", color: "#10B981", cmd: .playPause),
                shortcutButton(col: 3, row: 1, label: "Pantalla Comp.", subtitle: "⌃⌘F", icon: "svg:fullscreen", color: "#38BDF8", key: "f", modifiers: ["ctrl", "cmd"]),
                parentId != nil
                    ? backButton(col: 3, row: 2)
                    : shortcutButton(col: 3, row: 2, label: "Esc / Atrás", subtitle: "ESC", icon: "svg:back", key: "esc"),
                widgetItem(col: 4, row: 0, colSpan: 1, rowSpan: 3, type: .volume)
            ]
            return PadPage(name: "Trackpad", icon: "🖱️", parentId: parentId, columns: 5, rows: 3, items: items)
        }
    )

    public static let dialAndClipboardLibrary = ShortcutLibraryTemplate(
        id: "dial_clipboard",
        name: "Dial & Portapapeles",
        category: "Controlador Pro",
        icon: "🎛️",
        description: "Rueda giratoria Jog Dial (Pincel, Zoom, Volumen, Fotograma) + Historial del Portapapeles en vivo",
        buildPage: { parentId in
            var dialCfg = WidgetConfig(type: .rotaryDial)
            dialCfg.effectiveDialMode = "brush"
            let dialItem = PadItem(col: 0, row: 0, colSpan: 2, rowSpan: 2, kind: .widget, label: "Jog Dial", icon: "svg:dial", widget: dialCfg)
            let clipItem = widgetItem(col: 2, row: 0, colSpan: 2, rowSpan: 3, type: .clipboardHistory, label: "Portapapeles")

            let items: [PadItem] = [
                dialItem,
                parentId != nil
                    ? backButton(col: 0, row: 2)
                    : shortcutButton(col: 0, row: 2, label: "Deshacer", subtitle: "⌘Z", icon: "svg:undo", key: "z", modifiers: ["cmd"]),
                shortcutButton(col: 1, row: 2, label: "Rehacer", subtitle: "⇧⌘Z", icon: "svg:redo", key: "z", modifiers: ["cmd", "shift"]),
                clipItem,
                widgetItem(col: 4, row: 0, colSpan: 1, rowSpan: 3, type: .volume)
            ]
            return PadPage(name: "Dial & Clips", icon: "🎛️", parentId: parentId, columns: 5, rows: 3, items: items)
        }
    )

    public static let windowManagerLibrary = ShortcutLibraryTemplate(
        id: "window_manager",
        name: "Gestor de Ventanas",
        category: "macOS Pro",
        icon: "🪟",
        description: "15 botones para gestión de ventanas y escritorios (compatible con Tacto-linux windows): mitades, maximizar, 4 cuartos, centrar 75%, otro monitor y espacios",
        buildPage: { parentId in
            let items: [PadItem] = [
                windowButton(col: 0, row: 0, label: "Sup. Izq.", subtitle: "25% ↖", icon: "svg:grid", cmd: .topLeft),
                windowButton(col: 1, row: 0, label: "Mitad Sup.", subtitle: "50% ↑", icon: "svg:sidebar", cmd: .topHalf),
                windowButton(col: 2, row: 0, label: "Sup. Der.", subtitle: "25% ↗", icon: "svg:grid", cmd: .topRight),
                windowButton(col: 3, row: 0, label: "Otro Monitor", subtitle: "PANTALLA", icon: "svg:share", color: "#A855F7", cmd: .nextDisplay),
                windowButton(col: 4, row: 0, label: "Centrar 75%", subtitle: "75% CENTRO", icon: "svg:fullscreen", color: "#F59E0B", cmd: .center75),

                windowButton(col: 0, row: 1, label: "Mitad Izq.", subtitle: "50% ←", icon: "svg:win-left", color: "#38BDF8", cmd: .leftHalf),
                windowButton(col: 1, row: 1, label: "Maximizar", subtitle: "100%", icon: "svg:win-max", color: "#10B981", cmd: .maximize),
                windowButton(col: 2, row: 1, label: "Mitad Der.", subtitle: "→ 50%", icon: "svg:win-right", color: "#38BDF8", cmd: .rightHalf),
                shortcutButton(col: 3, row: 1, label: "Espacio Ant.", subtitle: "⌃←", icon: "svg:prev", key: "left", modifiers: ["ctrl"]),
                shortcutButton(col: 4, row: 1, label: "Espacio Sig.", subtitle: "⌃→", icon: "svg:next", key: "right", modifiers: ["ctrl"]),

                parentId != nil
                    ? backButton(col: 0, row: 2)
                    : windowButton(col: 0, row: 2, label: "Inf. Izq.", subtitle: "25% ↙", icon: "svg:grid", cmd: .bottomLeft),
                windowButton(col: 1, row: 2, label: "Mitad Inf.", subtitle: "50% ↓", icon: "svg:sidebar", cmd: .bottomHalf),
                windowButton(col: 2, row: 2, label: "Inf. Der.", subtitle: "25% ↘", icon: "svg:grid", cmd: .bottomRight),
                systemButton(col: 3, row: 2, label: "Mission Ctrl", subtitle: "ESPACIOS", icon: "svg:apps", cmd: .missionControl),
                shortcutButton(col: 4, row: 2, label: "Cerrar Vent.", subtitle: "⌘W", icon: "svg:trash", color: "#EF4444", key: "w", modifiers: ["cmd"])
            ]
            var page = PadPage(name: "Ventanas", icon: "🪟", parentId: parentId, columns: 5, rows: 3, items: items)
            page.crossPlatformAppSlug = "windows"
            return page
        }
    )

    public static let affinityLibrary = ShortcutLibraryTemplate(
        id: "affinity",
        name: "Affinity",
        category: "Photo & Design",
        icon: "💠",
        appPath: "/Applications/Affinity.app",
        description: "Herramientas, capas, transformación, pinceles y exportación vinculados a tu Affinity.app",
        buildPage: { parentId in
            let afPath = "/Applications/Affinity.app"
            var launchAF = PadAction(type: .launchApp)
            launchAF.appName = "Affinity"
            launchAF.appPath = afPath
            let items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : PadItem(col: 0, row: 0, kind: .button, label: "Affinity", subtitle: "ABRIR APP", icon: "app:\(afPath)", action: launchAF),
                shortcutButton(col: 1, row: 0, label: "Mover", subtitle: "V", icon: "svg:grid", key: "v", targetAppPath: afPath),
                shortcutButton(col: 2, row: 0, label: "Pincel", subtitle: "B", icon: "svg:pen", key: "b", targetAppPath: afPath),
                shortcutButton(col: 3, row: 0, label: "Pluma", subtitle: "P", icon: "svg:wand", key: "p", targetAppPath: afPath),
                shortcutButton(col: 4, row: 0, label: "Recortar", subtitle: "C", icon: "svg:crop", key: "c", targetAppPath: afPath),

                shortcutButton(col: 0, row: 1, label: "Niveles", subtitle: "⌘L", icon: "svg:sliders", key: "l", modifiers: ["cmd"], targetAppPath: afPath),
                shortcutButton(col: 1, row: 1, label: "Curvas", subtitle: "⌘M", icon: "svg:activity", key: "m", modifiers: ["cmd"], targetAppPath: afPath),
                shortcutButton(col: 2, row: 1, label: "Dup. Capa", subtitle: "⌘J", icon: "svg:copy", key: "j", modifiers: ["cmd"], targetAppPath: afPath),
                shortcutButton(col: 3, row: 1, label: "Agrupar", subtitle: "⌘G", icon: "svg:layers", key: "g", modifiers: ["cmd"], targetAppPath: afPath),
                shortcutButton(col: 4, row: 1, label: "Deselec.", subtitle: "⌘D", icon: "svg:trash", key: "d", modifiers: ["cmd"], targetAppPath: afPath),

                shortcutButton(col: 0, row: 2, label: "Pincel −", subtitle: "[", icon: "svg:sun-down", key: "[", targetAppPath: afPath),
                shortcutButton(col: 1, row: 2, label: "Pincel +", subtitle: "]", icon: "svg:sun-up", key: "]", targetAppPath: afPath),
                shortcutButton(col: 2, row: 2, label: "Encajar", subtitle: "⌘0", icon: "svg:fullscreen", key: "0", modifiers: ["cmd"], targetAppPath: afPath),
                shortcutButton(col: 3, row: 2, label: "Deshacer", subtitle: "⌘Z", icon: "svg:undo", key: "z", modifiers: ["cmd"], targetAppPath: afPath),
                shortcutButton(col: 4, row: 2, label: "Exportar", subtitle: "⌥⇧⌘S", icon: "svg:export", color: "#10B981", key: "s", modifiers: ["cmd", "opt", "shift"], targetAppPath: afPath)
            ]
            var page = PadPage(name: "Affinity", icon: "💠", parentId: parentId, columns: 5, rows: 3, autoSwitchAppPath: parentId == nil ? afPath : nil, items: items)
            page.crossPlatformAppSlug = "photo-editor"
            return page
        }
    )

    public static let obsidianLibrary = ShortcutLibraryTemplate(
        id: "obsidian",
        name: "Obsidian Notas",
        category: "Productivity",
        icon: "💎",
        appPath: "/Applications/Obsidian.app",
        description: "15 botones para Obsidian (compatible con Tacto-linux obsidian): Nueva nota, Buscar, Comandos, Bóveda, Grafo, Lectura, Dividir, Formato y Propiedades",
        buildPage: { parentId in
            let obPath = "/Applications/Obsidian.app"
            let targetPath = FileManager.default.fileExists(atPath: obPath) ? obPath : ""
            let items: [PadItem] = [
                parentId != nil
                    ? backButton(col: 0, row: 0)
                    : shortcutButton(col: 0, row: 0, label: "Nueva Nota", subtitle: "⌘N", icon: "svg:plus", color: "#A855F7", key: "n", modifiers: ["cmd"], targetAppPath: targetPath),
                shortcutButton(col: 1, row: 0, label: "Buscar Nota", subtitle: "⌘O", icon: "svg:search", color: "#38BDF8", key: "o", modifiers: ["cmd"], targetAppPath: targetPath),
                shortcutButton(col: 2, row: 0, label: "Comandos", subtitle: "⌘P", icon: "svg:terminal", key: "p", modifiers: ["cmd"], targetAppPath: targetPath),
                shortcutButton(col: 3, row: 0, label: "En Bóveda", subtitle: "⇧⌘F", icon: "svg:search", key: "f", modifiers: ["cmd", "shift"], targetAppPath: targetPath),
                shortcutButton(col: 4, row: 0, label: "Vista Grafo", subtitle: "⌘G", icon: "svg:git", color: "#10B981", key: "g", modifiers: ["cmd"], targetAppPath: targetPath),

                shortcutButton(col: 0, row: 1, label: "Vista Lect.", subtitle: "⌘E", icon: "svg:book", key: "e", modifiers: ["cmd"], targetAppPath: targetPath),
                shortcutButton(col: 1, row: 1, label: "Dividir", subtitle: "⌘\\", icon: "svg:grid", key: "\\", modifiers: ["cmd"], targetAppPath: targetPath),
                shortcutButton(col: 2, row: 1, label: "Volver", subtitle: "⌥⌘←", icon: "svg:back", key: "left", modifiers: ["cmd", "opt"], targetAppPath: targetPath),
                shortcutButton(col: 3, row: 1, label: "Adelante", subtitle: "⌥⌘→", icon: "svg:next", key: "right", modifiers: ["cmd", "opt"], targetAppPath: targetPath),
                shortcutButton(col: 4, row: 1, label: "Cerrar", subtitle: "⌘W", icon: "svg:trash", key: "w", modifiers: ["cmd"], targetAppPath: targetPath),

                shortcutButton(col: 0, row: 2, label: "Negrita", subtitle: "⌘B", icon: "svg:type", key: "b", modifiers: ["cmd"], targetAppPath: targetPath),
                shortcutButton(col: 1, row: 2, label: "Cursiva", subtitle: "⌘I", icon: "svg:pen", key: "i", modifiers: ["cmd"], targetAppPath: targetPath),
                shortcutButton(col: 2, row: 2, label: "Enlace", subtitle: "⌘K", icon: "svg:link", key: "k", modifiers: ["cmd"], targetAppPath: targetPath),
                shortcutButton(col: 3, row: 2, label: "Checklist", subtitle: "⌘L", icon: "svg:flag", key: "l", modifiers: ["cmd"], targetAppPath: targetPath),
                shortcutButton(col: 4, row: 2, label: "Propiedades", subtitle: "⌘;", icon: "svg:sliders", key: ";", modifiers: ["cmd"], targetAppPath: targetPath)
            ]
            var page = PadPage(name: "Obsidian Notas", icon: "💎", parentId: parentId, columns: 5, rows: 3, autoSwitchAppPath: parentId == nil ? obPath : nil, items: items)
            page.crossPlatformAppSlug = "obsidian"
            return page
        }
    )

    public static let meetingsUnifiedLibrary = ShortcutLibraryTemplate(
        id: "meetings_unified",
        name: "Reuniones: Meet / Zoom / Discord",
        category: "Meetings",
        icon: "📞",
        appPath: "/Applications/zoom.us.app",
        description: "15 botones universales para videollamadas en Meet, Zoom y Discord (compatible con Tacto-linux meetings): micro global y en app, cámara, compartir, mano, chat, grabar y capturas",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil
                    ? backButton(col: 0, row: 0)
                    : mediaButton(col: 0, row: 0, label: "Micro Mac", subtitle: "MUTE", icon: "svg:mic", color: "#EF4444", cmd: .muteMic),
                mediaButton(col: 1, row: 0, label: "Silenciar", subtitle: "AUDIO", icon: "svg:vol-mute", cmd: .muteOutput),
                mediaButton(col: 2, row: 0, label: "Volumen −", subtitle: "VOL −", icon: "svg:vol", cmd: .volumeDown),
                mediaButton(col: 3, row: 0, label: "Volumen +", subtitle: "VOL +", icon: "svg:vol", cmd: .volumeUp),
                mediaButton(col: 4, row: 0, label: "Play/Pausa", subtitle: "MEDIA", icon: "svg:play", cmd: .playPause),

                shortcutButton(col: 0, row: 1, label: "Cámara", subtitle: "⇧⌘V", icon: "svg:video", color: "#3B82F6", key: "v", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 1, row: 1, label: "Compartir", subtitle: "⇧⌘S", icon: "svg:share", color: "#10B981", key: "s", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 2, row: 1, label: "Mano", subtitle: "⌥Y", icon: "svg:hand", color: "#F59E0B", key: "y", modifiers: ["opt"]),
                shortcutButton(col: 3, row: 1, label: "Chat", subtitle: "⇧⌘H", icon: "svg:chat", key: "h", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 4, row: 1, label: "Participantes", subtitle: "⌥U", icon: "svg:users", key: "u", modifiers: ["opt"]),

                shortcutButton(col: 0, row: 2, label: "Meet Micro", subtitle: "⌘D", icon: "svg:mic-off", color: "#EF4444", key: "d", modifiers: ["cmd"]),
                shortcutButton(col: 1, row: 2, label: "Grabar", subtitle: "⇧⌘R", icon: "svg:record", color: "#DC2626", key: "r", modifiers: ["cmd", "shift"]),
                systemButton(col: 2, row: 2, label: "Captura", subtitle: "SELECCIÓN", icon: "svg:camera", cmd: .screenshotInteractive),
                systemButton(col: 3, row: 2, label: "Clip Shot", subtitle: "PORTAPAPEL.", icon: "svg:clipboard", cmd: .screenshotClipboard),
                shortcutButton(col: 4, row: 2, label: "Salir", subtitle: "⌘W", icon: "svg:phone-off", color: "#DC2626", key: "w", modifiers: ["cmd"])
            ]
            var page = PadPage(
                name: "Reuniones",
                icon: "📞",
                parentId: parentId,
                columns: 5,
                rows: 3,
                autoSwitchAppPath: parentId == nil ? "/Applications/zoom.us.app" : nil,
                items: items
            )
            page.crossPlatformAppSlug = "meetings"
            return page
        }
    )

    public static let zoomLibrary = ShortcutLibraryTemplate(
        id: "zoom",
        name: "Zoom Meetings",
        category: "Meetings",
        icon: "📹",
        description: "One-tap mute, camera, screen share, raise hand, record & leave for Zoom",
        buildPage: { parentId in
            var items: [PadItem] = []
            if parentId != nil {
                items.append(backButton(col: 0, row: 0))
            } else {
                items.append(mediaButton(col: 0, row: 0, label: "Sys Mic", subtitle: "Global Mute", icon: "🎙️", color: "#EF4444", cmd: .muteMic))
            }
            items.append(contentsOf: [
                shortcutButton(col: 1, row: 0, label: "Mute Audio", subtitle: "⇧⌘A", icon: "🔇", color: "#EF4444", key: "a", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 2, row: 0, label: "Video On/Off", subtitle: "⇧⌘V", icon: "📷", color: "#3B82F6", key: "v", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 3, row: 0, label: "Share Screen", subtitle: "⇧⌘S", icon: "🖥️", color: "#10B981", key: "s", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 4, row: 0, label: "Raise Hand", subtitle: "⌥Y", icon: "✋", color: "#F59E0B", key: "y", modifiers: ["opt"]),

                shortcutButton(col: 0, row: 1, label: "Toggle Chat", subtitle: "⇧⌘H", icon: "💬", key: "h", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 1, row: 1, label: "Participants", subtitle: "⌥U", icon: "👥", key: "u", modifiers: ["opt"]),
                shortcutButton(col: 2, row: 1, label: "Pause Share", subtitle: "⇧⌘T", icon: "⏸️", key: "t", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 3, row: 1, label: "Local Record", subtitle: "⇧⌘R", icon: "⏺️", color: "#DC2626", key: "r", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 4, row: 1, label: "Gallery View", subtitle: "⇧⌘W", icon: "⊞", key: "w", modifiers: ["cmd", "shift"]),

                widgetItem(col: 0, row: 2, colSpan: 2, rowSpan: 1, type: .volume),
                widgetItem(col: 2, row: 2, colSpan: 1, rowSpan: 1, type: .micLevel),
                shortcutButton(col: 3, row: 2, label: "Fullscreen", subtitle: "⇧⌘F", icon: "⛶", key: "f", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 4, row: 2, label: "Leave Call", subtitle: "⌘W", icon: "🚪", color: "#DC2626", key: "w", modifiers: ["cmd"])
            ])
            var page = PadPage(name: "Zoom", icon: "📹", parentId: parentId, columns: 5, rows: 3, items: items)
            page.crossPlatformAppSlug = "meetings"
            return page
        }
    )

    public static let googleMeetLibrary = ShortcutLibraryTemplate(
        id: "gmeet",
        name: "Google Meet",
        category: "Meetings",
        icon: "🟢",
        description: "Mic, camera, captions, raise hand, chat & people shortcuts for Google Meet",
        buildPage: { parentId in
            var items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : mediaButton(col: 0, row: 0, label: "Sys Mic", subtitle: "Hardware", icon: "🎙️", color: "#EF4444", cmd: .muteMic),
                shortcutButton(col: 1, row: 0, label: "Meet Mic", subtitle: "⌘D", icon: "🔇", color: "#EF4444", key: "d", modifiers: ["cmd"]),
                shortcutButton(col: 2, row: 0, label: "Meet Cam", subtitle: "⌘E", icon: "📷", color: "#10B981", key: "e", modifiers: ["cmd"]),
                shortcutButton(col: 3, row: 0, label: "Raise Hand", subtitle: "⌃⌘H", icon: "✋", color: "#F59E0B", key: "h", modifiers: ["ctrl", "cmd"]),
                shortcutButton(col: 4, row: 0, label: "Captions", subtitle: "C", icon: "💬", key: "c", modifiers: []),

                shortcutButton(col: 0, row: 1, label: "Chat Panel", subtitle: "⌃⌘C", icon: "🗨️", key: "c", modifiers: ["ctrl", "cmd"]),
                shortcutButton(col: 1, row: 1, label: "People", subtitle: "⌃⌘P", icon: "👥", key: "p", modifiers: ["ctrl", "cmd"]),
                shortcutButton(col: 2, row: 1, label: "Cam Preview", subtitle: "⌃⌘G", icon: "🪞", key: "g", modifiers: ["ctrl", "cmd"]),
                systemButton(col: 3, row: 1, label: "Clip Shot", subtitle: "Slide Grab", icon: "📸", cmd: .screenshotClipboard),
                systemButton(col: 4, row: 1, label: "Focus DND", subtitle: "No Alerts", icon: "🌙", cmd: .toggleFocusDND),

                widgetItem(col: 0, row: 2, colSpan: 2, rowSpan: 1, type: .volume),
                widgetItem(col: 2, row: 2, colSpan: 1, rowSpan: 1, type: .micLevel),
                widgetItem(col: 3, row: 2, colSpan: 2, rowSpan: 1, type: .timer)
            ]
            var page = PadPage(name: "Google Meet", icon: "🟢", parentId: parentId, columns: 5, rows: 3, items: items)
            page.crossPlatformAppSlug = "meetings"
            return page
        }
    )

    public static let teamsLibrary = ShortcutLibraryTemplate(
        id: "teams",
        name: "Microsoft Teams",
        category: "Meetings",
        icon: "🟣",
        description: "Mute, camera, screen sharing, background blur & hand raise for MS Teams",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : mediaButton(col: 0, row: 0, label: "Sys Mic", subtitle: "Hardware", icon: "🎙️", color: "#EF4444", cmd: .muteMic),
                shortcutButton(col: 1, row: 0, label: "Mute", subtitle: "⇧⌘M", icon: "🔇", color: "#EF4444", key: "m", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 2, row: 0, label: "Camera", subtitle: "⇧⌘O", icon: "📷", color: "#6366F1", key: "o", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 3, row: 0, label: "Share", subtitle: "⇧⌘E", icon: "🖥️", color: "#10B981", key: "e", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 4, row: 0, label: "Raise Hand", subtitle: "⇧⌘K", icon: "✋", color: "#F59E0B", key: "k", modifiers: ["cmd", "shift"]),

                shortcutButton(col: 0, row: 1, label: "Blur Bg", subtitle: "⇧⌘P", icon: "🌫️", key: "p", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 1, row: 1, label: "Accept Call", subtitle: "⇧⌘A", icon: "📞", color: "#10B981", key: "a", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 2, row: 1, label: "Decline", subtitle: "⇧⌘D", icon: "📵", color: "#DC2626", key: "d", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 3, row: 1, label: "Search", subtitle: "⌘E", icon: "🔍", key: "e", modifiers: ["cmd"]),
                shortcutButton(col: 4, row: 1, label: "Hang Up", subtitle: "⇧⌘H", icon: "🚪", color: "#DC2626", key: "h", modifiers: ["cmd", "shift"]),

                widgetItem(col: 0, row: 2, colSpan: 2, rowSpan: 1, type: .volume),
                widgetItem(col: 2, row: 2, colSpan: 1, rowSpan: 1, type: .micLevel),
                widgetItem(col: 3, row: 2, colSpan: 2, rowSpan: 1, type: .clock)
            ]
            var page = PadPage(name: "MS Teams", icon: "🟣", parentId: parentId, columns: 5, rows: 3, items: items)
            page.crossPlatformAppSlug = "meetings"
            return page
        }
    )

    public static let slackLibrary = ShortcutLibraryTemplate(
        id: "slack",
        name: "Slack / Discord / Teams",
        category: "Meetings",
        icon: "💬",
        appPath: "/Applications/Slack.app",
        description: "15 botones para Slack, Discord y Teams (compatible con Tacto-linux chat): micro, silenciar, buscador rápido, no leídos, menciones, DMs, canales, hilos y capturas",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil
                    ? backButton(col: 0, row: 0)
                    : mediaButton(col: 0, row: 0, label: "Micro", subtitle: "MUTE", icon: "svg:mic", color: "#EF4444", cmd: .muteMic),
                mediaButton(col: 1, row: 0, label: "Silenciar", subtitle: "AUDIO", icon: "svg:vol-mute", cmd: .muteOutput),
                shortcutButton(col: 2, row: 0, label: "Buscar", subtitle: "⌘K", icon: "svg:search", color: "#38BDF8", key: "k", modifiers: ["cmd"]),
                shortcutButton(col: 3, row: 0, label: "No Leídos", subtitle: "⇧⌘A", icon: "svg:bell", key: "a", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 4, row: 0, label: "Menciones", subtitle: "⇧⌘M", icon: "svg:mic-off", color: "#F59E0B", key: "m", modifiers: ["cmd", "shift"]),

                shortcutButton(col: 0, row: 1, label: "Mensajes DM", subtitle: "⇧⌘K", icon: "svg:chat", key: "k", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 1, row: 1, label: "Canal Ant.", subtitle: "⌥↑", icon: "svg:prev", key: "up", modifiers: ["opt"]),
                shortcutButton(col: 2, row: 1, label: "Canal Sig.", subtitle: "⌥↓", icon: "svg:next", key: "down", modifiers: ["opt"]),
                shortcutButton(col: 3, row: 1, label: "Marcar Leído", subtitle: "ESC", icon: "svg:flag", key: "esc"),
                shortcutButton(col: 4, row: 1, label: "Hilos", subtitle: "⇧⌘T", icon: "svg:layers", key: "t", modifiers: ["cmd", "shift"]),

                shortcutButton(col: 0, row: 2, label: "Buscar Aquí", subtitle: "⌘F", icon: "svg:search", key: "f", modifiers: ["cmd"]),
                shortcutButton(col: 1, row: 2, label: "Reacción", subtitle: "⇧⌘\\", icon: "svg:sparkles", color: "#10B981", key: "\\", modifiers: ["cmd", "shift"]),
                systemButton(col: 2, row: 2, label: "Captura", subtitle: "SELECCIÓN", icon: "svg:camera", cmd: .screenshotInteractive),
                systemButton(col: 3, row: 2, label: "Clip Shot", subtitle: "PORTAPAPEL.", icon: "svg:clipboard", cmd: .screenshotClipboard),
                shortcutButton(col: 4, row: 2, label: "Volver", subtitle: "⌘[", icon: "svg:back", key: "[", modifiers: ["cmd"])
            ]
            var page = PadPage(
                name: "Slack / Discord",
                icon: "💬",
                parentId: parentId,
                columns: 5,
                rows: 3,
                autoSwitchAppPath: parentId == nil ? "/Applications/Slack.app,/Applications/Discord.app" : nil,
                items: items
            )
            page.crossPlatformAppSlug = "chat"
            return page
        }
    )

    public static let lightroomLibrary = ShortcutLibraryTemplate(
        id: "lightroom",
        name: "Lightroom Classic",
        category: "Photo & Design",
        icon: "📷",
        description: "Culling flags, star ratings, Grid/Develop, Crop, Masking, Before/After & Export",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : shortcutButton(col: 0, row: 0, label: "Library Grid", subtitle: "G", icon: "⊞", key: "g"),
                shortcutButton(col: 1, row: 0, label: "Develop", subtitle: "D", icon: "🎚️", color: "#38BDF8", key: "d"),
                shortcutButton(col: 2, row: 0, label: "Crop", subtitle: "R", icon: "📐", key: "r"),
                shortcutButton(col: 3, row: 0, label: "Masking", subtitle: "K", icon: "🎭", key: "k"),
                shortcutButton(col: 4, row: 0, label: "Before/After", subtitle: "\\", icon: "🌗", key: "\\"),

                shortcutButton(col: 0, row: 1, label: "Pick Flag", subtitle: "P", icon: "🏳️", color: "#10B981", key: "p"),
                shortcutButton(col: 1, row: 1, label: "Reject", subtitle: "X", icon: "🗑️", color: "#EF4444", key: "x"),
                shortcutButton(col: 2, row: 1, label: "Unflag", subtitle: "U", icon: "⭕", key: "u"),
                shortcutButton(col: 3, row: 1, label: "Copy Edit", subtitle: "⇧⌘C", icon: "📋", key: "c", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 4, row: 1, label: "Paste Edit", subtitle: "⇧⌘V", icon: "📥", key: "v", modifiers: ["cmd", "shift"]),

                shortcutButton(col: 0, row: 2, label: "★★★", subtitle: "3 Stars", icon: "⭐", key: "3"),
                shortcutButton(col: 1, row: 2, label: "★★★★★", subtitle: "5 Stars", icon: "✨", color: "#F59E0B", key: "5"),
                shortcutButton(col: 2, row: 2, label: "Filtros", subtitle: "⌘L", icon: "svg:filter", key: "l", modifiers: ["cmd"]),
                shortcutButton(col: 3, row: 2, label: "Auto Tone", subtitle: "⌘U", icon: "svg:sparkles", key: "u", modifiers: ["cmd"]),
                shortcutButton(col: 4, row: 2, label: "Export", subtitle: "⇧⌘E", icon: "svg:export", color: "#3B82F6", key: "e", modifiers: ["cmd", "shift"])
            ]
            var page = PadPage(name: "Lightroom", icon: "📷", parentId: parentId, columns: 5, rows: 3, items: items)
            page.crossPlatformAppSlug = "photo-editor"
            return page
        }
    )

    public static let photoshopLibrary = ShortcutLibraryTemplate(
        id: "photoshop",
        name: "Adobe Photoshop",
        category: "Photo & Design",
        icon: "🎨",
        appPath: "/Applications/Adobe Photoshop 2026/Adobe Photoshop 2026.app",
        description: "Brush, Eraser, Lasso, Transform, Levels, Curves, Camera Raw & Export",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : shortcutButton(col: 0, row: 0, label: "Move", subtitle: "V", icon: "✥", key: "v"),
                shortcutButton(col: 1, row: 0, label: "Brush", subtitle: "B", icon: "🖌️", color: "#3B82F6", key: "b"),
                shortcutButton(col: 2, row: 0, label: "Eraser", subtitle: "E", icon: "🧼", key: "e"),
                shortcutButton(col: 3, row: 0, label: "Lasso", subtitle: "L", icon: "➰", key: "l"),
                shortcutButton(col: 4, row: 0, label: "Crop", subtitle: "C", icon: "📐", key: "c"),

                shortcutButton(col: 0, row: 1, label: "Brush -", subtitle: "[", icon: "🔉", key: "["),
                shortcutButton(col: 1, row: 1, label: "Brush +", subtitle: "]", icon: "🔊", key: "]"),
                shortcutButton(col: 2, row: 1, label: "Dup Layer", subtitle: "⌘J", icon: "📑", key: "j", modifiers: ["cmd"]),
                shortcutButton(col: 3, row: 1, label: "Transform", subtitle: "⌘T", icon: "⤡", key: "t", modifiers: ["cmd"]),
                shortcutButton(col: 4, row: 1, label: "Deselect", subtitle: "⌘D", icon: "⬜", key: "d", modifiers: ["cmd"]),

                shortcutButton(col: 0, row: 2, label: "Niveles", subtitle: "⌘L", icon: "svg:sliders", key: "l", modifiers: ["cmd"]),
                shortcutButton(col: 1, row: 2, label: "Curvas", subtitle: "⌘M", icon: "svg:activity", key: "m", modifiers: ["cmd"]),
                shortcutButton(col: 2, row: 2, label: "Tono / Sat", subtitle: "⌘U", icon: "svg:palette", key: "u", modifiers: ["cmd"]),
                shortcutButton(col: 3, row: 2, label: "Camera Raw", subtitle: "⇧⌘A", icon: "svg:camera", color: "#F59E0B", key: "a", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 4, row: 2, label: "Exportar", subtitle: "⌥⇧⌘W", icon: "svg:export", color: "#10B981", key: "w", modifiers: ["cmd", "opt", "shift"])
            ]
            var page = PadPage(name: "Photoshop", icon: "🎨", parentId: parentId, columns: 5, rows: 3, items: items)
            page.crossPlatformAppSlug = "photo-editor"
            return page
        }
    )

    public static let davinciResolveLibrary = ShortcutLibraryTemplate(
        id: "resolve",
        name: "DaVinci Resolve",
        category: "Video & Motion",
        icon: "🎞️",
        appPath: "/Applications/DaVinci Resolve/DaVinci Resolve.app",
        description: "Timeline editing, Razor Blade, Ripple Delete, Markers & Color Nodes",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : shortcutButton(col: 0, row: 0, label: "Select", subtitle: "A", icon: "↖️", key: "a"),
                shortcutButton(col: 1, row: 0, label: "Blade Mode", subtitle: "B", icon: "🪒", color: "#EF4444", key: "b"),
                shortcutButton(col: 2, row: 0, label: "Split Clip", subtitle: "⌘B", icon: "✂️", color: "#F59E0B", key: "b", modifiers: ["cmd"]),
                shortcutButton(col: 3, row: 0, label: "Ripple Del", subtitle: "⇧⌫", icon: "🗑️", key: "delete", modifiers: ["shift"]),
                shortcutButton(col: 4, row: 0, label: "Play / Stop", subtitle: "Space", icon: "⏯️", color: "#10B981", key: "space"),

                shortcutButton(col: 0, row: 1, label: "Mark In", subtitle: "I", icon: "⇥", key: "i"),
                shortcutButton(col: 1, row: 1, label: "Mark Out", subtitle: "O", icon: "⇤", key: "o"),
                shortcutButton(col: 2, row: 1, label: "Add Marker", subtitle: "M", icon: "📍", color: "#3B82F6", key: "m"),
                shortcutButton(col: 3, row: 1, label: "Disable Clip", subtitle: "D", icon: "🚫", key: "d"),
                shortcutButton(col: 4, row: 1, label: "Snapping", subtitle: "N", icon: "🧲", key: "n"),

                shortcutButton(col: 0, row: 2, label: "Edit Page", subtitle: "⇧4", icon: "🎬", key: "4", modifiers: ["shift"]),
                shortcutButton(col: 1, row: 2, label: "Color Page", subtitle: "⇧6", icon: "🌈", key: "6", modifiers: ["shift"]),
                shortcutButton(col: 2, row: 2, label: "Serial Node", subtitle: "⌥S", icon: "🔗", key: "s", modifiers: ["opt"]),
                shortcutButton(col: 3, row: 2, label: "Bypass Grade", subtitle: "⇧D", icon: "👁️", key: "d", modifiers: ["shift"]),
                shortcutButton(col: 4, row: 2, label: "Full Viewer", subtitle: "⇧F", icon: "⛶", key: "f", modifiers: ["shift"])
            ]
            var page = PadPage(name: "Resolve", icon: "🎞️", parentId: parentId, columns: 5, rows: 3, items: items)
            page.crossPlatformAppSlug = "davinci-resolve"
            return page
        }
    )

    public static let finalCutProLibrary = ShortcutLibraryTemplate(
        id: "fcp",
        name: "Final Cut Pro",
        category: "Video & Motion",
        icon: "🎬",
        description: "Magnetic timeline tools, Blade, Trim, Range, Gap clips & Master export",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : shortcutButton(col: 0, row: 0, label: "Select", subtitle: "A", icon: "↖️", key: "a"),
                shortcutButton(col: 1, row: 0, label: "BladeCut", subtitle: "⌘B", icon: "✂️", color: "#EF4444", key: "b", modifiers: ["cmd"]),
                shortcutButton(col: 2, row: 0, label: "Trim Tool", subtitle: "T", icon: "↔️", key: "t"),
                shortcutButton(col: 3, row: 0, label: "Position", subtitle: "P", icon: "📌", key: "p"),
                shortcutButton(col: 4, row: 0, label: "Play", subtitle: "Space", icon: "⏯️", color: "#10B981", key: "space"),

                shortcutButton(col: 0, row: 1, label: "Range", subtitle: "R", icon: "📏", key: "r"),
                shortcutButton(col: 1, row: 1, label: "Append", subtitle: "E", icon: "➕", key: "e"),
                shortcutButton(col: 2, row: 1, label: "Connect", subtitle: "Q", icon: "⬆️", key: "q"),
                shortcutButton(col: 3, row: 1, label: "Insert Gap", subtitle: "⌥W", icon: "⬛", key: "w", modifiers: ["opt"]),
                shortcutButton(col: 4, row: 1, label: "Marker", subtitle: "M", icon: "📍", color: "#3B82F6", key: "m"),

                shortcutButton(col: 0, row: 2, label: "Zoom Fit", subtitle: "⇧Z", icon: "🔍", key: "z", modifiers: ["shift"]),
                shortcutButton(col: 1, row: 2, label: "Snapping", subtitle: "N", icon: "🧲", key: "n"),
                shortcutButton(col: 2, row: 2, label: "Skimming", subtitle: "S", icon: "🎞️", key: "s"),
                shortcutButton(col: 3, row: 2, label: "Undo", subtitle: "⌘Z", icon: "↩️", key: "z", modifiers: ["cmd"]),
                shortcutButton(col: 4, row: 2, label: "Export", subtitle: "⌘E", icon: "📤", color: "#F59E0B", key: "e", modifiers: ["cmd"])
            ]
            return PadPage(name: "Final Cut Pro", icon: "🎬", parentId: parentId, columns: 5, rows: 3, items: items)
        }
    )

    public static let premiereProLibrary = ShortcutLibraryTemplate(
        id: "premiere",
        name: "Adobe Premiere Pro",
        category: "Video & Motion",
        icon: "🎥",
        description: "Razor, Add Edit, Ripple Delete, Track Forward, In/Out & Media Export",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : shortcutButton(col: 0, row: 0, label: "Selection", subtitle: "V", icon: "↖️", key: "v"),
                shortcutButton(col: 1, row: 0, label: "Razor Tool", subtitle: "C", icon: "🪒", color: "#EF4444", key: "c"),
                shortcutButton(col: 2, row: 0, label: "Add Edit", subtitle: "⌘K", icon: "✂️", color: "#F59E0B", key: "k", modifiers: ["cmd"]),
                shortcutButton(col: 3, row: 0, label: "Ripple Del", subtitle: "⇧⌫", icon: "🗑️", key: "delete", modifiers: ["shift"]),
                shortcutButton(col: 4, row: 0, label: "Play/Stop", subtitle: "Space", icon: "⏯️", color: "#10B981", key: "space"),

                shortcutButton(col: 0, row: 1, label: "Track Fwd", subtitle: "A", icon: "⏩", key: "a"),
                shortcutButton(col: 1, row: 1, label: "Mark In", subtitle: "I", icon: "⇥", key: "i"),
                shortcutButton(col: 2, row: 1, label: "Mark Out", subtitle: "O", icon: "⇤", key: "o"),
                shortcutButton(col: 3, row: 1, label: "Marker", subtitle: "M", icon: "📍", key: "m"),
                shortcutButton(col: 4, row: 1, label: "Snap", subtitle: "S", icon: "🧲", key: "s"),

                shortcutButton(col: 0, row: 2, label: "Zoom Out", subtitle: "-", icon: "➖", key: "-"),
                shortcutButton(col: 1, row: 2, label: "Zoom In", subtitle: "=", icon: "➕", key: "="),
                shortcutButton(col: 2, row: 2, label: "Fit Timeline", subtitle: "\\", icon: "↔️", key: "\\"),
                shortcutButton(col: 3, row: 2, label: "Save", subtitle: "⌘S", icon: "💾", key: "s", modifiers: ["cmd"]),
                shortcutButton(col: 4, row: 2, label: "Export", subtitle: "⌘M", icon: "📤", color: "#8B5CF6", key: "m", modifiers: ["cmd"])
            ]
            return PadPage(name: "Premiere Pro", icon: "🎥", parentId: parentId, columns: 5, rows: 3, items: items)
        }
    )

    public static let afterEffectsLibrary = ShortcutLibraryTemplate(
        id: "aftereffects",
        name: "After Effects",
        category: "Video & Motion",
        icon: "✨",
        description: "Transform properties (P/S/R/T/U), Split Layer, Easy Ease & Work Area",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : shortcutButton(col: 0, row: 0, label: "Keyframes", subtitle: "U", icon: "💎", color: "#8B5CF6", key: "u"),
                shortcutButton(col: 1, row: 0, label: "Position", subtitle: "P", icon: "✥", key: "p"),
                shortcutButton(col: 2, row: 0, label: "Scale", subtitle: "S", icon: "⤢", key: "s"),
                shortcutButton(col: 3, row: 0, label: "Rotation", subtitle: "R", icon: "🔄", key: "r"),
                shortcutButton(col: 4, row: 0, label: "Opacity", subtitle: "T", icon: "🌗", key: "t"),

                shortcutButton(col: 0, row: 1, label: "Easy Ease", subtitle: "F9", icon: "〰️", color: "#38BDF8", key: "f9"),
                shortcutButton(col: 1, row: 1, label: "Split Layer", subtitle: "⇧⌘D", icon: "✂️", color: "#F59E0B", key: "d", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 2, row: 1, label: "Pre-Comp", subtitle: "⇧⌘C", icon: "📦", key: "c", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 3, row: 1, label: "Work Start", subtitle: "B", icon: "⇥", key: "b"),
                shortcutButton(col: 4, row: 1, label: "Work End", subtitle: "N", icon: "⇤", key: "n"),

                shortcutButton(col: 0, row: 2, label: "RAM Preview", subtitle: "Space", icon: "▶️", color: "#10B981", key: "space"),
                shortcutButton(col: 1, row: 2, label: "New Solid", subtitle: "⌘Y", icon: "⬛", key: "y", modifiers: ["cmd"]),
                shortcutButton(col: 2, row: 2, label: "Effects", subtitle: "⌘5", icon: "🪄", key: "5", modifiers: ["cmd"]),
                shortcutButton(col: 3, row: 2, label: "Undo", subtitle: "⌘Z", icon: "↩️", key: "z", modifiers: ["cmd"]),
                shortcutButton(col: 4, row: 2, label: "Render Q", subtitle: "⌃⌘M", icon: "📤", key: "m", modifiers: ["ctrl", "cmd"])
            ]
            return PadPage(name: "After Effects", icon: "✨", parentId: parentId, columns: 5, rows: 3, items: items)
        }
    )

    public static let logicProLibrary = ShortcutLibraryTemplate(
        id: "logicpro",
        name: "Logic Pro",
        category: "Audio & Music",
        icon: "🎹",
        description: "Transport, Record, Cycle Loop, Metronome, Mixer, Piano Roll & Bounce",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : shortcutButton(col: 0, row: 0, label: "Return 0", subtitle: "Return", icon: "⏮️", key: "return"),
                shortcutButton(col: 1, row: 0, label: "Play / Stop", subtitle: "Space", icon: "⏯️", color: "#10B981", key: "space"),
                shortcutButton(col: 2, row: 0, label: "Record", subtitle: "R", icon: "⏺️", color: "#EF4444", key: "r"),
                shortcutButton(col: 3, row: 0, label: "Cycle Loop", subtitle: "C", icon: "🔁", color: "#F59E0B", key: "c"),
                shortcutButton(col: 4, row: 0, label: "Metronome", subtitle: "K", icon: "⏱️", key: "k"),

                shortcutButton(col: 0, row: 1, label: "Mixer", subtitle: "X", icon: "🎚️", key: "x"),
                shortcutButton(col: 1, row: 1, label: "Piano Roll", subtitle: "P", icon: "🎹", key: "p"),
                shortcutButton(col: 2, row: 1, label: "Split Clip", subtitle: "⌘T", icon: "✂️", key: "t", modifiers: ["cmd"]),
                shortcutButton(col: 3, row: 1, label: "Join Clips", subtitle: "⌘J", icon: "🔗", key: "j", modifiers: ["cmd"]),
                shortcutButton(col: 4, row: 1, label: "Keyb Typing", subtitle: "⌘K", icon: "⌨️", key: "k", modifiers: ["cmd"]),

                widgetItem(col: 0, row: 2, colSpan: 2, rowSpan: 1, type: .volume),
                shortcutButton(col: 2, row: 2, label: "Solo Track", subtitle: "S", icon: "🎧", color: "#EAB308", key: "s"),
                shortcutButton(col: 3, row: 2, label: "Mute Track", subtitle: "M", icon: "🔇", color: "#3B82F6", key: "m"),
                shortcutButton(col: 4, row: 2, label: "Bounce", subtitle: "⌘B", icon: "💿", key: "b", modifiers: ["cmd"])
            ]
            return PadPage(name: "Logic Pro", icon: "🎹", parentId: parentId, columns: 5, rows: 3, items: items)
        }
    )

    public static let abletonLiveLibrary = ShortcutLibraryTemplate(
        id: "ableton",
        name: "Ableton Live",
        category: "Audio & Music",
        icon: "🎛️",
        description: "Session/Arranger toggle, MIDI clip, Consolidate, Split, Record & Browser",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : shortcutButton(col: 0, row: 0, label: "View Tab", subtitle: "Tab", icon: "⇄", key: "tab"),
                shortcutButton(col: 1, row: 0, label: "Play / Stop", subtitle: "Space", icon: "⏯️", color: "#10B981", key: "space"),
                shortcutButton(col: 2, row: 0, label: "Record", subtitle: "F9", icon: "⏺️", color: "#EF4444", key: "f9"),
                shortcutButton(col: 3, row: 0, label: "Loop", subtitle: "⌘L", icon: "🔁", key: "l", modifiers: ["cmd"]),
                shortcutButton(col: 4, row: 0, label: "MIDI Clip", subtitle: "⇧⌘M", icon: "🎹", key: "m", modifiers: ["cmd", "shift"]),

                shortcutButton(col: 0, row: 1, label: "Split", subtitle: "⌘E", icon: "✂️", key: "e", modifiers: ["cmd"]),
                shortcutButton(col: 1, row: 1, label: "Consolidate", subtitle: "⌘J", icon: "🧱", key: "j", modifiers: ["cmd"]),
                shortcutButton(col: 2, row: 1, label: "Duplicate", subtitle: "⌘D", icon: "📑", key: "d", modifiers: ["cmd"]),
                shortcutButton(col: 3, row: 1, label: "Automation", subtitle: "A", icon: "📈", key: "a"),
                shortcutButton(col: 4, row: 1, label: "Draw Mode", subtitle: "B", icon: "✏️", key: "b"),

                widgetItem(col: 0, row: 2, colSpan: 2, rowSpan: 1, type: .volume),
                shortcutButton(col: 2, row: 2, label: "Browser", subtitle: "⌥⌘B", icon: "📂", key: "b", modifiers: ["cmd", "opt"]),
                shortcutButton(col: 3, row: 2, label: "Quantize", subtitle: "⌘U", icon: "📐", key: "u", modifiers: ["cmd"]),
                shortcutButton(col: 4, row: 2, label: "Export WAV", subtitle: "⇧⌘R", icon: "📤", key: "r", modifiers: ["cmd", "shift"])
            ]
            return PadPage(name: "Ableton Live", icon: "🎛️", parentId: parentId, columns: 5, rows: 3, items: items)
        }
    )

    public static let figmaLibrary = ShortcutLibraryTemplate(
        id: "figma",
        name: "Figma Design",
        category: "Photo & Design",
        icon: "✒️",
        description: "Frame, Auto Layout, Create Component, Quick Actions, Grids & Zoom",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : shortcutButton(col: 0, row: 0, label: "Frame", subtitle: "F", icon: "#", key: "f"),
                shortcutButton(col: 1, row: 0, label: "Rectangle", subtitle: "R", icon: "▭", key: "r"),
                shortcutButton(col: 2, row: 0, label: "Text", subtitle: "T", icon: "🔤", key: "t"),
                shortcutButton(col: 3, row: 0, label: "Auto Layout", subtitle: "⇧A", icon: "📐", color: "#3B82F6", key: "a", modifiers: ["shift"]),
                shortcutButton(col: 4, row: 0, label: "Component", subtitle: "⌥⌘K", icon: "❖", color: "#8B5CF6", key: "k", modifiers: ["cmd", "opt"]),

                shortcutButton(col: 0, row: 1, label: "Detach Inst", subtitle: "⌥⌘B", icon: "💥", key: "b", modifiers: ["cmd", "opt"]),
                shortcutButton(col: 1, row: 1, label: "Group", subtitle: "⌘G", icon: "📁", key: "g", modifiers: ["cmd"]),
                shortcutButton(col: 2, row: 1, label: "Quick Act", subtitle: "⌘/", icon: "⚡", key: "/", modifiers: ["cmd"]),
                shortcutButton(col: 3, row: 1, label: "Layout Grid", subtitle: "⌃G", icon: "⊞", key: "g", modifiers: ["ctrl"]),
                shortcutButton(col: 4, row: 1, label: "Hide UI", subtitle: "⌘\\", icon: "👁️", key: "\\", modifiers: ["cmd"]),

                shortcutButton(col: 0, row: 2, label: "Zoom Fit", subtitle: "⇧1", icon: "⛶", key: "1", modifiers: ["shift"]),
                shortcutButton(col: 1, row: 2, label: "Zoom Sel", subtitle: "⇧2", icon: "🔍", key: "2", modifiers: ["shift"]),
                shortcutButton(col: 2, row: 2, label: "Copy PNG", subtitle: "⇧⌘C", icon: "🖼️", key: "c", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 3, row: 2, label: "Pick Color", subtitle: "⌃C", icon: "💧", key: "c", modifiers: ["ctrl"]),
                shortcutButton(col: 4, row: 2, label: "Export", subtitle: "⇧⌘E", icon: "📤", color: "#10B981", key: "e", modifiers: ["cmd", "shift"])
            ]
            var page = PadPage(name: "Figma", icon: "✒️", parentId: parentId, columns: 5, rows: 3, items: items)
            page.crossPlatformAppSlug = "figma"
            return page
        }
    )

    public static let loomLibrary = ShortcutLibraryTemplate(
        id: "loom",
        name: "Loom Grabación",
        category: "Meetings",
        icon: "🔴",
        description: "Iniciar/detener grabación Loom, pausar, cancelar, dibujo, micro y medidor VU",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : mediaButton(col: 0, row: 0, label: "Silenciar", subtitle: "GLOBAL", icon: "svg:mic", color: "#FF3B1F", cmd: .muteMic),
                shortcutButton(col: 1, row: 0, label: "Grabar/Fin", subtitle: "⇧⌘L", icon: "svg:record", color: "#FF3B1F", key: "l", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 2, row: 0, label: "Pausar", subtitle: "⌥⇧L", icon: "svg:pause", color: "#F59E0B", key: "l", modifiers: ["opt", "shift"]),
                shortcutButton(col: 3, row: 0, label: "Cancelar", subtitle: "⌃⇧C", icon: "svg:trash", key: "c", modifiers: ["ctrl", "shift"]),
                shortcutButton(col: 4, row: 0, label: "Confeti", subtitle: "⌃⇧F", icon: "svg:sparkles", key: "f", modifiers: ["ctrl", "shift"]),

                widgetItem(col: 0, row: 1, colSpan: 2, rowSpan: 1, type: .levelMeter),
                widgetItem(col: 2, row: 1, colSpan: 2, rowSpan: 1, type: .timer),
                systemButton(col: 4, row: 1, label: "Despierto", subtitle: "SÍ/NO", icon: "svg:coffee", cmd: .keepMacAwake),

                systemButton(col: 0, row: 2, label: "Concentr.", subtitle: "NO MOLEST.", icon: "svg:moon", cmd: .toggleFocusDND),
                systemButton(col: 1, row: 2, label: "Escritorio", subtitle: "ICONOS SÍ/NO", icon: "svg:eye", cmd: .toggleDesktopIcons),
                systemButton(col: 2, row: 2, label: "Captura", subtitle: "PORTAPAPELES", icon: "svg:camera", cmd: .screenshotClipboard),
                widgetItem(col: 3, row: 2, colSpan: 2, rowSpan: 1, type: .volume)
            ]
            return PadPage(name: "Loom", icon: "🔴", parentId: parentId, columns: 5, rows: 3, items: items)
        }
    )

    public static let vscodeLibrary = ShortcutLibraryTemplate(
        id: "vscode",
        name: "Visual Studio Code",
        category: "Desarrollo",
        icon: "💻",
        description: "Command Palette, Terminal integrada, Git, Debug, Formatear, Buscar y Sidebar",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : shortcutButton(col: 0, row: 0, label: "Comandos", subtitle: "⇧⌘P", icon: "svg:terminal", color: "#38BDF8", key: "p", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 1, row: 0, label: "Ir Archivo", subtitle: "⌘P", icon: "svg:search", key: "p", modifiers: ["cmd"]),
                shortcutButton(col: 2, row: 0, label: "Terminal", subtitle: "⌃`", icon: "svg:code", color: "#10B981", key: "`", modifiers: ["ctrl"]),
                shortcutButton(col: 3, row: 0, label: "Sidebar", subtitle: "⌘B", icon: "svg:sidebar", key: "b", modifiers: ["cmd"]),
                shortcutButton(col: 4, row: 0, label: "Debug / Run", subtitle: "F5", icon: "svg:play", color: "#22C55E", key: "f5"),

                shortcutButton(col: 0, row: 1, label: "Buscar Todo", subtitle: "⇧⌘F", icon: "svg:search", key: "f", modifiers: ["cmd", "shift"]),
                shortcutButton(col: 1, row: 1, label: "Formatear", subtitle: "⇧⌥F", icon: "svg:sparkles", key: "f", modifiers: ["opt", "shift"]),
                shortcutButton(col: 2, row: 1, label: "Comentar", subtitle: "⌘/", icon: "svg:hash", key: "/", modifiers: ["cmd"]),
                shortcutButton(col: 3, row: 1, label: "Git Panel", subtitle: "⌃⇧G", icon: "svg:git", key: "g", modifiers: ["ctrl", "shift"]),
                shortcutButton(col: 4, row: 1, label: "Split Edit", subtitle: "⌘\\", icon: "svg:grid", key: "\\", modifiers: ["cmd"]),

                widgetItem(col: 0, row: 2, colSpan: 2, rowSpan: 1, type: .pomodoro),
                widgetItem(col: 2, row: 2, colSpan: 2, rowSpan: 1, type: .nowPlaying),
                systemButton(col: 4, row: 2, label: "Despierto", subtitle: "SÍ/NO", icon: "svg:coffee", cmd: .keepMacAwake)
            ]
            var page = PadPage(name: "VS Code", icon: "💻", parentId: parentId, columns: 5, rows: 3, items: items)
            page.crossPlatformAppSlug = "vscode"
            return page
        }
    )

    public static let browserNotionLibrary = ShortcutLibraryTemplate(
        id: "web_browser_control",
        name: "Navegación Web",
        category: "Productivity",
        icon: "🌐",
        description: "Control real de cualquier navegador (Safari, Brave, Chrome, Arc, Firefox): pestañas, barra URL, modo lectura, historial, descargas, DevTools y privado",
        buildPage: { parentId in
            var page = PadPage(
                name: "Navegador",
                icon: "🌐",
                parentId: parentId,
                columns: 5,
                rows: 3,
                items: [
                    parentId != nil ? backButton(col: 0, row: 0) : shortcutButton(col: 0, row: 0, label: "Nueva Pest.", subtitle: "⌘T", icon: "svg:plus", color: "#0A84FF", key: "t", modifiers: ["cmd"]),
                    shortcutButton(col: 1, row: 0, label: "Reabrir Pest.", subtitle: "⇧⌘T", icon: "svg:undo", key: "t", modifiers: ["cmd", "shift"]),
                    shortcutButton(col: 2, row: 0, label: "Cerrar Pest.", subtitle: "⌘W", icon: "svg:trash", color: "#FF4D2A", key: "w", modifiers: ["cmd"]),
                    shortcutButton(col: 3, row: 0, label: "Pest. Ant.", subtitle: "⇧⌘[", icon: "svg:prev", key: "[", modifiers: ["cmd", "shift"]),
                    shortcutButton(col: 4, row: 0, label: "Pest. Sig.", subtitle: "⇧⌘]", icon: "svg:next", key: "]", modifiers: ["cmd", "shift"]),

                    shortcutButton(col: 0, row: 1, label: "Barra URL", subtitle: "⌘L", icon: "svg:globe", color: "#2EE6D6", key: "l", modifiers: ["cmd"]),
                    shortcutButton(col: 1, row: 1, label: "Buscar Pág.", subtitle: "⌘F", icon: "svg:search", key: "f", modifiers: ["cmd"]),
                    shortcutButton(col: 2, row: 1, label: "Modo Lectura", subtitle: "⇧⌘R", icon: "svg:book", color: "#FFB000", key: "r", modifiers: ["cmd", "shift"]),
                    shortcutButton(col: 3, row: 1, label: "Recargar", subtitle: "⌘R", icon: "svg:refresh", key: "r", modifiers: ["cmd"]),
                    shortcutButton(col: 4, row: 1, label: "Privado", subtitle: "⇧⌘N", icon: "svg:lock", color: "#B388FF", key: "n", modifiers: ["cmd", "shift"]),

                    shortcutButton(col: 0, row: 2, label: "Atrás Web", subtitle: "⌘[", icon: "svg:back", key: "[", modifiers: ["cmd"]),
                    shortcutButton(col: 1, row: 2, label: "Marcador", subtitle: "⌘D", icon: "svg:star", color: "#F59E0B", key: "d", modifiers: ["cmd"]),
                    shortcutButton(col: 2, row: 2, label: "Descargas", subtitle: "⌥⌘L", icon: "svg:save", key: "l", modifiers: ["cmd", "opt"]),
                    shortcutButton(col: 3, row: 2, label: "DevTools", subtitle: "⌥⌘I", icon: "svg:code", key: "i", modifiers: ["cmd", "opt"]),
                    shortcutButton(col: 4, row: 2, label: "Zoom 100%", subtitle: "⌘0", icon: "svg:fullscreen", key: "0", modifiers: ["cmd"])
                ]
            )
            page.crossPlatformAppSlug = "browser"
            return page
        }
    )

    public static let numpadProLibrary = ShortcutLibraryTemplate(
        id: "numpad_pro",
        name: "Full Thematic Numpad",
        category: "Productivity",
        icon: "🔢",
        description: "Dedicated theme-matched Numpad board with Tab, Esc, Copy/Paste & Clock",
        buildPage: { parentId in
            let items: [PadItem] = [
                parentId != nil ? backButton(col: 0, row: 0) : shortcutButton(col: 0, row: 0, label: "Esc", subtitle: "Cancel", icon: "⎋", key: "esc"),
                shortcutButton(col: 0, row: 1, label: "Tab", subtitle: "Next Cell", icon: "⇥", key: "tab"),
                shortcutButton(col: 0, row: 2, label: "Copy", subtitle: "⌘C", icon: "📋", key: "c", modifiers: ["cmd"]),
                shortcutButton(col: 0, row: 3, label: "Paste", subtitle: "⌘V", icon: "📥", key: "v", modifiers: ["cmd"]),

                widgetItem(col: 1, row: 0, colSpan: 3, rowSpan: 4, type: .numpad),

                widgetItem(col: 4, row: 0, colSpan: 1, rowSpan: 2, type: .clock),
                shortcutButton(col: 4, row: 2, label: "Undo", subtitle: "⌘Z", icon: "↩️", key: "z", modifiers: ["cmd"]),
                shortcutButton(col: 4, row: 3, label: "Backspace", subtitle: "⌫", icon: "⌫", key: "delete")
            ]
            return PadPage(name: "Numpad Board", icon: "🔢", parentId: parentId, columns: 5, rows: 4, items: items)
        }
    )

    public static let macDesktopProLibrary = ShortcutLibraryTemplate(
        id: "mac_desktop_pro",
        name: "Centro macOS (AirPods, Notas & Escritorio)",
        category: "macOS",
        icon: "🎧",
        description: "Selector rápido de AirPods/Audio + Volumen por App (Spotify/Música), Nota o Dictado a Notas de Apple u Obsidian, Modo Concentración, Expulsar Discos y Papelera en vivo",
        buildPage: { parentId in
            var airpodsBtn: PadItem = {
                var tap = PadAction(type: .switchAudioOutput)
                tap.audioDeviceName = "AirPods"
                var hold = PadAction(type: .switchAudioOutput)
                hold.audioDeviceName = ""
                var it = PadItem(col: 2, row: 0, kind: .button, label: "AirPods / Audio", subtitle: "SALIDA", icon: "svg:headphones", colorOverride: "#0A84FF", action: tap)
                it.liveBadgeMode = .audioDevice
                it.holdAction = hold
                it.holdLabel = "Siguiente salida"
                return it
            }()

            var noteAppleBtn: PadItem = {
                var act = PadAction(type: .quickNote)
                act.noteTarget = "appleNotes"
                return PadItem(col: 3, row: 0, kind: .button, label: "Nota Rápida", subtitle: "APPLE NOTES", icon: "svg:book", colorOverride: "#FFB000", action: act)
            }()

            var noteObsidianBtn: PadItem = {
                var act = PadAction(type: .quickNote)
                act.noteTarget = "obsidian"
                return PadItem(col: 4, row: 0, kind: .button, label: "Dictar Idea", subtitle: "OBSIDIAN", icon: "svg:pen", colorOverride: "#A855F7", action: act)
            }()

            var trashBtn: PadItem = {
                var tap = PadAction(type: .openURL)
                tap.urlOrPath = "~/.Trash"
                var hold = PadAction(type: .systemAction)
                hold.systemCommand = .emptyTrash
                var it = PadItem(col: 4, row: 1, kind: .button, label: "Papelera", subtitle: "MANTENER=VACIAR", icon: "svg:trash", colorOverride: "#FF4D2A", action: tap)
                it.liveBadgeMode = .trashState
                it.holdAction = hold
                it.holdLabel = "Vaciar Papelera"
                return it
            }()

            var cpuBtn: PadItem = {
                var act = PadAction(type: .launchApp)
                act.appName = "Activity Monitor"
                act.appPath = "/System/Applications/Utilities/Activity Monitor.app"
                var it = PadItem(col: 4, row: 2, kind: .button, label: "CPU · RAM", subtitle: "EN VIVO", icon: "svg:cpu", colorOverride: "#2EE6D6", action: act)
                it.liveBadgeMode = .cpuRam
                return it
            }()

            var items: [PadItem] = [
                widgetItem(col: 0, row: 0, colSpan: 2, rowSpan: 3, type: .audioMixer),
                airpodsBtn,
                noteAppleBtn,
                noteObsidianBtn,

                systemButton(col: 2, row: 1, label: "Concentrar", subtitle: "SOLO 1 APP", icon: "svg:eye", color: "#38BDF8", cmd: .singleAppFocusMode),
                systemButton(col: 3, row: 1, label: "Expulsar Todo", subtitle: "DISCOS EXT.", icon: "svg:drive", color: "#3DDC84", cmd: .ejectAllExternalDisks),
                trashBtn,

                systemButton(col: 2, row: 2, label: "Despierto", subtitle: "CAFFEINATE", icon: "svg:coffee", color: "#F59E0B", cmd: .keepMacAwake),
                parentId != nil
                    ? backButton(col: 3, row: 2)
                    : systemButton(col: 3, row: 2, label: "Captura", subtitle: "SELECCIÓN", icon: "svg:camera", cmd: .screenshotInteractive),
                cpuBtn
            ]
            return PadPage(name: "Centro Mac", icon: "🎧", parentId: parentId, columns: 5, rows: 3, items: items)
        }
    )

    // MARK: - Crisp Built-In Searchable Vector Icon Catalog (72+ Theme-Tinted Icons)

    public static let vectorIcons: [(id: String, label: String, sfSymbol: String)] = [
        ("svg:play", "Play / Reproducir", "play.fill"),
        ("svg:pause", "Pause / Pausa", "pause.fill"),
        ("svg:prev", "Previous / Anterior", "backward.end.fill"),
        ("svg:next", "Next / Siguiente", "forward.end.fill"),
        ("svg:mic", "Micrófono Abierto", "mic.fill"),
        ("svg:mic-off", "Micrófono Silenciado", "mic.slash.fill"),
        ("svg:vol", "Volumen / Altavoz", "speaker.wave.2.fill"),
        ("svg:vol-mute", "Silenciar Altavoz", "speaker.slash.fill"),
        ("svg:headphones", "Auriculares / Salida", "headphones"),
        ("svg:music", "Música / Audio", "music.note"),
        ("svg:activity", "Nivel VU / Onda / Curvas", "waveform.path.ecg"),
        ("svg:video", "Cámara / Vídeo", "video.fill"),
        ("svg:share", "Compartir Pantalla", "rectangle.inset.filled.and.person.filled"),
        ("svg:hand", "Levantar Mano", "hand.raised.fill"),
        ("svg:phone-off", "Colgar Llamada", "phone.down.fill"),
        ("svg:chat", "Chat / Mensajes", "bubble.left.and.bubble.right.fill"),
        ("svg:users", "Participantes", "person.2.fill"),
        ("svg:camera", "Captura / Foto", "camera.fill"),
        ("svg:scissors", "Cortar / Dividir", "scissors"),
        ("svg:copy", "Copiar", "doc.on.doc"),
        ("svg:paste", "Pegar", "doc.on.clipboard"),
        ("svg:undo", "Deshacer", "arrow.uturn.backward"),
        ("svg:redo", "Rehacer", "arrow.uturn.forward"),
        ("svg:trash", "Eliminar / Papelera", "trash.fill"),
        ("svg:plus", "Añadir / Nuevo", "plus"),
        ("svg:folder", "Carpeta / Subpágina", "folder.fill"),
        ("svg:back", "Volver Atrás", "chevron.left"),
        ("svg:coffee", "Mantener Despierto / Café", "cup.and.saucer.fill"),
        ("svg:toggle", "Interruptor Sí/No", "switch.2"),
        ("svg:power", "Encendido / Reposo", "power"),
        ("svg:moon", "Concentración / Noche", "moon.fill"),
        ("svg:contrast", "Modo Oscuro", "circle.lefthalf.filled"),
        ("svg:display-off", "Apagar Pantalla", "display"),
        ("svg:lock", "Bloquear / Privado", "lock.fill"),
        ("svg:eye", "Mostrar / Ocultar", "eye.fill"),
        ("svg:bell", "Notificaciones / Alerta", "bell.fill"),
        ("svg:grid", "Cuadrícula / Mission Ctrl", "square.grid.2x2.fill"),
        ("svg:sidebar", "Barra Lateral", "sidebar.left"),
        ("svg:search", "Buscar / Spotlight", "magnifyingglass"),
        ("svg:save", "Guardar / Descargar", "square.and.arrow.down"),
        ("svg:export", "Exportar / Subir", "square.and.arrow.up"),
        ("svg:refresh", "Recargar / Sincronizar", "arrow.clockwise"),
        ("svg:link", "Enlace / Web", "arrow.up.right.square"),
        ("svg:globe", "Navegador / Mundo", "globe"),
        ("svg:sliders", "Niveles / Mezclador", "slider.horizontal.3"),
        ("svg:filter", "Filtro / Embudo", "line.3.horizontal.decrease.circle"),
        ("svg:palette", "Color / Tono", "paintpalette.fill"),
        ("svg:crop", "Recortar", "crop"),
        ("svg:layers", "Capas", "square.3.layers.3d"),
        ("svg:sparkles", "Automático / IA", "sparkles"),
        ("svg:wand", "Varita / Retoque", "wand.and.stars"),
        ("svg:pen", "Pluma / Dibujo", "pencil.tip"),
        ("svg:type", "Texto / Tipografía", "textformat"),
        ("svg:record", "Grabar", "record.circle.fill"),
        ("svg:loop", "Bucle / Loop", "repeat"),
        ("svg:numpad", "Teclado Numérico", "number.square.fill"),
        ("svg:terminal", "Terminal / Consola", "terminal.fill"),
        ("svg:code", "Código / Dev", "chevron.left.forwardslash.chevron.right"),
        ("svg:git", "Git / Ramas", "arrow.triangle.branch"),
        ("svg:cpu", "CPU / Chip", "cpu.fill"),
        ("svg:battery", "Batería", "battery.100"),
        ("svg:wifi", "Red Wi-Fi", "wifi"),
        ("svg:bluetooth", "Bluetooth / AirPods", "dot.radiowaves.left.and.right"),
        ("svg:clock", "Reloj / Hora", "clock.fill"),
        ("svg:timer", "Temporizador / Crono", "timer"),
        ("svg:sun-up", "Brillo + / Sol", "sun.max.fill"),
        ("svg:sun-down", "Brillo -", "sun.min.fill"),
        ("svg:cloud", "Clima / Nube", "cloud.sun.fill"),
        ("svg:fullscreen", "Pantalla Completa", "arrow.up.left.and.arrow.down.right"),
        ("svg:book", "Notas / Notion", "book.fill"),
        ("svg:hash", "Etiqueta / Canal", "number"),
        ("svg:star", "Favorito / Estrella", "star.fill"),
        ("svg:flag", "Bandera / Selección", "flag.fill"),
        ("svg:dial", "Rueda Giratoria / Jog Dial", "dial.medium.fill"),
        ("svg:trackpad", "Trackpad / Ratón Remoto", "rectangle.and.hand.point.up.left.filled"),
        ("svg:clipboard", "Portapapeles / Historial", "list.clipboard.fill"),
        ("svg:win-left", "Ventana Mitad Izquierda", "rectangle.lefthalf.inset.filled"),
        ("svg:win-right", "Ventana Mitad Derecha", "rectangle.righthalf.inset.filled"),
        ("svg:win-max", "Maximizar Ventana", "macwindow"),
        ("svg:webhook", "Webhook HTTP / Domótica", "network"),
        ("svg:monitor", "Monitor en Vivo / Pantalla", "display.2"),
        ("svg:turtle", "Modo Tortuga / Límite Vel.", "tortoise.fill"),
        ("svg:magnet", "Enlace Magnet / Torrent", "link.badge.plus"),
        ("svg:film", "Modo Cine / Plex", "film.fill"),
        ("svg:drive", "Disco Duro / Almacenamiento", "externaldrive.fill"),
        ("svg:upload", "Subir Archivo / Tacto Drop", "arrow.up.doc.fill"),
        ("svg:piano", "MIDI / Piano / Sintetizador", "pianokeys"),
        ("svg:apps", "Apps Abiertas / Dock", "square.grid.3x2.fill"),
        ("svg:bolt", "Macro / Rayo", "bolt.fill")
    ]

    public static func sfSymbolName(for icon: String) -> String? {
        guard icon.hasPrefix("svg:") else { return nil }
        return vectorIcons.first(where: { $0.id == icon })?.sfSymbol ?? "bolt.fill"
    }

    // MARK: - Searchable Emoji / Glyph Catalog

    public static let curatedIcons: [String] = [
        "⚡", "🎛️", "🏠", "🔢", "🎥", "📡", "🎬", "🎙️", "🔇", "🔊", "🎧", "⏯️", "⏮️", "⏭️",
        "📸", "🖥️", "🌙", "🌓", "💤", "🔒", "🪟", "🔍", "💾", "📤", "📥", "📋", "✂️", "↩️",
        "↪️", "📷", "🎨", "🎞️", "✨", "🎹", "✒️", "💬", "✋", "⏺️", "🔁", "⏱️", "📍", "🪒",
        "🗑️", "🧲", "🌈", "🔗", "❖", "📐", "🎭", "🪄", "⭐", "🌟", "🔥", "🚀", "💻", "📱",
        "⌨️", "🖱️", "🔋", "🌐", "📂", "📝", "📊", "📈", "✅", "❌", "⚠️", "🟢", "🔴", "🔵"
    ]
}
