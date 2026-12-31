import Foundation
import AppKit
import Combine

// MARK: - Native GitHub Releases & Main-Branch Auto-Updater (ac8638/Tacto-mac)

public final class GitHubUpdater: ObservableObject {
    public static let shared = GitHubUpdater()

    public static let repoOwner = "ac8638"
    public static let repoName = "Tacto-mac"
    public static var repoWebURL: String { "https://github.com/\(repoOwner)/\(repoName)" }

    @Published public var currentVersion: String
    @Published public var latestVersion: String = ""
    @Published public var releaseNotes: String = ""
    @Published public var releasePageURL: String = ""
    @Published public var assetDownloadURL: String = ""
    @Published public var updateAvailable: Bool = false
    @Published public var isChecking: Bool = false
    @Published public var isInstalling: Bool = false
    @Published public var statusMessage: String = "Listo para comprobar actualizaciones en GitHub"

    private var periodicTimer: Timer?

    private init() {
        let infoVer = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
        self.currentVersion = (infoVer?.isEmpty == false) ? infoVer! : "1.3.0"
        self.releasePageURL = Self.repoWebURL
    }

    public func startAutoCheckScheduler() {
        // Quiet initial check 4.5s after launch (skip during --self-test)
        guard !CommandLine.arguments.contains("--self-test") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) { [weak self] in
            self?.checkForUpdates(manual: false)
        }
        periodicTimer?.invalidate()
        periodicTimer = Timer.scheduledTimer(withTimeInterval: 6 * 3600, repeats: true) { [weak self] _ in
            self?.checkForUpdates(manual: false)
        }
    }

    public func openGitHubRepository() {
        let target = releasePageURL.isEmpty ? Self.repoWebURL : releasePageURL
        if let url = URL(string: target) {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Check Latest Release via GitHub REST API

    public func checkForUpdates(manual: Bool = true) {
        guard !isChecking && !isInstalling else { return }
        DispatchQueue.main.async {
            self.isChecking = true
            if manual {
                self.statusMessage = "Consultando última versión en GitHub (\(Self.repoOwner)/\(Self.repoName))..."
            }
        }

        let apiStr = "https://api.github.com/repos/\(Self.repoOwner)/\(Self.repoName)/releases/latest"
        guard let url = URL(string: apiStr) else {
            DispatchQueue.main.async { self.isChecking = false }
            return
        }

        var req = URLRequest(url: url, timeoutInterval: 10)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("Tacto-macOS/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: req) { [weak self] data, resp, err in
            guard let self = self else { return }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0

            DispatchQueue.main.async {
                self.isChecking = false

                if let err = err {
                    if manual {
                        self.statusMessage = "Sin conexión con GitHub: \(err.localizedDescription)"
                    }
                    return
                }

                if code == 404 {
                    if manual {
                        self.statusMessage = "Estás en v\(self.currentVersion) (aún no hay Releases nuevas publicadas)"
                    }
                    self.updateAvailable = false
                    return
                }

                guard code == 200,
                      let data = data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    if manual {
                        self.statusMessage = "Respuesta HTTP \(code) al consultar GitHub"
                    }
                    return
                }

                let rawTag = (json["tag_name"] as? String) ?? ""
                let cleanVer = Self.cleanVersionString(rawTag)
                let htmlURL = (json["html_url"] as? String) ?? Self.repoWebURL
                let notes = ((json["body"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let zipball = (json["zipball_url"] as? String) ?? ""

                var foundAssetZip = ""
                if let assets = json["assets"] as? [[String: Any]] {
                    for asset in assets {
                        let name = ((asset["name"] as? String) ?? "").lowercased()
                        let dl = (asset["browser_download_url"] as? String) ?? ""
                        if name.hasSuffix(".zip") && !dl.isEmpty {
                            foundAssetZip = dl
                            if name.contains("tacto") { break }
                        }
                    }
                }

                self.latestVersion = cleanVer.isEmpty ? self.currentVersion : cleanVer
                self.releasePageURL = htmlURL
                self.releaseNotes = notes
                self.assetDownloadURL = foundAssetZip.isEmpty ? zipball : foundAssetZip

                if !cleanVer.isEmpty && Self.isRemoteVersionNewer(remote: cleanVer, current: self.currentVersion) {
                    self.updateAvailable = true
                    self.statusMessage = "⬆️ Nueva versión v\(cleanVer) disponible en GitHub (tienes v\(self.currentVersion))"
                    MacSystemEngine.shared.emitToast("⬆️ Nueva versión de Tacto v\(cleanVer) disponible en GitHub")
                } else {
                    self.updateAvailable = false
                    self.statusMessage = "✓ Estás al día (v\(self.currentVersion) es la última versión en GitHub)"
                }
            }
        }.resume()
    }

    // MARK: - 1-Click Download, Unpack (or Compile), Swap & Relaunch

    public func installLatestReleaseUpdate() {
        guard !isInstalling else { return }
        let dlURL = assetDownloadURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !dlURL.isEmpty, let url = URL(string: dlURL) else {
            openGitHubRepository()
            return
        }
        performDownloadAndSwap(from: url, label: latestVersion.isEmpty ? "última Release" : "v\(latestVersion)")
    }

    /// Pulls the latest `main` branch source archive directly from GitHub, compiles `build_app.sh` locally, and restarts Tacto!
    public func updateFromMainBranchSource() {
        guard !isInstalling else { return }
        guard FileManager.default.isExecutableFile(atPath: "/usr/bin/swiftc") || FileManager.default.isExecutableFile(atPath: "/usr/bin/xcrun") else {
            statusMessage = "Para compilar la rama main se requieren Command Line Tools (xcode-select --install). Usa 'Actualizar Release' para descargar el binario listo."
            return
        }
        let mainZip = "https://github.com/\(Self.repoOwner)/\(Self.repoName)/archive/refs/heads/main.zip"
        guard let url = URL(string: mainZip) else { return }
        performDownloadAndSwap(from: url, label: "rama main")
    }

    private func performDownloadAndSwap(from url: URL, label: String) {
        DispatchQueue.main.async {
            self.isInstalling = true
            self.statusMessage = "⬇️ Descargando Tacto (\(label)) desde GitHub..."
        }

        var req = URLRequest(url: url, timeoutInterval: 90)
        req.setValue("Tacto-macOS/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.downloadTask(with: req) { [weak self] tempLocalURL, resp, err in
            guard let self = self else { return }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if let err = err {
                DispatchQueue.main.async {
                    self.isInstalling = false
                    self.statusMessage = "Error al descargar actualización: \(err.localizedDescription)"
                }
                return
            }
            guard (200...299).contains(code), let tempLocalURL = tempLocalURL else {
                DispatchQueue.main.async {
                    self.isInstalling = false
                    self.statusMessage = "GitHub devolvió HTTP \(code) al descargar el paquete"
                }
                return
            }

            let workDir = URL(fileURLWithPath: NSTemporaryDirectory())
                .appendingPathComponent("tacto-update-\(UUID().uuidString)", isDirectory: true)
            let zipPath = workDir.appendingPathComponent("update.zip")
            let unpackDir = workDir.appendingPathComponent("unpacked", isDirectory: true)

            do {
                try FileManager.default.createDirectory(at: unpackDir, withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: tempLocalURL, to: zipPath)
            } catch {
                DispatchQueue.main.async {
                    self.isInstalling = false
                    self.statusMessage = "No se pudo preparar carpeta temporal: \(error.localizedDescription)"
                }
                return
            }

            DispatchQueue.main.async {
                self.statusMessage = "📦 Descomprimiendo paquete de actualización..."
            }

            // Unpack archive using macOS native ditto
            let dittoOk = Self.runSyncProcess("/usr/bin/ditto", ["-x", "-k", zipPath.path, unpackDir.path])
            guard dittoOk else {
                DispatchQueue.main.async {
                    self.isInstalling = false
                    self.statusMessage = "Error descomprimiendo archivo ZIP descargado"
                }
                return
            }

            // Locate either prebuilt Tacto.app OR source repository with build_app.sh
            var candidateAppURL = Self.findBundle(named: "Tacto.app", inside: unpackDir)

            if candidateAppURL == nil, let buildScript = Self.findFile(named: "build_app.sh", inside: unpackDir) {
                DispatchQueue.main.async {
                    self.statusMessage = "⚙️ Compilando última versión de GitHub en modo Release (arm64)..."
                }
                let repoDir = buildScript.deletingLastPathComponent()
                let builtOk = Self.runSyncProcess("/bin/zsh", [buildScript.path], cwd: repoDir)
                if builtOk {
                    candidateAppURL = repoDir.appendingPathComponent("Tacto.app")
                }
            }

            guard let newAppURL = candidateAppURL,
                  FileManager.default.isExecutableFile(atPath: newAppURL.appendingPathComponent("Contents/MacOS/Tacto").path) else {
                DispatchQueue.main.async {
                    self.isInstalling = false
                    self.statusMessage = "El paquete no contenía un Tacto.app válido. Abriendo Release en el navegador..."
                    self.openGitHubRepository()
                }
                return
            }

            // Clear quarantine flags so Gatekeeper allows seamless relaunch
            _ = Self.runSyncProcess("/usr/bin/xattr", ["-cr", newAppURL.path])

            let currentBundlePath = Bundle.main.bundlePath
            let destAppPath: String
            if currentBundlePath.hasSuffix(".app") && FileManager.default.isWritableFile(atPath: (currentBundlePath as NSString).deletingLastPathComponent) {
                destAppPath = currentBundlePath
            } else if FileManager.default.isWritableFile(atPath: "/Applications") {
                destAppPath = "/Applications/Tacto.app"
            } else {
                // Fallback: reveal extracted app in Finder so user can drag it
                DispatchQueue.main.async {
                    self.isInstalling = false
                    self.statusMessage = "Actualización descargada. Arrastra Tacto.app a Aplicaciones."
                    NSWorkspace.shared.activateFileViewerSelecting([newAppURL])
                }
                return
            }

            DispatchQueue.main.async {
                _ = AppStateStore.shared.createTimestampedBackup(reason: "pre-update")
                self.statusMessage = "🚀 Copia de seguridad guardada. Instalando nueva versión y reiniciando..."
                self.launchDetachedSwapAndTerminate(newAppPath: newAppURL.path, destAppPath: destAppPath, cleanupDir: workDir.path)
            }
        }.resume()
    }

    private func launchDetachedSwapAndTerminate(newAppPath: String, destAppPath: String, cleanupDir: String) {
        let myPID = ProcessInfo.processInfo.processIdentifier
        let script = """
        for i in $(seq 1 40); do
            if ! kill -0 \(myPID) 2>/dev/null; then break; fi
            sleep 0.15
        done
        rm -rf "\(destAppPath).prev"
        if [ -d "\(destAppPath)" ]; then
            mv "\(destAppPath)" "\(destAppPath).prev"
        fi
        if mv "\(newAppPath)" "\(destAppPath)"; then
            rm -rf "\(destAppPath).prev"
            /usr/bin/xattr -cr "\(destAppPath)" >/dev/null 2>&1 || true
            /usr/bin/open "\(destAppPath)"
        else
            if [ -d "\(destAppPath).prev" ]; then
                mv "\(destAppPath).prev" "\(destAppPath)"
            fi
        fi
        rm -rf "\(cleanupDir)"
        """

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/zsh")
        proc.arguments = ["-c", script]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try? proc.run()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            NSApplication.shared.terminate(nil)
        }
    }

    // MARK: - Helpers

    public static func cleanVersionString(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasPrefix("v") || s.hasPrefix("V") {
            s.removeFirst()
        }
        if let dash = s.firstIndex(of: "-") {
            s = String(s[..<dash])
        }
        return s
    }

    public static func isRemoteVersionNewer(remote: String, current: String) -> Bool {
        let rParts = cleanVersionString(remote).split(separator: ".").map { Int($0) ?? 0 }
        let cParts = cleanVersionString(current).split(separator: ".").map { Int($0) ?? 0 }
        let maxCount = max(rParts.count, cParts.count)
        for i in 0..<maxCount {
            let rv = i < rParts.count ? rParts[i] : 0
            let cv = i < cParts.count ? cParts[i] : 0
            if rv > cv { return true }
            if rv < cv { return false }
        }
        return false
    }

    private static func findBundle(named targetName: String, inside root: URL) -> URL? {
        guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey]) else {
            return nil
        }
        for case let url as URL in enumerator {
            if url.lastPathComponent == targetName {
                return url
            }
        }
        return nil
    }

    private static func findFile(named targetName: String, inside root: URL) -> URL? {
        guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else {
            return nil
        }
        for case let url as URL in enumerator {
            if url.lastPathComponent == targetName {
                return url
            }
        }
        return nil
    }

    private static func runSyncProcess(_ launchPath: String, _ args: [String], cwd: URL? = nil) -> Bool {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: launchPath)
        proc.arguments = args
        if let cwd = cwd { proc.currentDirectoryURL = cwd }
        proc.standardOutput = Pipe()
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
            return proc.terminationStatus == 0
        } catch {
            return false
        }
    }
}
