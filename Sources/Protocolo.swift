// Protocolo do controlador da UD22: somente leitura

struct Leitura: Equatable {
    let temperatura: Int
    let ventoinha: Int
    let potencia: Int
}

enum Protocolo {
    static func crc8(_ bytes: [UInt8]) -> UInt8 {
        var c: UInt8 = 0
        for b in bytes {
            c ^= b
            for _ in 0..<8 { c = (c & 0x80) != 0 ? (c << 1) ^ 0x07 : c << 1 }
        }
        return c
    }

    static var pedido: [UInt8] {
        let base: [UInt8] = [0x76, 0x09, 0xFF, 0xFF, 0xFF, 0xFF, 0x50, 0xFF]
        return base + [crc8(base)]
    }

/* Controle manual da ventoinha: desativado. A dock não tem um comando confirmado para voltar ao automático.
    /// Nunca enviamos menos que 40%: no manual a ventoinha fica sempre girando
    static let faixaVentoinha = 40...100

    /// Mesmo comando "-Fan --s" do utilitário da Dell; o valor é em porcentagem
    static func definirVentoinha(_ porcento: Int) -> [UInt8] {
        let valor = min(max(porcento, faixaVentoinha.lowerBound), faixaVentoinha.upperBound)
        let base: [UInt8] = [0x76, 0x09, 0xFF, 0xFF, 0xFF, 0xFF, 0x60, UInt8(valor)]
        return base + [crc8(base)]
    }
*/

    static func ler(_ r: [UInt8]) -> Leitura? {
        guard r.count >= 9, r[0] == 0x74, crc8(Array(r[0..<8])) == r[8] else { return nil }
        // Como o utilitário da Dell imprime: "FAN = r1*30 r2" e "TEMP = r3 r4".
        // São dois sensores; mostramos o mais quente.
        return Leitura(temperatura: Int(max(r[3], r[4])), ventoinha: Int(r[1]) * 30,
                       potencia: Int(r[2]))
    }
}
