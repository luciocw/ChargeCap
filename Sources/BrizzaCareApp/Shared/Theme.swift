import AppKit
import SwiftUI

/// Cores da marca: verde-água, preto e um toque de amarelo e coral.
/// Cada cor tem versão clara e escura e acompanha o modo do macOS.
enum Theme {
    static let aqua = Color(light: 0x5ED6C4, dark: 0x5ED6C4)
    static let ink = Color(light: 0x0F1F1C, dark: 0xEAF6F3)
    static let inkFixed = Color(hex: 0x0F1F1C)
    static let secondaryText = Color(light: 0x3E4F4C, dark: 0x9FBDB7)
    static let link = Color(light: 0x0E5F55, dark: 0x7FE6D6)
    static let sun = Color(hex: 0xFFC21A)
    static let coral = Color(hex: 0xFF7A59)
    static let warning = Color(light: 0xC2410C, dark: 0xFF9C80)
    static let good = Color(light: 0x138A52, dark: 0x5EE0A0)

    /// Fundo da área de conteúdo.
    static let canvas = Color(light: 0xF7FBFA, dark: 0x0B1715)
    /// Fundo do herói (faixa do topo).
    static let hero = Color(light: 0x0F1F1C, dark: 0x12352F)
    static let heroSecondaryText = Color(light: 0xB9D3CE, dark: 0xB9D3CE)
    static let surface = Color(light: 0xFFFFFF, dark: 0x12221F)
    static let surfaceBorder = Color(light: 0xDCEDEA, dark: 0x234440)
    static let track = Color(light: 0xFFFFFF, dark: 0x0B1715)

    /// Fundos dos cartões, um por assunto.
    static let aquaTint = Color(light: 0xD4F5EF, dark: 0x12352F)
    static let sunTint = Color(light: 0xFFF1C2, dark: 0x3A3115)
    static let coralTint = Color(light: 0xFFE1D6, dark: 0x3D2219)
    static let skyTint = Color(light: 0xE4ECFF, dark: 0x1A2540)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }

    init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light)
        })
    }
}

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

/// Cartão colorido padrão.
struct Card<Content: View>: View {
    let tint: Color
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            content
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// Ícone num quadrado preto, como no visual.
struct IconTile: View {
    let systemName: String
    var color: Color = Theme.aqua
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(Theme.inkFixed, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Botão principal: verde-água com texto preto.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(Theme.inkFixed)
            .padding(.horizontal, 24)
            .frame(minHeight: 46)
            .background(Theme.aqua.opacity(configuration.isPressed ? 0.8 : 1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.inkFixed.opacity(0.9), lineWidth: 2))
    }
}

/// Botão secundário com contorno.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .frame(minHeight: 36)
            .background(Theme.surface.opacity(configuration.isPressed ? 0.6 : 1), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Theme.ink.opacity(0.8), lineWidth: 1.5))
    }
}

/// Barra de progresso fina que cresce ao aparecer.
struct GrowingBar: View {
    let fraction: Double
    var color: Color = Theme.inkFixed
    var height: CGFloat = 7
    @State private var shown = false

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule().fill(color)
                    .frame(width: proxy.size.width * (shown ? min(max(fraction, 0), 1) : 0))
            }
        }
        .frame(height: height)
        .onAppear {
            withAnimation(.spring(response: 1.1, dampingFraction: 0.85)) { shown = true }
        }
        .accessibilityHidden(true)
    }
}

/// Título de página padrão.
struct PageHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 28, weight: .heavy))
                .foregroundStyle(Theme.ink)
            Text(subtitle)
                .font(.system(size: 14))
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Caixa "Mostrar detalhes": o que é técnico fica aqui, para quem quiser ver.
struct DetailsDisclosure<Content: View>: View {
    @AppStorage("mostrarDetalhes") private var showsDetailsByDefault = false
    @State private var isExpanded: Bool?
    @ViewBuilder var content: Content

    var body: some View {
        DisclosureGroup(
            isExpanded: Binding(
                get: { isExpanded ?? showsDetailsByDefault },
                set: { isExpanded = $0 }
            )
        ) {
            content.padding(.top, 8)
        } label: {
            Text("Mostrar detalhes")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.link)
        }
    }
}

/// O ícone do app (o mesmo do Dock e do Finder). O desenho tem margem em volta, como todo
/// ícone do macOS; a escala compensa para ficar do tamanho pedido.
struct AppLogo: View {
    var size: CGFloat = 34

    var body: some View {
        Image(nsImage: NSApp.applicationIconImage)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size * 1.24, height: size * 1.24)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
