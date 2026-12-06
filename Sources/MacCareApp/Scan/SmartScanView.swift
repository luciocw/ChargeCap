import MacCareCore
import SwiftUI

/// A tela inicial: um anel, uma frase e o botão Resolver.
struct SmartScanView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        ScanContent(scan: state.smartScan, cleanup: state.cleanup, security: state.security, battery: state.battery)
    }
}

private struct ScanContent: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject var scan: SmartScanModel
    @ObservedObject var cleanup: CleanupModel
    @ObservedObject var security: SecurityModel
    @ObservedObject var battery: BatteryModel

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            hero
            if scan.summary != nil || scan.phase == .scanning {
                cards
            } else {
                intro
            }
            if let summary = scan.summary {
                footer(summary)
            }
        }
    }

    private var hero: some View {
        HStack(spacing: 28) {
            ScanRing(score: scan.summary?.score, isSpinning: scan.phase == .scanning || scan.phase == .resolving)
            VStack(alignment: .leading, spacing: 6) {
                Text(eyebrow)
                    .font(.system(size: 12, weight: .bold))
                    .textCase(.uppercase)
                    .kerning(0.8)
                    .foregroundStyle(Theme.aqua)
                Text(headline)
                    .font(.system(size: 30, weight: .heavy))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.heroSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if scan.phase == .notStarted {
                Button("Escanear") { Task { await scan.scan() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
            } else {
                Button("Escanear de novo") { Task { await scan.scan() } }
                    .buttonStyle(HeroButtonStyle())
                    .disabled(scan.phase == .scanning || scan.phase == .resolving)
            }
        }
        .padding(28)
        .background(Theme.hero, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var eyebrow: String {
        switch scan.phase {
        case .notStarted: return "Pronto para começar"
        case .scanning: return "Escaneando…"
        case .resolving: return "Resolvendo…"
        case .finished, .resolved:
            return "Scan concluído \(scan.finishedAt.map { Formatting.relative(from: $0, to: Date()) } ?? "")"
        }
    }

    private var headline: String {
        switch scan.phase {
        case .notStarted: return "Vamos ver como está seu Mac"
        case .scanning: return "Olhando cada canto do disco"
        case .resolving: return "Arrumando o que é seguro"
        case .resolved(let freed): return freed > 0 ? "Pronto! \(Formatting.bytes(freed)) liberados" : "Pronto! Nada mais a fazer"
        case .finished: return scan.summary?.headline ?? ""
        }
    }

    private var subtitle: String {
        switch scan.phase {
        case .notStarted: return "Limpeza, segurança e saúde em um toque. Nada é apagado sem você ver."
        case .scanning: return "Isso leva menos de um minuto."
        case .resolving: return "Os arquivos vão para a Lixeira ou são temporários que os apps recriam."
        case .resolved: return "Dá para desfazer pelo Histórico. Veja abaixo o que ainda merece atenção."
        case .finished: return scan.summary?.subtitle ?? ""
        }
    }

    private var intro: some View {
        HStack(spacing: 16) {
            IntroTile(symbol: "trash", tint: Theme.aquaTint, title: "Limpeza", text: "Temporários, registros e sobras de apps.")
            IntroTile(symbol: "checkmark.shield", tint: Theme.sunTint, title: "Segurança", text: "Proteções do macOS e backup em dia.")
            IntroTile(symbol: "waveform.path.ecg", tint: Theme.coralTint, title: "Saúde", text: "Disco, memória e bateria.")
        }
    }

    private var cards: some View {
        HStack(alignment: .top, spacing: 16) {
            Card(tint: Theme.aquaTint) {
                CardTitle(symbol: "trash", title: "Limpeza")
                Text(scan.phase == .scanning ? "…" : Formatting.bytes(cleanup.safeSize))
                    .font(.system(size: 34, weight: .heavy))
                ForEach(topGroups) { group in
                    HStack {
                        Text(group.rule.title).lineLimit(1)
                        Spacer()
                        Text(Formatting.bytes(group.totalSize)).fontWeight(.semibold)
                    }
                    .font(.system(size: 13))
                }
                Button("Revisar detalhes →") { state.section = .cleanup }
                    .buttonStyle(LinkButtonStyle())
            }
            Card(tint: Theme.sunTint) {
                CardTitle(symbol: "checkmark.shield", title: "Segurança", color: Theme.sun)
                Text(scan.phase == .scanning ? "…" : securityTitle)
                    .font(.system(size: 34, weight: .heavy))
                ForEach(security.checks.prefix(4)) { check in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(check.state == .attention ? Theme.warning : (check.state == .ok ? Theme.good : Theme.secondaryText))
                            .frame(width: 8, height: 8)
                        Text(check.title).lineLimit(1)
                    }
                    .font(.system(size: 13))
                }
                Button("Ver como resolver →") { state.section = .security }
                    .buttonStyle(LinkButtonStyle())
            }
            Card(tint: Theme.coralTint) {
                CardTitle(symbol: "waveform.path.ecg", title: "Saúde", color: Theme.coral)
                Text(scan.summary?.health.title ?? "…")
                    .font(.system(size: 34, weight: .heavy))
                HealthLines(monitor: state.monitor, battery: battery)
                Button("Abrir Monitor →") { state.section = .monitor }
                    .buttonStyle(LinkButtonStyle())
            }
        }
    }

    private var topGroups: [CleanupGroup] {
        Array(cleanup.visibleGroups.filter(\.rule.isSafeByDefault).sorted { $0.totalSize > $1.totalSize }.prefix(4))
    }

    private var securityTitle: String {
        switch security.warnings.count {
        case 0: return "Tudo certo"
        case 1: return "1 aviso"
        default: return "\(security.warnings.count) avisos"
        }
    }

    private func footer(_ summary: ScanSummary) -> some View {
        HStack(spacing: 20) {
            Text("Só itens seguros entram no Resolver. Os arquivos vão para a Lixeira ou são temporários que os apps recriam, e tudo fica no Histórico.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button(resolveTitle(summary)) { Task { await scan.resolve() } }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(scan.phase != .finished || summary.cleanableBytes == 0)
        }
        .padding(18)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.surfaceBorder))
    }

    private func resolveTitle(_ summary: ScanSummary) -> String {
        if case .resolving = scan.phase { return "Resolvendo…" }
        return summary.cleanableBytes > 0 ? "Resolver · liberar \(Formatting.bytes(summary.cleanableBytes))" : "Nada a resolver"
    }
}

/// O anel que gira durante o scan e mostra a nota no fim.
struct ScanRing: View {
    let score: Int?
    let isSpinning: Bool
    @State private var rotation = 0.0
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.aqua)
                .scaleEffect(pulse ? 1.4 : 0.85)
                .opacity(pulse ? 0 : 0.6)
            Circle()
                .trim(from: 0, to: 0.8)
                .stroke(Theme.aqua, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [10, 8]))
                .rotationEffect(.degrees(rotation))
            Circle()
                .fill(Theme.aqua)
                .padding(18)
            Text(score.map(String.init) ?? "—")
                .font(.system(size: 24, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.inkFixed)
        }
        .frame(width: 104, height: 104)
        .onAppear {
            withAnimation(.linear(duration: isSpinning ? 1.6 : 8).repeatForever(autoreverses: false)) { rotation = 360 }
            withAnimation(.easeOut(duration: 2.6).repeatForever(autoreverses: false)) { pulse = true }
        }
        .accessibilityElement()
        .accessibilityLabel(score.map { "Nota \($0) de 100" } ?? "Sem nota ainda")
    }
}

struct HeroButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.white.opacity(0.3)))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct LinkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.link)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct CardTitle: View {
    let symbol: String
    let title: String
    var color: Color = Theme.aqua

    var body: some View {
        HStack(spacing: 10) {
            IconTile(systemName: symbol, color: color)
            Text(title).font(.system(size: 15, weight: .bold))
        }
    }
}

private struct IntroTile: View {
    let symbol: String
    let tint: Color
    let title: String
    let text: String

    var body: some View {
        Card(tint: tint) {
            CardTitle(symbol: symbol, title: title)
            Text(text).font(.system(size: 13)).foregroundStyle(Theme.secondaryText)
        }
    }
}

private struct HealthLines: View {
    @ObservedObject var monitor: MonitorModel
    @ObservedObject var battery: BatteryModel

    var body: some View {
        let snapshot = monitor.snapshot
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Disco livre")
                    Spacer()
                    Text("\(Formatting.bytes(snapshot.diskAvailable)) de \(Formatting.bytes(snapshot.diskTotal))").fontWeight(.semibold)
                }
                GrowingBar(fraction: snapshot.diskUsedFraction)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Memória em uso")
                    Spacer()
                    Text("\(Formatting.bytes(Int64(snapshot.memory.used))) de \(Formatting.bytes(Int64(snapshot.memory.total)))").fontWeight(.semibold)
                }
                GrowingBar(fraction: snapshot.memory.usedFraction, color: Theme.coral)
            }
            if let health = battery.battery?.healthPercent {
                HStack {
                    Text("Bateria")
                    Spacer()
                    Text("\(health)% da capacidade").fontWeight(.semibold)
                }
            }
        }
        .font(.system(size: 13))
    }
}
