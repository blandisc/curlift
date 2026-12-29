import AppKit
import Metal
import SceneKit
import simd

enum Modo: String, CaseIterable { case claro, oscuro }

/// Pase de render: el sombreado (todo en un gris claro neutro, con luz y sombras) o la máscara del equipo
/// (blanco donde el equipo se ve, negro donde lo tapa el cuerpo, transparente en el fondo).
enum Pase { case sombreado, mascara }

/// Partes del cuerpo y del equipo que puede abarcar un encuadre.
enum Parte: Hashable {
    /// `muslos`: solo los muslos (sin espinillas ni pies), para el encuadre cerrado de sentadillas y zancadas.
    /// `espinillas`: espinillas y pies, para que la pantorrilla en máquina se distinga de la prensa a 48 pt.
    case tronco, brazos, piernas, muslos, espinillas, carga

    var articulaciones: [Articulacion] {
        switch self {
        case .tronco: [.cadera, .lumbar, .torax, .cuello, .cabeza]
        case .brazos: [.hombroD, .codoD, .munecaD, .hombroI, .codoI, .munecaI]
        case .piernas: [.musloD, .rodillaD, .tobilloD, .musloI, .rodillaI, .tobilloI]
        case .muslos: [.musloD, .musloI]
        case .espinillas: [.rodillaD, .tobilloD, .rodillaI, .tobilloI]
        case .carga: []
        }
    }
}

/// El color del cuerpo en cada modo, como multiplicador del sombreado. El sombreado sale con el cuerpo en
/// `Estudio.grisCuerpo`; en oscuro casi no se toca (gris muy claro) y en claro se oscurece a grafito.
/// La app usa los mismos valores (`ExerciseArtwork.bodyInk` en CenitDesign).
enum Tinta {
    static let claro: UInt32 = 0x7F8189
    static let oscuro: UInt32 = 0xF4F4F6
    static func cuerpo(_ m: Modo) -> UInt32 { m == .claro ? claro : oscuro }
}

/// Cámara única para todos los ejercicios: ortográfica (sin perspectiva, el tamaño no depende
/// de la distancia), vista 3/4 desde el lado derecho y un poco por encima.
enum Camara {
    static let giro: Float = 36       // grados desde el perfil puro hacia el frente
    static let elevacion: Float = 14   // grados por encima del horizonte
    static var haciaCamara: V3 {
        let g = rad(giro), e = rad(elevacion)
        return simd_normalize([sin(g) * cos(e), sin(e), cos(g) * cos(e)])
    }
    static var derecha: V3 { simd_normalize(simd_cross([0, 1, 0], haciaCamara)) }
    static var arriba: V3 { simd_cross(haciaCamara, derecha) }
}

/// Encuadre: a qué punto mira la cámara y cuánto abarca (media altura visible, en metros).
struct Encuadre {
    var centro: V3
    var escala: Float
}

@MainActor
final class Estudio {
    let dispositivo: MTLDevice

    /// Gris del cuerpo en el sombreado. Alto, para que en oscuro quede casi blanco sin multiplicar.
    static let grisCuerpo: CGFloat = 0.86
    /// Gris del equipo en el sombreado: la app lo multiplica por el color del tipo.
    static let grisEquipo: CGFloat = 0.95

    init() {
        guard let d = MTLCreateSystemDefaultDevice() else { fatalError("No hay Metal en este equipo") }
        dispositivo = d
    }

    // MARK: Materiales

    func materialCuerpo(_ pase: Pase) -> SCNMaterial {
        let m = SCNMaterial()
        if pase == .mascara {
            m.lightingModel = .constant
            m.diffuse.contents = NSColor.black
            return m
        }
        m.lightingModel = .blinn
        m.diffuse.contents = NSColor(white: Estudio.grisCuerpo, alpha: 1)
        m.locksAmbientWithDiffuse = true
        m.specular.contents = NSColor(white: 0.04, alpha: 1)
        m.shininess = 0.15
        return m
    }

    func materialEquipo(_ pase: Pase) -> SCNMaterial {
        let m = SCNMaterial()
        if pase == .mascara {
            m.lightingModel = .constant
            m.diffuse.contents = NSColor.white
            return m
        }
        // Menos luz ambiente que el cuerpo: las caras en sombra se oscurecen más y el equipo teñido no queda plano.
        m.lightingModel = .blinn
        m.diffuse.contents = NSColor(white: Estudio.grisEquipo, alpha: 1)
        m.locksAmbientWithDiffuse = false
        m.ambient.contents = NSColor(white: 0.35, alpha: 1)
        m.specular.contents = NSColor(white: 0.16, alpha: 1)
        m.shininess = 0.35
        return m
    }

    // MARK: Escena

    /// `foco`: solo esas partes (para medir el encuadre cerrado). Sin luces ni sombras de contacto en la máscara.
    func escena(_ f: Fase, _ pase: Pase, foco: Set<Parte>? = nil) -> SCNScene {
        let s = SCNScene()
        s.background.contents = NSColor.clear
        let contenido = SCNNode()
        contenido.simdOrientation = rotY(f.giro)
        s.rootNode.addChildNode(contenido)
        let visibles = foco.map { Set($0.flatMap(\.articulaciones)) }
        if f.cuerpo {
            contenido.addChildNode(Cuerpo.nodo(f.maniqui, material: materialCuerpo(pase), visibles: visibles))
        }
        let me = materialEquipo(pase)
        for e in f.equipo where foco == nil || (foco!.contains(.carga) && e.esCarga) {
            contenido.addChildNode(e.nodo(me))
        }
        if pase == .sombreado { luces(s) }
        if pase == .sombreado && f.piso {
            // Sombra de contacto: manchas suaves bajo los apoyos (pies, rodillas, manos, patas, discos en el piso).
            // Ancla la figura sin dibujar un piso.
            var apoyos = f.equipo.flatMap(\.apoyos)
            let w = f.maniqui.mundo()
            if f.cuerpo {
                for t in [Articulacion.tobilloD, .tobilloI] where w[t.rawValue].pos.y < 0.14 {
                    let p = w[t.rawValue].pos
                    let adelante = simd_normalize(w[t.rawValue].rot.act([1, 0, 0]) * V3(1, 0, 1) + V3(0.0001, 0, 0))
                    apoyos.append((p + adelante * 0.06 - [0, p.y, 0], 0.40, 0.20))
                }
                for r in [Articulacion.rodillaD, .rodillaI] where w[r.rawValue].pos.y < 0.10 {
                    let p = w[r.rawValue].pos
                    apoyos.append(([p.x, 0, p.z], 0.22, 0.18))
                }
                for (mu, lado) in [(Articulacion.munecaD, Lado.derecho), (.munecaI, .izquierdo)] where w[mu.rawValue].pos.y < 0.14 {
                    let p = f.maniqui.palma(lado)
                    apoyos.append(([p.x, 0, p.z], 0.22, 0.16))
                }
            }
            for (c, ax, az) in apoyos {
                let plano = SCNPlane(width: CGFloat(ax), height: CGFloat(az))
                let mp = SCNMaterial()
                mp.lightingModel = .constant
                mp.diffuse.contents = Estudio.mancha
                mp.transparency = 0.30
                mp.writesToDepthBuffer = false
                mp.isDoubleSided = true
                plano.materials = [mp]
                let n = SCNNode(geometry: plano)
                n.simdPosition = [c.x, 0.001, c.z]
                n.simdOrientation = rotX(-90)
                n.renderingOrder = -10
                contenido.addChildNode(n)
            }
        }
        return s
    }

    /// Degradado radial negro → transparente para las sombras de contacto.
    static let mancha: CGImage = {
        let l = 256
        let ctx = Imagen.contexto(l, l)
        let g = CGGradient(colorsSpace: Imagen.espacio, colors: [
            CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1),
            CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.55),
            CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0),
        ] as CFArray, locations: [0, 0.45, 1])!
        ctx.drawRadialGradient(g, startCenter: CGPoint(x: l / 2, y: l / 2), startRadius: 0,
                               endCenter: CGPoint(x: l / 2, y: l / 2), endRadius: CGFloat(l / 2), options: [])
        return ctx.makeImage()!
    }()

    /// Luz de estudio fija respecto a la cámara: principal arriba-adelante, relleno suave del
    /// otro lado, contraluz para recortar la silueta y un ambiente bajo.
    private func luces(_ s: SCNScene) {
        func direccional(_ desde: V3, _ intensidad: CGFloat, sombra: Bool = false) {
            let l = SCNLight()
            l.type = .directional
            l.intensity = intensidad
            l.color = NSColor.white
            if sombra {
                l.castsShadow = true
                l.shadowMode = .forward
                l.shadowSampleCount = 32
                l.shadowRadius = 10
                l.shadowMapSize = CGSize(width: 4096, height: 4096)
                l.shadowColor = NSColor(white: 0, alpha: 0.38)
                l.orthographicScale = 2.6
                l.zNear = 0.1
                l.zFar = 20
                l.shadowBias = 0.06
            }
            let n = SCNNode()
            n.light = l
            n.simdPosition = simd_normalize(desde) * 8 + [0, 1, 0]
            n.simdLook(at: [0, 1, 0])
            s.rootNode.addChildNode(n)
        }
        let cam = Camara.haciaCamara, der = Camara.derecha
        direccional(cam * 0.7 + der * 0.55 + [0, 1.1, 0], 980, sombra: true)
        direccional(cam * 0.8 - der * 0.9 + [0, 0.1, 0], 300)
        direccional(-cam * 1.0 - der * 0.3 + [0, 0.8, 0], 360)
        let amb = SCNLight()
        amb.type = .ambient
        amb.intensity = 230
        amb.color = NSColor(white: 1, alpha: 1)
        let na = SCNNode()
        na.light = amb
        s.rootNode.addChildNode(na)
    }

    // MARK: Render

    func camara(_ e: Encuadre) -> SCNNode {
        let c = SCNCamera()
        c.usesOrthographicProjection = true
        c.orthographicScale = Double(e.escala)
        c.zNear = 0.1
        c.zFar = 50
        let n = SCNNode()
        n.camera = c
        n.simdPosition = e.centro + Camara.haciaCamara * 20
        n.simdLook(at: e.centro, up: [0, 1, 0], localFront: [0, 0, -1])
        return n
    }

    /// Render sin pantalla con Metal. Se dibuja al doble y se reduce para bordes limpios.
    func render(_ escena: SCNScene, _ e: Encuadre, lado: Int) -> CGImage {
        let r = SCNRenderer(device: dispositivo, options: nil)
        r.scene = escena
        let cam = camara(e)
        escena.rootNode.addChildNode(cam)
        r.pointOfView = cam
        r.autoenablesDefaultLighting = false
        let grande = lado * 2
        let img = r.snapshot(atTime: 0, with: CGSize(width: grande, height: grande), antialiasingMode: .multisampling4X)
        cam.removeFromParentNode()
        var rect = CGRect(x: 0, y: 0, width: grande, height: grande)
        guard let cg = img.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { fatalError("Sin imagen") }
        return Imagen.reducir(cg, a: lado)
    }

    /// Puntos de la silueta (en metros, en el plano de la cámara) de unas fases.
    private func silueta(_ fases: [Fase], foco: Set<Parte>?) -> [(Float, Float)] {
        let base = Encuadre(centro: [0, 1.0, 0], escala: 2.3)
        let lado = 460
        var puntos: [(Float, Float)] = []
        for f in fases {
            let img = render(escena(f, .mascara, foco: foco), base, lado: lado)
            let px = Imagen.alfa(img)
            for y in 0..<lado { for x in 0..<lado where px[y * lado + x] > 8 {
                let u = (Float(x) + 0.5) / Float(lado) * 2 - 1
                let w = 1 - (Float(y) + 0.5) / Float(lado) * 2
                puntos.append((u * base.escala, w * base.escala))
            } }
        }
        return puntos
    }

    private func centro(_ cx: Float, _ cy: Float) -> V3 {
        V3(0, 1.0, 0) + Camara.derecha * cx + Camara.arriba * cy
    }

    /// Encuadre abierto, común a las dos fases: mide la silueta real de cada fase y ajusta un círculo que
    /// contenga ambas. Así la animación no salta.
    func encuadre(_ fases: [Fase], llenado: Float = 0.90, escalaMinima: Float = 1.0) -> Encuadre {
        let puntos = silueta(fases, foco: nil)
        guard !puntos.isEmpty else { return Encuadre(centro: [0, 1, 0], escala: 1.8) }
        let xs = puntos.map(\.0), ys = puntos.map(\.1)
        let cx = (xs.min()! + xs.max()!) / 2, cy = (ys.min()! + ys.max()!) / 2
        var r: Float = 0
        for (x, y) in puntos { r = max(r, ((x - cx) * (x - cx) + (y - cy) * (y - cy)).squareRoot()) }
        return Encuadre(centro: centro(cx, cy), escala: max(r / llenado, escalaMinima))
    }

    /// Encuadre cerrado para tamaños chicos (48 pt o menos): solo las partes del foco (por omisión tronco,
    /// brazos y la carga), común a las dos fases. El cuadro que las contiene se inscribe casi completo en el
    /// círculo: las esquinas se recortan, a cambio de que la figura se lea a 40 pt.
    /// Hasta dónde se toma en cuenta la carga fuera del cuerpo en el encuadre cerrado (metros).
    let margenCarga: Float = 0.14

    func encuadreCerrado(_ fases: [Fase], foco: Set<Parte>, llenado: Float = 1.06, escalaMinima: Float = 0.42) -> Encuadre {
        // Primero el cuerpo del foco; luego la carga, pero solo lo que queda cerca del cuerpo: los discos de
        // una barra de 2 m se recortan en vez de alejar la cámara.
        var puntos = silueta(fases, foco: foco.subtracting([.carga]))
        guard !puntos.isEmpty else { return Encuadre(centro: [0, 1, 0], escala: 1.0) }
        if foco.contains(.carga) {
            let bx0 = puntos.map(\.0).min()! - margenCarga, bx1 = puntos.map(\.0).max()! + margenCarga
            let by0 = puntos.map(\.1).min()! - margenCarga, by1 = puntos.map(\.1).max()! + margenCarga
            puntos += silueta(fases, foco: [.carga]).filter { $0.0 >= bx0 && $0.0 <= bx1 && $0.1 >= by0 && $0.1 <= by1 }
        }
        let xs = puntos.map(\.0), ys = puntos.map(\.1)
        let x0 = xs.min()!, x1 = xs.max()!, y0 = ys.min()!, y1 = ys.max()!
        let cx = (x0 + x1) / 2, cy = (y0 + y1) / 2
        let media = max(x1 - x0, y1 - y0) / 2
        // Entre el lado mayor del cuadro y la diagonal: recorta las esquinas, no los lados.
        let diagonal = (((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0)).squareRoot()) / 2
        let r = min(diagonal, media * llenado)
        return Encuadre(centro: centro(cx, cy), escala: max(r, escalaMinima))
    }
}
