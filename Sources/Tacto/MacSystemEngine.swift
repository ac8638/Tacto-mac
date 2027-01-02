import Foundation
import AppKit
import CoreGraphics
import ScreenCaptureKit
import CommonCrypto
import Security
import CoreAudio
import AudioToolbox
import AVFoundation
import ApplicationServices
import IOKit.ps
import Darwin

// MARK: - Native macOS Control, Audio, Shortcuts & Telemetry Engine

public final class MacSystemEngine {
    public static let shared = MacSystemEngine()

    private var prevUserTicks: UInt64 = 0
    private var prevSysTicks: UInt64 = 0
    private var prevIdleTicks: UInt64 = 0
    private var prevNiceTicks: UInt64 = 0

    private var prevNetRxBytes: UInt64 = 0
    private var prevNetTxBytes: UInt64 = 0
    private var prevNetTimestamp: TimeInterval = 0

    private var savedMicVolumeBeforeMute: Int = 80
    private var cachedAppIcons: [String: Data] = [:]
    private let iconLock = NSLock()

    private var cachedAccessories: [AccessoryBattery] = []
    private var lastAccessoryCheck: TimeInterval = 0

    private var cachedNowPlaying: (title: String, artist: String, app: String, artwork: String, playing: Bool, pos: Double, dur: Double) = ("Listo para reproducir", "", "", "", false, 0, 0)
    private var cachedSpotifyMeta: (running: Bool, playing: Bool, shuffle: Bool, repeating: Bool, vol: Int) = (false, false, false, false, 80)
    private var cachedMusicMeta: (running: Bool, vol: Int) = (false, 80)
    private var cachedYouTubeMeta: (active: Bool, title: String, browser: String) = (false, "", "")
    private var lastNowPlayingCheck: TimeInterval = 0
    private var lastYouTubeTabCheck: TimeInterval = 0
    private var nowPlayingPollInFlight: Bool = false
    private var lastTrashPoll: TimeInterval = 0
    private var cachedTrash: (count: Int, label: String) = (0, "Vacía")

    // High-efficiency caches to eliminate repeated CoreAudio, stat(), & disk reads in collectLiveState()
    private var cachedAudioDevicesSnap: (devices: [(id: AudioDeviceID, name: String)], currentName: String, ts: TimeInterval) = ([], "Default Output", 0)
    private var cachedQBitIniSnap: (url: String, username: String, webUIEnabled: Bool, ts: TimeInterval) = ("http://127.0.0.1:8080", "admin", false, 0)
    private var cachedTailscaleSnap: (installed: Bool, ip: String, dns: String, peers: Int, ts: TimeInterval) = (false, "", "", -1, 0)
    private var cachedInstalledAppsSnap: (qbit: Bool, obsidian: Bool, ts: TimeInterval) = (false, false, 0)
    private var cachedSlideshowPhotos: (folder: String, urls: [URL], ts: TimeInterval) = ("", [], 0)

    // Pre-compiled in-process NSAppleScript cache (eliminates /usr/bin/osascript fork/exec overhead!)
    private let appleScriptQueue = DispatchQueue(label: "app.tacto.applescript", qos: .utility)
    private var compiledAppleScripts: [String: NSAppleScript] = [:]

    private var approvedSpotlightPaths = Set<String>()
    private let spotlightPathsLock = NSLock()

    // Native macOS MediaRemote.framework dynamic loader (same API used by Control Center & AirPods!)
    private typealias MRMediaRemoteSendCommandFn = @convention(c) (UInt32, AnyObject?) -> Bool
    private lazy var mrSendCommand: MRMediaRemoteSendCommandFn? = {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY),
              let sym = dlsym(handle, "MRMediaRemoteSendCommand") else {
            return nil
        }
        return unsafeBitCast(sym, to: MRMediaRemoteSendCommandFn.self)
    }()

    private var cachedWeather: (temp: Double, tMax: Double, tMin: Double, wind: Double, hum: Int, icon: String, condition: String, city: String, loaded: Bool) = (19.0, 23.0, 12.0, 8.0, 48, "sun", "Cargando clima...", "Localizando...", false)
    private var lastWeatherCheck: TimeInterval = 0
    private var lastWeatherKey: String = ""
    private var autoLocatedCoords: (city: String, lat: Double, lon: Double)? = nil
    private var isAutoLocating: Bool = false

    private var caffeinateProcess: Process? = nil
    private var focusModeSimState: Bool = false
    private var desktopIconsState: Bool = true
    private var vuRecorder: AVAudioRecorder? = nil

    private var lastKnownOutputVolume: Int = 50
    private var lastPadInteractionTimestamp: TimeInterval = Date().timeIntervalSince1970
    private var lastPasteboardChangeCount: Int = -1
    private var clipboardBuffer: [(entry: ClipboardEntry, fullText: String)] = []
    private let clipboardLock = NSLock()
    private var mouseDragButtonDown: Bool = false

    // qBittorrent & Plex Live Telemetry Cache
    private lazy var qbitSession: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 3.5
        cfg.httpShouldSetCookies = true
        cfg.httpCookieAcceptPolicy = .always
        return URLSession(configuration: cfg)
    }()
    private var lastQBitPoll: TimeInterval = 0
    private var qbitLoginInFlight: Bool = false
    private var cachedQBit: (online: Bool, authReq: Bool, dlKB: Double, upKB: Double, altSpeed: Bool, activeCount: Int, items: [QBitTorrentItem]) = (false, false, 0, 0, false, 0, [])

    private var lastPlexPoll: TimeInterval = 0
    private var lastPlexSectionsPoll: TimeInterval = 0
    private var cachedPlexTokenAuto: String? = nil
    private var cachedPlex: (online: Bool, tokenFound: Bool, streams: Int, libs: Int, scanning: Bool, sessions: [PlexSessionItem]) = (false, false, 0, 0, false, [])

    private var lastTailscaleDNSCheck: TimeInterval = 0
    private var cachedTailscaleDNS: String = ""
    private var cachedTailscalePeerCount: Int = -1

    // v7 Auto qBit->Plex Bridge, Dual-Monitor Overlays, Disks & Cinema Sleep Timer
    private var hasSeededTorrentMap: Bool = false
    private var knownTorrentProgress: [String: Int] = [:]
    private var prevActiveDownloadingCount: Int = 0
    private var latestToast: (id: String, message: String) = ("", "")

    private var monitorOverlays: [CGDirectDisplayID: NSWindow] = [:]
    private var secondMonitorBlackoutOn: Bool = false
    private var monitorBrightnessPct: Int = 100

    private var lastDisksPoll: TimeInterval = 0
    private var cachedDisks: [DiskVolumeItem] = []

    private var sleepTimerSecRemaining: Double = 0
    private var preSleepFadeVolume: Int? = nil

    private var cachedSCDisplays: [SCDisplay] = []
    private var lastSCDisplaysFetch: TimeInterval = 0
    private var scCaptureBlockedUntilManualRetry: Bool = false
    private var scCaptureVerifiedWorking: Bool = false
    private let scLock = NSLock()

    private init() {
        resolveAutoLocationIfNeeded()
        pollClipboardIfNeeded()
    }

    public func recordPadInteraction() {
        lastPadInteractionTimestamp = Date().timeIntervalSince1970
    }

    // MARK: - Accessibility Permission Helper

    public func isAccessibilityTrusted(prompt: Bool = false) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    public func openAccessibilitySettings() {
        _ = isAccessibilityTrusted(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            DispatchQueue.main.async {
                NSWorkspace.shared.open(url)
            }
        }
    }

    // MARK: - Action Execution Dispatcher

    public func execute(action: PadAction, config: AppConfig) -> String {
        switch action.type {
        case .keyboardShortcut:
            if !action.targetAppPath.isEmpty {
                focusRunningAppIfNeeded(appPath: action.targetAppPath)
            }
            sendKeyboardShortcut(key: action.key, modifiers: action.modifiers)
            return "Shortcut \(action.modifiers.joined(separator: "+"))+\(action.key)"

        case .multiMacro:
            DispatchQueue.global(qos: .userInitiated).async {
                for step in action.macroSteps {
                    if step.stepType == "delay" {
                        let ms = max(10, min(step.delayMs, 10_000))
                        usleep(useconds_t(ms * 1000))
                    } else if step.stepType == "text" {
                        self.typeUnicodeText(step.text)
                    } else {
                        self.sendKeyboardShortcut(key: step.key, modifiers: step.modifiers)
                    }
                }
            }
            return "Executed \(action.macroSteps.count)-step macro"

        case .typeText:
            typeUnicodeText(action.text)
            return "Typed text snippet"

        case .mediaControl:
            executeMediaCommand(action.mediaCommand)
            return "Media: \(action.mediaCommand.displayName)"

        case .obsControl:
            return OBSWebSocketEngine.shared.executeAction(action: action, config: config)

        case .homeAssistant:
            return HomeAssistantEngine.shared.executeButtonAction(action: action, config: config)

        case .windowSnap:
            let msg = snapFrontmostWindow(action.windowSnapCommand)
            return "Ventana: \(msg)"

        case .qbitControl:
            return executeQBitCommand(action.qbitCommand, config: config)

        case .plexControl:
            return executePlexCommand(action.plexCommand, config: config)

        case .launchApp:
            launchOrFocusApplication(pathOrName: action.appPath.isEmpty ? action.appName : action.appPath)
            return "App: \(action.appName.isEmpty ? action.appPath : action.appName)"

        case .runShortcut:
            runMacShortcut(named: action.shortcutName, input: action.shortcutInput)
            return "Atajo Siri: \(action.shortcutName)"

        case .quickNote:
            let prefilled = action.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !prefilled.isEmpty {
                return saveQuickNoteFromPad(text: prefilled, target: action.noteTarget)
            }
            if action.noteTarget == "obsidian" && FileManager.default.fileExists(atPath: "/Applications/Obsidian.app") {
                launchOrFocusApplication(pathOrName: "/Applications/Obsidian.app")
                return "Abierto Obsidian"
            }
            launchOrFocusApplication(pathOrName: "/System/Applications/Notes.app")
            return "Abierto Notas de Apple"

        case .midiMessage:
            return MacMIDIEngine.shared.executeAction(action)

        case .switchAudioOutput:
            let switched = switchAudioOutputDevice(preferredName: action.audioDeviceName)
            return "Audio Output: \(switched)"

        case .systemAction:
            executeSystemCommand(action.systemCommand)
            return "System: \(action.systemCommand.displayName)"

        case .openURL:
            openURLOrPath(action.urlOrPath, preferredBrowser: action.preferredBrowser)
            return "Opened \(action.urlOrPath)"

        case .httpWebhook:
            executeWebhook(action: action)
            return "Webhook → \(action.webhookMethod) \(action.webhookURL)"

        case .shellOrAppleScript:
            guard config.effectiveAllowCustomScripts else {
                return "Scripts bloqueados en ajustes de seguridad"
            }
            runCustomScript(kind: action.scriptKind, source: action.scriptSource)
            return "Executed \(action.scriptKind)"

        case .openPage, .goBack:
            return "Navigation handled on client"
        }
    }

    // MARK: - Numpad Direct Key Execution

    public func sendNumpadKey(_ token: String) {
        let map: [String: CGKeyCode] = [
            "0": 82, "1": 83, "2": 84, "3": 85, "4": 86,
            "5": 87, "6": 88, "7": 89, "8": 91, "9": 92,
            ".": 65, ",": 65,
            "+": 69, "-": 78, "*": 67, "/": 75, "=": 81,
            "ENTER": 76, "CLEAR": 71, "BACK": 51, "TAB": 48, "ESC": 53
        ]
        if let code = map[token.uppercased()] {
            postKeyCode(code, flags: [])
        } else if token == "00" {
            postKeyCode(82, flags: [])
            usleep(20_000)
            postKeyCode(82, flags: [])
        }
    }

    // MARK: - Keyboard Synthesis via CGEvent

    public func sendKeyboardShortcut(key: String, modifiers: [String]) {
        let normalized = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return }

        var flags: CGEventFlags = []
        for mod in modifiers {
            switch mod.lowercased() {
            case "cmd", "command", "⌘": flags.insert(.maskCommand)
            case "shift", "⇧": flags.insert(.maskShift)
            case "opt", "option", "alt", "⌥": flags.insert(.maskAlternate)
            case "ctrl", "control", "⌃": flags.insert(.maskControl)
            default: break
            }
        }

        if let code = Self.keyCodeMap[normalized] {
            postKeyCode(code, flags: flags)
        } else if normalized.count == 1 {
            typeUnicodeText(normalized)
        }
    }

    private func postKeyCode(_ keyCode: CGKeyCode, flags: CGEventFlags) {
        let src = CGEventSource(stateID: .hidSystemState)
        if let down = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: true),
           let up = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: false) {
            down.flags = flags
            up.flags = flags
            down.post(tap: .cghidEventTap)
            usleep(18_000)
            up.post(tap: .cghidEventTap)
        }
    }

    public func typeUnicodeText(_ text: String) {
        guard !text.isEmpty else { return }
        let src = CGEventSource(stateID: .hidSystemState)
        let utf16 = Array(text.utf16)
        // Send in chunks of 16 UTF-16 code units for reliability across all macOS apps
        var idx = 0
        while idx < utf16.count {
            let end = min(idx + 16, utf16.count)
            var slice = Array(utf16[idx..<end])
            if let down = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: true),
               let up = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: false) {
                down.keyboardSetUnicodeString(stringLength: slice.count, unicodeString: &slice)
                up.keyboardSetUnicodeString(stringLength: slice.count, unicodeString: &slice)
                down.post(tap: .cghidEventTap)
                usleep(8_000)
                up.post(tap: .cghidEventTap)
                usleep(8_000)
            }
            idx = end
        }
    }

    // MARK: - Universal Hardware Media, MediaRemote & Direct Spotify / YouTube / Music Engine

    @discardableResult
    private func sendSystemMediaRemoteCommand(_ commandID: UInt32) -> Bool {
        if let fn = mrSendCommand {
            return fn(commandID, nil)
        }
        return false
    }

    public func executeMediaCommand(_ cmd: MediaCommand) {
        switch cmd {
        case .playPause:
            _ = executeMediaHubAction(source: "auto", op: "playPause")
        case .nextTrack:
            _ = executeMediaHubAction(source: "auto", op: "next")
        case .previousTrack:
            _ = executeMediaHubAction(source: "auto", op: "prev")
        case .volumeUp:
            let cur = getOutputVolumeState().volume
            setOutputVolume(min(100, cur + 7))
        case .volumeDown:
            let cur = getOutputVolumeState().volume
            setOutputVolume(max(0, cur - 7))
        case .muteOutput:
            let state = getOutputVolumeState()
            setOutputMuted(!state.muted)
        case .muteMic:
            toggleMicrophoneMute()
        case .brightnessUp:
            postAuxMediaKey(2) // NX_KEYTYPE_BRIGHTNESS_UP
        case .brightnessDown:
            postAuxMediaKey(3) // NX_KEYTYPE_BRIGHTNESS_DOWN
        }
    }

    @discardableResult
    public func executeMediaHubAction(source: String = "auto", op: String, value: Double = 0) -> String {
        recordPadInteraction()
        let src = source.lowercased()

        // Explicit app launchers
        if op == "openSpotify" {
            if FileManager.default.fileExists(atPath: "/Applications/Spotify.app") {
                launchOrFocusApplication(pathOrName: "/Applications/Spotify.app")
                return "Spotify abierto"
            }
            openURLOrPath("https://open.spotify.com")
            return "Spotify Web abierto"
        }
        if op == "openYouTube" {
            if cachedYouTubeMeta.active && !cachedYouTubeMeta.browser.isEmpty {
                focusYouTubeBrowserTab(browserName: cachedYouTubeMeta.browser)
                return "Pestaña YouTube enfocada"
            }
            openURLOrPath("https://www.youtube.com")
            return "YouTube abierto"
        }

        // Resolve target when source == "auto"
        let spotifyUp = NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == "com.spotify.client" }
        let musicUp = NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == "com.apple.Music" }
        let frontBundle = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
        let browserBundles: Set<String> = [
            "com.brave.Browser", "com.google.Chrome", "company.thebrowser.Browser",
            "com.apple.Safari", "com.microsoft.edgemac", "com.vivaldi.Vivaldi"
        ]

        let resolvedTarget: String
        if src == "spotify" || src == "youtube" || src == "music" {
            resolvedTarget = src
        } else if browserBundles.contains(frontBundle) && cachedYouTubeMeta.active {
            resolvedTarget = "youtube"
        } else if spotifyUp && (cachedSpotifyMeta.playing || cachedNowPlaying.app == "Spotify" || !cachedYouTubeMeta.active) {
            resolvedTarget = "spotify"
        } else if cachedYouTubeMeta.active {
            resolvedTarget = "youtube"
        } else if musicUp {
            resolvedTarget = "music"
        } else {
            resolvedTarget = "system"
        }

        // 1. Direct Spotify Control (works in background without stealing focus!)
        if resolvedTarget == "spotify" {
            if !spotifyUp && op == "playPause" && FileManager.default.fileExists(atPath: "/Applications/Spotify.app") {
                launchOrFocusApplication(pathOrName: "/Applications/Spotify.app")
                return "Abriendo Spotify..."
            }
            switch op {
            case "playPause":
                runAppleScriptAsync("if application \"Spotify\" is running then tell application \"Spotify\" to playpause")
                cachedSpotifyMeta.playing.toggle()
                cachedNowPlaying.playing = cachedSpotifyMeta.playing
                lastNowPlayingCheck = 0
                return "Spotify: Play/Pausa"
            case "next":
                runAppleScriptAsync("if application \"Spotify\" is running then tell application \"Spotify\" to next track")
                lastNowPlayingCheck = 0
                return "Spotify: Siguiente canción"
            case "prev":
                runAppleScriptAsync("if application \"Spotify\" is running then tell application \"Spotify\" to previous track")
                lastNowPlayingCheck = 0
                return "Spotify: Canción anterior"
            case "back10":
                runAppleScriptAsync("if application \"Spotify\" is running then tell application \"Spotify\" to set player position to (player position - 10)")
                cachedNowPlaying.pos = max(0, cachedNowPlaying.pos - 10)
                return "Spotify: −10s"
            case "fwd10":
                runAppleScriptAsync("if application \"Spotify\" is running then tell application \"Spotify\" to set player position to (player position + 10)")
                cachedNowPlaying.pos = min(cachedNowPlaying.dur, cachedNowPlaying.pos + 10)
                return "Spotify: +10s"
            case "seekPct":
                seekMediaTrack(fraction: max(0, min(1.0, value / 100.0)))
                return "Spotify: Salto de tiempo"
            case "toggleShuffle":
                let nextVal = !cachedSpotifyMeta.shuffle
                cachedSpotifyMeta.shuffle = nextVal
                runAppleScriptAsync("if application \"Spotify\" is running then tell application \"Spotify\" to set shuffling to \(nextVal ? "true" : "false")")
                return nextVal ? "Spotify: Aleatorio ON" : "Spotify: Aleatorio OFF"
            case "toggleRepeat":
                let nextVal = !cachedSpotifyMeta.repeating
                cachedSpotifyMeta.repeating = nextVal
                runAppleScriptAsync("if application \"Spotify\" is running then tell application \"Spotify\" to set repeating to \(nextVal ? "true" : "false")")
                return nextVal ? "Spotify: Repetir ON" : "Spotify: Repetir OFF"
            case "spotifyVolDelta":
                let nextVol = max(0, min(100, cachedSpotifyMeta.vol + Int(round(value))))
                cachedSpotifyMeta.vol = nextVol
                runAppleScriptAsync("if application \"Spotify\" is running then tell application \"Spotify\" to set sound volume to \(nextVol)")
                return "Volumen Spotify: \(nextVol)%"
            case "spotifyVolSet":
                let nextVol = max(0, min(100, Int(round(value))))
                cachedSpotifyMeta.vol = nextVol
                runAppleScriptAsync("if application \"Spotify\" is running then tell application \"Spotify\" to set sound volume to \(nextVol)")
                return "Volumen Spotify: \(nextVol)%"
            default:
                break
            }
        }

        // 2. Direct Apple Music Control
        if resolvedTarget == "music" && musicUp {
            switch op {
            case "playPause":
                runAppleScriptAsync("tell application \"Music\" to playpause")
                lastNowPlayingCheck = 0
                return "Music: Play/Pausa"
            case "next":
                runAppleScriptAsync("tell application \"Music\" to next track")
                lastNowPlayingCheck = 0
                return "Music: Siguiente"
            case "prev":
                runAppleScriptAsync("tell application \"Music\" to previous track")
                lastNowPlayingCheck = 0
                return "Music: Anterior"
            case "back10":
                runAppleScriptAsync("tell application \"Music\" to set player position to (player position - 10)")
                return "Music: −10s"
            case "fwd10":
                runAppleScriptAsync("tell application \"Music\" to set player position to (player position + 10)")
                return "Music: +10s"
            case "seekPct":
                seekMediaTrack(fraction: max(0, min(1.0, value / 100.0)))
                return "Music: Posición"
            default:
                break
            }
        }

        // 3. Direct YouTube & YouTube Music Browser Control (Brave, Chrome, Arc, Edge, Vivaldi, Safari)
        if resolvedTarget == "youtube" {
            return controlYouTubeInBrowsers(op: op, value: value)
        }

        // 4. Universal MediaRemote fallback (Control Center / AirPods channel) + HID media keys
        switch op {
        case "playPause":
            if !sendSystemMediaRemoteCommand(2) { postAuxMediaKey(16) }
            return "Media: Play/Pausa"
        case "next":
            if !sendSystemMediaRemoteCommand(4) { postAuxMediaKey(17) }
            return "Media: Siguiente"
        case "prev":
            if !sendSystemMediaRemoteCommand(5) { postAuxMediaKey(18) }
            return "Media: Anterior"
        default:
            return "Media: \(op)"
        }
    }

    private func focusYouTubeBrowserTab(browserName: String) {
        let isSafari = (browserName == "Safari")
        let script: String
        if isSafari {
            script = """
            tell application "Safari"
                activate
                repeat with w in windows
                    set tIdx to 0
                    repeat with t in tabs of w
                        set tIdx to tIdx + 1
                        set u to URL of t
                        if u contains "youtube.com" or u contains "youtu.be" then
                            set current tab of w to t
                            set index of w to 1
                            return "OK"
                        end if
                    end repeat
                end repeat
            end tell
            """
        } else {
            script = """
            tell application "\(browserName)"
                activate
                repeat with w in windows
                    set tIdx to 0
                    repeat with t in tabs of w
                        set tIdx to tIdx + 1
                        set u to URL of t
                        if u contains "youtube.com" or u contains "youtu.be" then
                            set active tab index of w to tIdx
                            set index of w to 1
                            return "OK"
                        end if
                    end repeat
                end repeat
            end tell
            """
        }
        _ = runProcessCapture("/usr/bin/osascript", ["-e", script])
    }

    private func controlYouTubeInBrowsers(op: String, value: Double) -> String {
        let chromiumBrowsers = ["Brave Browser", "Google Chrome", "Arc", "Microsoft Edge", "Vivaldi"]
        let runningNames = Set(NSWorkspace.shared.runningApplications.compactMap { $0.localizedName })
        let activeBrowser: String = (!cachedYouTubeMeta.browser.isEmpty && runningNames.contains(cachedYouTubeMeta.browser))
            ? cachedYouTubeMeta.browser
            : (chromiumBrowsers.first(where: { runningNames.contains($0) }) ?? (runningNames.contains("Safari") ? "Safari" : ""))

        // Build optional zero-focus JavaScript snippet (works silently in background if "Allow JS from Apple Events" is enabled)
        var jsSnippet = ""
        switch op {
        case "playPause":
            jsSnippet = "(function(){var v=document.querySelector('video');if(!v)return 'NO';if(v.paused)v.play();else v.pause();return 'OK';})()"
        case "next":
            jsSnippet = "(function(){var b=document.querySelector('.ytp-next-button, tp-yt-paper-icon-button.next-button');if(b){b.click();return 'OK';}return 'NO';})()"
        case "prev":
            jsSnippet = "(function(){var b=document.querySelector('.ytp-prev-button, tp-yt-paper-icon-button.previous-button');if(b){b.click();return 'OK';}var v=document.querySelector('video');if(v){v.currentTime=0;return 'OK';}return 'NO';})()"
        case "back10":
            jsSnippet = "(function(){var v=document.querySelector('video');if(!v)return 'NO';v.currentTime=Math.max(0,v.currentTime-10);return 'OK';})()"
        case "fwd10":
            jsSnippet = "(function(){var v=document.querySelector('video');if(!v)return 'NO';v.currentTime=Math.min(v.duration||999999,v.currentTime+10);return 'OK';})()"
        case "seekPct":
            let frac = max(0.0, min(1.0, value / 100.0))
            jsSnippet = "(function(){var v=document.querySelector('video');if(!v||!v.duration)return 'NO';v.currentTime=v.duration*\(frac);return 'OK';})()"
        case "ytMute":
            jsSnippet = "(function(){var v=document.querySelector('video');if(!v)return 'NO';v.muted=!v.muted;return 'OK';})()"
        case "ytCaptions":
            jsSnippet = "(function(){var b=document.querySelector('.ytp-subtitles-button');if(b){b.click();return 'OK';}return 'NO';})()"
        case "ytSpeed":
            let spd = max(0.5, min(2.5, value > 0 ? value : 1.0))
            jsSnippet = "(function(){var v=document.querySelector('video');if(!v)return 'NO';v.playbackRate=\(spd);return 'OK';})()"
        default:
            break
        }

        lastYouTubeTabCheck = 0
        if !activeBrowser.isEmpty && !jsSnippet.isEmpty {
            let escapedJS = jsSnippet.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            let appleScript: String
            if activeBrowser == "Safari" {
                appleScript = """
                tell application "Safari"
                    repeat with w in windows
                        repeat with t in tabs of w
                            if (URL of t contains "youtube.com" or URL of t contains "youtu.be") then
                                try
                                    return do JavaScript "\(escapedJS)" in t
                                end try
                            end if
                        end repeat
                    end repeat
                end tell
                return "ERR"
                """
            } else {
                appleScript = """
                tell application "\(activeBrowser)"
                    repeat with w in windows
                        repeat with t in tabs of w
                            if (URL of t contains "youtube.com" or URL of t contains "youtu.be") then
                                try
                                    return execute t javascript "\(escapedJS)"
                                end try
                            end if
                        end repeat
                    end repeat
                end tell
                return "ERR"
                """
            }
            let res = runProcessCapture("/usr/bin/osascript", ["-e", appleScript]).trimmingCharacters(in: .whitespacesAndNewlines)
            if res == "OK" {
                lastNowPlayingCheck = 0
                return "YouTube: \(op)"
            }
        }

        // Tier 2: Background MediaRemote for Play/Pause/Next/Prev when browser registered NowPlaying session!
        if op == "playPause" && sendSystemMediaRemoteCommand(2) {
            cachedNowPlaying.playing.toggle()
            return "YouTube: Play/Pausa"
        }

        // Tier 3: Focus YouTube tab in browser and trigger official YouTube keyboard shortcut
        guard !activeBrowser.isEmpty else {
            openURLOrPath("https://www.youtube.com")
            return "Abriendo YouTube..."
        }
        focusYouTubeBrowserTab(browserName: activeBrowser)
        usleep(65_000)

        switch op {
        case "playPause":
            sendKeyboardShortcut(key: "k", modifiers: [])
            return "YouTube: Play/Pausa (K)"
        case "next":
            sendKeyboardShortcut(key: "n", modifiers: ["shift"])
            return "YouTube: Siguiente vídeo (⇧N)"
        case "prev":
            sendKeyboardShortcut(key: "p", modifiers: ["shift"])
            return "YouTube: Vídeo anterior (⇧P)"
        case "back10":
            sendKeyboardShortcut(key: "j", modifiers: [])
            return "YouTube: −10s (J)"
        case "fwd10":
            sendKeyboardShortcut(key: "l", modifiers: [])
            return "YouTube: +10s (L)"
        case "ytMute":
            sendKeyboardShortcut(key: "m", modifiers: [])
            return "YouTube: Silenciar (M)"
        case "ytCaptions":
            sendKeyboardShortcut(key: "c", modifiers: [])
            return "YouTube: Subtítulos (C)"
        case "ytTheater":
            sendKeyboardShortcut(key: "t", modifiers: [])
            return "YouTube: Modo Cine (T)"
        case "ytFullscreen":
            sendKeyboardShortcut(key: "f", modifiers: [])
            return "YouTube: Pantalla completa (F)"
        case "ytSpeed":
            if value > 1.05 {
                sendKeyboardShortcut(key: ".", modifiers: ["shift"])
                return "YouTube: Velocidad +"
            } else {
                sendKeyboardShortcut(key: ",", modifiers: ["shift"])
                return "YouTube: Velocidad −"
            }
        default:
            return "YouTube: \(op)"
        }
    }

    private func postAuxMediaKey(_ auxKeyType: Int32) {
        func send(down: Bool) {
            let flags: UInt = down ? 0xa00 : 0xb00
            let data1 = Int((auxKeyType << 16) | Int32(down ? 0x0a00 : 0x0b00))
            if let ev = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: NSEvent.ModifierFlags(rawValue: flags),
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: -1
            ) {
                ev.cgEvent?.post(tap: .cghidEventTap)
            }
        }
        send(down: true)
        usleep(20_000)
        send(down: false)
    }

    // MARK: - CoreAudio & AppleScript Volume / Mic / Output Device Switcher

    public func getOutputVolumeState() -> (volume: Int, muted: Bool) {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceID) == noErr, deviceID != 0 {
            var vol = Float32(0.5)
            var volSize = UInt32(MemoryLayout<Float32>.size)
            var volAddr = AudioObjectPropertyAddress(
                mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain
            )
            var hasVol = AudioObjectGetPropertyData(deviceID, &volAddr, 0, nil, &volSize, &vol) == noErr
            if !hasVol {
                var chAddr = AudioObjectPropertyAddress(
                    mSelector: kAudioDevicePropertyVolumeScalar,
                    mScope: kAudioDevicePropertyScopeOutput,
                    mElement: 1
                )
                hasVol = AudioObjectGetPropertyData(deviceID, &chAddr, 0, nil, &volSize, &vol) == noErr
            }

            var mute: UInt32 = 0
            var muteSize = UInt32(MemoryLayout<UInt32>.size)
            var muteAddr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain
            )
            let _ = AudioObjectGetPropertyData(deviceID, &muteAddr, 0, nil, &muteSize, &mute)

            if hasVol {
                let pct = max(0, min(100, Int(round(vol * 100.0))))
                lastKnownOutputVolume = pct
                return (pct, mute != 0)
            }
        }
        return (lastKnownOutputVolume, false)
    }

    public func setOutputVolume(_ percent: Int) {
        let clamped = max(0, min(100, percent))
        lastKnownOutputVolume = clamped
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var appliedViaCoreAudio = false
        if AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceID) == noErr, deviceID != 0 {
            var vol = Float32(clamped) / 100.0
            let volSize = UInt32(MemoryLayout<Float32>.size)
            var volAddr = AudioObjectPropertyAddress(
                mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain
            )
            var settable: DarwinBoolean = false
            if AudioObjectIsPropertySettable(deviceID, &volAddr, &settable) == noErr && settable.boolValue {
                if AudioObjectSetPropertyData(deviceID, &volAddr, 0, nil, volSize, &vol) == noErr {
                    appliedViaCoreAudio = true
                }
            }
            if !appliedViaCoreAudio {
                for ch: UInt32 in [0, 1, 2] {
                    var chAddr = AudioObjectPropertyAddress(
                        mSelector: kAudioDevicePropertyVolumeScalar,
                        mScope: kAudioDevicePropertyScopeOutput,
                        mElement: ch
                    )
                    var chSettable: DarwinBoolean = false
                    if AudioObjectIsPropertySettable(deviceID, &chAddr, &chSettable) == noErr && chSettable.boolValue {
                        if AudioObjectSetPropertyData(deviceID, &chAddr, 0, nil, volSize, &vol) == noErr {
                            appliedViaCoreAudio = true
                        }
                    }
                }
            }
            if appliedViaCoreAudio {
                if clamped > 0 { setOutputMuted(false) }
                return
            }
        }
        runAppleScriptAsync("set volume output volume \(clamped) without output muted")
    }

    @discardableResult
    public func stepOutputVolume(delta: Int) -> Int {
        let cur = getOutputVolumeState().volume
        let next = max(0, min(100, cur + delta))
        setOutputVolume(next)
        return next
    }

    public func setOutputMuted(_ muted: Bool) {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceID) == noErr, deviceID != 0 {
            var val: UInt32 = muted ? 1 : 0
            let valSize = UInt32(MemoryLayout<UInt32>.size)
            var muteAddr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain
            )
            if AudioObjectSetPropertyData(deviceID, &muteAddr, 0, nil, valSize, &val) == noErr {
                return
            }
        }
        runAppleScriptAsync("set volume output muted \(muted ? "true" : "false")")
    }

    public func getInputVolumeState() -> (volume: Int, muted: Bool) {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceID) == noErr, deviceID != 0 {
            var vol = Float32(0.75)
            var volSize = UInt32(MemoryLayout<Float32>.size)
            var volAddr = AudioObjectPropertyAddress(
                mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                mScope: kAudioDevicePropertyScopeInput,
                mElement: kAudioObjectPropertyElementMain
            )
            var mute: UInt32 = 0
            var muteSize = UInt32(MemoryLayout<UInt32>.size)
            var muteAddr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeInput,
                mElement: kAudioObjectPropertyElementMain
            )
            let hasVol = AudioObjectGetPropertyData(deviceID, &volAddr, 0, nil, &volSize, &vol) == noErr
            let _ = AudioObjectGetPropertyData(deviceID, &muteAddr, 0, nil, &muteSize, &mute)
            if hasVol {
                let pct = Int(round(vol * 100.0))
                return (pct, mute != 0 || pct == 0)
            }
        }
        return (75, false)
    }

    public func setInputVolume(_ percent: Int) {
        let clamped = max(0, min(100, percent))
        if clamped > 0 { savedMicVolumeBeforeMute = clamped }
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceID) == noErr, deviceID != 0 {
            var vol = Float32(clamped) / 100.0
            let volSize = UInt32(MemoryLayout<Float32>.size)
            var volAddr = AudioObjectPropertyAddress(
                mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                mScope: kAudioDevicePropertyScopeInput,
                mElement: kAudioObjectPropertyElementMain
            )
            let setOk = (AudioObjectSetPropertyData(deviceID, &volAddr, 0, nil, volSize, &vol) == noErr)

            var muteVal: UInt32 = (clamped == 0) ? 1 : 0
            var muteAddr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeInput,
                mElement: kAudioObjectPropertyElementMain
            )
            let muteOk = (AudioObjectSetPropertyData(deviceID, &muteAddr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &muteVal) == noErr)
            if setOk || muteOk {
                return
            }
        }
        runAppleScriptAsync("set volume input volume \(clamped)")
    }

    public func toggleMicrophoneMute() {
        let state = getInputVolumeState()
        if state.muted || state.volume == 0 {
            setInputVolume(max(25, savedMicVolumeBeforeMute))
        } else {
            savedMicVolumeBeforeMute = max(25, state.volume)
            setInputVolume(0)
        }
    }

    public func listOutputAudioDevices() -> [(id: AudioDeviceID, name: String)] {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &dataSize) == noErr else {
            return []
        }
        let count = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        var ids = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &dataSize, &ids) == noErr else {
            return []
        }

        var result: [(AudioDeviceID, String)] = []
        for id in ids {
            // Check output streams
            var streamAddr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyStreams,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain
            )
            var streamSize: UInt32 = 0
            if AudioObjectGetPropertyDataSize(id, &streamAddr, 0, nil, &streamSize) == noErr, streamSize > 0 {
                var nameAddr = AudioObjectPropertyAddress(
                    mSelector: kAudioObjectPropertyName,
                    mScope: kAudioObjectPropertyScopeGlobal,
                    mElement: kAudioObjectPropertyElementMain
                )
                var cfName: CFString = "" as CFString
                var nameSize = UInt32(MemoryLayout<CFString>.size)
                let status = withUnsafeMutablePointer(to: &cfName) { ptr in
                    AudioObjectGetPropertyData(id, &nameAddr, 0, nil, &nameSize, ptr)
                }
                if status == noErr {
                    result.append((id, cfName as String))
                }
            }
        }
        return result
    }

    public func cachedOutputAudioSnapshot(force: Bool = false) -> (devices: [(id: AudioDeviceID, name: String)], currentName: String) {
        let now = Date().timeIntervalSince1970
        if !force && !cachedAudioDevicesSnap.devices.isEmpty && (now - cachedAudioDevicesSnap.ts < 8.0) {
            return (cachedAudioDevicesSnap.devices, cachedAudioDevicesSnap.currentName)
        }
        let devs = listOutputAudioDevices()
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var curName = "System Output"
        if AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceID) == noErr {
            curName = devs.first(where: { $0.id == deviceID })?.name ?? "System Output"
        }
        cachedAudioDevicesSnap = (devs, curName, now)
        return (devs, curName)
    }

    public func currentOutputAudioDeviceName() -> String {
        return cachedOutputAudioSnapshot().currentName
    }

    @discardableResult
    public func switchAudioOutputDevice(preferredName: String) -> String {
        let devices = listOutputAudioDevices()
        guard !devices.isEmpty else { return "No Output Devices" }

        let currentName = currentOutputAudioDeviceName()
        let target: (id: AudioDeviceID, name: String)
        if !preferredName.isEmpty,
           let matched = devices.first(where: { $0.name.localizedCaseInsensitiveContains(preferredName) }) {
            target = matched
        } else {
            // Cycle to next output device
            if let idx = devices.firstIndex(where: { $0.name == currentName }) {
                target = devices[(idx + 1) % devices.count]
            } else {
                target = devices[0]
            }
        }

        var newID = target.id
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let _ = AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &addr,
            0,
            nil,
            UInt32(MemoryLayout<AudioDeviceID>.size),
            &newID
        )
        cachedAudioDevicesSnap.ts = 0
        let icon = target.name.localizedCaseInsensitiveContains("airpods") || target.name.localizedCaseInsensitiveContains("beats") || target.name.localizedCaseInsensitiveContains("headphone") ? "🎧" : "🔊"
        MacFloatingHUD.shared.show(icon: icon, title: target.name, subtitle: "Salida de audio del Mac")
        return target.name
    }

    @discardableResult
    public func setAppIndependentVolume(app: String, percent: Int) -> String {
        let clamped = max(0, min(100, percent))
        if app.lowercased() == "music" {
            cachedMusicMeta = (true, clamped)
            runAppleScriptAsync("if application \"Music\" is running then tell application \"Music\" to set sound volume to \(clamped)")
            return "Volumen Música: \(clamped)%"
        } else {
            cachedSpotifyMeta.vol = clamped
            runAppleScriptAsync("if application \"Spotify\" is running then tell application \"Spotify\" to set sound volume to \(clamped)")
            return "Volumen Spotify: \(clamped)%"
        }
    }

    public func saveQuickNoteFromPad(text: String, target: String) -> String {
        recordPadInteraction()
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return "Nota vacía" }

        let df = DateFormatter()
        df.dateFormat = "dd/MM/yyyy HH:mm"
        let stamp = df.string(from: Date())

        let useObsidian = (target == "obsidian") || (target == "auto" && FileManager.default.fileExists(atPath: "/Applications/Obsidian.app"))
        if useObsidian {
            let vaultDir = discoverObsidianVaultDirectory()
            try? FileManager.default.createDirectory(at: vaultDir, withIntermediateDirectories: true)
            let noteFile = vaultDir.appendingPathComponent("Notas Rápidas Tacto.md")
            let entry = "- **\(stamp)** — \(clean)\n"
            if FileManager.default.fileExists(atPath: noteFile.path),
               let handle = try? FileHandle(forWritingTo: noteFile) {
                handle.seekToEndOfFile()
                handle.write(Data(entry.utf8))
                try? handle.close()
            } else {
                let initial = "# Notas Rápidas desde Tacto\n\n\(entry)"
                try? Data(initial.utf8).write(to: noteFile, options: .atomic)
            }
            emitToast("📝 Nota guardada en Obsidian (\(vaultDir.lastPathComponent))")
            return "Guardado en Obsidian: \(noteFile.lastPathComponent)"
        }

        // Default: Native Apple Notes (Notes.app)
        let escapedHTML = clean
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\n", with: "<br>")
        let firstLine = String(clean.components(separatedBy: .newlines).first?.prefix(48) ?? "Nota Tacto")
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        let htmlBody = "<div><h1>\(firstLine)</h1></div><div><small>\(stamp) · Tacto</small></div><div><br></div><div>\(escapedHTML)</div>"
        let appleScriptEscaped = htmlBody
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let script = """
        tell application "Notes"
            try
                make new note at default folder of default account with properties {body:"\(appleScriptEscaped)"}
            on error
                make new note with properties {body:"\(appleScriptEscaped)"}
            end try
        end tell
        """
        runAppleScriptAsync(script)
        emitToast("📝 Nota guardada en Notas de Apple")
        return "Guardado en Notas de Apple"
    }

    private func discoverObsidianVaultDirectory() -> URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let obsJson = home.appendingPathComponent("Library/Application Support/obsidian/obsidian.json")
        if let data = try? Data(contentsOf: obsJson),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let vaults = json["vaults"] as? [String: [String: Any]] {
            // Prefer open vault first, then any existing vault path
            let sorted = vaults.values.sorted { (($0["open"] as? Bool) ?? false) && !(($1["open"] as? Bool) ?? false) }
            for v in sorted {
                if let p = v["path"] as? String, FileManager.default.fileExists(atPath: p) {
                    return URL(fileURLWithPath: p, isDirectory: true)
                }
            }
        }
        return home.appendingPathComponent("Documents/Obsidian Tacto", isDirectory: true)
    }

    // MARK: - Apps, Shortcuts, URLs & System Actions

    public func focusRunningAppIfNeeded(appPath: String) {
        let targetURL = URL(fileURLWithPath: appPath)
        let bundleURLStd = targetURL.standardizedFileURL
        if let front = NSWorkspace.shared.frontmostApplication,
           front.bundleURL?.standardizedFileURL == bundleURLStd {
            return // Already frontmost, zero delay!
        }
        if let running = NSWorkspace.shared.runningApplications.first(where: { $0.bundleURL?.standardizedFileURL == bundleURLStd }) {
            running.activate()
            usleep(55_000) // 55ms so PhotoCraft window receives the CGEvent keystroke cleanly
        } else if FileManager.default.fileExists(atPath: appPath) {
            // Launch if not yet open
            let sem = DispatchSemaphore(value: 0)
            NSWorkspace.shared.openApplication(at: targetURL, configuration: NSWorkspace.OpenConfiguration()) { _, _ in
                sem.signal()
            }
            _ = sem.wait(timeout: .now() + 1.5)
            usleep(120_000)
        }
    }

    public func launchOrFocusApplication(pathOrName: String) {
        let trimmed = pathOrName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if trimmed.hasPrefix("/") {
            let url = URL(fileURLWithPath: trimmed)
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
            return
        }

        let candidates = [
            "/Applications/\(trimmed).app",
            "/System/Applications/\(trimmed).app",
            "/System/Applications/Utilities/\(trimmed).app"
        ]
        for path in candidates where FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
            return
        }

        // Fallback via open -a
        runProcessAsync("/usr/bin/open", ["-a", trimmed])
    }

    public func listInstalledApps() -> [(name: String, path: String)] {
        let dirs = ["/Applications", "/System/Applications", "/System/Applications/Utilities"]
        var apps: [(String, String)] = []
        var seen = Set<String>()
        for dir in dirs {
            if let items = try? FileManager.default.contentsOfDirectory(atPath: dir) {
                for item in items where item.hasSuffix(".app") {
                    let name = String(item.dropLast(4))
                    let full = "\(dir)/\(item)"
                    if !seen.contains(name) {
                        seen.insert(name)
                        apps.append((name, full))
                    }
                }
            }
        }
        return apps.sorted { $0.0.localizedCaseInsensitiveCompare($1.0) == .orderedAscending }
    }

    public func appIconPNGData(forPath appPath: String) -> Data? {
        iconLock.lock()
        if let cached = cachedAppIcons[appPath] {
            iconLock.unlock()
            return cached
        }
        iconLock.unlock()

        let resolvedPath: String
        if FileManager.default.fileExists(atPath: appPath) {
            resolvedPath = appPath
        } else if FileManager.default.fileExists(atPath: "/Applications/\(appPath).app") {
            resolvedPath = "/Applications/\(appPath).app"
        } else if FileManager.default.fileExists(atPath: "/System/Applications/\(appPath).app") {
            resolvedPath = "/System/Applications/\(appPath).app"
        } else {
            return nil
        }

        let icon = NSWorkspace.shared.icon(forFile: resolvedPath)
        let targetSize = NSSize(width: 128, height: 128)
        let resized = NSImage(size: targetSize)
        resized.lockFocus()
        icon.draw(in: NSRect(origin: .zero, size: targetSize), from: .zero, operation: .copy, fraction: 1.0)
        resized.unlockFocus()

        guard let tiff = resized.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            return nil
        }

        iconLock.lock()
        cachedAppIcons[appPath] = png
        iconLock.unlock()
        return png
    }

    public func listMacShortcuts() -> [String] {
        guard FileManager.default.isExecutableFile(atPath: "/usr/bin/shortcuts") else { return [] }
        let out = runProcessCapture("/usr/bin/shortcuts", ["list"])
        return out
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    public func runMacShortcut(named name: String, input: String = "") {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        emitToast("⚡ Atajo Siri: \(trimmed)")
        let cleanInput = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanInput.isEmpty {
            runProcessAsync("/usr/bin/shortcuts", ["run", trimmed])
        } else {
            DispatchQueue.global(qos: .userInitiated).async {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
                proc.arguments = ["run", trimmed]
                let inPipe = Pipe()
                proc.standardInput = inPipe
                proc.standardOutput = Pipe()
                proc.standardError = Pipe()
                if (try? proc.run()) != nil {
                    inPipe.fileHandleForWriting.write(Data(cleanInput.utf8))
                    try? inPipe.fileHandleForWriting.close()
                }
            }
        }
    }

    public func executeSystemCommand(_ cmd: SystemCommand) {
        switch cmd {
        case .screenshotInteractive:
            runProcessAsync("/usr/sbin/screencapture", ["-i", "\(NSHomeDirectory())/Desktop/Tacto-\(Int(Date().timeIntervalSince1970)).png"])
        case .screenshotFullscreen:
            runProcessAsync("/usr/sbin/screencapture", ["\(NSHomeDirectory())/Desktop/Tacto-\(Int(Date().timeIntervalSince1970)).png"])
        case .screenshotClipboard:
            runProcessAsync("/usr/sbin/screencapture", ["-i", "-c"])
        case .keepMacAwake:
            toggleKeepMacAwake()
        case .displaySleep:
            runProcessAsync("/usr/bin/pmset", ["displaysleepnow"])
        case .toggleSecondMonitorBlackout:
            toggleSecondMonitorBlackout()
        case .cycleSleepTimer:
            _ = cycleCinemaSleepTimer()
        case .toggleAutoPlexScan:
            DispatchQueue.main.async {
                let store = AppStateStore.shared
                store.config.effectiveAutoScanPlex.toggle()
                let on = store.config.effectiveAutoScanPlex
                self.emitToast(on ? "🔄 Auto-Escaneo qBit → Plex ACTIVADO" : "Auto-Escaneo qBit → Plex desactivado")
            }
        case .toggleSleepOnDownloadsDone:
            DispatchQueue.main.async {
                let store = AppStateStore.shared
                store.config.effectiveSleepWhenTorrentsDone.toggle()
                let on = store.config.effectiveSleepWhenTorrentsDone
                self.emitToast(on ? "💤 Al acabar descargas se apagarán las pantallas" : "Auto-reposo al acabar descargas desactivado")
            }
        case .lockScreen:
            sendKeyboardShortcut(key: "q", modifiers: ["ctrl", "cmd"])
        case .missionControl:
            runProcessAsync("/usr/bin/open", ["-a", "Mission Control"])
        case .showDesktop:
            postKeyCode(103, flags: []) // F11 Show Desktop
        case .toggleDarkMode:
            runAppleScriptAsync("tell application \"System Events\" to tell appearance preferences to set dark mode to not dark mode")
        case .toggleFocusDND:
            focusModeSimState.toggle()
            let shortcuts = listMacShortcuts()
            if let focusShortcut = shortcuts.first(where: { $0.localizedCaseInsensitiveContains("focus") || $0.localizedCaseInsensitiveContains("no molestar") || $0.localizedCaseInsensitiveContains("concentración") || $0.localizedCaseInsensitiveContains("dnd") }) {
                runMacShortcut(named: focusShortcut)
            } else {
                runAppleScriptAsync("""
                tell application "System Events"
                    tell process "ControlCenter"
                        try
                            click menu bar item "Focus" of menu bar 1
                        end try
                        try
                            click menu bar item "Concentración" of menu bar 1
                        end try
                    end tell
                end tell
                """)
            }
        case .toggleDesktopIcons:
            desktopIconsState.toggle()
            let val = desktopIconsState ? "true" : "false"
            runCustomScript(kind: "shell", source: "defaults write com.apple.finder CreateDesktop -bool \(val) && killall Finder")
            emitToast(desktopIconsState ? "🖥️ Iconos del escritorio visibles" : "🖥️ Iconos del escritorio ocultos")
        case .singleAppFocusMode:
            _ = activateSingleAppFocusMode()
        case .ejectAllExternalDisks:
            _ = ejectAllExternalDisks()
        case .emptyTrash:
            runAppleScriptAsync("tell application \"Finder\" to empty trash")
            lastTrashPoll = 0
            cachedTrash = (0, "Vacía")
            emitToast("🗑️ Vaciando Papelera de macOS")
        }
    }

    public func activateSingleAppFocusMode() -> String {
        let myBundle = Bundle.main.bundleIdentifier
        let front = NSWorkspace.shared.frontmostApplication
        let keepPID = (front?.bundleIdentifier == myBundle) ? nil : front?.processIdentifier
        let frontName = front?.localizedName ?? "App activa"
        var hiddenCount = 0
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular else { continue }
            if app.bundleIdentifier == myBundle { continue }
            if let kp = keepPID, app.processIdentifier == kp { continue }
            if !app.isHidden {
                app.hide()
                hiddenCount += 1
            }
        }
        emitToast("🎯 Modo Concentración: \(frontName) (\(hiddenCount) apps ocultas)")
        return "Concentración en \(frontName)"
    }

    public func ejectAllExternalDisks() -> String {
        let disks = readMountedDisksThrottled(force: true).filter { $0.ejectable && $0.path.hasPrefix("/Volumes/") }
        guard !disks.isEmpty else {
            emitToast("⏏ No hay discos externos montados")
            return "Sin discos externos"
        }
        var okCount = 0
        var failCount = 0
        for d in disks {
            do {
                try NSWorkspace.shared.unmountAndEjectDevice(at: URL(fileURLWithPath: d.path))
                okCount += 1
            } catch {
                failCount += 1
            }
        }
        _ = readMountedDisksThrottled(force: true)
        if failCount == 0 {
            emitToast("⏏ \(okCount) disco(s) externo(s) expulsado(s) con seguridad")
            return "Expulsados \(okCount) discos"
        } else {
            emitToast("⚠️ \(okCount) expulsado(s), \(failCount) en uso")
            return "Expulsados \(okCount), en uso \(failCount)"
        }
    }

    private func readTrashSnapshotThrottled() -> (count: Int, label: String) {
        let now = Date().timeIntervalSince1970
        guard now - lastTrashPoll >= 6.0 else { return cachedTrash }
        lastTrashPoll = now

        let trashURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash", isDirectory: true)
        guard let items = try? FileManager.default.contentsOfDirectory(at: trashURL, includingPropertiesForKeys: [.fileSizeKey, .totalFileAllocatedSizeKey], options: [.skipsHiddenFiles]) else {
            cachedTrash = (0, "Vacía")
            return cachedTrash
        }
        let visible = items.filter { $0.lastPathComponent != ".DS_Store" }
        if visible.isEmpty {
            cachedTrash = (0, "Vacía")
            return cachedTrash
        }
        var totalBytes: Int64 = 0
        for url in visible.prefix(60) {
            if let vals = try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileSizeKey]) {
                totalBytes += Int64(vals.totalFileAllocatedSize ?? vals.fileSize ?? 0)
            }
        }
        let sizeStr: String
        if totalBytes >= 1_073_741_824 {
            sizeStr = String(format: "%.1f GB", Double(totalBytes) / 1_073_741_824.0)
        } else if totalBytes >= 1_048_576 {
            sizeStr = String(format: "%.0f MB", Double(totalBytes) / 1_048_576.0)
        } else if totalBytes > 0 {
            sizeStr = String(format: "%.0f KB", max(1.0, Double(totalBytes) / 1024.0))
        } else {
            sizeStr = "\(visible.count) ítem(s)"
        }
        let lbl = totalBytes > 0 ? "\(visible.count) · \(sizeStr)" : "\(visible.count) ítem(s)"
        cachedTrash = (visible.count, lbl)
        return cachedTrash
    }

    public var isMacKeptAwake: Bool {
        return caffeinateProcess?.isRunning == true
    }

    public func toggleKeepMacAwake() {
        if let proc = caffeinateProcess, proc.isRunning {
            proc.terminate()
            caffeinateProcess = nil
        } else {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
            proc.arguments = ["-di"]
            try? proc.run()
            caffeinateProcess = proc
        }
    }

    public func seekMediaTrack(fraction: Double) {
        let clamped = max(0.0, min(1.0, fraction))
        let dur = cachedNowPlaying.dur
        guard dur > 1 else { return }
        let targetSec = round(clamped * dur * 10) / 10
        let app = cachedNowPlaying.app
        if app == "Spotify" {
            runAppleScriptAsync("tell application \"Spotify\" to set player position to \(targetSec)")
            cachedNowPlaying.pos = targetSec
        } else if app == "Music" {
            runAppleScriptAsync("tell application \"Music\" to set player position to \(targetSec)")
            cachedNowPlaying.pos = targetSec
        }
    }

    public func openURLOrPath(_ value: String, preferredBrowser: String = "") {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !preferredBrowser.isEmpty, let url = URL(string: trimmed), url.scheme != nil {
            runProcessAsync("/usr/bin/open", ["-a", preferredBrowser, trimmed])
            return
        }
        if let url = URL(string: trimmed), url.scheme != nil {
            NSWorkspace.shared.open(url)
        } else {
            let expanded = (trimmed as NSString).expandingTildeInPath
            NSWorkspace.shared.open(URL(fileURLWithPath: expanded))
        }
    }

    public func runCustomScript(kind: String, source: String) {
        guard !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if kind == "shell" {
            runProcessAsync("/bin/zsh", ["-c", source])
        } else {
            runAppleScriptAsync(source)
        }
    }

    // MARK: - Slideshow Folder Photos

    public func listSlideshowPhotos(folderPath: String) -> [URL] {
        guard !folderPath.isEmpty else { return [] }
        let now = Date().timeIntervalSince1970
        if cachedSlideshowPhotos.folder == folderPath && (now - cachedSlideshowPhotos.ts < 30.0) {
            return cachedSlideshowPhotos.urls
        }
        let expanded = (folderPath as NSString).expandingTildeInPath
        guard let files = try? FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: expanded), includingPropertiesForKeys: nil) else {
            cachedSlideshowPhotos = (folderPath, [], now)
            return []
        }
        let exts: Set<String> = ["jpg", "jpeg", "png", "webp", "heic", "gif"]
        let sorted = files.filter { exts.contains($0.pathExtension.lowercased()) }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        cachedSlideshowPhotos = (folderPath, sorted, now)
        return sorted
    }

    public func slideshowPhotoJPEGData(folderPath: String, index: Int) -> Data? {
        let photos = listSlideshowPhotos(folderPath: folderPath)
        guard !photos.isEmpty else { return nil }
        let url = photos[((index % photos.count) + photos.count) % photos.count]
        guard let img = NSImage(contentsOf: url) else { return nil }

        // Resize to max 960px wide so legacy iOS 9 iPads render effortlessly
        let maxDim: CGFloat = 960
        let orig = img.size
        guard orig.width > 0, orig.height > 0 else { return nil }
        let scale = min(1.0, maxDim / max(orig.width, orig.height))
        let target = NSSize(width: round(orig.width * scale), height: round(orig.height * scale))

        let out = NSImage(size: target)
        out.lockFocus()
        img.draw(in: NSRect(origin: .zero, size: target), from: .zero, operation: .copy, fraction: 1.0)
        out.unlockFocus()

        guard let tiff = out.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .jpeg, properties: [.compressionFactor: 0.82])
    }

    // MARK: - Live System Telemetry Snapshot

    public func collectLiveState(config: AppConfig) -> LiveSystemState {
        var state = LiveSystemState()
        let outAudio = getOutputVolumeState()
        state.outputVolume = outAudio.volume
        state.outputMuted = outAudio.muted
        let audioSnap = cachedOutputAudioSnapshot()
        state.audioDevices = audioSnap.devices.map { $0.name }
        state.currentAudioDevice = audioSnap.currentName

        let inAudio = getInputVolumeState()
        state.inputVolume = inAudio.volume
        state.inputMuted = inAudio.muted

        let frontApp = NSWorkspace.shared.frontmostApplication
        state.frontmostApp = frontApp?.localizedName ?? "macOS"
        state.frontmostAppPath = frontApp?.bundleURL?.path ?? ""
        state.macIdleSeconds = readMacIdleSeconds()
        pollClipboardIfNeeded()
        state.clipboardItems = currentClipboardEntries()
        state.darkModeEnabled = UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
        state.keepMacAwakeActive = isMacKeptAwake
        state.focusModeActive = focusModeSimState
        state.desktopIconsVisible = desktopIconsState

        let hasVUMeter = config.pages.flatMap { $0.items }.contains(where: { $0.widget?.type == .levelMeter })
        state.micPeakLevel = readLiveMicPeakLevel(enabled: hasVUMeter && !state.inputMuted)

        state.cpuUsage = readCPUUsagePercent()
        state.memoryUsage = readMemoryUsagePercent()
        let net = readNetworkThroughputKBps()
        state.netRxKBps = net.rx
        state.netTxKBps = net.tx

        let bat = readMacBattery()
        state.macBatteryPercent = bat.percent
        state.macBatteryCharging = bat.charging
        state.accessories = readAccessoryBatteriesThrottled()

        let np = readNowPlayingThrottled()
        state.nowPlayingTitle = np.title
        state.nowPlayingArtist = np.artist
        state.nowPlayingApp = np.app
        state.nowPlayingArtworkURL = np.artwork
        state.isPlaying = np.playing
        state.trackPosition = np.pos
        state.trackDuration = np.dur

        state.spotifyRunning = cachedSpotifyMeta.running
        state.spotifyPlaying = cachedSpotifyMeta.playing
        state.spotifyShuffle = cachedSpotifyMeta.shuffle
        state.spotifyRepeat = cachedSpotifyMeta.repeating
        state.spotifyVolume = cachedSpotifyMeta.vol
        state.musicRunning = cachedMusicMeta.running
        state.musicVolume = cachedMusicMeta.vol
        state.youtubeActive = cachedYouTubeMeta.active
        state.youtubeTitle = cachedYouTubeMeta.title
        state.youtubeBrowser = cachedYouTubeMeta.browser

        let weatherWidget = config.pages.flatMap { $0.items }.compactMap { $0.widget }.first(where: { $0.type == .weather })
        if let w = weatherWidget {
            if w.weatherAutoLocate || w.weatherCity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                if let loc = autoLocatedCoords {
                    refreshWeatherIfNeeded(city: loc.city, lat: loc.lat, lon: loc.lon)
                } else {
                    resolveAutoLocationIfNeeded()
                }
            } else {
                refreshWeatherIfNeeded(city: w.weatherCity, lat: w.weatherLatitude, lon: w.weatherLongitude)
            }
        } else if let loc = autoLocatedCoords {
            refreshWeatherIfNeeded(city: loc.city, lat: loc.lat, lon: loc.lon)
        }
        state.weatherTemp = cachedWeather.temp
        state.weatherTempMax = cachedWeather.tMax
        state.weatherTempMin = cachedWeather.tMin
        state.weatherWindKmh = cachedWeather.wind
        state.weatherHumidity = cachedWeather.hum
        state.weatherIconCode = cachedWeather.icon
        state.weatherCondition = cachedWeather.condition
        state.weatherCity = cachedWeather.city
        state.weatherLoaded = cachedWeather.loaded
        state.photoCount = listSlideshowPhotos(folderPath: config.photoSlideshowFolder).count
        state.displayCount = max(1, activeDisplayIDs().count)
        // NOTE: On macOS 26+, CGPreflightScreenCaptureAccess() belongs to deprecated CGDisplay capture and returns false
        // even when ScreenCaptureKit is granted! Only report false once an actual ScreenCaptureKit attempt was denied.
        scLock.lock()
        let isBlocked = scCaptureBlockedUntilManualRetry
        let isVerified = scCaptureVerifiedWorking
        scLock.unlock()
        state.screenCaptureAuthorized = isVerified || !isBlocked
        state.accessibilityTrusted = isAccessibilityTrusted(prompt: false)

        let nowCheck = Date().timeIntervalSince1970
        if nowCheck - cachedInstalledAppsSnap.ts >= 30.0 {
            cachedInstalledAppsSnap = (
                FileManager.default.fileExists(atPath: "/Applications/qbittorrent.app"),
                FileManager.default.fileExists(atPath: "/Applications/Obsidian.app"),
                nowCheck
            )
        }
        let qbIni = discoverDefaultQBitSettings()
        state.qbitInstalled = cachedInstalledAppsSnap.qbit
        state.qbitWebUIDisabledInIni = !qbIni.webUIEnabled

        if config.effectiveQBitEnabled {
            pollQBittorrentThrottled(config: config)
        } else {
            cachedQBit = (false, false, 0, 0, false, 0, [])
        }
        state.qbitOnline = cachedQBit.online
        state.qbitAuthRequired = cachedQBit.authReq
        state.qbitDlSpeedKBps = cachedQBit.dlKB
        state.qbitUpSpeedKBps = cachedQBit.upKB
        state.qbitAltSpeedEnabled = cachedQBit.altSpeed
        state.qbitActiveCount = cachedQBit.activeCount
        state.qbitTorrents = cachedQBit.items

        if config.effectivePlexEnabled {
            pollPlexThrottled(config: config)
        } else {
            cachedPlex = (false, false, 0, 0, false, [])
        }
        state.plexOnline = cachedPlex.online
        state.plexTokenFound = cachedPlex.tokenFound
        state.plexActiveStreams = cachedPlex.streams
        state.plexLibraryCount = cachedPlex.libs
        state.plexScanning = cachedPlex.scanning
        state.plexSessions = cachedPlex.sessions

        let ts = readTailscaleSnapshot()
        state.tailscaleInstalled = ts.installed
        state.tailscaleConnected = !ts.ip.isEmpty
        state.tailscaleIP = ts.ip
        state.tailscaleDNS = ts.dns
        state.tailscalePeerCount = ts.peers

        state.secondMonitorBlackout = secondMonitorBlackoutOn
        state.monitorSoftwareBrightness = monitorBrightnessPct
        state.sleepTimerRemainingSec = max(0, Int(ceil(sleepTimerSecRemaining)))
        state.mountedDisks = readMountedDisksThrottled()
        state.latestToastId = latestToast.id
        state.latestToastMessage = latestToast.message

        state.appVersion = GitHubUpdater.shared.currentVersion
        state.midiReady = MacMIDIEngine.shared.isReady
        state.runningApps = readRunningRegularApps(frontBundleId: frontApp?.bundleIdentifier)

        let obsSnap = OBSWebSocketEngine.shared.pollAndCollectSnapshot(config: config)
        state.obsInstalled = obsSnap.installed
        state.obsConnected = obsSnap.connected
        state.obsAuthFailed = obsSnap.authFailed
        state.obsStreaming = obsSnap.streaming
        state.obsStreamTimecode = obsSnap.streamTime
        state.obsRecording = obsSnap.recording
        state.obsRecordPaused = obsSnap.recordPaused
        state.obsRecordTimecode = obsSnap.recordTime
        state.obsVirtualCam = obsSnap.virtualCam
        state.obsCurrentScene = obsSnap.currentScene
        state.obsPreviewDataURL = obsSnap.previewDataURL
        state.obsScenes = obsSnap.scenes
        state.obsSources = obsSnap.sources

        let haSnap = HomeAssistantEngine.shared.pollAndCollectSnapshot(config: config)
        state.haConfigured = haSnap.configured
        state.haOnline = haSnap.online
        state.haEntities = haSnap.entities

        let visibleItems = config.pages.filter { !$0.effectiveIsHidden }.flatMap { $0.items }
        let hasCal = visibleItems.contains(where: { $0.widget?.type == .calendarAgenda })
        let hasRem = visibleItems.contains(where: { $0.widget?.type == .macReminders })
        let agendaSnap = MacAgendaEngine.shared.collectSnapshot(hasCalendarWidget: hasCal, hasRemindersWidget: hasRem)
        state.calendarAuthState = agendaSnap.calAuth
        state.calendarEvents = agendaSnap.events
        state.remindersAuthState = agendaSnap.remAuth
        state.reminderItems = agendaSnap.reminders

        let trashSnap = readTrashSnapshotThrottled()
        state.trashItemCount = trashSnap.count
        state.trashSizeLabel = trashSnap.label
        state.obsidianInstalled = cachedInstalledAppsSnap.obsidian

        state.serverTimestamp = Date().timeIntervalSince1970
        return state
    }

    // MARK: - Live Microphone VU Peak Meter (0..100)

    private func readLiveMicPeakLevel(enabled: Bool) -> Int {
        guard enabled else {
            if let rec = vuRecorder, rec.isRecording {
                rec.stop()
                vuRecorder = nil
            }
            return 0
        }
        if vuRecorder == nil {
            let status = AVCaptureDevice.authorizationStatus(for: .audio)
            if status == .notDetermined {
                AVCaptureDevice.requestAccess(for: .audio) { _ in }
                return 0
            }
            guard status == .authorized else { return 0 }
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatAppleLossless),
                AVSampleRateKey: 16000.0,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.min.rawValue
            ]
            if let rec = try? AVAudioRecorder(url: URL(fileURLWithPath: "/dev/null"), settings: settings) {
                rec.isMeteringEnabled = true
                rec.record()
                vuRecorder = rec
            }
        }
        guard let rec = vuRecorder, rec.isRecording else { return 0 }
        rec.updateMeters()
        let db = rec.peakPower(forChannel: 0) // -160 .. 0 dB
        let normalized = max(0.0, min(1.0, (Double(db) + 52.0) / 52.0))
        return Int(round(normalized * 100.0))
    }

    // MARK: - Mach / Darwin Hardware Metrics

    private func readCPUUsagePercent() -> Int {
        var cpuInfo = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &cpuInfo) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }

        let user = UInt64(cpuInfo.cpu_ticks.0)
        let sys  = UInt64(cpuInfo.cpu_ticks.1)
        let idle = UInt64(cpuInfo.cpu_ticks.2)
        let nice = UInt64(cpuInfo.cpu_ticks.3)

        let dUser = user >= prevUserTicks ? user - prevUserTicks : 0
        let dSys  = sys  >= prevSysTicks  ? sys  - prevSysTicks  : 0
        let dIdle = idle >= prevIdleTicks ? idle - prevIdleTicks : 0
        let dNice = nice >= prevNiceTicks ? nice - prevNiceTicks : 0

        prevUserTicks = user
        prevSysTicks = sys
        prevIdleTicks = idle
        prevNiceTicks = nice

        let total = dUser + dSys + dIdle + dNice
        guard total > 0 else { return 0 }
        return Int(min(100, round(Double(dUser + dSys + dNice) / Double(total) * 100.0)))
    }

    private func readMemoryUsagePercent() -> Int {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let res = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard res == KERN_SUCCESS else { return 0 }
        let pageSize = UInt64(vm_kernel_page_size)
        let used = UInt64(stats.active_count + stats.wire_count + stats.compressor_page_count) * pageSize
        let total = ProcessInfo.processInfo.physicalMemory
        guard total > 0 else { return 0 }
        return Int(min(100, round(Double(used) / Double(total) * 100.0)))
    }

    private func readNetworkThroughputKBps() -> (rx: Double, tx: Double) {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return (0, 0) }
        defer { freeifaddrs(ifaddr) }

        var totalRx: UInt64 = 0
        var totalTx: UInt64 = 0
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let cur = ptr {
            let name = String(cString: cur.pointee.ifa_name)
            if !name.hasPrefix("lo"),
               let addr = cur.pointee.ifa_addr,
               addr.pointee.sa_family == UInt8(AF_LINK),
               let data = cur.pointee.ifa_data {
                let netData = data.assumingMemoryBound(to: if_data.self).pointee
                totalRx += UInt64(netData.ifi_ibytes)
                totalTx += UInt64(netData.ifi_obytes)
            }
            ptr = cur.pointee.ifa_next
        }

        let now = Date().timeIntervalSince1970
        defer {
            prevNetRxBytes = totalRx
            prevNetTxBytes = totalTx
            prevNetTimestamp = now
        }
        guard prevNetTimestamp > 0, now > prevNetTimestamp else { return (0, 0) }
        let dt = now - prevNetTimestamp
        let dRx = totalRx >= prevNetRxBytes ? Double(totalRx - prevNetRxBytes) : 0
        let dTx = totalTx >= prevNetTxBytes ? Double(totalTx - prevNetTxBytes) : 0
        return (round((dRx / 1024.0 / dt) * 10) / 10, round((dTx / 1024.0 / dt) * 10) / 10)
    }

    private func readMacBattery() -> (percent: Int, charging: Bool) {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else {
            return (100, false)
        }
        for src in sources {
            if let desc = IOPSGetPowerSourceDescription(snapshot, src)?.takeUnretainedValue() as? [String: Any],
               let cap = desc[kIOPSCurrentCapacityKey as String] as? Int,
               let maxCap = desc[kIOPSMaxCapacityKey as String] as? Int, maxCap > 0 {
                let pct = Int(round(Double(cap) / Double(maxCap) * 100.0))
                let state = (desc[kIOPSPowerSourceStateKey as String] as? String) ?? ""
                let isCharging = (desc[kIOPSIsChargingKey as String] as? Bool) ?? (state == kIOPSACPowerValue)
                return (pct, isCharging)
            }
        }
        return (100, true)
    }

    private func readAccessoryBatteriesThrottled() -> [AccessoryBattery] {
        let now = Date().timeIntervalSince1970
        guard now - lastAccessoryCheck > 30 else { return cachedAccessories }
        lastAccessoryCheck = now

        DispatchQueue.global(qos: .utility).async {
            let out = self.runProcessCapture("/usr/sbin/ioreg", ["-r", "-l", "-k", "BatteryPercent"])
            var found: [AccessoryBattery] = []
            var currentProduct: String? = nil
            for line in out.components(separatedBy: .newlines) {
                if line.contains("\"Product\" =") {
                    let parts = line.components(separatedBy: "\"")
                    if parts.count >= 4 { currentProduct = parts[3] }
                } else if line.contains("\"BatteryPercent\" =") {
                    let digits = line.components(separatedBy: "=").last?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if let pct = Int(digits), let prod = currentProduct {
                        found.append(AccessoryBattery(name: prod, percent: pct))
                        currentProduct = nil
                    }
                }
            }
            self.cachedAccessories = found
        }
        return cachedAccessories
    }

    private func readNowPlayingThrottled() -> (title: String, artist: String, app: String, artwork: String, playing: Bool, pos: Double, dur: Double) {
        let now = Date().timeIntervalSince1970
        guard !nowPlayingPollInFlight && (now - lastNowPlayingCheck > 2.2) else { return cachedNowPlaying }
        lastNowPlayingCheck = now
        nowPlayingPollInFlight = true

        appleScriptQueue.async { [weak self] in
            guard let self = self else { return }
            defer { self.nowPlayingPollInFlight = false }

            let runningApps = NSWorkspace.shared.runningApplications
            let runningBundles = Set(runningApps.compactMap { $0.bundleIdentifier })
            let runningNames = Set(runningApps.compactMap { $0.localizedName })

            var spFound = false
            var spPlaying = false
            var spTitle = ""
            var spArtist = ""
            var spPos: Double = 0
            var spDur: Double = 0
            var spArt = ""

            if runningBundles.contains("com.spotify.client") {
                let spScript = """
                tell application "Spotify"
                    set pState to player state as string
                    set shuf to shuffling
                    set rep to repeating
                    set sVol to sound volume
                    if pState is "playing" or pState is "paused" then
                        set tName to name of current track
                        set tArtist to artist of current track
                        set tPos to player position
                        set tDur to (duration of current track) / 1000
                        set tArt to ""
                        try
                            set tArt to artwork url of current track
                        end try
                        return pState & "||" & tName & "||" & tArtist & "||" & tPos & "||" & tDur & "||" & tArt & "||" & shuf & "||" & rep & "||" & sVol
                    end if
                    return "stopped||||||||||||" & shuf & "||" & rep & "||" & sVol
                end tell
                """
                let out = self.evalCompiledAppleScriptOnQueue(key: "spotify_poll", source: spScript)
                let parts = out.components(separatedBy: "||")
                if parts.count >= 9 {
                    spPlaying = parts[0].lowercased() == "playing"
                    spTitle = parts[1]
                    spArtist = parts[2]
                    spPos = Double(parts[3].replacingOccurrences(of: ",", with: ".")) ?? 0
                    spDur = Double(parts[4].replacingOccurrences(of: ",", with: ".")) ?? 0
                    spArt = parts[5]
                    let shuf = parts[6].lowercased() == "true"
                    let rep = parts[7].lowercased() == "true"
                    let vol = Int(parts[8]) ?? 80
                    self.cachedSpotifyMeta = (true, spPlaying, shuf, rep, vol)
                    spFound = !spTitle.isEmpty
                } else {
                    self.cachedSpotifyMeta.running = true
                }
            } else {
                self.cachedSpotifyMeta = (false, false, false, false, 80)
            }

            // Throttle browser-tab YouTube inspection to every 6.5s (and skip when Spotify is already actively playing!)
            var ytActive = self.cachedYouTubeMeta.active
            var ytTitle = self.cachedYouTubeMeta.title
            var ytBrowser = self.cachedYouTubeMeta.browser
            let nowYT = Date().timeIntervalSince1970
            if !(spFound && spPlaying) && (nowYT - self.lastYouTubeTabCheck >= 6.5) {
                self.lastYouTubeTabCheck = nowYT
                ytActive = false
                ytTitle = ""
                ytBrowser = ""
                let candidateBrowsers = ["Brave Browser", "Google Chrome", "Arc", "Safari", "Microsoft Edge", "Vivaldi"]
                for bName in candidateBrowsers where runningNames.contains(bName) {
                    let propExpr = (bName == "Safari") ? "name of t" : "title of t"
                    let realScript = """
                    tell application "\(bName)"
                        repeat with w in windows
                            repeat with t in tabs of w
                                set u to URL of t
                                if u contains "youtube.com/watch" or u contains "youtube.com/shorts" or u contains "music.youtube.com" or u contains "youtu.be/" then
                                    return \(propExpr)
                                end if
                            end repeat
                        end repeat
                    end tell
                    return ""
                    """
                    let rawTitle = self.evalCompiledAppleScriptOnQueue(key: "yt_poll_\(bName)", source: realScript)
                    if !rawTitle.isEmpty {
                        var clean = rawTitle
                            .replacingOccurrences(of: " - YouTube Music", with: "")
                            .replacingOccurrences(of: " - YouTube", with: "")
                        if clean.hasPrefix("("), let closeParen = clean.firstIndex(of: ")"),
                           clean.distance(from: clean.startIndex, to: closeParen) <= 4 {
                            clean = String(clean[clean.index(after: closeParen)...]).trimmingCharacters(in: .whitespaces)
                        }
                        ytActive = true
                        ytTitle = clean.isEmpty ? "YouTube en reproducción" : clean
                        ytBrowser = bName
                        break
                    }
                }
                self.cachedYouTubeMeta = (ytActive, ytTitle, ytBrowser)
            }

            if runningBundles.contains("com.apple.Music") {
                let volOut = self.evalCompiledAppleScriptOnQueue(key: "music_vol", source: "tell application \"Music\" to return sound volume as string")
                self.cachedMusicMeta = (true, Int(volOut) ?? self.cachedMusicMeta.vol)
            } else {
                self.cachedMusicMeta = (false, 80)
            }

            // Priority: Actively playing Spotify -> Open YouTube Video -> Paused Spotify -> Apple Music
            if spFound && spPlaying {
                self.cachedNowPlaying = (spTitle, spArtist, "Spotify", spArt, true, spPos, spDur)
                return
            }
            if ytActive {
                self.cachedNowPlaying = (ytTitle, "YouTube · \(ytBrowser)", "YouTube", "", true, 0, 0)
                return
            }
            if spFound {
                self.cachedNowPlaying = (spTitle, spArtist, "Spotify", spArt, false, spPos, spDur)
                return
            }

            if runningBundles.contains("com.apple.Music") {
                let mScript = """
                tell application "Music"
                    set pState to player state as string
                    if pState is "playing" or pState is "paused" then
                        try
                            set tName to name of current track
                            set tArtist to artist of current track
                            set tPos to player position
                            set tDur to duration of current track
                            return pState & "||" & tName & "||" & tArtist & "||" & tPos & "||" & tDur
                        end try
                    end if
                end tell
                return "NONE"
                """
                let out = self.evalCompiledAppleScriptOnQueue(key: "music_poll", source: mScript)
                if out != "NONE" && out.contains("||") {
                    let parts = out.components(separatedBy: "||")
                    if parts.count >= 5 {
                        let playing = parts[0].lowercased() == "playing"
                        let pos = Double(parts[3].replacingOccurrences(of: ",", with: ".")) ?? 0
                        let dur = Double(parts[4].replacingOccurrences(of: ",", with: ".")) ?? 0
                        self.cachedNowPlaying = (parts[1], parts[2], "Music", "", playing, pos, dur)
                        return
                    }
                }
            }

            self.cachedNowPlaying = ("Sin reproducción", "Spotify · YouTube · Music", "macOS", "", false, 0, 0)
        }
        return cachedNowPlaying
    }

    // MARK: - Live Auto-Geolocated & Geocoded Weather Engine

    public func resolveAutoLocationIfNeeded() {
        guard autoLocatedCoords == nil && !isAutoLocating else { return }
        isAutoLocating = true
        guard let url = URL(string: "https://get.geojs.io/v1/ip/geo.json") else {
            isAutoLocating = false
            return
        }
        URLSession.shared.dataTask(with: url) { data, _, _ in
            defer { self.isAutoLocating = false }
            if let data = data,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let latStr = json["latitude"] as? String,
               let lonStr = json["longitude"] as? String,
               let lat = Double(latStr),
               let lon = Double(lonStr) {
                let city = (json["city"] as? String) ?? (json["region"] as? String) ?? "Mi Ubicación"
                self.autoLocatedCoords = (city.isEmpty ? "Mi Ubicación" : city, lat, lon)
                self.refreshWeatherIfNeeded(city: city.isEmpty ? "Mi Ubicación" : city, lat: lat, lon: lon, force: true)
            } else {
                // Fallback to Madrid coordinates so Weather always loads real live temperature
                self.autoLocatedCoords = ("Madrid", 40.4168, -3.7038)
                self.refreshWeatherIfNeeded(city: "Madrid", lat: 40.4168, lon: -3.7038, force: true)
            }
        }.resume()
    }

    public func geocodeCity(name: String, completion: @escaping ((city: String, country: String, lat: Double, lon: Double)?) -> Void) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://geocoding-api.open-meteo.com/v1/search?name=\(encoded)&count=1&language=es&format=json") else {
            completion(nil)
            return
        }
        URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let results = json["results"] as? [[String: Any]],
                  let first = results.first,
                  let lat = (first["latitude"] as? NSNumber)?.doubleValue,
                  let lon = (first["longitude"] as? NSNumber)?.doubleValue else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            let resolvedCity = (first["name"] as? String) ?? trimmed
            let country = (first["country"] as? String) ?? ""
            self.refreshWeatherIfNeeded(city: resolvedCity, lat: lat, lon: lon, force: true)
            DispatchQueue.main.async {
                completion((resolvedCity, country, lat, lon))
            }
        }.resume()
    }

    public func refreshWeatherIfNeeded(city: String, lat: Double, lon: Double, force: Bool = false) {
        let now = Date().timeIntervalSince1970
        let key = String(format: "%@-%.2f-%.2f", city, lat, lon)
        guard force || !cachedWeather.loaded || (now - lastWeatherCheck > 600) || key != lastWeatherKey else { return }
        lastWeatherCheck = now
        lastWeatherKey = key

        let urlStr = "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=temperature_2m,relative_humidity_2m,is_day,weather_code,wind_speed_10m&daily=temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=1"
        guard let url = URL(string: urlStr) else { return }

        URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let cur = json["current"] as? [String: Any],
                  let temp = (cur["temperature_2m"] as? NSNumber)?.doubleValue else { return }

            let code = (cur["weather_code"] as? NSNumber)?.intValue ?? 0
            let isDay = ((cur["is_day"] as? NSNumber)?.intValue ?? 1) == 1
            let wind = (cur["wind_speed_10m"] as? NSNumber)?.doubleValue ?? 0
            let hum = (cur["relative_humidity_2m"] as? NSNumber)?.intValue ?? 50

            var tMax = temp + 3
            var tMin = temp - 4
            if let daily = json["daily"] as? [String: Any] {
                if let maxArr = daily["temperature_2m_max"] as? [NSNumber], let firstMax = maxArr.first {
                    tMax = firstMax.doubleValue
                }
                if let minArr = daily["temperature_2m_min"] as? [NSNumber], let firstMin = minArr.first {
                    tMin = firstMin.doubleValue
                }
            }

            let mapped = Self.mapWMOWeather(code: code, isDay: isDay)
            self.cachedWeather = (temp, tMax, tMin, wind, hum, mapped.icon, mapped.label, city, true)
        }.resume()
    }

    private static func mapWMOWeather(code: Int, isDay: Bool) -> (icon: String, label: String) {
        switch code {
        case 0:
            return isDay ? ("sun", "Despejado") : ("moon", "Noche despejada")
        case 1, 2:
            return isDay ? ("cloud-sun", "Sol y nubes") : ("cloud", "Parcialmente nublado")
        case 3:
            return ("cloud", "Nublado")
        case 45, 48:
            return ("fog", "Niebla")
        case 51...57:
            return ("rain", "Llovizna")
        case 61...67, 80...82:
            return ("rain", "Lluvia")
        case 71...77, 85, 86:
            return ("snow", "Nieve")
        case 95...99:
            return ("storm", "Tormenta")
        default:
            return isDay ? ("sun", "Despejado") : ("moon", "Despejado")
        }
    }

    // MARK: - Native Window Manager (Accessibility AXUIElement Snapper)

    @discardableResult
    public func snapFrontmostWindow(_ cmd: WindowSnapCommand) -> String {
        guard isAccessibilityTrusted(prompt: true) else {
            return "Requiere permiso de Accesibilidad"
        }
        guard let frontApp = NSWorkspace.shared.frontmostApplication else {
            return "Sin app activa"
        }
        let appElem = AXUIElementCreateApplication(frontApp.processIdentifier)
        var winRef: CFTypeRef?
        let res = AXUIElementCopyAttributeValue(appElem, kAXFocusedWindowAttribute as CFString, &winRef)
        if res != .success || winRef == nil {
            var mainWinRef: CFTypeRef?
            let _ = AXUIElementCopyAttributeValue(appElem, kAXMainWindowAttribute as CFString, &mainWinRef)
            winRef = mainWinRef
        }
        guard let rawWin = winRef else { return "Sin ventana enfocada" }
        let winElem = unsafeBitCast(rawWin, to: AXUIElement.self)

        let screens = NSScreen.screens
        guard !screens.isEmpty else { return "Sin pantalla" }
        let primaryFullHeight = screens[0].frame.height

        // Read current window position in Quartz top-left coordinates to identify which monitor owns it
        var curPos = CGPoint(x: 100, y: 100)
        var posValRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(winElem, kAXPositionAttribute as CFString, &posValRef) == .success,
           let pVal = posValRef, CFGetTypeID(pVal) == AXValueGetTypeID() {
            let axVal = unsafeBitCast(pVal, to: AXValue.self)
            AXValueGetValue(axVal, .cgPoint, &curPos)
        }

        func quartzVisibleRect(for screen: NSScreen) -> CGRect {
            let vf = screen.visibleFrame
            let qY = primaryFullHeight - vf.maxY
            return CGRect(x: vf.origin.x, y: qY, width: vf.width, height: vf.height)
        }

        var currentScreenIdx = 0
        for (idx, scr) in screens.enumerated() {
            let qFull = CGRect(
                x: scr.frame.origin.x,
                y: primaryFullHeight - scr.frame.maxY,
                width: scr.frame.width,
                height: scr.frame.height
            )
            if qFull.contains(CGPoint(x: curPos.x + 40, y: curPos.y + 40)) {
                currentScreenIdx = idx
                break
            }
        }

        let targetScreen: NSScreen
        if cmd == .nextDisplay && screens.count > 1 {
            targetScreen = screens[(currentScreenIdx + 1) % screens.count]
        } else {
            targetScreen = screens[currentScreenIdx]
        }
        let v = quartzVisibleRect(for: targetScreen)

        let targetRect: CGRect
        switch cmd {
        case .leftHalf:
            targetRect = CGRect(x: v.minX, y: v.minY, width: floor(v.width / 2), height: v.height)
        case .rightHalf:
            let w = floor(v.width / 2)
            targetRect = CGRect(x: v.maxX - w, y: v.minY, width: w, height: v.height)
        case .topHalf:
            targetRect = CGRect(x: v.minX, y: v.minY, width: v.width, height: floor(v.height / 2))
        case .bottomHalf:
            let h = floor(v.height / 2)
            targetRect = CGRect(x: v.minX, y: v.maxY - h, width: v.width, height: h)
        case .maximize, .nextDisplay:
            targetRect = v
        case .center75:
            let w = floor(v.width * 0.76)
            let h = floor(v.height * 0.80)
            targetRect = CGRect(x: floor(v.minX + (v.width - w) / 2), y: floor(v.minY + (v.height - h) / 2), width: w, height: h)
        case .topLeft:
            targetRect = CGRect(x: v.minX, y: v.minY, width: floor(v.width / 2), height: floor(v.height / 2))
        case .topRight:
            let w = floor(v.width / 2)
            targetRect = CGRect(x: v.maxX - w, y: v.minY, width: w, height: floor(v.height / 2))
        case .bottomLeft:
            let h = floor(v.height / 2)
            targetRect = CGRect(x: v.minX, y: v.maxY - h, width: floor(v.width / 2), height: h)
        case .bottomRight:
            let w = floor(v.width / 2)
            let h = floor(v.height / 2)
            targetRect = CGRect(x: v.maxX - w, y: v.maxY - h, width: w, height: h)
        }

        // Position -> Size -> Position ensures cross-monitor & min/max resize constraints apply cleanly
        var pt = targetRect.origin
        var sz = targetRect.size
        if let axPt = AXValueCreate(.cgPoint, &pt), let axSz = AXValueCreate(.cgSize, &sz) {
            AXUIElementSetAttributeValue(winElem, kAXPositionAttribute as CFString, axPt)
            AXUIElementSetAttributeValue(winElem, kAXSizeAttribute as CFString, axSz)
            AXUIElementSetAttributeValue(winElem, kAXPositionAttribute as CFString, axPt)
        }
        return cmd.displayName
    }

    // MARK: - Remote Multi-Touch Trackpad & Mouse Engine

    public func moveMouseRelative(dx: Double, dy: Double, dragging: Bool = false) {
        recordPadInteraction()
        let cur = CGEvent(source: nil)?.location ?? CGPoint(x: 600, y: 400)
        var unionBounds = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let screens = NSScreen.screens
        if !screens.isEmpty {
            let primaryH = screens[0].frame.height
            var u = CGRect.null
            for s in screens {
                let q = CGRect(x: s.frame.origin.x, y: primaryH - s.frame.maxY, width: s.frame.width, height: s.frame.height)
                u = u.union(q)
            }
            if !u.isNull { unionBounds = u }
        }

        let nextX = max(unionBounds.minX, min(unionBounds.maxX - 1, cur.x + CGFloat(dx)))
        let nextY = max(unionBounds.minY, min(unionBounds.maxY - 1, cur.y + CGFloat(dy)))
        let nextPt = CGPoint(x: nextX, y: nextY)

        CGWarpMouseCursorPosition(nextPt)
        CGAssociateMouseAndMouseCursorPosition(1)

        if dragging {
            if !mouseDragButtonDown {
                mouseDragButtonDown = true
                CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: cur, mouseButton: .left)?.post(tap: .cghidEventTap)
            }
            CGEvent(mouseEventSource: nil, mouseType: .leftMouseDragged, mouseCursorPosition: nextPt, mouseButton: .left)?.post(tap: .cghidEventTap)
        } else {
            if mouseDragButtonDown {
                mouseDragButtonDown = false
                CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: cur, mouseButton: .left)?.post(tap: .cghidEventTap)
            }
            CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: nextPt, mouseButton: .left)?.post(tap: .cghidEventTap)
        }
    }

    public func endMouseDragIfNeeded() {
        guard mouseDragButtonDown else { return }
        mouseDragButtonDown = false
        let cur = CGEvent(source: nil)?.location ?? CGPoint(x: 600, y: 400)
        CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: cur, mouseButton: .left)?.post(tap: .cghidEventTap)
    }

    public func clickMouse(button: String = "left", doubleClick: Bool = false) {
        recordPadInteraction()
        let cur = CGEvent(source: nil)?.location ?? CGPoint(x: 600, y: 400)
        let isRight = (button == "right")
        let downType: CGEventType = isRight ? .rightMouseDown : .leftMouseDown
        let upType: CGEventType = isRight ? .rightMouseUp : .leftMouseUp
        let btn: CGMouseButton = isRight ? .right : .left

        let clicks = doubleClick ? 2 : 1
        for clickIndex in 1...clicks {
            if let down = CGEvent(mouseEventSource: nil, mouseType: downType, mouseCursorPosition: cur, mouseButton: btn),
               let up = CGEvent(mouseEventSource: nil, mouseType: upType, mouseCursorPosition: cur, mouseButton: btn) {
                down.setIntegerValueField(.mouseEventClickState, value: Int64(clickIndex))
                up.setIntegerValueField(.mouseEventClickState, value: Int64(clickIndex))
                down.post(tap: .cghidEventTap)
                usleep(14_000)
                up.post(tap: .cghidEventTap)
                if clickIndex < clicks { usleep(25_000) }
            }
        }
    }

    public func scrollMouse(dx: Int32, dy: Int32) {
        recordPadInteraction()
        if let ev = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: dy, wheel2: dx, wheel3: 0) {
            ev.post(tap: .cghidEventTap)
        }
    }

    // MARK: - Rotary Jog Dial Engine (Brush Size, Zoom, Volume, Frame Scrub, Scroll & Custom)

    public func executeDialTick(
        mode: String,
        direction: Int,
        steps: Int = 1,
        targetAppPath: String = "",
        leftKey: String = "",
        leftMods: [String] = [],
        rightKey: String = "",
        rightMods: [String] = []
    ) -> String {
        recordPadInteraction()
        let clampedSteps = max(1, min(6, abs(steps)))
        let cw = direction >= 0

        if !targetAppPath.isEmpty && mode != "volume" && mode != "scroll" {
            focusRunningAppIfNeeded(appPath: targetAppPath)
        }

        switch mode {
        case "volume":
            let next = stepOutputVolume(delta: (cw ? 3 : -3) * clampedSteps)
            return "Dial Volumen: \(next)%"
        case "brush":
            for _ in 0..<clampedSteps {
                sendKeyboardShortcut(key: cw ? "]" : "[", modifiers: [])
            }
            return cw ? "Dial Pincel +" : "Dial Pincel −"
        case "zoom":
            for _ in 0..<clampedSteps {
                sendKeyboardShortcut(key: cw ? "=" : "-", modifiers: ["cmd"])
            }
            return cw ? "Dial Zoom +" : "Dial Zoom −"
        case "scrub":
            for _ in 0..<clampedSteps {
                sendKeyboardShortcut(key: cw ? "right" : "left", modifiers: [])
            }
            return cw ? "Dial Fotograma →" : "Dial Fotograma ←"
        case "scroll":
            scrollMouse(dx: 0, dy: Int32((cw ? -38 : 38) * clampedSteps))
            return "Dial Scroll"
        case "midi":
            let nextCC = MacMIDIEngine.shared.stepDialCC(channel: 1, cc: 1, delta: (cw ? 3 : -3) * clampedSteps)
            return "Dial MIDI CC1: \(nextCC)"
        default:
            let k = cw ? (rightKey.isEmpty ? "]" : rightKey) : (leftKey.isEmpty ? "[" : leftKey)
            let m = cw ? rightMods : leftMods
            for _ in 0..<clampedSteps {
                sendKeyboardShortcut(key: k, modifiers: m)
            }
            return "Dial \(k.uppercased())"
        }
    }

    // MARK: - Live Running macOS Applications Switcher (Focus on Tap / Hide or Quit on Hold)

    public func readRunningRegularApps(frontBundleId: String? = nil) -> [RunningMacAppItem] {
        let myBundle = Bundle.main.bundleIdentifier ?? "app.tacto.studio"
        let apps = NSWorkspace.shared.runningApplications.filter { app in
            guard app.activationPolicy == .regular && !app.isTerminated else { return false }
            if app.bundleIdentifier == myBundle { return false }
            return !(app.localizedName ?? "").isEmpty
        }
        var seen = Set<String>()
        var items: [RunningMacAppItem] = []
        for app in apps {
            let name = app.localizedName ?? "App"
            let path = app.bundleURL?.path ?? ""
            let bid = app.bundleIdentifier ?? ""
            let dedupKey = path.isEmpty ? name : path
            guard !seen.contains(dedupKey) else { continue }
            seen.insert(dedupKey)
            let active = (!bid.isEmpty && bid == frontBundleId) || app.isActive
            items.append(RunningMacAppItem(name: name, path: path, bundleId: bid, isActive: active))
        }
        // Keep Finder first if present, then active/alphabetical up to 12 apps
        items.sort { a, b in
            if a.bundleId == "com.apple.finder" { return true }
            if b.bundleId == "com.apple.finder" { return false }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
        return Array(items.prefix(12))
    }

    public func controlRunningApp(path: String, bundleId: String, op: String) -> String {
        recordPadInteraction()
        let match = NSWorkspace.shared.runningApplications.first { app in
            if !bundleId.isEmpty && app.bundleIdentifier == bundleId { return true }
            if !path.isEmpty && app.bundleURL?.path == path { return true }
            return false
        }
        let label = match?.localizedName ?? ((path as NSString).deletingPathExtension as NSString).lastPathComponent
        switch op {
        case "hide":
            match?.hide()
            return "Ocultada: \(label)"
        case "quit":
            if match?.bundleIdentifier == "com.apple.finder" {
                match?.hide()
                return "Ocultado: Finder"
            }
            match?.terminate()
            return "Cerrando: \(label)"
        default:
            if let app = match {
                app.unhide()
                app.activate()
                return "Enfocada: \(label)"
            } else if !path.isEmpty {
                launchOrFocusApplication(pathOrName: path)
                return "Abriendo: \(label)"
            }
            return "App no disponible"
        }
    }

    // MARK: - Live Clipboard History Watcher & One-Tap Paste

    public func pollClipboardIfNeeded() {
        let pb = NSPasteboard.general
        let cc = pb.changeCount
        guard cc != lastPasteboardChangeCount else { return }
        lastPasteboardChangeCount = cc

        guard let raw = pb.string(forType: .string) else { return }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let clipped = String(raw.prefix(4096))
        let oneLine = trimmed
            .replacingOccurrences(of: "\r\n", with: " ↵ ")
            .replacingOccurrences(of: "\n", with: " ↵ ")
        let preview = oneLine.count > 68 ? (String(oneLine.prefix(68)) + "…") : oneLine

        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        let entry = ClipboardEntry(id: UUID().uuidString, preview: preview, timeLabel: df.string(from: Date()))

        clipboardLock.lock()
        clipboardBuffer.removeAll { $0.fullText == clipped }
        clipboardBuffer.insert((entry, clipped), at: 0)
        if clipboardBuffer.count > 8 {
            clipboardBuffer = Array(clipboardBuffer.prefix(8))
        }
        clipboardLock.unlock()
    }

    public func currentClipboardEntries() -> [ClipboardEntry] {
        clipboardLock.lock()
        let list = clipboardBuffer.map { $0.entry }
        clipboardLock.unlock()
        return list
    }

    public func pasteClipboardEntry(id: String, plainText: Bool) -> String {
        recordPadInteraction()
        clipboardLock.lock()
        let found = clipboardBuffer.first(where: { $0.entry.id == id })
        clipboardLock.unlock()
        guard let item = found else { return "Elemento no encontrado" }

        let pb = NSPasteboard.general
        pb.clearContents()
        let textToPaste = plainText ? item.fullText.trimmingCharacters(in: .whitespacesAndNewlines) : item.fullText
        pb.setString(textToPaste, forType: .string)
        lastPasteboardChangeCount = pb.changeCount
        usleep(28_000)
        sendKeyboardShortcut(key: "v", modifiers: ["cmd"])
        return "Pegado: \(item.entry.preview)"
    }

    public func clearClipboardHistory() {
        clipboardLock.lock()
        clipboardBuffer.removeAll()
        clipboardLock.unlock()
    }

    // MARK: - HTTP Webhook Action Executor (Home Assistant, Smart Lights, OBS, APIs)

    public func executeWebhook(action: PadAction) {
        recordPadInteraction()
        let urlStr = action.webhookURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: urlStr), url.scheme != nil else {
            DispatchQueue.main.async {
                AppStateStore.shared.lastActionLog = "Webhook: URL inválida"
            }
            return
        }
        var req = URLRequest(url: url, timeoutInterval: 10)
        req.httpMethod = action.webhookMethod.isEmpty ? "POST" : action.webhookMethod.uppercased()

        let hdrStr = action.webhookHeadersJSON.trimmingCharacters(in: .whitespacesAndNewlines)
        if !hdrStr.isEmpty,
           let hdrData = hdrStr.data(using: .utf8),
           let dict = try? JSONSerialization.jsonObject(with: hdrData) as? [String: Any] {
            for (k, v) in dict {
                req.setValue("\(v)", forHTTPHeaderField: k)
            }
        }
        if !action.webhookBody.isEmpty && req.httpMethod != "GET" {
            if req.value(forHTTPHeaderField: "Content-Type") == nil {
                req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
            req.httpBody = action.webhookBody.data(using: .utf8)
        }

        URLSession.shared.dataTask(with: req) { _, resp, err in
            let statusMsg: String
            if let err = err {
                statusMsg = "Webhook error: \(err.localizedDescription)"
            } else {
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 200
                statusMsg = "Webhook HTTP \(code) OK"
            }
            DispatchQueue.main.async {
                AppStateStore.shared.lastActionLog = statusMsg
            }
        }.resume()
    }

    // MARK: - Mac HID Idle Detector (For Smart StandBy Desk Clock) & Launch at Login

    public func readMacIdleSeconds() -> Int {
        let hidMouse = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .mouseMoved)
        let hidClick = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .leftMouseDown)
        let hidKey   = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        let padIdle  = max(0, Date().timeIntervalSince1970 - lastPadInteractionTimestamp)
        let minIdle  = min(min(hidMouse, hidClick), min(hidKey, padIdle))
        if minIdle.isNaN || minIdle.isInfinite || minIdle < 0 { return 0 }
        return Int(min(86_400, floor(minIdle)))
    }

    public func wakeMacDisplay() {
        recordPadInteraction()
        runProcessAsync("/usr/bin/caffeinate", ["-u", "-t", "2"])
    }

    private var launchAgentPlistURL: URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home.appendingPathComponent("Library/LaunchAgents/app.tacto.studio.plist")
    }

    public func isLaunchAtLoginEnabled() -> Bool {
        return FileManager.default.fileExists(atPath: launchAgentPlistURL.path)
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        let url = launchAgentPlistURL
        if !enabled {
            try? FileManager.default.removeItem(at: url)
            return
        }
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let execPath = FileManager.default.fileExists(atPath: "/Applications/Tacto.app/Contents/MacOS/Tacto")
            ? "/Applications/Tacto.app/Contents/MacOS/Tacto"
            : (Bundle.main.executablePath ?? "/Applications/Tacto.app/Contents/MacOS/Tacto")

        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>Label</key>
            <string>app.tacto.studio</string>
            <key>ProgramArguments</key>
            <array>
                <string>\(execPath)</string>
            </array>
            <key>RunAtLoad</key>
            <true/>
            <key>KeepAlive</key>
            <false/>
        </dict>
        </plist>
        """
        try? plist.write(to: url, atomically: true, encoding: .utf8)
    }

    // MARK: - Multi-Monitor Live Screen Capture & Direct Touch Mapping (Duet-Style Panel)

    public func activeDisplayIDs() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        guard CGGetActiveDisplayList(8, &ids, &count) == .success, count > 0 else {
            return [CGMainDisplayID()]
        }
        let active = Array(ids.prefix(Int(count)))
        let mainID = CGMainDisplayID()
        var ordered: [CGDirectDisplayID] = []
        if active.contains(mainID) { ordered.append(mainID) }
        for id in active where id != mainID { ordered.append(id) }
        return ordered.isEmpty ? [mainID] : ordered
    }

    @discardableResult
    public func requestScreenCapturePermission() -> Bool {
        // Clear retry latch so the very next /api/screen request tests ScreenCaptureKit once
        scLock.lock()
        let wasBlocked = scCaptureBlockedUntilManualRetry
        scCaptureBlockedUntilManualRetry = false
        cachedSCDisplays = []
        scLock.unlock()

        // Try one single ScreenCaptureKit probe right now; only open System Settings if it actually fails!
        let displays = fetchOrderedSCDisplays()
        if !displays.isEmpty {
            return true
        }
        if wasBlocked, let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            DispatchQueue.main.async {
                NSWorkspace.shared.open(url)
            }
        }
        return false
    }

    private func fetchOrderedSCDisplays() -> [SCDisplay] {
        let now = Date().timeIntervalSince1970
        scLock.lock()
        if scCaptureBlockedUntilManualRetry {
            scLock.unlock()
            return []
        }
        if !cachedSCDisplays.isEmpty && (now - lastSCDisplaysFetch < 10.0) {
            let copy = cachedSCDisplays
            scLock.unlock()
            return copy
        }
        scLock.unlock()

        let sem = DispatchSemaphore(value: 0)
        var fetched: [SCDisplay] = []
        var hadError = false
        SCShareableContent.getExcludingDesktopWindows(false, onScreenWindowsOnly: true) { content, err in
            if err != nil {
                hadError = true
            } else if let displays = content?.displays, !displays.isEmpty {
                let mainID = CGMainDisplayID()
                fetched = displays.sorted { a, b in
                    if a.displayID == mainID { return true }
                    if b.displayID == mainID { return false }
                    return a.frame.origin.x < b.frame.origin.x
                }
            }
            sem.signal()
        }
        _ = sem.wait(timeout: .now() + 2.5)

        scLock.lock()
        if hadError || fetched.isEmpty {
            // Latch blocked state immediately so ScreenCaptureKit NEVER prompts twice!
            scCaptureBlockedUntilManualRetry = true
            scCaptureVerifiedWorking = false
        } else {
            cachedSCDisplays = fetched
            lastSCDisplaysFetch = now
            scCaptureVerifiedWorking = true
        }
        scLock.unlock()
        return fetched
    }

    public func captureDisplayJPEGData(displayIndex: Int, maxWidth: CGFloat = 1120, quality: CGFloat = 0.65) -> Data? {
        let scDisplays = fetchOrderedSCDisplays()
        guard !scDisplays.isEmpty else { return nil }
        let safeIdx = ((displayIndex % scDisplays.count) + scDisplays.count) % scDisplays.count
        let disp = scDisplays[safeIdx]

        let srcW = CGFloat(max(1, disp.width))
        let srcH = CGFloat(max(1, disp.height))
        let clampedMaxW = max(360, min(1920, maxWidth))
        let scale = min(1.0, clampedMaxW / srcW)
        let dstW = max(320, Int(round(srcW * scale)))
        let dstH = max(200, Int(round(srcH * scale)))

        let filter = SCContentFilter(display: disp, excludingWindows: [])
        let cfg = SCStreamConfiguration()
        cfg.width = dstW
        cfg.height = dstH
        cfg.showsCursor = true
        cfg.scalesToFit = true
        cfg.capturesAudio = false

        let sem = DispatchSemaphore(value: 0)
        var capturedCG: CGImage? = nil
        var captureFailed = false
        SCScreenshotManager.captureImage(contentFilter: filter, configuration: cfg) { img, err in
            if err != nil || img == nil {
                captureFailed = true
            } else {
                capturedCG = img
            }
            sem.signal()
        }
        _ = sem.wait(timeout: .now() + 2.5)

        if captureFailed {
            scLock.lock()
            scCaptureBlockedUntilManualRetry = true
            scCaptureVerifiedWorking = false
            scLock.unlock()
            return nil
        }

        scLock.lock()
        scCaptureVerifiedWorking = true
        scLock.unlock()

        guard let finalCG = capturedCG else { return nil }
        let rep = NSBitmapImageRep(cgImage: finalCG)
        let clampedQ = max(0.3, min(0.9, quality))
        return rep.representation(using: .jpeg, properties: [.compressionFactor: clampedQ])
    }

    public func handleScreenMirrorInput(
        displayIndex: Int,
        normX: Double,
        normY: Double,
        action: String,
        scrollDX: Int32 = 0,
        scrollDY: Int32 = 0
    ) {
        recordPadInteraction()
        let displays = activeDisplayIDs()
        guard !displays.isEmpty else { return }
        let safeIdx = ((displayIndex % displays.count) + displays.count) % displays.count
        let bounds = CGDisplayBounds(displays[safeIdx])

        let nx = max(0.0, min(1.0, normX))
        let ny = max(0.0, min(1.0, normY))
        let pt = CGPoint(
            x: bounds.origin.x + CGFloat(nx) * max(1, bounds.width - 1),
            y: bounds.origin.y + CGFloat(ny) * max(1, bounds.height - 1)
        )
        CGWarpMouseCursorPosition(pt)
        CGAssociateMouseAndMouseCursorPosition(1)

        switch action {
        case "move":
            CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: pt, mouseButton: .left)?.post(tap: .cghidEventTap)
        case "click":
            CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: pt, mouseButton: .left)?.post(tap: .cghidEventTap)
            usleep(10_000)
            if let down = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: pt, mouseButton: .left),
               let up = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: pt, mouseButton: .left) {
                down.setIntegerValueField(.mouseEventClickState, value: 1)
                up.setIntegerValueField(.mouseEventClickState, value: 1)
                down.post(tap: .cghidEventTap)
                usleep(14_000)
                up.post(tap: .cghidEventTap)
            }
        case "doubleClick":
            CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: pt, mouseButton: .left)?.post(tap: .cghidEventTap)
            usleep(10_000)
            for c in 1...2 {
                if let down = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: pt, mouseButton: .left),
                   let up = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: pt, mouseButton: .left) {
                    down.setIntegerValueField(.mouseEventClickState, value: Int64(c))
                    up.setIntegerValueField(.mouseEventClickState, value: Int64(c))
                    down.post(tap: .cghidEventTap)
                    usleep(12_000)
                    up.post(tap: .cghidEventTap)
                    if c == 1 { usleep(22_000) }
                }
            }
        case "rightClick":
            CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: pt, mouseButton: .left)?.post(tap: .cghidEventTap)
            usleep(10_000)
            CGEvent(mouseEventSource: nil, mouseType: .rightMouseDown, mouseCursorPosition: pt, mouseButton: .right)?.post(tap: .cghidEventTap)
            usleep(14_000)
            CGEvent(mouseEventSource: nil, mouseType: .rightMouseUp, mouseCursorPosition: pt, mouseButton: .right)?.post(tap: .cghidEventTap)
        case "dragStart":
            mouseDragButtonDown = true
            CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: pt, mouseButton: .left)?.post(tap: .cghidEventTap)
            usleep(8_000)
            CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: pt, mouseButton: .left)?.post(tap: .cghidEventTap)
        case "dragMove":
            if !mouseDragButtonDown {
                mouseDragButtonDown = true
                CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: pt, mouseButton: .left)?.post(tap: .cghidEventTap)
            }
            CGEvent(mouseEventSource: nil, mouseType: .leftMouseDragged, mouseCursorPosition: pt, mouseButton: .left)?.post(tap: .cghidEventTap)
        case "dragEnd":
            mouseDragButtonDown = false
            CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: pt, mouseButton: .left)?.post(tap: .cghidEventTap)
        case "scroll":
            CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: pt, mouseButton: .left)?.post(tap: .cghidEventTap)
            scrollMouse(dx: scrollDX, dy: scrollDY)
        default:
            break
        }
    }

    // MARK: - qBittorrent Web API v2 Native Integration

    public func discoverDefaultQBitSettings(force: Bool = false) -> (url: String, username: String, webUIEnabled: Bool) {
        let now = Date().timeIntervalSince1970
        if !force && cachedQBitIniSnap.ts > 0 && (now - cachedQBitIniSnap.ts < 20.0) {
            return (cachedQBitIniSnap.url, cachedQBitIniSnap.username, cachedQBitIniSnap.webUIEnabled)
        }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = [
            "\(home)/.config/qBittorrent/qBittorrent.ini",
            "\(home)/Library/Preferences/qBittorrent/qBittorrent.ini"
        ]
        var port = "8080"
        var user = "admin"
        var enabled = false
        for path in candidates {
            if let content = try? String(contentsOfFile: path, encoding: .utf8),
               (content.contains("[BitTorrent]") || content.contains("[Preferences]") || content.contains("[WebUI]")) {
                var inWebUISection = false
                for line in content.components(separatedBy: .newlines) {
                    let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                    if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") {
                        inWebUISection = (trimmed.lowercased() == "[webui]")
                        continue
                    }
                    if inWebUISection {
                        // qBittorrent v5.x [WebUI] section keys
                        if trimmed.hasPrefix("Enabled=") {
                            let v = String(trimmed.dropFirst("Enabled=".count)).trimmingCharacters(in: .whitespaces).lowercased()
                            enabled = (v == "true" || v == "1")
                        } else if trimmed.hasPrefix("Port=") {
                            let v = String(trimmed.dropFirst("Port=".count)).trimmingCharacters(in: .whitespaces)
                            if !v.isEmpty && v != "5560" { port = v }
                        } else if trimmed.hasPrefix("Username=") {
                            let v = String(trimmed.dropFirst("Username=".count)).trimmingCharacters(in: .whitespaces)
                            if !v.isEmpty { user = v }
                        }
                    } else {
                        // Legacy qBittorrent v4.x [Preferences] WebUI\* keys
                        if trimmed.hasPrefix("WebUI\\Enabled=") {
                            let v = String(trimmed.dropFirst("WebUI\\Enabled=".count)).trimmingCharacters(in: .whitespaces).lowercased()
                            if v == "true" || v == "1" { enabled = true }
                        } else if trimmed.hasPrefix("WebUI\\Port=") {
                            let v = String(trimmed.dropFirst("WebUI\\Port=".count)).trimmingCharacters(in: .whitespaces)
                            if !v.isEmpty && v != "5560" { port = v }
                        } else if trimmed.hasPrefix("WebUI\\Username=") {
                            let v = String(trimmed.dropFirst("WebUI\\Username=".count)).trimmingCharacters(in: .whitespaces)
                            if !v.isEmpty { user = v }
                        }
                    }
                }
                break
            }
        }
        cachedQBitIniSnap = ("http://127.0.0.1:\(port)", user, enabled, now)
        return ("http://127.0.0.1:\(port)", user, enabled)
    }

    /// Generates Qt / qBittorrent v4.6+ & v5.x mandatory PBKDF2-HMAC-SHA512 (100,000 iterations) @ByteArray(salt:hash)
    private static func generateQBittorrentPBKDF2Entry(password: String) -> String {
        var salt = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, salt.count, &salt)
        let passData = Array(password.utf8)
        var derived = [UInt8](repeating: 0, count: 64)
        let status = passData.withUnsafeBufferPointer { passPtr in
            salt.withUnsafeBufferPointer { saltPtr in
                derived.withUnsafeMutableBufferPointer { outPtr in
                    CCKeyDerivationPBKDF(
                        CCPBKDFAlgorithm(kCCPBKDF2),
                        passPtr.baseAddress?.withMemoryRebound(to: Int8.self, capacity: passData.count) { $0 },
                        passData.count,
                        saltPtr.baseAddress,
                        salt.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA512),
                        100_000,
                        outPtr.baseAddress,
                        64
                    )
                }
            }
        }
        guard status == kCCSuccess else { return "" }
        let saltB64 = Data(salt).base64EncodedString()
        let hashB64 = Data(derived).base64EncodedString()
        return "\"@ByteArray(\(saltB64):\(hashB64))\""
    }

    public func enableQBittorrentWebUIAutomatically() {
        cachedQBitIniSnap.ts = 0
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            var curUser = "admin"
            var curPass = ""
            DispatchQueue.main.sync {
                curUser = AppStateStore.shared.config.effectiveQBitUsername
                curPass = AppStateStore.shared.config.effectiveQBitPassword
            }
            if curUser.trimmingCharacters(in: .whitespaces).isEmpty { curUser = "admin" }
            if curPass.trimmingCharacters(in: .whitespaces).isEmpty { curPass = "tactolocal123" }

            // 1. Gracefully quit qBittorrent and wait up to 12s so all active torrents finish saving fastresume!
            let running = NSWorkspace.shared.runningApplications.filter {
                ($0.localizedName?.lowercased().contains("qbittorrent") == true) ||
                ($0.bundleIdentifier?.lowercased().contains("qbittorrent") == true)
            }
            let wasRunning = !running.isEmpty
            for app in running { app.terminate() }
            var waited = 0
            while waited < 120 {
                let stillUp = NSWorkspace.shared.runningApplications.contains {
                    ($0.localizedName?.lowercased().contains("qbittorrent") == true) ||
                    ($0.bundleIdentifier?.lowercased().contains("qbittorrent") == true)
                }
                if !stillUp { break }
                usleep(100_000)
                waited += 1
            }
            usleep(350_000)

            // 2. Patch ~/.config/qBittorrent/qBittorrent.ini (Qt6 QSettings::IniFormat on macOS) with BOTH [WebUI] (v5+) & [Preferences] (v4)
            let home = FileManager.default.homeDirectoryForCurrentUser.path
            let dotConfigDir = "\(home)/.config/qBittorrent"
            let stubIniPath = "\(home)/Library/Preferences/qBittorrent/qBittorrent.ini"
            try? FileManager.default.createDirectory(atPath: dotConfigDir, withIntermediateDirectories: true)

            if let stubTxt = try? String(contentsOfFile: stubIniPath, encoding: .utf8),
               !stubTxt.contains("[BitTorrent]") && !stubTxt.contains("[Meta]") {
                try? FileManager.default.removeItem(atPath: stubIniPath)
            }

            let iniPath = "\(dotConfigDir)/qBittorrent.ini"
            let pbkdf2Val = Self.generateQBittorrentPBKDF2Entry(password: curPass)
            var chosenPort = "8080"

            var existingLines: [String] = []
            if let existing = try? String(contentsOfFile: iniPath, encoding: .utf8) {
                existingLines = existing.components(separatedBy: .newlines)
            }

            var inWebUI = false
            var existingPBKDF2: String? = nil
            var cleanedLines: [String] = []

            for l in existingLines {
                let t = l.trimmingCharacters(in: .whitespaces)
                if t.hasPrefix("[") && t.hasSuffix("]") {
                    inWebUI = (t.lowercased() == "[webui]")
                    if inWebUI { continue }
                }
                if inWebUI {
                    if t.hasPrefix("Port=") {
                        let p = String(t.dropFirst("Port=".count)).trimmingCharacters(in: .whitespaces)
                        if !p.isEmpty && p != "5560" { chosenPort = p }
                    } else if t.hasPrefix("Password_PBKDF2=") {
                        let v = String(t.dropFirst("Password_PBKDF2=".count)).trimmingCharacters(in: .whitespaces)
                        if !v.isEmpty { existingPBKDF2 = v }
                    }
                    continue
                }
                if t.hasPrefix("WebUI\\") {
                    if t.hasPrefix("WebUI\\Port=") {
                        let p = String(t.dropFirst("WebUI\\Port=".count)).trimmingCharacters(in: .whitespaces)
                        if !p.isEmpty && p != "5560" { chosenPort = p }
                    } else if t.hasPrefix("WebUI\\Password_PBKDF2=") && existingPBKDF2 == nil {
                        let v = String(t.dropFirst("WebUI\\Password_PBKDF2=".count)).trimmingCharacters(in: .whitespaces)
                        if !v.isEmpty { existingPBKDF2 = v }
                    }
                    continue
                }
                cleanedLines.append(l)
            }

            let finalPBKDF2 = existingPBKDF2 ?? pbkdf2Val
            var prefKeys = [
                "WebUI\\Address=127.0.0.1",
                "WebUI\\Enabled=true",
                "WebUI\\LocalHostAuth=false",
                "WebUI\\Port=\(chosenPort)",
                "WebUI\\Username=\(curUser)"
            ]
            if !finalPBKDF2.isEmpty {
                prefKeys.append("WebUI\\Password_PBKDF2=\(finalPBKDF2)")
            }

            if let prefIdx = cleanedLines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == "[Preferences]" }) {
                cleanedLines.insert(contentsOf: prefKeys, at: prefIdx + 1)
            } else {
                cleanedLines.append("[Preferences]")
                cleanedLines.append(contentsOf: prefKeys)
            }

            // Append qBittorrent v5.x [WebUI] section
            cleanedLines.append("")
            cleanedLines.append("[WebUI]")
            cleanedLines.append("Address=127.0.0.1")
            cleanedLines.append("Enabled=true")
            cleanedLines.append("LocalHostAuth=false")
            if !finalPBKDF2.isEmpty {
                cleanedLines.append("Password_PBKDF2=\(finalPBKDF2)")
            }
            cleanedLines.append("Port=\(chosenPort)")
            cleanedLines.append("Username=\(curUser)")

            try? cleanedLines.joined(separator: "\n").write(toFile: iniPath, atomically: true, encoding: .utf8)

            let finalURL = "http://127.0.0.1:\(chosenPort)"
            DispatchQueue.main.async {
                AppStateStore.shared.config.effectiveQBitEnabled = true
                AppStateStore.shared.config.effectiveQBitURL = finalURL
                AppStateStore.shared.config.effectiveQBitUsername = curUser
                AppStateStore.shared.config.effectiveQBitPassword = curPass
            }

            // 3. Relaunch qBittorrent and poll once WebUI HTTP listener comes up
            if wasRunning || FileManager.default.fileExists(atPath: "/Applications/qbittorrent.app") {
                self.runProcessAsync("/usr/bin/open", ["-g", "/Applications/qbittorrent.app"])
            }
            self.emitToast("⚡ Activando WebUI de qBittorrent en \(finalURL)...")
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 3.8) {
                var cfg = AppConfig()
                DispatchQueue.main.sync { cfg = AppStateStore.shared.config }
                self.pollQBittorrentThrottled(config: cfg, force: true)
            }
        }
    }

    private func normalizedBaseURL(_ raw: String, fallback: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { s = fallback }
        if !s.lowercased().hasPrefix("http://") && !s.lowercased().hasPrefix("https://") {
            s = "http://" + s
        }
        while s.hasSuffix("/") { s.removeLast() }
        return s
    }

    private func loginToQBittorrent(baseURL: String, username: String, password: String, completion: ((Bool) -> Void)? = nil) {
        guard !qbitLoginInFlight, let url = URL(string: "\(baseURL)/api/v2/auth/login") else {
            completion?(false)
            return
        }
        qbitLoginInFlight = true
        var req = URLRequest(url: url, timeoutInterval: 4)
        req.httpMethod = "POST"
        req.setValue(baseURL, forHTTPHeaderField: "Referer")
        req.setValue(baseURL, forHTTPHeaderField: "Origin")
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let uEnc = username.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? username
        let pEnc = password.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? password
        req.httpBody = "username=\(uEnc)&password=\(pEnc)".data(using: .utf8)

        qbitSession.dataTask(with: req) { [weak self] data, resp, _ in
            self?.qbitLoginInFlight = false
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let txt = String(data: data ?? Data(), encoding: .utf8) ?? ""
            let ok = (code == 200 && txt.localizedCaseInsensitiveContains("Ok"))
            completion?(ok)
        }.resume()
    }

    public func pollQBittorrentThrottled(config: AppConfig, force: Bool = false) {
        let now = Date().timeIntervalSince1970
        guard force || (now - lastQBitPoll >= 2.0) else { return }
        lastQBitPoll = now

        let base = normalizedBaseURL(config.effectiveQBitURL, fallback: "http://127.0.0.1:8080")
        let user = config.effectiveQBitUsername
        let pass = config.effectiveQBitPassword

        guard let transferURL = URL(string: "\(base)/api/v2/transfer/info"),
              let torrentsURL = URL(string: "\(base)/api/v2/torrents/info?sort=added_on&reverse=true&limit=10"),
              let altModeURL = URL(string: "\(base)/api/v2/transfer/speedLimitsMode") else { return }

        var tReq = URLRequest(url: transferURL)
        tReq.setValue(base, forHTTPHeaderField: "Referer")

        qbitSession.dataTask(with: tReq) { [weak self] data, resp, err in
            guard let self = self else { return }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if err != nil || code == 0 {
                self.cachedQBit = (false, false, 0, 0, false, 0, [])
                return
            }
            if code == 403 {
                if !pass.isEmpty {
                    self.loginToQBittorrent(baseURL: base, username: user, password: pass) { ok in
                        if ok {
                            self.pollQBittorrentThrottled(config: config, force: true)
                        } else {
                            self.cachedQBit = (true, true, 0, 0, false, 0, [])
                        }
                    }
                } else {
                    self.cachedQBit = (true, true, 0, 0, false, 0, [])
                }
                return
            }
            guard code == 200,
                  let data = data,
                  let tJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }

            let dlBytes = (tJson["dl_info_speed"] as? NSNumber)?.doubleValue ?? 0
            let upBytes = (tJson["up_info_speed"] as? NSNumber)?.doubleValue ?? 0
            let dlKB = round((dlBytes / 1024.0) * 10) / 10
            let upKB = round((upBytes / 1024.0) * 10) / 10

            var altReq = URLRequest(url: altModeURL)
            altReq.setValue(base, forHTTPHeaderField: "Referer")
            self.qbitSession.dataTask(with: altReq) { altData, _, _ in
                let altStr = (String(data: altData ?? Data(), encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let altEnabled = (altStr == "1")

                var listReq = URLRequest(url: torrentsURL)
                listReq.setValue(base, forHTTPHeaderField: "Referer")
                self.qbitSession.dataTask(with: listReq) { lData, _, _ in
                    var items: [QBitTorrentItem] = []
                    var activeCnt = 0
                    if let lData = lData,
                       let arr = try? JSONSerialization.jsonObject(with: lData) as? [[String: Any]] {
                        for row in arr {
                            let hash = (row["hash"] as? String) ?? ""
                            let name = (row["name"] as? String) ?? "Torrent"
                            let prog = Int(round(((row["progress"] as? NSNumber)?.doubleValue ?? 0) * 100.0))
                            let spd = round((((row["dlspeed"] as? NSNumber)?.doubleValue ?? 0) / 1024.0) * 10) / 10
                            let etaSec = (row["eta"] as? NSNumber)?.intValue ?? 8640000
                            let rawState = (row["state"] as? String) ?? ""
                            let paused = rawState.lowercased().contains("paused") || rawState.lowercased().contains("stopped")
                            if !paused && prog < 100 { activeCnt += 1 }
                            items.append(QBitTorrentItem(
                                hash: hash,
                                name: name,
                                progressPct: max(0, min(100, prog)),
                                dlspeedKBps: spd,
                                etaLabel: Self.formatTorrentETA(etaSec, progress: prog, paused: paused),
                                stateLabel: Self.prettyQBitState(rawState),
                                isPaused: paused
                            ))
                        }
                    }
                    self.cachedQBit = (true, false, dlKB, upKB, altEnabled, activeCnt, items)
                    self.evaluateTorrentCompletionBridge(items: items, activeCount: activeCnt, config: config)
                }.resume()
            }.resume()
        }.resume()
    }

    private static func formatTorrentETA(_ sec: Int, progress: Int, paused: Bool) -> String {
        if paused { return "PAUSA" }
        if progress >= 100 { return "100%" }
        if sec <= 0 || sec >= 8640000 { return "∞" }
        if sec < 60 { return "\(sec)s" }
        if sec < 3600 { return "\(sec / 60)m" }
        let h = sec / 3600
        let m = (sec % 3600) / 60
        return "\(h)h\(m)m"
    }

    private static func prettyQBitState(_ raw: String) -> String {
        let l = raw.lowercased()
        if l.contains("paused") || l.contains("stopped") { return "PAUSA" }
        if l.contains("downloading") || l.contains("forceddl") { return "BAJANDO" }
        if l.contains("stalleddl") { return "ESPERA" }
        if l.contains("uploading") || l.contains("stalledup") || l.contains("forcedup") { return "SEED" }
        if l.contains("checking") { return "CHECK" }
        if l.contains("meta") { return "MAGNET" }
        return "ACTIVO"
    }

    public func executeQBitCommand(_ cmd: QBitCommand, config: AppConfig) -> String {
        let base = normalizedBaseURL(config.effectiveQBitURL, fallback: "http://127.0.0.1:8080")
        switch cmd {
        case .toggleAltSpeed:
            qbitPost(base: base, path: "/api/v2/transfer/toggleSpeedLimitsMode", body: "", config: config)
            return "qBittorrent: Modo Tortuga alternado"
        case .pauseAll:
            qbitPauseOrResumeHashes(base: base, hashes: "all", pause: true, config: config)
            return "qBittorrent: Todos pausados"
        case .resumeAll:
            qbitPauseOrResumeHashes(base: base, hashes: "all", pause: false, config: config)
            return "qBittorrent: Todos reanudados"
        case .addClipboardMagnet:
            if let clip = NSPasteboard.general.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines),
               (clip.lowercased().hasPrefix("magnet:") || clip.lowercased().hasPrefix("http")) {
                qbitAddMagnet(clip, config: config)
                return "qBittorrent: Magnet enviado"
            }
            return "Portapapeles sin enlace Magnet/HTTP"
        case .openWebUI:
            if FileManager.default.fileExists(atPath: "/Applications/qbittorrent.app") {
                launchOrFocusApplication(pathOrName: "/Applications/qbittorrent.app")
            } else {
                openURLOrPath(base)
            }
            return "Abierto qBittorrent"
        }
    }

    public func qbitToggleSingleTorrent(hash: String, currentlyPaused: Bool, config: AppConfig) {
        let base = normalizedBaseURL(config.effectiveQBitURL, fallback: "http://127.0.0.1:8080")
        qbitPauseOrResumeHashes(base: base, hashes: hash, pause: !currentlyPaused, config: config)
    }

    public func testQBittorrentConnection(config: AppConfig, completion: @escaping (_ ok: Bool, _ message: String) -> Void) {
        let base = normalizedBaseURL(config.effectiveQBitURL, fallback: "http://127.0.0.1:8080")
        let user = config.effectiveQBitUsername
        let pass = config.effectiveQBitPassword

        guard let loginURL = URL(string: "\(base)/api/v2/auth/login"),
              let listURL = URL(string: "\(base)/api/v2/torrents/info") else {
            DispatchQueue.main.async {
                completion(false, "URL de qBittorrent inválida (\(base))")
            }
            return
        }

        let probeCfg = URLSessionConfiguration.ephemeral
        probeCfg.timeoutIntervalForRequest = 4.5
        probeCfg.httpCookieAcceptPolicy = .always
        probeCfg.httpShouldSetCookies = true
        let probeSession = URLSession(configuration: probeCfg)

        let fetchTorrents: (_ loggedInWithPassword: Bool) -> Void = { [weak self] loggedIn in
            var req = URLRequest(url: listURL, timeoutInterval: 4.5)
            req.setValue(base, forHTTPHeaderField: "Referer")
            probeSession.dataTask(with: req) { data, resp, err in
                defer { probeSession.finishTasksAndInvalidate() }
                if let err = err {
                    let ini = self?.discoverDefaultQBitSettings(force: true)
                    let hint = (ini?.webUIEnabled == false)
                        ? " — la WebUI parece desactivada en qBittorrent (pulsa «Activar WebUI»)"
                        : " (\(err.localizedDescription))"
                    DispatchQueue.main.async {
                        completion(false, "No responde qBittorrent WebUI en \(base)\(hint)")
                    }
                    return
                }
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if code == 403 {
                    DispatchQueue.main.async {
                        completion(false, pass.isEmpty
                                   ? "qBittorrent en \(base) pide usuario y contraseña WebUI (HTTP 403)"
                                   : "Credenciales rechazadas por qBittorrent WebUI (HTTP 403)")
                    }
                    return
                }
                guard code == 200,
                      let data = data,
                      let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
                    DispatchQueue.main.async {
                        completion(false, "qBittorrent respondió con HTTP \(code) (verifica el puerto de la WebUI)")
                    }
                    return
                }
                let active = arr.filter { row in
                    let st = ((row["state"] as? String) ?? "").lowercased()
                    let prog = ((row["progress"] as? NSNumber)?.doubleValue ?? 0) * 100.0
                    return !st.contains("paused") && !st.contains("stopped") && prog < 100.0
                }.count
                self?.pollQBittorrentThrottled(config: config, force: true)
                let authLabel = loggedIn ? "Login OK (\(user))" : "Local sin clave"
                DispatchQueue.main.async {
                    completion(true, "qBittorrent OK (\(authLabel)) · \(arr.count) torrents (\(active) descargando)")
                }
            }.resume()
        }

        if !pass.isEmpty {
            var lReq = URLRequest(url: loginURL, timeoutInterval: 4.5)
            lReq.httpMethod = "POST"
            lReq.setValue(base, forHTTPHeaderField: "Referer")
            lReq.setValue(base, forHTTPHeaderField: "Origin")
            lReq.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            let uEnc = user.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? user
            let pEnc = pass.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? pass
            lReq.httpBody = "username=\(uEnc)&password=\(pEnc)".data(using: .utf8)

            probeSession.dataTask(with: lReq) { [weak self] data, resp, err in
                if let err = err {
                    probeSession.finishTasksAndInvalidate()
                    let ini = self?.discoverDefaultQBitSettings(force: true)
                    let hint = (ini?.webUIEnabled == false)
                        ? " — la WebUI parece desactivada en qBittorrent (pulsa «Activar WebUI»)"
                        : " (\(err.localizedDescription))"
                    DispatchQueue.main.async {
                        completion(false, "No responde qBittorrent WebUI en \(base)\(hint)")
                    }
                    return
                }
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                let bodyTxt = (String(data: data ?? Data(), encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if code == 403 {
                    probeSession.finishTasksAndInvalidate()
                    DispatchQueue.main.async {
                        completion(false, "qBittorrent bloqueó temporalmente la IP por intentos fallidos (HTTP 403)")
                    }
                    return
                }
                if bodyTxt.localizedCaseInsensitiveContains("Fails") {
                    probeSession.finishTasksAndInvalidate()
                    DispatchQueue.main.async {
                        completion(false, "Usuario o contraseña de qBittorrent WebUI incorrectos")
                    }
                    return
                }
                if code == 200 && bodyTxt.localizedCaseInsensitiveContains("Ok") {
                    fetchTorrents(true)
                } else {
                    // Fallback if localhost bypasses authentication
                    fetchTorrents(false)
                }
            }.resume()
        } else {
            fetchTorrents(false)
        }
    }

    public func testPlexConnection(config: AppConfig, completion: @escaping (_ ok: Bool, _ message: String) -> Void) {
        let base = normalizedBaseURL(config.effectivePlexURL, fallback: "http://127.0.0.1:32400")
        let manualTok = config.effectivePlexToken.trimmingCharacters(in: .whitespacesAndNewlines)
        let token = manualTok.isEmpty ? discoverLocalPlexToken() : manualTok
        let tokenOrigin = manualTok.isEmpty ? "auto-detectado" : "manual"

        guard let sessURL = URL(string: "\(base)/status/sessions") else {
            DispatchQueue.main.async {
                completion(false, "URL de Plex inválida (\(base))")
            }
            return
        }

        var req = URLRequest(url: sessURL, timeoutInterval: 4.5)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if !token.isEmpty {
            req.setValue(token, forHTTPHeaderField: "X-Plex-Token")
        }

        URLSession.shared.dataTask(with: req) { [weak self] data, resp, err in
            if let err = err {
                DispatchQueue.main.async {
                    completion(false, "No responde Plex Media Server en \(base) (\(err.localizedDescription))")
                }
                return
            }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 401 {
                DispatchQueue.main.async {
                    completion(false, token.isEmpty
                               ? "Plex responde en \(base), pero falta X-Plex-Token (HTTP 401)"
                               : "X-Plex-Token rechazado por Plex Media Server (HTTP 401)")
                }
                return
            }
            guard (200...299).contains(code) else {
                DispatchQueue.main.async {
                    completion(false, "Plex respondió con HTTP \(code) en \(base)")
                }
                return
            }

            var activeSessions = 0
            if let data = data,
               let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let mc = root["MediaContainer"] as? [String: Any] {
                if let meta = mc["Metadata"] as? [[String: Any]] {
                    activeSessions = meta.count
                } else if let sz = (mc["size"] as? NSNumber)?.intValue {
                    activeSessions = sz
                }
            }
            self?.pollPlexThrottled(config: config, force: true)
            let tokTag = token.isEmpty ? "Local sin token" : "X-Plex-Token \(tokenOrigin) OK"
            DispatchQueue.main.async {
                completion(true, "Plex OK (\(tokTag)) · \(activeSessions) sesiones activas")
            }
        }.resume()
    }

    public func qbitAddMagnet(_ magnetOrURL: String, config: AppConfig) {
        let clean = magnetOrURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let base = normalizedBaseURL(config.effectiveQBitURL, fallback: "http://127.0.0.1:8080")
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let enc = clean.addingPercentEncoding(withAllowedCharacters: allowed) ?? clean
        qbitPost(base: base, path: "/api/v2/torrents/add", body: "urls=\(enc)", config: config)
    }

    private func qbitPauseOrResumeHashes(base: String, hashes: String, pause: Bool, config: AppConfig) {
        // Supports BOTH qBittorrent v4 (/pause & /resume) AND qBittorrent v5+ (/stop & /start)!
        let primaryPath = pause ? "/api/v2/torrents/stop" : "/api/v2/torrents/start"
        let legacyPath  = pause ? "/api/v2/torrents/pause" : "/api/v2/torrents/resume"
        let body = "hashes=\(hashes)"
        qbitPost(base: base, path: primaryPath, body: body, config: config, fallbackPathOn404: legacyPath)
    }

    private func qbitPost(base: String, path: String, body: String, config: AppConfig, fallbackPathOn404: String? = nil) {
        guard let url = URL(string: "\(base)\(path)") else { return }
        var req = URLRequest(url: url, timeoutInterval: 5)
        req.httpMethod = "POST"
        req.setValue(base, forHTTPHeaderField: "Referer")
        req.setValue(base, forHTTPHeaderField: "Origin")
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = body.data(using: .utf8)

        qbitSession.dataTask(with: req) { [weak self] _, resp, _ in
            guard let self = self else { return }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 404, let fallback = fallbackPathOn404 {
                self.qbitPost(base: base, path: fallback, body: body, config: config, fallbackPathOn404: nil)
                return
            }
            if code == 403 && !config.effectiveQBitPassword.isEmpty {
                self.loginToQBittorrent(baseURL: base, username: config.effectiveQBitUsername, password: config.effectiveQBitPassword) { ok in
                    if ok {
                        self.qbitPost(base: base, path: path, body: body, config: config, fallbackPathOn404: fallbackPathOn404)
                    }
                }
                return
            }
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.22) {
                self.pollQBittorrentThrottled(config: config, force: true)
            }
        }.resume()
    }

    // MARK: - Plex Media Server Local Integration & Cinema Mode

    public func discoverLocalPlexToken() -> String {
        if let cached = cachedPlexTokenAuto, !cached.isEmpty {
            return cached
        }
        if let suite = UserDefaults(suiteName: "com.plexapp.plexmediaserver"),
           let tok = suite.string(forKey: "PlexOnlineToken"), !tok.isEmpty {
            cachedPlexTokenAuto = tok
            return tok
        }
        let plistPath = "\(FileManager.default.homeDirectoryForCurrentUser.path)/Library/Preferences/com.plexapp.plexmediaserver.plist"
        if let dict = NSDictionary(contentsOfFile: plistPath),
           let tok = dict["PlexOnlineToken"] as? String, !tok.isEmpty {
            cachedPlexTokenAuto = tok
            return tok
        }
        return ""
    }

    private func resolvedPlexToken(config: AppConfig) -> String {
        let manual = config.effectivePlexToken.trimmingCharacters(in: .whitespacesAndNewlines)
        if !manual.isEmpty { return manual }
        return discoverLocalPlexToken()
    }

    public func pollPlexThrottled(config: AppConfig, force: Bool = false) {
        let now = Date().timeIntervalSince1970
        guard force || (now - lastPlexPoll >= 2.5) else { return }
        lastPlexPoll = now

        let base = normalizedBaseURL(config.effectivePlexURL, fallback: "http://127.0.0.1:32400")
        let token = resolvedPlexToken(config: config)
        let hasTok = !token.isEmpty

        guard let sessURL = URL(string: "\(base)/status/sessions") else { return }
        var req = URLRequest(url: sessURL, timeoutInterval: 3.5)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if hasTok { req.setValue(token, forHTTPHeaderField: "X-Plex-Token") }

        URLSession.shared.dataTask(with: req) { [weak self] data, resp, err in
            guard let self = self else { return }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if err != nil || code == 0 {
                self.cachedPlex = (false, hasTok, 0, self.cachedPlex.libs, false, [])
                return
            }
            if code == 401 {
                self.cachedPlex = (true, false, 0, self.cachedPlex.libs, false, [])
                return
            }

            var sessions: [PlexSessionItem] = []
            if let data = data,
               let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let mc = root["MediaContainer"] as? [String: Any],
               let meta = mc["Metadata"] as? [[String: Any]] {
                for (idx, item) in meta.enumerated() {
                    let rawTitle = (item["title"] as? String) ?? "Reproduciendo"
                    let showTitle = (item["grandparentTitle"] as? String) ?? ""
                    let fullTitle = showTitle.isEmpty ? rawTitle : "\(showTitle) · \(rawTitle)"
                    let yearStr = (item["year"] as? NSNumber)?.stringValue ?? ""
                    let userObj = item["User"] as? [String: Any]
                    let userName = (userObj?["title"] as? String) ?? ""
                    let playerObj = item["Player"] as? [String: Any]
                    let playerTitle = (playerObj?["title"] as? String) ?? "Plex"
                    let pState = (playerObj?["state"] as? String) ?? "playing"

                    let viewOff = (item["viewOffset"] as? NSNumber)?.doubleValue ?? 0
                    let dur = max(1, (item["duration"] as? NSNumber)?.doubleValue ?? 1)
                    let pct = max(0, min(100, Int(round((viewOff / dur) * 100.0))))

                    let isTranscoding = (item["TranscodeSession"] as? [String: Any]) != nil
                    let qLabel = isTranscoding ? "TRANSCODE" : "DIRECT PLAY"
                    let sub = [userName, playerTitle, yearStr].filter { !$0.isEmpty }.joined(separator: " · ")

                    sessions.append(PlexSessionItem(
                        id: "plex-\(idx)",
                        title: fullTitle,
                        subtitle: sub.isEmpty ? "Sesión local" : sub,
                        player: playerTitle,
                        state: pState,
                        progressPct: pct,
                        qualityLabel: qLabel
                    ))
                }
            }

            self.cachedPlex.online = true
            self.cachedPlex.tokenFound = hasTok || code == 200
            self.cachedPlex.streams = sessions.count
            self.cachedPlex.sessions = sessions

            if force || (now - self.lastPlexSectionsPoll >= 20.0) {
                self.lastPlexSectionsPoll = now
                if let secURL = URL(string: "\(base)/library/sections") {
                    var sReq = URLRequest(url: secURL, timeoutInterval: 3.5)
                    sReq.setValue("application/json", forHTTPHeaderField: "Accept")
                    if hasTok { sReq.setValue(token, forHTTPHeaderField: "X-Plex-Token") }
                    URLSession.shared.dataTask(with: sReq) { sData, _, _ in
                        if let sData = sData,
                           let root = try? JSONSerialization.jsonObject(with: sData) as? [String: Any],
                           let mc = root["MediaContainer"] as? [String: Any],
                           let dirs = mc["Directory"] as? [[String: Any]] {
                            let refreshing = dirs.contains { (($0["refreshing"] as? NSNumber)?.boolValue ?? false) }
                            self.cachedPlex.libs = dirs.count
                            self.cachedPlex.scanning = refreshing
                        }
                    }.resume()
                }
            }
        }.resume()
    }

    public func executePlexCommand(_ cmd: PlexCommand, config: AppConfig) -> String {
        let base = normalizedBaseURL(config.effectivePlexURL, fallback: "http://127.0.0.1:32400")
        let token = resolvedPlexToken(config: config)

        switch cmd {
        case .scanAllLibraries:
            guard let url = URL(string: "\(base)/library/sections/all/refresh") else { return "URL Plex inválida" }
            var req = URLRequest(url: url, timeoutInterval: 5)
            if !token.isEmpty { req.setValue(token, forHTTPHeaderField: "X-Plex-Token") }
            cachedPlex.scanning = true
            URLSession.shared.dataTask(with: req) { [weak self] _, _, _ in
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.8) {
                    self?.pollPlexThrottled(config: config, force: true)
                }
            }.resume()
            return "Plex: Escaneando todas las bibliotecas"

        case .cinemaMode:
            // 1. Enable qBittorrent Turtle Mode if currently disabled
            if cachedQBit.online && !cachedQBit.altSpeed {
                let qbBase = normalizedBaseURL(config.effectiveQBitURL, fallback: "http://127.0.0.1:8080")
                qbitPost(base: qbBase, path: "/api/v2/transfer/toggleSpeedLimitsMode", body: "", config: config)
            }
            // 2. Refresh Plex libraries
            _ = executePlexCommand(.scanAllLibraries, config: config)
            // 3. Open Plex Player or Web
            _ = executePlexCommand(.openPlexApp, config: config)
            // 4. Enable Focus / DND if currently off
            if !focusModeSimState {
                executeSystemCommand(.toggleFocusDND)
            }
            return "🍿 Modo Cine activado (Tortuga qBit + Scan + Plex)"

        case .openPlexApp:
            if FileManager.default.fileExists(atPath: "/Applications/Plex.app") {
                launchOrFocusApplication(pathOrName: "/Applications/Plex.app")
            } else if FileManager.default.fileExists(atPath: "/Applications/Plex HTPC.app") {
                launchOrFocusApplication(pathOrName: "/Applications/Plex HTPC.app")
            } else {
                openURLOrPath("\(base)/web")
            }
            return "Plex abierto"

        case .skipForward30:
            focusPlexPlayerIfRunning()
            sendKeyboardShortcut(key: "right", modifiers: [])
            return "Plex +30s"

        case .skipBack10:
            focusPlexPlayerIfRunning()
            sendKeyboardShortcut(key: "left", modifiers: [])
            return "Plex −10s"

        case .toggleSubtitles:
            focusPlexPlayerIfRunning()
            sendKeyboardShortcut(key: "s", modifiers: [])
            return "Plex Subtítulos"

        case .cycleAudioTrack:
            focusPlexPlayerIfRunning()
            sendKeyboardShortcut(key: "a", modifiers: [])
            return "Plex Audio"

        case .toggleFullscreen:
            focusPlexPlayerIfRunning()
            sendKeyboardShortcut(key: "f", modifiers: ["ctrl", "cmd"])
            return "Plex Pantalla Completa"
        }
    }

    private func focusPlexPlayerIfRunning() {
        if FileManager.default.fileExists(atPath: "/Applications/Plex.app") {
            focusRunningAppIfNeeded(appPath: "/Applications/Plex.app")
        } else if FileManager.default.fileExists(atPath: "/Applications/Plex HTPC.app") {
            focusRunningAppIfNeeded(appPath: "/Applications/Plex HTPC.app")
        }
    }

    // MARK: - Tailscale Remote Access Auto-Detection (100.64.0.0/10 CGNAT / utun + MagicDNS)

    public func readTailscaleSnapshot(force: Bool = false) -> (installed: Bool, ip: String, dns: String, peers: Int) {
        let nowSnap = Date().timeIntervalSince1970
        if !force && cachedTailscaleSnap.ts > 0 && (nowSnap - cachedTailscaleSnap.ts < 10.0) {
            return (cachedTailscaleSnap.installed, cachedTailscaleSnap.ip, cachedTailscaleSnap.dns, cachedTailscaleSnap.peers)
        }
        let cliCandidates = [
            "/Applications/Tailscale.app/Contents/MacOS/Tailscale",
            "/opt/homebrew/bin/tailscale",
            "/usr/local/bin/tailscale"
        ]
        let appInstalled = FileManager.default.fileExists(atPath: "/Applications/Tailscale.app")
            || cliCandidates.contains(where: { FileManager.default.isExecutableFile(atPath: $0) })

        var foundIP = ""
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        if getifaddrs(&ifaddr) == 0, let first = ifaddr {
            defer { freeifaddrs(ifaddr) }
            var ptr: UnsafeMutablePointer<ifaddrs>? = first
            while let cur = ptr {
                let iface = cur.pointee
                if let addr = iface.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                    let name = String(cString: iface.ifa_name)
                    if name.hasPrefix("utun") || name.hasPrefix("tailscale") {
                        var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                        getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST)
                        let ip = String(cString: host)
                        if Self.isTailscaleCGNATAddress(ip) {
                            foundIP = ip
                            break
                        }
                    }
                }
                ptr = iface.ifa_next
            }
        }

        let now = Date().timeIntervalSince1970
        if !foundIP.isEmpty && (now - lastTailscaleDNSCheck > 30) {
            lastTailscaleDNSCheck = now
            if let cli = cliCandidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
                DispatchQueue.global(qos: .utility).async { [weak self] in
                    let out = self?.runProcessCapture(cli, ["status", "--json"]) ?? ""
                    if let data = out.data(using: .utf8),
                       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                        if let selfNode = json["Self"] as? [String: Any],
                           var dns = selfNode["DNSName"] as? String {
                            while dns.hasSuffix(".") { dns.removeLast() }
                            self?.cachedTailscaleDNS = dns
                        }
                        let peersDict = json["Peer"] as? [String: Any]
                        self?.cachedTailscalePeerCount = peersDict?.count ?? 0
                    }
                }
            }
        } else if foundIP.isEmpty {
            cachedTailscaleDNS = ""
            cachedTailscalePeerCount = -1
        }

        cachedTailscaleSnap = (appInstalled, foundIP, cachedTailscaleDNS, cachedTailscalePeerCount, nowSnap)
        return (appInstalled, foundIP, cachedTailscaleDNS, cachedTailscalePeerCount)
    }

    public static func isTailscaleCGNATAddress(_ ip: String) -> Bool {
        let parts = ip.split(separator: ".").compactMap { Int($0) }
        guard parts.count == 4 else { return false }
        // RFC 6598 100.64.0.0/10 used by Tailscale
        return parts[0] == 100 && parts[1] >= 64 && parts[1] <= 127
    }

    public func openOrDownloadTailscale() {
        if FileManager.default.fileExists(atPath: "/Applications/Tailscale.app") {
            launchOrFocusApplication(pathOrName: "/Applications/Tailscale.app")
        } else if let url = URL(string: "https://tailscale.com/download/mac") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - v7 Auto-Bridge qBittorrent -> Plex, Tacto Drop, Dual-Monitor Dimmer, Disks, Spotlight & Sleep Timer

    public func emitToast(_ message: String) {
        latestToast = (UUID().uuidString, message)
        DispatchQueue.main.async {
            AppStateStore.shared.lastActionLog = message
        }
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        if let firstScalar = trimmed.unicodeScalars.first, !firstScalar.isASCII {
            let firstChar = String(trimmed.prefix(1))
            let rest = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
            MacFloatingHUD.shared.show(icon: firstChar, title: rest.isEmpty ? trimmed : rest, subtitle: "Tacto")
        } else {
            MacFloatingHUD.shared.show(icon: "🎛️", title: trimmed, subtitle: "Tacto")
        }
    }

    private func evaluateTorrentCompletionBridge(items: [QBitTorrentItem], activeCount: Int, config: AppConfig) {
        if !hasSeededTorrentMap {
            for it in items { knownTorrentProgress[it.hash] = it.progressPct }
            prevActiveDownloadingCount = activeCount
            hasSeededTorrentMap = true
            return
        }

        var newlyFinishedNames: [String] = []
        for it in items {
            let prev = knownTorrentProgress[it.hash]
            if let prevPct = prev, prevPct < 100 && it.progressPct >= 100 {
                newlyFinishedNames.append(it.name)
            }
            knownTorrentProgress[it.hash] = it.progressPct
        }

        if !newlyFinishedNames.isEmpty {
            let firstTitle = newlyFinishedNames[0]
            if config.effectiveAutoScanPlex {
                emitToast("✓ Torrent 100%: \(firstTitle) → Escaneando Plex")
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 1.5) { [weak self] in
                    _ = self?.executePlexCommand(.scanAllLibraries, config: config)
                }
            } else {
                emitToast("✓ Descarga completada: \(firstTitle)")
            }
        }

        if config.effectiveSleepWhenTorrentsDone && prevActiveDownloadingCount > 0 && activeCount == 0 && !newlyFinishedNames.isEmpty {
            emitToast("💤 Todas las descargas terminadas → Apagando pantallas")
            DispatchQueue.main.async {
                AppStateStore.shared.config.effectiveSleepWhenTorrentsDone = false
            }
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 3.0) { [weak self] in
                self?.runProcessAsync("/usr/bin/pmset", ["displaysleepnow"])
            }
        }
        prevActiveDownloadingCount = activeCount
    }

    // MARK: - Dual-Monitor Cinema Blackout & Software Brightness Fader

    public func toggleSecondMonitorBlackout() {
        secondMonitorBlackoutOn.toggle()
        let isOn = secondMonitorBlackoutOn
        applyMonitorOverlaysOnMain()
        emitToast(isOn ? "🕶️ 2º Monitor oscurecido (Modo Cine)" : "☀️ 2º Monitor restaurado")
    }

    public func setSecondMonitorBlackout(_ on: Bool) {
        secondMonitorBlackoutOn = on
        applyMonitorOverlaysOnMain()
    }

    public func setMonitorSoftwareBrightness(_ percent: Int) {
        monitorBrightnessPct = max(15, min(100, percent))
        applyMonitorOverlaysOnMain()
    }

    private func applyMonitorOverlaysOnMain() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let screens = NSScreen.screens
            guard !screens.isEmpty else { return }

            var activeIDs = Set<CGDirectDisplayID>()
            for (idx, scr) in screens.enumerated() {
                guard let num = scr.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { continue }
                let did = CGDirectDisplayID(num.uint32Value)
                activeIDs.insert(did)

                let baseDimAlpha = CGFloat(100 - self.monitorBrightnessPct) / 100.0 * 0.85
                let isSecondaryTarget = (screens.count >= 2 && idx >= 1) || (screens.count == 1 && idx == 0)
                let blackoutAlpha: CGFloat = (self.secondMonitorBlackoutOn && isSecondaryTarget)
                    ? (screens.count >= 2 ? 0.985 : 0.82)
                    : 0.0
                let finalAlpha = max(baseDimAlpha, blackoutAlpha)

                if finalAlpha <= 0.01 {
                    if let win = self.monitorOverlays[did] {
                        win.orderOut(nil)
                    }
                } else {
                    let win: NSWindow
                    if let existing = self.monitorOverlays[did] {
                        win = existing
                    } else {
                        let w = NSWindow(
                            contentRect: scr.frame,
                            styleMask: [.borderless],
                            backing: .buffered,
                            defer: false
                        )
                        w.isReleasedWhenClosed = false
                        w.backgroundColor = .black
                        w.isOpaque = false
                        w.hasShadow = false
                        w.ignoresMouseEvents = true
                        w.level = .screenSaver
                        w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
                        self.monitorOverlays[did] = w
                        win = w
                    }
                    win.setFrame(scr.frame, display: true)
                    win.alphaValue = finalAlpha
                    win.orderFrontRegardless()
                }
            }

            // Cleanup disconnected displays
            for (did, win) in self.monitorOverlays where !activeIDs.contains(did) {
                win.orderOut(nil)
                self.monitorOverlays.removeValue(forKey: did)
            }
        }
    }

    // MARK: - Mounted Hard Drives & External Storage Telemetry via POSIX statfs (Accurate for ExFAT/fskit/EXT/APFS!)

    public func readMountedDisksThrottled(force: Bool = false) -> [DiskVolumeItem] {
        let now = Date().timeIntervalSince1970
        guard force || cachedDisks.isEmpty || (now - lastDisksPoll >= 10.0) else {
            return cachedDisks
        }
        lastDisksPoll = now

        var mntbuf: UnsafeMutablePointer<statfs>? = nil
        let count = Int(getmntinfo_r_np(&mntbuf, MNT_NOWAIT))
        guard count > 0, let buf = mntbuf else { return cachedDisks }
        defer { free(buf) }

        var result: [DiskVolumeItem] = []
        var seenPaths = Set<String>()

        for i in 0..<count {
            var st = buf[i]
            let path = withUnsafePointer(to: &st.f_mntonname) {
                $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) {
                    String(cString: $0)
                }
            }
            let flags = st.f_flags
            let isDontBrowse = (flags & UInt32(MNT_DONTBROWSE)) != 0

            // Only keep real user-visible disks: "/" (Macintosh HD) and visible "/Volumes/*" drives
            if path != "/" {
                if !path.hasPrefix("/Volumes/") { continue }
                if isDontBrowse { continue }
                if path == "/Volumes/Recovery" || path.hasPrefix("/Volumes/.timemachine") { continue }
            }
            if seenPaths.contains(path) { continue }
            seenPaths.insert(path)

            let bsize = UInt64(st.f_bsize)
            let totalBytes = Int64(UInt64(st.f_blocks) &* bsize)
            if totalBytes < 1_000_000_000 { continue }
            let availBytes = Int64(UInt64(st.f_bavail) &* bsize)
            let usedBytes = max(Int64(0), totalBytes - availBytes)
            let usedPct = Int(min(100, max(0, round(Double(usedBytes) / Double(max(1, totalBytes)) * 100.0))))

            let displayName: String
            if path == "/" {
                displayName = (try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeNameKey]).volumeName) ?? "Macintosh HD"
            } else {
                displayName = (path as NSString).lastPathComponent
            }

            result.append(DiskVolumeItem(
                name: displayName,
                path: path,
                freeLabel: Self.formatByteCapacity(availBytes),
                totalLabel: Self.formatByteCapacity(totalBytes),
                usedPct: usedPct,
                ejectable: path != "/"
            ))
        }

        cachedDisks = result
        return result
    }

    private static func formatByteCapacity(_ bytes: Int64) -> String {
        // Binary GiB/TiB (1024^3) matches df -h, qBittorrent, Linux EXT, and ExFAT/fskit real usable blocks!
        let gib = Double(bytes) / (1024.0 * 1024.0 * 1024.0)
        if gib >= 1024.0 {
            return String(format: "%.2f TB", gib / 1024.0)
        }
        return String(format: "%.0f GB", gib)
    }

    public func ejectDiskVolume(path: String) -> String {
        guard path != "/", path.hasPrefix("/Volumes/") else {
            return "El disco principal no se puede expulsar"
        }
        do {
            try NSWorkspace.shared.unmountAndEjectDevice(at: URL(fileURLWithPath: path))
            _ = readMountedDisksThrottled(force: true)
            let name = (path as NSString).lastPathComponent
            emitToast("⏏ Disco expulsado con seguridad: \(name)")
            return "Expulsado \(name)"
        } catch {
            emitToast("⚠️ Disco en uso: \(error.localizedDescription)")
            return "Error al expulsar: \(error.localizedDescription)"
        }
    }

    // MARK: - Tacto Drop (Phone/Tablet -> Mac .torrent / PhotoCraft / Downloads & Mac -> Phone Grab)

    public func handleUploadedFile(filename: String, data: Data, mode: String, config: AppConfig) -> String {
        recordPadInteraction()
        let rawName = (filename as NSString).lastPathComponent
        let safeName = rawName.replacingOccurrences(of: "/", with: "_").trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = safeName.isEmpty ? "Tacto-\(Int(Date().timeIntervalSince1970)).dat" : safeName

        let dropDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads/TactoDrop", isDirectory: true)
        try? FileManager.default.createDirectory(at: dropDir, withIntermediateDirectories: true)

        var targetURL = dropDir.appendingPathComponent(finalName)
        if FileManager.default.fileExists(atPath: targetURL.path) {
            let ext = targetURL.pathExtension
            let stem = targetURL.deletingPathExtension().lastPathComponent
            let stamped = ext.isEmpty ? "\(stem)-\(Int(Date().timeIntervalSince1970))" : "\(stem)-\(Int(Date().timeIntervalSince1970)).\(ext)"
            targetURL = dropDir.appendingPathComponent(stamped)
        }

        do {
            try data.write(to: targetURL, options: .atomic)
        } catch {
            return "Error guardando archivo: \(error.localizedDescription)"
        }

        let isTorrent = finalName.lowercased().hasSuffix(".torrent") || mode == "torrent"
        let isImage = ["jpg", "jpeg", "png", "webp", "heic", "tiff", "gif", "bmp", "psd"].contains(targetURL.pathExtension.lowercased())

        if isTorrent {
            uploadTorrentBinaryToQBittorrent(fileData: data, filename: finalName, savedURL: targetURL, config: config)
            emitToast("⬇️ .torrent añadido a qBittorrent: \(finalName)")
            return "Torrent enviado a qBittorrent: \(finalName)"
        }

        if mode == "photocraft" || (mode == "auto" && isImage && FileManager.default.fileExists(atPath: "/Applications/PhotoCraft.app")) {
            let pcURL = URL(fileURLWithPath: "/Applications/PhotoCraft.app")
            if FileManager.default.fileExists(atPath: pcURL.path) {
                NSWorkspace.shared.open([targetURL], withApplicationAt: pcURL, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
                emitToast("🎨 Abierto en PhotoCraft: \(finalName)")
                return "Abierto en PhotoCraft: \(finalName)"
            }
        }

        emitToast("📥 Recibido en Descargas/TactoDrop: \(finalName)")
        return "Guardado en ~/Downloads/TactoDrop/\(targetURL.lastPathComponent)"
    }

    private func uploadTorrentBinaryToQBittorrent(fileData: Data, filename: String, savedURL: URL, config: AppConfig) {
        let base = normalizedBaseURL(config.effectiveQBitURL, fallback: "http://127.0.0.1:8080")
        guard let url = URL(string: "\(base)/api/v2/torrents/add") else {
            NSWorkspace.shared.open(savedURL)
            return
        }
        let boundary = "TactoBoundary\(UUID().uuidString.replacingOccurrences(of: "-", with: ""))"
        var req = URLRequest(url: url, timeoutInterval: 8)
        req.httpMethod = "POST"
        req.setValue(base, forHTTPHeaderField: "Referer")
        req.setValue(base, forHTTPHeaderField: "Origin")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"torrents\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: application/x-bittorrent\r\n\r\n".data(using: .utf8)!)
        body.append(fileData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        req.httpBody = body

        qbitSession.dataTask(with: req) { [weak self] _, resp, err in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if err != nil || code != 200 {
                // Fallback: open .torrent directly with qBittorrent.app
                DispatchQueue.main.async {
                    if FileManager.default.fileExists(atPath: "/Applications/qbittorrent.app") {
                        NSWorkspace.shared.open([savedURL], withApplicationAt: URL(fileURLWithPath: "/Applications/qbittorrent.app"), configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
                    } else {
                        NSWorkspace.shared.open(savedURL)
                    }
                }
            } else {
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.4) {
                    self?.pollQBittorrentThrottled(config: config, force: true)
                }
            }
        }.resume()
    }

    public func selectedFinderFileForDownload() -> (url: URL, data: Data, mime: String)? {
        let script = """
        tell application "Finder"
            if (count of selection) > 0 then
                set selItem to item 1 of (get selection)
                return POSIX path of (selItem as alias)
            end if
        end tell
        return ""
        """
        let path = runProcessCapture("/usr/bin/osascript", ["-e", script]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { return nil }
        return readDownloadableFile(atPath: path)
    }

    private func isSafeUserMediaPath(_ rawPath: String, allowApps: Bool = false) -> Bool {
        let resolved = URL(fileURLWithPath: rawPath).resolvingSymlinksInPath().path
        guard !resolved.isEmpty else { return false }

        // Block any hidden dotfiles/folders (.ssh, .config, .gnupg, .aws, .env, etc.) and system/Library folders
        let components = resolved.split(separator: "/")
        for comp in components where comp.hasPrefix(".") {
            return false
        }
        let home = FileManager.default.homeDirectoryForCurrentUser.resolvingSymlinksInPath().path
        let forbiddenPrefixes = [
            "\(home)/Library", "/Library", "/System", "/private", "/etc", "/var", "/usr", "/bin", "/sbin", "/dev"
        ]
        for prefix in forbiddenPrefixes where resolved.hasPrefix(prefix) {
            return false
        }
        if !allowApps && resolved.lowercased().hasSuffix(".app") {
            return false
        }

        spotlightPathsLock.lock()
        let wasInSpotlight = approvedSpotlightPaths.contains(resolved) || approvedSpotlightPaths.contains(rawPath)
        spotlightPathsLock.unlock()
        if wasInSpotlight { return true }

        let allowedRoots = [
            "\(home)/Downloads/", "\(home)/Desktop/", "\(home)/Pictures/",
            "\(home)/Movies/", "\(home)/Music/", "\(home)/Documents/", "/Volumes/"
        ]
        if allowApps && resolved.hasPrefix("/Applications/") { return true }
        return allowedRoots.contains(where: { resolved.hasPrefix($0) })
    }

    public func readDownloadableFile(atPath path: String, requireSafePath: Bool = false) -> (url: URL, data: Data, mime: String)? {
        if requireSafePath && !isSafeUserMediaPath(path, allowApps: false) {
            return nil
        }
        let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), !isDir.boolValue else {
            return nil
        }
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let sz = (attrs[.size] as? NSNumber)?.int64Value,
              sz > 0 && sz <= 160_000_000,
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        let ext = url.pathExtension.lowercased()
        let mime: String
        switch ext {
        case "jpg", "jpeg": mime = "image/jpeg"
        case "png": mime = "image/png"
        case "pdf": mime = "application/pdf"
        case "mp4", "m4v": mime = "video/mp4"
        case "zip": mime = "application/zip"
        case "torrent": mime = "application/x-bittorrent"
        default: mime = "application/octet-stream"
        }
        return (url, data, mime)
    }

    // MARK: - Remote Mac Spotlight Search (/usr/bin/mdfind)

    public func searchSpotlightFiles(query: String) -> [[String: Any]] {
        let clean = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count >= 2 else { return [] }
        let out = runProcessCapture("/usr/bin/mdfind", ["-name", clean])
        var results: [[String: Any]] = []
        var newlyApproved: [String] = []
        let fm = FileManager.default

        for line in out.components(separatedBy: .newlines) {
            let p = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if p.isEmpty || p.contains("/Library/") || p.contains("/.Trash/") || p.hasPrefix("/System/Library/") || p.contains("/node_modules/") || p.contains("/.") {
                continue
            }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: p, isDirectory: &isDir) else { continue }
            let url = URL(fileURLWithPath: p)
            let ext = url.pathExtension.lowercased()
            let isApp = ext == "app"
            let sizeBytes = ((try? fm.attributesOfItem(atPath: p))?[.size] as? NSNumber)?.int64Value ?? 0

            let kind: String
            if isApp { kind = "APP" }
            else if isDir.boolValue { kind = "DIR" }
            else if ["mkv", "mp4", "avi", "mov", "m4v", "webm"].contains(ext) { kind = "CINE" }
            else if ["jpg", "jpeg", "png", "webp", "heic", "psd", "tiff"].contains(ext) { kind = "FOTO" }
            else { kind = "FILE" }

            let sizeLabel: String
            if isDir.boolValue && !isApp {
                sizeLabel = "Carpeta"
            } else if sizeBytes >= 1_000_000_000 {
                sizeLabel = String(format: "%.2f GB", Double(sizeBytes) / 1_000_000_000.0)
            } else if sizeBytes >= 1_000_000 {
                sizeLabel = String(format: "%.1f MB", Double(sizeBytes) / 1_000_000.0)
            } else {
                sizeLabel = String(format: "%.0f KB", max(1.0, Double(sizeBytes) / 1_000.0))
            }

            let canDownload = !isDir.boolValue && !isApp && sizeBytes > 0 && sizeBytes <= 160_000_000
            newlyApproved.append(url.resolvingSymlinksInPath().path)
            results.append([
                "name": url.lastPathComponent,
                "path": p,
                "parent": url.deletingLastPathComponent().lastPathComponent,
                "kind": kind,
                "size": sizeLabel,
                "canDownload": canDownload
            ])
            if results.count >= 18 { break }
        }
        spotlightPathsLock.lock()
        for ap in newlyApproved { approvedSpotlightPaths.insert(ap) }
        if approvedSpotlightPaths.count > 400 { approvedSpotlightPaths.removeAll() }
        spotlightPathsLock.unlock()
        return results
    }

    public func openRemoteFileOnMac(path: String, inPhotoCraft: Bool = false) -> String {
        guard isSafeUserMediaPath(path, allowApps: true) else {
            return "Ruta bloqueada por política de seguridad"
        }
        let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        guard FileManager.default.fileExists(atPath: url.path) else { return "Archivo no encontrado" }
        if inPhotoCraft && FileManager.default.fileExists(atPath: "/Applications/PhotoCraft.app") {
            NSWorkspace.shared.open([url], withApplicationAt: URL(fileURLWithPath: "/Applications/PhotoCraft.app"), configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
            return "Abierto en PhotoCraft: \(url.lastPathComponent)"
        }
        NSWorkspace.shared.open(url)
        return "Abierto en Mac: \(url.lastPathComponent)"
    }

    // MARK: - Cinema Sleep Timer (Smooth Volume Fade -> Pause -> Sleep Displays)

    public func cycleCinemaSleepTimer() -> Int {
        let curMin = Int(ceil(sleepTimerSecRemaining / 60.0))
        let nextMin: Int
        if curMin <= 0 { nextMin = 30 }
        else if curMin <= 30 { nextMin = 60 }
        else if curMin <= 60 { nextMin = 90 }
        else { nextMin = 0 }
        setCinemaSleepTimer(minutes: nextMin)
        return nextMin
    }

    public func setCinemaSleepTimer(minutes: Int) {
        if minutes <= 0 {
            sleepTimerSecRemaining = 0
            if let saved = preSleepFadeVolume {
                setOutputVolume(saved)
                preSleepFadeVolume = nil
            }
            emitToast("😴 Temporizador de Cine cancelado")
        } else {
            sleepTimerSecRemaining = Double(minutes * 60)
            preSleepFadeVolume = nil
            emitToast("😴 Temporizador de Cine: \(minutes) min")
        }
    }

    public func advanceSleepTimer(bySeconds dt: Double) {
        guard sleepTimerSecRemaining > 0 else { return }
        sleepTimerSecRemaining = max(0, sleepTimerSecRemaining - dt)

        // Smoothly fade down Mac audio during the final 22 seconds
        if sleepTimerSecRemaining > 0 && sleepTimerSecRemaining <= 22.0 {
            if preSleepFadeVolume == nil {
                preSleepFadeVolume = getOutputVolumeState().volume
            }
            if let startVol = preSleepFadeVolume, startVol > 6 {
                let ratio = sleepTimerSecRemaining / 22.0
                let scaled = max(4, Int(round(Double(startVol) * ratio)))
                setOutputVolume(scaled)
            }
        }

        if sleepTimerSecRemaining == 0 {
            // Pause active media / Plex & sleep monitors!
            postAuxMediaKey(16) // Play/Pause hardware media key
            if let saved = preSleepFadeVolume {
                setOutputVolume(max(15, saved / 2))
                preSleepFadeVolume = nil
            }
            emitToast("😴 Sleep Timer finalizado → Pausado y pantallas apagadas")
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.runProcessAsync("/usr/bin/pmset", ["displaysleepnow"])
            }
        }
    }

    // MARK: - In-Process Compiled NSAppleScript & Subprocess Helpers

    /// Runs pre-compiled AppleScript directly inside Tacto's process on `appleScriptQueue` (zero /usr/bin/osascript fork/exec!).
    private func evalCompiledAppleScriptOnQueue(key: String, source: String) -> String {
        let script: NSAppleScript
        if let existing = compiledAppleScripts[key] {
            script = existing
        } else if let created = NSAppleScript(source: source) {
            created.compileAndReturnError(nil)
            if compiledAppleScripts.count > 48 {
                compiledAppleScripts.removeAll(keepingCapacity: true)
            }
            compiledAppleScripts[key] = created
            script = created
        } else {
            return ""
        }
        var errDict: NSDictionary? = nil
        let desc = script.executeAndReturnError(&errDict)
        if errDict != nil { return "" }
        return (desc.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func runAppleScriptAsync(_ source: String) {
        appleScriptQueue.async { [weak self] in
            guard let self = self else { return }
            _ = self.evalCompiledAppleScriptOnQueue(key: source, source: source)
        }
    }

    private func runProcessAsync(_ launchPath: String, _ args: [String]) {
        DispatchQueue.global(qos: .userInitiated).async {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: launchPath)
            proc.arguments = args
            proc.standardOutput = Pipe()
            proc.standardError = Pipe()
            try? proc.run()
        }
    }

    private func runProcessCapture(_ launchPath: String, _ args: [String]) -> String {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: launchPath)
        proc.arguments = args
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            return ""
        }
    }

    // MARK: - Virtual KeyCode Lookup Table (ANSI / ISO macOS)

    public static let keyCodeMap: [String: CGKeyCode] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9,
        "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
        "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "=": 24, "9": 25, "7": 26,
        "-": 27, "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34, "p": 35,
        "return": 36, "enter": 36, "l": 37, "j": 38, "'": 39, "k": 40, ";": 41, "\\": 42,
        ",": 43, "/": 44, "n": 45, "m": 46, ".": 47, "tab": 48, "space": 49, "`": 50,
        "delete": 51, "backspace": 51, "esc": 53, "escape": 53,
        "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97,
        "f7": 98, "f8": 100, "f9": 101, "f10": 109, "f11": 103, "f12": 111,
        "f13": 105, "f14": 107, "f15": 113, "f16": 106, "f17": 64, "f18": 79, "f19": 80, "f20": 90,
        "forwarddelete": 117, "home": 115, "end": 119, "pageup": 116, "pagedown": 121,
        "left": 123, "arrowleft": 123, "right": 124, "arrowright": 124,
        "down": 125, "arrowdown": 125, "up": 126, "arrowup": 126,
        "kp0": 82, "kp1": 83, "kp2": 84, "kp3": 85, "kp4": 86,
        "kp5": 87, "kp6": 88, "kp7": 89, "kp8": 91, "kp9": 92,
        "kp.": 65, "kp*": 67, "kp+": 69, "kpclear": 71, "kp/": 75, "kpenter": 76, "kp-": 78, "kp=": 81
    ]
}
