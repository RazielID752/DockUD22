import Foundation
import IOKit.hid

private final class Caixa {
    var resposta: [UInt8]?
}

enum Dock {
    struct Estado {
        let conectada: Bool
        let leitura: Leitura?
        let barramento: Int?
    }

    private static func numero(_ d: IOHIDDevice, _ chave: String) -> Int {
        (IOHIDDeviceGetProperty(d, chave as CFString) as? NSNumber)?.intValue ?? 0
    }

/* Controle manual da ventoinha: desativado. A dock não tem um comando confirmado para voltar ao automático.
    /// Envia a velocidade da ventoinha. Devolve false se o controlador não aceitar.
    static func definirVentoinha(_ porcento: Int) -> Bool {
        enviar(Protocolo.definirVentoinha(porcento))
    }

    private static func enviar(_ comando: [UInt8]) -> Bool {
        let gerente = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let filtros = [[kIOHIDVendorIDKey: 0x413c, kIOHIDProductIDKey: 0xb06e],
                       [kIOHIDVendorIDKey: 0x06c4, kIOHIDProductIDKey: 0xb200]]
        IOHIDManagerSetDeviceMatchingMultiple(gerente, filtros as CFArray)
        let todos = IOHIDManagerCopyDevices(gerente) as? Set<IOHIDDevice> ?? []
        guard let d = todos.first(where: { numero($0, kIOHIDMaxInputReportSizeKey) == 9 }),
              IOHIDDeviceOpen(d, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else { return false }
        defer { IOHIDDeviceClose(d, IOOptionBits(kIOHIDOptionsTypeNone)) }
        return IOHIDDeviceSetReport(d, kIOHIDReportTypeOutput, 0x76, comando, comando.count) == kIOReturnSuccess
    }
*/

    /// Chamar fora da thread principal: espera a resposta por até 1 segundo.
    static func consultar() -> Estado {
        let gerente = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let filtros = [[kIOHIDVendorIDKey: 0x413c, kIOHIDProductIDKey: 0xb06e],
                       [kIOHIDVendorIDKey: 0x06c4, kIOHIDProductIDKey: 0xb200]]
        IOHIDManagerSetDeviceMatchingMultiple(gerente, filtros as CFArray)
        let todos = IOHIDManagerCopyDevices(gerente) as? Set<IOHIDDevice> ?? []
        guard let primeiro = todos.first else {
            return Estado(conectada: false, leitura: nil, barramento: nil)
        }
        let barramento = numero(primeiro, kIOHIDLocationIDKey) >> 24

        // Dos dois controladores, só o de relatórios de 9 bytes entende o pedido
        guard let d = todos.first(where: { numero($0, kIOHIDMaxInputReportSizeKey) == 9 }),
              IOHIDDeviceOpen(d, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else {
            return Estado(conectada: true, leitura: nil, barramento: barramento)
        }

        let caixa = Caixa()
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 9)
        defer { buffer.deallocate() }
        let contexto = Unmanaged.passUnretained(caixa).toOpaque()

        IOHIDDeviceRegisterInputReportCallback(d, buffer, 9, { contexto, _, _, _, _, dados, tamanho in
            guard let contexto = contexto else { return }
            let caixa = Unmanaged<Caixa>.fromOpaque(contexto).takeUnretainedValue()
            caixa.resposta = Array(UnsafeBufferPointer(start: dados, count: tamanho))
        }, contexto)
        IOHIDDeviceScheduleWithRunLoop(d, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)

        let pedido = Protocolo.pedido
        if IOHIDDeviceSetReport(d, kIOHIDReportTypeOutput, 0x76, pedido, pedido.count) == kIOReturnSuccess {
            let limite = Date().addingTimeInterval(1)
            while caixa.resposta == nil && Date() < limite {
                CFRunLoopRunInMode(CFRunLoopMode.defaultMode, 0.1, true)
            }
        }

        IOHIDDeviceUnscheduleFromRunLoop(d, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDDeviceClose(d, IOOptionBits(kIOHIDOptionsTypeNone))
        let leitura = withExtendedLifetime(caixa) { caixa.resposta.flatMap(Protocolo.ler) }
        return Estado(conectada: true, leitura: leitura, barramento: barramento)
    }
}
