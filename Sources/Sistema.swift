import AppKit
import IOKit
import IOKit.ps
import SystemConfiguration

struct Monitor: Identifiable {
    let id: CGDirectDisplayID
    let nome: String
    let detalhe: String
}

struct Disco: Identifiable {
    let url: URL
    let nome: String
    var id: URL { url }
}

enum Sistema {
    @MainActor
    static func monitoresExternos() -> [Monitor] {
        NSScreen.screens.compactMap { tela in
            guard let n = tela.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
            let id = CGDirectDisplayID(n.uint32Value)
            if CGDisplayIsBuiltin(id) != 0 { return nil }
            var detalhe = ""
            if let modo = CGDisplayCopyDisplayMode(id) {
                detalhe = "\(modo.pixelWidth)×\(modo.pixelHeight)"
                if modo.refreshRate > 0 { detalhe += "  \(Int(modo.refreshRate.rounded())) Hz" }
            }
            return Monitor(id: id, nome: tela.localizedName, detalhe: detalhe)
        }
    }

    /// Aparelhos USB no mesmo barramento do controlador da dock (sem os hubs)
    static func usb(barramento: Int) -> [String] {
        var iterador: io_iterator_t = 0
        guard IOServiceGetMatchingServices(0, IOServiceMatching("IOUSBHostDevice"), &iterador) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterador) }
        var nomes: [String] = []
        var servico = IOIteratorNext(iterador)
        while servico != 0 {
            func valor(_ chave: String) -> Any? {
                IORegistryEntryCreateCFProperty(servico, chave as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
            }
            let local = (valor("locationID") as? NSNumber)?.intValue ?? 0
            let classe = (valor("bDeviceClass") as? NSNumber)?.intValue ?? 0
            let produto = (valor("idProduct") as? NSNumber)?.intValue ?? 0
            let fabricante = (valor("idVendor") as? NSNumber)?.intValue ?? 0
            let controlador = fabricante == 0x413c && produto == 0xb06e
            if local >> 24 == barramento && classe != 9 && !controlador {
                nomes.append(valor("USB Product Name") as? String ?? "Aparelho USB")
            }
            IOObjectRelease(servico)
            servico = IOIteratorNext(iterador)
        }
        return nomes.sorted()
    }

    /// Nome BSD (en5, en7…) da placa de rede da dock
    static func interfaceDock() -> String? {
        let interfaces = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] ?? []
        for i in interfaces {
            let nome = SCNetworkInterfaceGetLocalizedDisplayName(i) as String? ?? ""
            if nome.contains("Dell"), let bsd = SCNetworkInterfaceGetBSDName(i) as String? { return bsd }
        }
        return nil
    }

    static func rede() -> String {
        guard let bsd = interfaceDock() else { return "Não encontrada" }
        if let ip = ipv4(bsd) { return "Cabo (\(ip))" }
        return "Sem conexão"
    }

    private static func ipv4(_ bsd: String) -> String? {
        var lista: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&lista) == 0 else { return nil }
        defer { freeifaddrs(lista) }
        var p = lista
        while let atual = p {
            let i = atual.pointee
            if String(cString: i.ifa_name) == bsd, let end = i.ifa_addr, end.pointee.sa_family == UInt8(AF_INET) {
                var texto = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(end, socklen_t(end.pointee.sa_len), &texto, socklen_t(texto.count), nil, 0, NI_NUMERICHOST) == 0 {
                    return String(cString: texto)
                }
            }
            p = i.ifa_next
        }
        return nil
    }

    static func energia() -> String {
        guard let info = IOPSCopyExternalPowerAdapterDetails()?.takeRetainedValue() as? [String: Any] else {
            return "Na bateria"
        }
        if let watts = info["Watts"] as? Int { return "Na tomada, \(watts) W" }
        return "Na tomada"
    }

    static func discos() -> [Disco] {
        let chaves: [URLResourceKey] = [.volumeNameKey, .volumeIsInternalKey]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: chaves, options: [.skipHiddenVolumes]) ?? []
        return urls.compactMap { url in
            guard let v = try? url.resourceValues(forKeys: Set(chaves)),
                  v.volumeIsInternal == false, url.path.hasPrefix("/Volumes/") else { return nil }
            return Disco(url: url, nome: v.volumeName ?? url.lastPathComponent)
        }
    }
}
