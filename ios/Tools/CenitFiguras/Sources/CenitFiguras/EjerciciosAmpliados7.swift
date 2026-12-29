import simd

/// Tanda 7 de la biblioteca ampliada (la biblioteca de Free Exercise DB): espalda y brazos. Lo que ya había se reutiliza con
/// otro equipo (el remo con barra en Smith, los encogimientos en polea o con barra hexagonal, el curl inclinado con agarre
/// martillo); lo demás tiene postura propia.
extension Ejercicios {
    static let tanda7: [Ejercicio] = [
        // Espalda
        Ejercicio(id: "assisted-pull-up", nombre: "Dominadas asistidas en máquina", grupo: .espalda,
                  foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: dominadasAsistidas(arriba: false), final: dominadasAsistidas(arriba: true)),
        Ejercicio(id: "band-assisted-pull-up", nombre: "Dominadas asistidas con banda", grupo: .espalda,
                  foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: dominadasConLiga(arriba: false), final: dominadasConLiga(arriba: true)),
        Ejercicio(id: "scapular-pull-up", nombre: "Dominadas escapulares", grupo: .espalda,
                  inicio: dominadaEscapular(arriba: false), final: dominadaEscapular(arriba: true)),
        Ejercicio(id: "behind-neck-pulldown", nombre: "Jalón tras nuca", grupo: .espalda,
                  inicio: jalonTrasNuca(abajo: false), final: jalonTrasNuca(abajo: true)),
        Ejercicio(id: "barbell-pullover", nombre: "Pullover con barra", grupo: .espalda,
                  inicio: pulloverBarra(atras: false), final: pulloverBarra(atras: true)),
        Ejercicio(id: "smith-row", nombre: "Remo en Smith", grupo: .espalda,
                  inicio: remoSmith(arriba: false), final: remoSmith(arriba: true)),
        Ejercicio(id: "chest-supported-t-bar-row", nombre: "Remo en T con pecho apoyado", grupo: .espalda,
                  inicio: remoTApoyado(arriba: false), final: remoTApoyado(arriba: true)),
        Ejercicio(id: "kettlebell-row", nombre: "Remo con pesa rusa", grupo: .espalda,
                  inicio: remoPesaRusa(arriba: false), final: remoPesaRusa(arriba: true)),
        Ejercicio(id: "renegade-row", nombre: "Remo renegado", grupo: .espalda, foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: remoRenegado(arriba: false), final: remoRenegado(arriba: true)),
        Ejercicio(id: "trx-row", nombre: "Remo en TRX", grupo: .espalda, foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: remoTRX(arriba: false), final: remoTRX(arriba: true)),
        Ejercicio(id: "smith-shrug", nombre: "Encogimientos en Smith", grupo: .espalda,
                  inicio: encogimientosSmith(arriba: false), final: encogimientosSmith(arriba: true)),
        Ejercicio(id: "cable-shrug", nombre: "Encogimientos en polea", grupo: .espalda,
                  inicio: encogimientosPolea(arriba: false), final: encogimientosPolea(arriba: true)),
        Ejercicio(id: "machine-shrug", nombre: "Encogimientos en máquina", grupo: .espalda,
                  inicio: encogimientosMaquina(arriba: false), final: encogimientosMaquina(arriba: true)),
        Ejercicio(id: "trap-bar-shrug", nombre: "Encogimientos con barra hexagonal", grupo: .espalda,
                  inicio: encogimientosHex(arriba: false), final: encogimientosHex(arriba: true)),

        // Brazos
        Ejercicio(id: "cross-body-hammer-curl", nombre: "Curl martillo cruzado", grupo: .brazos,
                  inicio: curlMartilloCruzado(arriba: false), final: curlMartilloCruzado(arriba: true)),
        Ejercicio(id: "incline-hammer-curl", nombre: "Curl martillo inclinado", grupo: .brazos,
                  inicio: curlMartilloInclinado(arriba: false), final: curlMartilloInclinado(arriba: true)),
        Ejercicio(id: "cable-preacher-curl", nombre: "Curl predicador en polea", grupo: .brazos,
                  inicio: curlPredicadorPolea(arriba: false), final: curlPredicadorPolea(arriba: true)),
        Ejercicio(id: "high-cable-curl", nombre: "Curl en polea alta", grupo: .brazos,
                  inicio: curlPoleaAlta(arriba: false), final: curlPoleaAlta(arriba: true)),
        Ejercicio(id: "single-arm-cable-curl", nombre: "Curl en polea a un brazo", grupo: .brazos,
                  inicio: curlPoleaUnBrazo(arriba: false), final: curlPoleaUnBrazo(arriba: true)),
        Ejercicio(id: "drag-curl", nombre: "Curl arrastrado", grupo: .brazos,
                  inicio: curlArrastrado(arriba: false), final: curlArrastrado(arriba: true)),
        Ejercicio(id: "wrist-roller", nombre: "Rodillo de muñeca", grupo: .brazos,
                  inicio: rodilloMuneca(arriba: false), final: rodilloMuneca(arriba: true)),
        Ejercicio(id: "plate-pinch", nombre: "Pinza con discos", grupo: .brazos,
                  inicio: pinzaDiscos(), final: pinzaDiscos()),
        Ejercicio(id: "behind-back-wrist-curl", nombre: "Curl de muñeca por detrás", grupo: .brazos,
                  inicio: curlMunecaTrasEspalda(arriba: false), final: curlMunecaTrasEspalda(arriba: true)),
        Ejercicio(id: "one-arm-db-overhead-extension", nombre: "Extensión de tríceps en copa a una mano", grupo: .brazos,
                  inicio: extensionUnaMano(arriba: false), final: extensionUnaMano(arriba: true)),
        Ejercicio(id: "barbell-overhead-extension", nombre: "Extensión de tríceps con barra sobre la cabeza", grupo: .brazos,
                  inicio: extensionBarraArriba(arriba: false), final: extensionBarraArriba(arriba: true)),
        Ejercicio(id: "cable-skull-crusher", nombre: "Press francés en polea", grupo: .brazos,
                  inicio: pressFrancesPolea(abajo: false), final: pressFrancesPolea(abajo: true)),
        Ejercicio(id: "jm-press", nombre: "Press JM", grupo: .brazos,
                  inicio: pressJM(abajo: false), final: pressJM(abajo: true)),
        Ejercicio(id: "smith-close-grip-press", nombre: "Press cerrado en Smith", grupo: .brazos,
                  inicio: pressBarra(angulo: 0, abajo: false, smith: true, agarre: 0.23),
                  final: pressBarra(angulo: 0, abajo: true, smith: true, agarre: 0.23)),
    ]

    // MARK: - Espalda

    /// Dominadas asistidas en máquina: de rodillas en el cojín que empuja hacia arriba, las manos en la barra de arriba.
    static func dominadasAsistidas(arriba: Bool) -> Fase {
        var f = dominadasAgarre(arriba: arriba, manos: 0.40)
        f.maniqui.piernas(.angulos(flexion: 0, abduccion: 3, doblez: 92), pie: .angulo(10))
        let rod = f.maniqui.punto(en: .rodillaD)
        let cojin = V3(rod.x - 0.13, rod.y - 0.075, 0)
        f.equipo += [
            .caja(tam: [0.34, 0.06, 0.42], centro: cojin, chaflan: 0.02),
            .tubo(de: cojin + [-0.16, -0.03, 0], a: [-0.66, 0.62, 0], radio: 0.03),
        ]
        f.equipo += Maquinas.columna(x: -0.70, alto: 2.40)
        f.piso = true
        return f
    }

    /// Dominadas asistidas con liga: la liga cuelga de la barra y pasa por debajo de las rodillas dobladas.
    static func dominadasConLiga(arriba: Bool) -> Fase {
        var f = dominadasAgarre(arriba: arriba, manos: 0.40)
        f.maniqui.piernas(.angulos(flexion: 6, abduccion: 2, doblez: 84), pie: .angulo(20))
        let h = alturaBarraDominadas
        let rodD = f.maniqui.punto(en: .rodillaD), rodI = f.maniqui.punto(en: .rodillaI)
        f.equipo.append(.banda(puntos: [[0, h, 0.07], [rodD.x + 0.02, rodD.y - 0.06, 0.07],
                                        [rodI.x + 0.02, rodI.y - 0.06, -0.07], [0, h, -0.07]], radio: 0.014))
        return f
    }

    /// Dominadas escapulares: colgado con los brazos rectos; solo bajan y se juntan los hombros, el pecho sube unos
    /// centímetros sin doblar los codos.
    static func dominadaEscapular(arriba: Bool) -> Fase {
        var m = Maniqui()
        let h = alturaBarraDominadas
        m.encogidos = arriba ? -0.02 : 0.07
        m.colgado(barra: h, manos: 0.40, inclinacion: arriba ? -12 : -2, cuello: arriba ? -12 : -2, piernas: 8, doblez: 14)
        m.raiz.y += arriba ? 0.04 : -0.05
        m.brazos(.objetivo([0, h, 0.40], polo: [0.25, 0, 1]))
        return Fase(maniqui: m, equipo: [.barraDominadas(altura: h)], piso: false)
    }

    /// Jalón tras nuca: el jalón al pecho con la cabeza un poco al frente; la barra baja por detrás hasta la nuca.
    static func jalonTrasNuca(abajo: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.48, 0)
        m.sentado(asiento: asiento, respaldo: abajo ? -6 : 2, cuello: abajo ? 16 : -10,
                  pies: [0.40, Proporciones.tobillo, 0.17], polo: [1, 0.6, 0.3])
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x - 0.10, h.y + 0.06, 0.44] : [h.x - 0.02, h.y + 0.56, 0.42]
        m.brazos(.objetivo(mano, polo: abajo ? [0, -1, 0.6] : [0, -0.2, 1]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let centro = (manos[0] + manos[1]) / 2
        let rueda = V3(0.0, 2.30, 0)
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

    /// Pullover con barra: acostado en el banco, la barra sobre el pecho con los codos apenas doblados baja en arco
    /// detrás de la cabeza.
    static func pulloverBarra(atras: Bool) -> Fase {
        var m = Maniqui()
        m.acostado(sobre: 0.44, x: 0.30, pies: [0.86, Proporciones.tobillo, 0.25])
        let h = m.punto(en: .hombroD)
        let c: V3 = atras ? [h.x - 0.50, h.y + 0.14, 0] : [h.x + 0.02, h.y + 0.55, 0]
        m.brazos(.objetivo(c + [0, 0, 0.24], polo: atras ? [0, 1, 0.5] : [0.4, 0.2, 0.6]))
        return Fase(maniqui: m, equipo: [.banco(desde: -0.74, hasta: 0.46), .barra(centro: c, largo: 1.4, radioDisco: 0.14)],
                    giro: 180)
    }

    /// Remo en Smith: el remo con barra con la barra en las guías.
    static func remoSmith(arriba: Bool) -> Fase {
        var f = remo(arriba: arriba)
        if case let .barra(c, _, _, _) = f.equipo.first { f.equipo.append(.smith(x: c.x)) }
        return f
    }

    /// Remo en T con pecho apoyado: el pecho en el cojín inclinado; los mangos de la palanca cargada suben al abdomen.
    static func remoTApoyado(arriba: Bool) -> Fase {
        var m = Maniqui()
        let incl: Float = 48
        var equipo = pechoEnBanco(&m, inclinacion: incl)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? m.punto(en: .torax, [0.14, -0.06, 0.25]) : [h.x + 0.04, h.y - 0.56, 0.25]
        m.brazos(.objetivo(mano, polo: arriba ? [-0.8, 1, 0.3] : [-0.4, 0.2, 1]))
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let centro = (d + i) / 2
        let pivote = V3(h.x + 0.95, 0.12, 0)
        equipo += [
            .caja(tam: [0.16, 0.08, 0.20], centro: [pivote.x, 0.04, 0]),
            .tubo(de: pivote, a: centro + [0, -0.06, 0], radio: 0.024),
            .tubo(de: d + [0, 0, 0.06], a: i - [0, 0, 0.06], radio: 0.017),
            .tubo(de: centro + [0, -0.06, 0.12], a: centro + [0, -0.06, -0.12], radio: 0.02),
            .disco(centro: centro + [0.12, -0.10, 0], eje: simd_normalize(centro - pivote), radio: 0.17),
        ]
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Remo con pesa rusa: el remo con mancuerna (rodilla y mano izquierdas en el banco) con una pesa rusa.
    static func remoPesaRusa(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.22, 0.90, -0.03], inclinacion: 80, cuello: -24)
        let musloI = m.punto(en: .musloI)
        m.pierna(.izquierdo, .objetivo([musloI.x - 0.42, 0.50, -0.12], polo: [0.4, -1, 0]), pie: .angulo(30))
        m.pierna(.derecho, .objetivo([-0.12, Proporciones.tobillo, 0.30], polo: [1, 0, 0.3]), pie: .plano(abierto: 12))
        let hI = m.punto(en: .hombroI)
        m.brazo(.izquierdo, .objetivo([hI.x + 0.04, 0.44 + 0.035, -0.20], polo: [-1, 0, -0.3]))
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x - 0.24, h.y - 0.08, h.z + 0.06] : [h.x + 0.03, h.y - 0.50, h.z + 0.05]
        m.brazo(.derecho, .objetivo(mano, polo: arriba ? [-0.5, 1, 0.2] : [-0.6, 0.1, 0.4]))
        let p = m.palma(.derecho)
        return Fase(maniqui: m, equipo: [.banco(desde: -0.75, hasta: 0.50), .kettlebell(centro: p - [0, 0.15, 0])])
    }

    /// Remo renegado: en plancha alta con las manos en dos mancuernas; una mano sube a las costillas y la otra empuja
    /// el piso.
    static func remoRenegado(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.plancha(hombros: 0.66, manosX: 0.32, pies: 0.10)
        m.piernas(.objetivo([m.punto(en: .tobilloD).x, Proporciones.tobillo, 0.24], polo: [0, -1, 0.3]), pie: .angulo(38))
        let manoI = V3(0.32, 0.10, -0.20)
        m.brazo(.izquierdo, .objetivo(manoI, polo: [-1, 0, -0.6]))
        let mano: V3 = arriba ? m.punto(en: .torax, [0.10, -0.06, 0.24]) : [0.32, 0.10, 0.20]
        m.brazo(.derecho, .objetivo(mano, polo: arriba ? [-0.6, 1, 0.3] : [-1, 0, 0.6]))
        return Fase(maniqui: m, equipo: [.mancuerna(centro: m.palma(.derecho), eje: [1, 0, 0]),
                                         .mancuerna(centro: m.palma(.izquierdo), eje: [1, 0, 0])])
    }

    /// Remo en TRX: inclinado hacia atrás con los talones en el piso y el cuerpo recto, colgado de las dos asas; el
    /// pecho sube hacia las manos.
    static func remoTRX(arriba: Bool) -> Fase {
        var m = Maniqui()
        let tobillo = V3(0.55, 0.07, 0)
        let ang: Float = arriba ? 64 : 52
        let dir = V3(-cos(rad(ang)), sin(rad(ang)), 0)
        let cadera = tobillo + dir * 0.905
        m.tronco(cadera: cadera, inclinacion: -(90 - ang), cuello: arriba ? 4 : 0)
        m.piernas(.objetivo([tobillo.x, tobillo.y, 0.12], polo: [0, 1, 0]), pie: .angulo(10))
        let ancla = V3(-0.40, 2.55, 0)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? m.punto(en: .torax, [0.20, 0.02, 0.24]) : h + simd_normalize(ancla - h) * 0.57 + [0, 0, -0.02]
        m.brazos(.objetivo(mano, polo: arriba ? [1, -0.5, 1] : [0.3, -0.3, 1]))
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        return Fase(maniqui: m, equipo: [
            .banda(puntos: [ancla, d + [0, 0.05, 0]], radio: 0.012),
            .banda(puntos: [ancla, i + [0, 0.05, 0]], radio: 0.012),
            .tubo(de: d + [0, 0, -0.06], a: d + [0, 0, 0.06], radio: 0.016),
            .tubo(de: i + [0, 0, -0.06], a: i + [0, 0, 0.06], radio: 0.016),
            .caja(tam: [0.10, 0.06, 0.10], centro: ancla, chaflan: 0.01),
        ], giro: 180)
    }

    /// Encogimientos en Smith: los de barra con la barra en las guías.
    static func encogimientosSmith(arriba: Bool) -> Fase {
        var f = encogimientos(arriba: arriba, barra: true)
        if case let .barra(c, _, _, _) = f.equipo.first { f.equipo.append(.smith(x: c.x)) }
        return f
    }

    /// Encogimientos en polea: de pie frente a la polea baja, la barra recta frente a los muslos.
    static func encogimientosPolea(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.encogidos = arriba ? 0.06 : 0
        m.dePie(x: -0.015, inclinacion: 0, pies: 0.13)
        let h = m.punto(en: .hombroD)
        let b: V3 = [h.x + 0.085, h.y - 0.6, 0]
        m.brazos(.objetivo(b + [0, 0, 0.245], polo: [-0.4, 0, 1]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let centro = (manos[0] + manos[1]) / 2
        let rueda = V3(0.62, 0.16, 0)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: centro, agarre: .barra(largo: 0.62), manos: manos, haciaX: -1))
    }

    /// Encogimientos en máquina: de pie entre los mangos de una palanca que sube con los hombros.
    static func encogimientosMaquina(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.encogidos = arriba ? 0.06 : 0
        m.dePie(x: -0.015, inclinacion: 0, pies: 0.13)
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.02, h.y - 0.60, 0.27], polo: [-0.4, 0, 1]))
        var equipo: [Equipo] = Maquinas.columna(x: -0.62, alto: 1.5)
        for lado in [Lado.derecho, .izquierdo] {
            let p = m.palma(lado)
            let pivote = V3(-0.58, 0.40, lado.signo * 0.34)
            equipo += Maquinas.palanca(pivote: pivote, mano: p, mango: [1, 0, 0])
        }
        equipo.append(.caja(tam: [0.06, 0.06, 0.74], centro: [-0.58, 0.40, 0]))
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Encogimientos con barra hexagonal: de pie dentro del marco, los mangos a los lados.
    static func encogimientosHex(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.encogidos = arriba ? 0.06 : 0
        m.dePie(x: -0.04, inclinacion: -1, pies: 0.13)
        let h = m.punto(en: .hombroD)
        let centro = V3(h.x, h.y - 0.63, 0)
        m.brazos(.objetivo(centro + [0, 0, 0.255], polo: [-0.5, 0, 1]))
        return Fase(maniqui: m, equipo: [.barraHex(centro: centro)])
    }

    // MARK: - Brazos

    /// Curl martillo cruzado: la mancuerna derecha sube cruzando frente al pecho hacia el hombro contrario; la otra
    /// espera abajo.
    static func curlMartilloCruzado(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie()
        m.brazo(.izquierdo, .angulos(flexion: 2, abduccion: 7, rotacion: 0, doblez: 8))
        if arriba {
            m.brazo(.derecho, .objetivo(m.punto(en: .torax, [0.26, 0.12, -0.08]), polo: [-0.2, -1, 0.5]))
        } else {
            m.brazo(.derecho, .angulos(flexion: 2, abduccion: 7, rotacion: 0, doblez: 8))
        }
        let ejeD = m.direccion(en: .munecaD, [1, 0, 0])
        return Fase(maniqui: m, equipo: [.mancuerna(centro: m.palma(.derecho), eje: ejeD),
                                         .mancuerna(centro: m.palma(.izquierdo), eje: espejo(m.pulgar(.derecho)))])
    }

    /// Curl martillo inclinado: el curl inclinado con las palmas viéndose.
    static func curlMartilloInclinado(arriba: Bool) -> Fase {
        var f = curlInclinado(arriba: arriba)
        let m = f.maniqui
        f.equipo = [f.equipo[0], .mancuerna(centro: m.palma(.derecho), eje: m.pulgar(.derecho)),
                    .mancuerna(centro: m.palma(.izquierdo), eje: espejo(m.pulgar(.derecho)))]
        return f
    }

    /// Curl predicador en polea: los brazos en el cojín y la barra corta que llega de la polea baja de enfrente.
    static func curlPredicadorPolea(arriba: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.04, 0.56, 0)
        m.sentado(asiento: asiento, respaldo: -12, cuello: arriba ? -6 : -14, pies: [0.40, Proporciones.tobillo, 0.17])
        let h = m.punto(en: .hombroD)
        let brazo = simd_normalize(V3(0.72, -0.70, -0.08))
        let codo = h + brazo * Proporciones.brazo
        let antebrazo: V3 = arriba ? simd_normalize([-0.05, 1, -0.02]) : simd_normalize([0.80, -0.55, 0])
        m.brazos(.objetivo(codo + antebrazo * (Proporciones.antebrazo + Proporciones.palma), polo: codo - h))
        var equipo: [Equipo] = Maquinas.asiento(asiento, respaldo: nil)
        equipo += cojinPredicador(hombro: h, brazo: brazo)
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let centro = (manos[0] + manos[1]) / 2
        equipo += Maquinas.polea([1.05, 0.22, 0], enganche: centro, agarre: .barra(largo: 0.42), manos: manos, haciaX: -1)
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Curl en polea alta: de pie entre dos poleas altas, los brazos abiertos a la altura de los hombros; las manos
    /// llegan a las orejas sin bajar los codos.
    static func curlPoleaAlta(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: 0, pies: 0.16)
        let h = m.punto(en: .hombroD)
        let codo = h + [0.02, 0.02, Proporciones.brazo]
        let mano: V3 = arriba ? codo + [0.04, 0.24, -0.22] : codo + [0.02, 0.01, Proporciones.antebrazo + Proporciones.palma]
        m.brazos(.objetivo(mano, polo: [0, -0.4, 1]))
        var equipo: [Equipo] = []
        for lado in [Lado.derecho, .izquierdo] {
            let p = m.palma(lado)
            let rueda = V3(0.02, 1.62, lado.signo * 1.10)
            equipo += [.torre(polea: rueda, haciaX: 1), .cable(desde: rueda, hasta: p + simd_normalize(rueda - p) * 0.09),
                       .agarre(.estribo(eje: [0, 1, 0]), manos: [p])]
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Curl en polea a un brazo: frente a la polea baja con el estribo en la mano derecha; la izquierda descansa.
    static func curlPoleaUnBrazo(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: arriba ? -3 : 0, pies: 0.15)
        m.brazo(.derecho, arriba ? .angulos(flexion: 14, abduccion: 4, rotacion: 0, doblez: 128)
                                : .angulos(flexion: 8, abduccion: 4, rotacion: 0, doblez: 14))
        m.brazo(.izquierdo, .angulos(flexion: 2, abduccion: 8, rotacion: 0, doblez: 12))
        let p = m.palma(.derecho)
        let rueda = V3(0.62, 0.16, p.z)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: p + simd_normalize(rueda - p) * 0.09,
                                                       agarre: .estribo(eje: [0, 0, 1]), manos: [p], haciaX: -1))
    }

    /// Curl arrastrado: la barra sube pegada al cuerpo mientras los codos se van hacia atrás.
    static func curlArrastrado(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie()
        let h = m.punto(en: .hombroD)
        let b: V3 = arriba ? m.punto(en: .torax, [0.17, -0.02, 0]) : [h.x + 0.08, h.y - 0.60, 0]
        m.brazos(.objetivo(b + [0, 0, 0.22], polo: arriba ? [-1, 0.1, 0.4] : [-0.4, 0, 1]))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [.barra(centro: c, largo: 1.25, radioDisco: 0.15)])
    }

    /// Rodillo de muñeca: los brazos al frente a la altura de los hombros; las muñecas giran el rodillo y la cuerda
    /// sube el disco.
    static func rodilloMuneca(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, pies: 0.15)
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.56, h.y - 0.06, 0.13], polo: [0, -1, 0.3]), muneca: arriba ? 40 : -30)
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let c = (d + i) / 2
        let disco = V3(c.x, arriba ? 0.80 : 0.20, 0)
        return Fase(maniqui: m, equipo: [
            .tubo(de: d + [0, 0, 0.07], a: i - [0, 0, 0.07], radio: 0.022),
            .banda(puntos: [c + [0, -0.02, 0], disco + [0, 0.12, 0]], radio: 0.005),
            .disco(centro: disco, eje: [1, 0, 0], radio: 0.12),
        ])
    }

    /// Pinza con discos: de pie, cada mano aprieta un par de discos lisos por la orilla, con los brazos rectos (por
    /// tiempo: las dos fases son iguales).
    static func pinzaDiscos() -> Fase {
        var m = Maniqui()
        m.dePie()
        m.brazos(.angulos(flexion: 2, abduccion: 9, rotacion: 0, doblez: 6))
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        return Fase(maniqui: m, equipo: [
            .disco(centro: d - [0, 0.11, 0], eje: [0, 0, 1], radio: 0.13),
            .disco(centro: i - [0, 0.11, 0], eje: [0, 0, 1], radio: 0.13),
        ])
    }

    /// Curl de muñeca por detrás: de pie con la barra detrás de los muslos y los brazos rectos; solo las muñecas
    /// suben la barra.
    static func curlMunecaTrasEspalda(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: 0, pies: 0.14)
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x - 0.16, h.y - 0.58, 0.22], polo: [0.4, 0, 1]), muneca: arriba ? 55 : -25)
        m.girarPalma(.derecho, 180); m.girarPalma(.izquierdo, 180)
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [.barra(centro: c, largo: 1.25, radioDisco: 0.13)], giro: 150)
    }

    /// Extensión de tríceps a una mano: de pie, la mancuerna en la mano derecha baja detrás de la cabeza y sube hasta
    /// estirar el brazo.
    static func extensionUnaMano(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 0, lumbar: -2, cuello: arriba ? 2 : -4, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x - 0.02, h.y + 0.565, 0.13] : m.punto(en: .cabeza, [-0.15, -0.04, 0.06])
        m.brazo(.derecho, .objetivo(mano, polo: arriba ? [0.2, -0.2, 1] : [0.5, 1, 0.4]))
        m.brazo(.izquierdo, .angulos(flexion: 2, abduccion: 8, rotacion: 0, doblez: 12))
        return Fase(maniqui: m, equipo: [.mancuerna(centro: m.palma(.derecho), eje: m.direccion(en: .munecaD, [0, 0, 1]))])
    }

    /// Extensión de tríceps con barra sobre la cabeza: de pie, la barra con agarre cerrado baja detrás de la cabeza.
    static func extensionBarraArriba(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 0, lumbar: -2, cuello: arriba ? 2 : -4, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let c: V3 = arriba ? [h.x - 0.02, h.y + 0.56, 0] : m.punto(en: .cabeza, [-0.16, -0.02, 0])
        m.brazos(.objetivo(c + [0, 0, 0.13], polo: arriba ? [0.2, -0.2, 1] : [0.5, 1, 0.5]))
        let b = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [.barra(centro: b, largo: 1.25, radioDisco: 0.12)])
    }

    /// Press francés en polea: acostado en el banco con la cabeza hacia la polea baja; la barra corta baja a la frente
    /// con los codos fijos.
    static func pressFrancesPolea(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.acostado(sobre: 0.44, x: 0.30, pies: [0.86, Proporciones.tobillo, 0.25])
        let h = m.punto(en: .hombroD)
        let barra: V3 = abajo ? m.punto(en: .cabeza, [0.17, 0.10, 0]) : [h.x - 0.10, h.y + 0.56, 0]
        m.brazos(.objetivo(barra + [0, 0, 0.13], polo: abajo ? [0.5, 1, 0.1] : [0.4, 0.3, 0.2]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let centro = (manos[0] + manos[1]) / 2
        var equipo: [Equipo] = [.banco(desde: -0.74, hasta: 0.46)]
        equipo += Maquinas.polea([-1.10, 0.25, 0], enganche: centro, agarre: .barra(largo: 0.40), manos: manos, haciaX: 1)
        return Fase(maniqui: m, equipo: equipo, giro: 180)
    }

    /// Press JM: acostado, la barra con agarre cerrado baja hacia la barbilla con los codos al frente (entre el press
    /// cerrado y el press francés) y sube hasta estirar.
    static func pressJM(abajo: Bool) -> Fase {
        var m = Maniqui()
        var equipo = sobreBanco(&m, angulo: 0)
        let h = m.punto(en: .hombroD)
        let barra: V3 = abajo ? m.punto(en: .torax, [0.30, 0.30, 0]) : [h.x + 0.04, h.y + 0.565, 0]
        m.brazos(.objetivo(barra + [0, 0, 0.22], polo: abajo ? [0.6, 1, 0.25] : [0.9, -0.5, 0.35]))
        equipo.append(.barra(centro: barra))
        return Fase(maniqui: m, equipo: equipo, giro: 180)
    }

}
