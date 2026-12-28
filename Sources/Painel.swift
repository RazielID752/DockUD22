import SwiftUI
import Charts

enum Aba: String, CaseIterable, Identifiable {
    case geral = "Visão geral", ventoinha = "Ventoinha", monitores = "Monitores", usb = "USB e discos", internet = "Internet", ajustes = "Ajustes"
    var id: String { rawValue }
    var icone: String {
        switch self {
        case .geral: return "thermometer.medium"
        case .ventoinha: return "fanblades"
        case .monitores: return "display.2"
        case .usb: return "cable.connector"
        case .internet: return "speedometer"
        case .ajustes: return "gearshape"
        }
    }
}

private struct Cartao<Conteudo: View>: View {
    @ViewBuilder let conteudo: Conteudo
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { conteudo }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct Painel: View {
    @ObservedObject var modelo: Modelo
    @State private var aba: Aba = .geral
    // @State private var porcento = 60.0  // controle manual desativado

    var body: some View {
        VStack(spacing: 12) {
            Dock3D(conectada: modelo.conectada).frame(height: 170)
            cabecalho
            indicadores
            barra
            Text(aba.rawValue.uppercased())
                .font(.caption.bold()).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            conteudo
            if let erro = modelo.erro {
                Text(erro).font(.caption).foregroundStyle(.red)
            }
            HStack {
                Button { modelo.atualizar() } label: {
                    Label("Atualizar", systemImage: "arrow.clockwise").frame(maxWidth: .infinity)
                }
                Button { NSApplication.shared.terminate(nil) } label: {
                    Label("Sair", systemImage: "power").frame(maxWidth: .infinity)
                }
            }
            .controlSize(.large)
        }
        .padding(14)
        .frame(width: 340)
        .preferredColorScheme(.dark)
        .onAppear { modelo.atualizar(); modelo.medirTrafego(true) }
        .onDisappear { modelo.medirTrafego(false) }
    }

    private var cabecalho: some View {
        HStack {
            Text("Dell UD22").font(.title3.bold())
            Spacer()
            HStack(spacing: 6) {
                Circle().fill(modelo.conectada ? .green : .red).frame(width: 7, height: 7)
                Text(modelo.conectada ? "Conectada" : "Desconectada").font(.caption)
            }
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Color.white.opacity(0.08), in: Capsule())
        }
    }

    private var indicadores: some View {
        HStack(spacing: 8) {
            indicador("thermometer.medium", modelo.leitura.map { "\($0.temperatura) °C" } ?? "—", "Temperatura")
            indicador("fanblades", modelo.leitura.map { "\($0.ventoinha)" } ?? "—", "Ventoinha (rpm)")
            indicador("display.2", "\(modelo.monitores.count)", "Monitores")
        }
    }

    private func indicador(_ icone: String, _ valor: String, _ nome: String) -> some View {
        VStack(spacing: 3) {
            Image(systemName: icone).foregroundStyle(.blue)
            Text(valor).font(.headline.monospacedDigit())
            Text(nome).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
    }

    private var barra: some View {
        HStack(spacing: 4) {
            ForEach(Aba.allCases) { item in
                Button { aba = item } label: {
                    Image(systemName: item.icone)
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .background(aba == item ? Color.blue.opacity(0.35) : .clear,
                                    in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(item.rawValue)
            }
        }
        .padding(4)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder private var conteudo: some View {
        switch aba {
        case .geral: geral
        case .ventoinha: ventoinha
        case .monitores: monitores
        case .usb: usb
        case .internet: internet
        case .ajustes: ajustes
        }
    }

    private var geral: some View {
        Cartao {
            Text("Temperatura na última hora").font(.callout)
            if modelo.historico.count > 1 {
                Chart(modelo.historico) {
                    LineMark(x: .value("Hora", $0.hora), y: .value("°C", $0.temperatura))
                        .interpolationMethod(.monotone)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 90)
            } else {
                Text("Juntando leituras…").font(.caption).foregroundStyle(.secondary)
            }
            linha("Rede", modelo.rede)
            linha("Energia", modelo.energia)
        }
    }

    private var ventoinha: some View {
        Cartao {
            linha("Agora", modelo.leitura.map { $0.ventoinha == 0 ? "parada" : "\($0.ventoinha) rpm (\($0.potencia)%)" } ?? "—")
            Text("A dock controla a ventoinha sozinha, conforme a temperatura.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
/* Controle manual da ventoinha: desativado. A dock não tem um comando confirmado para voltar ao automático.
            linha("Velocidade manual", "\(Int(porcento))%")
            Slider(value: $porcento, in: 40...100, step: 5)
            Button("Aplicar") { modelo.definirVentoinha(Int(porcento)) }
                .disabled(modelo.leitura == nil)
            if let aviso = modelo.avisoVentoinha {
                Text(aviso).font(.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            Text("Para voltar ao automático, tire o cabo de força da dock por 10 segundos.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Com o app aberto, a ventoinha vai a 100% se a dock chegar a \(Modelo.temperaturaDeProtecao) °C.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
*/
        }
    }

    private var monitores: some View {
        Cartao {
            if modelo.monitores.isEmpty { Text("Nenhum monitor externo") }
            ForEach(modelo.monitores) { linha($0.nome, $0.detalhe) }
            Button("Ajustes de Telas…") { abrir("com.apple.Displays-Settings.extension") }
        }
    }

    private var usb: some View {
        Cartao {
            if modelo.usb.isEmpty { Text("Nenhum aparelho USB") }
            ForEach(Array(modelo.usb.enumerated()), id: \.offset) {
                Label($0.element, systemImage: "cable.connector").lineLimit(1)
            }
            ForEach(modelo.discos) { disco in
                HStack {
                    Label(disco.nome, systemImage: "externaldrive")
                    Spacer()
                    Button("Ejetar") { modelo.ejetar(disco) }
                }
            }
        }
    }

    private var internet: some View {
        VStack(spacing: 8) {
            Cartao {
                Text("Tráfego agora pela dock").font(.callout)
                linha("↓ Recebendo", formatar(modelo.recebendo))
                linha("↑ Enviando", formatar(modelo.enviando))
                linha("Rede", modelo.rede)
            }
            Cartao {
                Text("Teste de velocidade").font(.callout)
                if let t = modelo.teste {
                    linha("Download", String(format: "%.0f Mbps", t.download))
                    linha("Upload", String(format: "%.0f Mbps", t.upload))
                    if let ms = t.latencia { linha("Latência", String(format: "%.0f ms", ms)) }
                    linha("Medido às", t.hora.formatted(date: .omitted, time: .shortened))
                }
                if modelo.testando {
                    HStack { ProgressView().controlSize(.small); Text("Testando, leva uns 20 s…") }
                } else {
                    Button("Testar agora") { modelo.testar() }.disabled(modelo.interfaceDock == nil)
                }
                Button("Ajustes de Rede…") { abrir("com.apple.Network-Settings.extension") }
            }
        }
    }

    private var ajustes: some View {
        Cartao {
            Picker("Avisar acima de", selection: $modelo.limite) {
                ForEach([65, 70, 75, 80], id: \.self) { Text("\($0) °C").tag($0) }
            }
            Toggle("Abrir no login", isOn: Binding(get: { modelo.abrirNoLogin }, set: { modelo.definirLogin($0) }))
                .toggleStyle(.switch)
        }
    }

    private func linha(_ nome: String, _ valor: String) -> some View {
        HStack {
            Text(nome)
            Spacer()
            Text(valor).foregroundStyle(.secondary).monospacedDigit()
        }
    }

    private func formatar(_ mbps: Double?) -> String {
        guard let v = mbps else { return "—" }
        return v < 1 ? String(format: "%.0f kbps", v * 1000) : String(format: "%.1f Mbps", v)
    }

    private func abrir(_ painel: String) {
        if let url = URL(string: "x-apple.systempreferences:\(painel)") { NSWorkspace.shared.open(url) }
    }
}
