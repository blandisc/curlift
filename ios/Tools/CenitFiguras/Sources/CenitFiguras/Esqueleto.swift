import simd

/// Articulaciones del maniquí. El orden es jerárquico: cada una aparece después de su padre,
/// así la cinemática directa se resuelve en una sola pasada.
enum Articulacion: Int, CaseIterable {
    case cadera, lumbar, torax, cuello, cabeza
    case hombroD, codoD, munecaD
    case hombroI, codoI, munecaI
    case musloD, rodillaD, tobilloD
    case musloI, rodillaI, tobilloI

    var padre: Articulacion? {
        switch self {
        case .cadera: nil
        case .lumbar: .cadera
        case .torax: .lumbar
        case .cuello: .torax
        case .cabeza: .cuello
        case .hombroD, .hombroI: .torax
        case .codoD: .hombroD
        case .codoI: .hombroI
        case .munecaD: .codoD
        case .munecaI: .codoI
        case .musloD, .musloI: .cadera
        case .rodillaD: .musloD
        case .rodillaI: .musloI
        case .tobilloD: .rodillaD
        case .tobilloI: .rodillaI
        }
    }

    /// Posición de la articulación en el marco de su padre, en metros. Postura de reposo:
    /// de pie, brazos colgando, mirando hacia +X.
    var desplazamiento: V3 {
        let P = Proporciones.self
        switch self {
        case .cadera: return .zero
        case .lumbar: return [0, P.caderaALumbar, 0]
        case .torax: return [0, P.lumbarAToraz, 0]
        case .cuello: return [0, P.toraxACuello, 0]
        case .cabeza: return [0, P.cuello, 0]
        case .hombroD: return [0, P.alturaHombro, P.anchoHombro]
        case .hombroI: return [0, P.alturaHombro, -P.anchoHombro]
        case .codoD, .codoI: return [0, -P.brazo, 0]
        case .munecaD, .munecaI: return [0, -P.antebrazo, 0]
        case .musloD: return [0, -P.caidaCadera, P.anchoCadera]
        case .musloI: return [0, -P.caidaCadera, -P.anchoCadera]
        case .rodillaD, .rodillaI: return [0, -P.muslo, 0]
        case .tobilloD, .tobilloI: return [0, -P.pierna, 0]
        }
    }
}

/// Proporciones fijas y neutras (en metros, figura de ~1.76 m). No cambian entre ejercicios:
/// de aquí sale la consistencia.
enum Proporciones {
    static let caderaALumbar: Float = 0.085
    static let lumbarAToraz: Float = 0.15
    static let toraxACuello: Float = 0.285
    static let alturaHombro: Float = 0.245
    static let anchoHombro: Float = 0.185
    static let cuello: Float = 0.075
    static let brazo: Float = 0.29
    static let antebrazo: Float = 0.25
    /// De la muñeca al centro de la palma: ahí se sujeta la barra.
    static let palma: Float = 0.075
    static let mano: Float = 0.17
    static let caidaCadera: Float = 0.05
    static let anchoCadera: Float = 0.088
    static let muslo: Float = 0.43
    static let pierna: Float = 0.42
    /// Del tobillo al piso.
    static let tobillo: Float = 0.07
    /// Del centro de la cadera a los hombros, medido sobre el tronco recto.
    static var tronco: Float { caderaALumbar + lumbarAToraz + alturaHombro }
}

enum Lado { case derecho, izquierdo
    var signo: Float { self == .derecho ? 1 : -1 }
}

/// Cómo se posa una extremidad: por ángulos (cinemática directa) o con un objetivo en el
/// mundo (cinemática inversa de dos huesos).
enum Extremidad {
    /// Ángulos en grados. `flexion` lleva el hueso hacia adelante (hombro o cadera),
    /// `abduccion` lo separa del cuerpo, `rotacion` lo gira sobre su eje y `doblez` es el codo o
    /// la rodilla (siempre positivo al doblar).
    case angulos(flexion: Float, abduccion: Float = 0, rotacion: Float = 0, doblez: Float = 0)
    /// Punto del mundo donde debe quedar el centro de la palma (brazo) o el tobillo (pierna).
    /// `polo` es la dirección hacia donde apunta el codo o la rodilla.
    case objetivo(V3, polo: V3)
}

/// Orientación del pie.
enum Pie {
    /// Apoyado plano en el piso, apuntando hacia adelante (y girado `abierto` grados hacia fuera).
    case plano(abierto: Float = 8)
    /// Ángulo respecto a la pierna: 0 es neutro (90° con la espinilla), positivo es de puntas.
    case angulo(Float)
}

/// El maniquí: rotaciones locales por articulación y la posición de la cadera.
struct Maniqui {
    var raiz: V3 = [0, 0.96, 0]
    /// Cuánto suben los hombros sobre el tórax (encogimientos), en metros. 0 en todo lo demás.
    var encogidos: Float = 0
    var local: [simd_quatf] = Array(repeating: simd_quatf(ix: 0, iy: 0, iz: 0, r: 1), count: Articulacion.allCases.count)

    subscript(_ a: Articulacion) -> simd_quatf {
        get { local[a.rawValue] }
        set { local[a.rawValue] = newValue }
    }

    /// Cinemática directa: posición y rotación de cada articulación en el mundo.
    func mundo() -> [(pos: V3, rot: simd_quatf)] {
        var r: [(pos: V3, rot: simd_quatf)] = Array(repeating: (.zero, simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)), count: local.count)
        for a in Articulacion.allCases {
            if let p = a.padre {
                let (pp, pr) = r[p.rawValue]
                r[a.rawValue] = (pp + pr.act(desplazamiento(a)), simd_normalize(pr * local[a.rawValue]))
            } else {
                r[a.rawValue] = (raiz, local[a.rawValue])
            }
        }
        return r
    }

    /// La posición de la articulación en el marco de su padre, con los hombros encogidos si toca.
    func desplazamiento(_ a: Articulacion) -> V3 {
        switch a {
        case .hombroD, .hombroI: a.desplazamiento + [0, encogidos, 0]
        default: a.desplazamiento
        }
    }

    /// Un punto expresado en el marco de una articulación, llevado al mundo. Sirve para colgar
    /// el equipo del cuerpo (la barra sobre la espalda, la mancuerna en la palma).
    func punto(en a: Articulacion, _ p: V3 = .zero) -> V3 {
        let m = mundo()[a.rawValue]
        return m.pos + m.rot.act(p)
    }

    /// Centro de la palma en el mundo.
    func palma(_ lado: Lado) -> V3 {
        punto(en: lado == .derecho ? .munecaD : .munecaI, [0, -Proporciones.palma, 0])
    }

    // MARK: - Tronco

    /// Coloca la cadera y la columna. `inclinacion`: el tronco entero hacia adelante (90 = horizontal
    /// boca abajo, −90 = acostado boca arriba). `lumbar` y `toracica`: flexión de cada tramo de la
    /// espalda (negativo = arquear). `giro`: rotación de toda la figura sobre el eje vertical.
    mutating func tronco(cadera: V3, inclinacion: Float = 0, lumbar: Float = 0, toracica: Float = 0,
                         cuello: Float = 0, cabeza: Float = 0, giro: Float = 0) {
        raiz = cadera
        self[.cadera] = rotY(giro) * rotZ(-inclinacion)
        self[.lumbar] = rotZ(-lumbar)
        self[.torax] = rotZ(-toracica)
        self[.cuello] = rotZ(-cuello)
        self[.cabeza] = rotZ(-cabeza)
    }

    // MARK: - Extremidades

    mutating func brazo(_ lado: Lado, _ e: Extremidad, muneca: Float = 0) {
        let (h, c, m) = lado == .derecho ? (Articulacion.hombroD, Articulacion.codoD, Articulacion.munecaD)
                                          : (.hombroI, .codoI, .munecaI)
        poner(raiz: h, medio: c, lado: lado, e, a: Proporciones.brazo,
              b: Proporciones.antebrazo + Proporciones.palma, signoDoblez: 1)
        self[m] = rotZ(muneca)
    }

    mutating func pierna(_ lado: Lado, _ e: Extremidad, pie: Pie = .plano()) {
        let (mu, ro, to) = lado == .derecho ? (Articulacion.musloD, Articulacion.rodillaD, Articulacion.tobilloD)
                                             : (.musloI, .rodillaI, .tobilloI)
        poner(raiz: mu, medio: ro, lado: lado, e, a: Proporciones.muslo, b: Proporciones.pierna, signoDoblez: -1)
        switch pie {
        case .plano(let abierto):
            // El pie queda horizontal en el mundo: su rotación local es la inversa de la pierna.
            let padreRot = mundo()[ro.rawValue].rot
            let deseada = rotY(-abierto * lado.signo) * mundoGiro()
            self[to] = simd_normalize(padreRot.inverse * deseada)
        case .angulo(let g):
            self[to] = rotZ(-g)
        }
    }

    /// Giro vertical de la figura (solo la parte de yaw de la cadera), para orientar los pies.
    private func mundoGiro() -> simd_quatf {
        let adelante = self[.cadera].act([1, 0, 0])
        let yaw = atan2(-adelante.z, adelante.x)
        return simd_quatf(angle: yaw, axis: [0, 1, 0])
    }

    private mutating func poner(raiz r: Articulacion, medio: Articulacion, lado: Lado, _ e: Extremidad,
                                a: Float, b: Float, signoDoblez s: Float) {
        switch e {
        case let .angulos(flexion, abduccion, rotacion, doblez):
            // El signo de la abducción depende del lado: separar el brazo derecho es ir hacia +Z.
            self[r] = rotZ(flexion) * rotX(-abduccion * lado.signo) * rotY(rotacion * lado.signo)
            self[medio] = rotZ(s * doblez)
        case let .objetivo(objetivo, polo):
            let w = mundo()
            let padre = w[r.padre!.rawValue]
            let origen = w[r.rawValue].pos
            let (codo, _) = IK.dosHuesos(origen: origen, objetivo: objetivo, a: a, b: b, polo: polo)
            let d1 = simd_normalize(codo - origen)
            let alcance = simd_clamp(simd_length(objetivo - origen), 0.01, a + b - 0.002)
            let fin = origen + simd_normalize(objetivo - origen) * alcance
            let d2 = simd_normalize(fin - codo)
            // Marco del hueso superior: Y local = −d1; X local = hacia donde se dobla el segundo
            // hueso (con el signo de cada extremidad); Z = X × Y.
            var p = d2 - simd_dot(d2, d1) * d1
            if simd_length(p) < 1e-4 {
                let pv = simd_normalize(polo)
                p = -(pv - simd_dot(pv, d1) * d1)
            }
            p = simd_normalize(p)
            let xw = s * p
            let yw = -d1
            let zw = simd_cross(xw, yw)
            let rotMundo = simd_quatf(simd_float3x3(columns: (xw, yw, zw)))
            self[r] = simd_normalize(padre.rot.inverse * rotMundo)
            let angulo = acos(simd_clamp(simd_dot(d1, d2), -1, 1)) * 180 / .pi
            self[medio] = rotZ(s * angulo)
        }
    }
}

extension Maniqui {
    /// Una dirección expresada en el marco de una articulación, llevada al mundo.
    func direccion(en a: Articulacion, _ d: V3) -> V3 {
        mundo()[a.rawValue].rot.act(d)
    }

    /// Posa los dos brazos de forma simétrica: el izquierdo es el espejo del derecho en Z.
    mutating func brazos(_ e: Extremidad, muneca: Float = 0) {
        brazo(.derecho, e, muneca: muneca)
        brazo(.izquierdo, e.espejo, muneca: muneca)
    }

    mutating func piernas(_ e: Extremidad, pie: Pie = .plano()) {
        pierna(.derecho, e, pie: pie)
        pierna(.izquierdo, e.espejo, pie: pie)
    }
}

func espejo(_ p: V3) -> V3 { [p.x, p.y, -p.z] }

extension Extremidad {
    /// La misma postura para el otro lado. Los ángulos ya se reflejan solos; los objetivos y
    /// polos del mundo se reflejan en Z.
    var espejo: Extremidad {
        switch self {
        case .angulos: self
        case let .objetivo(p, polo): .objetivo(CenitFiguras.espejo(p), polo: CenitFiguras.espejo(polo))
        }
    }
}

enum IK {
    /// Cinemática inversa analítica de dos huesos (ley de cosenos). Devuelve la posición del
    /// codo/rodilla y la del extremo. Si el objetivo queda fuera de alcance, la cadena se estira
    /// hacia él.
    static func dosHuesos(origen: V3, objetivo: V3, a: Float, b: Float, polo: V3) -> (V3, V3) {
        let delta = objetivo - origen
        let d = simd_clamp(simd_length(delta), 0.01, a + b - 0.002)
        let u = simd_normalize(delta)
        var vpolo = polo - simd_dot(polo, u) * u
        if simd_length(vpolo) < 1e-5 { vpolo = simd_cross(u, [0, 0, 1]) }
        let w = simd_normalize(vpolo)
        let cosA = simd_clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1)
        let sinA = sqrt(max(0, 1 - cosA * cosA))
        let codo = origen + a * (cosA * u + sinA * w)
        return (codo, origen + u * d)
    }
}

// MARK: - Giros que las figuras de antes no usan (tanda 3)

extension Maniqui {
    /// Gira la mano sobre el eje del antebrazo: positivo prona (la palma pasa de mirar al frente a mirar atrás o
    /// abajo), negativo supina. Va después de `brazo(...)`, que pone la muñeca. Nadie la usa si no la pide.
    mutating func girarPalma(_ lado: Lado, _ grados: Float) {
        let m = lado == .derecho ? Articulacion.munecaD : .munecaI
        self[m] = simd_normalize(self[m] * rotY(grados * lado.signo))
    }

    /// Torsión del tronco sobre su eje (giros rusos, leñador): positivo lleva el pecho hacia la derecha (+Z).
    /// Va después de `tronco(...)` y antes de poner los brazos.
    mutating func torcer(lumbar: Float = 0, toracica: Float = 0) {
        self[.lumbar] = simd_normalize(self[.lumbar] * rotY(-lumbar))
        self[.torax] = simd_normalize(self[.torax] * rotY(-toracica))
    }

    /// Flexión lateral del tronco: positivo inclina hacia la derecha (+Z). Después de `tronco(...)`.
    mutating func inclinarDeLado(lumbar: Float = 0, toracica: Float = 0) {
        self[.lumbar] = simd_normalize(self[.lumbar] * rotX(lumbar))
        self[.torax] = simd_normalize(self[.torax] * rotX(toracica))
    }
}
