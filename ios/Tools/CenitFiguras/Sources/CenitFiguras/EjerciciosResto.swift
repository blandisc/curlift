import simd

extension Ejercicios {
    static let core: [Ejercicio] = [
        Ejercicio(id: "plank", nombre: "Plancha", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: plancha(), final: plancha()),
        Ejercicio(id: "crunch", nombre: "Abdominales", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: abdominal(arriba: false), final: abdominal(arriba: true)),
        Ejercicio(id: "hanging-leg-raise", nombre: "Elevación de piernas colgado", grupo: .core,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: elevacionPiernas(arriba: false), final: elevacionPiernas(arriba: true)),
    ]

    static let cardio: [Ejercicio] = [
        Ejercicio(id: "bike", nombre: "Bicicleta", grupo: .cardio, foco: [.tronco, .piernas, .brazos],
                  inicio: bici(angulo: 20), final: bici(angulo: 200)),
        Ejercicio(id: "rowing-machine", nombre: "Remo ergómetro", grupo: .cardio, foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: ergometro(final: false), final: ergometro(final: true)),
        Ejercicio(id: "treadmill", nombre: "Caminadora", grupo: .cardio, foco: [.tronco, .brazos, .piernas],
                  inicio: correr(fase: 0), final: correr(fase: 1)),
        Ejercicio(id: "jump-rope", nombre: "Saltar la cuerda", grupo: .cardio, foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: cuerda(arriba: true), final: cuerda(arriba: false)),
        Ejercicio(id: "burpee", nombre: "Burpees", grupo: .cardio, foco: [.tronco, .brazos, .piernas],
                  inicio: burpee(abajo: false), final: burpee(abajo: true)),
    ]

    // MARK: - Plancha en antebrazos (isométrico: las dos fases son iguales)

    static func plancha() -> Fase {
        var m = Maniqui()
        m.plancha(hombros: 0.36, manosX: 0.30, pies: 0.10, antebrazos: true, cuello: -12)
        return Fase(maniqui: m, equipo: [])
    }

    // MARK: - Abdominales en el piso: rodillas dobladas, manos detrás de la cabeza

    static func abdominal(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, lumbar: arriba ? 12 : 0, toracica: arriba ? 30 : 0,
                 cuello: arriba ? 18 : 2)
        m.piernas(.objetivo([0.46, Proporciones.tobillo, 0.15], polo: [0.2, 1, 0.2]), pie: .plano(abierto: 8))
        m.brazos(.objetivo(m.punto(en: .cabeza, [-0.07, 0.07, 0.10]), polo: m.direccion(en: .torax, [0.1, 0.4, 1])))
        return Fase(maniqui: m, equipo: [])
    }

    // MARK: - Elevación de piernas colgado

    static func elevacionPiernas(arriba: Bool) -> Fase {
        var m = Maniqui()
        let h = alturaBarraDominadas
        m.colgado(barra: h, manos: 0.36, inclinacion: arriba ? -12 : -4, cuello: -8,
                  piernas: arriba ? 92 : 4, doblez: arriba ? 12 : 4)
        return Fase(maniqui: m, equipo: [.barraDominadas(altura: h)], piso: false)
    }

    // MARK: - Bicicleta fija

    static func bici(angulo: Float) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.30, 0.92, 0)
        let eje = V3(0.02, 0.33, 0)
        let manubrio = V3(0.36, 1.08, 0)
        m.tronco(cadera: asiento + [0.02, 0.10, 0], inclinacion: 34, cuello: -24)
        let a = rad(angulo)
        let biela = V3(cos(a), sin(a), 0) * 0.17
        let pedalD = eje + biela + [0, 0, 0.11], pedalI = eje - biela - [0, 0, 0.11]
        m.pierna(.derecho, .objetivo(pedalD + [-0.04, 0.06, 0], polo: [1, 0.3, 0.1]), pie: .angulo(12))
        m.pierna(.izquierdo, .objetivo(pedalI + [-0.04, 0.06, 0], polo: [1, 0.3, -0.1]), pie: .angulo(12))
        m.brazos(.objetivo(manubrio + [0, 0, 0.20], polo: [-0.3, -1, 0.6]))
        return Fase(maniqui: m, equipo: Maquinas.bici(asiento: asiento, manubrio: manubrio, eje: eje, angulo: angulo))
    }

    // MARK: - Remo ergómetro: el agarre (piernas dobladas, brazos estirados) y el final (piernas estiradas, mango al pecho)

    static func ergometro(final: Bool) -> Fase {
        var m = Maniqui()
        let x0: Float = -1.35
        let asiento: Float = final ? -0.62 : -0.24
        m.tronco(cadera: [asiento + 0.02, 0.44, 0], inclinacion: final ? -22 : 24, cuello: final ? 16 : -20)
        m.piernas(.objetivo([0.20, 0.30, 0.11], polo: [0.2, 1, 0.15]), pie: .angulo(final ? 20 : -14))
        let mano: V3 = final ? m.punto(en: .torax, [0.20, 0.03, 0]) : [0.42, 0.72, 0]
        m.brazos(.objetivo(mano + [0, 0, 0.10], polo: final ? [-1, 0.1, 0.6] : [-0.2, -1, 0.5]))
        let centro = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: Maquinas.ergometro(x0: x0, asiento: asiento, mano: centro))
    }

    // MARK: - Correr en la caminadora: las dos zancadas, con los brazos al revés de las piernas

    static func correr(fase: Int) -> Fase {
        var m = Maniqui()
        let piso: Float = 0.14
        let (d, i): (Lado, Lado) = fase == 0 ? (.derecho, .izquierdo) : (.izquierdo, .derecho)
        m.tronco(cadera: [-0.05, 0.93 + piso - 0.02, 0], inclinacion: 8, cuello: -8)
        // Pierna de adelante apoyando; la de atrás despegando con el talón arriba.
        m.pierna(d, .angulos(flexion: 28, abduccion: 2, doblez: 22), pie: .angulo(4))
        m.pierna(i, .angulos(flexion: -22, abduccion: 2, doblez: 78), pie: .angulo(30))
        m.brazo(d, .angulos(flexion: -34, abduccion: 6, doblez: 88))
        m.brazo(i, .angulos(flexion: 42, abduccion: 6, doblez: 82))
        return Fase(maniqui: m, equipo: Maquinas.caminadora(x: -0.12))
    }

    // MARK: - Saltar la cuerda: la cuerda arriba (en el piso) y abajo (en el aire)

    static func cuerda(arriba: Bool) -> Fase {
        var m = Maniqui()
        let salto: Float = arriba ? 0 : 0.07
        m.tronco(cadera: [-0.02, Maniqui.alturaCaderaDePie - 0.03 + salto, 0], inclinacion: 4, cuello: -4)
        m.piernas(.objetivo([0.0, Proporciones.tobillo + 0.02 + salto, 0.11], polo: [1, 0, 0.1]), pie: .angulo(28))
        let manoD = V3(0.10, 0.98 + salto, 0.32)
        m.brazos(.objetivo(manoD, polo: [-0.5, 0, 1]))
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let c = (d + i) / 2
        let u: V3 = arriba ? simd_normalize([-0.25, 1, 0]) : simd_normalize([0.05, -1, 0])
        let largo: Float = arriba ? 1.12 : (c.y - 0.03)
        var puntos: [V3] = []
        for k in 0...16 {
            let t = Float(k) / 16
            puntos.append(c + (d - c) * cos(.pi * t) + u * largo * sin(.pi * t))
        }
        return Fase(maniqui: m, equipo: [
            .banda(puntos: puntos, radio: 0.007),
            .tubo(de: d - [0, 0.07, 0], a: d + [0, 0.07, 0], radio: 0.017),
            .tubo(de: i - [0, 0.07, 0], a: i + [0, 0.07, 0], radio: 0.017),
        ])
    }

    // MARK: - Burpees: de pie y en plancha alta

    static func burpee(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.plancha(hombros: 0.60, manosX: 0.34, pies: 0.10)
        } else {
            m.dePie()
            m.brazos(.angulos(flexion: 168, abduccion: 14, doblez: 8))
        }
        return Fase(maniqui: m, equipo: [])
    }
}
