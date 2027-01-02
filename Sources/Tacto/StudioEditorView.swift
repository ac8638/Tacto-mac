import SwiftUI
import AppKit
import UniformTypeIdentifiers

public enum StudioTab: String, CaseIterable, Identifiable {
    case editor = "01 · EDITOR DE PANEL"
    case themes = "02 · TEMAS (13 + A MEDIDA)"
    case libraries = "03 · PLANTILLAS"
    case settings = "04 · CONEXIÓN Y AJUSTES"

    public var id: String { rawValue }

    public func localizedTitle(for lang: AppLanguage) -> String {
        switch self {
        case .editor:
            return TactoL10n.tr(lang, es: "01 · EDITOR DE PANEL", en: "01 · DECK EDITOR", fr: "01 · ÉDITEUR", de: "01 · DECK-EDITOR", pt: "01 · EDITOR DE PAINEL")
        case .themes:
            return TactoL10n.tr(lang, es: "02 · TEMAS (13 + A MEDIDA)", en: "02 · THEMES (13 + CUSTOM)", fr: "02 · THÈMES (13 + PERSO)", de: "02 · THEMEN (13 + EIGENES)", pt: "02 · TEMAS (13 + PRÓPRIO)")
        case .libraries:
            let n = LibrariesAndDefaults.allLibraries.count
            return TactoL10n.tr(lang, es: "03 · PLANTILLAS (\(n))", en: "03 · TEMPLATES (\(n))", fr: "03 · MODÈLES (\(n))", de: "03 · VORLAGEN (\(n))", pt: "03 · MODELOS (\(n))")
        case .settings:
            return TactoL10n.tr(lang, es: "04 · CONEXIÓN Y AJUSTES", en: "04 · CONNECT & SETTINGS", fr: "04 · CONNEXION & RÉGLAGES", de: "04 · VERBINDUNG & OPTIONEN", pt: "04 · CONEXÃO E AJUSTES")
        }
    }
}

public final class StudioUIState: ObservableObject {
    @Published public var activeTab: StudioTab = .editor
    @Published public var installedApps: [(name: String, path: String)] = []
    @Published public var macShortcuts: [String] = []
    @Published public var audioDevices: [String] = []
    @Published public var draggedItemId: UUID? = nil
    @Published public var iconSearchQuery: String = ""
    @Published public var citySearchDraft: String = ""
    @Published public var citySearchStatus: String = ""
    @Published public var showOnboardingWizard: Bool = false
    @Published public var onboardingStep: Int = 1
    @Published public var showURLImportBar: Bool = false
    @Published public var importURLDraft: String = ""
    @Published public var importURLStatus: String = ""
    @Published public var isFetchingProfileURL: Bool = false
    @Published public var pendingImportPreview: ProfileImportPreview? = nil
    @Published public var pagesSidebarWidth: CGFloat = 264
    @Published public var pagesSidebarDragStartWidth: CGFloat? = nil
    @Published public var obsTestInFlight: Bool = false
    @Published public var obsTestOK: Bool? = nil
    @Published public var obsTestMessage: String = ""
    @Published public var haTestInFlight: Bool = false
    @Published public var haTestOK: Bool? = nil
    @Published public var haTestMessage: String = ""
    @Published public var qbitTestInFlight: Bool = false
    @Published public var qbitTestOK: Bool? = nil
    @Published public var qbitTestMessage: String = ""
    @Published public var plexTestInFlight: Bool = false
    @Published public var plexTestOK: Bool? = nil
    @Published public var plexTestMessage: String = ""
    public init() {}
}

public struct StudioEditorView: View {
    @ObservedObject var store = AppStateStore.shared
    @ObservedObject var updater = GitHubUpdater.shared
    @StateObject private var ui = StudioUIState()

    // Tacto Studio Industrial Palette
    private let voidBg = Color(hex: "#0A0A0A")
    private let carbonBg = Color(hex: "#111110")
    private let graphiteBg = Color(hex: "#181816")
    private let lineCol = Color(hex: "#282826")
    private let boneCol = Color(hex: "#EDEBE4")
    private let ashCol = Color(hex: "#8C8A84")
    private let smokeCol = Color(hex: "#5A5955")
    private let signalCol = Color(hex: "#FF3B1F")

    public init() {}

    public var body: some View {
        ZStack {
            voidBg.ignoresSafeArea()
            DotMatrixBackdrop()
                .opacity(0.65)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topNavigationHeader
                Rectangle().fill(lineCol).frame(height: 1)

                switch ui.activeTab {
                case .editor:
                    visualEditorWorkspace
                case .themes:
                    illustratedThemesGalleryTab
                case .libraries:
                    visualLibrariesGalleryTab
                case .settings:
                    visualPairingAndSettingsTab
                }
            }

            if ui.showOnboardingWizard {
                onboardingWizardOverlay
            }

            if let preview = ui.pendingImportPreview {
                profileImportPreviewOverlay(preview: preview)
            }
        }
        .frame(minWidth: 1120, minHeight: 720)
        .preferredColorScheme(.dark)
        .onAppear {
            refreshSystemLists()
            if !CommandLine.arguments.contains("--self-test")
                && store.config.onboardingCompleted != true
                && store.config.pairedDevices.isEmpty {
                ui.onboardingStep = 1
                ui.showOnboardingWizard = true
            }
        }
    }

    private func refreshSystemLists() {
        DispatchQueue.global(qos: .userInitiated).async {
            let apps = MacSystemEngine.shared.listInstalledApps()
            let shorts = MacSystemEngine.shared.listMacShortcuts()
            let devs = MacSystemEngine.shared.listOutputAudioDevices().map { $0.name }
            DispatchQueue.main.async {
                self.ui.installedApps = apps
                self.ui.macShortcuts = shorts
                self.ui.audioDevices = devs
            }
        }
    }

    // MARK: - Top Industrial Navigation Bar

    private var topNavigationHeader: some View {
        HStack(spacing: 16) {
            HStack(spacing: 10) {
                DotMatrixBrandMark()
                    .frame(width: 24, height: 24)
                Text("Tacto")
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundColor(boneCol)
                Text("STUDIO")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(Color(hex: "#2EE6D6"))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .overlay(Capsule().stroke(Color(hex: "#2EE6D6").opacity(0.55), lineWidth: 1))

                Button(action: {
                    ui.activeTab = .settings
                    updater.checkForUpdates(manual: true)
                }) {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(updater.updateAvailable ? Color(hex: "#3DDC84") : Color(hex: "#0A84FF"))
                            .frame(width: 5.5, height: 5.5)
                        Text(updater.updateAvailable ? "v\(updater.currentVersion) ↑" : "v\(updater.currentVersion)")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(updater.updateAvailable ? Color(hex: "#3DDC84") : boneCol)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(carbonBg)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(updater.updateAvailable ? Color(hex: "#3DDC84").opacity(0.7) : lineCol, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Versión instalada de Tacto · Haz clic para comprobar actualizaciones")
            }

            Spacer()

            // Pill Tab Switcher
            HStack(spacing: 6) {
                ForEach(StudioTab.allCases) { tab in
                    let isOn = ui.activeTab == tab
                    Button(action: { ui.activeTab = tab }) {
                        HStack(spacing: 6) {
                            if isOn {
                                Circle().fill(signalCol).frame(width: 6, height: 6)
                                    .shadow(color: signalCol, radius: 4)
                            }
                            Text(tab.localizedTitle(for: store.config.effectiveLanguage))
                                .font(.system(size: 10.5, weight: isOn ? .bold : .medium, design: .monospaced))
                                .tracking(0.5)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .foregroundColor(isOn ? boneCol : ashCol)
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(isOn ? graphiteBg : Color.clear)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(isOn ? lineCol : Color.clear, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(carbonBg)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(lineCol, lineWidth: 1))

            Spacer()

            // Live PIN Badge + Open Web Pad Solid Bone Button
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(store.serverRunning ? signalCol : .gray)
                        .frame(width: 6, height: 6)
                    Text("PIN \(store.pairingPin)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(boneCol)
                }
                .padding(.horizontal, 11)
                .frame(height: 34)
                .background(carbonBg)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(lineCol, lineWidth: 1))

                Button(action: {
                    let urlStr = "http://127.0.0.1:\(store.activePort)/?token=\(store.localPreviewToken)"
                    if let url = URL(string: urlStr) {
                        NSWorkspace.shared.open(url)
                    }
                }) {
                    HStack(spacing: 7) {
                        Text("Abrir Pad Web")
                        Text("→")
                    }
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(voidBg)
                    .padding(.horizontal, 16)
                    .frame(height: 34)
                    .background(boneCol)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 12)
        .background(voidBg.opacity(0.94))
    }

    // MARK: - TAB 01: Visual iPad Hardware Editor Workspace

    private var visualEditorWorkspace: some View {
        HStack(spacing: 0) {
            visualPagesSidebar
                .frame(width: ui.pagesSidebarWidth)

            // Draggable Resize Handle so user can widen [PÁGINAS] sidebar freely (220..440 pt)
            ZStack {
                Rectangle().fill(lineCol).frame(width: 1)
                RoundedRectangle(cornerRadius: 2)
                    .fill(smokeCol.opacity(0.65))
                    .frame(width: 3, height: 34)
            }
            .frame(width: 7)
            .frame(maxHeight: .infinity)
            .background(Color.white.opacity(0.001))
            .contentShape(Rectangle())
            .onHover { hovering in
                if hovering { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
            }
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { val in
                        if ui.pagesSidebarDragStartWidth == nil {
                            ui.pagesSidebarDragStartWidth = ui.pagesSidebarWidth
                        }
                        let base = ui.pagesSidebarDragStartWidth ?? ui.pagesSidebarWidth
                        ui.pagesSidebarWidth = min(440, max(220, base + val.translation.width))
                    }
                    .onEnded { _ in
                        ui.pagesSidebarDragStartWidth = nil
                    }
            )
            .help("Arrastra para ensanchar o estrechar la lista de páginas")

            centerIPadHardwareStage
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            Rectangle().fill(lineCol).frame(width: 1)
            visualRightInspector
                .frame(width: 344)
        }
    }

    // Left Sidebar with Miniature Grid Thumbnails
    private var visualPagesSidebar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("[PÁGINAS]")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundColor(ashCol)
                Spacer()
                Text("\(store.config.pages.count) SIN LÍMITE")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(signalCol)
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 7) {
                    let topPages = store.config.pages.filter { $0.parentId == nil }
                    ForEach(topPages) { page in
                        visualPageCard(page: page, indent: 0)
                        let children = store.config.pages.filter { $0.parentId == page.id }
                        ForEach(children) { child in
                            visualPageCard(page: child, indent: 16)
                            let grand = store.config.pages.filter { $0.parentId == child.id }
                            ForEach(grand) { g in
                                visualPageCard(page: g, indent: 30)
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
            }

            Rectangle().fill(lineCol).frame(height: 1)

            VStack(spacing: 7) {
                HStack(spacing: 6) {
                    industrialSmallButton(title: "+ Página", icon: "plus") {
                        let _ = store.addBlankPage(name: "Página \(store.config.pages.count + 1)", icon: "●", parentId: nil)
                    }
                    industrialSmallButton(title: "+ Carpeta", icon: "folder.badge.plus") {
                        let _ = store.addBlankPage(name: "Sub-Carpeta", icon: "📁", parentId: store.selectedPageId)
                    }
                }
                industrialSmallButton(title: "Catálogo Plantillas (\(LibrariesAndDefaults.allLibraries.count)) →", icon: "square.grid.2x2", accent: true) {
                    ui.activeTab = .libraries
                }
            }
            .padding(12)
        }
        .background(carbonBg.opacity(0.88))
    }

    private func visualPageCard(page: PadPage, indent: CGFloat) -> some View {
        let selected = store.selectedPageId == page.id
        return HStack(spacing: 9) {
            // Live Mini Grid Layout Thumbnail!
            MiniPageThumbnail(page: page, highlight: selected ? signalCol : boneCol)
                .frame(width: 38, height: 26)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    if indent > 0 {
                        Text("↳")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(signalCol)
                    }
                    Text(page.name)
                        .font(.system(size: 12.5, weight: selected ? .bold : .medium))
                        .foregroundColor(page.effectiveIsHidden ? smokeCol : boneCol)
                        .strikethrough(page.effectiveIsHidden)
                        .lineLimit(1)
                    if page.effectiveIsHidden {
                        Text("OCULTA")
                            .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                            .foregroundColor(ashCol)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .overlay(Capsule().stroke(lineCol, lineWidth: 1))
                    } else if !page.effectiveAutoSwitchAppPath.isEmpty {
                        Text("AUTO")
                            .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "#2EE6D6"))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .overlay(Capsule().stroke(Color(hex: "#2EE6D6").opacity(0.6), lineWidth: 1))
                    }
                }
                Text("\(page.columns)×\(page.rows) · \(page.items.count) teclas")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundColor(ashCol)
            }

            Spacer()

            HStack(spacing: 2) {
                Button(action: { store.movePage(id: page.id, direction: -1) }) {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundColor(ashCol)
                        .padding(3)
                }
                .buttonStyle(.plain)
                .help("Subir página")

                Button(action: { store.movePage(id: page.id, direction: 1) }) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundColor(ashCol)
                        .padding(3)
                }
                .buttonStyle(.plain)
                .help("Bajar página")

                Button(action: { store.togglePageHidden(id: page.id) }) {
                    Image(systemName: page.effectiveIsHidden ? "eye.slash" : "eye")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(page.effectiveIsHidden ? signalCol : ashCol)
                        .padding(3)
                }
                .buttonStyle(.plain)
                .help(page.effectiveIsHidden ? "Activar página en la tablet/móvil" : "Ocultar página sin borrarla")

                if store.config.pages.count > 1 {
                    Button(action: { store.deletePage(id: page.id) }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(smokeCol)
                            .padding(3)
                    }
                    .buttonStyle(.plain)
                    .help("Eliminar página")
                }
            }
        }
        .padding(8)
        .background(selected ? graphiteBg : voidBg.opacity(0.6))
        .cornerRadius(11)
        .overlay(
            RoundedRectangle(cornerRadius: 11)
                .stroke(selected ? signalCol.opacity(0.8) : lineCol, lineWidth: selected ? 1.5 : 1)
        )
        .padding(.leading, indent)
        .contentShape(Rectangle())
        .help(page.name)
        .onTapGesture {
            store.selectedPageId = page.id
            store.selectedItemId = page.items.first?.id
        }
    }

    // MARK: - Center Realistic Landscape iPad Stage

    private var centerIPadHardwareStage: some View {
        VStack(spacing: 12) {
            if let page = store.page(for: store.selectedPageId) {
                // Floating Page Dimension & Quick Preset Bar
                HStack(spacing: 8) {
                    HStack(spacing: 5) {
                        Text("PÁGINA:")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(ashCol)
                            .lineLimit(1)
                            .fixedSize()
                        TextField("Nombre", text: Binding(
                            get: { page.name },
                            set: { v in var p = page; p.name = v; store.updatePage(p) }
                        ))
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(boneCol)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(carbonBg)
                        .cornerRadius(7)
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(lineCol, lineWidth: 1))
                        .frame(width: 104)
                    }

                    // Auto-Profile App Picker per Page (Supports Single or Multi-App + 1-Click Export Single Page!)
                    if page.parentId == nil {
                        Menu {
                            Button("Sin cambio automático (Manual)") {
                                var p = page; p.effectiveAutoSwitchAppPath = ""; store.updatePage(p)
                            }
                            if !store.liveState.frontmostAppPath.isEmpty && !store.liveState.frontmostAppPath.contains("Tacto.app") {
                                Button("⚡ Vincular a última app activa (\(store.liveState.frontmostApp))") {
                                    var p = page; p.effectiveAutoSwitchAppPath = store.liveState.frontmostAppPath; store.updatePage(p)
                                }
                            }
                            Divider()
                            Menu("Sustituir por App instalada...") {
                                ForEach(ui.installedApps, id: \.path) { app in
                                    Button("Auto al enfocar \(app.name)") {
                                        var p = page; p.effectiveAutoSwitchAppPath = app.path; store.updatePage(p)
                                    }
                                }
                            }
                            if !page.effectiveAutoSwitchAppPath.isEmpty {
                                Menu("+ Añadir otra App a este mismo perfil...") {
                                    ForEach(ui.installedApps, id: \.path) { app in
                                        Button("+ \(app.name)") {
                                            var p = page
                                            let cur = p.effectiveAutoSwitchAppPath
                                            if !cur.localizedCaseInsensitiveContains(app.path) {
                                                p.effectiveAutoSwitchAppPath = cur.isEmpty ? app.path : "\(cur), \(app.path)"
                                                store.updatePage(p)
                                            }
                                        }
                                    }
                                }
                            }
                            Divider()
                            Button("📦 Exportar solo esta página (.tactoprofile.json)...") {
                                exportSinglePagePortable(page: page)
                            }
                        } label: {
                            let autoPath = page.effectiveAutoSwitchAppPath
                            let parts = autoPath.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                            let firstBase = parts.first.map { (($0 as NSString).lastPathComponent as NSString).deletingPathExtension } ?? ""
                            let autoName = autoPath.isEmpty
                                ? "Auto-App: Off"
                                : (parts.count > 1 ? "⚡ \(firstBase) +\(parts.count - 1)" : "⚡ \(firstBase)")
                            Text(autoName)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(autoPath.isEmpty ? ashCol : Color(hex: "#2EE6D6"))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(carbonBg)
                                .cornerRadius(7)
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(autoPath.isEmpty ? lineCol : Color(hex: "#2EE6D6").opacity(0.55), lineWidth: 1))
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }

                    // Quick Grid Size Presets + +/- up to 12x10
                    HStack(spacing: 4) {
                        ForEach([(4, 3), (5, 3), (6, 4), (8, 5)], id: \.0) { preset in
                            let active = page.columns == preset.0 && page.rows == preset.1
                            Button("\(preset.0)×\(preset.1)") {
                                var p = page; p.columns = preset.0; p.rows = preset.1; store.updatePage(p)
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(active ? voidBg : boneCol)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(active ? boneCol : carbonBg)
                            .cornerRadius(6)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(lineCol, lineWidth: 1))
                        }

                        HStack(spacing: 3) {
                            Button("−") { var p = page; p.columns = max(2, p.columns - 1); store.updatePage(p) }.buttonStyle(.plain)
                            Text("\(page.columns)C")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                            Button("+") { var p = page; p.columns = min(12, p.columns + 1); store.updatePage(p) }.buttonStyle(.plain)
                        }
                        .padding(.horizontal, 7).padding(.vertical, 4)
                        .background(carbonBg).cornerRadius(6)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(lineCol, lineWidth: 1))

                        HStack(spacing: 3) {
                            Button("−") { var p = page; p.rows = max(2, p.rows - 1); store.updatePage(p) }.buttonStyle(.plain)
                            Text("\(page.rows)F")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                            Button("+") { var p = page; p.rows = min(10, p.rows + 1); store.updatePage(p) }.buttonStyle(.plain)
                        }
                        .padding(.horizontal, 7).padding(.vertical, 4)
                        .background(carbonBg).cornerRadius(6)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(lineCol, lineWidth: 1))
                        .fixedSize()
                    }
                    .fixedSize()

                    // Undo (⌘Z), Redo (⇧⌘Z), Duplicate (⌘D) & Global Pinned Split-Deck Toggle
                    HStack(spacing: 5) {
                        Button(action: { store.undo() }) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(store.canUndo ? boneCol : smokeCol)
                                .frame(width: 26, height: 24)
                                .background(carbonBg)
                                .cornerRadius(6)
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(lineCol, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .disabled(!store.canUndo)
                        .help("Deshacer (⌘Z)")

                        Button(action: { store.redo() }) {
                            Image(systemName: "arrow.uturn.forward")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(store.canRedo ? boneCol : smokeCol)
                                .frame(width: 26, height: 24)
                                .background(carbonBg)
                                .cornerRadius(6)
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(lineCol, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .disabled(!store.canRedo)
                        .help("Rehacer (⇧⌘Z)")

                        Button(action: { store.duplicateSelectedItem() }) {
                            HStack(spacing: 3) {
                                Image(systemName: "plus.square.on.square")
                                    .font(.system(size: 10, weight: .bold))
                                Text("Dup")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .lineLimit(1)
                            }
                            .foregroundColor(store.selectedItemId != nil ? boneCol : smokeCol)
                            .padding(.horizontal, 7)
                            .frame(height: 24)
                            .background(carbonBg)
                            .cornerRadius(6)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(lineCol, lineWidth: 1))
                            .fixedSize()
                        }
                        .buttonStyle(.plain)
                        .disabled(store.selectedItemId == nil)
                        .help("Duplicar tecla o widget seleccionado (⌘D)")

                        Button(action: {
                            store.config.effectivePinnedColumnEnabled.toggle()
                        }) {
                            let pinOn = store.config.effectivePinnedColumnEnabled
                            HStack(spacing: 4) {
                                Image(systemName: pinOn ? "pin.fill" : "pin")
                                    .font(.system(size: 9.5, weight: .bold))
                                Text("Fija")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .lineLimit(1)
                            }
                            .foregroundColor(pinOn ? voidBg : boneCol)
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                            .background(pinOn ? Color(hex: "#2EE6D6") : carbonBg)
                            .cornerRadius(6)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(pinOn ? Color(hex: "#2EE6D6") : lineCol, lineWidth: 1))
                            .fixedSize()
                        }
                        .buttonStyle(.plain)
                        .help("Columna Fija Global (Split Deck): mantiene Micro, Salida Audio y Play fijos a la izquierda aunque cambies de página")
                    }
                    .fixedSize()

                    Spacer()

                    Text(store.lastActionLog)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(ashCol)
                        .lineLimit(1)
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)

                // Realistic Landscape iPad Mini Hardware Frame
                GeometryReader { geo in
                    let effectiveTheme = page.themeOverride ?? store.config.activeTheme
                    let padAspect: CGFloat = 1.38
                    let maxW = geo.size.width - 40
                    let maxH = geo.size.height - 12
                    let fitW = min(maxW, maxH * padAspect)
                    let fitH = fitW / padAspect

                    ZStack {
                        // Outer Anodized Aluminum iPad Body
                        ZStack {
                            RoundedRectangle(cornerRadius: 36, style: .continuous)
                                .fill(LinearGradient(
                                    colors: [Color(hex: "#2D2D2B"), Color(hex: "#161615"), Color(hex: "#0D0D0C")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 36, style: .continuous)
                                        .strokeBorder(Color(hex: "#3C3C39"), lineWidth: 1.5)
                                )
                                .shadow(color: Color.black.opacity(0.78), radius: 28, x: 0, y: 18)

                            // Front Camera Lens (Left Bezel) & Home Button Ring (Right Bezel)
                            HStack {
                                Circle()
                                    .fill(Color(hex: "#050505"))
                                    .frame(width: 8, height: 8)
                                    .overlay(Circle().stroke(Color(hex: "#292928"), lineWidth: 1.5))
                                    .padding(.leading, 18)
                                Spacer()
                                Circle()
                                    .stroke(Color(hex: "#2F2F2D"), lineWidth: 1.8)
                                    .frame(width: 28, height: 28)
                                    .padding(.trailing, 10)
                            }

                            // Inner iPad Glass Display
                            iPadInnerScreen(
                                page: page,
                                theme: effectiveTheme,
                                screenSize: CGSize(width: fitW - 88, height: fitH - 42)
                            )
                            .frame(width: fitW - 88, height: fitH - 42)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(Color.black, lineWidth: 1.5)
                            )
                            .padding(.leading, 42)
                            .padding(.trailing, 46)
                            .padding(.vertical, 21)
                        }
                        .frame(width: fitW, height: fitH)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                // Bottom Instant Theme Switcher Bar Below iPad
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(ThemeID.allCases) { th in
                            let selected = store.config.activeTheme == th
                            let pal = th.previewHexColors
                            Button(action: { store.config.activeTheme = th }) {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(Color(hex: pal.2))
                                        .frame(width: 8, height: 8)
                                    Text(th.displayName)
                                        .font(.system(size: 11, weight: selected ? .bold : .medium, design: .monospaced))
                                        .foregroundColor(selected ? voidBg : boneCol)
                                }
                                .padding(.horizontal, 12)
                                .frame(height: 28)
                                .background(selected ? boneCol : carbonBg)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(selected ? boneCol : lineCol, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 22)
                }
                .padding(.bottom, 12)
            }
        }
    }

    // MARK: - Live Visual iPad Screen Renderer (Real Clocks, Volume Bars, Now Playing, Mic Ring, Theme Colors)

    private func iPadInnerScreen(page: PadPage, theme: ThemeID, screenSize: CGSize) -> some View {
        let colors = themeColors(for: theme)
        let padX: CGFloat = 12
        let topBarH: CGFloat = 20
        let bottomBarH: CGFloat = 22
        let totalInnerW = max(160, screenSize.width - padX * 2)
        let gridH = max(120, screenSize.height - topBarH - bottomBarH - 12)
        let hasPinnedCol = store.config.effectivePinnedColumnEnabled
        let gap: CGFloat = 8
        let pinnedW: CGFloat = hasPinnedCol ? min(82, totalInnerW * 0.165) : 0
        let gridW = hasPinnedCol ? max(120, totalInnerW - pinnedW - gap - 4) : totalInnerW
        let cols = CGFloat(max(1, page.columns))
        let rows = CGFloat(max(1, page.rows))
        let cellW = (gridW - gap * (cols - 1)) / cols
        let cellH = (gridH - gap * (rows - 1)) / rows

        return ZStack {
            // Theme Screen Backdrop
            themeScreenBackground(theme: theme, fallback: colors.bg)

            // Subtle diagonal glass glare
            LinearGradient(
                colors: [Color.white.opacity(0.055), Color.clear],
                startPoint: .topLeading,
                endPoint: .center
            )
            .allowsHitTesting(false)

            VStack(spacing: 4) {
                // Top .padbar
                HStack {
                    HStack(spacing: 5) {
                        Circle().fill(signalCol).frame(width: 5, height: 5)
                            .shadow(color: signalCol, radius: 3)
                        Text("TACTO · CONECTADO EN RED LOCAL")
                    }
                    Spacer()
                    if let parentId = page.parentId, let parent = store.page(for: parentId) {
                        Button("← \(parent.name.uppercased())") {
                            store.selectedPageId = parent.id
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(colors.accent)
                    } else {
                        Text(store.bonjourPadURLString().replacingOccurrences(of: "http://", with: ""))
                    }
                }
                .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                .tracking(1.2)
                .foregroundColor(colors.text.opacity(0.55))
                .frame(height: topBarH)
                .padding(.horizontal, padX)

                // Interactive Grid Area (+ Optional Global Pinned Split-Deck Column)
                HStack(spacing: gap) {
                    if hasPinnedCol {
                        VStack(spacing: 6) {
                            ForEach(Array(store.config.effectivePinnedItems.prefix(3).enumerated()), id: \.offset) { pIdx, pItem in
                                VStack(spacing: 3) {
                                    HStack {
                                        Text("📌")
                                            .font(.system(size: 7))
                                        Spacer()
                                        Text(pItem.subtitle)
                                            .font(.system(size: 6.5, weight: .bold, design: .monospaced))
                                            .opacity(0.6)
                                    }
                                    Spacer(minLength: 0)
                                    if let sf = LibrariesAndDefaults.sfSymbolName(for: pItem.icon) {
                                        Image(systemName: sf)
                                            .font(.system(size: 16, weight: .bold))
                                    } else {
                                        Text(pItem.icon)
                                            .font(.system(size: 16))
                                    }
                                    Spacer(minLength: 0)
                                    Text(pItem.label)
                                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                        .lineLimit(1)
                                }
                                .foregroundColor(colors.text)
                                .padding(7)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(colors.key.opacity(0.92))
                                .cornerRadius(11)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11)
                                        .stroke(Color(hex: "#2EE6D6").opacity(0.45), lineWidth: 1)
                                )
                            }
                        }
                        .frame(width: pinnedW, height: gridH)

                        Rectangle()
                            .fill(colors.text.opacity(0.14))
                            .frame(width: 1, height: gridH - 12)
                    }

                    ZStack(alignment: .topLeading) {
                        // Empty Cell Targets (Click to Add + Drop Target to Move!)
                        ForEach(0..<page.rows, id: \.self) { r in
                            ForEach(0..<page.columns, id: \.self) { c in
                                if store.isCellOccupied(in: page, col: c, row: r) == nil {
                                    emptySlotTarget(page: page, col: c, row: r, colors: colors)
                                        .frame(width: cellW, height: cellH)
                                        .offset(x: CGFloat(c) * (cellW + gap), y: CGFloat(r) * (cellH + gap))
                                        .onDrop(of: [.text], isTargeted: nil) { _ in
                                            moveDraggedItem(in: page, toCol: c, toRow: r)
                                        }
                                }
                            }
                        }

                        // Live Visual Tiles (Supports Drag-to-Move AND Drag-onto-Tile to Swap!)
                        ForEach(Array(page.items.enumerated()), id: \.element.id) { index, item in
                            if item.col < page.columns && item.row < page.rows {
                                let cs = CGFloat(max(1, min(page.columns - item.col, item.colSpan)))
                                let rs = CGFloat(max(1, min(page.rows - item.row, item.rowSpan)))
                                let w = cs * cellW + (cs - 1) * gap
                                let h = rs * cellH + (rs - 1) * gap
                                let isSelected = store.selectedItemId == item.id

                                liveVisualTile(page: page, item: item, index: index, theme: theme, isSelected: isSelected, colors: colors)
                                    .frame(width: w, height: h)
                                    .offset(x: CGFloat(item.col) * (cellW + gap), y: CGFloat(item.row) * (cellH + gap))
                                    .onDrag {
                                        ui.draggedItemId = item.id
                                        return NSItemProvider(object: item.id.uuidString as NSString)
                                    }
                                    .onDrop(of: [.text], isTargeted: nil) { _ in
                                        moveDraggedItem(in: page, toCol: item.col, toRow: item.row)
                                    }
                            }
                        }
                    }
                    .frame(width: gridW, height: gridH, alignment: .topLeading)
                }
                .frame(width: totalInnerW, height: gridH)

                // Bottom Scrollable Named Page Strip inside iPad Screen (Shows all names without clicking + auto-scrolls!)
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            let roots = store.config.pages.filter { $0.parentId == nil && !$0.effectiveIsHidden }
                            ForEach(Array(roots.enumerated()), id: \.element.id) { i, rp in
                                let active = (rp.id == page.id || rp.id == page.parentId)
                                let numStr = (i + 1) < 10 ? "0\(i + 1)" : "\(i + 1)"
                                Button(action: { store.selectedPageId = rp.id }) {
                                    Text("\(numStr) \(rp.name.uppercased())")
                                        .font(.system(size: 8.5, weight: active ? .bold : .medium, design: .monospaced))
                                        .foregroundColor(active ? colors.text : colors.text.opacity(0.62))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 2.5)
                                        .background(active ? colors.text.opacity(0.12) : Color.clear)
                                        .clipShape(Capsule())
                                        .overlay(
                                            Capsule().stroke(active ? colors.text.opacity(0.78) : colors.text.opacity(0.18), lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                                .id(rp.id)
                            }
                        }
                        .padding(.horizontal, padX)
                    }
                    .frame(width: totalInnerW, height: bottomBarH)
                    .onChange(of: page.id) { _, newId in
                        let target = page.parentId ?? newId
                        withAnimation(.easeInOut(duration: 0.2)) {
                            proxy.scrollTo(target, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func themeScreenBackground(theme: ThemeID, fallback: Color) -> some View {
        switch theme {
        case .obsidian:
            ZStack {
                Color(hex: "#07080A")
                DotMatrixBackdrop(spacing: 12, dotColor: Color(hex: "#202226"))
            }
        case .terracota:
            Color(hex: "#E9DFCB")
        case .neontokyo:
            Color(hex: "#07091A")
        case .telemetria:
            Color(hex: "#23251F")
        case .atelier:
            Color(hex: "#EFE8D8")
        case .fosforo:
            Color(hex: "#020A03")
        case .solari:
            Color(hex: "#15171A")
        case .valvula:
            LinearGradient(colors: [Color(hex: "#24170E"), Color(hex: "#120B06")], startPoint: .top, endPoint: .bottom)
        case .horizonte:
            Color(hex: "#07040F")
        case .casete:
            LinearGradient(colors: [Color(hex: "#2C2D30"), Color(hex: "#161718")], startPoint: .top, endPoint: .bottom)
        case .cupertino:
            ZStack {
                LinearGradient(colors: [Color(hex: "#142448"), Color(hex: "#101830"), Color(hex: "#0B1020")], startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [Color(hex: "#0A84FF").opacity(0.32), .clear], center: .topLeading, startRadius: 10, endRadius: 340)
            }
        case .capsula:
            ZStack {
                LinearGradient(colors: [Color(hex: "#13101C"), Color(hex: "#0C0B12")], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Color(hex: "#A78BFA").opacity(0.20), .clear], center: .top, startRadius: 10, endRadius: 320)
            }
        case .aluminio:
            LinearGradient(colors: [Color(hex: "#F2F5FA"), Color(hex: "#DDE4F0")], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .custom:
            LinearGradient(
                colors: [Color(hex: store.config.customTheme.backgroundColor), Color(hex: store.config.customTheme.backgroundSecondary)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private func emptySlotTarget(
        page: PadPage,
        col: Int,
        row: Int,
        colors: (bg: Color, key: Color, accent: Color, text: Color)
    ) -> some View {
        Menu {
            Button("⚡ Añadir Botón de Atajo") { addNewButton(to: page, col: col, row: row) }
            Button("📁 Añadir Sub-Carpeta Anidada") { addNewSubPageFolder(to: page, col: col, row: row) }
            Divider()
            Menu("📊 Añadir Widget en Vivo") {
                ForEach(WidgetType.allCases) { wt in
                    Button(wt.displayName) { addNewWidget(to: page, col: col, row: row, type: wt) }
                }
            }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 11)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    .foregroundColor(colors.text.opacity(0.18))
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(colors.text.opacity(0.32))
            }
        }
        .menuStyle(.borderlessButton)
    }

    // Renders authentic live visuals inside every tile on the Mac iPad screen!
    private func liveVisualTile(
        page: PadPage,
        item: PadItem,
        index: Int,
        theme: ThemeID,
        isSelected: Bool,
        colors: (bg: Color, key: Color, accent: Color, text: Color)
    ) -> some View {
        let tileColors = perTileThemeSurface(theme: theme, item: item, index: index, base: colors)
        let is1x1Button = (item.kind == .button && item.colSpan == 1 && item.rowSpan == 1)
        let isHorizPill = (item.colSpan >= 2 && item.rowSpan == 1)
        let radius: CGFloat = {
            switch theme {
            case .atelier, .fosforo: return 2
            case .solari, .neontokyo: return 4
            case .capsula:
                if is1x1Button { return 48 }
                if isHorizPill { return 36 }
                return 26
            case .cupertino, .aluminio:
                if is1x1Button { return 26 }
                if isHorizPill { return 24 }
                return 22
            default:
                return 13
            }
        }()
        let isMicBtn = item.kind == .button && item.action?.type == .mediaControl && item.action?.mediaCommand == .muteMic
        let micLive = !store.liveState.inputMuted && store.liveState.inputVolume > 0

        return ZStack(alignment: .topTrailing) {
            // Card Background
            RoundedRectangle(cornerRadius: radius)
                .fill(tileColors.bg)
                .overlay(
                    Group {
                        if (isMicBtn || item.widget?.type == .micLevel) && micLive {
                            LinearGradient(
                                colors: [signalCol.opacity(0.18), Color.clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .clipShape(RoundedRectangle(cornerRadius: radius))
                        }
                    }
                )
                .overlay(
                    RoundedRectangle(cornerRadius: radius)
                        .stroke(
                            isSelected ? signalCol : (((isMicBtn || item.widget?.type == .micLevel) && micLive) ? signalCol.opacity(0.65) : tileColors.border),
                            lineWidth: isSelected ? 2.5 : (theme == .atelier ? 2.2 : 1)
                        )
                )
                .shadow(
                    color: (theme == .terracota || theme == .atelier) ? Color.black.opacity(0.38) : Color.black.opacity(0.22),
                    radius: (theme == .terracota || theme == .atelier) ? 0 : 4,
                    x: (theme == .terracota || theme == .atelier) ? 3 : 0,
                    y: (theme == .terracota || theme == .atelier) ? 3 : 2
                )

            // Inner 3-Zone Visual Content
            Group {
                if item.kind == .widget, let w = item.widget {
                    liveWidgetCanvasContent(item: item, widget: w, theme: theme, fg: tileColors.fg, accent: colors.accent)
                } else if isMicBtn {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text("MIC")
                            Spacer()
                            Text(item.subtitle.isEmpty ? "GLOBAL" : item.subtitle)
                        }
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .opacity(0.58)

                        Spacer()
                        HStack(spacing: 6) {
                            Circle()
                                .fill(micLive ? Color(hex: "#3DDC84") : signalCol)
                                .frame(width: 10, height: 10)
                                .overlay(Circle().stroke(micLive ? Color(hex: "#3DDC84") : signalCol, lineWidth: 2))
                                .shadow(color: micLive ? Color(hex: "#3DDC84") : signalCol, radius: 5)
                            Text(micLive ? "ABIERTO" : "SILENCIADO")
                                .font(.system(size: 14.5, weight: .heavy, design: .monospaced))
                                .lineLimit(1)
                                .minimumScaleFactor(0.62)
                        }
                        Spacer()
                        Text(micLive ? "Silenciar" : "Activar")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    }
                    .foregroundColor(tileColors.fg)
                    .padding(10)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text(buttonCategoryTag(item))
                                .padding(.horizontal, theme == .solari ? 4 : 0)
                                .background(theme == .solari ? Color(hex: "#FFCC00") : Color.clear)
                                .foregroundColor(theme == .solari ? .black : tileColors.fg.opacity(0.56))
                            Spacer()
                            Text(item.subtitle)
                                .opacity(0.56)
                        }
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))

                        Spacer()

                        // Visual Glyph / SF Symbol / Custom Uploaded Image / Real App Icon
                        Group {
                            if let sf = LibrariesAndDefaults.sfSymbolName(for: item.icon) {
                                Image(systemName: sf)
                                    .font(.system(size: 24, weight: .bold))
                            } else if item.icon.hasPrefix("img:"),
                                      let commaIdx = item.icon.firstIndex(of: ","),
                                      let imgData = Data(base64Encoded: String(item.icon[item.icon.index(after: commaIdx)...])),
                                      let nsImg = NSImage(data: imgData) {
                                Image(nsImage: nsImg)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 34, height: 34)
                                    .cornerRadius(7)
                            } else if item.icon.hasPrefix("app:"),
                                      let png = MacSystemEngine.shared.appIconPNGData(forPath: String(item.icon.dropFirst(4))),
                                      let nsImg = NSImage(data: png) {
                                Image(nsImage: nsImg)
                                    .resizable()
                                    .frame(width: 32, height: 32)
                                    .cornerRadius(7)
                            } else {
                                Text(item.icon)
                                    .font(.system(size: 24, weight: .heavy, design: .monospaced))
                            }
                        }
                        .frame(maxWidth: theme == .casete ? .infinity : nil, alignment: .leading)

                        Spacer()

                        HStack {
                            Text(theme == .fosforo ? "[\(item.label.lowercased())]" : item.label)
                                .font(.system(size: 10.5, weight: .semibold, design: (theme == .cupertino || theme == .aluminio || theme == .capsula) ? .rounded : .monospaced))
                                .lineLimit(1)
                            if item.holdAction != nil {
                                Spacer(minLength: 2)
                                Text("⏱")
                                    .font(.system(size: 8.5))
                                    .opacity(0.75)
                            }
                        }
                    }
                    .foregroundColor(tileColors.fg)
                    .padding(10)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

            // Play/Test Mini Trigger Button on Hover/Selection
            if isSelected && item.kind == .button, let act = item.action {
                Button(action: {
                    if act.type == .openPage, let target = act.targetPageId {
                        store.selectedPageId = target
                    } else if act.type == .goBack, let parent = page.parentId {
                        store.selectedPageId = parent
                    } else {
                        store.lastActionLog = MacSystemEngine.shared.execute(action: act, config: store.config)
                    }
                }) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundColor(voidBg)
                        .padding(5)
                        .background(signalCol)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .padding(6)
                .help("Ejecutar ahora en el Mac")
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            store.selectedItemId = item.id
        }
    }

    @ViewBuilder
    private func liveWidgetCanvasContent(
        item: PadItem,
        widget w: WidgetConfig,
        theme: ThemeID,
        fg: Color,
        accent: Color
    ) -> some View {
        let now = Date()
        switch w.type {
        case .clock:
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(now.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)).uppercased())
                    Spacer()
                    Text(w.visualStyle == "analog" ? "AGUJAS" : (theme == .telemetria ? "LOCAL · Z" : "LOCAL"))
                }
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .opacity(0.58)
                Spacer()
                if w.visualStyle == "analog" {
                    ZStack {
                        Circle().stroke(fg.opacity(0.45), lineWidth: 2)
                        Rectangle().fill(fg).frame(width: 2.5, height: 14).offset(y: -7).rotationEffect(.degrees(Double(Calendar.current.component(.hour, from: now) % 12) * 30))
                        Rectangle().fill(fg).frame(width: 1.8, height: 20).offset(y: -10).rotationEffect(.degrees(Double(Calendar.current.component(.minute, from: now)) * 6))
                        Circle().fill(signalCol).frame(width: 5, height: 5)
                    }
                    .frame(width: 48, height: 48)
                    .frame(maxWidth: .infinity, alignment: .center)
                } else {
                    Text(now.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))
                        .font(.system(size: 40, weight: .heavy, design: .monospaced))
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                }
            }
            .foregroundColor(fg)
            .padding(10)

        case .weather:
            let cityLabel = (!w.weatherAutoLocate && !w.weatherCity.isEmpty) ? w.weatherCity : store.liveState.weatherCity
            let sfIcon = weatherSFSymbol(for: store.liveState.weatherIconCode)
            let conv: (Double) -> Int = { v in w.useFahrenheit ? Int(round(v * 9 / 5 + 32)) : Int(round(v)) }
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(cityLabel.uppercased())
                        .lineLimit(1)
                    Spacer()
                    Text("↑\(conv(store.liveState.weatherTempMax))° ↓\(conv(store.liveState.weatherTempMin))°")
                }
                .font(.system(size: 7.8, weight: .bold, design: .monospaced))
                .opacity(0.68)

                Spacer()

                HStack(alignment: .center) {
                    Text("\(conv(store.liveState.weatherTemp))°")
                        .font(.system(size: 30, weight: .heavy, design: .monospaced))
                        .minimumScaleFactor(0.6)
                    Spacer()
                    Image(systemName: sfIcon)
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: 24, weight: .bold))
                }

                Spacer()

                HStack {
                    Text(store.liveState.weatherCondition)
                        .lineLimit(1)
                    Spacer()
                    Text("\(store.liveState.weatherHumidity)%")
                }
                .font(.system(size: 8.2, weight: .semibold, design: .monospaced))
                .opacity(0.72)
            }
            .foregroundColor(fg)
            .padding(10)

        case .levelMeter:
            let live = !store.liveState.inputMuted && store.liveState.inputVolume > 0
            let peak = live ? max(18, store.liveState.micPeakLevel) : 0
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("MEDIDOR VU")
                    Spacer()
                    Text(live ? "\(peak)%" : "MUTE")
                }
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .opacity(0.6)
                Spacer()
                HStack(spacing: 2.5) {
                    ForEach(0..<16, id: \.self) { i in
                        let lit = i < Int(round(Double(peak) / 100.0 * 16.0))
                        let barCol: Color = i < 10 ? Color(hex: "#3DDC84") : (i < 13 ? Color(hex: "#FFB000") : signalCol)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(lit ? barCol : fg.opacity(0.15))
                            .frame(height: 18)
                    }
                }
                Spacer()
                Text(live ? "ENTRADA EN VIVO" : "SILENCIADO")
                    .font(.system(size: 8, weight: .semibold, design: .monospaced))
                    .opacity(0.6)
            }
            .foregroundColor(fg)
            .padding(10)

        case .volume:
            let isTall = item.rowSpan > item.colSpan
            let vol = store.liveState.outputMuted ? 0 : store.liveState.outputVolume
            if isTall {
                VStack(spacing: 5) {
                    Text("VOL")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .opacity(0.6)
                    VStack(spacing: 3) {
                        ForEach((0..<12).reversed(), id: \.self) { seg in
                            let lit = seg < Int(round(Double(vol) / 100.0 * 12.0))
                            RoundedRectangle(cornerRadius: 2.5)
                                .fill(lit ? fg : fg.opacity(0.16))
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                    Text(store.liveState.outputMuted ? "--" : "\(vol)")
                        .font(.system(size: 17, weight: .heavy, design: .monospaced))
                }
                .foregroundColor(fg)
                .padding(9)
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(store.liveState.currentAudioDevice.uppercased())
                            .lineLimit(1)
                        Spacer()
                        Text("\(vol)%")
                    }
                    .font(.system(size: 8, weight: .semibold, design: .monospaced))
                    .opacity(0.6)
                    Spacer()
                    HStack(spacing: 3) {
                        ForEach(0..<14, id: \.self) { seg in
                            let lit = seg < Int(round(Double(vol) / 100.0 * 14.0))
                            RoundedRectangle(cornerRadius: 2.5)
                                .fill(lit ? fg : fg.opacity(0.16))
                                .frame(height: 18)
                        }
                    }
                    Spacer()
                    Text("\(vol)")
                        .font(.system(size: 16, weight: .heavy, design: .monospaced))
                }
                .foregroundColor(fg)
                .padding(10)
            }

        case .nowPlaying:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text((store.liveState.nowPlayingApp.isEmpty ? "SONANDO" : store.liveState.nowPlayingApp).uppercased())
                    Spacer()
                    Text(store.liveState.isPlaying ? "EN VIVO" : "PAUSA")
                }
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .opacity(0.58)
                Spacer()
                HStack(spacing: 9) {
                    // Dot-matrix cover square
                    ZStack {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(fg.opacity(0.12))
                        Image(systemName: "waveform")
                            .font(.system(size: 15, weight: .bold))
                    }
                    .frame(width: 34, height: 34)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(store.liveState.nowPlayingTitle)
                            .font(.system(size: 12, weight: .bold))
                            .lineLimit(1)
                        Text(store.liveState.nowPlayingArtist.isEmpty ? "Spotify · Music" : store.liveState.nowPlayingArtist)
                            .font(.system(size: 9.5))
                            .opacity(0.65)
                            .lineLimit(1)
                    }
                }
                Spacer()
                HStack(spacing: 2) {
                    ForEach(0..<16, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 1)
                            .fill(i < 7 ? fg : fg.opacity(0.18))
                            .frame(height: 3)
                    }
                }
            }
            .foregroundColor(fg)
            .padding(10)

        case .mediaHub:
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Text("SPOTIFY & YOUTUBE")
                        .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                    Spacer()
                    Text("AUTO")
                        .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Color(hex: "#1ED760").opacity(0.22))
                        .cornerRadius(4)
                    Text("YT")
                        .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(signalCol.opacity(0.22))
                        .cornerRadius(4)
                }
                Spacer()
                Text(store.liveState.nowPlayingTitle)
                    .font(.system(size: 13, weight: .bold))
                    .lineLimit(1)
                Text(store.liveState.nowPlayingArtist.isEmpty ? "Spotify · YouTube · Music" : store.liveState.nowPlayingArtist)
                    .font(.system(size: 10))
                    .opacity(0.68)
                    .lineLimit(1)
                Spacer()
                HStack(spacing: 8) {
                    ForEach(["backward.end.fill", "gobackward.10", "playpause.fill", "goforward.10", "forward.end.fill", "shuffle", "captions.bubble"], id: \.self) { sym in
                        Image(systemName: sym)
                            .font(.system(size: 11, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(fg.opacity(0.10))
                            .cornerRadius(5)
                    }
                }
            }
            .foregroundColor(fg)
            .padding(10)

        case .micLevel:
            let live = !store.liveState.inputMuted && store.liveState.inputVolume > 0
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("MICRO")
                    Spacer()
                    Text(live ? "\(store.liveState.inputVolume)%" : "OFF")
                }
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .opacity(0.6)
                Spacer()
                HStack(spacing: 6) {
                    Circle()
                        .fill(live ? signalCol : .clear)
                        .frame(width: 10, height: 10)
                        .overlay(Circle().stroke(live ? signalCol : fg.opacity(0.45), lineWidth: 2))
                    Text(live ? "ABIERTO" : "MUTE")
                        .font(.system(size: 15, weight: .heavy, design: .monospaced))
                }
                Spacer()
                HStack(spacing: 2) {
                    ForEach(0..<10, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 1)
                            .fill((live && i < store.liveState.inputVolume / 10) ? signalCol : fg.opacity(0.16))
                            .frame(height: 4)
                    }
                }
            }
            .foregroundColor(fg)
            .padding(10)

        case .numpad:
            VStack(spacing: 4) {
                HStack {
                    Text("NUM")
                        .font(.system(size: 7.5, design: .monospaced))
                        .opacity(0.6)
                    Spacer()
                    Text("0")
                        .font(.system(size: 13, weight: .heavy, design: .monospaced))
                }
                .padding(.horizontal, 6).padding(.vertical, 3)
                .background(Color.black.opacity(0.22))
                .cornerRadius(5)

                let labels = ["7","8","9","−","4","5","6","+","1","2","3","⏎"]
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 4), spacing: 3) {
                    ForEach(labels, id: \.self) { k in
                        Text(k)
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(fg.opacity(0.12))
                            .cornerRadius(4)
                    }
                }
            }
            .foregroundColor(fg)
            .padding(8)

        case .systemStats:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("ESTADO MAC")
                    Spacer()
                    Text("BAT \(store.liveState.macBatteryPercent)%")
                }
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .opacity(0.6)
                Spacer()
                HStack {
                    Text("CPU")
                    Spacer()
                    Text("\(store.liveState.cpuUsage)%")
                }
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                HStack {
                    Text("RAM")
                    Spacer()
                    Text("\(store.liveState.memoryUsage)%")
                }
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                Spacer()
                Text("↓\(String(format: "%.0f", store.liveState.netRxKBps)) ↑\(String(format: "%.0f", store.liveState.netTxKBps)) KB/s")
                    .font(.system(size: 8.5, design: .monospaced))
                    .opacity(0.7)
            }
            .foregroundColor(fg)
            .padding(10)

        case .rotaryDial:
            VStack(spacing: 4) {
                HStack {
                    Text("JOG DIAL")
                    Spacer()
                    Text(w.effectiveDialMode.uppercased())
                }
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .opacity(0.6)
                Spacer()
                ZStack {
                    Circle()
                        .stroke(fg.opacity(0.22), style: StrokeStyle(lineWidth: 4, dash: [3, 4]))
                        .frame(width: 58, height: 58)
                    Circle()
                        .fill(fg.opacity(0.1))
                        .frame(width: 42, height: 42)
                        .overlay(Circle().stroke(Color(hex: "#2EE6D6"), lineWidth: 2))
                    Image(systemName: "dial.medium.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(Color(hex: "#2EE6D6"))
                }
                Spacer()
                Text("GIRA EN CÍRCULO")
                    .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                    .opacity(0.65)
            }
            .foregroundColor(fg)
            .padding(10)

        case .remoteTrackpad:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("TRACKPAD REMOTO")
                    Spacer()
                    Text("⌨ TEXTO")
                }
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .opacity(0.62)
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(fg.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    Image(systemName: "cursorarrow.motionlines")
                        .font(.system(size: 24, weight: .semibold))
                        .opacity(0.55)
                }
                Spacer()
                HStack(spacing: 6) {
                    Text("CLIC IZQ")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 3)
                        .background(fg.opacity(0.12))
                        .cornerRadius(4)
                    Text("CLIC DER")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 3)
                        .background(fg.opacity(0.12))
                        .cornerRadius(4)
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
            }
            .foregroundColor(fg)
            .padding(10)

        case .clipboardHistory:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("PORTAPAPELES")
                    Spacer()
                    Text("\(store.liveState.clipboardItems.count) CLIPS")
                }
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .opacity(0.62)
                if store.liveState.clipboardItems.isEmpty {
                    Spacer()
                    Text("Copia texto en el Mac para verlo aquí")
                        .font(.system(size: 9.5))
                        .opacity(0.6)
                    Spacer()
                } else {
                    ForEach(store.liveState.clipboardItems.prefix(3)) { clip in
                        Text("• \(clip.preview)")
                            .font(.system(size: 9, design: .monospaced))
                            .lineLimit(1)
                            .padding(.vertical, 2)
                            .padding(.horizontal, 5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(fg.opacity(0.1))
                            .cornerRadius(4)
                    }
                    Spacer(minLength: 0)
                }
            }
            .foregroundColor(fg)
            .padding(10)

        case .screenMirror:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("MONITOR EN VIVO · \(store.liveState.displayCount) PANTALLA(S)")
                    Spacer()
                    Text("ZOOM · TÁCTIL")
                }
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .opacity(0.65)
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.black.opacity(0.35))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: "#2EE6D6").opacity(0.55), lineWidth: 1.2))
                    VStack(spacing: 5) {
                        Image(systemName: "display.2")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundColor(Color(hex: "#2EE6D6"))
                        Text(store.liveState.screenCaptureAuthorized ? "TRANSMISIÓN EN TIEMPO REAL" : "PULSA PARA PERMITIR CAPTURA")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    }
                }
                Spacer()
            }
            .foregroundColor(fg)
            .padding(10)

        case .qbittorrent:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(store.liveState.qbitOnline ? "QBITTORRENT · EN LÍNEA" : "QBITTORRENT WEBUI")
                    Spacer()
                    Text(String(format: "↓%.0f ↑%.0f KB/s", store.liveState.qbitDlSpeedKBps, store.liveState.qbitUpSpeedKBps))
                        .foregroundColor(Color(hex: "#3DDC84"))
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                if store.liveState.qbitTorrents.isEmpty {
                    Spacer()
                    Text(store.liveState.qbitAuthRequired ? "Configura usuario/clave WebUI en pestaña 04" : "Conectado a qBittorrent API v2")
                        .font(.system(size: 9.5))
                        .opacity(0.65)
                    Spacer()
                } else {
                    ForEach(store.liveState.qbitTorrents.prefix(3)) { tor in
                        HStack {
                            Text(tor.name).lineLimit(1)
                            Spacer()
                            Text("\(tor.progressPct)%").bold()
                        }
                        .font(.system(size: 9, design: .monospaced))
                        .padding(.vertical, 2).padding(.horizontal, 5)
                        .background(fg.opacity(0.1))
                        .cornerRadius(4)
                    }
                    Spacer(minLength: 0)
                }
            }
            .foregroundColor(fg)
            .padding(10)

        case .plexNowPlaying:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(store.liveState.plexOnline ? "PLEX SERVER · ACTIVO" : "PLEX (:32400)")
                    Spacer()
                    Text("\(store.liveState.plexActiveStreams) STREAM(S)")
                        .foregroundColor(Color(hex: "#FFB000"))
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                Spacer()
                if let first = store.liveState.plexSessions.first {
                    Text("🍿 \(first.title)")
                        .font(.system(size: 11, weight: .bold))
                        .lineLimit(1)
                    Text("\(first.subtitle) · \(first.qualityLabel) (\(first.progressPct)%)")
                        .font(.system(size: 9, design: .monospaced))
                        .opacity(0.7)
                        .lineLimit(1)
                } else {
                    Text(store.liveState.plexOnline ? "Servidor listo · \(store.liveState.plexLibraryCount) bibliotecas" : "Conectando a Plex Media Server...")
                        .font(.system(size: 10))
                        .opacity(0.68)
                }
                Spacer()
            }
            .foregroundColor(fg)
            .padding(10)

        case .storageDisks:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("DISCOS Y ALMACENAMIENTO")
                    Spacer()
                    Text("\(store.liveState.mountedDisks.count) UNIDAD(ES)")
                        .foregroundColor(Color(hex: "#2EE6D6"))
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                ForEach(store.liveState.mountedDisks.prefix(3)) { d in
                    HStack {
                        Text("💾 \(d.name)").lineLimit(1)
                        Spacer()
                        Text("\(d.freeLabel) libres (\(100 - d.usedPct)%)")
                    }
                    .font(.system(size: 9, design: .monospaced))
                    .padding(.vertical, 2).padding(.horizontal, 5)
                    .background(fg.opacity(0.1))
                    .cornerRadius(4)
                }
                Spacer(minLength: 0)
            }
            .foregroundColor(fg)
            .padding(10)

        case .monitorDimmer:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("BRILLO PANTALLAS")
                    Spacer()
                    Text(store.liveState.secondMonitorBlackout ? "MON 2: OFF" : "\(store.liveState.monitorSoftwareBrightness)%")
                        .foregroundColor(Color(hex: "#FFB000"))
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                Spacer()
                HStack(spacing: 3) {
                    ForEach(0..<12, id: \.self) { seg in
                        let lit = seg < Int(round(Double(store.liveState.monitorSoftwareBrightness) / 100.0 * 12.0))
                        RoundedRectangle(cornerRadius: 2.5)
                            .fill(lit ? fg : fg.opacity(0.16))
                            .frame(height: 16)
                    }
                }
                Spacer()
                Text("🕶️ OSCURECER 2º MONITOR")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .opacity(0.75)
            }
            .foregroundColor(fg)
            .padding(10)

        case .dropAndSearch:
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("TACTO DROP & SPOTLIGHT")
                    Spacer()
                    Text("MÓVIL ↔ MAC")
                        .foregroundColor(Color(hex: "#3DDC84"))
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up.doc.fill")
                    Text("Subir .torrent o Foto → PhotoCraft")
                        .lineLimit(1)
                }
                .font(.system(size: 9.5, weight: .semibold))
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                    Text("Buscar películas y archivos Mac")
                        .lineLimit(1)
                }
                .font(.system(size: 9.5))
                .opacity(0.75)
                Spacer()
            }
            .foregroundColor(fg)
            .padding(10)

        case .obsStudio:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("OBS STUDIO (:4455)")
                    Spacer()
                    Text(store.liveState.obsStreaming ? "● LIVE \(store.liveState.obsStreamTimecode)" : (store.liveState.obsRecording ? "● REC \(store.liveState.obsRecordTimecode)" : (store.liveState.obsConnected ? "EN LÍNEA" : "ESPERA")))
                        .foregroundColor(store.liveState.obsStreaming || store.liveState.obsRecording ? signalCol : Color(hex: "#3DDC84"))
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                Spacer()
                Text(store.liveState.obsCurrentScene.isEmpty ? "Vista previa en vivo + Escenas y Fuentes" : "🎬 Escena: \(store.liveState.obsCurrentScene)")
                    .font(.system(size: 10.5, weight: .bold))
                    .lineLimit(1)
                Text("\(store.liveState.obsScenes.count) escenas · \(store.liveState.obsSources.count) fuentes · Miniatura Live")
                    .font(.system(size: 8.5, design: .monospaced))
                    .opacity(0.7)
                Spacer()
            }
            .foregroundColor(fg)
            .padding(10)

        case .homeAssistant:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("HOME ASSISTANT")
                    Spacer()
                    Text(store.liveState.haOnline ? "\(store.liveState.haEntities.count) LUCES/ENCHUFES" : "CONFIGURAR")
                        .foregroundColor(Color(hex: "#FFB000"))
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                Spacer()
                if let first = store.liveState.haEntities.first {
                    Text("💡 \(first.name) · \(first.isOn ? "ENCENDIDO" : "APAGADO")")
                        .font(.system(size: 10.5, weight: .bold))
                        .lineLimit(1)
                } else {
                    Text("Controla luces, reguladores de brillo, enchufes y escenas")
                        .font(.system(size: 9.5))
                        .opacity(0.72)
                        .lineLimit(2)
                }
                Spacer()
            }
            .foregroundColor(fg)
            .padding(10)

        case .calendarAgenda:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("CALENDARIO MACOS")
                    Spacer()
                    Text("\(store.liveState.calendarEvents.count) CITAS")
                        .foregroundColor(Color(hex: "#0A84FF"))
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                Spacer()
                if let ev = store.liveState.calendarEvents.first {
                    Text("📅 \(ev.title)")
                        .font(.system(size: 10.5, weight: .bold))
                        .lineLimit(1)
                    Text("\(ev.timeLabel) · \(ev.relativeLabel)")
                        .font(.system(size: 8.5, design: .monospaced))
                        .opacity(0.72)
                } else {
                    Text(store.liveState.calendarAuthState == "authorized" ? "Sin citas próximas en las siguientes 72 h" : "Toca en la tablet o Ajustes para conectar Calendario")
                        .font(.system(size: 9.5))
                        .opacity(0.72)
                        .lineLimit(2)
                }
                Spacer()
            }
            .foregroundColor(fg)
            .padding(10)

        case .macReminders:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("RECORDATORIOS")
                    Spacer()
                    Text("\(store.liveState.reminderItems.count) PEND.")
                        .foregroundColor(Color(hex: "#3DDC84"))
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                Spacer()
                if let rem = store.liveState.reminderItems.first {
                    Text("○ \(rem.title)")
                        .font(.system(size: 10.5, weight: .semibold))
                        .lineLimit(1)
                } else {
                    Text(store.liveState.remindersAuthState == "authorized" ? "Todo completado ✓ · Añade recordatorios en 1 toque" : "Checklist interactivo sincronizado con Recordatorios.app")
                        .font(.system(size: 9.5))
                        .opacity(0.72)
                        .lineLimit(2)
                }
                Spacer()
            }
            .foregroundColor(fg)
            .padding(10)

        case .audioMixer:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("AUDIO & AIRPODS")
                    Spacer()
                    Text(store.liveState.currentAudioDevice.prefix(12).uppercased())
                        .foregroundColor(Color(hex: "#0A84FF"))
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                Spacer()
                Text("🔊 Mac \(store.liveState.outputVolume)% · 🎵 Spotify \(store.liveState.spotifyVolume)%")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .lineLimit(1)
                Text("Salidas AirPods/Altavoces + Volumen por App")
                    .font(.system(size: 8.5))
                    .opacity(0.7)
                    .lineLimit(1)
                Spacer()
            }
            .foregroundColor(fg)
            .padding(10)

        case .runningApps:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("APPS ABIERTAS MAC")
                    Spacer()
                    Text("\(store.liveState.runningApps.count) ACTIVAS")
                        .foregroundColor(Color(hex: "#2EE6D6"))
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                Spacer()
                HStack(spacing: 6) {
                    ForEach(store.liveState.runningApps.prefix(5)) { ra in
                        VStack(spacing: 2) {
                            if let png = MacSystemEngine.shared.appIconPNGData(forPath: ra.path),
                               let nsImg = NSImage(data: png) {
                                Image(nsImage: nsImg)
                                    .resizable()
                                    .frame(width: 24, height: 24)
                                    .cornerRadius(5)
                            } else {
                                RoundedRectangle(cornerRadius: 5).fill(fg.opacity(0.15)).frame(width: 24, height: 24)
                            }
                            Text(ra.name)
                                .font(.system(size: 7.5, weight: ra.isActive ? .bold : .regular))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                Spacer()
                Text("Toca = Enfocar · Mantener = Ocultar/Cerrar")
                    .font(.system(size: 7.5, design: .monospaced))
                    .opacity(0.65)
            }
            .foregroundColor(fg)
            .padding(10)

        case .midiFaderBank:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("TACTO VIRTUAL MIDI")
                    Spacer()
                    Text(store.liveState.midiReady ? "● COREMIDI ON" : "INIT")
                        .foregroundColor(Color(hex: "#3DDC84"))
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                Spacer()
                HStack(spacing: 6) {
                    ForEach(["CC1", "CC7", "CC11", "CC74"], id: \.self) { cc in
                        VStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(Color(hex: "#0A84FF").opacity(0.75))
                                .frame(height: 26)
                            Text(cc)
                                .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                Spacer()
            }
            .foregroundColor(fg)
            .padding(10)

        default:
            VStack(alignment: .leading, spacing: 4) {
                Text(w.type.displayName.uppercased())
                    .font(.system(size: 8, weight: .semibold, design: .monospaced))
                    .opacity(0.6)
                Spacer()
                Text(w.type == .pomodoro ? "\(w.pomodoroWorkMinutes):00" : (w.type == .timer ? "05:00" : (w.type == .worldClock ? "4 ZONAS" : "FOTOS")))
                    .font(.system(size: 22, weight: .heavy, design: .monospaced))
                Spacer()
            }
            .foregroundColor(fg)
            .padding(10)
        }
    }

    private func perTileThemeSurface(
        theme: ThemeID,
        item: PadItem,
        index: Int,
        base: (bg: Color, key: Color, accent: Color, text: Color)
    ) -> (bg: Color, fg: Color, border: Color) {
        if !item.colorOverride.isEmpty {
            return (base.key, base.text, Color(hex: item.colorOverride))
        }
        switch theme {
        case .terracota:
            if item.kind == .widget {
                if item.widget?.type == .weather {
                    return (Color(hex: "#D9A441"), Color(hex: "#33220E"), .clear)
                }
                return (Color(hex: "#F4ECDC"), Color(hex: "#3B2A1E"), .clear)
            }
            switch index % 4 {
            case 1: return (Color(hex: "#C7703F"), Color(hex: "#FFF8EE"), .clear)
            case 2: return (Color(hex: "#5F7457"), Color(hex: "#F4F7F2"), .clear)
            case 3: return (Color(hex: "#D9A441"), Color(hex: "#33220E"), .clear)
            default: return (Color(hex: "#F4ECDC"), Color(hex: "#3B2A1E"), .clear)
            }
        case .atelier:
            if item.kind == .widget {
                return (Color(hex: "#EFE8D8"), Color(hex: "#111111"), Color(hex: "#111111"))
            }
            switch index % 4 {
            case 0: return (Color(hex: "#D7261E"), Color(hex: "#FFFDF7"), Color(hex: "#111111"))
            case 1: return (Color(hex: "#F2B705"), Color(hex: "#111111"), Color(hex: "#111111"))
            case 2: return (Color(hex: "#1D4FA3"), Color(hex: "#FFFDF7"), Color(hex: "#111111"))
            default: return (Color(hex: "#EFE8D8"), Color(hex: "#111111"), Color(hex: "#111111"))
            }
        case .casete:
            if item.kind == .widget {
                return (Color(hex: "#BAC3AA"), Color(hex: "#1D2319"), Color(hex: "#0A0A0A"))
            }
            return (Color(hex: "#1B1C1F"), Color(hex: "#ECE6D4"), Color(hex: "#080808"))
        case .horizonte:
            if item.widget?.type == .clock {
                return (Color(hex: "#C82D8C"), .white, .clear)
            }
            if item.kind == .button {
                return (index % 2 == 0)
                    ? (Color(hex: "#19D3C5"), Color(hex: "#07040F"), .clear)
                    : (Color(hex: "#FF3D8B"), .white, .clear)
            }
            return (Color(hex: "#5D23C8"), .white, Color(hex: "#FFD23D").opacity(0.6))
        case .cupertino:
            if item.kind == .button && index % 4 == 0 {
                return (Color(hex: "#0A84FF").opacity(0.88), .white, Color.white.opacity(0.38))
            }
            return (Color.white.opacity(0.14), Color(hex: "#F5F8FF"), Color.white.opacity(0.28))
        case .capsula:
            let ringCols = [Color(hex: "#A78BFA"), Color(hex: "#34D399"), Color(hex: "#38BDF8"), Color(hex: "#FB7185")]
            let rc = ringCols[index % ringCols.count]
            return (Color(hex: "#1D1A2B"), Color(hex: "#F8FAFC"), rc.opacity(0.72))
        case .aluminio:
            if item.kind == .button && index % 5 == 1 {
                return (Color(hex: "#007AFF"), .white, Color(hex: "#007AFF"))
            }
            return (Color.white.opacity(0.94), Color(hex: "#1D1D1F"), Color.black.opacity(0.08))
        default:
            return (base.key, base.text, base.text.opacity(0.16))
        }
    }

    private func buttonCategoryTag(_ item: PadItem) -> String {
        guard let act = item.action else { return "TECLA" }
        switch act.type {
        case .mediaControl: return "MEDIOS"
        case .windowSnap: return "VENTANA"
        case .qbitControl: return "QBIT"
        case .plexControl: return "PLEX"
        case .httpWebhook: return "WEBHOOK"
        case .openPage: return "CARPETA"
        case .goBack: return "VOLVER"
        case .launchApp: return "ABRIR"
        case .openURL: return "LINK"
        case .systemAction: return "SISTEMA"
        case .switchAudioOutput: return "AUDIO"
        case .runShortcut: return "ATAJOS"
        case .obsControl: return "OBS"
        case .homeAssistant: return "CASA"
        case .quickNote: return "NOTA"
        case .midiMessage: return "MIDI"
        default: return "MACRO"
        }
    }

    private func moveDraggedItem(in page: PadPage, toCol col: Int, toRow row: Int) -> Bool {
        guard let draggedId = ui.draggedItemId else { return false }
        if draggedId == store.isCellOccupied(in: page, col: col, row: row)?.id {
            ui.draggedItemId = nil
            return false
        }
        store.moveOrSwapItem(pageId: page.id, draggedId: draggedId, targetCol: col, targetRow: row)
        ui.draggedItemId = nil
        return true
    }

    // MARK: - Right Visual Inspector

    private var visualRightInspector: some View {
        ScrollView {
            if let page = store.page(for: store.selectedPageId),
               let idx = page.items.firstIndex(where: { $0.id == store.selectedItemId }) {
                let item = page.items[idx]
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text(item.kind == .widget ? "[INSPECTOR · WIDGET]" : "[INSPECTOR · TECLA]")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1.3)
                            .foregroundColor(signalCol)
                        Spacer()
                        Button(action: {
                            _ = store.duplicateItem(pageId: page.id, itemId: item.id)
                        }) {
                            HStack(spacing: 3) {
                                Image(systemName: "plus.square.on.square")
                                Text("Duplicar")
                            }
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(Color(hex: "#2EE6D6"))
                        }
                        .buttonStyle(.plain)
                        .padding(.trailing, 8)

                        Button(action: {
                            var p = page; p.items.remove(at: idx); store.updatePage(p, undoTag: "delete"); store.selectedItemId = nil
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "trash")
                                Text("Eliminar")
                            }
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(signalCol)
                        }
                        .buttonStyle(.plain)
                    }

                    // 1-Click Visual Span Pills (1x1, 2x1, 1x3 Vertical Vol, 2x2, 2x3)
                    carbonCard(title: "TAMAÑO EN CUADRÍCULA") {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 5) {
                                ForEach([(1,1,"1×1"), (2,1,"2×1"), (1,3,"1×3"), (2,2,"2×2"), (2,3,"2×3")], id: \.2) { sp in
                                    let active = item.colSpan == sp.0 && item.rowSpan == sp.1
                                    Button(sp.2) {
                                        updateItem(in: page, at: idx) {
                                            $0.colSpan = min(sp.0, max(1, page.columns - $0.col))
                                            $0.rowSpan = min(sp.1, max(1, page.rows - $0.row))
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(active ? voidBg : boneCol)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(active ? boneCol : voidBg)
                                    .cornerRadius(6)
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(lineCol, lineWidth: 1))
                                }
                            }

                            HStack {
                                Stepper("Col \(item.col + 1)", value: Binding(
                                    get: { item.col },
                                    set: { v in updateItem(in: page, at: idx) { $0.col = max(0, min(page.columns - 1, v)) } }
                                ), in: 0...max(0, page.columns - 1))
                                Spacer()
                                Stepper("Fila \(item.row + 1)", value: Binding(
                                    get: { item.row },
                                    set: { v in updateItem(in: page, at: idx) { $0.row = max(0, min(page.rows - 1, v)) } }
                                ), in: 0...max(0, page.rows - 1))
                            }
                            .font(.system(size: 11, design: .monospaced))
                        }
                    }

                    // Kind Switcher
                    HStack(spacing: 6) {
                        ForEach([(PadItemKind.button, "Botón / Atajo"), (PadItemKind.widget, "Widget en Vivo")], id: \.1) { pair in
                            let on = item.kind == pair.0
                            Button(pair.1) {
                                updateItem(in: page, at: idx) {
                                    $0.kind = pair.0
                                    if pair.0 == .widget && $0.widget == nil { $0.widget = WidgetConfig(type: .clock) }
                                    if pair.0 == .button && $0.action == nil { $0.action = PadAction(type: .keyboardShortcut) }
                                }
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(on ? voidBg : boneCol)
                            .frame(maxWidth: .infinity)
                            .frame(height: 30)
                            .background(on ? boneCol : voidBg)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(lineCol, lineWidth: 1))
                        }
                    }

                    if item.kind == .button {
                        visualButtonInspector(page: page, idx: idx, item: item)
                    } else {
                        visualWidgetInspector(page: page, idx: idx, item: item)
                    }
                }
                .padding(14)
            } else {
                VStack(spacing: 12) {
                    DotMatrixBrandMark()
                        .frame(width: 32, height: 32)
                        .opacity(0.6)
                    Text("Haz clic en cualquier tecla o widget del panel para editarlo, o arrástralo a otra casilla.")
                        .font(.system(size: 12))
                        .foregroundColor(ashCol)
                        .multilineTextAlignment(.center)
                }
                .padding(32)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(carbonBg.opacity(0.9))
    }

    private func visualButtonInspector(page: PadPage, idx: Int, item: PadItem) -> some View {
        let act = item.action ?? PadAction(type: .keyboardShortcut)
        return VStack(alignment: .leading, spacing: 12) {
            carbonCard(title: "ETIQUETA E ICONO VISUAL") {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 8) {
                        TextField("Título", text: Binding(
                            get: { item.label },
                            set: { v in updateItem(in: page, at: idx) { $0.label = v } }
                        ))
                        .textFieldStyle(.roundedBorder)

                        TextField("Badge (ej. ⌘S)", text: Binding(
                            get: { item.subtitle },
                            set: { v in updateItem(in: page, at: idx) { $0.subtitle = v } }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 95)
                    }

                    // Searchable 70+ Vector Icon Catalog + Custom Image Upload!
                    TextField("🔍 Buscar entre +70 iconos vectoriales...", text: $ui.iconSearchQuery)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))

                    let filteredIcons = LibrariesAndDefaults.vectorIcons.filter {
                        ui.iconSearchQuery.isEmpty ||
                        $0.label.localizedCaseInsensitiveContains(ui.iconSearchQuery) ||
                        $0.id.localizedCaseInsensitiveContains(ui.iconSearchQuery)
                    }

                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 8), spacing: 5) {
                            ForEach(filteredIcons, id: \.id) { vec in
                                let selected = item.icon == vec.id
                                Button(action: {
                                    updateItem(in: page, at: idx) { $0.icon = vec.id }
                                }) {
                                    Image(systemName: vec.sfSymbol)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(selected ? voidBg : boneCol)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 27)
                                        .background(selected ? signalCol : voidBg)
                                        .cornerRadius(6)
                                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(lineCol, lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                                .help(vec.label)
                            }
                        }
                    }
                    .frame(maxHeight: 122)

                    HStack(spacing: 6) {
                        Button("🖼️ Subir Imagen/Logo...") {
                            pickCustomButtonImage(page: page, idx: idx)
                        }
                        .controlSize(.small)

                        Menu("App Mac...") {
                            ForEach(ui.installedApps, id: \.path) { app in
                                Button(app.name) {
                                    updateItem(in: page, at: idx) {
                                        $0.icon = "app:\(app.path)"
                                        $0.label = app.name
                                    }
                                }
                            }
                        }
                        .controlSize(.small)

                        TextField("#HEX", text: Binding(
                            get: { item.colorOverride },
                            set: { v in updateItem(in: page, at: idx) { $0.colorOverride = v } }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 72)
                    }
                }
            }

            carbonCard(title: "ACCIÓN EN TU MAC") {
                VStack(alignment: .leading, spacing: 10) {
                    Picker("Tipo", selection: Binding(
                        get: { act.type },
                        set: { newType in
                            updateItem(in: page, at: idx) {
                                var a = $0.action ?? PadAction()
                                a.type = newType
                                $0.action = a
                            }
                        }
                    )) {
                        ForEach(ActionType.allCases) { t in
                            Text(t.displayName).tag(t)
                        }
                    }

                    switch act.type {
                    case .keyboardShortcut:
                        ShortcutRecorderView(key: act.key, modifiers: act.modifiers) { newKey, newMods in
                            updateItem(in: page, at: idx) {
                                var a = $0.action ?? PadAction(type: .keyboardShortcut)
                                a.key = newKey; a.modifiers = newMods; $0.action = a
                                $0.subtitle = Self.prettyShortcut(key: newKey, mods: newMods)
                            }
                        }

                        Picker("Vincular a App", selection: Binding(
                            get: { act.targetAppPath },
                            set: { path in
                                updateItem(in: page, at: idx) {
                                    var a = $0.action ?? PadAction(type: .keyboardShortcut)
                                    a.targetAppPath = path
                                    $0.action = a
                                }
                            }
                        )) {
                            Text("App activa en pantalla").tag("")
                            ForEach(ui.installedApps, id: \.path) { app in
                                Text("Enfocar \(app.name)").tag(app.path)
                            }
                        }
                        .font(.system(size: 11))
                        .help("Si eliges ej. PhotoCraft, al tocar la tecla en el iPad enfocará automáticamente PhotoCraft antes de enviar el atajo.")
                    case .mediaControl:
                        Picker("Control", selection: Binding(
                            get: { act.mediaCommand },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.mediaCommand = v; $0.action = a } }
                        )) {
                            ForEach(MediaCommand.allCases) { cmd in Text(cmd.displayName).tag(cmd) }
                        }
                    case .windowSnap:
                        Picker("Posición de Ventana", selection: Binding(
                            get: { act.windowSnapCommand },
                            set: { v in
                                updateItem(in: page, at: idx) {
                                    var a = act; a.windowSnapCommand = v; $0.action = a
                                    $0.label = v.displayName.components(separatedBy: " (").first ?? v.displayName
                                }
                            }
                        )) {
                            ForEach(WindowSnapCommand.allCases) { cmd in Text(cmd.displayName).tag(cmd) }
                        }
                        Text("Coloca la ventana activa al instante mediante Accesibilidad de macOS.")
                            .font(.system(size: 10.5))
                            .foregroundColor(ashCol)
                    case .qbitControl:
                        Picker("Acción qBittorrent", selection: Binding(
                            get: { act.qbitCommand },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.qbitCommand = v; $0.action = a } }
                        )) {
                            ForEach(QBitCommand.allCases) { cmd in Text(cmd.displayName).tag(cmd) }
                        }
                    case .plexControl:
                        Picker("Acción Plex", selection: Binding(
                            get: { act.plexCommand },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.plexCommand = v; $0.action = a } }
                        )) {
                            ForEach(PlexCommand.allCases) { cmd in Text(cmd.displayName).tag(cmd) }
                        }
                    case .obsControl:
                        Picker("Comando OBS", selection: Binding(
                            get: { act.obsCommand },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.obsCommand = v; $0.action = a } }
                        )) {
                            ForEach(OBSCommand.allCases) { cmd in Text(cmd.displayName).tag(cmd) }
                        }
                        if act.obsCommand == .switchScene || act.obsCommand == .toggleSource {
                            HStack {
                                TextField("Nombre de Escena OBS", text: Binding(
                                    get: { act.obsSceneName },
                                    set: { v in updateItem(in: page, at: idx) { var a = act; a.obsSceneName = v; $0.action = a } }
                                ))
                                .textFieldStyle(.roundedBorder)
                                if !store.liveState.obsScenes.isEmpty {
                                    Menu("Escenas...") {
                                        ForEach(store.liveState.obsScenes, id: \.self) { sc in
                                            Button(sc) {
                                                updateItem(in: page, at: idx) {
                                                    var a = act; a.obsSceneName = sc; $0.action = a
                                                    if act.obsCommand == .switchScene { $0.label = sc }
                                                }
                                            }
                                        }
                                    }
                                    .controlSize(.small)
                                }
                            }
                        }
                        if act.obsCommand == .toggleSource {
                            HStack {
                                TextField("Nombre de Fuente (ej. Webcam)", text: Binding(
                                    get: { act.obsSourceName },
                                    set: { v in updateItem(in: page, at: idx) { var a = act; a.obsSourceName = v; $0.action = a } }
                                ))
                                .textFieldStyle(.roundedBorder)
                                if !store.liveState.obsSources.isEmpty {
                                    Menu("Fuentes...") {
                                        ForEach(store.liveState.obsSources) { src in
                                            Button(src.name) {
                                                updateItem(in: page, at: idx) {
                                                    var a = act; a.obsSourceName = src.name; $0.action = a
                                                    $0.label = src.name
                                                }
                                            }
                                        }
                                    }
                                    .controlSize(.small)
                                }
                            }
                        }
                    case .homeAssistant:
                        Picker("Acción Domótica", selection: Binding(
                            get: { act.haOperation },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.haOperation = v; $0.action = a } }
                        )) {
                            ForEach(HomeAssistantOperation.allCases) { op in Text(op.displayName).tag(op) }
                        }
                        HStack {
                            TextField("entity_id (ej. light.salon, switch.mesa)", text: Binding(
                                get: { act.haEntityId },
                                set: { v in updateItem(in: page, at: idx) { var a = act; a.haEntityId = v; $0.action = a } }
                            ))
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11, design: .monospaced))
                            if !store.liveState.haEntities.isEmpty {
                                Menu("Entidades...") {
                                    ForEach(store.liveState.haEntities) { ent in
                                        Button("\(ent.name) (\(ent.entityId))") {
                                            updateItem(in: page, at: idx) {
                                                var a = act; a.haEntityId = ent.entityId; $0.action = a
                                                $0.label = ent.name
                                            }
                                        }
                                    }
                                }
                                .controlSize(.small)
                            }
                        }
                        if act.haOperation == .turnOn {
                            HStack {
                                Text("Brillo: \(act.haBrightnessPct)%")
                                    .font(.system(size: 11, design: .monospaced))
                                Slider(value: Binding(
                                    get: { Double(act.haBrightnessPct) },
                                    set: { v in updateItem(in: page, at: idx) { var a = act; a.haBrightnessPct = Int(v); $0.action = a } }
                                ), in: 5...100)
                            }
                        }
                    case .quickNote:
                        Picker("Guardar en", selection: Binding(
                            get: { act.noteTarget },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.noteTarget = v; $0.action = a } }
                        )) {
                            Text("📒 Notas de Apple (Notes.app)").tag("appleNotes")
                            Text("💎 Obsidian (Markdown en tu bóveda)").tag("obsidian")
                        }
                        TextField("Texto fijo opcional (vacío = abrir hoja de dictado/nota en móvil)", text: Binding(
                            get: { act.text },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.text = v; $0.action = a } }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                    case .midiMessage:
                        Picker("Mensaje MIDI", selection: Binding(
                            get: { act.midiKind },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.midiKind = v; $0.action = a } }
                        )) {
                            Text("🎹 Disparar Nota MIDI (Note On/Off)").tag("note")
                            Text("🎛️ Enviar Control Change (CC)").tag("cc")
                        }
                        HStack(spacing: 8) {
                            Stepper("Canal \(act.midiChannel)", value: Binding(
                                get: { act.midiChannel },
                                set: { v in updateItem(in: page, at: idx) { var a = act; a.midiChannel = v; $0.action = a } }
                            ), in: 1...16)
                            Stepper("\(act.midiKind == "note" ? "Nota" : "CC") \(act.midiNumber)", value: Binding(
                                get: { act.midiNumber },
                                set: { v in
                                    updateItem(in: page, at: idx) {
                                        var a = act; a.midiNumber = v; $0.action = a
                                        $0.subtitle = act.midiKind == "note" ? "NOTA \(v)" : "CC \(v)"
                                    }
                                }
                            ), in: 0...127)
                        }
                        .font(.system(size: 11, design: .monospaced))
                        HStack {
                            Text(act.midiKind == "note" ? "Velocidad: \(act.midiValue)" : "Valor CC: \(act.midiValue)")
                                .font(.system(size: 11, design: .monospaced))
                            Slider(value: Binding(
                                get: { Double(act.midiValue) },
                                set: { v in updateItem(in: page, at: idx) { var a = act; a.midiValue = Int(v); $0.action = a } }
                            ), in: 0...127)
                        }
                        Text("Puerto virtual nativo activo: «Tacto Virtual MIDI» (detectado al instante en Logic Pro, Ableton, GarageBand y DJ apps).")
                            .font(.system(size: 10))
                            .foregroundColor(Color(hex: "#3DDC84"))
                    case .httpWebhook:
                        HStack(spacing: 6) {
                            Picker("Método", selection: Binding(
                                get: { act.webhookMethod },
                                set: { v in updateItem(in: page, at: idx) { var a = act; a.webhookMethod = v; $0.action = a } }
                            )) {
                                Text("POST").tag("POST")
                                Text("GET").tag("GET")
                                Text("PUT").tag("PUT")
                                Text("DELETE").tag("DELETE")
                            }
                            .frame(width: 115)

                            TextField("http://homeassistant.local:8123/api/webhook/...", text: Binding(
                                get: { act.webhookURL },
                                set: { v in updateItem(in: page, at: idx) { var a = act; a.webhookURL = v; $0.action = a } }
                            ))
                            .textFieldStyle(.roundedBorder)
                        }
                        TextField("Cabeceras JSON opcionales, ej. {\"Authorization\":\"Bearer ...\"}", text: Binding(
                            get: { act.webhookHeadersJSON },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.webhookHeadersJSON = v; $0.action = a } }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 10.5, design: .monospaced))
                        TextEditor(text: Binding(
                            get: { act.webhookBody },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.webhookBody = v; $0.action = a } }
                        ))
                        .font(.system(size: 11, design: .monospaced))
                        .frame(height: 54)

                        HStack(spacing: 6) {
                            Button("🗣️ Ej. Alexa Voice Monkey") {
                                updateItem(in: page, at: idx) {
                                    var a = act
                                    a.webhookMethod = "GET"
                                    a.webhookURL = "https://api-v2.voicemonkey.io/trigger?token=TU_TOKEN&device=rutina-alexa"
                                    a.webhookHeadersJSON = ""
                                    a.webhookBody = ""
                                    $0.action = a
                                    $0.label = "Alexa Rutina"
                                    $0.subtitle = "VOICE MONKEY"
                                    $0.icon = "svg:webhook"
                                    $0.colorOverride = "#00CAFF"
                                }
                            }
                            .controlSize(.small)

                            Button("🏠 Ej. HA Webhook") {
                                updateItem(in: page, at: idx) {
                                    var a = act
                                    a.webhookMethod = "POST"
                                    let base = store.config.effectiveHAURL.isEmpty ? "http://homeassistant.local:8123" : store.config.effectiveHAURL
                                    a.webhookURL = "\(base)/api/webhook/tacto_alexa_rutina"
                                    a.webhookHeadersJSON = "{\"Content-Type\":\"application/json\"}"
                                    a.webhookBody = "{\"routine\":\"modo_cine\"}"
                                    $0.action = a
                                    $0.label = "HA Webhook"
                                    $0.subtitle = "ALEXA / HA"
                                    $0.icon = "svg:webhook"
                                    $0.colorOverride = "#3DDC84"
                                }
                            }
                            .controlSize(.small)

                            Spacer()
                            Button("▶ Probar") {
                                MacSystemEngine.shared.executeWebhook(action: act)
                            }
                            .controlSize(.small)
                        }
                    case .launchApp:
                        Picker("Aplicación", selection: Binding(
                            get: { act.appPath },
                            set: { path in
                                let name = ui.installedApps.first(where: { $0.path == path })?.name ?? ""
                                updateItem(in: page, at: idx) {
                                    var a = act; a.appPath = path; a.appName = name; $0.action = a
                                    $0.icon = "app:\(path)"; $0.label = name; $0.subtitle = "APP"
                                }
                            }
                        )) {
                            Text("Elegir App...").tag("")
                            ForEach(ui.installedApps, id: \.path) { app in Text(app.name).tag(app.path) }
                        }
                    case .runShortcut:
                        HStack {
                            Picker("Atajos.app", selection: Binding(
                                get: { act.shortcutName },
                                set: { v in updateItem(in: page, at: idx) { var a = act; a.shortcutName = v; $0.action = a } }
                            )) {
                                Text("Elegir Atajo...").tag("")
                                ForEach(ui.macShortcuts, id: \.self) { s in Text(s).tag(s) }
                            }
                            Button("↻") { refreshSystemLists() }
                                .controlSize(.small)
                                .help("Recargar lista de Shortcuts.app")
                        }
                        TextField("O escribe el nombre del Atajo", text: Binding(
                            get: { act.shortcutName },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.shortcutName = v; $0.action = a } }
                        ))
                        .textFieldStyle(.roundedBorder)
                        TextField("Texto de entrada opcional para el Atajo", text: Binding(
                            get: { act.shortcutInput },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.shortcutInput = v; $0.action = a } }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 10.5))
                    case .switchAudioOutput:
                        Picker("Salida", selection: Binding(
                            get: { act.audioDeviceName },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.audioDeviceName = v; $0.action = a } }
                        )) {
                            Text("Alternar entre todas las salidas").tag("")
                            ForEach(ui.audioDevices, id: \.self) { d in Text(d).tag(d) }
                        }
                    case .systemAction:
                        Picker("Sistema", selection: Binding(
                            get: { act.systemCommand },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.systemCommand = v; $0.action = a } }
                        )) {
                            ForEach(SystemCommand.allCases) { cmd in Text(cmd.displayName).tag(cmd) }
                        }
                    case .openURL:
                        TextField("https://... o ~/Descargas", text: Binding(
                            get: { act.urlOrPath },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.urlOrPath = v; $0.action = a } }
                        ))
                        .textFieldStyle(.roundedBorder)

                        Picker("Abrir en navegador", selection: Binding(
                            get: { act.preferredBrowser },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.preferredBrowser = v; $0.action = a } }
                        )) {
                            Text("Por defecto del sistema").tag("")
                            Text("Safari").tag("Safari")
                            Text("Google Chrome").tag("Google Chrome")
                            Text("Arc").tag("Arc")
                            Text("Brave Browser").tag("Brave Browser")
                            Text("Firefox").tag("Firefox")
                            Text("Microsoft Edge").tag("Microsoft Edge")
                        }
                        .font(.system(size: 11))
                    case .typeText:
                        TextEditor(text: Binding(
                            get: { act.text },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.text = v; $0.action = a } }
                        ))
                        .frame(height: 64)
                    case .shellOrAppleScript:
                        Picker("Motor", selection: Binding(
                            get: { act.scriptKind },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.scriptKind = v; $0.action = a } }
                        )) {
                            Text("AppleScript").tag("applescript")
                            Text("Shell Zsh").tag("shell")
                        }
                        .pickerStyle(.segmented)
                        TextEditor(text: Binding(
                            get: { act.scriptSource },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.scriptSource = v; $0.action = a } }
                        ))
                        .frame(height: 75)
                    case .openPage:
                        Picker("Abrir Página", selection: Binding(
                            get: { act.targetPageId ?? store.config.pages.first!.id },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.targetPageId = v; $0.action = a } }
                        )) {
                            ForEach(store.config.pages) { p in
                                Text("\(p.parentId != nil ? "↳ " : "")\(p.name)").tag(p.id)
                            }
                        }
                    case .multiMacro:
                        Text("\(act.macroSteps.count) pasos configurados")
                            .font(.system(size: 11, design: .monospaced))
                        HStack {
                            Button("+ Atajo ⌘C") {
                                updateItem(in: page, at: idx) {
                                    var a = act; a.macroSteps.append(MacroStep(stepType: "key", key: "c", modifiers: ["cmd"])); $0.action = a
                                }
                            }
                            Button("+ Espera 200ms") {
                                updateItem(in: page, at: idx) {
                                    var a = act; a.macroSteps.append(MacroStep(stepType: "delay", delayMs: 200)); $0.action = a
                                }
                            }
                        }
                    case .goBack:
                        Text("Vuelve a la página superior.")
                            .font(.system(size: 11))
                            .foregroundColor(ashCol)
                    }

                    Divider()

                    // Pro Feature: Botón Sí/No (Stateful Lighting Toggle Key)
                    Toggle("💡 Botón Sí/No (Interruptor con luz de estado)", isOn: Binding(
                        get: { act.isToggleButton },
                        set: { v in updateItem(in: page, at: idx) { var a = act; a.isToggleButton = v; $0.action = a } }
                    ))
                    .font(.system(size: 11.5, weight: .semibold))

                    if act.isToggleButton {
                        HStack(spacing: 6) {
                            TextField("Texto ON", text: Binding(
                                get: { act.toggleOnLabel },
                                set: { v in updateItem(in: page, at: idx) { var a = act; a.toggleOnLabel = v; $0.action = a } }
                            ))
                            .textFieldStyle(.roundedBorder)
                            TextField("Texto OFF", text: Binding(
                                get: { act.toggleOffLabel },
                                set: { v in updateItem(in: page, at: idx) { var a = act; a.toggleOffLabel = v; $0.action = a } }
                            ))
                            .textFieldStyle(.roundedBorder)
                        }
                        TextField("Atajo de Atajos.app al Apagar (opcional)", text: Binding(
                            get: { act.offShortcutName },
                            set: { v in updateItem(in: page, at: idx) { var a = act; a.offShortcutName = v; $0.action = a } }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 10.5))
                    }

                    Divider()

                    // v1.2.0 Live Keycap Telemetry Badge Picker
                    Picker("📡 Estado en vivo en la tecla", selection: Binding(
                        get: { item.effectiveLiveBadgeMode },
                        set: { v in updateItem(in: page, at: idx) { $0.effectiveLiveBadgeMode = v } }
                    )) {
                        ForEach(LiveKeyBadgeMode.allCases) { m in
                            Text(m.displayName).tag(m)
                        }
                    }
                    .font(.system(size: 11))

                    Divider()

                    // v1.2.0 Extra #1: Dual Action per Button (Short Tap vs Hold 0.6s)
                    Toggle("⏱️ Doble acción al mantener pulsado (0,6 s)", isOn: Binding(
                        get: { item.holdAction != nil },
                        set: { enabled in
                            updateItem(in: page, at: idx) {
                                if enabled {
                                    if $0.holdAction == nil {
                                        var ha = PadAction(type: .switchAudioOutput)
                                        ha.audioDeviceName = ""
                                        $0.holdAction = ha
                                    }
                                } else {
                                    $0.holdAction = nil
                                    $0.holdLabel = nil
                                }
                            }
                        }
                    ))
                    .font(.system(size: 11.5, weight: .semibold))

                    if let holdAct = item.holdAction {
                        VStack(alignment: .leading, spacing: 7) {
                            TextField("Etiqueta acción larga (ej. Cambiar salida / Vaciar)", text: Binding(
                                get: { item.effectiveHoldLabel },
                                set: { v in updateItem(in: page, at: idx) { $0.effectiveHoldLabel = v } }
                            ))
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11))

                            Picker("Al mantener", selection: Binding(
                                get: { holdAct.type },
                                set: { nt in
                                    updateItem(in: page, at: idx) {
                                        var ha = $0.holdAction ?? PadAction()
                                        ha.type = nt
                                        $0.holdAction = ha
                                    }
                                }
                            )) {
                                ForEach(ActionType.allCases.filter { $0 != .openPage && $0 != .goBack && $0 != .multiMacro }) { t in
                                    Text(t.displayName).tag(t)
                                }
                            }
                            .font(.system(size: 11))

                            switch holdAct.type {
                            case .keyboardShortcut:
                                ShortcutRecorderView(key: holdAct.key, modifiers: holdAct.modifiers) { nk, nm in
                                    updateItem(in: page, at: idx) {
                                        var ha = holdAct; ha.key = nk; ha.modifiers = nm; $0.holdAction = ha
                                    }
                                }
                            case .mediaControl:
                                Picker("Multimedia", selection: Binding(
                                    get: { holdAct.mediaCommand },
                                    set: { v in updateItem(in: page, at: idx) { var ha = holdAct; ha.mediaCommand = v; $0.holdAction = ha } }
                                )) {
                                    ForEach(MediaCommand.allCases) { c in Text(c.displayName).tag(c) }
                                }
                            case .systemAction:
                                Picker("Sistema", selection: Binding(
                                    get: { holdAct.systemCommand },
                                    set: { v in updateItem(in: page, at: idx) { var ha = holdAct; ha.systemCommand = v; $0.holdAction = ha } }
                                )) {
                                    ForEach(SystemCommand.allCases) { c in Text(c.displayName).tag(c) }
                                }
                            case .switchAudioOutput:
                                Picker("Salida", selection: Binding(
                                    get: { holdAct.audioDeviceName },
                                    set: { v in updateItem(in: page, at: idx) { var ha = holdAct; ha.audioDeviceName = v; $0.holdAction = ha } }
                                )) {
                                    Text("Siguiente salida disponible").tag("")
                                    ForEach(ui.audioDevices, id: \.self) { d in Text(d).tag(d) }
                                }
                            case .runShortcut:
                                Picker("Atajo Siri", selection: Binding(
                                    get: { holdAct.shortcutName },
                                    set: { v in updateItem(in: page, at: idx) { var ha = holdAct; ha.shortcutName = v; $0.holdAction = ha } }
                                )) {
                                    Text("Elegir Atajo...").tag("")
                                    ForEach(ui.macShortcuts, id: \.self) { s in Text(s).tag(s) }
                                }
                            case .quickNote:
                                Picker("Guardar en", selection: Binding(
                                    get: { holdAct.noteTarget },
                                    set: { v in updateItem(in: page, at: idx) { var ha = holdAct; ha.noteTarget = v; $0.holdAction = ha } }
                                )) {
                                    Text("Notas de Apple").tag("appleNotes")
                                    Text("Obsidian").tag("obsidian")
                                }
                            case .launchApp:
                                Picker("Abrir App", selection: Binding(
                                    get: { holdAct.appPath },
                                    set: { p in
                                        let n = ui.installedApps.first(where: { $0.path == p })?.name ?? ""
                                        updateItem(in: page, at: idx) { var ha = holdAct; ha.appPath = p; ha.appName = n; $0.holdAction = ha }
                                    }
                                )) {
                                    Text("Elegir App...").tag("")
                                    ForEach(ui.installedApps, id: \.path) { app in Text(app.name).tag(app.path) }
                                }
                            case .obsControl:
                                Picker("OBS", selection: Binding(
                                    get: { holdAct.obsCommand },
                                    set: { v in updateItem(in: page, at: idx) { var ha = holdAct; ha.obsCommand = v; $0.holdAction = ha } }
                                )) {
                                    ForEach(OBSCommand.allCases) { c in Text(c.displayName).tag(c) }
                                }
                            case .homeAssistant:
                                TextField("entity_id", text: Binding(
                                    get: { holdAct.haEntityId },
                                    set: { v in updateItem(in: page, at: idx) { var ha = holdAct; ha.haEntityId = v; $0.holdAction = ha } }
                                ))
                                .textFieldStyle(.roundedBorder)
                            default:
                                TextField("URL / Texto / Valor", text: Binding(
                                    get: { holdAct.urlOrPath.isEmpty ? holdAct.text : holdAct.urlOrPath },
                                    set: { v in updateItem(in: page, at: idx) { var ha = holdAct; ha.urlOrPath = v; ha.text = v; $0.holdAction = ha } }
                                ))
                                .textFieldStyle(.roundedBorder)
                            }
                        }
                        .padding(8)
                        .background(voidBg)
                        .cornerRadius(8)
                    }
                }
            }
        }
    }

    private func visualWidgetInspector(page: PadPage, idx: Int, item: PadItem) -> some View {
        let w = item.widget ?? WidgetConfig(type: .clock)
        return carbonCard(title: "CONFIGURACIÓN DEL WIDGET") {
            VStack(alignment: .leading, spacing: 10) {
                Picker("Widget", selection: Binding(
                    get: { w.type },
                    set: { newType in
                        updateItem(in: page, at: idx) {
                            var nw = $0.widget ?? WidgetConfig(type: newType)
                            nw.type = newType; $0.widget = nw; $0.label = newType.displayName
                        }
                    }
                )) {
                    ForEach(WidgetType.allCases) { wt in Text(wt.displayName).tag(wt) }
                }

                switch w.type {
                case .clock:
                    Picker("Estilo visual", selection: Binding(
                        get: { w.visualStyle },
                        set: { v in updateItem(in: page, at: idx) { var nw = w; nw.visualStyle = v; $0.widget = nw } }
                    )) {
                        Text("Digital Matriz / Tema").tag("default")
                        Text("Reloj Analógico de Agujas").tag("analog")
                    }
                    Toggle("Formato 24 horas", isOn: Binding(get: { w.use24Hour }, set: { v in updateItem(in: page, at: idx) { var nw = w; nw.use24Hour = v; $0.widget = nw } }))
                    Toggle("Mostrar segundos", isOn: Binding(get: { w.showSeconds }, set: { v in updateItem(in: page, at: idx) { var nw = w; nw.showSeconds = v; $0.widget = nw } }))
                    Toggle("Mostrar fecha", isOn: Binding(get: { w.showDate }, set: { v in updateItem(in: page, at: idx) { var nw = w; nw.showDate = v; $0.widget = nw } }))

                case .weather:
                    HStack {
                        Image(systemName: weatherSFSymbol(for: store.liveState.weatherIconCode))
                            .symbolRenderingMode(.multicolor)
                            .font(.system(size: 22))
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(store.liveState.weatherCity): \(Int(round(store.liveState.weatherTemp)))° (\(store.liveState.weatherCondition))")
                                .font(.system(size: 12, weight: .bold))
                            Text("Máx \(Int(round(store.liveState.weatherTempMax)))° · Mín \(Int(round(store.liveState.weatherTempMin)))° · Humedad \(store.liveState.weatherHumidity)%")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(ashCol)
                        }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(voidBg)
                    .cornerRadius(8)

                    Toggle("📍 Detectar mi ciudad automáticamente", isOn: Binding(
                        get: { w.weatherAutoLocate },
                        set: { autoOn in
                            updateItem(in: page, at: idx) {
                                var nw = w; nw.weatherAutoLocate = autoOn; $0.widget = nw
                            }
                            if autoOn {
                                MacSystemEngine.shared.resolveAutoLocationIfNeeded()
                            }
                        }
                    ))
                    .font(.system(size: 11.5, weight: .semibold))

                    HStack(spacing: 6) {
                        TextField("Buscar cualquier ciudad (ej. Sevilla, Valencia...)", text: $ui.citySearchDraft)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11))
                        Button("Buscar") {
                            let query = ui.citySearchDraft
                            ui.citySearchStatus = "Buscando \(query)..."
                            MacSystemEngine.shared.geocodeCity(name: query) { found in
                                if let f = found {
                                    updateItem(in: page, at: idx) {
                                        var nw = w
                                        nw.weatherAutoLocate = false
                                        nw.weatherCity = f.city
                                        nw.weatherLatitude = f.lat
                                        nw.weatherLongitude = f.lon
                                        $0.widget = nw
                                    }
                                    ui.citySearchStatus = "✓ \(f.city) (\(f.country)) actualizado en vivo"
                                } else {
                                    ui.citySearchStatus = "No se encontró esa ciudad"
                                }
                            }
                        }
                        .controlSize(.small)
                    }
                    if !ui.citySearchStatus.isEmpty {
                        Text(ui.citySearchStatus)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(signalCol)
                    }
                    Toggle("Usar Fahrenheit (°F)", isOn: Binding(
                        get: { w.useFahrenheit },
                        set: { v in updateItem(in: page, at: idx) { var nw = w; nw.useFahrenheit = v; $0.widget = nw } }
                    ))
                    .font(.system(size: 11))

                case .worldClock:
                    ForEach(Array(w.worldClocks.enumerated()), id: \.element.id) { cIdx, entry in
                        HStack {
                            Text(entry.label).font(.system(size: 11.5, weight: .bold))
                            Spacer()
                            Text(entry.timeZoneId).font(.system(size: 10, design: .monospaced)).foregroundColor(ashCol)
                            if w.worldClocks.count > 1 {
                                Button(action: {
                                    updateItem(in: page, at: idx) {
                                        var nw = w; nw.worldClocks.remove(at: cIdx); $0.widget = nw
                                    }
                                }) { Image(systemName: "xmark.circle.fill") }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    Menu("+ Añadir Ciudad Mundial") {
                        ForEach([
                            ("Madrid", "Europe/Madrid"),
                            ("Canarias", "Atlantic/Canary"),
                            ("Londres", "Europe/London"),
                            ("Nueva York", "America/New_York"),
                            ("Los Ángeles", "America/Los_Angeles"),
                            ("CDMX", "America/Mexico_City"),
                            ("Bogotá", "America/Bogota"),
                            ("Buenos Aires", "America/Argentina/Buenos_Aires"),
                            ("Tokio", "Asia/Tokyo"),
                            ("Seúl", "Asia/Seoul"),
                            ("Sídney", "Australia/Sydney"),
                            ("UTC", "UTC")
                        ], id: \.0) { cityPair in
                            Button("\(cityPair.0) (\(cityPair.1))") {
                                updateItem(in: page, at: idx) {
                                    var nw = w
                                    nw.worldClocks.append(WorldClockEntry(label: cityPair.0, timeZoneId: cityPair.1))
                                    $0.widget = nw
                                }
                            }
                        }
                    }

                case .numpad:
                    Toggle("Incluir operadores (+ − * / TAB)", isOn: Binding(get: { w.numpadIncludeOperators }, set: { v in updateItem(in: page, at: idx) { var nw = w; nw.numpadIncludeOperators = v; $0.widget = nw } }))
                case .pomodoro:
                    Stepper("Foco: \(w.pomodoroWorkMinutes) min", value: Binding(get: { w.pomodoroWorkMinutes }, set: { m in updateItem(in: page, at: idx) { var nw = w; nw.pomodoroWorkMinutes = m; $0.widget = nw } }), in: 5...90)
                    Stepper("Descanso: \(w.pomodoroBreakMinutes) min", value: Binding(get: { w.pomodoroBreakMinutes }, set: { m in updateItem(in: page, at: idx) { var nw = w; nw.pomodoroBreakMinutes = m; $0.widget = nw } }), in: 1...30)
                case .photoSlideshow:
                    Button("Elegir Carpeta de Fotos del Mac...") { pickSlideshowFolder() }
                    case .rotaryDial:
                    Picker("Función del Dial", selection: Binding(
                        get: { w.effectiveDialMode },
                        set: { v in updateItem(in: page, at: idx) { var nw = w; nw.effectiveDialMode = v; $0.widget = nw } }
                    )) {
                        Text("Tamaño Pincel [ / ] (PhotoCraft / Affinity)").tag("brush")
                        Text("Zoom ⌘+ / ⌘−").tag("zoom")
                        Text("Volumen Maestro").tag("volume")
                        Text("Fotograma ← / → (Vídeo)").tag("scrub")
                        Text("Scroll Vertical Suave").tag("scroll")
                        Text("🎹 Modulación CoreMIDI (CC 1)").tag("midi")
                        Text("Atajo Personalizado Izq/Der").tag("custom")
                    }
                    Picker("App Destino", selection: Binding(
                        get: { w.effectiveDialTargetApp },
                        set: { v in updateItem(in: page, at: idx) { var nw = w; nw.effectiveDialTargetApp = v; $0.widget = nw } }
                    )) {
                        Text("App activa en pantalla").tag("")
                        ForEach(ui.installedApps, id: \.path) { app in
                            Text(app.name).tag(app.path)
                        }
                    }
                    if w.effectiveDialMode == "custom" {
                        HStack {
                            TextField("Tecla giro ↺ (ej. [)", text: Binding(
                                get: { w.dialLeftKey ?? "[" },
                                set: { v in updateItem(in: page, at: idx) { var nw = w; nw.dialLeftKey = v; $0.widget = nw } }
                            ))
                            .textFieldStyle(.roundedBorder)
                            TextField("Tecla giro ↻ (ej. ])", text: Binding(
                                get: { w.dialRightKey ?? "]" },
                                set: { v in updateItem(in: page, at: idx) { var nw = w; nw.dialRightKey = v; $0.widget = nw } }
                            ))
                            .textFieldStyle(.roundedBorder)
                        }
                    }
                    Text("En tu móvil o tablet también puedes tocar el centro del dial para cambiar de modo sobre la marcha.")
                        .font(.system(size: 10.5))
                        .foregroundColor(ashCol)
                case .remoteTrackpad:
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Sensibilidad del cursor: \(String(format: "%.1f", w.effectiveTrackpadSensitivity))×")
                            .font(.system(size: 11, design: .monospaced))
                        Slider(value: Binding(
                            get: { w.effectiveTrackpadSensitivity },
                            set: { v in updateItem(in: page, at: idx) { var nw = w; nw.effectiveTrackpadSensitivity = v; $0.widget = nw } }
                        ), in: 0.7...3.0)
                        Text("Desliza 1 dedo para mover ratón, toca para clic, usa 2 dedos o la banda derecha para scroll y ⌨ TEXTO para escribir a distancia.")
                            .font(.system(size: 10.5))
                            .foregroundColor(ashCol)
                    }
                case .clipboardHistory:
                    HStack {
                        Text("\(store.liveState.clipboardItems.count) elementos recientes en memoria.")
                            .font(.system(size: 11))
                            .foregroundColor(ashCol)
                        Spacer()
                        Button("Vaciar") {
                            MacSystemEngine.shared.clearClipboardHistory()
                        }
                        .controlSize(.small)
                    }
                case .screenMirror:
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Monitores detectados en este Mac: \(store.liveState.displayCount)")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        Picker("Monitor inicial", selection: Binding(
                            get: { w.effectiveDefaultDisplay },
                            set: { v in updateItem(in: page, at: idx) { var nw = w; nw.effectiveDefaultDisplay = v; $0.widget = nw } }
                        )) {
                            ForEach(0..<max(2, store.liveState.displayCount), id: \.self) { di in
                                Text("Monitor \(di + 1)").tag(di)
                            }
                        }
                        if !store.liveState.screenCaptureAuthorized {
                            Button("Permitir Grabación de Pantalla en macOS →") {
                                _ = MacSystemEngine.shared.requestScreenCapturePermission()
                            }
                            .controlSize(.small)
                        }
                        Text("Desde el móvil o tablet puedes cambiar entre Monitor 1 y Monitor 2, ampliar a pantalla completa y hacer zoom 1×/2×/3×.")
                            .font(.system(size: 10.5))
                            .foregroundColor(ashCol)
                    }
                case .qbittorrent:
                    Text(store.liveState.qbitOnline
                         ? (store.liveState.qbitAuthRequired ? "⚠️ qBittorrent pide usuario/contraseña (configúralo en pestaña 04 · CONEXIÓN Y AJUSTES)" : "✓ Conectado a qBittorrent (\(store.config.effectiveQBitURL))")
                         : "qBittorrent WebUI en \(store.config.effectiveQBitURL)")
                        .font(.system(size: 11))
                        .foregroundColor(store.liveState.qbitAuthRequired ? signalCol : ashCol)
                case .runningApps:
                    Text("Muestra automáticamente las apps abiertas en macOS (\(store.liveState.runningApps.count) ahora mismo). Toca un icono para traerla al frente o mantén pulsado 0,6 s para ocultarla.")
                        .font(.system(size: 11))
                        .foregroundColor(ashCol)
                case .midiFaderBank:
                    Text("Puerto virtual CoreMIDI «Tacto Virtual MIDI» listo (\(store.liveState.midiReady ? "Activo ✓" : "Iniciando")). Incluye 4 faders continuos CC (1, 7, 11, 74) y botones de disparo MIDI.")
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: "#3DDC84"))
                case .plexNowPlaying:
                    Text(store.liveState.plexOnline
                         ? "✓ Conectado a Plex Server (\(store.liveState.plexLibraryCount) bibliotecas)"
                         : "Plex Media Server en \(store.config.effectivePlexURL)")
                        .font(.system(size: 11))
                        .foregroundColor(ashCol)
                default:
                    Text("Sincronizado en tiempo real con tu Mac. Usa los botones de Tamaño arriba (ej. 1×3 para barra vertical de Volumen o 2×1 horizontal).")
                        .font(.system(size: 11))
                        .foregroundColor(ashCol)
                }
            }
        }
    }

    // MARK: - TAB 02: Illustrated 13-Theme Showcase Gallery + 100% Configurable Custom Theme Builder

    private var illustratedThemesGalleryTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("[02] ● 13 ESTÉTICAS DE SERIE + CONSTRUCTOR 100 % A MEDIDA")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .tracking(1.5)
                            .foregroundColor(signalCol)
                        Text("Trece estilos listos o diseña el tuyo al milímetro.")
                            .font(.system(size: 32, weight: .heavy))
                            .foregroundColor(boneCol)
                    }
                    Spacer()
                    Button(action: { store.config.activeTheme = .custom }) {
                        HStack(spacing: 6) {
                            Image(systemName: "slider.horizontal.3")
                            Text(store.config.activeTheme == .custom ? "● Tema a Medida Activo" : "Usar Constructor 100 % Configurable")
                        }
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundColor(store.config.activeTheme == .custom ? voidBg : boneCol)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(store.config.activeTheme == .custom ? Color(hex: "#2EE6D6") : carbonBg)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color(hex: "#2EE6D6").opacity(0.6), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 20)], spacing: 24) {
                    ForEach(ThemeID.allCases) { theme in
                        let active = store.config.activeTheme == theme
                        VStack(alignment: .leading, spacing: 11) {
                            ThemeMiniIllustration(theme: theme, custom: store.config.customTheme)
                                .frame(height: 176)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(active ? signalCol : Color(hex: "#242422"), lineWidth: active ? 3 : 5)
                                )
                                .shadow(color: active ? signalCol.opacity(0.28) : .black.opacity(0.45), radius: 12)

                            HStack {
                                Text(theme.displayName)
                                    .font(.system(size: 17, weight: .bold))
                                    .foregroundColor(boneCol)
                                Spacer()
                                Text(active ? "● ACTIVO" : "APLICAR")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .tracking(1.1)
                                    .foregroundColor(active ? signalCol : ashCol)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 3)
                                    .overlay(Capsule().stroke(active ? signalCol : lineCol, lineWidth: 1))
                            }

                            Text(theme.tagline)
                                .font(.system(size: 12.5))
                                .foregroundColor(ashCol)
                                .lineLimit(2)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            store.config.activeTheme = theme
                        }
                    }
                }

                // 100% Configurable Custom Theme Builder Card
                carbonCard(title: "🎨 CONSTRUCTOR DE TEMA 100 % CONFIGURABLE (COLORES, TIPOGRAFÍA, CURVATURA, GROSOR, SOMBRA Y LOGO)") {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 18) {
                            HexColorField(title: "Fondo 1", hex: $store.config.customTheme.backgroundColor)
                            HexColorField(title: "Fondo 2", hex: $store.config.customTheme.backgroundSecondary)
                            HexColorField(title: "Tecla", hex: $store.config.customTheme.keyBackground)
                            HexColorField(title: "Borde", hex: $store.config.customTheme.keyBorderColor)
                            HexColorField(title: "Texto", hex: $store.config.customTheme.textColor)
                            HexColorField(title: "Acento", hex: $store.config.customTheme.accentColor)
                        }

                        HStack(spacing: 18) {
                            Picker("Fuente", selection: $store.config.customTheme.fontFamily) {
                                Text("Hanken Sans").tag("system-ui")
                                Text("JetBrains Mono").tag("'JetBrains Mono', monospace")
                                Text("Doto Matriz").tag("'Doto', monospace")
                                Text("Barlow Condensed").tag("'Barlow Condensed', sans-serif")
                                Text("Editorial Serif").tag("Georgia, serif")
                            }
                            .frame(width: 210)

                            VStack(alignment: .leading) {
                                Text("Radio esquinas: \(store.config.customTheme.cornerRadius)px")
                                    .font(.system(size: 11, design: .monospaced))
                                Slider(value: Binding(get: { Double(store.config.customTheme.cornerRadius) }, set: { store.config.customTheme.cornerRadius = Int($0) }), in: 0...48)
                            }
                            VStack(alignment: .leading) {
                                Text("Separación: \(store.config.customTheme.keyGap)px")
                                    .font(.system(size: 11, design: .monospaced))
                                Slider(value: Binding(get: { Double(store.config.customTheme.keyGap) }, set: { store.config.customTheme.keyGap = Int($0) }), in: 4...26)
                            }
                            VStack(alignment: .leading) {
                                Text("Borde: \(store.config.customTheme.borderWidth)px")
                                    .font(.system(size: 11, design: .monospaced))
                                Slider(value: Binding(get: { Double(store.config.customTheme.borderWidth) }, set: { store.config.customTheme.borderWidth = Int($0) }), in: 0...4)
                            }
                            VStack(alignment: .leading) {
                                Text("Sombra: \(Int(round(store.config.customTheme.shadowIntensity * 100)))%")
                                    .font(.system(size: 11, design: .monospaced))
                                Slider(value: $store.config.customTheme.shadowIntensity, in: 0...1.0)
                            }
                        }

                        HStack(spacing: 12) {
                            TextField("Título o Marca en Barra Superior", text: $store.config.customTheme.brandTitle)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 240)
                            Button("Subir Logo PNG...") { pickCustomLogoImage() }
                            if !store.config.customTheme.logoDataURL.isEmpty {
                                Button("Quitar Logo") { store.config.customTheme.logoDataURL = "" }
                            }
                            Spacer()
                            Button(action: { store.config.activeTheme = .custom }) {
                                Text("Activar Tema a Medida →")
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundColor(voidBg)
                                    .padding(.horizontal, 16)
                                    .frame(height: 34)
                                    .background(boneCol)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(28)
        }
    }

    // MARK: - TAB 03: Ready-Made Page Templates Catalog

    private var visualLibrariesGalleryTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("[03] ● CATÁLOGO DE \(LibrariesAndDefaults.allLibraries.count) PLANTILLAS LISTAS PARA AÑADIR")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(1.5)
                        .foregroundColor(signalCol)
                    Text("OBS Studio, CoreMIDI, Apps Abiertas, Domótica, Navegación Web y más.")
                        .font(.system(size: 30, weight: .heavy))
                        .foregroundColor(boneCol)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 16)], spacing: 16) {
                    ForEach(LibrariesAndDefaults.allLibraries) { lib in
                        let installed = lib.isInstalledOnMac
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 10) {
                                if installed,
                                   let png = MacSystemEngine.shared.appIconPNGData(forPath: lib.appPath),
                                   let nsImg = NSImage(data: png) {
                                    Image(nsImage: nsImg)
                                        .resizable()
                                        .frame(width: 36, height: 36)
                                        .cornerRadius(8)
                                } else {
                                    Text(lib.icon)
                                        .font(.system(size: 28))
                                }

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(lib.name)
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundColor(boneCol)
                                    Text(lib.category.uppercased())
                                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                        .tracking(1.1)
                                        .foregroundColor(signalCol)
                                }
                                Spacer()
                                if installed {
                                    Text("● INSTALADA")
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .foregroundColor(Color(hex: "#3DDC84"))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .overlay(Capsule().stroke(Color(hex: "#3DDC84").opacity(0.6), lineWidth: 1))
                                }
                            }

                            Text(lib.description)
                                .font(.system(size: 12.5))
                                .foregroundColor(ashCol)
                                .frame(minHeight: 34, alignment: .topLeading)

                            HStack(spacing: 8) {
                                industrialSmallButton(title: "+ Añadir Página", icon: "plus", accent: true) {
                                    let _ = store.importLibraryPage(lib, parentId: nil)
                                    ui.activeTab = .editor
                                }
                                industrialSmallButton(title: "+ Sub-Carpeta", icon: "folder") {
                                    let parentId = store.selectedPageId ?? store.config.pages.first?.id
                                    let sub = store.importLibraryPage(lib, parentId: parentId)
                                    if let pid = parentId, var parent = store.page(for: pid) {
                                        outer: for r in 0..<parent.rows {
                                            for c in 0..<parent.columns {
                                                if store.isCellOccupied(in: parent, col: c, row: r) == nil {
                                                    parent.items.append(LibrariesAndDefaults.folderButton(col: c, row: r, label: lib.name, subtitle: "DIR ›", icon: "svg:folder", targetPageId: sub.id))
                                                    store.updatePage(parent)
                                                    break outer
                                                }
                                            }
                                        }
                                    }
                                    ui.activeTab = .editor
                                }
                            }
                        }
                        .padding(16)
                        .background(carbonBg)
                        .cornerRadius(16)
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(lineCol, lineWidth: 1))
                    }
                }
            }
            .padding(28)
        }
    }

    // MARK: - TAB 04: Connection, Pairing, Integrations, Security, Backups & Diagnostics

    private var visualPairingAndSettingsTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                // Top Pairing Strip ([01] QR + [02] 6-Digit PIN right at the top!)
                HStack(spacing: 16) {
                    carbonCard(title: "[01] ESCANEA O ABRE EN CUALQUIER NAVEGADOR WEB") {
                        HStack(spacing: 14) {
                            if let qr = store.generateQRCodeImage(for: store.primaryPadURLString()) {
                                Image(nsImage: qr)
                                    .interpolation(.none)
                                    .resizable()
                                    .frame(width: 96, height: 96)
                                    .padding(6)
                                    .background(boneCol)
                                    .cornerRadius(10)
                            }
                            VStack(alignment: .leading, spacing: 6) {
                                Text(store.primaryPadURLString())
                                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                                    .foregroundColor(boneCol)
                                Text(store.bonjourPadURLString())
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundColor(ashCol)
                                Text("Compatible vía web con iPad, iPhone, Android, Windows o Linux sin instalar apps cliente.")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(ashCol)
                            }
                        }
                    }

                    carbonCard(title: "[02] CÓDIGO ÚNICO DE 6 DÍGITOS") {
                        VStack(alignment: .leading, spacing: 10) {
                            let digits = Array(store.pairingPin)
                            HStack(spacing: 6) {
                                ForEach(0..<6, id: \.self) { i in
                                    if i == 3 { Spacer().frame(width: 8) }
                                    Text(i < digits.count ? String(digits[i]) : "0")
                                        .font(.system(size: 28, weight: .heavy, design: .monospaced))
                                        .foregroundColor(boneCol)
                                        .frame(width: 42, height: 54)
                                        .background(voidBg)
                                        .cornerRadius(8)
                                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(lineCol, lineWidth: 1))
                                }
                                Spacer()
                                VStack(spacing: 6) {
                                    industrialSmallButton(title: "Rotar PIN", icon: "arrow.clockwise") {
                                        store.regeneratePin()
                                    }
                                    .frame(width: 125)
                                    industrialSmallButton(title: "Asistente 3 Pasos", icon: "sparkles") {
                                        ui.onboardingStep = 1
                                        ui.showOnboardingWizard = true
                                    }
                                    .frame(width: 125)
                                }
                            }
                            Toggle("Exigir código PIN a dispositivos nuevos", isOn: $store.config.requirePairingPin)
                                .font(.system(size: 12))
                        }
                    }
                }

                carbonCard(title: "[⬆️ ACTUALIZACIONES AUTOMÁTICAS DESDE GITHUB · \(GitHubUpdater.repoOwner)/\(GitHubUpdater.repoName)]") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            Circle()
                                .fill(updater.updateAvailable ? Color(hex: "#3DDC84") : Color(hex: "#2EE6D6"))
                                .frame(width: 8, height: 8)
                            Text("Versión instalada: v\(updater.currentVersion)")
                                .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                                .foregroundColor(boneCol)
                            Text("·")
                                .foregroundColor(ashCol)
                            Text(updater.statusMessage)
                                .font(.system(size: 12))
                                .foregroundColor(updater.updateAvailable ? Color(hex: "#3DDC84") : ashCol)
                                .lineLimit(2)
                            Spacer()
                        }

                        if updater.updateAvailable && !updater.releaseNotes.isEmpty {
                            Text(updater.releaseNotes)
                                .font(.system(size: 11.5))
                                .foregroundColor(boneCol.opacity(0.88))
                                .lineLimit(5)
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(voidBg)
                                .cornerRadius(8)
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(lineCol, lineWidth: 1))
                        }

                        HStack(spacing: 10) {
                            if updater.updateAvailable {
                                Button(action: { updater.installLatestReleaseUpdate() }) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "arrow.down.circle.fill")
                                        Text(updater.isInstalling ? "Instalando..." : "Actualizar a v\(updater.latestVersion) y reiniciar")
                                    }
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(voidBg)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(Color(hex: "#3DDC84"))
                                    .cornerRadius(8)
                                }
                                .buttonStyle(.plain)
                                .disabled(updater.isInstalling)
                            }

                            industrialSmallButton(
                                title: updater.isChecking ? "Buscando..." : "Buscar nueva Release",
                                icon: "arrow.clockwise"
                            ) {
                                updater.checkForUpdates(manual: true)
                            }
                            .frame(width: 190)
                            .disabled(updater.isChecking || updater.isInstalling)

                            industrialSmallButton(
                                title: "Actualizar desde rama main",
                                icon: "hammer.fill"
                            ) {
                                updater.updateFromMainBranchSource()
                            }
                            .frame(width: 230)
                            .disabled(updater.isInstalling)

                            industrialSmallButton(
                                title: "Ver en GitHub ↗",
                                icon: "safari"
                            ) {
                                updater.openGitHubRepository()
                            }
                            .frame(width: 150)

                            Spacer()
                        }

                        Text("Antes de aplicar cualquier actualización, Tacto guarda automáticamente una copia fechada de tus perfiles en ~/Library/Application Support/Tacto/backups/.")
                            .font(.system(size: 11))
                            .foregroundColor(ashCol)
                    }
                }

                carbonCard(title: "[🌐 ACCESO FUERA DE CASA DESDE EL MÓVIL (4G / 5G) · TAILSCALE]") {
                    if let tsURL = store.tailscalePadURLString() {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 16) {
                                if let qr = store.generateQRCodeImage(for: tsURL) {
                                    Image(nsImage: qr)
                                        .interpolation(.none)
                                        .resizable()
                                        .frame(width: 92, height: 92)
                                        .padding(6)
                                        .background(boneCol)
                                        .cornerRadius(10)
                                }
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 7) {
                                        Circle().fill(Color(hex: "#3DDC84")).frame(width: 8, height: 8)
                                        Text("TAILSCALE EN ESTE MAC: CONECTADO" + (store.liveState.tailscalePeerCount > 0 ? " · \(store.liveState.tailscalePeerCount) DISPOSITIVO(S) EN TU RED" : ""))
                                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                                            .foregroundColor(Color(hex: "#3DDC84"))
                                    }
                                    Text(tsURL)
                                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                                        .foregroundColor(boneCol)
                                    if let magic = store.tailscaleMagicURLString() {
                                        Text(magic)
                                            .font(.system(size: 12, design: .monospaced))
                                            .foregroundColor(Color(hex: "#2EE6D6"))
                                    }
                                    if store.liveState.tailscalePeerCount == 0 {
                                        Text("⚠️ Aún no aparece ningún móvil o tablet en tu cuenta de Tailscale. Sigue los 3 pasos de abajo en tu móvil.")
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundColor(Color(hex: "#FFB000"))
                                    }
                                }
                                Spacer()
                                industrialSmallButton(title: "Copiar URL 4G/5G", icon: "doc.on.doc") {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(tsURL, forType: .string)
                                }
                                .frame(width: 155)
                            }

                            VStack(alignment: .leading, spacing: 5) {
                                Text("📱 CÓMO CONECTAR DESDE EL MÓVIL CON DATOS (4G / 5G) FUERA DE CASA — 3 PASOS:")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(Color(hex: "#2EE6D6"))
                                Text("1. Instala también la app gratuita Tailscale en tu móvil o tablet (desde App Store o Google Play).")
                                Text("2. Inicia sesión en el móvil con exactamente la misma cuenta que en este Mac y activa el interruptor VPN («Connected»).")
                                Text("3. Escanea este QR (o abre \(tsURL)) e introduce el PIN de 6 dígitos. Nota: fuera del Wi-Fi de casa la dirección 192.168.x.x no existe; usa siempre esta dirección 100.x.x.x.")
                            }
                            .font(.system(size: 11.5))
                            .foregroundColor(boneCol.opacity(0.9))
                            .padding(11)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(voidBg)
                            .cornerRadius(9)
                            .overlay(RoundedRectangle(cornerRadius: 9).stroke(lineCol, lineWidth: 1))
                        }
                    } else {
                        HStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 7) {
                                    Circle().fill(store.liveState.tailscaleInstalled ? Color(hex: "#FFB000") : ashCol).frame(width: 8, height: 8)
                                    Text(store.liveState.tailscaleInstalled ? "TAILSCALE INSTALADO (FALTA CONECTAR)" : "TAILSCALE AÚN NO DETECTADO EN ESTE MAC")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(store.liveState.tailscaleInstalled ? Color(hex: "#FFB000") : boneCol)
                                }
                                Text("1. Instala Tailscale (gratis) en este Mac mini y en tu móvil iOS/Android con la misma cuenta.\n2. En cuanto se conecte, aquí aparecerá automáticamente tu código QR 4G/5G (100.x.x.x) sin abrir ningún puerto del router.")
                                    .font(.system(size: 12))
                                    .foregroundColor(ashCol)
                            }
                            Spacer()
                            industrialSmallButton(
                                title: store.liveState.tailscaleInstalled ? "Abrir Tailscale →" : "Descargar Tailscale →",
                                icon: "network",
                                accent: true
                            ) {
                                MacSystemEngine.shared.openOrDownloadTailscale()
                            }
                            .frame(width: 205)
                        }
                    }
                }

                carbonCard(title: "DISPOSITIVOS VINCULADOS (\(store.config.pairedDevices.count))") {
                    VStack(alignment: .leading, spacing: 8) {
                        if store.config.pairedDevices.isEmpty {
                            Text("Aún no hay ningún dispositivo vinculado. Abre la dirección web en tu móvil, tablet u ordenador e introduce el código PIN.")
                                .font(.system(size: 12.5))
                                .foregroundColor(ashCol)
                        } else {
                            ForEach(store.config.pairedDevices) { dev in
                                HStack {
                                    Circle().fill(signalCol).frame(width: 8, height: 8)
                                    Text(dev.name).font(.system(size: 13, weight: .bold))
                                    Text("· \(dev.remoteAddress)").font(.system(size: 12, design: .monospaced)).foregroundColor(ashCol)
                                    Spacer()
                                    Button("Revocar") { store.revokeDevice(id: dev.id) }
                                        .foregroundColor(signalCol)
                                }
                                .padding(8)
                                .background(voidBg)
                                .cornerRadius(8)
                            }
                        }
                    }
                }

                carbonCard(title: "[🎬 OBS STUDIO (:4455), HOME ASSISTANT Y CALENDARIO / RECORDATORIOS DE MACOS]") {
                    VStack(alignment: .leading, spacing: 13) {
                        // OBS Studio WebSocket v5
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Toggle("Activar integración OBS Studio (WebSocket v5 + Miniatura en vivo)", isOn: Binding(
                                    get: { store.config.effectiveOBSEnabled },
                                    set: { store.config.effectiveOBSEnabled = $0 }
                                ))
                                .font(.system(size: 12.5, weight: .bold))

                                if store.config.effectiveOBSEnabled {
                                    Circle()
                                        .fill(store.liveState.obsConnected ? Color(hex: "#3DDC84") : (store.liveState.obsAuthFailed ? signalCol : .gray))
                                        .frame(width: 8, height: 8)
                                    Text(store.liveState.obsConnected
                                         ? "· Conectado (\(store.liveState.obsScenes.count) escenas)"
                                         : (store.liveState.obsAuthFailed ? "· Contraseña WebSocket incorrecta" : "· Esperando OBS (:4455)"))
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(store.liveState.obsConnected ? Color(hex: "#3DDC84") : ashCol)
                                }
                                Spacer()
                                if store.config.effectiveOBSEnabled && !store.liveState.obsConnected {
                                    Button("⚡ Auto-activar OBS WebSocket (:4455)") {
                                        OBSWebSocketEngine.shared.enableOBSWebSocketAutomatically()
                                    }
                                    .controlSize(.small)
                                }
                                Button(ui.obsTestInFlight ? "Probando..." : "Probar conexión") {
                                    ui.obsTestInFlight = true
                                    ui.obsTestOK = nil
                                    ui.obsTestMessage = "Conectando con OBS WebSocket v5..."
                                    OBSWebSocketEngine.shared.testConnection(config: store.config) { ok, msg in
                                        ui.obsTestInFlight = false
                                        ui.obsTestOK = ok
                                        ui.obsTestMessage = msg
                                    }
                                }
                                .controlSize(.small)
                                .disabled(ui.obsTestInFlight)
                            }
                            if store.config.effectiveOBSEnabled {
                                HStack(spacing: 10) {
                                    TextField("Host (127.0.0.1)", text: Binding(
                                        get: { store.config.effectiveOBSHost },
                                        set: { store.config.effectiveOBSHost = $0 }
                                    ))
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 170)

                                    TextField("Puerto (4455)", value: Binding(
                                        get: { store.config.effectiveOBSPort },
                                        set: { store.config.effectiveOBSPort = $0 }
                                    ), formatter: NumberFormatter())
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 100)

                                    SecureField("Contraseña OBS WebSocket (vacío = auto-leer de macOS)", text: Binding(
                                        get: { store.config.effectiveOBSPassword },
                                        set: { store.config.effectiveOBSPassword = $0 }
                                    ))
                                    .textFieldStyle(.roundedBorder)
                                }
                            }
                            integrationProbeFeedbackBanner(inFlight: ui.obsTestInFlight, ok: ui.obsTestOK, message: ui.obsTestMessage)
                        }

                        Divider()

                        // Home Assistant REST Integration + Alexa Guide & Quick HTTP Webhook Template
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Toggle("Activar integración Home Assistant (Luces, Brillo, Enchufes y Alexa)", isOn: Binding(
                                    get: { store.config.effectiveHAEnabled },
                                    set: { store.config.effectiveHAEnabled = $0 }
                                ))
                                .font(.system(size: 12.5, weight: .bold))

                                if store.config.effectiveHAEnabled {
                                    Circle()
                                        .fill(store.liveState.haOnline ? Color(hex: "#3DDC84") : .gray)
                                        .frame(width: 8, height: 8)
                                    Text(store.liveState.haOnline
                                         ? "· Conectado (\(store.liveState.haEntities.count) entidades)"
                                         : "· Introduce URL y Long-Lived Token")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(store.liveState.haOnline ? Color(hex: "#3DDC84") : ashCol)
                                }
                                Spacer()
                                Button(ui.haTestInFlight ? "Probando..." : "Probar conexión") {
                                    ui.haTestInFlight = true
                                    ui.haTestOK = nil
                                    ui.haTestMessage = "Verificando Bearer token en Home Assistant..."
                                    HomeAssistantEngine.shared.testConnection(config: store.config) { ok, msg in
                                        ui.haTestInFlight = false
                                        ui.haTestOK = ok
                                        ui.haTestMessage = msg
                                    }
                                }
                                .controlSize(.small)
                                .disabled(ui.haTestInFlight)
                            }
                            if store.config.effectiveHAEnabled {
                                HStack(spacing: 10) {
                                    TextField("URL (ej. http://homeassistant.local:8123)", text: Binding(
                                        get: { store.config.effectiveHAURL },
                                        set: { store.config.effectiveHAURL = $0 }
                                    ))
                                    .textFieldStyle(.roundedBorder)

                                    SecureField("Token de Acceso de Larga Duración (Perfil Home Assistant)", text: Binding(
                                        get: { store.config.effectiveHAToken },
                                        set: { store.config.effectiveHAToken = $0 }
                                    ))
                                    .textFieldStyle(.roundedBorder)
                                }
                            }
                            integrationProbeFeedbackBanner(inFlight: ui.haTestInFlight, ok: ui.haTestOK, message: ui.haTestMessage)

                            // Practical Alexa (Home Assistant + HTTP Webhook) Integration Note & Quick Example Buttons
                            VStack(alignment: .leading, spacing: 7) {
                                HStack(spacing: 6) {
                                    Image(systemName: "waveform.badge.mic")
                                        .foregroundColor(Color(hex: "#00CAFF"))
                                    Text("Alexa (Rutinas, Voz y Webhooks HTTP):")
                                        .font(.system(size: 11.5, weight: .bold))
                                        .foregroundColor(boneCol)
                                }
                                Text("• Vía Home Assistant: expón tus rutinas o avisos de voz con Alexa Media Player (`alexa_media` / `script.*` / `scene.*`) y dispáralos con un botón de tipo «Home Assistant».\n• Vía Webhook HTTP (`httpWebhook`): lanza cualquier rutina de Alexa sin instalar nada extra usando Voice Monkey (`https://api-v2.voicemonkey.io/trigger?...`), un Webhook de HA (`/api/webhook/...`) o TriggerCMD.")
                                    .font(.system(size: 11))
                                    .foregroundColor(ashCol)
                                    .fixedSize(horizontal: false, vertical: true)

                                HStack(spacing: 10) {
                                    Button("+ Botón ejemplo Webhook HTTP (Alexa)") {
                                        _ = store.addQuickAlexaWebhookExampleButton()
                                        ui.activeTab = .editor
                                        MacSystemEngine.shared.emitToast("🗣️ Botón de ejemplo Webhook Alexa añadido — edita su URL en el inspector")
                                    }
                                    .controlSize(.small)

                                    Button("🗣️ Instalar plantilla Alexa & Webhooks (10 controles)") {
                                        _ = store.importLibraryPage(LibrariesAndDefaults.alexaWebhookLibrary)
                                        ui.activeTab = .editor
                                        MacSystemEngine.shared.emitToast("🗣️ Plantilla «Alexa & Webhooks» añadida al panel")
                                    }
                                    .controlSize(.small)
                                }
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(voidBg.opacity(0.85))
                            .cornerRadius(9)
                            .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color(hex: "#00CAFF").opacity(0.32), lineWidth: 1))
                        }

                        Divider()

                        // Native macOS EventKit Calendar & Reminders Status
                        HStack(spacing: 16) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(store.liveState.calendarAuthState == "authorized" ? Color(hex: "#3DDC84") : Color(hex: "#FFB000"))
                                    .frame(width: 8, height: 8)
                                Text("Calendario macOS: \(store.liveState.calendarAuthState == "authorized" ? "Conectado (\(store.liveState.calendarEvents.count) citas)" : "Sin autorizar aún")")
                                    .font(.system(size: 11.5, weight: .semibold))
                                if store.liveState.calendarAuthState != "authorized" {
                                    Button("Permitir Calendario") {
                                        MacAgendaEngine.shared.requestCalendarPermissionExplicitly()
                                    }
                                    .controlSize(.small)
                                }
                            }
                            Spacer()
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(store.liveState.remindersAuthState == "authorized" ? Color(hex: "#3DDC84") : Color(hex: "#FFB000"))
                                    .frame(width: 8, height: 8)
                                Text("Recordatorios macOS: \(store.liveState.remindersAuthState == "authorized" ? "Conectado (\(store.liveState.reminderItems.count) pendientes)" : "Sin autorizar aún")")
                                    .font(.system(size: 11.5, weight: .semibold))
                                if store.liveState.remindersAuthState != "authorized" {
                                    Button("Permitir Recordatorios") {
                                        MacAgendaEngine.shared.requestRemindersPermissionExplicitly()
                                    }
                                    .controlSize(.small)
                                }
                            }
                        }
                    }
                }

                carbonCard(title: "PERMISOS DE MACOS, MONITOR EN VIVO, QBITTORRENT (:8080) Y PLEX (:32400)") {
                    VStack(alignment: .leading, spacing: 14) {
                        // Accessibility Permission Row (Required for Trackpad, Shortcuts & Window Snapper)
                        HStack {
                            Circle()
                                .fill(store.liveState.accessibilityTrusted ? Color(hex: "#3DDC84") : signalCol)
                                .frame(width: 8, height: 8)
                            Text("Permiso de Accesibilidad (Trackpad, Atajos y Ventanas):")
                                .font(.system(size: 12, weight: .bold))
                            Text(store.liveState.accessibilityTrusted
                                 ? "Activo ✓"
                                 : "Pendiente — si Tacto ya sale marcado en Ajustes, apágalo y vuélvelo a encender")
                                .font(.system(size: 11.5))
                                .foregroundColor(store.liveState.accessibilityTrusted ? Color(hex: "#3DDC84") : signalCol)
                            Spacer()
                            if !store.liveState.accessibilityTrusted {
                                Button("Abrir Accesibilidad →") {
                                    MacSystemEngine.shared.openAccessibilitySettings()
                                }
                                .controlSize(.small)
                            }
                        }

                        // Live Multi-Monitor Screen Capture Status
                        HStack {
                            Circle()
                                .fill(store.liveState.screenCaptureAuthorized ? Color(hex: "#3DDC84") : signalCol)
                                .frame(width: 8, height: 8)
                            Text("Grabación de Pantalla (\(store.liveState.displayCount) monitores detectados):")
                                .font(.system(size: 12, weight: .bold))
                            Text(store.liveState.screenCaptureAuthorized ? "Activo ✓ (ScreenCaptureKit)" : "Requiere activar Grabación de Pantalla para Tacto en Ajustes del Sistema")
                                .font(.system(size: 11.5))
                                .foregroundColor(store.liveState.screenCaptureAuthorized ? Color(hex: "#3DDC84") : ashCol)
                            Spacer()
                            if !store.liveState.screenCaptureAuthorized {
                                Button("Abrir Grabación de Pantalla →") {
                                    _ = MacSystemEngine.shared.requestScreenCapturePermission()
                                }
                                .controlSize(.small)
                            }
                        }

                        Divider()

                        // qBittorrent API Settings (Optional Module Toggle)
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Toggle("Activar integración qBittorrent", isOn: Binding(
                                    get: { store.config.effectiveQBitEnabled },
                                    set: { store.config.effectiveQBitEnabled = $0 }
                                ))
                                .font(.system(size: 12.5, weight: .bold))

                                if store.config.effectiveQBitEnabled {
                                    Circle()
                                        .fill((store.liveState.qbitOnline && !store.liveState.qbitAuthRequired) ? Color(hex: "#3DDC84") : (store.liveState.qbitAuthRequired ? Color(hex: "#FFB000") : .gray))
                                        .frame(width: 8, height: 8)
                                    Text(store.liveState.qbitOnline
                                         ? (store.liveState.qbitAuthRequired ? "· Introduce usuario y contraseña de WebUI" : "· Conectado en vivo (\(store.liveState.qbitTorrents.count) torrents)")
                                         : "· Sin conexión")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(store.liveState.qbitAuthRequired ? Color(hex: "#FFB000") : ashCol)
                                }
                                Spacer()
                                if store.config.effectiveQBitEnabled && !store.liveState.qbitOnline {
                                    Button("⚡ Activar WebUI en qBittorrent (:8080)") {
                                        MacSystemEngine.shared.enableQBittorrentWebUIAutomatically()
                                    }
                                    .controlSize(.small)
                                }
                                Button(ui.qbitTestInFlight ? "Probando..." : "Probar conexión") {
                                    ui.qbitTestInFlight = true
                                    ui.qbitTestOK = nil
                                    ui.qbitTestMessage = "Verificando login en qBittorrent API v2..."
                                    MacSystemEngine.shared.testQBittorrentConnection(config: store.config) { ok, msg in
                                        ui.qbitTestInFlight = false
                                        ui.qbitTestOK = ok
                                        ui.qbitTestMessage = msg
                                    }
                                }
                                .controlSize(.small)
                                .disabled(ui.qbitTestInFlight)
                            }

                            if store.config.effectiveQBitEnabled {
                                HStack(spacing: 10) {
                                    TextField("URL (http://127.0.0.1:8080)", text: Binding(
                                        get: { store.config.effectiveQBitURL },
                                        set: { store.config.effectiveQBitURL = $0 }
                                    ))
                                    .textFieldStyle(.roundedBorder)

                                    TextField("Usuario WebUI", text: Binding(
                                        get: { store.config.effectiveQBitUsername },
                                        set: { store.config.effectiveQBitUsername = $0 }
                                    ))
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 150)

                                    SecureField("Contraseña WebUI", text: Binding(
                                        get: { store.config.effectiveQBitPassword },
                                        set: { store.config.effectiveQBitPassword = $0 }
                                    ))
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 170)
                                }
                            }
                            integrationProbeFeedbackBanner(inFlight: ui.qbitTestInFlight, ok: ui.qbitTestOK, message: ui.qbitTestMessage)
                        }

                        Divider()

                        // Plex Media Server API Settings (Optional Module Toggle)
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Toggle("Activar integración Plex Server", isOn: Binding(
                                    get: { store.config.effectivePlexEnabled },
                                    set: { store.config.effectivePlexEnabled = $0 }
                                ))
                                .font(.system(size: 12.5, weight: .bold))

                                if store.config.effectivePlexEnabled {
                                    Circle()
                                        .fill(store.liveState.plexOnline ? Color(hex: "#FFB000") : .gray)
                                        .frame(width: 8, height: 8)
                                    Text(store.liveState.plexOnline
                                         ? "· En línea (\(store.liveState.plexLibraryCount) bibliotecas · \(store.liveState.plexTokenFound ? "Token auto-detectado ✓" : "Añade X-Plex-Token"))"
                                         : "· Sin conexión en :32400")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(ashCol)
                                }
                                Spacer()
                                if store.config.effectivePlexEnabled {
                                    Button("Escanear Bibliotecas") {
                                        _ = MacSystemEngine.shared.executePlexCommand(.scanAllLibraries, config: store.config)
                                    }
                                    .controlSize(.small)
                                }
                                Button(ui.plexTestInFlight ? "Probando..." : "Probar conexión") {
                                    ui.plexTestInFlight = true
                                    ui.plexTestOK = nil
                                    ui.plexTestMessage = "Verificando X-Plex-Token y sesiones..."
                                    MacSystemEngine.shared.testPlexConnection(config: store.config) { ok, msg in
                                        ui.plexTestInFlight = false
                                        ui.plexTestOK = ok
                                        ui.plexTestMessage = msg
                                    }
                                }
                                .controlSize(.small)
                                .disabled(ui.plexTestInFlight)
                            }

                            if store.config.effectivePlexEnabled {
                                HStack(spacing: 10) {
                                    TextField("URL Plex (http://127.0.0.1:32400)", text: Binding(
                                        get: { store.config.effectivePlexURL },
                                        set: { store.config.effectivePlexURL = $0 }
                                    ))
                                    .textFieldStyle(.roundedBorder)

                                    SecureField("X-Plex-Token (vacío = auto-detectar de macOS)", text: Binding(
                                        get: { store.config.effectivePlexToken },
                                        set: { store.config.effectivePlexToken = $0 }
                                    ))
                                    .textFieldStyle(.roundedBorder)
                                }
                            }
                            integrationProbeFeedbackBanner(inFlight: ui.plexTestInFlight, ok: ui.plexTestOK, message: ui.plexTestMessage)
                        }
                        Divider()

                        // Auto-Bridge qBittorrent -> Plex & Dual-Monitor Cinema Quick Controls
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 22) {
                                Toggle("🔄 Puente automático: al llegar un torrent al 100% en qBittorrent → escanear bibliotecas de Plex", isOn: Binding(
                                    get: { store.config.effectiveAutoScanPlex },
                                    set: { store.config.effectiveAutoScanPlex = $0 }
                                ))
                                .font(.system(size: 11.5, weight: .semibold))

                                Toggle("💤 Apagar monitores al terminar descargas", isOn: Binding(
                                    get: { store.config.effectiveSleepWhenTorrentsDone },
                                    set: { store.config.effectiveSleepWhenTorrentsDone = $0 }
                                ))
                                .font(.system(size: 11.5))
                            }

                            HStack(spacing: 12) {
                                Button(store.liveState.secondMonitorBlackout ? "☀️ Encender 2º Monitor" : "🕶️ Oscurecer 2º Monitor (Cine)") {
                                    MacSystemEngine.shared.toggleSecondMonitorBlackout()
                                }
                                .controlSize(.small)

                                Button(store.liveState.sleepTimerRemainingSec > 0
                                       ? "😴 Sleep Timer (\(store.liveState.sleepTimerRemainingSec / 60)m) · Cambiar"
                                       : "😴 Activar Sleep Timer (30/60/90m)") {
                                    _ = MacSystemEngine.shared.cycleCinemaSleepTimer()
                                }
                                .controlSize(.small)
                            }
                        }
                    }
                }

                carbonCard(title: "[🛡️ SEGURIDAD REFORZADA, PANTALLA ACTIVA EN LAN E IDIOMA MULTI-LANGUAGE]") {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 18) {
                            Picker("🌐 Idioma / Language:", selection: Binding(
                                get: { store.config.effectiveLanguage },
                                set: { store.config.effectiveLanguage = $0 }
                            )) {
                                ForEach(AppLanguage.allCases) { lang in
                                    Text(lang.displayName).tag(lang)
                                }
                            }
                            .frame(width: 280)

                            Picker("🔒 Ámbito de Red:", selection: Binding(
                                get: { store.config.effectiveNetworkScope },
                                set: {
                                    store.config.effectiveNetworkScope = $0
                                    if store.serverRunning { PadWebServer.shared.start() }
                                }
                            )) {
                                ForEach(NetworkSecurityScope.allCases) { sc in
                                    Text(sc.displayName).tag(sc)
                                }
                            }
                            .frame(maxWidth: 460)

                            Spacer()
                        }

                        HStack(spacing: 22) {
                            Toggle("🔆 Mantener pantalla encendida en tablet/móvil (bloqueado automáticamente fuera de tu Wi-Fi local)", isOn: $store.config.keepAwakeOnPad)
                                .font(.system(size: 11.5, weight: .semibold))
                        }

                        HStack(spacing: 22) {
                            Toggle("Permitir botones con scripts AppleScript / Shell", isOn: Binding(
                                get: { store.config.effectiveAllowCustomScripts },
                                set: { store.config.effectiveAllowCustomScripts = $0 }
                            ))
                            .font(.system(size: 11.5))

                            Toggle("Permitir descarga de archivos de usuario (Tacto Drop / Spotlight)", isOn: Binding(
                                get: { store.config.effectiveAllowFileDownloads },
                                set: { store.config.effectiveAllowFileDownloads = $0 }
                            ))
                            .font(.system(size: 11.5))

                            Spacer()

                            Button(action: { store.revokeAllDevices() }) {
                                Text("🚨 Revocar Todos (\(store.config.pairedDevices.count)) y Rotar PIN")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(signalCol)
                                    .cornerRadius(7)
                            }
                            .buttonStyle(.plain)
                        }

                        Text("Protecciones activas de serie: Tokens CSPRNG de 256 bits en tiempo constante · Filtro TCP contra IPs públicas · Protección Anti-CSRF y Anti-DNS-Rebinding (validación estricta de Host y Origin) · Bloqueo de carpetas ocultas (.ssh, .config, ~/Library) · Pantalla activa restringida exclusivamente a tu red local.")
                            .font(.system(size: 10.5))
                            .foregroundColor(Color(hex: "#3DDC84"))
                    }
                }

                carbonCard(title: "AUTOMATIZACIÓN, MODO DOCK, SALVAPANTALLAS «PANTALLA DE SALÓN» Y SONIDO") {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 24) {
                            Toggle("⚡ Auto-Perfil: cambiar página según la app activa en el Mac", isOn: Binding(
                                get: { store.config.effectiveAutoSwitch },
                                set: { store.config.effectiveAutoSwitch = $0 }
                            ))
                            Toggle("📌 Columna Fija Global (Split Deck)", isOn: Binding(
                                get: { store.config.effectivePinnedColumnEnabled },
                                set: { store.config.effectivePinnedColumnEnabled = $0 }
                            ))
                            Toggle("💬 HUD flotante en el Mac al pulsar acciones", isOn: Binding(
                                get: { store.config.effectiveShowMacHUD },
                                set: { store.config.effectiveShowMacHUD = $0 }
                            ))
                        }

                        HStack(spacing: 20) {
                            Picker("Icono en el Dock de macOS:", selection: Binding(
                                get: { store.config.effectiveDockMode },
                                set: { mode in
                                    store.config.effectiveDockMode = mode
                                    store.applyDockVisibilityPolicyNow()
                                }
                            )) {
                                Text("Ocultar del Dock al cerrar Studio (Recomendado)").tag("whenStudioOpen")
                                Text("Mostrar siempre en el Dock").tag("always")
                                Text("Solo en la barra de menús").tag("menuBarOnly")
                            }
                            .frame(width: 440)

                            Toggle("🚀 Abrir Tacto al iniciar sesión en macOS", isOn: Binding(
                                get: { store.launchAtLoginEnabled },
                                set: { store.setLaunchAtLogin($0) }
                            ))

                            Spacer()
                        }

                        HStack(spacing: 20) {
                            Toggle("🌙 Salvapantallas «Pantalla de Salón» (Carátula grande + Reloj + Clima)", isOn: Binding(
                                get: { store.config.effectiveStandbyEnabled },
                                set: { store.config.effectiveStandbyEnabled = $0 }
                            ))
                            Picker("Activar", selection: Binding(
                                get: { store.config.effectiveStandbyTriggerMode },
                                set: { store.config.effectiveStandbyTriggerMode = $0 }
                            )) {
                                Text("Si no tocas la tablet en...").tag("pad")
                                Text("Si el Mac lleva inactivo...").tag("mac")
                            }
                            .frame(width: 235)
                            Stepper("\(store.config.effectiveStandbyMinutes) min", value: Binding(
                                get: { store.config.effectiveStandbyMinutes },
                                set: { store.config.effectiveStandbyMinutes = $0 }
                            ), in: 1...120)
                            .font(.system(size: 12, design: .monospaced))
                        }

                        HStack(spacing: 20) {
                            Toggle("Sonido táctil en tablet", isOn: $store.config.soundFeedbackOnPad)
                            Picker("Switch Sonoro", selection: Binding(
                                get: { store.config.effectiveSoundPack },
                                set: { store.config.effectiveSoundPack = $0 }
                            )) {
                                ForEach(SoundPackID.allCases) { sp in Text(sp.displayName).tag(sp) }
                            }
                            .frame(width: 265)

                            Picker("Transición", selection: $store.config.transitionStyle) {
                                ForEach(TransitionStyle.allCases) { s in Text(s.displayName).tag(s) }
                            }
                            .frame(width: 175)

                            Button("Carpeta Fotos...") { pickSlideshowFolder() }
                        }
                    }
                }

                carbonCard(title: "[📦 PERFILES COMPARTIBLES (ARCHIVO O ENLACE), COPIAS AUTOMÁTICAS Y DIAGNÓSTICO]") {
                    VStack(alignment: .leading, spacing: 13) {
                        HStack(spacing: 10) {
                            industrialSmallButton(title: "Exportar Perfil (.tactoprofile)...", icon: "square.and.arrow.up", accent: true) {
                                exportConfigJSON()
                            }
                            .frame(width: 240)

                            industrialSmallButton(title: "Importar Archivo (Vista Previa)...", icon: "square.and.arrow.down") {
                                importConfigJSON()
                            }
                            .frame(width: 235)

                            industrialSmallButton(title: "Importar desde Enlace URL...", icon: "link") {
                                ui.showURLImportBar.toggle()
                            }
                            .frame(width: 215)

                            Spacer()

                            Menu("🕒 Copias automáticas (\(store.listBackups().count))") {
                                Button("➕ Guardar copia manual ahora") {
                                    if store.createTimestampedBackup(reason: "manual") != nil {
                                        MacSystemEngine.shared.emitToast("🕒 Copia de seguridad guardada")
                                    }
                                }
                                let backups = store.listBackups()
                                if !backups.isEmpty {
                                    Divider()
                                    ForEach(backups, id: \.url.path) { b in
                                        Button("Restaurar \(b.label)") {
                                            if store.restoreBackup(from: b.url) {
                                                MacSystemEngine.shared.emitToast("✓ Restaurada copia: \(b.label)")
                                            }
                                        }
                                    }
                                }
                            }
                            .frame(width: 205)
                        }

                        if ui.showURLImportBar {
                            HStack(spacing: 8) {
                                TextField("Pega enlace https://... a un archivo .tactoprofile.json (ej. GitHub Gist / Raw)", text: $ui.importURLDraft)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 11.5, design: .monospaced))
                                Button(ui.isFetchingProfileURL ? "Descargando..." : "Previsualizar Perfil →") {
                                    fetchProfileURLForPreview()
                                }
                                .disabled(ui.isFetchingProfileURL || ui.importURLDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                            if !ui.importURLStatus.isEmpty {
                                Text(ui.importURLStatus)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(signalCol)
                            }
                        }

                        Divider()

                        HStack(spacing: 10) {
                            industrialSmallButton(title: "Copiar Diagnóstico (Sin datos privados)", icon: "doc.on.clipboard") {
                                let rep = store.generateDiagnosticsReport()
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(rep, forType: .string)
                                MacSystemEngine.shared.emitToast("📋 Informe de diagnóstico copiado al portapapeles")
                            }
                            .frame(width: 280)

                            industrialSmallButton(title: "Guardar Diagnóstico (.txt)...", icon: "stethoscope") {
                                saveDiagnosticsReportToFile()
                            }
                            .frame(width: 215)

                            Spacer()

                            industrialSmallButton(title: "Restaurar Diseño Inicial", icon: "arrow.counterclockwise") {
                                _ = store.createTimestampedBackup(reason: "pre-reset")
                                store.recordUndoSnapshot(tag: "resetDefaults")
                                let savedDevices = store.config.pairedDevices
                                var fresh = LibrariesAndDefaults.createDefaultConfig()
                                fresh.pairedDevices = savedDevices
                                fresh.onboardingCompleted = true
                                store.config = fresh
                                store.selectedPageId = store.config.pages.first?.id
                                MacSystemEngine.shared.emitToast("✨ Diseño inicial restaurado (copia previa guardada)")
                            }
                            .frame(width: 205)
                        }

                        Text("El informe de diagnóstico exporta versión, estado de permisos, CoreMIDI, puertos y módulos activos ocultando automáticamente PINs, tokens, contraseñas, direcciones IP y rutas personales.")
                            .font(.system(size: 10.5))
                            .foregroundColor(ashCol)
                    }
                }
            }
            .padding(28)
        }
    }

    // MARK: - Reusable Industrial Styling Components

    private func carbonCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .tracking(1.3)
                .foregroundColor(ashCol)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(carbonBg)
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(lineCol, lineWidth: 1))
    }

    private func industrialSmallButton(title: String, icon: String, accent: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                Text(title)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .lineLimit(1)
            }
            .foregroundColor(accent ? voidBg : boneCol)
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .background(accent ? boneCol : graphiteBg)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(accent ? boneCol : lineCol, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers & Dialogs

    private func addNewButton(to page: PadPage, col: Int, row: Int) {
        var updated = page
        var act = PadAction(type: .keyboardShortcut)
        act.key = "space"; act.modifiers = ["cmd"]
        let newItem = PadItem(col: col, row: row, kind: .button, label: "Spotlight", subtitle: "⌘SPACE", icon: "svg:search", action: act)
        updated.items.append(newItem)
        store.updatePage(updated)
        store.selectedItemId = newItem.id
    }

    private func addNewSubPageFolder(to page: PadPage, col: Int, row: Int) {
        let subPage = store.addBlankPage(name: "Carpeta", icon: "📁", parentId: page.id)
        store.selectedPageId = page.id
        var updated = page
        let folderBtn = LibrariesAndDefaults.folderButton(col: col, row: row, label: subPage.name, subtitle: "DIR ›", icon: "svg:folder", targetPageId: subPage.id)
        updated.items.append(folderBtn)
        store.updatePage(updated)
        store.selectedItemId = folderBtn.id
    }

    private func addNewWidget(to page: PadPage, col: Int, row: Int, type: WidgetType) {
        var updated = page
        let rec = type.recommendedSpan
        let maxCS = max(1, min(rec.0, page.columns - col))
        let maxRS = max(1, min(rec.1, page.rows - row))
        let newItem = LibrariesAndDefaults.widgetItem(col: col, row: row, colSpan: maxCS, rowSpan: maxRS, type: type)
        updated.items.append(newItem)
        store.updatePage(updated)
        store.selectedItemId = newItem.id
    }

    private func setCity(page: PadPage, idx: Int, w: WidgetConfig, _ name: String, _ lat: Double, _ lon: Double) {
        updateItem(in: page, at: idx) {
            var nw = w; nw.weatherCity = name; nw.weatherLatitude = lat; nw.weatherLongitude = lon; $0.widget = nw
        }
    }

    private func updateItem(in page: PadPage, at index: Int, mutate: (inout PadItem) -> Void) {
        var updated = page
        guard updated.items.indices.contains(index) else { return }
        mutate(&updated.items[index])
        store.updatePage(updated)
    }

    private static func prettyShortcut(key: String, mods: [String]) -> String {
        var out = ""
        let lower = mods.map { $0.lowercased() }
        if lower.contains("ctrl") { out += "⌃" }
        if lower.contains("opt") { out += "⌥" }
        if lower.contains("shift") { out += "⇧" }
        if lower.contains("cmd") { out += "⌘" }
        return out + key.uppercased()
    }

    private func weatherSFSymbol(for code: String) -> String {
        switch code {
        case "sun": return "sun.max.fill"
        case "moon": return "moon.stars.fill"
        case "cloud-sun": return "cloud.sun.fill"
        case "cloud": return "cloud.fill"
        case "fog": return "cloud.fog.fill"
        case "rain": return "cloud.rain.fill"
        case "snow": return "snowflake"
        case "storm": return "cloud.bolt.rain.fill"
        default: return "sun.max.fill"
        }
    }

    private func pickCustomButtonImage(page: PadPage, idx: Int) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url, let img = NSImage(contentsOf: url) {
            let maxDim: CGFloat = 128
            let scale = min(1.0, maxDim / max(1, max(img.size.width, img.size.height)))
            let sz = NSSize(width: max(1, round(img.size.width * scale)), height: max(1, round(img.size.height * scale)))
            let out = NSImage(size: sz)
            out.lockFocus()
            img.draw(in: NSRect(origin: .zero, size: sz))
            out.unlockFocus()
            if let tiff = out.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                let dataURL = "img:data:image/png;base64," + png.base64EncodedString()
                updateItem(in: page, at: idx) {
                    $0.icon = dataURL
                }
            }
        }
    }

    private func pickSlideshowFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true; panel.canChooseFiles = false
        if panel.runModal() == .OK, let url = panel.url { store.config.photoSlideshowFolder = url.path }
    }

    private func pickCustomLogoImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK, let url = panel.url, let img = NSImage(contentsOf: url) {
            let scale = min(1.0, 72.0 / max(1, img.size.height))
            let sz = NSSize(width: round(img.size.width * scale), height: round(img.size.height * scale))
            let out = NSImage(size: sz)
            out.lockFocus(); img.draw(in: NSRect(origin: .zero, size: sz)); out.unlockFocus()
            if let tiff = out.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                store.config.customTheme.logoDataURL = "data:image/png;base64," + png.base64EncodedString()
            }
        }
    }

    private func exportConfigJSON() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Mi-Perfil-Tacto.tactoprofile.json"
        panel.message = "Exporta todos tus paneles, temas y atajos en un solo archivo (sin contraseñas ni tokens locales) para llevarlos a otro Mac en un clic."
        if panel.runModal() == .OK, let url = panel.url,
           let data = store.exportPortableWorkspaceData(includeSecrets: false) {
            try? data.write(to: url, options: .atomic)
            MacSystemEngine.shared.emitToast("📦 Perfil portable exportado: \(url.lastPathComponent)")
        }
    }

    private func exportSinglePagePortable(page: PadPage) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        let safe = page.name.replacingOccurrences(of: "/", with: "-")
        panel.nameFieldStringValue = "Tacto-Pagina-\(safe).tactoprofile.json"
        panel.message = "Exporta únicamente la página «\(page.name)» para compartirla o importarla en otro Mac."
        if panel.runModal() == .OK, let url = panel.url,
           let data = store.exportSinglePagePortableData(pageId: page.id) {
            try? data.write(to: url, options: .atomic)
            MacSystemEngine.shared.emitToast("📦 Página exportada: \(page.name)")
        }
    }

    private func importConfigJSON() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.message = "Selecciona un archivo .tactoprofile.json (espacio completo o página suelta) para previsualizarlo antes de aplicarlo."
        if panel.runModal() == .OK, let url = panel.url,
           let data = try? Data(contentsOf: url) {
            if let preview = store.previewPortableProfileData(data) {
                ui.pendingImportPreview = preview
            } else {
                MacSystemEngine.shared.emitToast("⚠️ El archivo no es un perfil válido de Tacto")
            }
        }
    }

    private func fetchProfileURLForPreview() {
        ui.importURLStatus = ""
        ui.isFetchingProfileURL = true
        store.fetchProfilePreviewFromURL(ui.importURLDraft) { result in
            ui.isFetchingProfileURL = false
            switch result {
            case .success(let preview):
                ui.pendingImportPreview = preview
                ui.importURLStatus = ""
            case .failure(let err):
                ui.importURLStatus = "⚠️ \(err.localizedDescription)"
            }
        }
    }

    private func saveDiagnosticsReportToFile() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = "Tacto-Diagnostico.txt"
        panel.message = "Guarda un informe técnico sin contraseñas, tokens, PINs ni rutas privadas para adjuntarlo en GitHub Issues."
        if panel.runModal() == .OK, let url = panel.url {
            let report = store.generateDiagnosticsReport()
            try? report.write(to: url, atomically: true, encoding: .utf8)
            MacSystemEngine.shared.emitToast("🩺 Diagnóstico guardado: \(url.lastPathComponent)")
        }
    }

    // MARK: - 3-Step First-Run Onboarding Wizard («Modo Solo Funciona») & Profile Import Preview Modal

    private var onboardingWizardOverlay: some View {
        ZStack {
            Color.black.opacity(0.76)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    DotMatrixBrandMark()
                        .frame(width: 28, height: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Bienvenido a Tacto")
                            .font(.system(size: 21, weight: .heavy, design: .rounded))
                            .foregroundColor(boneCol)
                        Text("CONFIGURACIÓN RÁPIDA EN 3 PASOS · PASO \(ui.onboardingStep) DE 3")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "#2EE6D6"))
                    }
                    Spacer()
                    Button("Saltar") {
                        store.config.onboardingCompleted = true
                        ui.showOnboardingWizard = false
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(ashCol)
                }

                // Step Indicator Bar
                HStack(spacing: 8) {
                    ForEach(1...3, id: \.self) { step in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(step <= ui.onboardingStep ? Color(hex: "#2EE6D6") : lineCol)
                            .frame(height: 5)
                    }
                }

                if ui.onboardingStep == 1 {
                    let trusted = store.liveState.accessibilityTrusted || MacSystemEngine.shared.isAccessibilityTrusted(prompt: false)
                    VStack(alignment: .leading, spacing: 14) {
                        Text("1. Activa el permiso de Accesibilidad en macOS")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(boneCol)
                        Text("Permite que Tacto envíe atajos de teclado, mueva el ratón desde el Trackpad remoto y coloque ventanas en mitades al tocar la tablet.")
                            .font(.system(size: 13))
                            .foregroundColor(ashCol)

                        HStack(spacing: 10) {
                            Circle()
                                .fill(trusted ? Color(hex: "#3DDC84") : signalCol)
                                .frame(width: 10, height: 10)
                            Text(trusted ? "✓ Permiso de Accesibilidad concedido y listo" : "Permiso pendiente en Ajustes del Sistema → Privacidad → Accesibilidad")
                                .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                                .foregroundColor(trusted ? Color(hex: "#3DDC84") : boneCol)
                            Spacer()
                            if !trusted {
                                Button("Abrir Accesibilidad →") {
                                    MacSystemEngine.shared.openAccessibilitySettings()
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                        .padding(14)
                        .background(voidBg)
                        .cornerRadius(12)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(trusted ? Color(hex: "#3DDC84").opacity(0.6) : lineCol, lineWidth: 1))
                    }
                } else if ui.onboardingStep == 2 {
                    let hasDevice = !store.config.pairedDevices.isEmpty || store.activeWebSocketCount > 0
                    VStack(alignment: .leading, spacing: 14) {
                        Text("2. Escanea el QR con tu iPad, iPhone o Android")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(boneCol)
                        Text("No necesitas instalar ninguna aplicación en la tablet. Escanea el código con la cámara (en la misma Wi-Fi) e introduce el PIN de 6 dígitos.")
                            .font(.system(size: 13))
                            .foregroundColor(ashCol)

                        HStack(spacing: 18) {
                            if let qr = store.generateQRCodeImage(for: store.primaryPadURLString()) {
                                Image(nsImage: qr)
                                    .interpolation(.none)
                                    .resizable()
                                    .frame(width: 112, height: 112)
                                    .padding(7)
                                    .background(boneCol)
                                    .cornerRadius(12)
                            }
                            VStack(alignment: .leading, spacing: 8) {
                                Text(store.primaryPadURLString())
                                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                                    .foregroundColor(boneCol)
                                Text("PIN DE VINCULACIÓN: \(store.pairingPin)")
                                    .font(.system(size: 22, weight: .heavy, design: .monospaced))
                                    .foregroundColor(Color(hex: "#2EE6D6"))
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(hasDevice ? Color(hex: "#3DDC84") : Color(hex: "#FFB000"))
                                        .frame(width: 8, height: 8)
                                    Text(hasDevice ? "✓ ¡Dispositivo conectado en vivo!" : "Esperando conexión desde el navegador de tu tablet...")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(hasDevice ? Color(hex: "#3DDC84") : ashCol)
                                }
                            }
                            Spacer()
                        }
                        .padding(14)
                        .background(voidBg)
                        .cornerRadius(12)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(hasDevice ? Color(hex: "#3DDC84").opacity(0.6) : lineCol, lineWidth: 1))
                    }
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("3. Elige tu estética inicial y listo")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(boneCol)
                        Text("Puedes cambiar entre los 13 temas o abrir el constructor 100 % a medida en cualquier momento.")
                            .font(.system(size: 13))
                            .foregroundColor(ashCol)

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                            ForEach([ThemeID.obsidian, .cupertino, .capsula, .aluminio, .terracota, .telemetria]) { th in
                                let active = store.config.activeTheme == th
                                let pal = th.previewHexColors
                                Button(action: { store.config.activeTheme = th }) {
                                    HStack(spacing: 8) {
                                        Circle().fill(Color(hex: pal.2)).frame(width: 11, height: 11)
                                        Text(th.displayName)
                                            .font(.system(size: 12.5, weight: .bold))
                                            .foregroundColor(boneCol)
                                            .lineLimit(1)
                                        Spacer()
                                    }
                                    .padding(11)
                                    .background(Color(hex: pal.0))
                                    .cornerRadius(10)
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(active ? Color(hex: "#2EE6D6") : lineCol, lineWidth: active ? 2 : 1))
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Toggle("📌 Activar Columna Fija Global a la izquierda (Micro + Salida Audio + Play)", isOn: Binding(
                            get: { store.config.effectivePinnedColumnEnabled },
                            set: { store.config.effectivePinnedColumnEnabled = $0 }
                        ))
                        .font(.system(size: 12, weight: .semibold))
                    }
                }

                HStack {
                    if ui.onboardingStep > 1 {
                        Button("← Anterior") {
                            ui.onboardingStep -= 1
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(ashCol)
                    }
                    Spacer()
                    Button(action: {
                        if ui.onboardingStep < 3 {
                            ui.onboardingStep += 1
                        } else {
                            store.config.onboardingCompleted = true
                            ui.showOnboardingWizard = false
                        }
                    }) {
                        Text(ui.onboardingStep < 3 ? "Siguiente Paso →" : "¡Empezar a usar Tacto! →")
                            .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                            .foregroundColor(voidBg)
                            .padding(.horizontal, 18)
                            .frame(height: 36)
                            .background(boneCol)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(26)
            .frame(width: 600)
            .background(carbonBg)
            .cornerRadius(20)
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(lineCol, lineWidth: 1.5))
            .shadow(color: .black.opacity(0.75), radius: 30)
        }
    }

    private func profileImportPreviewOverlay(preview: ProfileImportPreview) -> some View {
        ZStack {
            Color.black.opacity(0.76)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("📥 Vista Previa del Perfil Antes de Aplicar")
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundColor(boneCol)
                    Spacer()
                    Button("Cancelar") {
                        ui.pendingImportPreview = nil
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(ashCol)
                }

                Text("\(preview.title) · Origen: \(preview.sourcePlatform.uppercased()) (v\(preview.appVersion)) · \(preview.totalItems) controles en total")
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(Color(hex: "#2EE6D6"))

                if preview.sourcePlatform.lowercased().contains("linux") {
                    Text("🔄 Perfil de Tacto-Linux detectado: los atajos con Ctrl se convertirán automáticamente a ⌘ Command para macOS.")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Color(hex: "#3DDC84"))
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(preview.pageSummaries, id: \.self) { row in
                            Text(row)
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundColor(boneCol)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(voidBg)
                                .cornerRadius(8)
                        }
                    }
                }
                .frame(maxHeight: 200)

                Text("Se guardará automáticamente una copia de seguridad de tu configuración actual antes de importar.")
                    .font(.system(size: 11))
                    .foregroundColor(ashCol)

                HStack(spacing: 10) {
                    Spacer()
                    if preview.kind == "workspace" {
                        industrialSmallButton(title: "+ Añadir Páginas sin Borrar Actuales", icon: "plus.rectangle.on.folder", accent: true) {
                            let msg = store.applyPreviewedProfile(preview, appendPagesOnly: true)
                            ui.pendingImportPreview = nil
                            MacSystemEngine.shared.emitToast("📥 \(msg)")
                        }
                        .frame(width: 280)

                        industrialSmallButton(title: "Reemplazar Espacio Completo", icon: "arrow.triangle.2.circlepath") {
                            let msg = store.applyPreviewedProfile(preview, appendPagesOnly: false)
                            ui.pendingImportPreview = nil
                            MacSystemEngine.shared.emitToast("📥 \(msg)")
                        }
                        .frame(width: 230)
                    } else {
                        industrialSmallButton(title: "+ Añadir Esta Página a Mi Panel", icon: "plus", accent: true) {
                            let msg = store.applyPreviewedProfile(preview, appendPagesOnly: true)
                            ui.pendingImportPreview = nil
                            MacSystemEngine.shared.emitToast("📥 \(msg)")
                        }
                        .frame(width: 260)
                    }
                }
            }
            .padding(24)
            .frame(width: 580)
            .background(carbonBg)
            .cornerRadius(18)
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(lineCol, lineWidth: 1.5))
            .shadow(color: .black.opacity(0.75), radius: 28)
        }
    }

    @ViewBuilder
    private func integrationProbeFeedbackBanner(inFlight: Bool, ok: Bool?, message: String) -> some View {
        if !message.isEmpty {
            let fg: Color = inFlight
                ? Color(hex: "#2EE6D6")
                : ((ok == true) ? Color(hex: "#3DDC84") : Color(hex: "#FF5A43"))
            let prefix = inFlight ? "⏳ " : ((ok == true) ? "✓ " : "✗ ")
            Text(prefix + message)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundColor(fg)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(fg.opacity(0.11))
                .cornerRadius(6)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(fg.opacity(0.32), lineWidth: 1))
        }
    }

    private func themeColors(for theme: ThemeID) -> (bg: Color, key: Color, accent: Color, text: Color) {
        if theme == .custom {
            let ct = store.config.customTheme
            return (Color(hex: ct.backgroundColor), Color(hex: ct.keyBackground), Color(hex: ct.accentColor), Color(hex: ct.textColor))
        }
        let hexes = theme.previewHexColors
        return (Color(hex: hexes.0), Color(hex: hexes.1), Color(hex: hexes.2), Color(hex: hexes.3))
    }
}

// MARK: - Dot-Matrix Background Canvas & Miniature Page Thumbnail

private struct DotMatrixBackdrop: View {
    var spacing: CGFloat = 16
    var dotColor: Color = Color(hex: "#252523")

    var body: some View {
        Canvas { ctx, size in
            let cols = Int(size.width / spacing) + 1
            let rows = Int(size.height / spacing) + 1
            for r in 0..<rows {
                for c in 0..<cols {
                    let rect = CGRect(x: CGFloat(c) * spacing, y: CGFloat(r) * spacing, width: 1.8, height: 1.8)
                    ctx.fill(Path(ellipseIn: rect), with: .color(dotColor))
                }
            }
        }
        .drawingGroup()
        .allowsHitTesting(false)
    }
}

private struct MiniPageThumbnail: View {
    let page: PadPage
    let highlight: Color

    var body: some View {
        GeometryReader { geo in
            let cols = CGFloat(max(1, page.columns))
            let rows = CGFloat(max(1, page.rows))
            let cw = geo.size.width / cols
            let ch = geo.size.height / rows
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(hex: "#0A0A0A"))
                ForEach(page.items) { it in
                    if it.col < page.columns && it.row < page.rows {
                        let w = CGFloat(min(page.columns - it.col, it.colSpan)) * cw - 1.5
                        let h = CGFloat(min(page.rows - it.row, it.rowSpan)) * ch - 1.5
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(it.kind == .widget ? highlight.opacity(0.85) : Color(hex: "#EDEBE4").opacity(0.38))
                            .frame(width: max(2, w), height: max(2, h))
                            .offset(x: CGFloat(it.col) * cw + 0.75, y: CGFloat(it.row) * ch + 0.75)
                    }
                }
            }
        }
    }
}

// MARK: - Rich Miniature Illustrated Previews for All 10 Themes (Tab 02)

private struct ThemeMiniIllustration: View {
    let theme: ThemeID
    let custom: CustomThemeSettings

    var body: some View {
        let pal = theme == .custom
            ? (custom.backgroundColor, custom.keyBackground, custom.accentColor, custom.textColor)
            : theme.previewHexColors

        ZStack {
            Color(hex: pal.0)
            if theme == .obsidian {
                DotMatrixBackdrop(spacing: 8, dotColor: Color(hex: "#202226"))
            }

            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    let mainR: CGFloat = theme == .atelier ? 0 : (theme == .capsula ? 28 : ((theme == .cupertino || theme == .aluminio) ? 20 : 7))
                    let keyR: CGFloat = theme == .atelier ? 0 : (theme == .capsula ? 99 : ((theme == .cupertino || theme == .aluminio) ? 22 : 7))
                    // Main Clock 2x1 Card
                    ZStack(alignment: .bottomLeading) {
                        RoundedRectangle(cornerRadius: mainR, style: .continuous)
                            .fill(clockCardBg)
                            .overlay(RoundedRectangle(cornerRadius: mainR, style: .continuous).stroke(cardStroke, lineWidth: theme == .atelier ? 2 : 1))
                        if theme == .horizonte {
                            Circle()
                                .fill(LinearGradient(colors: [Color(hex: "#FFF6C2"), Color(hex: "#FF8A3D")], startPoint: .top, endPoint: .bottom))
                                .frame(width: 48, height: 48)
                                .offset(x: 45, y: 18)
                        }
                        Text(theme == .fosforo ? "14:32_" : (theme == .atelier ? "14.32" : (theme == .telemetria ? "14:32Z" : "14:32")))
                            .font(.system(size: 26, weight: (theme == .cupertino || theme == .aluminio) ? .semibold : .heavy, design: (theme == .cupertino || theme == .aluminio || theme == .capsula) ? .rounded : .monospaced))
                            .foregroundColor(clockFg)
                            .padding(theme == .capsula ? 12 : 8)
                    }
                    .clipped()

                    // Top-Right Accent Tile
                    ZStack {
                        RoundedRectangle(cornerRadius: keyR, style: .continuous)
                            .fill(topRightBg)
                            .overlay(RoundedRectangle(cornerRadius: keyR, style: .continuous).stroke(cardStroke, lineWidth: theme == .atelier ? 2 : 1))
                        if theme == .telemetria {
                            Circle()
                                .trim(from: 0.15, to: 0.85)
                                .stroke(Color(hex: "#FFB000"), lineWidth: 2)
                                .frame(width: 36, height: 36)
                        } else if theme == .obsidian {
                            Circle().fill(Color(hex: "#FF4D2A")).frame(width: 10, height: 10)
                                .shadow(color: Color(hex: "#FF4D2A"), radius: 5)
                        } else {
                            Text(theme == .solari ? "ESTACIÓN" : "MIC")
                                .font(.system(size: 10, weight: .bold, design: (theme == .cupertino || theme == .aluminio || theme == .capsula) ? .rounded : .monospaced))
                                .foregroundColor(theme == .solari ? .black : ((theme == .cupertino || theme == .aluminio) ? .white : Color(hex: pal.3)))
                        }
                    }
                    .frame(width: 82)
                }

                HStack(spacing: 6) {
                    let botR: CGFloat = theme == .atelier ? 0 : (theme == .capsula ? 99 : ((theme == .cupertino || theme == .aluminio) ? 20 : 7))
                    ForEach(0..<3, id: \.self) { i in
                        ZStack {
                            RoundedRectangle(cornerRadius: botR, style: .continuous)
                                .fill(bottomTileBg(i))
                                .overlay(RoundedRectangle(cornerRadius: botR, style: .continuous).stroke(cardStroke, lineWidth: theme == .atelier ? 2 : 1))
                            if theme == .casete {
                                Circle()
                                    .fill(i == 1 ? Color(hex: "#E2402A") : (i == 2 ? Color(hex: "#F3C02F") : Color(hex: "#4A433B")))
                                    .frame(width: 28, height: 28)
                            } else {
                                Text(["PLAY", "VOL 64", "⌘⇧4"][i])
                                    .font(.system(size: 9.5, weight: .bold, design: (theme == .cupertino || theme == .aluminio || theme == .capsula) ? .rounded : .monospaced))
                                    .foregroundColor((theme == .fosforo && i == 0) ? .black : Color(hex: pal.3))
                            }
                        }
                    }
                }
            }
            .padding(11)
        }
    }

    private var cardStroke: Color {
        switch theme {
        case .atelier: return Color(hex: "#111111")
        case .neontokyo: return Color(hex: "#00F0E0")
        case .fosforo: return Color(hex: "#1D7A35")
        case .telemetria: return Color(hex: "#3A3C34")
        case .cupertino: return Color.white.opacity(0.30)
        case .capsula: return Color(hex: "#A78BFA").opacity(0.60)
        case .aluminio: return Color.black.opacity(0.08)
        default: return Color.white.opacity(0.1)
        }
    }

    private var clockCardBg: Color {
        switch theme {
        case .terracota: return Color(hex: "#F4ECDC")
        case .casete: return Color(hex: "#BAC3AA")
        case .horizonte: return Color(hex: "#C72E8B")
        case .atelier: return Color(hex: "#EFE8D8")
        case .cupertino: return Color.white.opacity(0.15)
        case .aluminio: return Color.white
        default: return Color(hex: theme == .custom ? custom.keyBackground : theme.previewHexColors.1)
        }
    }

    private var clockFg: Color {
        switch theme {
        case .terracota: return Color(hex: "#3B2A1E")
        case .casete: return Color(hex: "#1E241A")
        case .atelier: return Color(hex: "#111111")
        case .valvula: return Color(hex: "#FF8A2A")
        case .aluminio: return Color(hex: "#1D1D1F")
        default: return Color(hex: theme == .custom ? custom.textColor : theme.previewHexColors.3)
        }
    }

    private var topRightBg: Color {
        switch theme {
        case .terracota: return Color(hex: "#D9A441")
        case .atelier: return Color(hex: "#D7261E")
        case .solari: return Color(hex: "#FFCC00")
        case .horizonte: return Color(hex: "#19D3C5")
        case .cupertino: return Color(hex: "#0A84FF")
        case .capsula: return Color(hex: "#FB7185").opacity(0.28)
        case .aluminio: return Color(hex: "#007AFF")
        default: return Color(hex: theme == .custom ? custom.keyBackground : theme.previewHexColors.1)
        }
    }

    private func bottomTileBg(_ i: Int) -> Color {
        switch theme {
        case .terracota: return [Color(hex: "#C7703F"), Color(hex: "#5F7457"), Color(hex: "#F4ECDC")][i]
        case .atelier: return [Color(hex: "#F2B705"), Color(hex: "#1D4FA3"), Color(hex: "#EFE8D8")][i]
        case .fosforo: return i == 0 ? Color(hex: "#33FF66") : Color(hex: "#061609")
        case .valvula: return i == 1 ? Color(hex: "#A88046") : Color(hex: "#1C140E")
        case .horizonte: return [Color(hex: "#FF3D8B"), Color(hex: "#5D23C8"), Color(hex: "#19D3C5")][i]
        case .cupertino: return Color.white.opacity(0.14)
        case .capsula: return [Color(hex: "#34D399").opacity(0.24), Color(hex: "#A78BFA").opacity(0.24), Color(hex: "#38BDF8").opacity(0.24)][i]
        case .aluminio: return Color.white
        default: return Color(hex: theme == .custom ? custom.keyBackground : theme.previewHexColors.1)
        }
    }
}

// MARK: - Live Keyboard Shortcut Recorder & Hex Color Picker

private final class RecorderState: ObservableObject {
    @Published var isRecording = false
    var monitor: Any? = nil
}

private struct ShortcutRecorderView: View {
    let key: String
    let modifiers: [String]
    let onChange: (String, [String]) -> Void
    @StateObject private var rec = RecorderState()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: toggleRecording) {
                HStack {
                    Circle().fill(rec.isRecording ? Color(hex: "#FF3B1F") : Color(hex: "#EDEBE4"))
                        .frame(width: 7, height: 7)
                    Text(rec.isRecording ? "Pulsa tu combinación..." : (key.isEmpty ? "Grabar Atajo" : formatCombo()))
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(Color(hex: "#0A0A0A"))
                .cornerRadius(8)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(rec.isRecording ? Color(hex: "#FF3B1F") : Color(hex: "#282826"), lineWidth: 1))
            }
            .buttonStyle(.plain)

            HStack(spacing: 5) {
                modToggle("⌘", token: "cmd")
                modToggle("⇧", token: "shift")
                modToggle("⌥", token: "opt")
                modToggle("⌃", token: "ctrl")
                TextField("Tecla", text: Binding(get: { key }, set: { onChange($0.lowercased(), modifiers) }))
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11, design: .monospaced))
            }
        }
        .onDisappear { stopRecording() }
    }

    private func modToggle(_ label: String, token: String) -> some View {
        let active = modifiers.contains(token)
        return Button(label) {
            var next = modifiers
            if active { next.removeAll { $0 == token } } else { next.append(token) }
            onChange(key, next)
        }
        .buttonStyle(.plain)
        .font(.system(size: 12, weight: .bold, design: .monospaced))
        .foregroundColor(active ? Color(hex: "#0A0A0A") : Color(hex: "#EDEBE4"))
        .frame(width: 28, height: 26)
        .background(active ? Color(hex: "#EDEBE4") : Color(hex: "#0A0A0A"))
        .cornerRadius(6)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(hex: "#282826"), lineWidth: 1))
    }

    private func formatCombo() -> String {
        var s = ""
        if modifiers.contains("ctrl") { s += "⌃" }
        if modifiers.contains("opt") { s += "⌥" }
        if modifiers.contains("shift") { s += "⇧" }
        if modifiers.contains("cmd") { s += "⌘" }
        return s + key.uppercased()
    }

    private func toggleRecording() {
        if rec.isRecording { stopRecording() }
        else {
            rec.isRecording = true
            rec.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                var mods: [String] = []
                if event.modifierFlags.contains(.command) { mods.append("cmd") }
                if event.modifierFlags.contains(.shift) { mods.append("shift") }
                if event.modifierFlags.contains(.option) { mods.append("opt") }
                if event.modifierFlags.contains(.control) { mods.append("ctrl") }
                let keyName = Self.keyNameFromCode(event.keyCode, chars: event.charactersIgnoringModifiers)
                if !keyName.isEmpty { onChange(keyName, mods) }
                stopRecording()
                return nil
            }
        }
    }

    private func stopRecording() {
        rec.isRecording = false
        if let m = rec.monitor { NSEvent.removeMonitor(m); rec.monitor = nil }
    }

    private static func keyNameFromCode(_ code: UInt16, chars: String?) -> String {
        for (name, c) in MacSystemEngine.keyCodeMap where c == CGKeyCode(code) {
            if !name.hasPrefix("arrow") && name != "enter" && name != "backspace" && name != "escape" {
                return name
            }
        }
        return (chars ?? "").lowercased()
    }
}

private struct HexColorField: View {
    let title: String
    @Binding var hex: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundColor(Color(hex: "#8C8A84"))
            HStack(spacing: 5) {
                ColorPicker("", selection: Binding(
                    get: { Color(hex: hex) },
                    set: { if let h = $0.toHexString() { hex = h } }
                ), supportsOpacity: false)
                .labelsHidden()
                TextField("#000000", text: $hex)
                    .font(.system(size: 11, design: .monospaced))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 76)
            }
        }
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        if cleaned.count == 6 {
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        } else {
            (r, g, b) = (20, 20, 20)
        }
        self.init(.sRGB, red: Double(r) / 255.0, green: Double(g) / 255.0, blue: Double(b) / 255.0, opacity: 1.0)
    }

    func toHexString() -> String? {
        guard let cg = NSColor(self).usingColorSpace(.sRGB) else { return nil }
        return String(format: "#%02X%02X%02X", Int(round(cg.redComponent * 255)), Int(round(cg.greenComponent * 255)), Int(round(cg.blueComponent * 255)))
    }
}
