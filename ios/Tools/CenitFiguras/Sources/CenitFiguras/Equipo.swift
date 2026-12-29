import SceneKit
import simd

/// El equipo, descrito como datos. Se construye con el material que toque en cada pase
/// (color o máscara). Las máquinas se arman con piezas sueltas (`caja`, `tubo`, `rodillo`) desde
/// `Maquinas`; lo que se sujeta con la mano (la carga) son casos propios.
enum Equipo {
    // MARK: Carga (lo que se sujeta; entra en el encuadre cerrado)

    /// Barra olímpica a lo largo de Z, centrada en `centro`. `discos`: cuántos discos grandes por lado.
    /// `largo`: 2.05 la olímpica; las cortas (Z, curl) miden 1.2 y llevan discos chicos.
    case barra(centro: V3, discos: Int = 1, largo: Float = 2.05, radioDisco: Float = Equipo.radioDisco)
    /// Mancuerna con el mango a lo largo de `eje`.
    case mancuerna(centro: V3, eje: V3 = [0, 0, 1])
    /// Kettlebell: el centro de la bola y hacia dónde sale el asa.
    case kettlebell(centro: V3, arriba: V3 = [0, 1, 0])
    /// Agarre de polea en las manos.
    case agarre(Agarre, manos: [V3])
    /// Banda elástica o cuerda de saltar: un tubo delgado que pasa por estos puntos.
    case banda(puntos: [V3], radio: Float = 0.009)
    /// Barra Z corta: el tramo del centro en zigzag entre las manos. `eje`: a lo largo de la barra; `onda`: hacia
    /// dónde salen las curvas (perpendicular al eje).
    case barraZ(centro: V3, eje: V3 = [0, 0, 1], onda: V3 = [1, 0, 0])
    /// Disco suelto con su eje en cualquier dirección (la punta cargada de una barra en landmine o en T).
    case disco(centro: V3, eje: V3, radio: Float = 0.17)
    /// Rueda abdominal: la rueda con el eje a lo largo de Z y un mango a cada lado.
    case ruedaAbdominal(centro: V3)
    /// Barra hexagonal: el marco alrededor de la persona (en el plano XZ), los mangos a los lados a lo largo de X y
    /// las fundas con un disco hacia afuera en Z.
    case barraHex(centro: V3)
    /// Balón: el medicinal (radio 0.11, se sujeta) o la pelota de ejercicio (radio 0.30, sostiene el cuerpo). Solo el
    /// chico cuenta como carga.
    case balon(centro: V3, radio: Float)

    // MARK: Estructura

    /// Banco plano: el cojín va de `desde` a `hasta` en X, con la cara de arriba a `altura`.
    case banco(desde: Float, hasta: Float, altura: Float = 0.44)
    /// Banco inclinado: asiento horizontal y respaldo a `angulo` grados del piso. `bisagra` es el punto
    /// (sobre la cara de arriba) donde se unen. Con ángulo negativo es declinado (la cabeza abajo).
    case bancoInclinado(bisagra: V3, angulo: Float, largoRespaldo: Float = 0.82, largoAsiento: Float = 0.36)
    /// Barra de dominadas a lo largo de Z a cierta altura.
    case barraDominadas(altura: Float, x: Float = 0)
    /// Rack: dos postes en `x`, separados en Z, con ganchos a `gancho` de altura.
    case rack(x: Float, gancho: Float, alto: Float = 2.2)
    /// Guías de una máquina Smith en `x`.
    case smith(x: Float, alto: Float = 2.15)
    /// Torre de polea con la rueda a la altura de `polea`. La torre queda detrás de la rueda en X.
    case torre(polea: V3, haciaX: Float = 1)
    /// Cable entre dos puntos.
    case cable(desde: V3, hasta: V3)
    /// Paralelas para fondos: dos barras a lo largo de X a `altura`.
    case paralelas(altura: Float, x: Float = 0, separacion: Float = 0.27)
    /// Una caja con canto redondeado (cojín, marco, plataforma), girada `giro` grados sobre Z.
    case caja(tam: V3, centro: V3, giro: Float = 0, chaflan: Float = 0.012)
    /// Un tubo del marco.
    case tubo(de: V3, a: V3, radio: Float = 0.025)
    /// Rodillo acolchado a lo largo de Z (los de las piernas en el curl femoral, la prensa de pantorrilla).
    case rodillo(centro: V3, largo: Float = 0.34, radio: Float = 0.055)
    /// Disco suelto (el volante de la bici, del remo o de la caminadora), con el eje a lo largo de Z.
    case volante(centro: V3, radio: Float, grosor: Float = 0.06)

    enum Agarre {
        /// Cuerda de tríceps o face pull: dos tramos que salen de un nudo hacia cada mano.
        case cuerda(nudo: V3)
        /// Barra recta corta (tríceps en polea) o larga (jalón al pecho), entre las manos.
        case barra(largo: Float)
        /// Estribo de una mano (aperturas en polea). `eje`: hacia dónde va el mango.
        case estribo(eje: V3)
    }

    /// Radio de los discos. Un poco menor que el real (0.225 m) para que no tapen la figura.
    static let radioDisco: Float = 0.20

    /// Lo que se sujeta con la mano: entra en el encuadre cerrado.
    var esCarga: Bool {
        switch self {
        case .barra, .mancuerna, .kettlebell, .agarre, .banda, .barraZ, .disco, .ruedaAbdominal, .barraHex: true
        case let .balon(_, r): r < 0.2
        default: false
        }
    }

    /// Dónde toca el piso: centro y tamaño (X, Z) de la sombra de contacto.
    var apoyos: [(V3, Float, Float)] {
        switch self {
        case let .barra(c, _, _, r) where c.y < r + 0.05:
            return [([c.x, 0, 0.72], 0.40, 0.22), ([c.x, 0, -0.72], 0.40, 0.22)]
        case let .banco(x0, x1, _):
            return [([(x0 + x1) / 2, 0, 0], x1 - x0 + 0.25, 0.6)]
        case let .bancoInclinado(b, _, _, la):
            return [([b.x - 0.1, 0, 0], la + 0.8, 0.6)]
        case let .rack(x, _, _):
            return [([x, 0, 0.62], 0.7, 0.3), ([x, 0, -0.62], 0.7, 0.3)]
        case let .smith(x, _):
            return [([x, 0, 0], 0.8, 1.7)]
        case let .torre(p, h):
            return [([p.x - h * 0.12, 0, p.z], 0.6, 0.6)]
        case let .paralelas(_, x, _):
            return [([x, 0, 0], 1.2, 0.9)]
        case let .caja(t, c, _, _) where c.y - t.y / 2 < 0.04:
            return [([c.x, 0, c.z], t.x + 0.25, t.z + 0.25)]
        case let .kettlebell(c, _) where c.y < 0.14:
            return [([c.x, 0, c.z], 0.32, 0.32)]
        case let .mancuerna(c, _) where c.y < 0.1:
            return [([c.x, 0, c.z], 0.36, 0.36)]
        case let .ruedaAbdominal(c) where c.y < 0.12:
            return [([c.x, 0, c.z], 0.30, 0.34)]
        case let .balon(c, r) where c.y < r + 0.03:
            return [([c.x, 0, c.z], r * 1.6, r * 1.6)]
        case let .barraHex(c) where c.y < Equipo.radioDisco + 0.05:
            return [([c.x, 0, 0.78], 0.40, 0.22), ([c.x, 0, -0.78], 0.40, 0.22)]
        default:
            return []
        }
    }

    func nodo(_ mat: SCNMaterial) -> SCNNode {
        let raiz = SCNNode()
        func agrega(_ g: SCNGeometry, _ p: V3, _ rot: simd_quatf? = nil) {
            g.materials = [mat]
            let n = SCNNode(geometry: g)
            n.simdPosition = p
            if let rot { n.simdOrientation = rot }
            raiz.addChildNode(n)
        }
        func cilindroZ(_ r: Float, _ largo: Float, _ c: V3) {
            let g = SCNCylinder(radius: CGFloat(r), height: CGFloat(largo))
            g.radialSegmentCount = 48
            agrega(g, c, rotX(90))
        }
        func caja(_ t: V3, _ c: V3, chaflan: Float = 0.01, rot: simd_quatf? = nil) {
            agrega(SCNBox(width: CGFloat(t.x), height: CGFloat(t.y), length: CGFloat(t.z), chamferRadius: CGFloat(chaflan)), c, rot)
        }
        func tubo(de a: V3, a b: V3, r: Float, puntas: Bool = false) {
            let d = b - a
            guard simd_length(d) > 1e-4 else { return }
            let g = SCNCylinder(radius: CGFloat(r), height: CGFloat(simd_length(d)))
            g.radialSegmentCount = 32
            let q = simd_quatf(from: [0, 1, 0], to: simd_normalize(d))
            agrega(g, (a + b) / 2, q)
            if puntas {
                for p in [a, b] { let s = SCNSphere(radius: CGFloat(r)); s.segmentCount = 24; agrega(s, p) }
            }
        }
        /// Disco con canto redondeado (un toroide aplanado por dentro de un cilindro).
        func disco(_ r: Float, _ grosor: Float, _ c: V3) {
            let cil = SCNCylinder(radius: CGFloat(r - grosor * 0.35), height: CGFloat(grosor))
            cil.radialSegmentCount = 64
            agrega(cil, c, rotX(90))
            let toro = SCNTorus(ringRadius: CGFloat(r - grosor * 0.4), pipeRadius: CGFloat(grosor * 0.4))
            toro.ringSegmentCount = 72
            agrega(toro, c, rotX(90))
        }

        switch self {
        case let .barra(c, discos, largo, rd):
            let corta = largo < 1.6
            cilindroZ(0.0135, largo, c)
            let funda = corta ? largo * 0.5 - 0.17 : 0.83
            let tope = corta ? largo * 0.5 - 0.30 : 0.64
            for s: Float in [-1, 1] {
                cilindroZ(0.026, corta ? 0.28 : 0.40, c + [0, 0, s * funda])
                cilindroZ(0.034, 0.025, c + [0, 0, s * tope])
                for i in 0..<discos {
                    disco(rd, corta ? 0.045 : 0.055, c + [0, 0, s * (tope + 0.05 + Float(i) * 0.06)])
                }
            }
        case let .mancuerna(c, eje):
            let n = SCNNode()
            n.simdPosition = c
            n.simdOrientation = simd_quatf(from: [0, 0, 1], to: simd_normalize(eje))
            n.addChildNode(Equipo.mancuernaLocal(mat))
            raiz.addChildNode(n)
        case let .kettlebell(c, arriba):
            let n = SCNNode()
            n.simdPosition = c
            n.simdOrientation = simd_quatf(from: [0, 1, 0], to: simd_normalize(arriba))
            let bola = SCNSphere(radius: 0.095); bola.segmentCount = 48; bola.materials = [mat]
            let nb = SCNNode(geometry: bola); nb.simdScale = [1, 0.92, 1]; n.addChildNode(nb)
            let base = SCNCylinder(radius: 0.07, height: 0.02); base.materials = [mat]
            let nbase = SCNNode(geometry: base); nbase.simdPosition = [0, -0.085, 0]; n.addChildNode(nbase)
            let asa = SCNTorus(ringRadius: 0.06, pipeRadius: 0.014); asa.materials = [mat]
            let na = SCNNode(geometry: asa); na.simdPosition = [0, 0.095, 0]; na.simdOrientation = rotX(90)
            na.simdScale = [1, 1, 1.15]
            n.addChildNode(na)
            raiz.addChildNode(n)
        case let .agarre(tipo, manos):
            switch tipo {
            case let .cuerda(nudo):
                let s = SCNSphere(radius: 0.026); s.segmentCount = 24; agrega(s, nudo)
                for m in manos {
                    let d = simd_normalize(m - nudo)
                    let fin = m + d * 0.06
                    tubo(de: nudo, a: fin, r: 0.013)
                    let bola = SCNSphere(radius: 0.026); bola.segmentCount = 24; agrega(bola, fin)
                }
            case let .barra(largo):
                guard manos.count == 2 else { break }
                let c = (manos[0] + manos[1]) / 2
                let d = simd_normalize(manos[1] - manos[0])
                tubo(de: c - d * largo / 2, a: c + d * largo / 2, r: 0.014, puntas: true)
            case let .estribo(eje):
                for m in manos {
                    let e = simd_normalize(eje)
                    let a = m - e * 0.07, b = m + e * 0.07
                    tubo(de: a, a: b, r: 0.016)
                    // El triángulo del estribo hacia el cable (perpendicular al mango, hacia afuera de la palma).
                    var lado = simd_cross(e, [0, 1, 0])
                    if simd_length(lado) < 0.1 { lado = [1, 0, 0] }
                    let punta = m + simd_normalize(lado) * 0.0 + simd_normalize(simd_cross(lado, e)) * 0.09
                    tubo(de: a, a: punta, r: 0.007, puntas: true)
                    tubo(de: b, a: punta, r: 0.007, puntas: true)
                }
            }
        case let .barraZ(c, eje, onda):
            let e = simd_normalize(eje)
            let o = simd_normalize(onda - simd_dot(onda, e) * e)
            // Fundas rectas por fuera de las manos y el zigzag del centro (tres curvas suaves).
            let tramo: [(Float, Float)] = [(-0.27, 0), (-0.19, 0.035), (-0.10, -0.01), (0, 0.03), (0.10, -0.01),
                                           (0.19, 0.035), (0.27, 0)]
            let pts = tramo.map { c + e * $0.0 + o * $0.1 }
            for i in 0..<(pts.count - 1) { tubo(de: pts[i], a: pts[i + 1], r: 0.0135, puntas: true) }
            for s: Float in [-1, 1] {
                tubo(de: c + e * (s * 0.27), a: c + e * (s * 0.62), r: 0.0135)
                tubo(de: c + e * (s * 0.33), a: c + e * (s * 0.60), r: 0.026)
                tubo(de: c + e * (s * 0.315), a: c + e * (s * 0.34), r: 0.034)
                let d = SCNNode()
                d.simdPosition = c + e * (s * 0.39)
                d.simdOrientation = simd_quatf(from: [0, 0, 1], to: e)
                raiz.addChildNode(d)
                let cil = SCNCylinder(radius: 0.15 - 0.045 * 0.35, height: 0.045)
                cil.radialSegmentCount = 64; cil.materials = [mat]
                let nc = SCNNode(geometry: cil); nc.simdOrientation = rotX(90); d.addChildNode(nc)
                let toro = SCNTorus(ringRadius: CGFloat(0.15 - 0.045 * 0.4), pipeRadius: CGFloat(0.045 * 0.4))
                toro.ringSegmentCount = 72; toro.materials = [mat]
                let nt = SCNNode(geometry: toro); nt.simdOrientation = rotX(90); d.addChildNode(nt)
            }
        case let .disco(c, eje, r):
            let d = SCNNode()
            d.simdPosition = c
            d.simdOrientation = simd_quatf(from: [0, 0, 1], to: simd_normalize(eje))
            raiz.addChildNode(d)
            let g: Float = 0.05
            let cil = SCNCylinder(radius: CGFloat(r - g * 0.35), height: CGFloat(g))
            cil.radialSegmentCount = 64; cil.materials = [mat]
            let nc = SCNNode(geometry: cil); nc.simdOrientation = rotX(90); d.addChildNode(nc)
            let toro = SCNTorus(ringRadius: CGFloat(r - g * 0.4), pipeRadius: CGFloat(g * 0.4))
            toro.ringSegmentCount = 72; toro.materials = [mat]
            let nt = SCNNode(geometry: toro); nt.simdOrientation = rotX(90); d.addChildNode(nt)
        case let .balon(c, r):
            let bola = SCNSphere(radius: CGFloat(r)); bola.segmentCount = 64
            agrega(bola, c)
        case let .ruedaAbdominal(c):
            disco(0.095, 0.07, c)
            cilindroZ(0.03, 0.10, c)
            for s: Float in [-1, 1] {
                cilindroZ(0.019, 0.11, c + [0, 0, s * 0.105])
            }
        case let .barraHex(c):
            // El hexágono: puntas en ±X, lados planos en ±Z (paralelos a los mangos).
            let v: [V3] = [[0.40, 0, 0], [0.20, 0, 0.34], [-0.20, 0, 0.34], [-0.40, 0, 0], [-0.20, 0, -0.34], [0.20, 0, -0.34]]
            for i in 0..<v.count { tubo(de: c + v[i], a: c + v[(i + 1) % v.count], r: 0.017, puntas: true) }
            for s: Float in [-1, 1] {
                tubo(de: c + [-0.245, 0, s * 0.255], a: c + [0.245, 0, s * 0.255], r: 0.016, puntas: true)
                cilindroZ(0.026, 0.40, c + [0, 0, s * 0.58])
                cilindroZ(0.034, 0.025, c + [0, 0, s * 0.39])
                disco(Equipo.radioDisco, 0.055, c + [0, 0, s * 0.44])
            }
        case let .banda(puntos, r):
            for i in 0..<(puntos.count - 1) {
                tubo(de: puntos[i], a: puntos[i + 1], r: r, puntas: true)
            }
        case let .banco(x0, x1, h):
            caja([x1 - x0, 0.06, 0.29], [(x0 + x1) / 2, h - 0.03, 0], chaflan: 0.025)
            caja([x1 - x0 - 0.10, 0.04, 0.10], [(x0 + x1) / 2, h - 0.08, 0], chaflan: 0.01)
            for x in [x0 + 0.10, x1 - 0.10] {
                caja([0.05, h - 0.10, 0.05], [x, (h - 0.10) / 2 + 0.02, 0], chaflan: 0.008)
                caja([0.06, 0.03, 0.40], [x, 0.015, 0], chaflan: 0.01)
            }
        case let .bancoInclinado(b, ang, lr, la):
            // Asiento hacia +X desde la bisagra; respaldo hacia −X subiendo (o bajando si es declinado).
            caja([la, 0.06, 0.29], [b.x + la / 2, b.y - 0.03, 0], chaflan: 0.025)
            let dir = V3(-cos(rad(ang)), sin(rad(ang)), 0)
            let normal = V3(sin(rad(ang)), cos(rad(ang)), 0)
            let centro = b + dir * (lr / 2) - normal * 0.03
            caja([lr, 0.06, 0.29], centro, chaflan: 0.025, rot: rotZ(-ang))
            caja([la + 0.55, 0.05, 0.08], [b.x - 0.12, 0.05, 0], chaflan: 0.01)
            tubo(de: [b.x + la * 0.5, 0.06, 0], a: [b.x + la * 0.5, b.y - 0.06, 0], r: 0.022)
            let pie = b + dir * (lr * 0.55) - normal * 0.06
            tubo(de: [b.x - 0.05, 0.06, 0], a: pie, r: 0.022)
            if pie.y > 0.2 { tubo(de: [pie.x, 0.06, 0], a: pie, r: 0.022) }
            caja([0.06, 0.03, 0.40], [b.x + la * 0.5, 0.015, 0], chaflan: 0.01)
            caja([0.06, 0.03, 0.40], [b.x - 0.40, 0.015, 0], chaflan: 0.01)
        case let .barraDominadas(h, x):
            cilindroZ(0.016, 1.25, [x, h, 0])
            for s: Float in [-1, 1] {
                cilindroZ(0.026, 0.05, [x, h, s * 0.645])
            }
        case let .rack(x, gancho, alto):
            for s: Float in [-1, 1] {
                caja([0.07, alto, 0.07], [x, alto / 2, s * 0.62])
                caja([0.75, 0.04, 0.08], [x - 0.1, 0.02, s * 0.62])
                caja([0.11, 0.035, 0.05], [x + 0.06, gancho - 0.03, s * 0.62])
                caja([0.025, 0.07, 0.05], [x + 0.11, gancho, s * 0.62])
            }
            caja([0.07, 0.07, 1.31], [x, alto - 0.035, 0])
        case let .smith(x, alto):
            for s: Float in [-1, 1] {
                tubo(de: [x, 0.03, s * 0.72], a: [x, alto, s * 0.72], r: 0.022)
                caja([0.6, 0.04, 0.08], [x, 0.02, s * 0.72])
            }
            caja([0.08, 0.08, 1.52], [x, alto, 0])
        case let .torre(p, h):
            let x = p.x - h * 0.10
            caja([0.12, 2.15, 0.12], [x, 1.075, p.z])
            caja([0.42, 0.04, 0.42], [x, 0.02, p.z])
            let rueda = SCNCylinder(radius: 0.045, height: 0.03)
            rueda.radialSegmentCount = 32
            agrega(rueda, [p.x - h * 0.02, p.y, p.z], rotX(90))
            caja([0.06, 0.12, 0.05], [x + h * 0.06, p.y, p.z])
        case let .cable(a, b):
            tubo(de: a, a: b, r: 0.0045)
        case let .paralelas(h, x, sep):
            for s: Float in [-1, 1] {
                tubo(de: [x - 0.45, h, s * sep], a: [x + 0.45, h, s * sep], r: 0.021, puntas: true)
                for px in [x - 0.38, x + 0.38] { tubo(de: [px, 0.03, s * sep], a: [px, h, s * sep], r: 0.025) }
                caja([0.9, 0.04, 0.08], [x, 0.02, s * sep])
            }
        case let .caja(t, c, giro, ch):
            caja(t, c, chaflan: ch, rot: giro == 0 ? nil : rotZ(giro))
        case let .tubo(a, b, r):
            tubo(de: a, a: b, r: r, puntas: true)
        case let .rodillo(c, largo, r):
            let g = SCNCapsule(capRadius: CGFloat(r), height: CGFloat(largo))
            agrega(g, c, rotX(90))
        case let .volante(c, r, g):
            disco(r, g, c)
        }
        return raiz
    }

    private static func mancuernaLocal(_ mat: SCNMaterial) -> SCNNode {
        let n = SCNNode()
        func cil(_ r: Float, _ h: Float, _ z: Float) {
            let c = SCNCylinder(radius: CGFloat(r), height: CGFloat(h))
            c.radialSegmentCount = 48
            c.materials = [mat]
            let m = SCNNode(geometry: c)
            m.simdPosition = [0, 0, z]
            m.simdOrientation = rotX(90)
            n.addChildNode(m)
        }
        cil(0.016, 0.30, 0)
        for s: Float in [-1, 1] {
            cil(0.068, 0.045, s * 0.095)
            cil(0.058, 0.03, s * 0.13)
        }
        return n
    }
}

/// Máquinas y equipo grande, armados con piezas sueltas. Cada una devuelve una lista de `Equipo`.
/// Convención: la persona mira hacia +X y las máquinas se acomodan alrededor de ella.
enum Maquinas {
    /// Polea completa: torre, cable y agarre. `polea` es la rueda; el cable llega a `enganche`.
    static func polea(_ polea: V3, enganche: V3, agarre: Equipo.Agarre, manos: [V3], haciaX: Float = 1) -> [Equipo] {
        [.torre(polea: polea, haciaX: haciaX), .cable(desde: polea, hasta: enganche), .agarre(agarre, manos: manos)]
    }

    /// Asiento con respaldo. `asiento`: centro de la cara de arriba del cojín. `respaldo`: grados desde la vertical
    /// hacia atrás (0 = recto). `alto`: largo del respaldo.
    static func asiento(_ asiento: V3, respaldo: Float? = 8, alto: Float = 0.62, ancho: Float = 0.36) -> [Equipo] {
        var r: [Equipo] = [
            .caja(tam: [0.40, 0.07, ancho], centro: asiento - [0, 0.035, 0], chaflan: 0.025),
            .tubo(de: [asiento.x, 0.03, 0], a: [asiento.x, asiento.y - 0.07, 0], radio: 0.03),
            .caja(tam: [0.55, 0.04, 0.45], centro: [asiento.x - 0.05, 0.02, 0]),
        ]
        if let respaldo {
            let a = rad(respaldo)
            let base = asiento + [-0.22, 0.02, 0]
            let dir = V3(-sin(a), cos(a), 0)
            let c = base + dir * (alto / 2)
            r.append(.caja(tam: [0.07, alto, ancho], centro: c, giro: respaldo, chaflan: 0.025))
            let atras = base + dir * (alto * 0.45) + V3(-cos(a), -sin(a), 0) * 0.06
            r.append(.tubo(de: [asiento.x - 0.05, asiento.y - 0.08, 0], a: atras, radio: 0.025))
        }
        return r
    }

    /// Palanca de máquina: brazo desde el pivote hasta la mano, con el mango atravesado en Z.
    static func palanca(pivote: V3, mano: V3, mango: V3 = [0, 1, 0]) -> [Equipo] {
        let m = simd_normalize(mango)
        return [.tubo(de: pivote, a: mano, radio: 0.022), .tubo(de: mano - m * 0.07, a: mano + m * 0.07, radio: 0.018)]
    }

    /// Marco alto de una máquina (columna de discos con su tapa) en `x`, detrás o delante de la persona.
    static func columna(x: Float, alto: Float = 1.75, z: Float = 0) -> [Equipo] {
        [.caja(tam: [0.10, alto, 0.12], centro: [x, alto / 2, z], chaflan: 0.015),
         .caja(tam: [0.45, 0.04, 0.40], centro: [x, 0.02, z])]
    }

    /// Prensa de piernas a 45°: asiento reclinado, guías y la plataforma donde van los pies.
    /// `plataforma`: centro de la cara donde se apoyan los pies.
    static func prensa(asiento: V3, plataforma: V3) -> [Equipo] {
        let ang: Float = 45
        let dir = V3(cos(rad(ang)), sin(rad(ang)), 0)
        let inicio = V3(asiento.x + 0.30, 0.38, 0)
        var r: [Equipo] = [
            // Asiento y respaldo muy reclinado.
            .caja(tam: [0.42, 0.07, 0.42], centro: asiento - [0, 0.035, 0], giro: 10, chaflan: 0.025),
            .caja(tam: [0.07, 0.78, 0.42], centro: asiento + [-0.42, 0.2, 0], giro: 62, chaflan: 0.025),
            .caja(tam: [1.9, 0.06, 0.6], centro: [asiento.x + 0.55, 0.03, 0]),
            .tubo(de: [asiento.x, 0.06, 0], a: asiento - [0, 0.07, 0], radio: 0.035),
            .tubo(de: [asiento.x - 0.5, 0.06, 0], a: asiento + [-0.55, 0.05, 0], radio: 0.03),
        ]
        // Guías a 45° a los dos lados.
        for s: Float in [-1, 1] {
            r.append(.tubo(de: inicio + [0, 0, s * 0.30], a: inicio + dir * 1.35 + [0, 0, s * 0.30], radio: 0.028))
        }
        r.append(.tubo(de: [inicio.x + dir.x * 1.35, 0.06, 0.30], a: inicio + dir * 1.35 + [0, 0, 0.30], radio: 0.03))
        r.append(.tubo(de: [inicio.x + dir.x * 1.35, 0.06, -0.30], a: inicio + dir * 1.35 + [0, 0, -0.30], radio: 0.03))
        // Plataforma (perpendicular a las guías) y el carro detrás.
        // La cara de la plataforma es perpendicular a las guías: su grosor va a lo largo de `dir`.
        r.append(.caja(tam: [0.05, 0.62, 0.62], centro: plataforma + dir * 0.025, giro: ang, chaflan: 0.015))
        r.append(.caja(tam: [0.16, 0.34, 0.66], centro: plataforma + dir * 0.14, giro: ang, chaflan: 0.02))
        for s: Float in [-1, 1] {
            r.append(.tubo(de: plataforma + dir * 0.16 + [0, 0, s * 0.33], a: plataforma + dir * 0.16 + [0, 0, s * 0.52], radio: 0.025))
        }
        return r
    }

    /// Remo ergómetro: el volante adelante (+X), el riel y el asiento que corre. `x0` es la punta de atrás del riel.
    static func ergometro(x0: Float, asiento: Float, mano: V3) -> [Equipo] {
        let frente = x0 + 2.0
        let volante = V3(frente - 0.05, 0.42, 0)
        return [
            .tubo(de: [x0, 0.24, 0], a: [frente - 0.45, 0.30, 0], radio: 0.035),
            .caja(tam: [0.06, 0.24, 0.44], centro: [x0 + 0.03, 0.12, 0]),
            .caja(tam: [0.32, 0.06, 0.30], centro: [asiento, 0.305, 0], chaflan: 0.025),
            .caja(tam: [0.06, 0.36, 0.36], centro: [frente - 0.50, 0.32, 0], giro: -40, chaflan: 0.015),
            .volante(centro: volante, radio: 0.26, grosor: 0.16),
            .caja(tam: [0.25, 0.06, 0.5], centro: [frente, 0.03, 0]),
            .tubo(de: [frente - 0.2, 0.06, 0], a: volante, radio: 0.035),
            .tubo(de: volante + [-0.1, 0.18, 0], a: volante + [-0.25, 0.62, 0], radio: 0.016),
            .caja(tam: [0.03, 0.16, 0.20], centro: volante + [-0.26, 0.7, 0], giro: 20),
            .cable(desde: volante + [-0.2, 0.05, 0], hasta: mano),
            .agarre(.barra(largo: 0.52), manos: [mano + [0, 0, 0.09], mano - [0, 0, 0.09]]),
        ]
    }

    /// Bicicleta fija. `asiento`: la cara de arriba del sillín; `eje`: el centro de las bielas.
    static func bici(asiento: V3, manubrio: V3, eje: V3, angulo: Float) -> [Equipo] {
        let a = rad(angulo)
        let biela = V3(cos(a), sin(a), 0) * 0.17
        return [
            .caja(tam: [0.26, 0.05, 0.16], centro: asiento - [0, 0.025, 0], chaflan: 0.02),
            .tubo(de: asiento - [0.0, 0.05, 0], a: eje, radio: 0.03),
            .tubo(de: eje, a: manubrio - [0.06, 0.08, 0], radio: 0.03),
            .tubo(de: manubrio + [0, 0, -0.22], a: manubrio + [0, 0, 0.22], radio: 0.016),
            .tubo(de: manubrio - [0.06, 0.08, 0], a: manubrio, radio: 0.022),
            .volante(centro: eje + [0.38, 0.05, 0], radio: 0.24, grosor: 0.07),
            .tubo(de: eje, a: eje + [0.38, 0.05, 0], radio: 0.025),
            .caja(tam: [1.1, 0.05, 0.5], centro: [eje.x + 0.1, 0.025, 0]),
            .tubo(de: [eje.x - 0.15, 0.05, 0], a: eje, radio: 0.03),
            .tubo(de: [eje.x + 0.45, 0.05, 0], a: eje + [0.38, 0.05, 0], radio: 0.03),
            .tubo(de: eje + [0, 0, 0.09], a: eje + biela + [0, 0, 0.09], radio: 0.012),
            .tubo(de: eje - [0, 0, 0.09], a: eje - biela - [0, 0, 0.09], radio: 0.012),
        ]
    }

    /// Caminadora: la banda a lo largo de X y la consola adelante.
    static func caminadora(x: Float) -> [Equipo] {
        [
            .caja(tam: [1.65, 0.12, 0.62], centro: [x, 0.08, 0], chaflan: 0.03),
            .tubo(de: [x + 0.75, 0.14, 0.30], a: [x + 0.9, 1.2, 0.30], radio: 0.03),
            .tubo(de: [x + 0.75, 0.14, -0.30], a: [x + 0.9, 1.2, -0.30], radio: 0.03),
            .caja(tam: [0.16, 0.26, 0.66], centro: [x + 0.93, 1.27, 0], giro: 25, chaflan: 0.02),
            .tubo(de: [x + 0.88, 1.08, 0.33], a: [x + 0.45, 1.05, 0.33], radio: 0.018),
            .tubo(de: [x + 0.88, 1.08, -0.33], a: [x + 0.45, 1.05, -0.33], radio: 0.018),
        ]
    }
}

// MARK: - Cardio de la tanda 3

extension Maquinas {
    /// Elíptica: los pedales sobre sus brazos (de la rueda de atrás a las palancas del frente) y las palancas que se
    /// mueven con las manos. La persona mira a +X.
    static func eliptica(pieD: V3, pieI: V3, manoD: V3, manoI: V3) -> [Equipo] {
        let rueda = V3(-0.78, 0.32, 0)
        var r: [Equipo] = [
            .caja(tam: [1.80, 0.07, 0.56], centro: [-0.05, 0.035, 0], chaflan: 0.02),
            .volante(centro: rueda, radio: 0.27, grosor: 0.20),
            .tubo(de: [0.72, 0.07, 0], a: [0.64, 1.24, 0], radio: 0.035),
            .caja(tam: [0.10, 0.20, 0.38], centro: [0.66, 1.33, 0], giro: 25, chaflan: 0.02),
        ]
        for (pie, mano, s) in [(pieD, manoD, Float(1)), (pieI, manoI, Float(-1))] {
            let z = s * 0.15
            let placa = V3(pie.x + 0.03, pie.y - 0.10, z)
            let pivote = V3(0.62, 0.98, s * 0.24)
            let abajo = pivote + simd_normalize(pivote - mano) * 0.50
            r += [
                .caja(tam: [0.34, 0.03, 0.13], centro: placa, chaflan: 0.01),
                .tubo(de: [rueda.x, rueda.y, z], a: placa - [0.12, 0.03, 0], radio: 0.022),
                .tubo(de: placa + [0.12, -0.03, 0], a: [abajo.x, abajo.y, z], radio: 0.022),
                .tubo(de: [abajo.x, abajo.y, z], a: abajo, radio: 0.02),
                .tubo(de: abajo, a: mano + simd_normalize(mano - pivote) * 0.06, radio: 0.02),
            ]
        }
        return r
    }

    /// Escaladora: una escalera que gira entre dos costados inclinados, los pasamanos a los lados y la consola al
    /// frente. `escalon(k)` da el centro de la cara de arriba de cada escalón (k = 0 el de abajo).
    static func escaladora() -> [Equipo] {
        var r: [Equipo] = [.caja(tam: [1.50, 0.06, 0.80], centro: [0.05, 0.03, 0], chaflan: 0.015)]
        for k in 0..<5 {
            r.append(.caja(tam: [0.26, 0.05, 0.56], centro: escalon(k) - [0, 0.025, 0], chaflan: 0.01))
        }
        for s: Float in [1, -1] {
            let z = s * 0.33
            r += [
                .caja(tam: [1.30, 0.10, 0.04], centro: [0.02, 0.48, z], giro: 38, chaflan: 0.01),
                .tubo(de: [0.62, 0.06, z], a: [0.62, 1.12, z], radio: 0.025),
                .tubo(de: [0.62, 1.12, z], a: [-0.12, 1.12, z], radio: 0.02),
                .tubo(de: [-0.12, 1.12, z], a: [-0.12, 0.40, z], radio: 0.02),
            ]
        }
        r += [
            .tubo(de: [0.66, 0.06, 0], a: [0.66, 1.30, 0], radio: 0.035),
            .caja(tam: [0.10, 0.20, 0.40], centro: [0.66, 1.38, 0], giro: 20, chaflan: 0.02),
        ]
        return r
    }

    static func escalon(_ k: Int) -> V3 { [-0.40 + 0.21 * Float(k), 0.16 + 0.19 * Float(k), 0] }

    /// Bicicleta de aire: el ventilador grande al frente y las palancas que van con los brazos.
    static func biciAire(asiento: V3, eje: V3, angulo: Float, manoD: V3, manoI: V3) -> [Equipo] {
        let a = rad(angulo)
        let biela = V3(cos(a), sin(a), 0) * 0.17
        let ventilador = V3(eje.x + 0.50, 0.46, 0)
        var r: [Equipo] = [
            .caja(tam: [0.28, 0.06, 0.20], centro: asiento - [0, 0.03, 0], chaflan: 0.025),
            .tubo(de: asiento - [0.0, 0.05, 0], a: eje, radio: 0.032),
            .tubo(de: eje, a: ventilador, radio: 0.035),
            .volante(centro: ventilador, radio: 0.34, grosor: 0.14),
            .caja(tam: [1.25, 0.05, 0.55], centro: [eje.x + 0.12, 0.025, 0]),
            .tubo(de: [eje.x - 0.40, 0.05, 0], a: asiento - [0.02, 0.06, 0], radio: 0.03),
            .tubo(de: [ventilador.x, 0.05, 0], a: ventilador, radio: 0.03),
            .tubo(de: eje + [0, 0, 0.09], a: eje + biela + [0, 0, 0.09], radio: 0.012),
            .tubo(de: eje - [0, 0, 0.09], a: eje - biela - [0, 0, 0.09], radio: 0.012),
        ]
        for (mano, s) in [(manoD, Float(1)), (manoI, Float(-1))] {
            let pivote = V3(eje.x + 0.30, 0.62, s * 0.24)
            r += [
                .tubo(de: pivote, a: mano - [0, 0.07, 0], radio: 0.022),
                .tubo(de: mano - [0, 0.08, 0], a: mano + [0, 0.08, 0], radio: 0.018),
                .tubo(de: pivote, a: [ventilador.x - 0.05, 0.40, s * 0.12], radio: 0.02),
            ]
        }
        return r
    }

    /// Rueda de bicicleta: la llanta (un aro de tubos), la maza y unos rayos; nada de disco lleno, que se leía como
    /// dos platos enormes (revisión de los 212).
    static func rueda(centro: V3, radio: Float) -> [Equipo] {
        let n = 36
        var r: [Equipo] = (0..<n).map { k in
            let a0 = 2 * Float.pi * Float(k) / Float(n), a1 = 2 * Float.pi * Float(k + 1) / Float(n)
            return .tubo(de: centro + V3(cos(a0), sin(a0), 0) * radio, a: centro + V3(cos(a1), sin(a1), 0) * radio, radio: 0.017)
        }
        r.append(.tubo(de: centro - [0, 0, 0.04], a: centro + [0, 0, 0.04], radio: 0.022))
        for k in 0..<8 {
            let a = 2 * Float.pi * Float(k) / 8
            r.append(.tubo(de: centro, a: centro + V3(cos(a), sin(a), 0) * radio, radio: 0.005))
        }
        return r
    }

    /// Bicicleta de ruta: dos ruedas, el cuadro, el sillín y el manubrio. `eje`: el centro de las bielas.
    static func bicicleta(asiento: V3, manubrio: V3, eje: V3, angulo: Float) -> [Equipo] {
        let a = rad(angulo)
        let biela = V3(cos(a), sin(a), 0) * 0.17
        // 700c: unos 67 cm de diámetro con la llanta, un poco más que media pierna del maniquí.
        let radio: Float = 0.335
        let atras = V3(eje.x - 0.42, radio, 0), frente = V3(eje.x + 0.60, radio, 0)
        let direccion = manubrio - [0.05, 0.10, 0]
        return rueda(centro: atras, radio: radio) + rueda(centro: frente, radio: radio) + [
            .caja(tam: [0.24, 0.04, 0.12], centro: asiento - [0, 0.02, 0], chaflan: 0.015),
            .tubo(de: asiento - [0.02, 0.04, 0], a: eje, radio: 0.018),
            .tubo(de: asiento - [0.06, 0.08, 0], a: direccion, radio: 0.018),
            .tubo(de: direccion, a: eje, radio: 0.02),
            .tubo(de: eje, a: atras, radio: 0.014),
            .tubo(de: asiento - [0.08, 0.10, 0], a: atras, radio: 0.013),
            .tubo(de: direccion, a: frente, radio: 0.016),
            .tubo(de: direccion, a: manubrio, radio: 0.016),
            .tubo(de: manubrio + [0, 0, -0.20], a: manubrio + [0, 0, 0.20], radio: 0.013),
            .tubo(de: eje + [0, 0, 0.08], a: eje + biela + [0, 0, 0.08], radio: 0.011),
            .tubo(de: eje - [0, 0, 0.08], a: eje - biela - [0, 0, 0.08], radio: 0.011),
        ]
    }
    /// Trineo de empuje: el patín en el piso, dos postes verticales al frente (donde van las manos) y el perno con
    /// discos en medio. `x`: el centro del trineo; `alto`: lo alto de los postes.
    static func trineo(x: Float, alto: Float = 1.12) -> [Equipo] {
        var equipo: [Equipo] = [
            .caja(tam: [0.80, 0.05, 0.56], centro: [x, 0.05, 0], chaflan: 0.02),
            .tubo(de: [x - 0.40, 0.03, 0.26], a: [x + 0.44, 0.03, 0.26], radio: 0.022),
            .tubo(de: [x - 0.40, 0.03, -0.26], a: [x + 0.44, 0.03, -0.26], radio: 0.022),
            .tubo(de: [x + 0.05, 0.08, 0], a: [x + 0.05, 0.42, 0], radio: 0.025),
            .disco(centro: [x + 0.05, 0.12, 0], eje: [0, 1, 0], radio: 0.20),
            .disco(centro: [x + 0.05, 0.17, 0], eje: [0, 1, 0], radio: 0.20),
        ]
        for s: Float in [-1, 1] {
            equipo.append(.tubo(de: [x - 0.36, 0.07, s * 0.22], a: [x - 0.36, alto, s * 0.22], radio: 0.022))
            equipo.append(.tubo(de: [x - 0.36, 0.30, s * 0.22], a: [x + 0.10, 0.07, s * 0.22], radio: 0.018))
        }
        return equipo
    }
}
