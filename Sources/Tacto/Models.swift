import Foundation

// MARK: - Multi-Language & Network Security Scope (v8)

public enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case auto = "auto"
    case es = "es"
    case en = "en"
    case fr = "fr"
    case de = "de"
    case pt = "pt"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: return "🌐 Auto (Sistema / Web)"
        case .es: return "🇪🇸 Español"
        case .en: return "🇬🇧 English"
        case .fr: return "🇫🇷 Français"
        case .de: return "🇩🇪 Deutsch"
        case .pt: return "🇵🇹 Português"
        }
    }

    public var resolvedCode: String {
        if self != .auto { return rawValue }
        let sys = (Locale.preferredLanguages.first ?? "es").lowercased()
        if sys.hasPrefix("es") { return "es" }
        if sys.hasPrefix("fr") { return "fr" }
        if sys.hasPrefix("de") { return "de" }
        if sys.hasPrefix("pt") { return "pt" }
        if sys.hasPrefix("en") { return "en" }
        return "en"
    }
}

public enum TactoL10n {
    public static func tr(
        _ lang: AppLanguage,
        es: String,
        en: String,
        fr: String? = nil,
        de: String? = nil,
        pt: String? = nil
    ) -> String {
        switch lang.resolvedCode {
        case "es": return es
        case "fr": return fr ?? en
        case "de": return de ?? en
        case "pt": return pt ?? es
        default: return en
        }
    }
}

public enum NetworkSecurityScope: String, Codable, CaseIterable, Identifiable {
    case lanAndTailscale = "lanAndTailscale"
    case lanOnly = "lanOnly"
    case localhostOnly = "localhostOnly"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .lanAndTailscale: return "Wi-Fi Local + Tailscale Cifrado (Recomendado)"
        case .lanOnly: return "Solo Red Local Wi-Fi / Ethernet (Bloquear exterior)"
        case .localhostOnly: return "Solo este Mac (127.0.0.1 · Máximo aislamiento)"
        }
    }
}

// MARK: - Themes (10 Original Tacto Hardware Themes + Custom Builder)

public enum ThemeID: String, Codable, CaseIterable, Identifiable {
    case obsidian = "obsidian"
    case terracota = "terracota"
    case neontokyo = "neontokyo"
    case telemetria = "telemetria"
    case atelier = "atelier"
    case fosforo = "fosforo"
    case solari = "solari"
    case valvula = "valvula"
    case horizonte = "horizonte"
    case casete = "casete"
    case custom = "custom"

    public var id: String { rawValue }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self)) ?? "obsidian"
        switch raw {
        case "obsidian", "dots": self = .obsidian
        case "terracota", "paperCut": self = .terracota
        case "neontokyo", "cyberdeck": self = .neontokyo
        case "telemetria", "cockpit": self = .telemetria
        case "atelier", "bauhaus": self = .atelier
        case "fosforo", "terminal": self = .fosforo
        case "solari", "airport": self = .solari
        case "valvula", "nixie": self = .valvula
        case "horizonte", "sunset": self = .horizonte
        case "casete", "retro1984": self = .casete
        case "custom": self = .custom
        default: self = .obsidian
        }
    }

    public var displayName: String {
        switch self {
        case .obsidian: return "Obsidiana"
        case .terracota: return "Terracota"
        case .neontokyo: return "Neón K"
        case .telemetria: return "Telemetría"
        case .atelier: return "Atelier"
        case .fosforo: return "Fósforo"
        case .solari: return "Tablero Mecánico"
        case .valvula: return "Válvula"
        case .horizonte: return "Horizonte"
        case .casete: return "Analógico 80"
        case .custom: return "Tema Propio"
        }
    }

    public var tagline: String {
        switch self {
        case .obsidian: return "Matriz oscura microperforada de estudio con indicadores LED"
        case .terracota: return "Capas táctiles mate en arcilla, arena cálida, salvia y ocre"
        case .neontokyo: return "Chasis biselado a 45° de alto contraste en cian eléctrico y fucsia"
        case .telemetria: return "Instrumentación táctica en grafito oliva, ámbar técnico y franjas"
        case .atelier: return "Geometría editorial de trazos puros en carmín, cobalto y marfil"
        case .fosforo: return "Monitor monocromo de laboratorio con barrido CRT esmeralda"
        case .solari: return "Tarjetas partidas electromecánicas con etiquetas de estación"
        case .valvula: return "Cápsulas incandescentes de cátodo cálido y latón sobre nogal"
        case .horizonte: return "Degradados nocturnos ultravioleta, turquesa y coral oblicuo"
        case .casete: return "Bastidor antracita con pantallas LCD reflectivas y pulsadores"
        case .custom: return "Tus propios colores, tipografía, bordes, radio, sombras y logo"
        }
    }

    /// Preview hex colors: (bg, keyBg, accent, text)
    public var previewHexColors: (String, String, String, String) {
        switch self {
        case .obsidian: return ("#0F1013", "#1A1C21", "#FF4D2A", "#F4F4F6")
        case .terracota: return ("#ECE2D2", "#F8F2E8", "#D47452", "#2D2722")
        case .neontokyo: return ("#060916", "#0D152A", "#00F0E0", "#E4FAFF")
        case .telemetria: return ("#171A1D", "#22262B", "#FFB000", "#FFE5A3")
        case .atelier: return ("#F1ECE0", "#FFFFFF", "#DF3426", "#141414")
        case .fosforo: return ("#040D06", "#09190D", "#33FF66", "#33FF66")
        case .solari: return ("#15171A", "#23262C", "#FFD000", "#F4F4F6")
        case .valvula: return ("#1C120C", "#2A1B12", "#FF7010", "#FFB770")
        case .horizonte: return ("#211036", "#391A52", "#FF6382", "#FFF0F6")
        case .casete: return ("#D6CEC0", "#E9E2D4", "#5A6A52", "#2A2824")
        case .custom: return ("#18181B", "#27272A", "#6366F1", "#FAFAFA")
        }
    }
}

public struct CustomThemeSettings: Codable, Equatable {
    public var backgroundColor: String = "#14161A"
    public var backgroundSecondary: String = "#1F2430"
    public var keyBackground: String = "#252A36"
    public var keyBorderColor: String = "#3A4256"
    public var textColor: String = "#F3F4F6"
    public var accentColor: String = "#38BDF8"
    public var fontFamily: String = "system-ui"
    public var cornerRadius: Int = 16
    public var keyGap: Int = 12
    public var borderWidth: Int = 1
    public var shadowIntensity: Double = 0.35
    public var logoDataURL: String = ""
    public var brandTitle: String = ""

    public init() {}
}

public enum TransitionStyle: String, Codable, CaseIterable, Identifiable {
    case slide = "slide"
    case fade = "fade"
    case none = "none"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .slide: return "Deslizar"
        case .fade: return "Fundido"
        case .none: return "Instantáneo"
        }
    }
}

// MARK: - Mechanical Switch Sound Packs

public enum SoundPackID: String, Codable, CaseIterable, Identifiable {
    case thock = "thock"
    case clicky = "clicky"
    case analog = "analog"
    case retro = "retro"
    case silent = "silent"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .thock: return "Mecánico Thock (Profundo)"
        case .clicky: return "Switch Clicky (Táctil)"
        case .analog: return "Relé Analógico Estudio"
        case .retro: return "Beep Retro 1984"
        case .silent: return "Silencio"
        }
    }
}

// MARK: - Window Manager Commands (Magnet / Rectangle Native Engine)

public enum WindowSnapCommand: String, Codable, CaseIterable, Identifiable {
    case leftHalf = "leftHalf"
    case rightHalf = "rightHalf"
    case topHalf = "topHalf"
    case bottomHalf = "bottomHalf"
    case maximize = "maximize"
    case center75 = "center75"
    case topLeft = "topLeft"
    case topRight = "topRight"
    case bottomLeft = "bottomLeft"
    case bottomRight = "bottomRight"
    case nextDisplay = "nextDisplay"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .leftHalf: return "Mitad Izquierda (50%)"
        case .rightHalf: return "Mitad Derecha (50%)"
        case .topHalf: return "Mitad Superior"
        case .bottomHalf: return "Mitad Inferior"
        case .maximize: return "Maximizar (Pantalla Completa)"
        case .center75: return "Centrar al 75%"
        case .topLeft: return "Cuarto Superior Izquierdo"
        case .topRight: return "Cuarto Superior Derecho"
        case .bottomLeft: return "Cuarto Inferior Izquierdo"
        case .bottomRight: return "Cuarto Inferior Derecho"
        case .nextDisplay: return "Mover al Otro Monitor"
        }
    }
}

// MARK: - qBittorrent & Plex Native Commands

public enum QBitCommand: String, Codable, CaseIterable, Identifiable {
    case toggleAltSpeed = "toggleAltSpeed"
    case pauseAll = "pauseAll"
    case resumeAll = "resumeAll"
    case addClipboardMagnet = "addClipboardMagnet"
    case openWebUI = "openWebUI"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .toggleAltSpeed: return "Modo Tortuga / Límite Vel. (Sí/No)"
        case .pauseAll: return "Pausar Todos los Torrents"
        case .resumeAll: return "Reanudar Todos los Torrents"
        case .addClipboardMagnet: return "Añadir Magnet del Portapapeles"
        case .openWebUI: return "Abrir qBittorrent / WebUI"
        }
    }
}

public enum PlexCommand: String, Codable, CaseIterable, Identifiable {
    case scanAllLibraries = "scanAllLibraries"
    case cinemaMode = "cinemaMode"
    case openPlexApp = "openPlexApp"
    case skipForward30 = "skipForward30"
    case skipBack10 = "skipBack10"
    case toggleSubtitles = "toggleSubtitles"
    case cycleAudioTrack = "cycleAudioTrack"
    case toggleFullscreen = "toggleFullscreen"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .scanAllLibraries: return "🔄 Escanear Bibliotecas de Plex"
        case .cinemaMode: return "🍿 Modo Cine (Tortuga qBit + Scan + Plex + DND)"
        case .openPlexApp: return "Abrir Plex en el Mac"
        case .skipForward30: return "Saltar +30 segundos (→)"
        case .skipBack10: return "Retroceder −10 segundos (←)"
        case .toggleSubtitles: return "Alternar Subtítulos (S)"
        case .cycleAudioTrack: return "Cambiar Pista de Audio (A)"
        case .toggleFullscreen: return "Pantalla Completa Plex"
        }
    }
}

// MARK: - Actions & Macros

public enum ActionType: String, Codable, CaseIterable, Identifiable {
    case keyboardShortcut = "keyboardShortcut"
    case multiMacro = "multiMacro"
    case typeText = "typeText"
    case mediaControl = "mediaControl"
    case windowSnap = "windowSnap"
    case qbitControl = "qbitControl"
    case plexControl = "plexControl"
    case launchApp = "launchApp"
    case runShortcut = "runShortcut"
    case switchAudioOutput = "switchAudioOutput"
    case systemAction = "systemAction"
    case openURL = "openURL"
    case httpWebhook = "httpWebhook"
    case shellOrAppleScript = "shellOrAppleScript"
    case openPage = "openPage"
    case goBack = "goBack"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .keyboardShortcut: return "Atajo de Teclado"
        case .multiMacro: return "Macro Multi-Paso"
        case .typeText: return "Escribir Texto / Plantilla"
        case .mediaControl: return "Multimedia y Volumen"
        case .windowSnap: return "Gestor de Ventanas (Mitades / Maximizar)"
        case .qbitControl: return "qBittorrent (Tortuga, Pausar, Magnet)"
        case .plexControl: return "Plex (Escanear Biblioteca, Modo Cine, Mando)"
        case .launchApp: return "Abrir / Enfocar Aplicación"
        case .runShortcut: return "Atajos de macOS (Shortcuts.app)"
        case .switchAudioOutput: return "Cambiar Salida de Audio"
        case .systemAction: return "Acción del Sistema (Captura, Reposo, Foco)"
        case .openURL: return "Abrir Web o Carpeta"
        case .httpWebhook: return "Webhook HTTP (Domótica / Home Assistant / OBS)"
        case .shellOrAppleScript: return "AppleScript / Comando Shell"
        case .openPage: return "Abrir Carpeta / Ir a Página"
        case .goBack: return "Volver a Página Superior"
        }
    }
}

public enum MediaCommand: String, Codable, CaseIterable, Identifiable {
    case playPause = "playPause"
    case nextTrack = "nextTrack"
    case previousTrack = "previousTrack"
    case volumeUp = "volumeUp"
    case volumeDown = "volumeDown"
    case muteOutput = "muteOutput"
    case muteMic = "muteMic"
    case brightnessUp = "brightnessUp"
    case brightnessDown = "brightnessDown"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .playPause: return "Reproducir / Pausa"
        case .nextTrack: return "Siguiente Canción"
        case .previousTrack: return "Canción Anterior"
        case .volumeUp: return "Subir Volumen"
        case .volumeDown: return "Bajar Volumen"
        case .muteOutput: return "Silenciar Altavoz"
        case .muteMic: return "Silenciar Micrófono"
        case .brightnessUp: return "Subir Brillo"
        case .brightnessDown: return "Bajar Brillo"
        }
    }
}

public enum SystemCommand: String, Codable, CaseIterable, Identifiable {
    case screenshotInteractive = "screenshotInteractive"
    case screenshotFullscreen = "screenshotFullscreen"
    case screenshotClipboard = "screenshotClipboard"
    case keepMacAwake = "keepMacAwake"
    case displaySleep = "displaySleep"
    case toggleSecondMonitorBlackout = "toggleSecondMonitorBlackout"
    case cycleSleepTimer = "cycleSleepTimer"
    case toggleAutoPlexScan = "toggleAutoPlexScan"
    case toggleSleepOnDownloadsDone = "toggleSleepOnDownloadsDone"
    case lockScreen = "lockScreen"
    case missionControl = "missionControl"
    case showDesktop = "showDesktop"
    case toggleDarkMode = "toggleDarkMode"
    case toggleFocusDND = "toggleFocusDND"
    case toggleDesktopIcons = "toggleDesktopIcons"
    case emptyTrash = "emptyTrash"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .screenshotInteractive: return "Captura de selección"
        case .screenshotFullscreen: return "Captura pantalla completa"
        case .screenshotClipboard: return "Captura al portapapeles"
        case .keepMacAwake: return "Mantener Mac despierto (Caffeinate Sí/No)"
        case .displaySleep: return "Apagar pantallas ahora"
        case .toggleSecondMonitorBlackout: return "🕶️ Oscurecer 2º Monitor (Cine Sí/No)"
        case .cycleSleepTimer: return "😴 Temporizador de Cine (Off / 30 / 60 / 90m)"
        case .toggleAutoPlexScan: return "🔄 Auto-Escanear Plex al acabar Torrent (Sí/No)"
        case .toggleSleepOnDownloadsDone: return "💤 Dormir Pantallas al acabar Torrents (Sí/No)"
        case .lockScreen: return "Bloquear pantalla"
        case .missionControl: return "Mission Control"
        case .showDesktop: return "Mostrar Escritorio"
        case .toggleDarkMode: return "Modo Oscuro (Sí/No)"
        case .toggleFocusDND: return "Concentración / No Molestar (Sí/No)"
        case .toggleDesktopIcons: return "Iconos del Escritorio (Sí/No)"
        case .emptyTrash: return "Finder: Vaciar Papelera"
        }
    }
}

public struct MacroStep: Codable, Equatable, Identifiable {
    public var id: UUID = UUID()
    public var stepType: String = "key"
    public var key: String = ""
    public var modifiers: [String] = []
    public var text: String = ""
    public var delayMs: Int = 150

    public init(id: UUID = UUID(), stepType: String = "key", key: String = "", modifiers: [String] = [], text: String = "", delayMs: Int = 150) {
        self.id = id
        self.stepType = stepType
        self.key = key
        self.modifiers = modifiers
        self.text = text
        self.delayMs = delayMs
    }
}

public struct PadAction: Codable, Equatable {
    public var type: ActionType
    public var key: String = ""
    public var modifiers: [String] = []
    public var text: String = ""
    public var mediaCommand: MediaCommand = .playPause
    public var systemCommand: SystemCommand = .screenshotInteractive
    public var appPath: String = ""
    public var appName: String = ""
    public var targetAppPath: String = ""
    public var shortcutName: String = ""
    public var audioDeviceName: String = ""
    public var urlOrPath: String = ""
    public var preferredBrowser: String = ""
    public var scriptKind: String = "applescript"
    public var scriptSource: String = ""
    public var targetPageId: UUID? = nil
    public var macroSteps: [MacroStep] = []

    // Pro Feature: Botón Sí/No (Stateful Latching Toggle Button)
    public var isToggleButton: Bool = false
    public var toggleStateOn: Bool = false
    public var toggleOnLabel: String = "ACTIVO"
    public var toggleOffLabel: String = "APAGADO"
    public var offKey: String = ""
    public var offModifiers: [String] = []
    public var offShortcutName: String = ""

    // v5/v6 Optional-backed fields for 100% backwards-compatible JSON decoding
    private var _windowSnap: WindowSnapCommand? = nil
    private var _qbitCmd: QBitCommand? = nil
    private var _plexCmd: PlexCommand? = nil
    private var _webhookURL: String? = nil
    private var _webhookMethod: String? = nil
    private var _webhookHeadersJSON: String? = nil
    private var _webhookBody: String? = nil

    public var windowSnapCommand: WindowSnapCommand {
        get { _windowSnap ?? .leftHalf }
        set { _windowSnap = newValue }
    }
    public var qbitCommand: QBitCommand {
        get { _qbitCmd ?? .toggleAltSpeed }
        set { _qbitCmd = newValue }
    }
    public var plexCommand: PlexCommand {
        get { _plexCmd ?? .scanAllLibraries }
        set { _plexCmd = newValue }
    }
    public var webhookURL: String {
        get { _webhookURL ?? "" }
        set { _webhookURL = newValue }
    }
    public var webhookMethod: String {
        get { _webhookMethod ?? "POST" }
        set { _webhookMethod = newValue }
    }
    public var webhookHeadersJSON: String {
        get { _webhookHeadersJSON ?? "" }
        set { _webhookHeadersJSON = newValue }
    }
    public var webhookBody: String {
        get { _webhookBody ?? "" }
        set { _webhookBody = newValue }
    }

    public init(type: ActionType = .keyboardShortcut) {
        self.type = type
    }
}

// MARK: - Widgets (All Basic + Pro + Hardware Controller Widgets Unlocked)

public enum WidgetType: String, Codable, CaseIterable, Identifiable {
    case clock = "clock"
    case weather = "weather"
    case nowPlaying = "nowPlaying"
    case mediaHub = "mediaHub"
    case volume = "volume"
    case monitorDimmer = "monitorDimmer"
    case micLevel = "micLevel"
    case levelMeter = "levelMeter"
    case screenMirror = "screenMirror"
    case qbittorrent = "qbittorrent"
    case plexNowPlaying = "plexNowPlaying"
    case storageDisks = "storageDisks"
    case dropAndSearch = "dropAndSearch"
    case rotaryDial = "rotaryDial"
    case remoteTrackpad = "remoteTrackpad"
    case clipboardHistory = "clipboardHistory"
    case numpad = "numpad"
    case timer = "timer"
    case pomodoro = "pomodoro"
    case worldClock = "worldClock"
    case photoSlideshow = "photoSlideshow"
    case systemStats = "systemStats"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .clock: return "Reloj"
        case .weather: return "Clima y Pronóstico"
        case .nowPlaying: return "Reproductor Compacto"
        case .mediaHub: return "Spotify & YouTube Studio (Control Completo)"
        case .volume: return "Fader de Volumen Deslizable"
        case .monitorDimmer: return "Brillo de Monitores & Modo Cine 2ª Pantalla"
        case .micLevel: return "Fader de Micro (Abierto/Cerrado)"
        case .levelMeter: return "Medidor de Nivel (VU)"
        case .screenMirror: return "Monitor en Vivo (Pantalla del Mac)"
        case .qbittorrent: return "qBittorrent en Vivo (Torrents y Velocidad)"
        case .plexNowPlaying: return "Plex Server en Vivo (Sesiones y Streams)"
        case .storageDisks: return "Discos Duros y Espacio Libre"
        case .dropAndSearch: return "Tacto Drop (.torrent/Fotos) y Buscador Mac"
        case .rotaryDial: return "Rueda Giratoria (Jog Dial)"
        case .remoteTrackpad: return "Trackpad + Teclado Remoto"
        case .clipboardHistory: return "Portapapeles en Vivo"
        case .numpad: return "Teclado Numérico (Numpad)"
        case .timer: return "Temporizador"
        case .pomodoro: return "Pomodoro"
        case .worldClock: return "Husos Horarios"
        case .photoSlideshow: return "Pase de Fotos"
        case .systemStats: return "Estado del Sistema y Baterías"
        }
    }

    public var recommendedSpan: (Int, Int) {
        switch self {
        case .clock: return (2, 1)
        case .weather: return (1, 1)
        case .nowPlaying: return (2, 1)
        case .mediaHub: return (3, 2)
        case .volume: return (1, 3)
        case .monitorDimmer: return (2, 1)
        case .micLevel: return (1, 1)
        case .levelMeter: return (2, 1)
        case .screenMirror: return (4, 3)
        case .qbittorrent: return (3, 3)
        case .plexNowPlaying: return (3, 2)
        case .storageDisks: return (3, 2)
        case .dropAndSearch: return (2, 3)
        case .rotaryDial: return (2, 2)
        case .remoteTrackpad: return (3, 3)
        case .clipboardHistory: return (2, 2)
        case .numpad: return (2, 3)
        case .timer: return (2, 1)
        case .pomodoro: return (2, 1)
        case .worldClock: return (2, 2)
        case .photoSlideshow: return (2, 2)
        case .systemStats: return (2, 2)
        }
    }
}

public struct WorldClockEntry: Codable, Equatable, Identifiable {
    public var id: UUID = UUID()
    public var label: String
    public var timeZoneId: String

    public init(id: UUID = UUID(), label: String, timeZoneId: String) {
        self.id = id
        self.label = label
        self.timeZoneId = timeZoneId
    }
}

public struct WidgetConfig: Codable, Equatable {
    public var type: WidgetType
    public var visualStyle: String = "default"
    public var use24Hour: Bool = true
    public var showSeconds: Bool = true
    public var showDate: Bool = true
    public var weatherAutoLocate: Bool = true
    public var weatherCity: String = ""
    public var weatherLatitude: Double = 40.4168
    public var weatherLongitude: Double = -3.7038
    public var useFahrenheit: Bool = false
    public var timerDefaultSeconds: Int = 300
    public var pomodoroWorkMinutes: Int = 25
    public var pomodoroBreakMinutes: Int = 5
    public var worldClocks: [WorldClockEntry] = [
        WorldClockEntry(label: "Madrid", timeZoneId: "Europe/Madrid"),
        WorldClockEntry(label: "New York", timeZoneId: "America/New_York"),
        WorldClockEntry(label: "London", timeZoneId: "Europe/London"),
        WorldClockEntry(label: "Tokyo", timeZoneId: "Asia/Tokyo")
    ]
    public var slideshowIntervalSec: Int = 10
    public var numpadIncludeOperators: Bool = true

    // v5 Optional-backed Rotary Dial & Trackpad fields (backwards-compatible)
    public var dialMode: String? = nil // "brush", "zoom", "volume", "scrub", "scroll", "custom"
    public var dialTargetAppPath: String? = nil
    public var dialLeftKey: String? = nil
    public var dialLeftMods: [String]? = nil
    public var dialRightKey: String? = nil
    public var dialRightMods: [String]? = nil
    public var trackpadSensitivity: Double? = nil
    public var defaultDisplayIndex: Int? = nil

    public var effectiveDefaultDisplay: Int {
        get { max(0, defaultDisplayIndex ?? 0) }
        set { defaultDisplayIndex = max(0, newValue) }
    }

    public var effectiveDialMode: String {
        get { dialMode ?? "brush" }
        set { dialMode = newValue }
    }
    public var effectiveDialTargetApp: String {
        get { dialTargetAppPath ?? "" }
        set { dialTargetAppPath = newValue }
    }
    public var effectiveTrackpadSensitivity: Double {
        get { trackpadSensitivity ?? 1.5 }
        set { trackpadSensitivity = newValue }
    }

    public init(type: WidgetType) {
        self.type = type
    }
}

// MARK: - Grid Items & Pages

public enum PadItemKind: String, Codable {
    case button = "button"
    case widget = "widget"
}

public struct PadItem: Codable, Equatable, Identifiable {
    public var id: UUID = UUID()
    public var col: Int
    public var row: Int
    public var colSpan: Int = 1
    public var rowSpan: Int = 1
    public var kind: PadItemKind
    public var label: String
    public var subtitle: String = ""
    public var icon: String = "⚡"
    public var colorOverride: String = ""
    public var action: PadAction? = nil
    public var widget: WidgetConfig? = nil

    public init(
        id: UUID = UUID(),
        col: Int,
        row: Int,
        colSpan: Int = 1,
        rowSpan: Int = 1,
        kind: PadItemKind = .button,
        label: String,
        subtitle: String = "",
        icon: String = "⚡",
        colorOverride: String = "",
        action: PadAction? = nil,
        widget: WidgetConfig? = nil
    ) {
        self.id = id
        self.col = col
        self.row = row
        self.colSpan = colSpan
        self.rowSpan = rowSpan
        self.kind = kind
        self.label = label
        self.subtitle = subtitle
        self.icon = icon
        self.colorOverride = colorOverride
        self.action = action
        self.widget = widget
    }
}

public struct PadPage: Codable, Equatable, Identifiable {
    public var id: UUID = UUID()
    public var name: String
    public var icon: String = "🎛️"
    public var parentId: UUID? = nil
    public var columns: Int = 5
    public var rows: Int = 3
    public var themeOverride: ThemeID? = nil
    public var items: [PadItem] = []

    /// Auto-Profile: when this app path is frontmost on the Mac (e.g. "/Applications/PhotoCraft.app"),
    /// connected tablets automatically switch to this page!
    public var autoSwitchAppPath: String? = nil
    /// Allows hiding/disabling any page (e.g. Plex or qBittorrent) without deleting its configuration!
    public var isHidden: Bool? = nil

    public var effectiveAutoSwitchAppPath: String {
        get { autoSwitchAppPath ?? "" }
        set { autoSwitchAppPath = newValue.isEmpty ? nil : newValue }
    }
    public var effectiveIsHidden: Bool {
        get { isHidden ?? false }
        set { isHidden = newValue ? true : nil }
    }

    public init(
        id: UUID = UUID(),
        name: String,
        icon: String = "🎛️",
        parentId: UUID? = nil,
        columns: Int = 5,
        rows: Int = 3,
        themeOverride: ThemeID? = nil,
        autoSwitchAppPath: String? = nil,
        items: [PadItem] = []
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.parentId = parentId
        self.columns = columns
        self.rows = rows
        self.themeOverride = themeOverride
        self.autoSwitchAppPath = autoSwitchAppPath
        self.items = items
    }
}

// MARK: - Pairing & App Config

public struct PairedDevice: Codable, Equatable, Identifiable {
    public var id: UUID = UUID()
    public var name: String
    public var remoteAddress: String
    public var userAgent: String
    public var token: String
    public var pairedAt: Date

    public init(id: UUID = UUID(), name: String, remoteAddress: String, userAgent: String, token: String, pairedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.remoteAddress = remoteAddress
        self.userAgent = userAgent
        self.token = token
        self.pairedAt = pairedAt
    }
}

public struct AppConfig: Codable, Equatable {
    public var schemaVersion: Int? = 7
    public var serverPort: UInt16 = 7341
    public var requirePairingPin: Bool = true
    public var activeTheme: ThemeID = .obsidian
    public var customTheme: CustomThemeSettings = CustomThemeSettings()
    public var transitionStyle: TransitionStyle = .slide
    public var soundFeedbackOnPad: Bool = true
    public var keepAwakeOnPad: Bool = true
    public var photoSlideshowFolder: String = ""
    public var pages: [PadPage] = []
    public var pairedDevices: [PairedDevice] = []

    // v5 Optional-backed Pro Settings (backwards-compatible with saved v4 configs!)
    public var autoSwitchPagesByApp: Bool? = true
    public var standbyEnabled: Bool? = true
    public var standbyTimeoutMinutes: Int? = 10
    public var soundPack: SoundPackID? = .thock

    public var effectiveAutoSwitch: Bool {
        get { autoSwitchPagesByApp ?? true }
        set { autoSwitchPagesByApp = newValue }
    }
    public var effectiveStandbyEnabled: Bool {
        get { standbyEnabled ?? true }
        set { standbyEnabled = newValue }
    }
    public var effectiveStandbyMinutes: Int {
        get { max(1, standbyTimeoutMinutes ?? 10) }
        set { standbyTimeoutMinutes = max(1, newValue) }
    }
    public var effectiveSoundPack: SoundPackID {
        get { soundPack ?? .thock }
        set { soundPack = newValue }
    }

    // v6 qBittorrent & Plex Server Local Integration Settings
    public var qbitURL: String? = nil
    public var qbitUsername: String? = nil
    public var qbitPassword: String? = nil
    public var plexURL: String? = nil
    public var plexToken: String? = nil

    public var effectiveQBitURL: String {
        get {
            let s = (qbitURL ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if s.isEmpty || s.hasSuffix(":5560") {
                return "http://127.0.0.1:8080"
            }
            return s
        }
        set { qbitURL = newValue }
    }
    public var effectiveQBitUsername: String {
        get { qbitUsername ?? "admin" }
        set { qbitUsername = newValue }
    }
    public var effectiveQBitPassword: String {
        get { qbitPassword ?? "" }
        set { qbitPassword = newValue }
    }
    public var effectivePlexURL: String {
        get {
            let s = (plexURL ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return s.isEmpty ? "http://127.0.0.1:32400" : s
        }
        set { plexURL = newValue }
    }
    public var effectivePlexToken: String {
        get { plexToken ?? "" }
        set { plexToken = newValue }
    }

    // v7 Auto-Bridge qBittorrent -> Plex & Optional Module Switches (Portable across any Mac!)
    public var qbitIntegrationEnabled: Bool? = nil
    public var plexIntegrationEnabled: Bool? = nil
    public var autoScanPlexOnTorrentComplete: Bool? = true
    public var sleepDisplaysWhenTorrentsFinish: Bool? = false

    public var effectiveQBitEnabled: Bool {
        get {
            if let explicit = qbitIntegrationEnabled { return explicit }
            return FileManager.default.fileExists(atPath: "/Applications/qbittorrent.app")
        }
        set { qbitIntegrationEnabled = newValue }
    }
    public var effectivePlexEnabled: Bool {
        get {
            if let explicit = plexIntegrationEnabled { return explicit }
            return FileManager.default.fileExists(atPath: "/Applications/Plex Media Server.app")
                || FileManager.default.fileExists(atPath: "/Applications/Plex.app")
        }
        set { plexIntegrationEnabled = newValue }
    }

    public var effectiveAutoScanPlex: Bool {
        get { autoScanPlexOnTorrentComplete ?? true }
        set { autoScanPlexOnTorrentComplete = newValue }
    }
    public var effectiveSleepWhenTorrentsDone: Bool {
        get { sleepDisplaysWhenTorrentsFinish ?? false }
        set { sleepDisplaysWhenTorrentsFinish = newValue }
    }

    // v8 Multi-Language & Security Hardening Settings
    public var language: AppLanguage? = .auto
    public var networkScope: NetworkSecurityScope? = .lanAndTailscale
    public var allowCustomScripts: Bool? = true
    public var allowRemoteFileDownloads: Bool? = true

    public var effectiveLanguage: AppLanguage {
        get { language ?? .auto }
        set { language = newValue }
    }
    public var effectiveNetworkScope: NetworkSecurityScope {
        get { networkScope ?? .lanAndTailscale }
        set { networkScope = newValue }
    }
    public var effectiveAllowCustomScripts: Bool {
        get { allowCustomScripts ?? true }
        set { allowCustomScripts = newValue }
    }
    public var effectiveAllowFileDownloads: Bool {
        get { allowRemoteFileDownloads ?? true }
        set { allowRemoteFileDownloads = newValue }
    }

    public init() {}
}

// MARK: - Live Telemetry Broadcast State

public struct AccessoryBattery: Codable, Equatable {
    public var name: String
    public var percent: Int

    public init(name: String, percent: Int) {
        self.name = name
        self.percent = percent
    }
}

public struct ClipboardEntry: Codable, Equatable, Identifiable {
    public var id: String
    public var preview: String
    public var timeLabel: String

    public init(id: String, preview: String, timeLabel: String) {
        self.id = id
        self.preview = preview
        self.timeLabel = timeLabel
    }
}

public struct QBitTorrentItem: Codable, Equatable, Identifiable {
    public var id: String { hash }
    public var hash: String
    public var name: String
    public var progressPct: Int
    public var dlspeedKBps: Double
    public var etaLabel: String
    public var stateLabel: String
    public var isPaused: Bool

    public init(hash: String, name: String, progressPct: Int, dlspeedKBps: Double, etaLabel: String, stateLabel: String, isPaused: Bool) {
        self.hash = hash
        self.name = name
        self.progressPct = progressPct
        self.dlspeedKBps = dlspeedKBps
        self.etaLabel = etaLabel
        self.stateLabel = stateLabel
        self.isPaused = isPaused
    }
}

public struct PlexSessionItem: Codable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var subtitle: String
    public var player: String
    public var state: String
    public var progressPct: Int
    public var qualityLabel: String

    public init(id: String, title: String, subtitle: String, player: String, state: String, progressPct: Int, qualityLabel: String) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.player = player
        self.state = state
        self.progressPct = progressPct
        self.qualityLabel = qualityLabel
    }
}

public struct DiskVolumeItem: Codable, Equatable, Identifiable {
    public var id: String { path }
    public var name: String
    public var path: String
    public var freeLabel: String
    public var totalLabel: String
    public var usedPct: Int
    public var ejectable: Bool

    public init(name: String, path: String, freeLabel: String, totalLabel: String, usedPct: Int, ejectable: Bool) {
        self.name = name
        self.path = path
        self.freeLabel = freeLabel
        self.totalLabel = totalLabel
        self.usedPct = usedPct
        self.ejectable = ejectable
    }
}

public struct LiveSystemState: Codable, Equatable {
    public var outputVolume: Int = 50
    public var outputMuted: Bool = false
    public var currentAudioDevice: String = "Default Output"
    public var audioDevices: [String] = []
    public var inputVolume: Int = 75
    public var inputMuted: Bool = false

    public var nowPlayingTitle: String = "Not Playing"
    public var nowPlayingArtist: String = ""
    public var nowPlayingApp: String = ""
    public var nowPlayingArtworkURL: String = ""
    public var isPlaying: Bool = false
    public var trackPosition: Double = 0
    public var trackDuration: Double = 0

    public var frontmostApp: String = "Finder"
    public var frontmostAppPath: String = ""
    public var macIdleSeconds: Int = 0
    public var clipboardItems: [ClipboardEntry] = []

    public var darkModeEnabled: Bool = true
    public var keepMacAwakeActive: Bool = false
    public var focusModeActive: Bool = false
    public var desktopIconsVisible: Bool = true
    public var micPeakLevel: Int = 0

    public var cpuUsage: Int = 0
    public var memoryUsage: Int = 0
    public var netRxKBps: Double = 0
    public var netTxKBps: Double = 0
    public var macBatteryPercent: Int = 100
    public var macBatteryCharging: Bool = false
    public var accessories: [AccessoryBattery] = []

    public var weatherTemp: Double = 19.0
    public var weatherTempMax: Double = 23.0
    public var weatherTempMin: Double = 12.0
    public var weatherWindKmh: Double = 9.0
    public var weatherHumidity: Int = 48
    public var weatherIconCode: String = "sun"
    public var weatherCondition: String = "Despejado"
    public var weatherCity: String = "Localizando..."
    public var weatherLoaded: Bool = false
    public var photoCount: Int = 0
    public var displayCount: Int = 1
    public var screenCaptureAuthorized: Bool = false
    public var accessibilityTrusted: Bool = false
    public var clientOnLocalLAN: Bool = true

    // Live Spotify & YouTube Dedicated Telemetry
    public var spotifyRunning: Bool = false
    public var spotifyPlaying: Bool = false
    public var spotifyShuffle: Bool = false
    public var spotifyRepeat: Bool = false
    public var spotifyVolume: Int = 80
    public var youtubeActive: Bool = false
    public var youtubeTitle: String = ""
    public var youtubeBrowser: String = ""

    // Live qBittorrent Telemetry
    public var qbitInstalled: Bool = false
    public var qbitOnline: Bool = false
    public var qbitWebUIDisabledInIni: Bool = false
    public var qbitAuthRequired: Bool = false
    public var qbitDlSpeedKBps: Double = 0
    public var qbitUpSpeedKBps: Double = 0
    public var qbitAltSpeedEnabled: Bool = false
    public var qbitActiveCount: Int = 0
    public var qbitTorrents: [QBitTorrentItem] = []

    // Live Plex Media Server Telemetry
    public var plexOnline: Bool = false
    public var plexTokenFound: Bool = false
    public var plexActiveStreams: Int = 0
    public var plexLibraryCount: Int = 0
    public var plexScanning: Bool = false
    public var plexSessions: [PlexSessionItem] = []

    // Live Tailscale Remote Access Telemetry
    public var tailscaleInstalled: Bool = false
    public var tailscaleConnected: Bool = false
    public var tailscaleIP: String = ""
    public var tailscaleDNS: String = ""

    // v7 Dual-Monitor Dimmer, Storage Disks, Cinema Sleep Timer & Auto-Plex Toast
    public var secondMonitorBlackout: Bool = false
    public var monitorSoftwareBrightness: Int = 100
    public var sleepTimerRemainingSec: Int = 0
    public var mountedDisks: [DiskVolumeItem] = []
    public var latestToastId: String = ""
    public var latestToastMessage: String = ""

    public var serverBuildId: String = ""
    public var serverTimestamp: Double = Date().timeIntervalSince1970

    public init() {}
}
