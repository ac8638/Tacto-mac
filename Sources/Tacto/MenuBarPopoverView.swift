import SwiftUI
import AppKit

// MARK: - Industrial Dot-Matrix Menu Bar Popover (Void #0A0A0A + Bone #EDEBE4 + Signal #FF3B1F)

public final class PopoverUIState: ObservableObject {
    @Published public var showTailscaleQR: Bool = false
    public init() {}
}

public struct MenuBarPopoverView: View {
    @ObservedObject var store = AppStateStore.shared
    @ObservedObject var updater = GitHubUpdater.shared
    @StateObject private var popUI = PopoverUIState()
    var onOpenStudio: () -> Void

    private let voidBg = Color(hex: "#0A0A0A")
    private let carbonBg = Color(hex: "#121211")
    private let lineCol = Color(hex: "#282826")
    private let boneCol = Color(hex: "#EDEBE4")
    private let ashCol = Color(hex: "#8C8A84")
    private let signalCol = Color(hex: "#FF3B1F")

    private func tr(_ es: String, _ en: String, fr: String? = nil, de: String? = nil, pt: String? = nil) -> String {
        TactoL10n.tr(store.config.effectiveLanguage, es: es, en: en, fr: fr, de: de, pt: pt)
    }

    public init(onOpenStudio: @escaping () -> Void) {
        self.onOpenStudio = onOpenStudio
    }

    public var body: some View {
        ZStack {
            voidBg.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 14) {
                // Brand Header
                HStack(spacing: 10) {
                    DotMatrixBrandMark()
                        .frame(width: 22, height: 22)

                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text("Tacto")
                                .font(.system(size: 17, weight: .heavy, design: .rounded))
                                .foregroundColor(boneCol)
                            Text("STUDIO")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(Color(hex: "#2EE6D6"))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .overlay(Capsule().stroke(Color(hex: "#2EE6D6").opacity(0.55), lineWidth: 1))
                        }
                        Text("\(store.activeWebSocketCount) \(tr("dispositivo(s) · Vía Web", "device(s) · Web UI", fr: "appareil(s) · Web", de: "Gerät(e) · Web", pt: "dispositivo(s) · Web"))")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(ashCol)
                    }

                    Spacer()

                    Menu {
                        ForEach(AppLanguage.allCases) { lang in
                            Button(lang.displayName) {
                                store.config.effectiveLanguage = lang
                            }
                        }
                    } label: {
                        Text("🌐 \(store.config.effectiveLanguage.resolvedCode.uppercased())")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(boneCol)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(carbonBg)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(lineCol, lineWidth: 1))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()

                    HStack(spacing: 6) {
                        Circle()
                            .fill(store.serverRunning ? signalCol : Color.gray)
                            .frame(width: 7, height: 7)
                            .shadow(color: store.serverRunning ? signalCol.opacity(0.8) : .clear, radius: 5)
                        Text(store.serverRunning ? (store.companionPortActive ? ":\(store.activePort)+7342" : ":\(store.activePort)") : "OFF")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(boneCol)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(carbonBg)
                    .overlay(Capsule().stroke(lineCol, lineWidth: 1))
                    .clipShape(Capsule())
                }

                // Step [02] QR + Pill URL Card (Switchable: Wi-Fi Casa <-> Fuera de Casa Tailscale!)
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 6) {
                        Button(action: { popUI.showTailscaleQR = false }) {
                            Text(tr("🏠 WI-FI CASA", "🏠 HOME WI-FI", fr: "🏠 WI-FI LOCAL", de: "🏠 HEIM-WLAN", pt: "🏠 WI-FI CASA"))
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(!popUI.showTailscaleQR ? voidBg : boneCol)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                                .background(!popUI.showTailscaleQR ? boneCol : voidBg)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        Button(action: { popUI.showTailscaleQR = true }) {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(store.liveState.tailscaleConnected ? Color(hex: "#3DDC84") : ashCol)
                                    .frame(width: 5.5, height: 5.5)
                                Text(tr("🌐 FUERA (TAILSCALE)", "🌐 REMOTE (TAILSCALE)", fr: "🌐 DISTANT (TAILSCALE)", de: "🌐 FERN (TAILSCALE)", pt: "🌐 FORA (TAILSCALE)"))
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                            }
                            .foregroundColor(popUI.showTailscaleQR ? voidBg : boneCol)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .background(popUI.showTailscaleQR ? Color(hex: "#2EE6D6") : voidBg)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    if popUI.showTailscaleQR {
                        if let tsURL = store.tailscalePadURLString() {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 12) {
                                    if let qr = store.generateQRCodeImage(for: tsURL) {
                                        Image(nsImage: qr)
                                            .interpolation(.none)
                                            .resizable()
                                            .frame(width: 84, height: 84)
                                            .padding(5)
                                            .background(boneCol)
                                            .cornerRadius(10)
                                    }
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text("4G / 5G FUERA DE CASA")
                                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                                            .foregroundColor(Color(hex: "#3DDC84"))
                                        Button(action: {
                                            NSPasteboard.general.clearContents()
                                            NSPasteboard.general.setString(tsURL, forType: .string)
                                        }) {
                                            HStack(spacing: 6) {
                                                Circle().fill(Color(hex: "#3DDC84")).frame(width: 6, height: 6)
                                                Text(tsURL.replacingOccurrences(of: "http://", with: ""))
                                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                                    .foregroundColor(boneCol)
                                                    .lineLimit(1)
                                                Spacer()
                                                Image(systemName: "doc.on.doc")
                                                    .font(.system(size: 10))
                                                    .foregroundColor(ashCol)
                                            }
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 7)
                                            .background(voidBg)
                                            .overlay(Capsule().stroke(lineCol, lineWidth: 1))
                                            .clipShape(Capsule())
                                        }
                                        .buttonStyle(.plain)

                                        Text(store.tailscaleMagicURLString()?.replacingOccurrences(of: "http://", with: "") ?? "Tailscale VPN cifrado activo")
                                            .font(.system(size: 9.5, design: .monospaced))
                                            .foregroundColor(ashCol)
                                            .lineLimit(1)
                                    }
                                }

                                Text(store.liveState.tailscalePeerCount == 0
                                     ? "⚠️ Falta el móvil: instala la app Tailscale en tu móvil (App Store / Google Play), entra con la misma cuenta, activa su VPN y abre este QR (100.x.x.x)."
                                     : "📱 En el móvil: ten la app Tailscale encendida (VPN activa) con la misma cuenta y usa esta dirección 100.x.x.x (no la 192.168.x.x).")
                                    .font(.system(size: 9.5))
                                    .foregroundColor(store.liveState.tailscalePeerCount == 0 ? Color(hex: "#FFB000") : ashCol)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 7) {
                                Text(store.liveState.tailscaleInstalled
                                     ? "Tailscale está instalado pero desconectado. Ábrelo e inicia sesión en tu Mac y en tu móvil."
                                     : "Instala Tailscale (gratis) en tu Mac y en tu móvil para controlar Plex y qBittorrent por 4G/5G sin abrir puertos.")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(ashCol)
                                Button(action: { MacSystemEngine.shared.openOrDownloadTailscale() }) {
                                    Text(store.liveState.tailscaleInstalled ? "Abrir Tailscale en el Mac →" : "Descargar Tailscale Gratis →")
                                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(voidBg)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color(hex: "#2EE6D6"))
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 4)
                        }
                    } else {
                        HStack(spacing: 12) {
                            if let qr = store.generateQRCodeImage(for: store.primaryPadURLString()) {
                                Image(nsImage: qr)
                                    .interpolation(.none)
                                    .resizable()
                                    .frame(width: 84, height: 84)
                                    .padding(5)
                                    .background(boneCol)
                                    .cornerRadius(10)
                            }

                            VStack(alignment: .leading, spacing: 7) {
                                Text(tr("[01] ABRE EN TABLET O MÓVIL", "[01] OPEN ON TABLET OR PHONE", fr: "[01] OUVRIR SUR TABLETTE/MOBILE", de: "[01] AUF TABLET/HANDY ÖFFNEN", pt: "[01] ABRIR NO TABLET OU CELULAR"))
                                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                    .tracking(1.1)
                                    .foregroundColor(ashCol)

                                Button(action: {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(store.primaryPadURLString(), forType: .string)
                                }) {
                                    HStack(spacing: 6) {
                                        Circle().fill(boneCol).frame(width: 6, height: 6)
                                        Text(store.primaryPadURLString().replacingOccurrences(of: "http://", with: ""))
                                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                            .foregroundColor(boneCol)
                                            .lineLimit(1)
                                        Spacer()
                                        Image(systemName: "doc.on.doc")
                                            .font(.system(size: 10))
                                            .foregroundColor(ashCol)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(voidBg)
                                    .overlay(Capsule().stroke(lineCol, lineWidth: 1))
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .help("Copiar dirección local")

                                Text(store.bonjourPadURLString().replacingOccurrences(of: "http://", with: ""))
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(ashCol)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                .padding(11)
                .background(carbonBg)
                .cornerRadius(14)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(lineCol, lineWidth: 1))

                // Step [03] 6 Individual Boxed PIN Digits + Signal Drain Accent
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(tr("[02] CÓDIGO DE VINCULACIÓN", "[02] PAIRING PIN CODE", fr: "[02] CODE PIN D'APPAIRAGE", de: "[02] KOPPLUNGS-PIN", pt: "[02] CÓDIGO DE PAREAMENTO"))
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .tracking(1.1)
                            .foregroundColor(ashCol)
                        Spacer()
                        Button(action: { store.regeneratePin() }) {
                            HStack(spacing: 3) {
                                Image(systemName: "arrow.clockwise")
                                Text(tr("ROTAR", "ROTATE", fr: "NOUVEAU", de: "NEU", pt: "GIRAR"))
                            }
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(signalCol)
                        }
                        .buttonStyle(.plain)
                    }

                    let digits = Array(store.pairingPin)
                    HStack(spacing: 5) {
                        ForEach(0..<6, id: \.self) { i in
                            if i == 3 {
                                Spacer().frame(width: 6)
                            }
                            let ch = i < digits.count ? String(digits[i]) : "0"
                            Text(ch)
                                .font(.system(size: 22, weight: .heavy, design: .monospaced))
                                .foregroundColor(boneCol)
                                .frame(maxWidth: .infinity)
                                .frame(height: 42)
                                .background(voidBg)
                                .cornerRadius(8)
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(lineCol, lineWidth: 1))
                        }
                    }

                    Rectangle()
                        .fill(signalCol)
                        .frame(height: 2)
                        .cornerRadius(1)
                }
                .padding(11)
                .background(carbonBg)
                .cornerRadius(14)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(lineCol, lineWidth: 1))

                // Visual Quick Theme Strip
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("TEMA ACTIVO")
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .tracking(1.1)
                            .foregroundColor(ashCol)
                        Spacer()
                        Text(store.config.activeTheme.displayName.uppercased())
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(signalCol)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(ThemeID.allCases) { th in
                                let hexes = th.previewHexColors
                                let selected = store.config.activeTheme == th
                                Button(action: { store.config.activeTheme = th }) {
                                    HStack(spacing: 5) {
                                        Circle()
                                            .fill(Color(hex: hexes.2))
                                            .frame(width: 8, height: 8)
                                        Text(th.displayName)
                                            .font(.system(size: 10.5, weight: selected ? .bold : .medium))
                                            .foregroundColor(selected ? voidBg : boneCol)
                                    }
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(selected ? boneCol : carbonBg)
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(selected ? boneCol : lineCol, lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                if !store.liveState.accessibilityTrusted && !MacSystemEngine.shared.isAccessibilityTrusted(prompt: false) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Circle().fill(signalCol).frame(width: 7, height: 7)
                            Text("Permiso de Accesibilidad pendiente")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(boneCol)
                        }
                        Text("Necesario para que funcionen el Trackpad remoto, los atajos de teclado y el gestor de ventanas. Si Tacto ya aparece marcado en Ajustes, desactívalo y vuélvelo a activar.")
                            .font(.system(size: 10))
                            .foregroundColor(ashCol)
                            .fixedSize(horizontal: false, vertical: true)

                        Button(action: {
                            MacSystemEngine.shared.openAccessibilitySettings()
                        }) {
                            HStack {
                                Text("Abrir Ajustes de Accesibilidad")
                                Spacer()
                                Text("→")
                            }
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(voidBg)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(signalCol)
                            .cornerRadius(7)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                    .background(signalCol.opacity(0.13))
                    .cornerRadius(11)
                    .overlay(RoundedRectangle(cornerRadius: 11).stroke(signalCol.opacity(0.45), lineWidth: 1))
                }

                if updater.updateAvailable || updater.isInstalling {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color(hex: "#3DDC84"))
                            .frame(width: 7, height: 7)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(updater.isInstalling ? "Actualizando Tacto..." : "Nueva versión v\(updater.latestVersion) en GitHub")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(boneCol)
                            Text(updater.statusMessage)
                                .font(.system(size: 9.5))
                                .foregroundColor(ashCol)
                                .lineLimit(2)
                        }
                        Spacer()
                        if !updater.isInstalling {
                            Button(action: { updater.installLatestReleaseUpdate() }) {
                                Text("ACTUALIZAR")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(voidBg)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(Color(hex: "#3DDC84"))
                                    .cornerRadius(6)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(10)
                    .background(Color(hex: "#3DDC84").opacity(0.12))
                    .cornerRadius(11)
                    .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color(hex: "#3DDC84").opacity(0.45), lineWidth: 1))
                }

                // Quick Pro Automation Toggles (Auto-Profile & Launch at Login)
                HStack(spacing: 10) {
                    Toggle("Auto-Perfil App", isOn: Binding(
                        get: { store.config.effectiveAutoSwitch },
                        set: { store.config.effectiveAutoSwitch = $0 }
                    ))
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(boneCol)

                    Spacer()

                    Toggle("Abrir con Mac", isOn: Binding(
                        get: { store.launchAtLoginEnabled },
                        set: { store.setLaunchAtLogin($0) }
                    ))
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(boneCol)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(carbonBg)
                .cornerRadius(10)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(lineCol, lineWidth: 1))

                // Bottom CTA Pill Buttons
                HStack(spacing: 8) {
                    Button(action: onOpenStudio) {
                        HStack {
                            Text(tr("Abrir Tacto Studio", "Open Tacto Studio", fr: "Ouvrir Tacto Studio", de: "Tacto Studio öffnen", pt: "Abrir Tacto Studio"))
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                            Spacer()
                            Text("→")
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                        }
                        .foregroundColor(voidBg)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .background(boneCol)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button(action: {
                        let previewURL = "http://127.0.0.1:\(store.activePort)/?token=\(store.localPreviewToken)"
                        if let url = URL(string: previewURL) {
                            NSWorkspace.shared.open(url)
                        }
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: "safari")
                            Text("Pad")
                        }
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(boneCol)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .background(carbonBg)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(lineCol, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                HStack {
                    Button(action: {
                        if store.serverRunning { PadWebServer.shared.stop() }
                        else { PadWebServer.shared.start() }
                    }) {
                        Text(store.serverRunning ? "● Servidor Activo" : "○ Servidor Pausado")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(ashCol)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button(action: {
                        updater.checkForUpdates(manual: true)
                    }) {
                        Text(updater.isChecking ? "↻ GitHub..." : "v\(updater.currentVersion) · ↻ GitHub")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(updater.updateAvailable ? Color(hex: "#3DDC84") : ashCol)
                    }
                    .buttonStyle(.plain)
                    .help(updater.statusMessage)

                    Spacer()

                    Button(tr("Salir", "Quit", fr: "Quitter", de: "Beenden", pt: "Sair")) {
                        NSApplication.shared.terminate(nil)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(ashCol)
                }
            }
            .padding(16)
        }
        .frame(width: 366)
        .preferredColorScheme(.dark)
    }
}

// MARK: - Custom Cupertino Aqua-Cobalt 'T' Haptic Pulse Emblem (Matching New K6 App Icon)

public struct DotMatrixBrandMark: View {
    public init() {}
    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(LinearGradient(
                    colors: [Color(hex: "#2EE6F2"), Color(hex: "#0A80FF"), Color(hex: "#183EB8")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Color.white.opacity(0.38), lineWidth: 1)
                )

            // Subtle inner glass frame
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(Color.white.opacity(0.16))
                .padding(2.6)

            VStack(spacing: 2.2) {
                // Top bar of 'T' with 3 micro-pills
                ZStack {
                    Capsule()
                        .fill(Color.white)
                        .frame(width: 13.5, height: 3.6)
                    HStack(spacing: 1.2) {
                        Capsule().fill(Color(hex: "#0A84FF")).frame(width: 5.2, height: 1.5)
                        Capsule().fill(Color(hex: "#30D158")).frame(width: 2.4, height: 1.5)
                        Capsule().fill(Color(hex: "#FF5E3A")).frame(width: 1.6, height: 1.5)
                    }
                }

                // Vertical stem of 'T' with haptic ring
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.45), lineWidth: 0.9)
                        .frame(width: 9.2, height: 9.2)
                    Capsule()
                        .fill(Color.white)
                        .frame(width: 4.4, height: 7.4)
                    Circle()
                        .fill(Color(hex: "#0E9EF2"))
                        .frame(width: 2.0, height: 2.0)
                }
            }
        }
    }
}
