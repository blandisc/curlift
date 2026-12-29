import simd

/// La biblioteca ampliada (`LibraryCatalog.more` en la app), dibujada por tandas hasta tenerla completa. Tanda 1: los más
/// comunes en un gimnasio, empezando por los que reutilizan una postura que ya existe con otro equipo o agarre. Tanda 2:
/// `EjerciciosAmpliados2.swift`. Tandas 3, 4 y 5: core y cardio, brazos, hombro, pecho y espalda, y pierna y glúteo
/// (`EjerciciosAmpliados3.swift` a `EjerciciosAmpliados5.swift`). Cada uno lleva el grupo de su hoja de revisión.
extension Ejercicios {
    static var ampliados: [Ejercicio] { tanda1 + tanda2 + tanda3 + tanda4 + tanda5 + tanda6 + tanda7 + tanda8 + tanda9 + tanda10 + tanda11 + tanda12 + tanda13 + tanda14 + tanda15 + tanda16 + tanda17 }

    static let tanda1: [Ejercicio] = [
        // Pecho
        Ejercicio(id: "smith-bench-press", nombre: "Press banca en Smith", grupo: .pecho,
                  inicio: pressBarra(angulo: 0, abajo: false, smith: true), final: pressBarra(angulo: 0, abajo: true, smith: true)),
        Ejercicio(id: "pec-deck", nombre: "Peck deck", grupo: .pecho,
                  inicio: pecDeck(juntas: false), final: pecDeck(juntas: true)),
        Ejercicio(id: "incline-push-up", nombre: "Lagartijas inclinadas", grupo: .pecho,
                  inicio: lagartijaInclinada(abajo: false), final: lagartijaInclinada(abajo: true)),
        Ejercicio(id: "knee-push-up", nombre: "Lagartijas con rodillas", grupo: .pecho,
                  inicio: lagartijaRodillas(abajo: false), final: lagartijaRodillas(abajo: true)),

        // Hombro
        Ejercicio(id: "standing-db-shoulder-press", nombre: "Press de hombro de pie con mancuernas", grupo: .hombro,
                  inicio: pressHombroDePie(arriba: false), final: pressHombroDePie(arriba: true)),
        Ejercicio(id: "seated-overhead-press", nombre: "Press militar sentado", grupo: .hombro,
                  inicio: pressMilitarSentado(arriba: false), final: pressMilitarSentado(arriba: true)),
        Ejercicio(id: "arnold-press", nombre: "Press Arnold", grupo: .hombro,
                  inicio: pressArnold(arriba: false), final: pressArnold(arriba: true)),
        Ejercicio(id: "front-raise", nombre: "Elevaciones frontales", grupo: .hombro,
                  inicio: elevacionFrontal(arriba: false), final: elevacionFrontal(arriba: true)),
        Ejercicio(id: "upright-row", nombre: "Remo al mentón", grupo: .hombro,
                  inicio: remoMenton(arriba: false), final: remoMenton(arriba: true)),

        // Brazos
        Ejercicio(id: "db-curl", nombre: "Curl con mancuernas", grupo: .brazos,
                  inicio: curlMancuernas(arriba: false), final: curlMancuernas(arriba: true)),
        Ejercicio(id: "alternating-db-curl", nombre: "Curl alterno con mancuernas", grupo: .brazos,
                  inicio: curlAlterno(arriba: false), final: curlAlterno(arriba: true)),
        Ejercicio(id: "ez-bar-curl", nombre: "Curl con barra Z", grupo: .brazos,
                  inicio: curlBarraZ(arriba: false), final: curlBarraZ(arriba: true)),
        Ejercicio(id: "preacher-curl", nombre: "Curl predicador", grupo: .brazos,
                  inicio: curlPredicador(arriba: false), final: curlPredicador(arriba: true)),
        Ejercicio(id: "cable-curl", nombre: "Curl en polea", grupo: .brazos,
                  inicio: curlPolea(arriba: false), final: curlPolea(arriba: true)),
        Ejercicio(id: "rope-pushdown", nombre: "Tríceps en polea con cuerda", grupo: .brazos,
                  inicio: tricepsCuerda(abajo: false), final: tricepsCuerda(abajo: true)),
        Ejercicio(id: "db-skull-crusher", nombre: "Press francés con mancuernas", grupo: .brazos,
                  inicio: pressFrancesMancuernas(abajo: false), final: pressFrancesMancuernas(abajo: true)),
        Ejercicio(id: "close-grip-bench-press", nombre: "Press banca cerrado", grupo: .brazos,
                  inicio: pressBarra(angulo: 0, abajo: false, agarre: 0.23), final: pressBarra(angulo: 0, abajo: true, agarre: 0.23)),

        // Espalda
        Ejercicio(id: "chin-up", nombre: "Dominadas supinas", grupo: .espalda,
                  inicio: dominadasAgarre(arriba: false, manos: 0.22), final: dominadasAgarre(arriba: true, manos: 0.22)),
        Ejercicio(id: "wide-grip-pull-up", nombre: "Dominadas abiertas", grupo: .espalda,
                  inicio: dominadasAgarre(arriba: false, manos: 0.56), final: dominadasAgarre(arriba: true, manos: 0.56)),
        Ejercicio(id: "close-grip-lat-pulldown", nombre: "Jalón con agarre cerrado", grupo: .espalda,
                  inicio: jalonCerrado(abajo: false), final: jalonCerrado(abajo: true)),
        Ejercicio(id: "seated-cable-row", nombre: "Remo en polea baja", grupo: .espalda,
                  inicio: remoPoleaBaja(jalado: false), final: remoPoleaBaja(jalado: true)),
        Ejercicio(id: "bent-over-db-row", nombre: "Remo inclinado con mancuernas", grupo: .espalda,
                  inicio: remoMancuernas(arriba: false), final: remoMancuernas(arriba: true)),
        Ejercicio(id: "pendlay-row", nombre: "Remo Pendlay", grupo: .espalda,
                  inicio: remoPendlay(arriba: false), final: remoPendlay(arriba: true)),
        Ejercicio(id: "t-bar-row", nombre: "Remo en T", grupo: .espalda,
                  inicio: remoT(arriba: false), final: remoT(arriba: true)),

        // Pierna y glúteo
        Ejercicio(id: "front-squat", nombre: "Sentadilla frontal", grupo: .pierna, foco: focoPierna,
                  inicio: sentadillaFrontal(abajo: false), final: sentadillaFrontal(abajo: true)),
        Ejercicio(id: "smith-squat", nombre: "Sentadilla en Smith", grupo: .pierna, foco: focoPierna,
                  inicio: sentadillaSmith(abajo: false), final: sentadillaSmith(abajo: true)),
        Ejercicio(id: "db-squat", nombre: "Sentadilla con mancuernas", grupo: .pierna, foco: focoPierna,
                  inicio: sentadillaMancuernas(abajo: false), final: sentadillaMancuernas(abajo: true)),
        Ejercicio(id: "sumo-deadlift", nombre: "Peso muerto sumo", grupo: .pierna, foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: pesoMuertoSumo(arriba: false), final: pesoMuertoSumo(arriba: true)),
        Ejercicio(id: "db-romanian-deadlift", nombre: "Peso muerto rumano con mancuernas", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: rumanoMancuernas(abajo: false), final: rumanoMancuernas(abajo: true)),
        Ejercicio(id: "good-morning", nombre: "Buenos días", grupo: .pierna, foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: buenosDias(abajo: false), final: buenosDias(abajo: true)),
        Ejercicio(id: "walking-lunge", nombre: "Zancadas caminando", grupo: .pierna, foco: focoPierna,
                  inicio: zancadaCaminando(abajo: false), final: zancadaCaminando(abajo: true)),
        Ejercicio(id: "leg-extension", nombre: "Extensión de pierna", grupo: .pierna, foco: [.piernas],
                  inicio: extensionPierna(extendida: false), final: extensionPierna(extendida: true)),
        Ejercicio(id: "glute-bridge", nombre: "Puente de glúteo", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: puenteGluteo(arriba: false), final: puenteGluteo(arriba: true)),
        Ejercicio(id: "kettlebell-swing", nombre: "Swing con pesa rusa", grupo: .pierna, foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: swing(arriba: false), final: swing(arriba: true)),

        // Core
        Ejercicio(id: "hanging-knee-raise", nombre: "Elevación de rodillas colgado", grupo: .core,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: elevacionRodillas(arriba: false), final: elevacionRodillas(arriba: true)),
    ]

    // MARK: - Pecho

    /// Peck deck: sentado, los brazos abiertos a la altura del pecho con los codos apenas doblados; las palancas
    /// cuelgan de dos ejes arriba de los hombros.
    static func pecDeck(juntas: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.46, 0)
        m.sentado(asiento: asiento, respaldo: 6, cuello: 2)
        let h = m.punto(en: .hombroD)
        let mano: V3 = juntas ? [h.x + 0.44, h.y - 0.04, 0.07] : [h.x + 0.06, h.y - 0.04, 0.62]
        m.brazos(.objetivo(mano, polo: juntas ? [-0.3, -1, 0.5] : [-0.6, -1, 0.1]))
        var equipo = Maquinas.asiento(asiento, respaldo: 6, alto: 0.80)
        equipo += Maquinas.columna(x: -0.42, alto: 1.95)
        let eje = V3(-0.30, h.y + 0.42, 0.14)
        equipo.append(.caja(tam: [0.24, 0.07, 0.44], centro: [-0.36, eje.y + 0.02, 0]))
        for lado in [Lado.derecho, .izquierdo] {
            let p = m.palma(lado)
            let s = lado.signo
            let pivote = V3(eje.x, eje.y, s * eje.z)
            let codo = V3(p.x, eje.y, p.z) // la palanca sale horizontal y baja derecho al mango
            equipo += [
                .tubo(de: pivote, a: codo, radio: 0.022),
                .tubo(de: codo, a: p + [0, 0.08, 0], radio: 0.022),
                .tubo(de: p - [0, 0.08, 0], a: p + [0, 0.08, 0], radio: 0.018),
                .tubo(de: pivote - [0, 0.05, 0], a: pivote + [0, 0.05, 0], radio: 0.035),
            ]
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Lagartijas con las manos en un cajón: el cuerpo recto, en diagonal.
    static func lagartijaInclinada(abajo: Bool) -> Fase {
        var m = Maniqui()
        let alto: Float = 0.46
        let manosX: Float = 0.34
        m.plancha(hombros: alto + (abajo ? 0.20 : 0.56), manosX: manosX, pies: 0.10, cuello: -4)
        if abajo {
            m.brazos(.objetivo([manosX, alto + 0.035, 0.24], polo: [-1, 0.9, 0.55]), muneca: Maniqui.munecaEnElPiso)
        } else {
            m.brazos(.objetivo([manosX, alto + 0.035, 0.22], polo: [-1, 0, 0.6]), muneca: Maniqui.munecaEnElPiso)
        }
        return Fase(maniqui: m, equipo: [.caja(tam: [0.30, alto, 0.62], centro: [manosX + 0.06, alto / 2, 0], chaflan: 0.02)])
    }

    /// Lagartijas con las rodillas en el piso: recto de las rodillas a la cabeza, las espinillas atrás.
    static func lagartijaRodillas(abajo: Bool) -> Fase {
        var m = Maniqui()
        let manosX: Float = 0.30
        let hombros: Float = abajo ? 0.24 : 0.58
        let largo: Float = 0.96   // de la rodilla al hombro con el cuerpo recto
        let rodillaY: Float = 0.055
        let ang = asin((hombros - rodillaY) / largo)
        let dir = V3(cos(ang), sin(ang), 0)
        let rodilla = V3(manosX + 0.02, hombros, 0) - dir * largo
        let cadera = rodilla + dir * 0.45
        m.tronco(cadera: [cadera.x, cadera.y, 0], inclinacion: 90 - ang * 180 / .pi, cuello: -8)
        // Espinillas hacia atrás, apenas despegadas del piso.
        let tobillo = rodilla + simd_normalize(V3(-1, 0.30, 0)) * Proporciones.pierna
        m.piernas(.objetivo([tobillo.x, tobillo.y, 0.10], polo: [0.3, -1, 0.05]), pie: .angulo(10))
        if abajo {
            m.brazos(.objetivo([manosX, 0.035, 0.24], polo: [-1, 0.9, 0.55]), muneca: Maniqui.munecaEnElPiso)
        } else {
            m.brazos(.objetivo([manosX, 0.035, 0.22], polo: [-1, 0, 0.6]), muneca: Maniqui.munecaEnElPiso)
        }
        return Fase(maniqui: m, equipo: [])
    }

    // MARK: - Hombro

    static func pressHombroDePie(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 0, lumbar: -2, cuello: 2, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x + 0.03, h.y + 0.58, 0.12] : [h.x + 0.06, h.y + 0.10, 0.36]
        m.brazos(.objetivo(mano, polo: arriba ? [0, -0.2, 1] : [-0.1, -1, 0.5]))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [0, 0, 1]))
    }

    /// Press militar sentado con barra, en el banco casi vertical: la barra baja al frente de las clavículas.
    static func pressMilitarSentado(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.sentado(asiento: [0.06, 0.45, 0], respaldo: 10, cuello: arriba ? 4 : -2, pies: [0.55, Proporciones.tobillo, 0.22])
        let h = m.punto(en: .hombroD)
        let barra: V3 = arriba ? [h.x + 0.03, h.y + 0.585, 0] : m.punto(en: .torax, [0.17, 0.262, 0])
        m.brazos(.objetivo(barra + [0, 0, 0.265], polo: arriba ? [0.25, 0, 1] : [1, -1.1, 0.4]))
        return Fase(maniqui: m, equipo: [.bancoInclinado(bisagra: [0.0, 0.45, 0], angulo: 80, largoRespaldo: 0.78),
                                         .barra(centro: barra)])
    }

    /// Press Arnold: abajo las mancuernas frente a la cara con las palmas hacia uno y los codos al frente; arriba,
    /// como el press de hombro.
    static func pressArnold(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.sentado(asiento: [0.06, 0.45, 0], respaldo: 10, cuello: 4, pies: [0.55, Proporciones.tobillo, 0.22])
        let h = m.punto(en: .hombroD)
        if arriba {
            m.brazos(.objetivo([h.x + 0.04, h.y + 0.58, 0.12], polo: [0, -0.2, 1]))
        } else {
            m.brazos(.objetivo([h.x + 0.19, h.y + 0.12, 0.12], polo: [1, -1, 0.15]))
        }
        let eje: V3 = arriba ? [0, 0, 1] : [1, 0, 0.15]
        return Fase(maniqui: m, equipo: [.bancoInclinado(bisagra: [0.0, 0.45, 0], angulo: 80, largoRespaldo: 0.78)]
                    + m.mancuernas(eje: eje))
    }

    /// Elevación frontal con agarre neutro: el mango va de adelante hacia atrás abajo y queda vertical arriba (revisión
    /// ficha por ficha: con el mango de lado a lado, en 3/4 se leía alineado con el brazo).
    static func elevacionFrontal(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 2, cuello: -2, pies: 0.15)
        if arriba {
            m.brazos(.angulos(flexion: 86, abduccion: 8, rotacion: 0, doblez: 8))
        } else {
            m.brazos(.angulos(flexion: 8, abduccion: 6, rotacion: 0, doblez: 8))
        }
        return Fase(maniqui: m, equipo: m.mancuernas(eje: arriba ? [0, 1, 0] : [1, 0, 0]))
    }

    /// Remo al mentón: la barra sube pegada al cuerpo hasta el pecho alto, los codos por encima de las manos.
    static func remoMenton(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 0, cuello: arriba ? 2 : 0, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let barra: V3 = arriba ? [h.x + 0.14, h.y - 0.06, 0] : [h.x + 0.09, h.y - 0.56, 0]
        m.brazos(.objetivo(barra + [0, 0, 0.13], polo: arriba ? [-0.4, 1, 1] : [-0.3, 0, 1]))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [.barra(centro: c, largo: 1.25, radioDisco: 0.15)])
    }

    // MARK: - Brazos

    /// Curl con mancuernas: las palmas al frente, el mango atravesado.
    static func curlMancuernas(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie()
        if arriba {
            m.brazos(.angulos(flexion: 14, abduccion: 8, rotacion: 0, doblez: 128))
        } else {
            m.brazos(.angulos(flexion: 2, abduccion: 9, rotacion: 0, doblez: 8))
        }
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [0, 0, 1]))
    }

    /// Curl alterno: un brazo sube mientras el otro espera abajo.
    static func curlAlterno(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie()
        m.brazo(.izquierdo, .angulos(flexion: 2, abduccion: 9, rotacion: 0, doblez: 8))
        m.brazo(.derecho, arriba ? .angulos(flexion: 14, abduccion: 8, rotacion: 0, doblez: 128)
                                 : .angulos(flexion: 2, abduccion: 9, rotacion: 0, doblez: 8))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [0, 0, 1]))
    }

    /// La barra Z entre las dos palmas, con las curvas hacia afuera de las manos.
    static func barraZ(_ m: Maniqui) -> Equipo {
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let c = (d + i) / 2
        let onda = m.direccion(en: .munecaD, [-1, 0, 0])
        return .barraZ(centro: c, eje: simd_normalize(d - i), onda: onda)
    }

    static func curlBarraZ(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: arriba ? -3 : 0)
        if arriba {
            m.brazos(.angulos(flexion: 16, abduccion: 1, rotacion: 0, doblez: 132))
        } else {
            m.brazos(.angulos(flexion: 6, abduccion: 1, rotacion: 0, doblez: 14))
        }
        return Fase(maniqui: m, equipo: [barraZ(m)])
    }

    /// Curl predicador: sentado, los brazos sobre el cojín inclinado; abajo los codos casi estirados.
    static func curlPredicador(arriba: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.04, 0.56, 0)
        m.sentado(asiento: asiento, respaldo: -12, cuello: arriba ? -6 : -14, pies: [0.40, Proporciones.tobillo, 0.17])
        let h = m.punto(en: .hombroD)
        // El brazo baja hacia adelante a ~45° sobre el cojín.
        let brazo = simd_normalize(V3(0.72, -0.70, -0.08))
        let codo = h + brazo * Proporciones.brazo
        let antebrazo: V3 = arriba ? simd_normalize([-0.05, 1, -0.02]) : simd_normalize([0.80, -0.55, 0])
        let mano = codo + antebrazo * (Proporciones.antebrazo + Proporciones.palma)
        m.brazos(.objetivo(mano, polo: codo - h))
        // El cojín bajo los brazos: su cara de arriba sigue el brazo.
        let normal = simd_normalize(V3(0.70, 0.72, 0))
        let centro = V3(h.x, h.y, 0) + brazo * 0.16 * V3(1, 1, 0) - normal * 0.075
        var equipo: [Equipo] = Maquinas.asiento(asiento, respaldo: nil)
        equipo += [
            .caja(tam: [0.07, 0.28, 0.46], centro: centro, giro: 44, chaflan: 0.03),
            .tubo(de: centro - normal * 0.05 + [0, -0.12, 0], a: [centro.x - 0.02, 0.05, 0], radio: 0.03),
            .caja(tam: [0.40, 0.04, 0.40], centro: [centro.x, 0.02, 0]),
        ]
        equipo.append(barraZ(m))
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Curl en polea baja con la barra recta.
    static func curlPolea(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: arriba ? -3 : 0, pies: 0.15)
        if arriba {
            m.brazos(.angulos(flexion: 14, abduccion: 4, rotacion: 0, doblez: 128))
        } else {
            m.brazos(.angulos(flexion: 8, abduccion: 4, rotacion: 0, doblez: 14))
        }
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let centro = (manos[0] + manos[1]) / 2
        let rueda = V3(0.62, 0.16, 0)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: centro, agarre: .barra(largo: 0.46), manos: manos, haciaX: -1))
    }

    /// Tríceps en polea alta con cuerda: abajo las manos se separan a los lados de los muslos.
    static func tricepsCuerda(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: 10, cuello: -6, pies: 0.15, rodillas: 0.03)
        let codo = m.punto(en: .hombroD) + [0.03, -Proporciones.brazo, 0.01]
        let mano: V3 = abajo ? codo + [0.12, -0.31, -0.01] : codo + [0.28, 0.12, -0.10]
        m.brazos(.objetivo(mano, polo: [-1, 0.1, 0.25]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let rueda = V3(0.80, 2.05, -0.05)
        let medio = (manos[0] + manos[1]) / 2
        let nudo = medio + simd_normalize(rueda - medio) * (abajo ? 0.20 : 0.13)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: nudo, agarre: .cuerda(nudo: nudo), manos: manos, haciaX: -1))
    }

    /// Press francés con mancuernas, agarre neutro: abajo las mancuernas a los lados de la cabeza.
    static func pressFrancesMancuernas(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.acostado(sobre: 0.44, x: 0.30, pies: [0.86, Proporciones.tobillo, 0.25])
        let h = m.punto(en: .hombroD)
        let mano: V3
        let polo: V3
        if abajo {
            mano = m.punto(en: .cabeza, [0.13, 0.05, 0.13])
            polo = [0.5, 1, 0.1]
        } else {
            mano = [h.x - 0.07, h.y + 0.57, 0.13]
            polo = [0.4, 0.3, 0.2]
        }
        m.brazos(.objetivo(mano, polo: polo))
        return Fase(maniqui: m, equipo: [.banco(desde: -0.74, hasta: 0.46)] + m.mancuernas(eje: [1, 0, 0]))
    }

    // MARK: - Espalda

    /// Dominadas con otro ancho de agarre (supinas cerradas o abiertas).
    static func dominadasAgarre(arriba: Bool, manos: Float) -> Fase {
        var m = Maniqui()
        let h = alturaBarraDominadas
        let abierto = manos > 0.45
        if arriba {
            m.tronco(cadera: [-0.12, abierto ? 1.70 : 1.75, 0], inclinacion: -12, lumbar: -6, cuello: -14)
            m.brazos(.objetivo([0, h, manos], polo: abierto ? [0.25, -1, 1] : [0.9, -1, 0.35]))
            m.piernas(.angulos(flexion: 18, abduccion: 3, doblez: 38), pie: .angulo(28))
        } else {
            m.colgado(barra: h, manos: manos)
            // Con las manos más abiertas el brazo baja menos: la cadera sube lo que no alcanza.
            let dz = manos - Proporciones.anchoHombro, dz0: Float = 0.40 - Proporciones.anchoHombro
            let sube = (0.585 * 0.585 - dz0 * dz0).squareRoot() - (0.585 * 0.585 - dz * dz).squareRoot()
            m.raiz.y += sube
            m.brazos(.objetivo([0, h, manos], polo: [0.25, 0, 1]))
        }
        return Fase(maniqui: m, equipo: [.barraDominadas(altura: h)], piso: false)
    }

    /// Jalón con el agarre cerrado (triángulo): las manos juntas bajan al pecho alto.
    static func jalonCerrado(abajo: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.48, 0)
        m.sentado(asiento: asiento, respaldo: abajo ? 16 : 4, cuello: abajo ? -6 : -14,
                  pies: [0.40, Proporciones.tobillo, 0.17], polo: [1, 0.6, 0.3])
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.20, h.y - 0.10, 0.08] : [h.x + 0.12, h.y + 0.555, 0.08]
        m.brazos(.objetivo(mano, polo: abajo ? [-0.5, -1, 0.35] : [0.2, -0.2, 1]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let centro = (manos[0] + manos[1]) / 2
        let rueda = V3(0.16, 2.30, 0)
        let gancho: V3 = centro + [0, 0.12, 0]
        var equipo: [Equipo] = Maquinas.asiento(asiento, respaldo: nil)
        equipo += [
            .rodillo(centro: [0.30, 0.71, 0], largo: 0.42, radio: 0.05),
            .tubo(de: [0.30, 0.71, 0], a: [0.62, 0.71, 0], radio: 0.022),
            .caja(tam: [0.10, 2.35, 0.14], centro: [0.66, 1.175, 0], chaflan: 0.015),
            .caja(tam: [0.6, 0.04, 0.45], centro: [0.55, 0.02, 0]),
            .tubo(de: [0.66, 2.30, 0], a: rueda, radio: 0.03),
            .cable(desde: rueda, hasta: gancho),
            .agarre(.estribo(eje: [1, 0, 0]), manos: manos),
            .tubo(de: manos[0], a: gancho, radio: 0.009),
            .tubo(de: manos[1], a: gancho, radio: 0.009),
        ]
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Remo en polea baja: sentado con los pies en la plataforma; el mango llega al abdomen con el pecho alto.
    static func remoPoleaBaja(jalado: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.12, 0.40, 0)
        m.sentado(asiento: asiento, respaldo: jalado ? 6 : -16, cuello: jalado ? 4 : -8,
                  pies: [0.50, 0.30, 0.13], polo: [1, 0.7, 0.2], pie: .angulo(-12))
        let h = m.punto(en: .hombroD)
        let mano: V3 = jalado ? m.punto(en: .torax, [0.17, 0.0, 0.10]) : [h.x + 0.56, h.y - 0.17, 0.07]
        m.brazos(.objetivo(mano, polo: jalado ? [-1, 0.05, 0.35] : [-0.3, -1, 0.4]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let centro = (manos[0] + manos[1]) / 2
        let rueda = V3(0.86, 0.40, 0)
        var equipo: [Equipo] = [
            .caja(tam: [0.80, 0.06, 0.32], centro: [-0.20, asiento.y - 0.03, 0], chaflan: 0.025),
            .caja(tam: [0.05, asiento.y - 0.06, 0.05], centro: [-0.50, (asiento.y - 0.06) / 2, 0]),
            .caja(tam: [0.05, asiento.y - 0.06, 0.05], centro: [0.12, (asiento.y - 0.06) / 2, 0]),
            .caja(tam: [1.45, 0.04, 0.40], centro: [0.08, 0.02, 0]),
            .caja(tam: [0.05, 0.34, 0.48], centro: [0.62, 0.24, 0], giro: 18, chaflan: 0.015),
        ]
        equipo += Maquinas.polea(rueda, enganche: centro + simd_normalize(rueda - centro) * 0.08,
                                 agarre: .estribo(eje: [0, 1, 0]), manos: manos, haciaX: -1)
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Remo inclinado con mancuernas: la bisagra del remo con barra y una mancuerna en cada mano, agarre neutro.
    static func remoMancuernas(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.bisagra(inclinacion: 58, rodillas: 0.25, pies: 0.15, cuello: -18, cadera: [-0.21, 0.875, 0])
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? m.punto(en: .torax, [0.10, -0.02, 0.24]) : [h.x + 0.04, h.y - 0.575, 0.21]
        m.brazos(.objetivo(mano, polo: arriba ? [-0.8, 1, 0.2] : [-0.4, 0.2, 1]))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [1, 0, 0]))
    }

    /// Remo Pendlay: el tronco casi paralelo al piso y la barra parte del piso en cada repetición.
    static func remoPendlay(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.bisagra(inclinacion: 76, rodillas: 0.5, pies: 0.15, cuello: -26, cadera: [-0.34, 0.70, 0])
        let barra: V3
        let polo: V3
        if arriba {
            barra = m.punto(en: .torax, [0.11, -0.02, 0])
            polo = [-0.7, 1, 0.35]
        } else {
            barra = [0.06, Equipo.radioDisco, 0]
            polo = [-0.4, 0.1, 1]
        }
        m.brazos(.objetivo(barra + [0, 0, 0.27], polo: polo))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Remo en T: la barra anclada en el piso detrás, pasa entre las piernas; el agarre bajo los discos.
    static func remoT(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.bisagra(inclinacion: 52, rodillas: 0.40, pies: 0.20, cuello: -16, cadera: [-0.24, 0.80, 0])
        let h = m.punto(en: .hombroD)
        let agarre: V3 = arriba ? m.punto(en: .torax, [0.16, -0.13, 0]) : [h.x + 0.04, h.y - 0.56, 0]
        m.brazos(.objetivo(agarre + [0, 0, 0.07], polo: arriba ? [-0.8, 0.6, 0.6] : [-0.3, 0.1, 1]))
        let pivote = V3(-1.30, 0.05, 0)
        let dir = simd_normalize(agarre + [0, 0.03, 0] - pivote)
        let punta = agarre + [0, 0.03, 0] + dir * 0.18
        return Fase(maniqui: m, equipo: [
            .caja(tam: [0.16, 0.08, 0.16], centro: [pivote.x, 0.04, 0]),
            .tubo(de: pivote, a: punta, radio: 0.016),
            .tubo(de: agarre + [0, 0.03, 0], a: agarre - [0, 0.01, 0], radio: 0.012),
            .tubo(de: agarre + [0, -0.01, 0.10], a: agarre + [0, -0.01, -0.10], radio: 0.016),
            .disco(centro: punta - dir * 0.05, eje: dir, radio: 0.13),
        ])
    }

    // MARK: - Pierna y glúteo

    /// Mueve toda la figura en X para que la carga quede sobre el medio del pie (x ≈ 0.06).
    static func sobreElPie(_ m: inout Maniqui, en punto: V3, sobre x: Float = 0.06) -> Float {
        let dx = x - punto.x
        m.raiz.x += dx
        return dx
    }

    /// Sentadilla frontal: la barra sobre las clavículas, los codos altos al frente y el tronco más derecho.
    static func sentadillaFrontal(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.24, 0.53, 0], inclinacion: 24, lumbar: 0, toracica: -2, cuello: -14)
        } else {
            m.tronco(cadera: [-0.03, 0.955, 0], inclinacion: 2, cuello: -2)
        }
        _ = sobreElPie(&m, en: m.punto(en: .torax, [0.16, 0.235, 0]), sobre: abajo ? 0.07 : 0.05)
        let barra = m.punto(en: .torax, [0.16, 0.235, 0])
        // Los codos al frente, casi horizontales; las manos abiertas junto a los hombros, bajo la barra.
        m.brazos(.objetivo(barra + m.direccion(en: .torax, [-0.02, -0.03, 0.25]), polo: m.direccion(en: .torax, [1, -0.35, 0.45])))
        m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.165], polo: [1, 0.05, 0.38]), pie: .plano(abierto: 20))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Sentadilla en Smith: los pies un poco adelante y la barra baja derecho por las guías.
    static func sentadillaSmith(abajo: Bool) -> Fase {
        var m = Maniqui()
        let guia: Float = -0.06
        if abajo {
            m.tronco(cadera: [-0.24, 0.56, 0], inclinacion: 30, lumbar: 0, toracica: -3, cuello: -18, cabeza: -4)
        } else {
            m.tronco(cadera: [-0.03, 0.955, 0], inclinacion: 2, cuello: -2)
        }
        _ = sobreElPie(&m, en: m.punto(en: .torax, [-0.085, 0.262, 0]), sobre: guia)
        let barra = m.punto(en: .torax, [-0.085, 0.262, 0])
        m.brazos(.objetivo(barra + m.direccion(en: .torax, [0, 0, 0.36]), polo: m.direccion(en: .torax, [-0.8, -1, 0.35])))
        m.piernas(.objetivo([0.06, Proporciones.tobillo, 0.165], polo: [1, 0.05, 0.38]), pie: .plano(abierto: 18))
        return Fase(maniqui: m, equipo: [.barra(centro: barra), .smith(x: guia)])
    }

    /// Sentadilla con una mancuerna en cada mano, los brazos colgando por fuera de las rodillas.
    static func sentadillaMancuernas(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.26, 0.55, 0], inclinacion: 34, lumbar: 0, toracica: -2, cuello: -18)
        } else {
            m.tronco(cadera: [-0.03, 0.955, 0], inclinacion: 2, cuello: -2)
        }
        m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.165], polo: [1, 0.05, 0.38]), pie: .plano(abierto: 18))
        let h = m.punto(en: .hombroD)
        let z: Float = abajo ? 0.33 : 0.25
        let baja = (0.58 * 0.58 - (z - h.z) * (z - h.z)).squareRoot()
        m.brazos(.objetivo([h.x + 0.02, h.y - baja, z], polo: [-1, 0, 0.4]))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [1, 0, 0]))
    }

    /// Peso muerto sumo: los pies muy abiertos con las puntas afuera, las manos por dentro de las rodillas y el tronco
    /// más derecho que en el convencional.
    static func pesoMuertoSumo(arriba: Bool) -> Fase {
        var m = Maniqui()
        let pies: Float = 0.38
        let barra: V3
        if arriba {
            m.tronco(cadera: [-0.03, 0.93, 0], inclinacion: -2)
            let h = m.punto(en: .hombroD)
            barra = [h.x + 0.07, h.y - 0.59, 0]
        } else {
            m.tronco(cadera: [-0.24, 0.60, 0], inclinacion: 50, toracica: -2, cuello: -24)
            barra = [0.06, Equipo.radioDisco, 0]
            // Que los hombros queden justo encima de la barra.
            let h = m.punto(en: .hombroD)
            m.raiz.x += barra.x + 0.03 - h.x
        }
        m.piernas(.objetivo([0.0, Proporciones.tobillo, pies], polo: [0.55, 0, 1]), pie: .plano(abierto: 34))
        m.brazos(.objetivo(barra + [0, 0, 0.15], polo: [-0.4, 0, 1]))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Peso muerto rumano con mancuernas: la misma bisagra que con barra, las mancuernas por delante de los muslos.
    static func rumanoMancuernas(abajo: Bool) -> Fase {
        var m = Maniqui()
        let mano: V3
        if abajo {
            m.bisagra(inclinacion: 74, rodillas: 0.15, pies: 0.13, cuello: -22, cadera: [-0.28, 0.86, 0])
            let h = m.punto(en: .hombroD)
            mano = [h.x + 0.04, h.y - 0.57, 0.16]
        } else {
            m.dePie(x: -0.015, inclinacion: -2, pies: 0.13)
            let h = m.punto(en: .hombroD)
            mano = [h.x + 0.085, h.y - 0.58, 0.16]
        }
        m.brazos(.objetivo(mano, polo: [-0.4, 0, 1]))
        return Fase(maniqui: m, equipo: m.mancuernasEnLaMano())
    }

    /// Buenos días: la barra en la espalda como en la sentadilla y una bisagra con las rodillas casi rectas.
    static func buenosDias(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.26, 0.90, 0], inclinacion: 68, cuello: -26)
        } else {
            m.tronco(cadera: [-0.03, 0.955, 0], inclinacion: 2, cuello: -2)
        }
        _ = sobreElPie(&m, en: m.punto(en: .torax, [-0.085, 0.262, 0]), sobre: abajo ? 0.04 : -0.08)
        let barra = m.punto(en: .torax, [-0.085, 0.262, 0])
        m.brazos(.objetivo(barra + m.direccion(en: .torax, [0, 0, 0.36]), polo: m.direccion(en: .torax, [-0.8, -1, 0.35])))
        m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.15], polo: [1, 0, 0.25]), pie: .plano(abierto: 10))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Zancadas caminando: el paso (de pie con un pie adelante) y abajo, la rodilla de atrás cerca del piso.
    static func zancadaCaminando(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [0.0, 0.60, 0], inclinacion: 9, cuello: -4)
            m.pierna(.derecho, .objetivo([0.50, Proporciones.tobillo, 0.12], polo: [1, 0.1, 0.1]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .objetivo([-0.66, 0.13, -0.12], polo: [0.6, -1, 0]), pie: .angulo(52))
        } else {
            m.tronco(cadera: [-0.03, 0.87, 0], inclinacion: 3, cuello: -2)
            m.pierna(.derecho, .objetivo([0.30, Proporciones.tobillo, 0.12], polo: [1, 0.1, 0.1]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .objetivo([-0.36, 0.13, -0.12], polo: [1, -0.2, 0]), pie: .angulo(40))
        }
        m.brazos(.angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [1, 0, 0]))
    }

    /// Extensión de pierna: sentado, el rodillo al frente de los tobillos.
    static func extensionPierna(extendida: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.50, 0)
        m.tronco(cadera: asiento + [0.02, 0.10, 0], inclinacion: -10, cuello: 2)
        m.piernas(.angulos(flexion: 86, abduccion: 2, doblez: extendida ? 6 : 88), pie: .angulo(4))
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

    /// Puente de glúteo en el piso: los hombros apoyados, los pies plantados y la cadera arriba.
    static func puenteGluteo(arriba: Bool) -> Fase {
        var m = Maniqui()
        let hombro = V3(-0.58, 0.10, 0)
        let ang: Float = arriba ? 128 : 92  // del tronco respecto a la vertical (90 = acostado)
        let dir = V3(sin(rad(ang)), -cos(rad(ang)), 0)
        let cadera = hombro + dir * 0.47
        m.tronco(cadera: cadera, inclinacion: -ang, lumbar: 0, cuello: arriba ? 34 : 4)
        m.piernas(.objetivo([0.30, Proporciones.tobillo, 0.15], polo: [1, 0.8, 0.25]), pie: .plano(abierto: 8))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.46, 0.035, 0.26], polo: [0, 1, 0.4]), muneca: 10)
        return Fase(maniqui: m, equipo: [])
    }

    /// Swing con pesa rusa: abajo la bisagra con la pesa entre las piernas; arriba de pie, brazos al frente.
    static func swing(arriba: Bool) -> Fase {
        var m = Maniqui()
        let centro: V3
        let haciaArriba: V3
        if arriba {
            m.dePie(x: -0.02, inclinacion: -3, cuello: 0, pies: 0.20)
            let h = m.punto(en: .hombroD)
            m.brazos(.objetivo([h.x + 0.57, h.y - 0.06, 0.05], polo: [0, -1, 0.3]))
            let mano = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
            let brazo = simd_normalize(mano - h * V3(1, 1, 0))
            centro = mano + brazo * 0.15
            haciaArriba = -brazo
        } else {
            m.bisagra(inclinacion: 62, rodillas: 0.35, pies: 0.20, cuello: -24, cadera: [-0.26, 0.80, 0])
            let cad = m.punto(en: .cadera)
            m.brazos(.objetivo([cad.x + 0.10, 0.50, 0.045], polo: [-0.2, 0.3, 1]))
            let mano = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
            centro = mano + [-0.06, -0.13, 0]
            haciaArriba = simd_normalize(mano - centro)
        }
        return Fase(maniqui: m, equipo: [.kettlebell(centro: centro, arriba: haciaArriba)])
    }

    // MARK: - Core

    static func elevacionRodillas(arriba: Bool) -> Fase {
        var m = Maniqui()
        let h = alturaBarraDominadas
        m.colgado(barra: h, manos: 0.36, inclinacion: arriba ? -10 : -4, cuello: -8,
                  piernas: arriba ? 98 : 6, doblez: arriba ? 100 : 10)
        return Fase(maniqui: m, equipo: [.barraDominadas(altura: h)], piso: false)
    }
}
