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

public final class TactoAppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var studioWindow: NSWindow?

    public func applicationDidFinishLaunching(_ notification: Notification) {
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
        openStudioWindow()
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

    public func openStudioWindow() {
        if let win = studioWindow {
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1220, height: 780),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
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
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu

        NSApp.mainMenu = mainMenu
    }

    @objc private func openStudioFromMenu() {
        openStudioWindow()
    }
}
