import simd

/// Tanda 13 de la biblioteca ampliada: pierna y glúteo en cada equipo del gimnasio. Lo que ya había se reutiliza con otro
/// equipo (la sentadilla con pausa, la frontal en Smith, la copa con pesa rusa o landmine, el rumano con pesa rusa, el hip
/// thrust con mancuerna, las pantorrillas); lo demás tiene postura propia (la cosaca, la hack invertida, la prensa
/// horizontal, los ejercicios de lado en el piso y la plancha Copenhague).
extension Ejercicios {
    static let tanda13: [Ejercicio] = [
        Ejercicio(id: "pause-squat", nombre: "Sentadilla con pausa", grupo: .pierna, foco: focoPierna,
                  inicio: sentadilla(abajo: false), final: sentadilla(abajo: true)),
        Ejercicio(id: "smith-front-squat", nombre: "Sentadilla frontal en Smith", grupo: .pierna, foco: focoPierna,
                  inicio: frontalSmith(abajo: false), final: frontalSmith(abajo: true)),
        Ejercicio(id: "landmine-squat", nombre: "Sentadilla landmine", grupo: .pierna, foco: focoPierna,
                  inicio: sentadillaLandmine(abajo: false), final: sentadillaLandmine(abajo: true)),
        Ejercicio(id: "kb-goblet-squat", nombre: "Sentadilla con copa con pesa rusa", grupo: .pierna, foco: focoPierna,
                  inicio: copaPesaRusa(abajo: false), final: copaPesaRusa(abajo: true)),
        Ejercicio(id: "kb-sumo-squat", nombre: "Sentadilla sumo con pesa rusa", grupo: .pierna, foco: focoPierna,
                  inicio: sumoPesaRusa(abajo: false), final: sumoPesaRusa(abajo: true)),
        Ejercicio(id: "cossack-squat", nombre: "Sentadilla cosaca", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: cosaca(abajo: false), final: cosaca(abajo: true)),
        Ejercicio(id: "reverse-hack-squat", nombre: "Sentadilla hack invertida", grupo: .pierna, foco: focoPierna,
                  inicio: hackInvertida(abajo: false), final: hackInvertida(abajo: true)),
        Ejercicio(id: "horizontal-leg-press", nombre: "Prensa horizontal", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: prensaHorizontal(abajo: true), final: prensaHorizontal(abajo: false)),
        Ejercicio(id: "single-leg-extension", nombre: "Extensión de pierna a una pierna", grupo: .pierna,
                  foco: [.tronco, .piernas],
                  inicio: extensionUnaPierna(extendida: false), final: extensionUnaPierna(extendida: true)),
        Ejercicio(id: "smith-lunge", nombre: "Sentadilla dividida en Smith", grupo: .pierna, foco: focoPierna,
                  inicio: zancadaSmith(abajo: false), final: zancadaSmith(abajo: true)),
        Ejercicio(id: "jumping-lunge", nombre: "Zancadas con salto", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: zancadaSalto(arriba: false), final: zancadaSalto(arriba: true)),
        Ejercicio(id: "broad-jump", nombre: "Salto de longitud", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: saltoLongitud(enElAire: false), final: saltoLongitud(enElAire: true)),
        Ejercicio(id: "ball-leg-curl", nombre: "Curl femoral en pelota", grupo: .pierna, foco: [.tronco, .piernas, .carga],
                  inicio: curlPelota(doblado: false), final: curlPelota(doblado: true)),
        Ejercicio(id: "kb-rdl", nombre: "Peso muerto rumano con pesa rusa", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: rumanoPesaRusa(abajo: false), final: rumanoPesaRusa(abajo: true)),
        Ejercicio(id: "db-hip-thrust", nombre: "Hip thrust con mancuerna", grupo: .pierna, foco: focoPierna,
                  inicio: hipThrustMancuerna(arriba: false), final: hipThrustMancuerna(arriba: true)),
        Ejercicio(id: "band-glute-kickback", nombre: "Patada de glúteo con banda", grupo: .pierna,
                  foco: [.tronco, .piernas, .carga],
                  inicio: patadaBanda(arriba: false), final: patadaBanda(arriba: true)),
        Ejercicio(id: "fire-hydrant", nombre: "Patada lateral en cuatro puntos", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: patadaLateral(arriba: false), final: patadaLateral(arriba: true)),
        Ejercicio(id: "band-hip-abduction", nombre: "Abducción con banda sentado", grupo: .pierna,
                  foco: [.tronco, .piernas, .carga],
                  inicio: abduccionBanda(abiertas: false), final: abduccionBanda(abiertas: true)),
        Ejercicio(id: "clamshell", nombre: "Almeja con banda", grupo: .pierna, foco: [.tronco, .piernas, .carga],
                  inicio: almeja(abierta: false), final: almeja(abierta: true)),
        Ejercicio(id: "side-lying-leg-raise", nombre: "Elevación lateral de pierna acostado", grupo: .pierna,
                  foco: [.tronco, .piernas],
                  inicio: piernaDeLado(arriba: false), final: piernaDeLado(arriba: true)),
        Ejercicio(id: "copenhagen-plank", nombre: "Plancha Copenhague", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: copenhague(arriba: false), final: copenhague(arriba: true)),
        Ejercicio(id: "db-calf-raise", nombre: "Pantorrilla con mancuernas", grupo: .pierna, foco: [.piernas, .carga],
                  inicio: pantorrillaMancuernas(arriba: false), final: pantorrillaMancuernas(arriba: true)),
        Ejercicio(id: "barbell-calf-raise", nombre: "Pantorrilla con barra", grupo: .pierna,
                  foco: [.tronco, .piernas, .carga],
                  inicio: pantorrillaBarra(arriba: false), final: pantorrillaBarra(arriba: true)),
        Ejercicio(id: "bodyweight-calf-raise", nombre: "Pantorrilla sin peso", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: pantorrillaSinPeso(arriba: false), final: pantorrillaSinPeso(arriba: true)),
        Ejercicio(id: "tibialis-raise", nombre: "Elevación de tibial", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: tibial(arriba: false), final: tibial(arriba: true)),
    ]

    // MARK: - Sentadillas

    /// Sentadilla frontal en Smith: la frontal con la barra entre las guías.
    static func frontalSmith(abajo: Bool) -> Fase {
        var f = sentadillaFrontal(abajo: abajo)
        var x: Float = 0.06
        if case let .barra(c, _, _, _) = sentadillaFrontal(abajo: false).equipo.first { x = c.x }
        f.equipo.append(.smith(x: x))
        return f
    }

    /// Sentadilla landmine: la punta de la barra contra el pecho, con las dos manos; la barra baja hacia el ancla en el
    /// piso, al frente.
    static func sentadillaLandmine(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.22, 0.52, 0], inclinacion: 26, lumbar: 2, cuello: -12)
        } else {
            m.tronco(cadera: [-0.03, 0.955, 0], inclinacion: 4, cuello: -2)
        }
        let punta = m.punto(en: .torax, [0.22, 0.10, 0])
        m.brazos(.objetivo(punta + [0.0, -0.02, 0.06], polo: m.direccion(en: .torax, [0.1, -1, 0.5])))
        m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.18], polo: [1, 0.05, 0.5]), pie: .plano(abierto: 22))
        return Fase(maniqui: m, equipo: landmine(punta: punta, ancla: [1.75, 0.06, 0]))
    }

    /// Sentadilla con copa con pesa rusa: la pesa de cabeza contra el pecho, sujeta de los cuernos del asa.
    static func copaPesaRusa(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.22, 0.50, 0], inclinacion: 24, lumbar: 2, cuello: -14)
        } else {
            m.tronco(cadera: [-0.03, 0.955, 0], inclinacion: 2, cuello: -2)
        }
        let arriba = m.direccion(en: .torax, [0, 1, 0])
        let centro = m.punto(en: .torax, [0.22, -0.02, 0])
        let asa = centro + arriba * 0.15
        m.brazos(.objetivo(asa + m.direccion(en: .torax, [0.0, -0.02, 0.06]), polo: m.direccion(en: .torax, [0.1, -1, 0.35])))
        m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.19], polo: [1, 0.05, 0.5]), pie: .plano(abierto: 24))
        return Fase(maniqui: m, equipo: [.kettlebell(centro: centro, arriba: arriba)])
    }

    /// Sentadilla sumo con pesa rusa: la de la mancuerna, con la pesa colgando del asa entre las piernas.
    static func sumoPesaRusa(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.12, 0.58, 0], inclinacion: 14, lumbar: 0, cuello: -8)
        } else {
            m.tronco(cadera: [-0.02, 0.93, 0], inclinacion: 2, cuello: -2)
        }
        m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.36], polo: [0.55, 0, 1]), pie: .plano(abierto: 34))
        let h = m.punto(en: .hombroD)
        let baja = (0.58 * 0.58 - (h.z - 0.05) * (h.z - 0.05)).squareRoot()
        m.brazos(.objetivo([h.x + 0.04, h.y - baja, 0.05], polo: [-0.5, 0, 1]))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [.kettlebell(centro: c - [0, 0.15, 0])])
    }

    /// Sentadilla cosaca: los pies muy abiertos; baja sobre la pierna derecha mientras la izquierda queda estirada al
    /// lado con la punta hacia arriba. De frente a la cámara.
    static func cosaca(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.16, 0.46, 0.26], inclinacion: 24, cuello: -10)
            m.pierna(.derecho, .objetivo([0.0, Proporciones.tobillo, 0.46], polo: [1, 0.2, 0.7]), pie: .plano(abierto: 20))
            m.pierna(.izquierdo, .objetivo([0.02, Proporciones.tobillo + 0.03, -0.46], polo: [0, 1, 0]), pie: .angulo(-30))
            m.brazos(.angulos(flexion: 80, abduccion: 4, rotacion: 0, doblez: 10))
        } else {
            m.tronco(cadera: [-0.02, 0.90, 0], inclinacion: 2, cuello: -2)
            m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.46], polo: [0.4, 0, 1]), pie: .plano(abierto: 20))
            m.brazos(.angulos(flexion: 30, abduccion: 4, rotacion: 0, doblez: 60))
        }
        return Fase(maniqui: m, equipo: [], giro: -62)
    }

    /// Sentadilla hack invertida: de frente a la máquina, el pecho contra el cojín y los hombros bajo las almohadillas;
    /// la cadera se va atrás y el tronco se inclina al frente, al revés de la hack.
    static func hackInvertida(abajo: Bool) -> Fase {
        var m = Maniqui()
        let ang: Float = 24  // el carro corre inclinado hacia adelante desde la vertical
        let u = V3(sin(rad(ang)), cos(rad(ang)), 0)
        let caderaArriba = V3(-0.10, 0.96, 0)
        let cadera = abajo ? caderaArriba - u * 0.46 + V3(-0.12, 0, 0) : caderaArriba
        m.tronco(cadera: cadera, inclinacion: abajo ? 34 : ang, cuello: -8)
        m.piernas(.objetivo([0.02, 0.10 + Proporciones.tobillo, 0.16], polo: [1, 0.05, 0.4]), pie: .plano(abierto: 10))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo(h + m.direccion(en: .torax, [0.16, 0.10, 0.06]), polo: [-0.3, -1, 0.5]))
        let pecho = m.punto(en: .torax, [0.17, 0.08, 0])
        let incl = abajo ? Float(34) : ang
        var equipo: [Equipo] = [
            .caja(tam: [0.07, 0.62, 0.40], centro: pecho + [0.04, -0.04, 0], giro: -incl, chaflan: 0.025),
            .caja(tam: [0.16, 0.08, 0.13], centro: h + [0.0, 0.09, 0.02], giro: -incl),
            .caja(tam: [0.16, 0.08, 0.13], centro: espejo(h) + [0.0, 0.09, -0.02], giro: -incl),
            .caja(tam: [0.62, 0.05, 0.62], centro: [0.0, 0.075, 0], chaflan: 0.015),
            .caja(tam: [1.6, 0.05, 0.7], centro: [0.2, 0.025, 0]),
        ]
        let guia = caderaArriba + V3(0.42, 0, 0)
        for s: Float in [-1, 1] {
            equipo.append(.tubo(de: [guia.x - u.x * 0.85, 0.05, s * 0.27], a: guia + u * 0.90 + [0, 0, s * 0.27], radio: 0.03))
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Prensa horizontal: sentado con el respaldo poco reclinado y los pies en la plataforma vertical, al frente; el
    /// asiento corre hacia atrás al estirar las piernas.
    static func prensaHorizontal(abajo: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.42, 0)
        m.tronco(cadera: asiento + [0.02, 0.10, 0], inclinacion: -30, cuello: 14)
        let cadera = m.punto(en: .musloD)
        let alcance: Float = abajo ? 0.52 : 0.84
        let tobillo = V3(cadera.x + alcance, cadera.y + 0.06, 0.12)
        m.piernas(.objetivo(tobillo, polo: [-0.2, 1, 0.3]), pie: .angulo(abajo ? -16 : 6))
        m.brazos(.objetivo(m.punto(en: .cadera, [0.0, -0.05, 0.30]), polo: [-0.5, 0.3, 1]))
        let placa = V3(tobillo.x + 0.11, tobillo.y + 0.02, 0)
        var equipo = Maquinas.asiento(asiento, respaldo: 30, alto: 0.70)
        equipo += [
            .caja(tam: [0.05, 0.60, 0.56], centro: placa, chaflan: 0.015),
            .tubo(de: placa + [0.03, -0.20, 0], a: [placa.x + 0.03, 0.04, 0], radio: 0.04),
            .caja(tam: [0.40, 0.04, 0.50], centro: [placa.x + 0.03, 0.02, 0]),
            .tubo(de: [asiento.x, 0.18, 0.25], a: [placa.x, 0.18, 0.25], radio: 0.025),
            .tubo(de: [asiento.x, 0.18, -0.25], a: [placa.x, 0.18, -0.25], radio: 0.025),
        ]
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Extensión de pierna a una pierna: la de la máquina con solo la derecha en el rodillo; la izquierda se queda
    /// doblada.
    static func extensionUnaPierna(extendida: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.50, 0)
        m.tronco(cadera: asiento + [0.02, 0.10, 0], inclinacion: -10, cuello: 2)
        m.pierna(.derecho, .angulos(flexion: 86, abduccion: 2, doblez: extendida ? 6 : 88), pie: .angulo(4))
        m.pierna(.izquierdo, .angulos(flexion: 86, abduccion: 2, doblez: 96), pie: .angulo(4))
        m.brazos(.objetivo(m.punto(en: .cadera, [0.06, -0.04, 0.27]), polo: [-1, 0, 0.3]))
        let rodillo = m.punto(en: .tobilloD, [0.075, 0.05, 0]) * V3(1, 1, 0)
        let rodilla = m.punto(en: .rodillaD) * V3(1, 1, 0)
        var equipo = Maquinas.asiento(asiento, respaldo: 10, alto: 0.70)
        equipo += [
            .rodillo(centro: rodillo, largo: 0.40, radio: 0.05),
            .tubo(de: rodilla + [0, 0, 0.24], a: rodillo + [0, 0, 0.24], radio: 0.02),
            .volante(centro: rodilla + [0, 0, 0.25], radio: 0.06, grosor: 0.04),
            .tubo(de: rodilla + [0, 0, 0.27], a: [rodilla.x, 0.05, 0.27], radio: 0.025),
        ]
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Zancadas en Smith: un pie adelante y el otro atrás sobre la punta, la barra de la Smith en la espalda; solo sube
    /// y baja la cadera.
    static func zancadaSmith(abajo: Bool) -> Fase {
        var m = Maniqui()
        let guia: Float = -0.08
        m.tronco(cadera: abajo ? [-0.07, 0.57, 0] : [-0.07, 0.87, 0], inclinacion: 4, cuello: -2)
        _ = sobreElPie(&m, en: m.punto(en: .torax, [-0.085, 0.262, 0]), sobre: guia)
        m.pierna(.derecho, .objetivo([0.30, Proporciones.tobillo, 0.12], polo: [1, 0.1, 0.1]), pie: .plano(abierto: 6))
        m.pierna(.izquierdo, .objetivo([-0.56, 0.11, -0.12], polo: abajo ? [0.6, -1, 0] : [1, -0.2, 0]),
                 pie: .angulo(abajo ? 52 : 44))
        let barra = m.punto(en: .torax, [-0.085, 0.262, 0])
        m.brazos(.objetivo(barra + m.direccion(en: .torax, [0, 0, 0.36]), polo: m.direccion(en: .torax, [-0.8, -1, 0.35])))
        return Fase(maniqui: m, equipo: [.barra(centro: barra), .smith(x: guia)], giro: 20)
    }

    /// Zancadas con salto: abajo en zancada con los brazos listos; en el aire, las piernas cambian de lugar.
    static func zancadaSalto(arriba: Bool) -> Fase {
        var m = Maniqui()
        if arriba {
            m.tronco(cadera: [-0.04, 1.02, 0], inclinacion: 2, cuello: -2)
            m.pierna(.derecho, .angulos(flexion: 34, abduccion: 2, doblez: 40), pie: .angulo(30))
            m.pierna(.izquierdo, .angulos(flexion: -18, abduccion: 2, doblez: 50), pie: .angulo(40))
            m.brazos(.angulos(flexion: 40, abduccion: 10, rotacion: 0, doblez: 70))
        } else {
            m.tronco(cadera: [-0.04, 0.58, 0], inclinacion: 4, cuello: -2)
            m.pierna(.derecho, .objetivo([0.40, Proporciones.tobillo, 0.12], polo: [1, 0.1, 0.1]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .objetivo([-0.52, 0.11, -0.12], polo: [0.6, -1, 0]), pie: .angulo(52))
            m.brazos(.angulos(flexion: -20, abduccion: 10, rotacion: 0, doblez: 70))
        }
        return Fase(maniqui: m, equipo: [], giro: 20)
    }

    /// Salto de longitud: abajo en bisagra con los brazos atrás; en el aire hacia adelante, las rodillas recogidas al
    /// frente y los brazos estirados.
    static func saltoLongitud(enElAire: Bool) -> Fase {
        var m = Maniqui()
        if enElAire {
            m.tronco(cadera: [0.60, 1.15, 0], inclinacion: 34, cuello: -10)
            m.piernas(.angulos(flexion: 20, abduccion: 4, doblez: 60), pie: .angulo(45))
            m.brazos(.angulos(flexion: 150, abduccion: 8, rotacion: 0, doblez: 8))
        } else {
            m.bisagra(inclinacion: 48, rodillas: 0.55, pies: 0.15, cuello: -18)
            m.brazos(.angulos(flexion: -55, abduccion: 8, rotacion: 0, doblez: 8))
        }
        return Fase(maniqui: m, equipo: [])
    }

    // MARK: - Femoral y bisagra

    /// Curl femoral en pelota: boca arriba con los talones sobre la pelota y la cadera arriba; al doblar las rodillas la
    /// pelota rueda hacia los glúteos.
    static func curlPelota(doblado: Bool) -> Fase {
        var m = Maniqui()
        let r: Float = 0.28
        let bola = V3(doblado ? 0.22 : 0.78, r, 0)
        let hombro = V3(-0.60, 0.10, 0)
        let tobillo = V3(bola.x - (doblado ? 0.10 : 0.06), 2 * r - 0.02, 0.10)
        let ang: Float
        if doblado {
            ang = 124
        } else {
            let d = simd_normalize(tobillo * V3(1, 1, 0) - hombro)
            ang = atan2(d.x, -d.y) * 180 / .pi
        }
        let dir = V3(sin(rad(ang)), -cos(rad(ang)), 0)
        m.tronco(cadera: hombro + dir * 0.47, inclinacion: -ang, cuello: doblado ? 30 : 10)
        m.piernas(.objetivo(tobillo, polo: [0.3, 1, 0.2]), pie: .angulo(-10))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.46, 0.035, 0.26], polo: [0, 1, 0.4]), muneca: 10)
        return Fase(maniqui: m, equipo: [.balon(centro: bola, radio: r)])
    }

    /// Peso muerto rumano con pesa rusa: la bisagra del rumano con una pesa rusa colgando de las dos manos.
    static func rumanoPesaRusa(abajo: Bool) -> Fase {
        var m = Maniqui()
        let mano: V3
        if abajo {
            m.bisagra(inclinacion: 72, rodillas: 0.15, pies: 0.14, cuello: -22, cadera: [-0.28, 0.86, 0])
            let h = m.punto(en: .hombroD)
            mano = [h.x + 0.05, h.y - 0.56, 0.05]
        } else {
            m.dePie(x: -0.015, inclinacion: -2, pies: 0.14)
            let h = m.punto(en: .hombroD)
            mano = [h.x + 0.10, h.y - 0.56, 0.05]
        }
        m.brazos(.objetivo(mano, polo: [-0.4, 0, 1]))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [.kettlebell(centro: c - [0, 0.15, 0])])
    }

    // MARK: - Glúteo

    /// Hip thrust con mancuerna: el del banco con una mancuerna atravesada sobre la cadera, sujeta de las cabezas.
    static func hipThrustMancuerna(arriba: Bool) -> Fase {
        var m = Maniqui()
        let hombro = V3(-0.42, 0.50, 0)
        let ang: Float = arriba ? 90 : 62
        let dir = V3(sin(rad(ang)), -cos(rad(ang)), 0)
        m.tronco(cadera: hombro + dir * 0.47, inclinacion: -ang, lumbar: arriba ? -4 : 0, cuello: arriba ? 30 : 18)
        m.piernas(.objetivo([0.50, Proporciones.tobillo, 0.18], polo: [1, 0.7, 0.3]), pie: .plano(abierto: 10))
        let pesa = m.punto(en: .cadera, [0.14, -0.04, 0])
        m.brazos(.objetivo(pesa + [0, 0.02, 0.15], polo: [-0.3, 1, 0.6]))
        return Fase(maniqui: m, equipo: [
            .caja(tam: [0.29, 0.06, 1.10], centro: [-0.55, 0.41, 0], chaflan: 0.025),
            .caja(tam: [0.05, 0.36, 0.05], centro: [-0.55, 0.20, 0.42]),
            .caja(tam: [0.05, 0.36, 0.05], centro: [-0.55, 0.20, -0.42]),
            .caja(tam: [0.40, 0.03, 0.06], centro: [-0.55, 0.015, 0.42]),
            .caja(tam: [0.40, 0.03, 0.06], centro: [-0.55, 0.015, -0.42]),
            .mancuerna(centro: pesa, eje: [0, 0, 1]),
        ], giro: 180)
    }

    /// Patada de glúteo con banda: en cuatro apoyos, la banda pasa por la planta del pie derecho y se sujeta bajo las
    /// manos; el pie empuja hacia atrás y arriba hasta estirar la pierna.
    static func patadaBanda(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.cuatroApoyos(x: -0.25, cuello: -10)
        if arriba {
            m.pierna(.derecho, .angulos(flexion: -8, abduccion: 2, doblez: 8), pie: .angulo(-10))
        } else {
            m.pierna(.derecho, .angulos(flexion: 100, abduccion: 2, doblez: 110), pie: .angulo(-10))
        }
        let pie = m.punto(en: .tobilloD)
        return Fase(maniqui: m, equipo: [
            .caja(tam: [1.30, 0.03, 0.60], centro: [-0.05, 0.015, 0]),
            .banda(puntos: [m.palma(.derecho) + [0, 0.02, 0], pie + [-0.07, 0, 0], m.palma(.izquierdo) + [0, 0.02, 0]],
                   radio: 0.012),
        ], giro: 20)
    }

    /// Patada lateral en cuatro puntos (fire hydrant): en cuatro apoyos; la rodilla derecha, doblada a 90°, se abre
    /// hacia el lado hasta que el muslo queda casi a la altura de la cadera.
    static func patadaLateral(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.cuatroApoyos(x: -0.25, cuello: -10)
        if arriba {
            m.pierna(.derecho, .angulos(flexion: 84, abduccion: 60, doblez: 90), pie: .angulo(10))
        }
        return Fase(maniqui: m, equipo: [.caja(tam: [1.30, 0.03, 0.60], centro: [-0.05, 0.015, 0])], giro: -40)
    }

    /// Abducción con banda sentado: en la orilla del banco con la banda arriba de las rodillas; las rodillas se abren
    /// contra la banda. De frente a la cámara.
    static func abduccionBanda(abiertas: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.44, 0)
        m.tronco(cadera: asiento + [0.02, 0.10, 0], inclinacion: 10, cuello: -4)
        let polo: V3 = abiertas ? [0.6, 0.3, 1] : [1, 0.4, 0.15]
        m.pierna(.derecho, .objetivo([0.44, Proporciones.tobillo, abiertas ? 0.24 : 0.13], polo: polo), pie: .plano(abierto: 10))
        m.pierna(.izquierdo, .objetivo([0.44, Proporciones.tobillo, -(abiertas ? 0.24 : 0.13)], polo: espejo(polo)),
                 pie: .plano(abierto: 10))
        m.brazos(.objetivo([asiento.x - 0.08, asiento.y + 0.02, 0.24], polo: [-1, 0, 0.6]), muneca: 30)
        let d = m.punto(en: .rodillaD), i = m.punto(en: .rodillaI)
        return Fase(maniqui: m, equipo: [
            .banco(desde: -0.55, hasta: 0.20),
            .banda(puntos: [d + [-0.08, 0.04, 0.05], i + [-0.08, 0.04, -0.05]], radio: 0.016),
        ], giro: -62)
    }

    /// De lado en el piso sobre el antebrazo izquierdo, de frente a la cámara: la cabeza hacia +X y el lado derecho
    /// arriba (como la plancha lateral, con la cadera en el piso).
    static func deLadoEnElPiso(_ m: inout Maniqui) {
        let deLado = simd_quatf(simd_float3x3(columns: ([0, 0, 1], [1, 0, 0], [0, 1, 0])))
        m.raiz = [-0.10, 0.16, 0]
        m[.cadera] = simd_normalize(rotZ(12) * deLado)
        m[.cuello] = rotZ(4)
        let hI = m.punto(en: .hombroI)
        m.brazo(.izquierdo, .objetivo([hI.x + 0.03, 0.045, 0.24], polo: [0, -1, -0.2]))
        let hD = m.punto(en: .hombroD)
        m.brazo(.derecho, .objetivo(hD + [0.10, -0.24, 0.30], polo: [0, 1, 0.2]))
    }

    /// Almeja con banda: de lado, las rodillas dobladas al frente y los pies juntos; la rodilla de arriba se abre
    /// contra la banda sin separar los pies.
    static func almeja(abierta: Bool) -> Fase {
        var m = Maniqui()
        deLadoEnElPiso(&m)
        m.pierna(.izquierdo, .angulos(flexion: 50, abduccion: 0, doblez: 95), pie: .angulo(0))
        m.pierna(.derecho, .angulos(flexion: 50, abduccion: abierta ? 38 : 0, rotacion: abierta ? -34 : 0, doblez: 95),
                 pie: .angulo(0))
        let d = m.punto(en: .rodillaD), i = m.punto(en: .rodillaI)
        // La banda, un poco arriba de las rodillas (hacia la cadera).
        let arriba = simd_normalize(m.punto(en: .cadera) - (d + i) / 2) * 0.08
        return Fase(maniqui: m, equipo: [
            .caja(tam: [1.60, 0.03, 0.70], centro: [-0.20, 0.015, 0.10]),
            .banda(puntos: [d + arriba, i + arriba], radio: 0.016),
        ])
    }

    /// Elevación lateral de pierna acostado: de lado con las piernas estiradas; la de arriba sube recta.
    static func piernaDeLado(arriba: Bool) -> Fase {
        var m = Maniqui()
        deLadoEnElPiso(&m)
        m.pierna(.izquierdo, .angulos(flexion: 4, abduccion: 0, doblez: 4), pie: .angulo(0))
        m.pierna(.derecho, .angulos(flexion: 4, abduccion: arriba ? 40 : 2, doblez: 2), pie: .angulo(0))
        return Fase(maniqui: m, equipo: [.caja(tam: [1.90, 0.03, 0.70], centro: [-0.40, 0.015, 0.10])])
    }

    /// Plancha Copenhague: de lado sobre el antebrazo izquierdo, el pie de arriba (el derecho) sobre el banco y el
    /// cuerpo recto; la pierna de abajo sube hasta tocar el banco por debajo.
    static func copenhague(arriba: Bool) -> Fase {
        var m = Maniqui()
        let deLado = simd_quatf(simd_float3x3(columns: ([0, 0, 1], [1, 0, 0], [0, 1, 0])))
        let a: Float = -2
        let dir = V3(cos(rad(a)), sin(rad(a)), 0)
        let tobillo = V3(-0.86, 0.52, 0)
        m.raiz = tobillo + dir * 0.905
        m[.cadera] = simd_normalize(rotZ(a) * deLado)
        m[.cuello] = rotZ(4)
        m.pierna(.derecho, .objetivo(tobillo, polo: [0, 0, 1]), pie: .angulo(10))
        m.pierna(.izquierdo, .objetivo(arriba ? tobillo + [0.02, -0.17, 0] : [-0.62, 0.06, 0], polo: [0, 0, 1]),
                 pie: .angulo(10))
        let hI = m.punto(en: .hombroI)
        m.brazo(.izquierdo, .objetivo([hI.x + 0.03, 0.045, 0.27], polo: [0, -1, -0.2]))
        m.brazo(.derecho, .objetivo(m.punto(en: .cadera) + [0.02, 0.12, 0.04], polo: [0, 1, 0.3]))
        return Fase(maniqui: m, equipo: [.banco(desde: -1.05, hasta: -0.70, altura: 0.44)])
    }

    // MARK: - Pantorrilla y tibial

    /// Pantorrilla con mancuernas: las puntas en el escalón y una mancuerna colgando en cada mano.
    static func pantorrillaMancuernas(arriba: Bool) -> Fase {
        var m = Maniqui()
        let escalon: Float = 0.11
        let sube: Float = arriba ? 0.09 : 0
        let tobillo = V3(0.0, escalon + Proporciones.tobillo - 0.02 + sube, 0.13)
        m.tronco(cadera: [-0.01, Maniqui.alturaCaderaDePie + escalon - 0.02 + sube, 0], inclinacion: 2)
        m.piernas(.objetivo(tobillo, polo: [1, 0, 0.2]), pie: .angulo(arriba ? 32 : -16))
        m.brazos(.angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: [
            .caja(tam: [0.34, escalon, 0.60], centro: [0.26, escalon / 2, 0], chaflan: 0.015),
        ] + m.mancuernas(eje: [1, 0, 0]))
    }

    /// Pantorrilla con barra: las puntas en el escalón y la barra en la espalda, sin máquina.
    static func pantorrillaBarra(arriba: Bool) -> Fase {
        var f = pantorrillaSmith(arriba: arriba)
        f.equipo.removeAll { if case .smith = $0 { true } else { false } }
        return f
    }

    /// Pantorrilla sin peso: de pie en el piso, sube a las puntas con las manos en la cintura.
    static func pantorrillaSinPeso(arriba: Bool) -> Fase {
        var m = Maniqui()
        let sube: Float = arriba ? 0.09 : 0
        m.tronco(cadera: [-0.01, Maniqui.alturaCaderaDePie + sube, 0], inclinacion: 2)
        m.piernas(.objetivo([0.0, Proporciones.tobillo + sube, 0.12], polo: [1, 0, 0.2]),
                  pie: arriba ? .angulo(40) : .plano(abierto: 6))
        m.brazos(.objetivo(m.punto(en: .cadera, [0.02, 0.10, 0.20]), polo: [-0.6, -0.2, 1]))
        return Fase(maniqui: m, equipo: [])
    }

    /// Elevación de tibial: la espalda contra la pared y los talones al frente; las puntas suben hacia las espinillas.
    static func tibial(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.30, 0.90, 0], inclinacion: -8, cuello: 6)
        m.piernas(.objetivo([0.24, Proporciones.tobillo, 0.13], polo: [1, 0, 0.2]),
                  pie: arriba ? .angulo(-34) : .plano(abierto: 6))
        m.brazos(.angulos(flexion: 0, abduccion: 10, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: [.caja(tam: [0.06, 1.90, 0.90], centro: [-0.52, 0.95, 0], chaflan: 0.01)])
    }
}
