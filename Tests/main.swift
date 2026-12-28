import Foundation

func conferir(_ ok: Bool, _ nome: String) {
    if !ok { print("FALHOU: \(nome)"); exit(1) }
}

let real: [UInt8] = [0x74, 0x64, 0x22, 0x3D, 0x3A, 0x09, 0x06, 0x00, 0xE2]

conferir(Protocolo.pedido == [0x76, 0x09, 0xFF, 0xFF, 0xFF, 0xFF, 0x50, 0xFF, 0x49], "pedido")
conferir(Protocolo.ler(real) == Leitura(temperatura: 61, ventoinha: 3000, potencia: 34), "resposta real")
conferir(Protocolo.ler([0x74, 0x00, 0x00, 0x36, 0x34, 0x08, 0x07, 0x00, 0x1F]) == Leitura(temperatura: 54, ventoinha: 0, potencia: 0), "ventoinha parada")
var corrompida = real
corrompida[2] = 0x40
conferir(Protocolo.ler(corrompida) == nil, "CRC errado")
conferir(Protocolo.ler(Array(real.prefix(5))) == nil, "resposta curta")
/* Controle manual da ventoinha: desativado. A dock não tem um comando confirmado para voltar ao automático.
conferir(Protocolo.definirVentoinha(70) == [0x76, 0x09, 0xFF, 0xFF, 0xFF, 0xFF, 0x60, 0x46, 0x96], "ventoinha 70%")
conferir(Protocolo.definirVentoinha(0)[7] == 40, "piso de 40%")
conferir(Protocolo.definirVentoinha(200)[7] == 100, "teto de 100%")
*/

print("Testes do protocolo: OK")
