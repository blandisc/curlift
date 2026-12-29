import simd

extension Ejercicios {
    static let espalda: [Ejercicio] = [
        Ejercicio(id: "pull-up", nombre: "Dominadas", grupo: .espalda,
                  inicio: dominadas(arriba: false), final: dominadas(arriba: true)),
        Ejercicio(id: "lat-pulldown", nombre: "Jalón al pecho", grupo: .espalda,
                  inicio: jalon(abajo: false), final: jalon(abajo: true)),
        Ejercicio(id: "barbell-row", nombre: "Remo con barra", grupo: .espalda,
                  inicio: remo(arriba: false), final: remo(arriba: true)),
        Ejercicio(id: "db-row", nombre: "Remo con mancuerna", grupo: .espalda,
                  inicio: remoMancuerna(arriba: false), final: remoMancuerna(arriba: true)),
        Ejercicio(id: "machine-row", nombre: "Remo en máquina", grupo: .espalda,
                  inicio: remoMaquina(jalado: false), final: remoMaquina(jalado: true)),
        Ejercicio(id: "deadlift", nombre: "Peso muerto", grupo: .espalda,
                  inicio: pesoMuerto(arriba: false), final: pesoMuerto(arriba: true)),
    ]

    // MARK: - Dominadas

    static let alturaBarraDominadas: Float = 2.28

    static func dominadas(arriba: Bool) -> Fase {
        var m = Maniqui()
        let h = alturaBarraDominadas
        if arriba {
            // Barbilla sobre la barra, pecho hacia ella y ligera inclinación atrás.
            m.tronco(cadera: [-0.12, 1.75, 0], inclinacion: -12, lumbar: -6, cuello: -14)
            m.brazos(.objetivo([0, h, 0.40], polo: [0.45, -1, 0.85]))
            m.piernas(.angulos(flexion: 18, abduccion: 3, doblez: 38), pie: .angulo(28))
        } else {
            m.colgado(barra: h)
        }
        return Fase(maniqui: m, equipo: [.barraDominadas(altura: h)], piso: false)
    }

    // MARK: - Jalón al pecho: sentado, rodillas bajo el rodillo, barra larga desde arriba

    static func jalon(abajo: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.48, 0)
        m.sentado(asiento: asiento, respaldo: abajo ? 14 : 4, cuello: abajo ? -8 : -14,
                  pies: [0.40, Proporciones.tobillo, 0.17], polo: [1, 0.6, 0.3])
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.16, h.y - 0.04, 0.42] : [h.x + 0.12, h.y + 0.56, 0.40]
        m.brazos(.objetivo(mano, polo: abajo ? [-0.6, -1, 0.7] : [0, -0.2, 1]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let centro = (manos[0] + manos[1]) / 2
        let rueda = V3(0.16, 2.30, 0)
        var equipo: [Equipo] = Maquinas.asiento(asiento, respaldo: nil)
        equipo += [
            .rodillo(centro: [0.30, 0.71, 0], largo: 0.42, radio: 0.05),
            .tubo(de: [0.30, 0.71, 0], a: [0.62, 0.71, 0], radio: 0.022),
            .caja(tam: [0.10, 2.35, 0.14], centro: [0.66, 1.175, 0], chaflan: 0.015),
            .caja(tam: [0.6, 0.04, 0.45], centro: [0.55, 0.02, 0]),
            .tubo(de: [0.66, 2.30, 0], a: rueda, radio: 0.03),
            .cable(desde: rueda, hasta: centro),
            .agarre(.barra(largo: 1.12), manos: manos),
        ]
        return Fase(maniqui: m, equipo: equipo)
    }

    // MARK: - Remo con barra

    static func remo(arriba: Bool) -> Fase {
        var m = Maniqui()
        // Bisagra de cadera: tronco a ~32° del piso, espalda neutra, rodillas un poco dobladas.
        m.bisagra(inclinacion: 58, rodillas: 0.25, pies: 0.15, cuello: -18, cadera: [-0.21, 0.875, 0])
        let barra: V3
        let polo: V3
        if arriba {
            // La barra sube al abdomen alto; los codos pasan por encima de la espalda.
            barra = m.punto(en: .torax, [0.13, 0.03, 0])
            polo = [-0.75, 1, 0.3]
        } else {
            let h = m.punto(en: .hombroD)
            barra = [h.x + 0.03, h.y - 0.585, 0]
            polo = [-0.3, 0.2, 1]
        }
        m.brazos(.objetivo(barra + [0, 0, 0.27], polo: polo))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    // MARK: - Remo con mancuerna: rodilla y mano izquierdas en el banco, rema el brazo derecho

    static func remoMancuerna(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.22, 0.90, -0.03], inclinacion: 80, cuello: -24)
        let musloI = m.punto(en: .musloI)
        m.pierna(.izquierdo, .objetivo([musloI.x - 0.42, 0.50, -0.12], polo: [0.4, -1, 0]), pie: .angulo(30))
        m.pierna(.derecho, .objetivo([-0.12, Proporciones.tobillo, 0.30], polo: [1, 0, 0.3]), pie: .plano(abierto: 12))
        let hI = m.punto(en: .hombroI)
        m.brazo(.izquierdo, .objetivo([hI.x + 0.04, 0.44 + 0.035, -0.20], polo: [-1, 0, -0.3]))
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x - 0.24, h.y - 0.10, h.z + 0.06] : [h.x + 0.03, h.y - 0.57, h.z + 0.05]
        m.brazo(.derecho, .objetivo(mano, polo: arriba ? [-0.5, 1, 0.2] : [-0.6, 0.1, 0.4]))
        return Fase(maniqui: m, equipo: [.banco(desde: -0.75, hasta: 0.50), .mancuerna(centro: m.palma(.derecho), eje: [1, 0, 0])])
    }

    // MARK: - Remo en máquina: sentado con el pecho en el cojín

    static func remoMaquina(jalado: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.46, 0)
        m.sentado(asiento: asiento, respaldo: -6, cuello: -4, pies: [0.46, 0.12, 0.17])
        let h = m.punto(en: .hombroD)
        let mano: V3 = jalado ? [h.x + 0.00, h.y - 0.14, 0.27] : [h.x + 0.56, h.y - 0.10, 0.22]
        m.brazos(.objetivo(mano, polo: jalado ? [-1, 0.1, 0.5] : [-0.2, -1, 0.6]))
        let pivote = V3(0.78, 1.70, 0.24)
        var equipo: [Equipo] = Maquinas.asiento(asiento, respaldo: nil)
        equipo += [
            .caja(tam: [0.07, 0.40, 0.34], centro: [0.34, 1.08, 0], giro: 6, chaflan: 0.025),
            .tubo(de: [0.38, 0.88, 0], a: [0.78, 0.80, 0], radio: 0.025),
            .caja(tam: [0.30, 0.04, 0.42], centro: [0.52, 0.06, 0], giro: 0),
            .caja(tam: [0.06, 0.20, 0.40], centro: [0.56, 0.14, 0], giro: -20),
        ]
        equipo += Maquinas.columna(x: 0.82, alto: 1.8)
        equipo += Maquinas.palanca(pivote: pivote, mano: m.palma(.derecho) + [0, 0, 0.06], mango: [0, 1, 0])
        equipo += Maquinas.palanca(pivote: espejo(pivote), mano: m.palma(.izquierdo) - [0, 0, 0.06], mango: [0, 1, 0])
        equipo.append(.caja(tam: [0.10, 0.10, 0.60], centro: [pivote.x, pivote.y, 0]))
        return Fase(maniqui: m, equipo: equipo)
    }

    // MARK: - Peso muerto

    static func pesoMuerto(arriba: Bool) -> Fase {
        var m = Maniqui()
        let barra: V3
        let polo: V3
        if arriba {
            // De pie, cadera extendida, la barra al frente de los muslos.
            m.dePie(x: -0.015, inclinacion: -2, pies: 0.13)
            let h = m.punto(en: .hombroD)
            barra = [h.x + 0.085, h.y - 0.6, 0]
            polo = [-0.4, 0, 1]
        } else {
            // Barra en el piso sobre el medio del pie, hombros un poco por delante de la barra,
            // espalda plana y brazos verticales.
            m.bisagra(inclinacion: 62, rodillas: 1, pies: 0.13, cuello: -27, cadera: [-0.31, 0.655, 0])
            barra = [0.085, Equipo.radioDisco, 0]
            polo = [-0.5, 0, 1]
        }
        m.brazos(.objetivo(barra + [0, 0, 0.245], polo: polo))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }
}
