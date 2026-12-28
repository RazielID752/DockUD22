import SwiftUI
import SceneKit

/// Dock em 3D (Resources/dock.malha). Cena parada: só redesenha quando o usuário arrasta.
struct Dock3D: NSViewRepresentable {
    let conectada: Bool

    func makeNSView(context: Context) -> SCNView {
        let vista = SCNView()
        vista.scene = Self.cena
        vista.backgroundColor = .clear
        vista.antialiasingMode = .multisampling2X
        vista.autoenablesDefaultLighting = false
        vista.allowsCameraControl = true
        return vista
    }

    func updateNSView(_ vista: SCNView, context: Context) {
        let cor: NSColor = conectada ? .white : .systemRed
        vista.scene?.rootNode.childNode(withName: "led", recursively: true)?
            .geometry?.firstMaterial?.diffuse.contents = cor
    }

    /// Cinzas de cada parte, clareados para aparecer no painel escuro
    private static let tons: [String: CGFloat] = [
        "casca": 0.34, "tampa": 0.39, "painel": 0.26, "furo": 0.04,
        "metal": 0.55, "lingua": 0.13, "pe": 0.10]

    private struct Grupo: Decodable {
        let nome: String
        let vertices: Int
        let indices: Int
    }

    private static func material(_ nome: String) -> SCNMaterial {
        let m = SCNMaterial()
        m.isDoubleSided = true
        if nome.hasPrefix("m_") {          // logo e rótulos: recortes transparentes
            m.lightingModel = .constant
            m.diffuse.contents = Bundle.main.url(forResource: String(nome.dropFirst(2)), withExtension: "png")
                .flatMap { NSImage(contentsOf: $0) } ?? NSColor.clear
            m.writesToDepthBuffer = false
        } else {                           // todo o resto é opaco
            m.lightingModel = nome == "led" ? .constant : .lambert
            m.diffuse.contents = nome == "led" ? NSColor.white : NSColor(white: tons[nome] ?? 0.3, alpha: 1)
        }
        return m
    }

    /// Lê Resources/dock.malha: tamanho do JSON, JSON com os grupos e, para cada grupo,
    /// vértices (posição, normal, uv em float32) seguidos dos índices (uint32). Medidas em metros.
    private static func modelo() -> SCNNode {
        let dock = SCNNode()
        guard let url = Bundle.main.url(forResource: "dock", withExtension: "malha"),
              let dados = try? Data(contentsOf: url), dados.count > 4 else { return dock }
        let tamanho = dados.prefix(4).reversed().reduce(0) { $0 << 8 | Int($1) }
        guard dados.count >= 4 + tamanho,
              let grupos = try? JSONDecoder().decode([Grupo].self, from: dados.subdata(in: 4..<(4 + tamanho)))
        else { return dock }

        var inicio = 4 + tamanho
        for g in grupos {
            let passo = 32
            let fimVertices = inicio + g.vertices * passo
            let fim = fimVertices + g.indices * 4
            guard fim <= dados.count else { break }
            let vertices = dados.subdata(in: inicio..<fimVertices)
            func fonte(_ tipo: SCNGeometrySource.Semantic, _ componentes: Int, _ deslocamento: Int) -> SCNGeometrySource {
                SCNGeometrySource(data: vertices, semantic: tipo, vectorCount: g.vertices,
                                  usesFloatComponents: true, componentsPerVector: componentes,
                                  bytesPerComponent: 4, dataOffset: deslocamento, dataStride: passo)
            }
            let elemento = SCNGeometryElement(data: dados.subdata(in: fimVertices..<fim), primitiveType: .triangles,
                                              primitiveCount: g.indices / 3, bytesPerIndex: 4)
            let geometria = SCNGeometry(sources: [fonte(.vertex, 3, 0), fonte(.normal, 3, 12), fonte(.texcoord, 2, 24)],
                                        elements: [elemento])
            geometria.materials = [material(g.nome)]
            let no = SCNNode(geometry: geometria)
            no.name = g.nome
            if g.nome.hasPrefix("m_") { no.renderingOrder = 1 }
            dock.addChildNode(no)
            inicio = fim
        }
        return dock
    }

    private static let cena: SCNScene = {
        let cena = SCNScene()

        // o arquivo está em metros: 0,166 de largura vira 10 unidades
        let escala: CGFloat = 10 / 0.166
        let dock = modelo()
        dock.scale = SCNVector3(escala, escala, escala)
        dock.position.y = -0.016 * escala
        let giro = SCNNode()
        giro.addChildNode(dock)
        giro.eulerAngles.y = -0.55
        cena.rootNode.addChildNode(giro)

        func luz(_ tipo: SCNLight.LightType, _ intensidade: CGFloat, _ x: CGFloat, _ y: CGFloat) {
            let no = SCNNode()
            no.light = SCNLight()
            no.light?.type = tipo
            no.light?.intensity = intensidade
            no.eulerAngles = SCNVector3(x, y, 0)
            cena.rootNode.addChildNode(no)
        }
        luz(.ambient, 650, 0, 0)
        luz(.directional, 600, -1.0, -0.5)
        luz(.directional, 250, -0.3, 0.9)

        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 30
        camera.position = SCNVector3(0, 10.8, 13.75)
        camera.look(at: SCNVector3(0, 0, 0))
        cena.rootNode.addChildNode(camera)

        return cena
    }()
}

/// Ícone da barra de menus: desenho pequeno feito a partir do 3D.
/// É um "template", então o macOS pinta de acordo com o tema da barra.
enum IconeDock {
    static let imagem: NSImage = {
        guard let url = Bundle.main.url(forResource: "icone@2x", withExtension: "png"),
              let img = NSImage(contentsOf: url), let rep = img.representations.first
        else { return NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: "Dock") ?? NSImage() }
        img.size = NSSize(width: CGFloat(rep.pixelsWide) / 2, height: CGFloat(rep.pixelsHigh) / 2)
        img.isTemplate = true
        return img
    }()
}
