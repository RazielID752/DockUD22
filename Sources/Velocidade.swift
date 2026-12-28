import Foundation

struct Contadores {
    let recebidos: UInt32
    let enviados: UInt32
    let hora: Date
}

struct Teste {
    let download: Double   // Mbps
    let upload: Double     // Mbps
    let latencia: Double?  // ms
    let hora: Date
}

enum Velocidade {
    /// Bytes acumulados da interface (contadores de 32 bits do sistema)
    static func contadores(_ bsd: String) -> Contadores? {
        var lista: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&lista) == 0 else { return nil }
        defer { freeifaddrs(lista) }
        var p = lista
        while let atual = p {
            let i = atual.pointee
            if String(cString: i.ifa_name) == bsd, let end = i.ifa_addr,
               end.pointee.sa_family == UInt8(AF_LINK), let dados = i.ifa_data {
                let d = dados.assumingMemoryBound(to: if_data.self).pointee
                return Contadores(recebidos: d.ifi_ibytes, enviados: d.ifi_obytes, hora: Date())
            }
            p = i.ifa_next
        }
        return nil
    }

    /// Teste com o networkQuality do macOS. Demora uns 20 s; chamar fora da thread principal.
    static func testar(_ bsd: String) -> Teste? {
        let processo = Process()
        processo.executableURL = URL(fileURLWithPath: "/usr/bin/networkQuality")
        processo.arguments = ["-c", "-I", bsd]
        let saida = Pipe()
        processo.standardOutput = saida
        processo.standardError = FileHandle.nullDevice
        do { try processo.run() } catch { return nil }
        let dados = saida.fileHandleForReading.readDataToEndOfFile()
        processo.waitUntilExit()
        guard processo.terminationStatus == 0,
              let json = try? JSONSerialization.jsonObject(with: dados) as? [String: Any],
              let baixar = json["dl_throughput"] as? Double,
              let subir = json["ul_throughput"] as? Double else { return nil }
        return Teste(download: baixar / 1_000_000, upload: subir / 1_000_000,
                     latencia: json["base_rtt"] as? Double, hora: Date())
    }
}
