import SwiftUI
import ServiceManagement
import UserNotifications

struct Amostra: Identifiable {
    let id = UUID()
    let hora: Date
    let temperatura: Int
}

@MainActor
final class Modelo: ObservableObject {
    @Published var conectada = false
    @Published var leitura: Leitura?
    @Published var historico: [Amostra] = []
    @Published var monitores: [Monitor] = []
    @Published var usb: [String] = []
    @Published var rede = "—"
    @Published var energia = "—"
    @Published var discos: [Disco] = []
    @Published var erro: String?
    @Published var interfaceDock: String?
    @Published var recebendo: Double?
    @Published var enviando: Double?
    @Published var teste: Teste?
    @Published var testando = false
/* Controle manual da ventoinha: desativado. A dock não tem um comando confirmado para voltar ao automático.
    /// Porcentagem aplicada pelo usuário; nil = o app não mandou nada nesta sessão.
    /// Não é salva: o app nunca mexe na ventoinha sozinho ao abrir.
    @Published var ventoinhaManual: Int?
    @Published var avisoVentoinha: String?
    static let temperaturaDeProtecao = 70
*/

    private var relogioTrafego: Timer?
    private var anterior: Contadores?
    @Published var limite = UserDefaults.standard.object(forKey: "limiteTemperatura") as? Int ?? 75 {
        didSet { UserDefaults.standard.set(limite, forKey: "limiteTemperatura") }
    }
    @Published var abrirNoLogin = SMAppService.mainApp.status == .enabled

    private let fila = DispatchQueue(label: "dock.hid")
    private var temporizador: Timer?
    private var primeiraLeitura = true
    private var quente = false
    private var consultando = false

    init() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        temporizador = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.atualizar() }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.atualizar() }
        }
        atualizar()
    }

    func atualizar() {
        if consultando { return }
        consultando = true
        fila.async {
            let estado = Dock.consultar()
            DispatchQueue.main.async {
                self.aplicar(estado)
                self.consultando = false
            }
        }
    }

    private func aplicar(_ estado: Dock.Estado) {
        let monitoresAgora = Sistema.monitoresExternos()
        let discosAgora = Sistema.discos()
        if !primeiraLeitura {
            if conectada && !estado.conectada { avisar("Dock desconectada") }
            for m in monitores where !monitoresAgora.contains(where: { $0.id == m.id }) {
                avisar("Monitor desconectado: \(m.nome)")
            }
            for d in discos where !discosAgora.contains(where: { $0.url == d.url }) {
                avisar("Disco removido: \(d.nome)")
            }
        }
        primeiraLeitura = false
        conectada = estado.conectada
        leitura = estado.leitura
        monitores = monitoresAgora
        discos = discosAgora
        usb = estado.barramento.map { Sistema.usb(barramento: $0) } ?? []
        rede = Sistema.rede()
        interfaceDock = Sistema.interfaceDock()
        energia = Sistema.energia()
        // proteger(estado)  // controle manual desativado

        let corte = Date().addingTimeInterval(-3600)
        historico.removeAll { $0.hora < corte }
        if let l = estado.leitura {
            historico.append(Amostra(hora: Date(), temperatura: l.temperatura))
            if l.temperatura >= limite && !quente { avisar("Dock quente: \(l.temperatura)°") }
            quente = l.temperatura >= limite
        }
    }

/* Controle manual da ventoinha: desativado. A dock não tem um comando confirmado para voltar ao automático.
    func definirVentoinha(_ porcento: Int) {
        guard let atual = leitura else {
            avisoVentoinha = "Sem leitura de temperatura; nada foi enviado."
            return
        }
        if atual.temperatura >= Self.temperaturaDeProtecao && porcento < 100 {
            avisoVentoinha = "Dock a \(atual.temperatura) °C: agora só 100%."
            return
        }
        ventoinhaManual = porcento
        enviarVentoinha(porcento)
    }

    /// Só na direção segura: sobe para 100% se esquentar ou se a leitura sumir
    private func proteger(_ estado: Dock.Estado) {
        guard let manual = ventoinhaManual else { return }
        if !estado.conectada { ventoinhaManual = nil; return }
        if let t = estado.leitura?.temperatura, t < Self.temperaturaDeProtecao { return }
        if manual == 100 { return }
        ventoinhaManual = 100
        enviarVentoinha(100)
        avisar("Ventoinha em 100% por segurança")
    }

    /// Envia e, três segundos depois, lê de volta para conferir
    private func enviarVentoinha(_ porcento: Int) {
        avisoVentoinha = "Enviando \(porcento)%…"
        fila.async {
            let ok = Dock.definirVentoinha(porcento)
            Thread.sleep(forTimeInterval: 3)
            let estado = Dock.consultar()
            DispatchQueue.main.async {
                self.leitura = estado.leitura
                if !ok {
                    self.avisoVentoinha = "A dock não aceitou o comando."
                } else if let l = estado.leitura, abs(l.potencia - porcento) <= 3 {
                    self.avisoVentoinha = "Confirmado: \(l.potencia)%, \(l.ventoinha) rpm."
                } else {
                    self.avisoVentoinha = "Enviado, mas a leitura não confirmou. Se algo parecer errado, tire a dock da tomada."
                }
            }
        }
    }
*/

    func medirTrafego(_ ligar: Bool) {
        relogioTrafego?.invalidate()
        relogioTrafego = nil
        anterior = nil
        recebendo = nil
        enviando = nil
        guard ligar else { return }
        let relogio = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.amostrarTrafego() }
        }
        RunLoop.main.add(relogio, forMode: .common)
        relogioTrafego = relogio
    }

    private func amostrarTrafego() {
        guard let bsd = interfaceDock, let agora = Velocidade.contadores(bsd) else {
            recebendo = nil
            enviando = nil
            anterior = nil
            return
        }
        if let antes = anterior {
            let segundos = agora.hora.timeIntervalSince(antes.hora)
            // &- cobre a volta do contador de 32 bits
            recebendo = Double(agora.recebidos &- antes.recebidos) * 8 / segundos / 1_000_000
            enviando = Double(agora.enviados &- antes.enviados) * 8 / segundos / 1_000_000
        }
        anterior = agora
    }

    func testar() {
        guard let bsd = interfaceDock, !testando else { return }
        testando = true
        erro = nil
        DispatchQueue.global().async {
            let resultado = Velocidade.testar(bsd)
            DispatchQueue.main.async {
                self.testando = false
                if let resultado = resultado { self.teste = resultado }
                else { self.erro = "O teste de velocidade falhou." }
            }
        }
    }

    func ejetar(_ disco: Disco) {
        do {
            try NSWorkspace.shared.unmountAndEjectDevice(at: disco.url)
            erro = nil
        } catch {
            erro = "Não foi possível ejetar \(disco.nome): \(error.localizedDescription)"
        }
        atualizar()
    }

    func definirLogin(_ ligar: Bool) {
        do {
            if ligar { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            erro = nil
        } catch {
            erro = "Abrir no login: \(error.localizedDescription)"
        }
        abrirNoLogin = SMAppService.mainApp.status == .enabled
    }

    private func avisar(_ texto: String) {
        let conteudo = UNMutableNotificationContent()
        conteudo.title = "Dock UD22"
        conteudo.body = texto
        conteudo.sound = .default
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: UUID().uuidString, content: conteudo, trigger: nil))
    }
}

@main
struct DockUD22App: App {
    @StateObject private var modelo = Modelo()

    var body: some Scene {
        MenuBarExtra {
            Painel(modelo: modelo)
        } label: {
            if modelo.conectada {
                Image(nsImage: IconeDock.imagem)
            } else {
                Image(systemName: "exclamationmark.triangle")
            }
            if let l = modelo.leitura { Text("\(l.temperatura)°") }
        }
        .menuBarExtraStyle(.window)
    }
}
