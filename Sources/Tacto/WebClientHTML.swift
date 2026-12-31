import Foundation

// MARK: - Zero-IO Cached Modular Web Client Loader (Resources/web/index.html, themes.css, pad.js)

public enum WebClientHTML {
    private static func locateWebDirectory() -> URL? {
        if let bundleWeb = Bundle.main.resourceURL?.appendingPathComponent("web", isDirectory: true),
           FileManager.default.fileExists(atPath: bundleWeb.appendingPathComponent("index.html").path) {
            return bundleWeb
        }
        let candidates = [
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources/web", isDirectory: true),
            URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources/web", isDirectory: true),
            URL(fileURLWithPath: "/Applications/Tacto.app/Contents/Resources/web", isDirectory: true)
        ]
        for dir in candidates {
            if FileManager.default.fileExists(atPath: dir.appendingPathComponent("index.html").path) {
                return dir
            }
        }
        return nil
    }

    private static func readWebAssetOnce(_ filename: String) -> String {
        guard let dir = locateWebDirectory() else { return "" }
        let fileURL = dir.appendingPathComponent(filename)
        return (try? String(contentsOf: fileURL, encoding: .utf8)) ?? ""
    }

    public static let themesCSS: String = readWebAssetOnce("themes.css")
    public static let padJS: String = readWebAssetOnce("pad.js")
    public static let modularIndexHTML: String = readWebAssetOnce("index.html")

    public static let indexHTML: String = {
        guard !modularIndexHTML.isEmpty else {
            return "<!DOCTYPE html><html><body>Tacto Web Assets not found in Resources/web</body></html>"
        }
        return modularIndexHTML
            .replacingOccurrences(of: "<link rel=\"stylesheet\" href=\"/themes.css\">", with: "<style>\n\(themesCSS)\n</style>")
            .replacingOccurrences(of: "<script src=\"/pad.js\"></script>", with: "<script>\n\(padJS)\n</script>")
    }()

    // Pre-encoded UTF-8 Data slices for zero-allocation HTTP responses
    public static let themesCSSData: Data = Data(themesCSS.utf8)
    public static let padJSData: Data = Data(padJS.utf8)
    public static let modularIndexHTMLData: Data = Data(modularIndexHTML.utf8)
    public static let indexHTMLData: Data = Data(indexHTML.utf8)
}
