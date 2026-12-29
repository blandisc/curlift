import SceneKit
import simd

/// Construye el árbol de nodos de SceneKit a partir del maniquí. Cada articulación es un nodo
/// con su rotación local; la geometría de cada segmento cuelga del nodo de su articulación,
/// así que al rotar el hombro se mueve todo el brazo.
enum Cuerpo {
    /// `visibles`: si se da, solo esas articulaciones llevan geometría (para medir el encuadre cerrado).
    static func nodo(_ m: Maniqui, material: SCNMaterial, visibles: Set<Articulacion>? = nil) -> SCNNode {
        var nodos: [Articulacion: SCNNode] = [:]
        let raiz = SCNNode()
        for a in Articulacion.allCases {
            let n = SCNNode()
            n.name = "\(a)"
            n.simdPosition = a.padre == nil ? m.raiz : m.desplazamiento(a)
            n.simdOrientation = m[a]
            for pieza in piezas(a) where visibles?.contains(a) ?? true {
                pieza.geometry?.materials = [material]
                n.addChildNode(pieza)
            }
            if let p = a.padre { nodos[p]!.addChildNode(n) } else { raiz.addChildNode(n) }
            nodos[a] = n
        }
        return raiz
    }

    // MARK: - Piezas del maniquí

    private static func esfera(_ r: Float, en p: V3 = .zero) -> SCNNode {
        let s = SCNSphere(radius: CGFloat(r))
        s.segmentCount = 48
        let n = SCNNode(geometry: s)
        n.simdPosition = p
        return n
    }

    /// Segmento de extremidad que cuelga de la articulación: cono redondeado entre dos centros.
    private static func segmento(desde y0: Float, hasta y1: Float, r1: Float, r2: Float,
                                 escalaX: Float = 1, escalaZ: Float = 1) -> SCNNode {
        let g = torno(haciaAbajo(conoRedondeado(r1: r1, r2: r2, largo: y1 - y0)), escalaX: escalaX, escalaZ: escalaZ)
        let n = SCNNode(geometry: g)
        n.simdPosition = [0, -y0, 0]
        return n
    }

    private static func solido(_ p: [PuntoPerfil], x: Float, z: Float, en pos: V3 = .zero, rot: simd_quatf? = nil) -> SCNNode {
        let n = SCNNode(geometry: torno(p, escalaX: x, escalaZ: z))
        n.simdPosition = pos
        if let rot { n.simdOrientation = rot }
        return n
    }

    private static func piezas(_ a: Articulacion) -> [SCNNode] {
        switch a {
        case .cadera:
            // Pelvis: bloque redondeado, más ancho abajo.
            let p = perfil(desde: -0.105, hasta: 0.07) { t in
                (0.86 + 0.14 * sin(t * .pi * 0.9)) * tapa(t, 3.2)
            }
            return [solido(p, x: 0.105, z: 0.152, en: [0.0, 0, 0])]
        case .lumbar:
            // Cintura: un óvalo que tapa la unión entre pelvis y pecho al doblar la espalda.
            let p = perfil(desde: -0.04, hasta: 0.15) { t in tapa(t, 2.4) }
            return [solido(p, x: 0.088, z: 0.118, en: [0.005, 0, 0])]
        case .torax:
            // Pecho: angosto en la cintura, ancho en los hombros y con la parte de arriba caída.
            let p = perfil(desde: -0.02, hasta: 0.305) { t in
                let ancho = 0.74 + 0.26 * min(t / 0.62, 1)
                return ancho * tapa(t, 3.0)
            }
            return [solido(p, x: 0.106, z: 0.168, en: [0.008, 0, 0])]
        case .cuello:
            let p = perfil(desde: -0.03, hasta: 0.095) { t in 0.9 * tapa(t, 4) + 0.1 }
            return [solido(p, x: 0.042, z: 0.042, en: [0.006, 0, 0])]
        case .cabeza:
            // Cabeza en forma de huevo, con la parte angosta (mentón) hacia adelante y abajo.
            let p = perfil(desde: -0.118, hasta: 0.118) { t in
                (0.80 + 0.20 * t) * tapa(t, 2.15)
            }
            return [solido(p, x: 0.098, z: 0.079, en: [0.018, 0.095, 0], rot: rotZ(22))]
        case .hombroD, .hombroI:
            return [esfera(0.05), segmento(desde: 0.06, hasta: 0.245, r1: 0.046, r2: 0.035)]
        case .codoD, .codoI:
            return [esfera(0.037), segmento(desde: 0.05, hasta: 0.215, r1: 0.038, r2: 0.028, escalaZ: 1.08)]
        case .munecaD, .munecaI:
            // Mano tipo manopla: plana (delgada en X) y un poco más ancha que la muñeca.
            let p = perfil(desde: -0.17, hasta: 0.0) { t in
                let u = 1 - t // 0 en la punta de los dedos, 1 en la muñeca
                return (0.78 + 0.22 * sin(min(u * 1.6, 1) * .pi * 0.5)) * tapa(t, 2.6)
            }
            return [esfera(0.027), solido(p, x: 0.024, z: 0.043, en: [0, -0.012, 0])]
        case .musloD, .musloI:
            return [esfera(0.066), segmento(desde: 0.07, hasta: 0.365, r1: 0.07, r2: 0.05)]
        case .rodillaD, .rodillaI:
            return [esfera(0.05), segmento(desde: 0.06, hasta: 0.37, r1: 0.05, r2: 0.033)]
        case .tobilloD, .tobilloI:
            // Pie: sólido de revolución acostado (a lo largo de +X), plano por debajo.
            let p = perfil(desde: -0.055, hasta: 0.19) { t in
                (0.82 + 0.18 * sin(t * .pi * 0.8)) * tapa(t, 2.4)
            }
            let pie = solido(p, x: 0.034, z: 0.043, en: [0, -0.038, 0], rot: rotZ(-90))
            return [esfera(0.034), pie]
        }
    }
}
