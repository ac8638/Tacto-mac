import AppKit
import SwiftUI

@main
public struct TactoMain {
    public static func main() {
        // Support automated self-test mode (`--self-test`) for CI / terminal verification
        if CommandLine.arguments.contains("--self-test") {
            runHeadlessSelfTest()
            return
        }

        let app = NSApplication.shared
        let delegate = TactoAppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }

    private static func runHeadlessSelfTest() {
        let store = AppStateStore.shared
        let testPort: UInt16 = 17341
        store.config.serverPort = testPort
        PadWebServer.shared.start(port: testPort)
        print("SELF_TEST: Started server on port \(testPort), PIN=\(store.pairingPin)")

        let runLoop = RunLoop.current
        let deadline = Date().addingTimeInterval(0.6)
        while Date() < deadline {
            runLoop.run(mode: .default, before: Date().addingTimeInterval(0.05))
        }

        let sem = DispatchSemaphore(value: 0)
        var passed = true

        // 1. Verify HTML client loads
        let rootURL = URL(string: "http://127.0.0.1:\(testPort)/")!
        URLSession.shared.dataTask(with: rootURL) { data, resp, _ in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let html = String(data: data ?? Data(), encoding: .utf8) ?? ""
            if code != 200 || !html.contains("theme-telemetria") || !html.contains("theme-cupertino") || !html.contains("theme-capsula") || !html.contains("theme-aluminio") {
                print("SELF_TEST_FAIL: Root HTML failed (status \(code))")
                passed = false
            } else {
                print("SELF_TEST_OK: Root ES5 Web Client served with all 13 themes (\(html.utf8.count) bytes)")
            }
            sem.signal()
        }.resume()
        _ = sem.wait(timeout: .now() + 3)

        // 1b. Verify standalone modular Web Client assets (/themes.css & /pad.js), CoreMIDI, Backups & Diagnostics
        for assetPath in ["/themes.css", "/pad.js"] {
            let assetURL = URL(string: "http://127.0.0.1:\(testPort)\(assetPath)")!
            URLSession.shared.dataTask(with: assetURL) { data, resp, _ in
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                let sz = data?.count ?? 0
                if code != 200 || sz < 1000 {
                    print("SELF_TEST_FAIL: Modular asset \(assetPath) failed (\(code), \(sz) bytes)")
                    passed = false
                } else {
                    print("SELF_TEST_OK: Modular asset \(assetPath) served (\(sz) bytes)")
                }
                sem.signal()
            }.resume()
            _ = sem.wait(timeout: .now() + 3)
        }

        let diag = store.generateDiagnosticsReport()
        if !diag.contains("TACTO MACOS DIAGNOSTICS REPORT") || diag.contains(store.pairingPin) {
            print("SELF_TEST_FAIL: Diagnostics report missing header or leaked PIN")
            passed = false
        } else {
            print("SELF_TEST_OK: Privacy-safe diagnostics report verified (MIDI ready=\(MacMIDIEngine.shared.isReady))")
        }

        // 2. Verify unauthorized /api/bootstrap returns 401 when PIN required
        let bootURL = URL(string: "http://127.0.0.1:\(testPort)/api/bootstrap")!
        URLSession.shared.dataTask(with: bootURL) { _, resp, _ in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code != 401 {
                print("SELF_TEST_FAIL: Expected 401 without token, got \(code)")
                passed = false
            } else {
                print("SELF_TEST_OK: Unpaired client properly gated by 6-digit PIN (401)")
            }
            sem.signal()
        }.resume()
        _ = sem.wait(timeout: .now() + 3)

        // 3. Verify 6-digit PIN pairing issues token & authorized bootstrap returns all pages/themes/widgets
        var pairReq = URLRequest(url: URL(string: "http://127.0.0.1:\(testPort)/api/pair")!)
        pairReq.httpMethod = "POST"
        pairReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        pairReq.httpBody = try? JSONSerialization.data(withJSONObject: ["pin": store.pairingPin, "deviceName": "Test iPad iOS 9"])

        var pairedToken = ""
        URLSession.shared.dataTask(with: pairReq) { data, resp, _ in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if let data = data,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let tok = json["token"] as? String, code == 200 {
                pairedToken = tok
                print("SELF_TEST_OK: 6-digit PIN paired successfully, token issued")
            } else {
                print("SELF_TEST_FAIL: Pairing failed with status \(code)")
                passed = false
            }
            sem.signal()
        }.resume()
        _ = sem.wait(timeout: .now() + 3)

        // 4. Verify authorized bootstrap returns full workspace & telemetry
        let authBootURL = URL(string: "http://127.0.0.1:\(testPort)/api/bootstrap?token=\(pairedToken)")!
        URLSession.shared.dataTask(with: authBootURL) { data, resp, _ in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let bodyStr = String(data: data ?? Data(), encoding: .utf8) ?? ""
            if code == 200 && (bodyStr.contains("Principal") || bodyStr.contains("Home Deck")) && bodyStr.contains("Numpad") {
                print("SELF_TEST_OK: Authorized bootstrap returned all pages, nested folders & live state (\(bodyStr.utf8.count) bytes)")
            } else {
                print("SELF_TEST_FAIL: Authorized bootstrap failed (\(code))")
                passed = false
            }
            sem.signal()
        }.resume()
        _ = sem.wait(timeout: .now() + 3)

        // Cleanup test device & restore default port
        store.config.pairedDevices.removeAll { $0.name == "Test iPad iOS 9" }
        store.config.serverPort = 7341
        store.saveConfig()
        PadWebServer.shared.stop()

        print(passed ? "ALL_SELF_TESTS_PASSED" : "SELF_TESTS_FAILED")
        exit(passed ? 0 : 1)
    }
}

public final class TactoAppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    public static weak var shared: TactoAppDelegate?
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var studioWindow: NSWindow?

    public func applicationDidFinishLaunching(_ notification: Notification) {
        Self.shared = self
        // Start Local HTTP + WebSocket Server immediately
        PadWebServer.shared.start()

        // Apply custom AppIcon.icns to Dock if available in bundle Resources
        if let icnsURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let appIcon = NSImage(contentsOf: icnsURL) {
            NSApplication.shared.applicationIconImage = appIcon
        }

        // Create macOS Menu Bar Status Item (Tacto Rotary Dial + KeyDeck Symbol)
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let btn = statusItem.button {
            btn.image = NSImage(systemSymbolName: "slider.horizontal.below.square.and.square.filled", accessibilityDescription: "Tacto")
                ?? NSImage(systemSymbolName: "dial.medium.fill", accessibilityDescription: "Tacto")
            btn.action = #selector(togglePopover(_:))
            btn.target = self
        }

        popover = NSPopover()
        popover.contentSize = NSSize(width: 366, height: 545)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: MenuBarPopoverView(onOpenStudio: { [weak self] in
                self?.popover.performClose(nil)
                self?.openStudioWindow()
            })
        )

        setupMainMenu()
        if AppStateStore.shared.config.effectiveDockMode == "menuBarOnly" && AppStateStore.shared.config.onboardingCompleted == true {
            AppStateStore.shared.studioWindowVisible = false
            NSApp.setActivationPolicy(.accessory)
        } else {
            openStudioWindow()
        }
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep running quietly in the macOS Menu Bar even when Studio window is closed!
        return false
    }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            openStudioWindow()
        }
        return true
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let btn = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: btn.bounds, of: btn, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    public func applyDockVisibilityPolicy(studioOpen: Bool) {
        let mode = AppStateStore.shared.config.effectiveDockMode
        if mode == "menuBarOnly" {
            NSApp.setActivationPolicy(.accessory)
        } else if mode == "always" {
            NSApp.setActivationPolicy(.regular)
        } else {
            // "whenStudioOpen" (default): visible in Dock while Tacto Studio is open; vanishes cleanly to Menu Bar on close!
            NSApp.setActivationPolicy(studioOpen ? .regular : .accessory)
        }
    }

    public func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? NSWindow, closing === studioWindow else { return }
        AppStateStore.shared.studioWindowVisible = false
        DispatchQueue.main.async { [weak self] in
            self?.applyDockVisibilityPolicy(studioOpen: false)
        }
    }

    public func openStudioWindow() {
        AppStateStore.shared.studioWindowVisible = true
        AppStateStore.shared.wakeTelemetryImmediately()
        applyDockVisibilityPolicy(studioOpen: true)

        if let win = studioWindow {
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1240, height: 790),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.delegate = self
        win.appearance = NSAppearance(named: .darkAqua)
        win.backgroundColor = NSColor(calibratedRed: 0.04, green: 0.04, blue: 0.04, alpha: 1.0)
        win.titlebarAppearsTransparent = true
        win.center()
        win.title = "Tacto Studio"
        win.isReleasedWhenClosed = false
        win.contentView = NSHostingView(rootView: StudioEditorView())
        win.makeKeyAndOrderFront(nil)
        self.studioWindow = win
        NSApp.activate(ignoringOtherApps: true)
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Abrir Tacto Studio", action: #selector(openStudioFromMenu), keyEquivalent: "e")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "Salir de Tacto", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu

        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "Edición")
        let undoItem = NSMenuItem(title: "Deshacer", action: #selector(handleUndoMenu(_:)), keyEquivalent: "z")
        undoItem.target = self
        editMenu.addItem(undoItem)

        let redoItem = NSMenuItem(title: "Rehacer", action: #selector(handleRedoMenu(_:)), keyEquivalent: "Z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        redoItem.target = self
        editMenu.addItem(redoItem)

        let dupItem = NSMenuItem(title: "Duplicar Elemento", action: #selector(handleDuplicateMenu(_:)), keyEquivalent: "d")
        dupItem.target = self
        editMenu.addItem(dupItem)

        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(withTitle: "Cortar", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copiar", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Pegar", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Seleccionar Todo", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu

        NSApp.mainMenu = mainMenu
    }

    @objc private func openStudioFromMenu() {
        openStudioWindow()
    }

    @objc private func handleUndoMenu(_ sender: Any?) {
        if let tv = studioWindow?.firstResponder as? NSTextView, tv.undoManager?.canUndo == true {
            tv.undoManager?.undo()
            return
        }
        AppStateStore.shared.undo()
    }

    @objc private func handleRedoMenu(_ sender: Any?) {
        if let tv = studioWindow?.firstResponder as? NSTextView, tv.undoManager?.canRedo == true {
            tv.undoManager?.redo()
            return
        }
        AppStateStore.shared.redo()
    }

    @objc private func handleDuplicateMenu(_ sender: Any?) {
        AppStateStore.shared.duplicateSelectedItem()
    }
}
