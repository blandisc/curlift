import simd

/// Posturas base reutilizables: colocan la cadera, el tronco y las piernas. Los brazos los pone cada ejercicio
/// (sobre la barra, el mango o el piso). Convención: la figura mira hacia +X, el piso es y = 0, el lado
/// derecho está en +Z, todo en metros y grados.
///
/// Las alturas salen de `Proporciones`: de pie, la cadera queda a 0.955; sentada, a 0.10 sobre el cojín;
/// acostada, a 0.108 sobre el banco (lo que mide la pelvis por detrás); de rodillas, a 0.53.
extension Maniqui {
    static let alturaCaderaDePie: Float = 0.955
    /// La mano plana en el piso: la muñeca doblada hacia atrás.
    static let munecaEnElPiso: Float = 70

    /// De pie. `pies`: separación de cada tobillo al centro (Z); `adelante`: dónde quedan los tobillos en X.
    /// `rodillas`: cuánto baja la cadera doblando las rodillas (metros).
    mutating func dePie(x: Float = -0.01, inclinacion: Float = 0, lumbar: Float = 0, toracica: Float = 0,
                        cuello: Float = 0, pies: Float = 0.14, adelante: Float = 0, abierto: Float = 10,
                        rodillas: Float = 0, giro: Float = 0) {
        tronco(cadera: [x, Maniqui.alturaCaderaDePie - rodillas, 0], inclinacion: inclinacion, lumbar: lumbar,
               toracica: toracica, cuello: cuello, giro: giro)
        piernas(.objetivo([adelante, Proporciones.tobillo, pies], polo: [1, 0, 0.2]), pie: .plano(abierto: abierto))
    }

    /// Bisagra de cadera: el tronco se inclina hacia adelante y la cadera se va atrás para equilibrar.
    /// `inclinacion`: 0 de pie, 90 horizontal. `rodillas`: 0 casi rectas (rumano), 1 muy dobladas (peso muerto abajo).
    /// La mirada se queda un poco adelante del piso.
    mutating func bisagra(inclinacion i: Float, rodillas k: Float = 0.2, pies: Float = 0.14, cuello: Float? = nil,
                          lumbar: Float = 0, cadera: V3? = nil) {
        let s = sin(rad(i))
        let c = cadera ?? [-0.20 * s - 0.12 * k, Maniqui.alturaCaderaDePie - 0.07 * s - 0.30 * k, 0]
        tronco(cadera: c, inclinacion: i, lumbar: lumbar, cuello: cuello ?? -min(i * 0.38, 30))
        piernas(.objetivo([0.0, Proporciones.tobillo, pies], polo: [1, 0, 0.25]), pie: .plano(abierto: 10))
    }

    /// Acostado boca arriba con la cabeza hacia −X. `sobre`: altura de lo que lo sostiene (banco o piso);
    /// `x`: la cadera. `pies`: el tobillo derecho (el izquierdo es su espejo); si es nil, las piernas quedan
    /// estiradas sobre el banco o el piso.
    mutating func acostado(sobre h: Float, x: Float, lumbar: Float = -6, toracica: Float = -3, cuello: Float = 0,
                           pies: V3? = nil, poloRodilla: V3 = [0.25, 1, 0.45], abierto: Float = 14) {
        tronco(cadera: [x, h + 0.108, 0], inclinacion: -90, lumbar: lumbar, toracica: toracica, cuello: cuello)
        if let pies {
            piernas(.objetivo(pies, polo: poloRodilla), pie: .plano(abierto: abierto))
        } else {
            piernas(.angulos(flexion: -84, abduccion: 4, doblez: 6), pie: .angulo(20))
        }
    }

    /// Acostado boca abajo con la cabeza hacia +X (curl femoral). `sobre`: altura del banco.
    mutating func bocaAbajo(sobre h: Float, x: Float, cuello: Float = -20) {
        tronco(cadera: [x, h + 0.10, 0], inclinacion: 90, cuello: cuello)
    }

    /// Sentado. `asiento`: centro de la cara de arriba del cojín. `respaldo`: grados hacia atrás desde la vertical
    /// (negativo = inclinado hacia adelante). `pies`: el tobillo derecho; por omisión, plantado en el piso al frente.
    mutating func sentado(asiento: V3, respaldo: Float = 0, lumbar: Float = 0, cuello: Float = 0, pies: V3? = nil,
                          polo: V3 = [1, 0.4, 0.3], pie: Pie = .plano(abierto: 10)) {
        tronco(cadera: asiento + [0.02, 0.10, 0], inclinacion: -respaldo, lumbar: lumbar, cuello: cuello)
        let p = pies ?? [asiento.x + 0.46, Proporciones.tobillo, 0.17]
        piernas(.objetivo(p, polo: polo), pie: pie)
    }

    /// Colgado de una barra a `h` con las manos a `manos` del centro. `subida`: cuánto sube la cadera
    /// (0 colgado, 0.5 barbilla sobre la barra). Las piernas cuelgan con las rodillas un poco dobladas.
    mutating func colgado(barra h: Float, manos: Float = 0.40, subida: Float = 0, inclinacion: Float = -4,
                          cuello: Float = -6, piernas flexion: Float = 10, doblez: Float = 22) {
        tronco(cadera: [-0.035 - subida * 0.17, h - 1.04 + subida, 0], inclinacion: inclinacion - subida * 16,
               lumbar: -2 - subida * 8, cuello: cuello)
        let polo: V3 = subida > 0.2 ? [0.45, -1, 0.85] : [0.25, 0, 1]
        brazos(.objetivo([0, h, manos], polo: polo))
        piernas(.angulos(flexion: flexion, abduccion: 3, doblez: doblez), pie: .angulo(28))
    }

    /// En cuatro apoyos (rodillas y manos en el piso), la cabeza hacia +X. `x`: la cadera.
    /// Las manos van bajo los hombros salvo que el ejercicio las cambie después.
    mutating func cuatroApoyos(x: Float = -0.25, cuello: Float = -10) {
        tronco(cadera: [x, 0.53, 0], inclinacion: 86, cuello: cuello)
        let muslo = punto(en: .musloD)
        piernas(.objetivo([muslo.x - 0.42, 0.055, 0.11], polo: [0.4, -1, 0]), pie: .angulo(35))
        let h = punto(en: .hombroD)
        brazos(.objetivo([h.x + 0.02, 0.035, 0.20], polo: [-1, 0.2, 0.3]), muneca: 0)
    }

    /// De rodillas, erguido: las rodillas en el piso bajo la cadera y las espinillas hacia atrás.
    mutating func deRodillas(x: Float = 0, inclinacion: Float = 0, cuello: Float = 0) {
        tronco(cadera: [x, 0.53, 0], inclinacion: inclinacion, cuello: cuello)
        let muslo = punto(en: .musloD)
        piernas(.objetivo([muslo.x - 0.42, 0.055, 0.12], polo: [1, -0.2, 0]), pie: .angulo(35))
    }

    /// Plancha alta (lagartija arriba) o baja (`altura` de los hombros). Las manos quedan bajo los hombros y el
    /// cuerpo recto de los tobillos a la cabeza. `pies`: altura de los tobillos (sobre el piso o un banco).
    mutating func plancha(hombros alturaHombros: Float, manosX: Float = 0.32, pies alturaPies: Float = 0.10,
                          antebrazos: Bool = false, cuello: Float = -8) {
        let largo: Float = 1.39   // del tobillo al hombro con el cuerpo recto
        let sube = alturaHombros - alturaPies
        let ang = asin(max(-0.99, min(0.99, sube / largo)))
        let dir = V3(cos(ang), sin(ang), 0)
        let tobillo = V3(manosX, alturaHombros, 0) - dir * largo
        let cadera = tobillo + dir * 0.905
        tronco(cadera: [cadera.x, cadera.y, 0], inclinacion: 90 - ang * 180 / .pi, cuello: cuello)
        piernas(.objetivo([tobillo.x, tobillo.y, 0.10], polo: [0, -1, 0.1]), pie: .angulo(alturaPies > 0.2 ? 15 : 38))
        let h = punto(en: .hombroD)
        if antebrazos {
            // Codos bajo los hombros y antebrazos en el piso hacia adelante.
            brazos(.objetivo([h.x + 0.24, 0.045, 0.13], polo: [-0.2, -1, 0.15]))
        } else {
            brazos(.objetivo([manosX, 0.035, 0.22], polo: [-1, 0, 0.6]), muneca: Maniqui.munecaEnElPiso)
        }
    }
}
