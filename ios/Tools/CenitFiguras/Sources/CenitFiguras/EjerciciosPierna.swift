import simd

extension Ejercicios {
    /// Pierna y glúteo: el encuadre cerrado mira las piernas, no los brazos.
    static let focoPierna: Set<Parte> = [.tronco, .muslos, .carga]

    static let pierna: [Ejercicio] = [
        Ejercicio(id: "squat", nombre: "Sentadilla", grupo: .pierna, foco: focoPierna,
                  inicio: sentadilla(abajo: false), final: sentadilla(abajo: true)),
        Ejercicio(id: "goblet-squat", nombre: "Sentadilla con copa", grupo: .pierna, foco: focoPierna,
                  inicio: sentadillaCopa(abajo: false), final: sentadillaCopa(abajo: true)),
        Ejercicio(id: "hack-squat", nombre: "Sentadilla hack", grupo: .pierna, foco: focoPierna,
                  inicio: hack(abajo: false), final: hack(abajo: true)),
        Ejercicio(id: "leg-press", nombre: "Prensa", grupo: .pierna, foco: [.piernas, .tronco],
                  inicio: prensa(abajo: false), final: prensa(abajo: true)),
        Ejercicio(id: "lunge", nombre: "Zancadas", grupo: .pierna, foco: focoPierna,
                  inicio: zancada(abajo: false), final: zancada(abajo: true)),
        Ejercicio(id: "bulgarian-split-squat", nombre: "Zancadas búlgaras", grupo: .pierna, foco: focoPierna,
                  inicio: bulgara(abajo: false), final: bulgara(abajo: true)),
        Ejercicio(id: "romanian-deadlift", nombre: "Peso muerto rumano", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: rumano(abajo: false), final: rumano(abajo: true)),
        Ejercicio(id: "hip-thrust", nombre: "Hip thrust", grupo: .pierna, foco: focoPierna,
                  inicio: hipThrust(arriba: false), final: hipThrust(arriba: true)),
        Ejercicio(id: "leg-curl", nombre: "Curl femoral", grupo: .pierna, foco: [.piernas],
                  inicio: curlFemoral(doblado: false), final: curlFemoral(doblado: true)),
        Ejercicio(id: "seated-leg-curl", nombre: "Curl femoral sentado", grupo: .pierna, foco: [.piernas],
                  inicio: curlFemoralSentado(doblado: false), final: curlFemoralSentado(doblado: true)),
        Ejercicio(id: "calf-raise", nombre: "Pantorrilla", grupo: .pierna, foco: [.piernas],
                  inicio: pantorrilla(arriba: false), final: pantorrilla(arriba: true)),
    ]

    // MARK: - Sentadilla con barra

    static func sentadilla(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            // Muslos paralelos al piso, cadera atrás, tronco inclinado con la espalda neutra
            // y la mirada al frente.
            m.tronco(cadera: [-0.29, 0.545, 0], inclinacion: 43, lumbar: 0, toracica: -3, cuello: -22, cabeza: -6)
        } else {
            m.tronco(cadera: [-0.03, 0.955, 0], inclinacion: 3, cuello: -2)
        }
        // Barra alta sobre los trapecios, detrás de la base del cuello.
        let barra = m.punto(en: .torax, [-0.085, 0.262, 0])
        m.brazos(.objetivo(barra + m.direccion(en: .torax, [0, 0, 0.36]), polo: m.direccion(en: .torax, [-0.8, -1, 0.35])))
        m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.165], polo: [1, 0.05, 0.38]), pie: .plano(abierto: 20))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    // MARK: - Sentadilla con copa: la mancuerna parada contra el pecho

    static func sentadillaCopa(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.22, 0.50, 0], inclinacion: 24, lumbar: 2, cuello: -14)
        } else {
            m.tronco(cadera: [-0.03, 0.955, 0], inclinacion: 2, cuello: -2)
        }
        let centro = m.punto(en: .torax, [0.20, 0.06, 0])
        let arriba = m.direccion(en: .torax, [0, 1, 0])
        let tope = centro + arriba * 0.10
        m.brazos(.objetivo(tope + m.direccion(en: .torax, [0.02, -0.02, 0.075]), polo: m.direccion(en: .torax, [0.1, -1, 0.35])))
        m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.19], polo: [1, 0.05, 0.5]), pie: .plano(abierto: 24))
        return Fase(maniqui: m, equipo: [.mancuerna(centro: centro, eje: arriba)])
    }

    // MARK: - Sentadilla hack: espalda en el respaldo inclinado que corre por las guías

    static func hack(abajo: Bool) -> Fase {
        var m = Maniqui()
        let ang: Float = 20  // el respaldo se recuesta 20° desde la vertical
        let u = V3(-sin(rad(ang)), cos(rad(ang)), 0)  // hacia donde corre el carro
        let caderaArriba = V3(-0.20, 1.02, 0)
        let cadera = abajo ? caderaArriba - u * 0.50 : caderaArriba
        m.tronco(cadera: cadera, inclinacion: -ang, cuello: 6)
        m.piernas(.objetivo([0.18, 0.16, 0.16], polo: [1, 0.1, 0.35]), pie: .angulo(-8))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo(h + [0.06, 0.10, 0.02], polo: [0.3, -1, 0.5]))
        // El carro: respaldo pegado a la espalda y almohadillas en los hombros.
        let espalda = m.punto(en: .torax, [-0.16, 0.08, 0])
        let atras = V3(-cos(rad(ang)), -sin(rad(ang)), 0)
        var equipo: [Equipo] = [
            .caja(tam: [0.07, 0.80, 0.40], centro: espalda + [0, -0.12, 0], giro: ang, chaflan: 0.025),
            .caja(tam: [0.16, 0.08, 0.13], centro: h + [-0.02, 0.09, 0.02], giro: ang),
            .caja(tam: [0.16, 0.08, 0.13], centro: espejo(h) + [-0.02, 0.09, -0.02], giro: ang),
            .caja(tam: [0.62, 0.05, 0.62], centro: [0.22, 0.10, 0], giro: 12, chaflan: 0.015),
            .caja(tam: [1.6, 0.05, 0.7], centro: [-0.25, 0.025, 0]),
        ]
        // Las guías corren detrás del respaldo, en la misma línea que la espalda.
        let guia = caderaArriba + atras * 0.24
        let abajoGuia = guia - u * ((guia.y - 0.05) / u.y)
        for s: Float in [-1, 1] {
            equipo.append(.tubo(de: abajoGuia + [0, 0, s * 0.27], a: guia + u * 0.95 + [0, 0, s * 0.27], radio: 0.03))
        }
        equipo.append(.tubo(de: [0.22, 0.05, 0], a: [0.22, 0.10, 0], radio: 0.03))
        return Fase(maniqui: m, equipo: equipo)
    }

    // MARK: - Prensa de piernas a 45°

    static func prensa(abajo: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.45, 0)
        m.tronco(cadera: asiento + [0.02, 0.11, 0], inclinacion: -58, cuello: 30)
        let cadera = m.punto(en: .musloD)
        let dir = V3(cos(rad(45)), sin(rad(45)), 0)
        // La plataforma corre por las guías; los pies van planos en ella.
        let alcance: Float = abajo ? 0.50 : 0.80
        let tobillo = cadera + dir * alcance + [0.04, -0.02, 0.10]
        let plataforma = V3(tobillo.x, tobillo.y, 0) + dir * 0.07
        m.piernas(.objetivo(tobillo, polo: [-0.6, 1, 0.35]), pie: .angulo(abajo ? -20 : 15))
        m.brazos(.objetivo(m.punto(en: .cadera, [0.0, -0.05, 0.30]), polo: [-0.5, 0.3, 1]))
        return Fase(maniqui: m, equipo: Maquinas.prensa(asiento: asiento, plataforma: plataforma))
    }

    // MARK: - Zancadas con mancuernas

    static func zancada(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.04, 0.58, 0], inclinacion: 4, cuello: -2)
            m.pierna(.derecho, .objetivo([0.40, Proporciones.tobillo, 0.12], polo: [1, 0.1, 0.1]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .objetivo([-0.52, 0.11, -0.12], polo: [0.6, -1, 0]), pie: .angulo(52))
        } else {
            m.dePie(pies: 0.12)
        }
        m.brazos(.angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [1, 0, 0]))
    }

    // MARK: - Zancada búlgara: el pie de atrás en un banco

    static func bulgara(abajo: Bool) -> Fase {
        var m = Maniqui()
        let cadera: V3 = abajo ? [-0.14, 0.58, 0] : [-0.08, 0.90, 0]
        m.tronco(cadera: cadera, inclinacion: abajo ? 12 : 6, cuello: -4)
        m.pierna(.derecho, .objetivo([0.30, Proporciones.tobillo, 0.12], polo: [1, 0.1, 0.1]), pie: .plano(abierto: 6))
        // El empeine apoyado sobre el banco, bien adentro del cojín y con el pie acostado hacia atrás en las dos fases
        // (revisión de los 212: quedaba en la orilla y, abajo, en el aire). El ángulo del pie se calcula para que apunte
        // hacia atrás sin importar cómo quede la espinilla. Revisión ficha por ficha: abajo la espinilla atravesaba la
        // orilla del banco; el tobillo queda en la orilla del cojín y la espinilla sube por encima de ella.
        m.pierna(.izquierdo, .objetivo([-0.64, 0.445, -0.12], polo: [0.6, -1, 0]), pie: .angulo(0))
        let pie = m.mundo()[Articulacion.tobilloI.rawValue].rot.act([1, 0, 0])
        let atras = simd_normalize(V3(-1, -0.12, 0))
        let giro = atan2(pie.x * atras.y - pie.y * atras.x, pie.x * atras.x + pie.y * atras.y)
        m[.tobilloI] = rotZ(giro * 180 / .pi)
        // Las manos un poco al frente y afuera de los muslos, y la cámara más de perfil (giro 24): la mancuerna ya no se
        // ve atravesando la rodilla de atrás.
        m.brazos(.angulos(flexion: 12, abduccion: 12, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: [.banco(desde: -1.15, hasta: -0.62)] + m.mancuernas(eje: [1, 0, 0]), giro: 24)
    }

    // MARK: - Peso muerto rumano: bisagra con rodillas casi rectas, la barra a media espinilla

    static func rumano(abajo: Bool) -> Fase {
        var m = Maniqui()
        let barra: V3
        if abajo {
            m.bisagra(inclinacion: 76, rodillas: 0.15, pies: 0.13, cuello: -22, cadera: [-0.28, 0.86, 0])
            let h = m.punto(en: .hombroD)
            barra = [h.x + 0.04, h.y - 0.59, 0]
        } else {
            m.dePie(x: -0.015, inclinacion: -2, pies: 0.13)
            let h = m.punto(en: .hombroD)
            barra = [h.x + 0.085, h.y - 0.6, 0]
        }
        m.brazos(.objetivo(barra + [0, 0, 0.245], polo: [-0.4, 0, 1]))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    // MARK: - Hip thrust: la espalda alta en el canto de un banco atravesado, la barra en la cadera

    static func hipThrust(arriba: Bool) -> Fase {
        var m = Maniqui()
        let hombro = V3(-0.42, 0.50, 0)
        let ang: Float = arriba ? 90 : 62  // del tronco respecto a la vertical (90 = horizontal)
        let dir = V3(sin(rad(ang)), -cos(rad(ang)), 0)  // del hombro hacia la cadera
        let cadera = hombro + dir * 0.47
        m.tronco(cadera: cadera, inclinacion: -ang, lumbar: arriba ? -4 : 0, cuello: arriba ? 30 : 18)
        m.piernas(.objetivo([0.50, Proporciones.tobillo, 0.18], polo: [1, 0.7, 0.3]), pie: .plano(abierto: 10))
        let barra = m.punto(en: .cadera, [0.15, -0.06, 0])
        m.brazos(.objetivo(barra + [0, 0, 0.36], polo: [-0.3, 1, 0.4]))
        let equipo: [Equipo] = [
            // Banco atravesado (a lo largo de Z): el cojín detrás de los hombros.
            .caja(tam: [0.29, 0.06, 1.10], centro: [-0.55, 0.41, 0], chaflan: 0.025),
            .caja(tam: [0.05, 0.36, 0.05], centro: [-0.55, 0.20, 0.42]),
            .caja(tam: [0.05, 0.36, 0.05], centro: [-0.55, 0.20, -0.42]),
            .caja(tam: [0.40, 0.03, 0.06], centro: [-0.55, 0.015, 0.42]),
            .caja(tam: [0.40, 0.03, 0.06], centro: [-0.55, 0.015, -0.42]),
            .barra(centro: barra),
        ]
        return Fase(maniqui: m, equipo: equipo, giro: 180)
    }

    // MARK: - Curl femoral acostado

    static func curlFemoral(doblado: Bool) -> Fase {
        var m = Maniqui()
        m.bocaAbajo(sobre: 0.62, x: 0.02, cuello: -26)
        m.piernas(.angulos(flexion: -6, abduccion: 2, doblez: doblado ? 105 : 6), pie: .angulo(8))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.22, 0.56, 0.26], polo: [-0.5, -0.4, 1]))
        let rodillo = m.punto(en: .tobilloD, [-0.075, 0.04, 0]) * V3(1, 1, 0)
        let rodilla = m.punto(en: .rodillaD) * V3(1, 1, 0)
        let equipo: [Equipo] = [
            .caja(tam: [1.30, 0.08, 0.34], centro: [0.45, 0.58, 0], chaflan: 0.025),
            .caja(tam: [1.30, 0.06, 0.10], centro: [0.45, 0.50, 0]),
            .tubo(de: [0.95, 0.05, 0], a: [0.95, 0.50, 0], radio: 0.03),
            .tubo(de: [0.0, 0.05, 0], a: [0.0, 0.50, 0], radio: 0.03),
            .caja(tam: [1.4, 0.04, 0.5], centro: [0.35, 0.02, 0]),
            .rodillo(centro: rodillo, largo: 0.40, radio: 0.05),
            .tubo(de: rodilla + [0, 0, 0.24], a: rodillo + [0, 0, 0.24], radio: 0.02),
            .volante(centro: rodilla + [0, 0, 0.25], radio: 0.06, grosor: 0.04),
        ]
        return Fase(maniqui: m, equipo: equipo)
    }

    // MARK: - Curl femoral sentado

    static func curlFemoralSentado(doblado: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.50, 0)
        m.tronco(cadera: asiento + [0.02, 0.10, 0], inclinacion: -14, cuello: 4)
        m.piernas(.angulos(flexion: 84, abduccion: 2, doblez: doblado ? 98 : 8), pie: .angulo(6))
        m.brazos(.objetivo(m.punto(en: .cadera, [0.12, -0.02, 0.30]), polo: [-1, 0, 0.3]))
        let rodillo = m.punto(en: .tobilloD, [-0.075, 0.04, 0]) * V3(1, 1, 0)
        let rodilla = m.punto(en: .rodillaD) * V3(1, 1, 0)
        var equipo = Maquinas.asiento(asiento, respaldo: 14, alto: 0.70)
        equipo += [
            .rodillo(centro: rodilla + [-0.10, 0.12, 0], largo: 0.40, radio: 0.05),
            .rodillo(centro: rodillo, largo: 0.40, radio: 0.05),
            .tubo(de: rodilla + [0, 0, 0.24], a: rodillo + [0, 0, 0.24], radio: 0.02),
            .volante(centro: rodilla + [0, 0, 0.25], radio: 0.06, grosor: 0.04),
            .tubo(de: rodilla + [0, 0, 0.27], a: [rodilla.x, 0.05, 0.27], radio: 0.025),
        ]
        return Fase(maniqui: m, equipo: equipo)
    }

    // MARK: - Pantorrilla de pie en máquina: las puntas en el escalón y las almohadillas en los hombros

    static func pantorrilla(arriba: Bool) -> Fase {
        var m = Maniqui()
        let escalon: Float = 0.11
        let sube: Float = arriba ? 0.09 : 0
        let tobillo = V3(0.0, escalon + Proporciones.tobillo - 0.02 + sube, 0.13)
        m.tronco(cadera: [-0.01, Maniqui.alturaCaderaDePie + escalon - 0.02 + sube, 0], inclinacion: 2)
        m.piernas(.objetivo(tobillo, polo: [1, 0, 0.2]), pie: .angulo(arriba ? 32 : -16))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo(h + [0.10, 0.10, 0.04], polo: [0.4, -1, 0.5]))
        var equipo: [Equipo] = [
            .caja(tam: [0.34, escalon, 0.60], centro: [0.26, escalon / 2, 0], chaflan: 0.015),
            .caja(tam: [0.18, 0.08, 0.14], centro: h + [0, 0.09, 0]),
            .caja(tam: [0.18, 0.08, 0.14], centro: espejo(h) + [0, 0.09, 0]),
            .tubo(de: h + [-0.05, 0.10, 0.0], a: [-0.50, h.y + 0.10, 0.18], radio: 0.025),
            .tubo(de: espejo(h) + [-0.05, 0.10, 0.0], a: [-0.50, h.y + 0.10, -0.18], radio: 0.025),
        ]
        equipo += Maquinas.columna(x: -0.52, alto: 2.0)
        return Fase(maniqui: m, equipo: equipo)
    }
}
