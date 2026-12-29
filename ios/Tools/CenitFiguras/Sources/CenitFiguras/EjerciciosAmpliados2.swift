import simd

/// Tanda 2 de la biblioteca ampliada: las que reutilizan una postura que ya existía (jalones, remos, encogimientos, peso
/// muerto, zancadas, prensa, hip thrust, lagartijas, poleas). Se dejaron fuera las que saldrían iguales a una que ya tiene
/// figura (ver el informe de la tanda en el commit).
extension Ejercicios {
    static let tanda2: [Ejercicio] = [
        // Pecho
        Ejercicio(id: "wide-push-up", nombre: "Lagartijas abiertas", grupo: .pecho,
                  inicio: lagartijaAgarre(abajo: false, manos: 0.42), final: lagartijaAgarre(abajo: true, manos: 0.42)),
        Ejercicio(id: "diamond-push-up", nombre: "Lagartijas diamante", grupo: .pecho,
                  inicio: lagartijaAgarre(abajo: false, manos: 0.05), final: lagartijaAgarre(abajo: true, manos: 0.05)),
        Ejercicio(id: "incline-cable-fly", nombre: "Aperturas inclinadas en polea", grupo: .pecho,
                  inicio: aperturasInclinadasPolea(abiertas: true), final: aperturasInclinadasPolea(abiertas: false)),

        // Hombro
        Ejercicio(id: "smith-shoulder-press", nombre: "Press de hombro en Smith", grupo: .hombro,
                  inicio: pressHombroSmith(arriba: false), final: pressHombroSmith(arriba: true)),
        Ejercicio(id: "barbell-front-raise", nombre: "Elevaciones frontales con barra", grupo: .hombro,
                  inicio: elevacionFrontalBarra(arriba: false, polea: false),
                  final: elevacionFrontalBarra(arriba: true, polea: false)),
        Ejercicio(id: "cable-front-raise", nombre: "Elevaciones frontales en polea", grupo: .hombro,
                  inicio: elevacionFrontalBarra(arriba: false, polea: true),
                  final: elevacionFrontalBarra(arriba: true, polea: true)),
        Ejercicio(id: "db-upright-row", nombre: "Remo al mentón con mancuernas", grupo: .hombro,
                  inicio: remoMentonMancuernas(arriba: false), final: remoMentonMancuernas(arriba: true)),

        // Brazos
        Ejercicio(id: "single-arm-pushdown", nombre: "Tríceps en polea a un brazo", grupo: .brazos,
                  inicio: tricepsUnBrazo(abajo: false), final: tricepsUnBrazo(abajo: true)),
        Ejercicio(id: "cable-hammer-curl", nombre: "Curl martillo en polea", grupo: .brazos,
                  inicio: curlMartilloPolea(arriba: false), final: curlMartilloPolea(arriba: true)),
        Ejercicio(id: "incline-db-curl", nombre: "Curl inclinado", grupo: .brazos,
                  inicio: curlInclinado(arriba: false), final: curlInclinado(arriba: true)),
        Ejercicio(id: "triceps-kickback", nombre: "Patada de tríceps", grupo: .brazos,
                  inicio: patadaTriceps(extendido: false), final: patadaTriceps(extendido: true)),

        // Espalda
        Ejercicio(id: "neutral-grip-pull-up", nombre: "Dominadas con agarre neutro", grupo: .espalda,
                  inicio: dominadasNeutras(arriba: false), final: dominadasNeutras(arriba: true)),
        Ejercicio(id: "neutral-grip-lat-pulldown", nombre: "Jalón con agarre neutro", grupo: .espalda,
                  inicio: jalonNeutro(abajo: false), final: jalonNeutro(abajo: true)),
        Ejercicio(id: "reverse-grip-lat-pulldown", nombre: "Jalón supino", grupo: .espalda,
                  inicio: jalonSupino(abajo: false), final: jalonSupino(abajo: true)),
        Ejercicio(id: "single-arm-lat-pulldown", nombre: "Jalón a un brazo", grupo: .espalda,
                  inicio: jalonUnBrazo(abajo: false), final: jalonUnBrazo(abajo: true)),
        Ejercicio(id: "machine-lat-pulldown", nombre: "Jalón en máquina", grupo: .espalda,
                  inicio: jalonMaquina(abajo: false), final: jalonMaquina(abajo: true)),
        Ejercicio(id: "straight-arm-pulldown", nombre: "Pullover en polea", grupo: .espalda,
                  inicio: pulloverPolea(abajo: false), final: pulloverPolea(abajo: true)),
        Ejercicio(id: "reverse-grip-barbell-row", nombre: "Remo con barra supino", grupo: .espalda,
                  inicio: remoSupino(arriba: false), final: remoSupino(arriba: true)),
        Ejercicio(id: "chest-supported-row", nombre: "Remo con pecho apoyado", grupo: .espalda,
                  inicio: remoPechoApoyado(arriba: false), final: remoPechoApoyado(arriba: true)),
        Ejercicio(id: "barbell-shrug", nombre: "Encogimientos con barra", grupo: .espalda,
                  inicio: encogimientos(arriba: false, barra: true), final: encogimientos(arriba: true, barra: true)),
        Ejercicio(id: "db-shrug", nombre: "Encogimientos con mancuernas", grupo: .espalda,
                  inicio: encogimientos(arriba: false, barra: false), final: encogimientos(arriba: true, barra: false)),
        Ejercicio(id: "rack-pull", nombre: "Rack pull", grupo: .espalda, foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: rackPull(arriba: false), final: rackPull(arriba: true)),
        Ejercicio(id: "db-deadlift", nombre: "Peso muerto con mancuernas", grupo: .espalda,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: pesoMuertoMancuernas(arriba: false), final: pesoMuertoMancuernas(arriba: true)),

        // Pierna y glúteo
        Ejercicio(id: "bodyweight-squat", nombre: "Sentadilla sin peso", grupo: .pierna, foco: [.tronco, .brazos, .muslos],
                  inicio: sentadillaSinPeso(abajo: false), final: sentadillaSinPeso(abajo: true)),
        Ejercicio(id: "sumo-squat", nombre: "Sentadilla sumo con mancuerna", grupo: .pierna, foco: focoPierna,
                  inicio: sentadillaSumo(abajo: false), final: sentadillaSumo(abajo: true)),
        Ejercicio(id: "barbell-lunge", nombre: "Zancadas con barra", grupo: .pierna, foco: focoPierna,
                  inicio: zancadaBarra(abajo: false), final: zancadaBarra(abajo: true)),
        Ejercicio(id: "stiff-leg-deadlift", nombre: "Peso muerto piernas rígidas", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: pesoMuertoPiernasRigidas(abajo: false), final: pesoMuertoPiernasRigidas(abajo: true)),
        Ejercicio(id: "single-leg-press", nombre: "Prensa a una pierna", grupo: .pierna, foco: [.piernas],
                  inicio: prensaUnaPierna(abajo: false), final: prensaUnaPierna(abajo: true)),
        Ejercicio(id: "leg-press-calf-raise", nombre: "Pantorrilla en prensa", grupo: .pierna, foco: [.espinillas],
                  inicio: pantorrillaPrensa(arriba: false), final: pantorrillaPrensa(arriba: true)),
        Ejercicio(id: "single-leg-hip-thrust", nombre: "Hip thrust a una pierna", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: hipThrustUnaPierna(arriba: false), final: hipThrustUnaPierna(arriba: true)),
        Ejercicio(id: "machine-hip-thrust", nombre: "Hip thrust en máquina", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: hipThrustMaquina(arriba: false), final: hipThrustMaquina(arriba: true)),

        // Core
        Ejercicio(id: "lying-leg-raise", nombre: "Elevación de piernas acostado", grupo: .core,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: elevacionPiernasAcostado(arriba: false), final: elevacionPiernasAcostado(arriba: true)),
        Ejercicio(id: "sit-up", nombre: "Abdominales completos", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: abdominalCompleto(arriba: false), final: abdominalCompleto(arriba: true)),
    ]

    // MARK: - Pecho

    /// Lagartijas con otro ancho de manos: abiertas (`manos` grande, los codos hacia afuera) o diamante (las manos
    /// juntas bajo el esternón, los codos pegados hacia atrás).
    static func lagartijaAgarre(abajo: Bool, manos z: Float) -> Fase {
        var m = Maniqui()
        let diamante = z < 0.15
        let manosX: Float = 0.34
        m.plancha(hombros: abajo ? (diamante ? 0.28 : 0.24) : 0.60, manosX: manosX, pies: 0.10)
        let x = diamante ? manosX - 0.07 : manosX
        let polo: V3
        if abajo {
            polo = diamante ? [-1, 0.7, 0.12] : [-0.2, 0.9, 1]
        } else {
            polo = diamante ? [-1, 0, 0.25] : [-0.4, 0, 1]
        }
        m.brazos(.objetivo([x, 0.035, z], polo: polo), muneca: Maniqui.munecaEnElPiso)
        return Fase(maniqui: m, equipo: [])
    }

    /// Aperturas inclinadas en polea: el banco inclinado entre dos poleas bajas; los brazos abren a la altura del pecho
    /// y cierran arriba de él.
    static func aperturasInclinadasPolea(abiertas: Bool) -> Fase {
        var m = Maniqui()
        var equipo = sobreBanco(&m, angulo: 38)
        let mano: V3
        let polo: V3
        if abiertas {
            mano = m.punto(en: .torax, [0.10, 0.20, 0.64])
            polo = m.direccion(en: .torax, [-0.45, -0.3, 0.6])
        } else {
            mano = m.punto(en: .torax, [0.58, 0.20, 0.08])
            polo = m.direccion(en: .torax, [0, -0.2, 1])
        }
        m.brazos(.objetivo(mano, polo: polo))
        let h = m.punto(en: .hombroD)
        let rueda = V3(h.x, 0.20, 1.05)
        let eje = m.direccion(en: .torax, [0, 1, 0])
        for (p, r, e) in [(m.palma(.derecho), rueda, eje), (m.palma(.izquierdo), espejo(rueda), espejo(eje))] {
            equipo += Maquinas.polea(r, enganche: p + simd_normalize(r - p) * 0.09, agarre: .estribo(eje: e), manos: [p])
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    // MARK: - Hombro

    /// Press de hombro en Smith, sentado: la barra sube derecho por las guías desde el frente de las clavículas.
    static func pressHombroSmith(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.sentado(asiento: [0.06, 0.45, 0], respaldo: 10, cuello: arriba ? 4 : -2, pies: [0.55, Proporciones.tobillo, 0.22])
        let h = m.punto(en: .hombroD)
        let agarre: Float = 0.265
        let abajo = m.punto(en: .torax, [0.17, 0.262, 0])
        let dx = abajo.x - h.x, dz = agarre - h.z
        let barra: V3 = arriba ? [abajo.x, h.y + max(0, 0.585 * 0.585 - dx * dx - dz * dz).squareRoot(), 0] : abajo
        m.brazos(.objetivo(barra + [0, 0, agarre], polo: arriba ? [0.25, 0, 1] : [1, -1.1, 0.4]))
        return Fase(maniqui: m, equipo: [.bancoInclinado(bisagra: [0.0, 0.45, 0], angulo: 80, largoRespaldo: 0.78),
                                         .barra(centro: barra), .smith(x: abajo.x)])
    }

    /// Elevaciones frontales con una barra corta; en polea, de espaldas a la polea baja con el cable entre las piernas.
    static func elevacionFrontalBarra(arriba: Bool, polea: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 2, cuello: -2, pies: 0.15)
        m.brazos(.angulos(flexion: arriba ? 86 : 8, abduccion: 1, rotacion: 0, doblez: 8))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let c = (manos[0] + manos[1]) / 2
        if polea {
            let rueda = V3(-0.42, 0.16, 0)
            return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: c, agarre: .barra(largo: 0.50), manos: manos))
        }
        return Fase(maniqui: m, equipo: [.barra(centro: c, largo: 1.25, radioDisco: 0.15)])
    }

    /// Remo al mentón con mancuernas: suben pegadas al cuerpo hasta el pecho, los codos arriba de las manos y a la altura de
    /// los hombros, no más (revisión ficha por ficha: los codos pasaban de los hombros, justo el error que dice la guía).
    static func remoMentonMancuernas(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 0, cuello: arriba ? 2 : 0, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x + 0.13, h.y - 0.14, 0.17] : [h.x + 0.08, h.y - 0.56, 0.19]
        m.brazos(.objetivo(mano, polo: arriba ? [-0.3, 0.35, 1] : [-0.3, 0, 1]))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [0, 0, 1]))
    }

    // MARK: - Brazos

    /// Tríceps en polea alta a un brazo, con el estribo; el otro brazo descansa.
    static func tricepsUnBrazo(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: 8, cuello: -6, pies: 0.15, rodillas: 0.03)
        let codo = m.punto(en: .hombroD) + [0.03, -Proporciones.brazo, 0.0]
        let mano: V3 = abajo ? codo + [0.14, -0.30, -0.02] : codo + [0.29, 0.11, -0.02]
        m.brazo(.derecho, .objetivo(mano, polo: [-1, 0.1, 0.25]))
        m.brazo(.izquierdo, .angulos(flexion: 2, abduccion: 8, rotacion: 0, doblez: 12))
        let p = m.palma(.derecho)
        let rueda = V3(0.80, 2.05, p.z)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: p + simd_normalize(rueda - p) * 0.09,
                                                       agarre: .estribo(eje: [0, 0, 1]), manos: [p], haciaX: -1))
    }

    /// Curl martillo en polea baja con la cuerda: las palmas se miran.
    static func curlMartilloPolea(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: arriba ? -3 : 0, pies: 0.15)
        if arriba {
            m.brazos(.angulos(flexion: 14, abduccion: 2, rotacion: 0, doblez: 126))
        } else {
            m.brazos(.angulos(flexion: 8, abduccion: 2, rotacion: 0, doblez: 14))
        }
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let medio = (manos[0] + manos[1]) / 2
        let rueda = V3(0.62, 0.16, 0)
        let nudo = medio + simd_normalize(rueda - medio) * 0.13
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: nudo, agarre: .cuerda(nudo: nudo), manos: manos, haciaX: -1))
    }

    /// Curl inclinado: sentado en el banco a 55°, los brazos cuelgan detrás del tronco y el codo no se adelanta.
    static func curlInclinado(arriba: Bool) -> Fase {
        var m = Maniqui()
        let angulo: Float = 55
        m.tronco(cadera: [0.075, 0.565, 0], inclinacion: -(90 - angulo), lumbar: -2, cuello: 10)
        m.piernas(.objetivo([0.56, Proporciones.tobillo, 0.22], polo: [1, 1.1, 0.3]), pie: .plano(abierto: 10))
        let h = m.punto(en: .hombroD)
        let codo = h + [-0.02, -Proporciones.brazo, 0.04]
        let antebrazo: V3 = arriba ? simd_normalize([0.62, 0.78, 0]) : [0.02, -1, 0]
        let mano = codo + antebrazo * (Proporciones.antebrazo + Proporciones.palma)
        m.brazos(.objetivo(mano, polo: arriba ? [-1, -0.4, 0.1] : [-1, 0, 0.2]))
        return Fase(maniqui: m, equipo: [.bancoInclinado(bisagra: [0.0, 0.45, 0], angulo: angulo)] + m.mancuernas(eje: [0, 0, 1]))
    }

    /// Patada de tríceps a un brazo, como dice la guía (revisión ficha por ficha: antes era de pie y con los dos brazos): la
    /// mano y la rodilla izquierdas en el banco, como en el remo con mancuerna; el brazo derecho pegado al tronco, el
    /// antebrazo cuelga y se estira atrás.
    static func patadaTriceps(extendido: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.22, 0.90, -0.03], inclinacion: 80, cuello: -24)
        let musloI = m.punto(en: .musloI)
        m.pierna(.izquierdo, .objetivo([musloI.x - 0.42, 0.50, -0.12], polo: [0.4, -1, 0]), pie: .angulo(30))
        m.pierna(.derecho, .objetivo([-0.12, Proporciones.tobillo, 0.30], polo: [1, 0, 0.3]), pie: .plano(abierto: 12))
        let hI = m.punto(en: .hombroI)
        m.brazo(.izquierdo, .objetivo([hI.x + 0.04, 0.44 + 0.035, -0.20], polo: [-1, 0, -0.3]))
        let h = m.punto(en: .hombroD)
        let atras = m.direccion(en: .torax, [0, -1, 0])
        let codo = h + atras * Proporciones.brazo + [0, 0, 0.04]
        let antebrazo: V3 = extendido ? atras : [0.06, -1, 0]
        let mano = codo + simd_normalize(antebrazo) * (Proporciones.antebrazo + Proporciones.palma)
        m.brazo(.derecho, .objetivo(mano, polo: [-0.3, 1, 0.1]))
        return Fase(maniqui: m, equipo: [.banco(desde: -0.75, hasta: 0.50),
                                         .mancuerna(centro: m.palma(.derecho), eje: m.pulgar(.derecho))])
    }

    // MARK: - Espalda

    /// Dominadas con agarre neutro: las manos en los mangos paralelos, las palmas se miran.
    static func dominadasNeutras(arriba: Bool) -> Fase {
        var f = dominadasAgarre(arriba: arriba, manos: 0.27)
        let h = alturaBarraDominadas
        let marco: Float = 0.42   // la barra de arriba, por encima de la cabeza cuando la barbilla pasa los mangos
        f.equipo = [.barraDominadas(altura: h + marco)]
        for s: Float in [-1, 1] {
            let z = s * 0.27
            f.equipo += [
                .tubo(de: [-0.11, h, z], a: [0.13, h, z], radio: 0.017),
                .tubo(de: [-0.11, h, z], a: [-0.11, h + marco, z], radio: 0.014),
                .tubo(de: [0.13, h, z], a: [0.13, h + marco, z], radio: 0.014),
            ]
        }
        return f
    }

    /// El marco del jalón: asiento, rodillo de los muslos, columna y base. La rueda va arriba en (0.16, 2.30).
    static func marcoJalon(_ asiento: V3, rueda: V3) -> [Equipo] {
        var e: [Equipo] = Maquinas.asiento(asiento, respaldo: nil)
        e += [
            .rodillo(centro: [0.30, 0.71, 0], largo: 0.42, radio: 0.05),
            .tubo(de: [0.30, 0.71, 0], a: [0.62, 0.71, 0], radio: 0.022),
            .caja(tam: [0.10, 2.35, 0.14], centro: [0.66, 1.175, 0], chaflan: 0.015),
            .caja(tam: [0.6, 0.04, 0.45], centro: [0.55, 0.02, 0]),
            .tubo(de: [0.66, 2.30, 0], a: [rueda.x, 2.30, 0], radio: 0.03),
        ]
        if rueda.z != 0 { e.append(.tubo(de: [rueda.x, 2.30, 0], a: rueda, radio: 0.03)) }
        return e
    }

    /// Sentado en el jalón, con el respaldo que cambia entre arriba y abajo.
    static func sentadoEnJalon(_ m: inout Maniqui, abajo: Bool) -> V3 {
        let asiento = V3(0, 0.48, 0)
        m.sentado(asiento: asiento, respaldo: abajo ? 15 : 4, cuello: abajo ? -6 : -14,
                  pies: [0.40, Proporciones.tobillo, 0.17], polo: [1, 0.6, 0.3])
        return asiento
    }

    /// Jalón con agarre neutro: la barra con dos mangos paralelos al ancho de los hombros.
    static func jalonNeutro(abajo: Bool) -> Fase {
        var m = Maniqui()
        let asiento = sentadoEnJalon(&m, abajo: abajo)
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.20, h.y - 0.08, 0.16] : [h.x + 0.12, h.y + 0.555, 0.16]
        m.brazos(.objetivo(mano, polo: abajo ? [-0.4, -1, 0.3] : [0.3, -0.2, 1]))
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let sube: Float = 0.09
        let cruz = (d + i) / 2 + [0, sube, 0]
        let rueda = V3(0.16, 2.30, 0)
        var equipo = marcoJalon(asiento, rueda: rueda)
        equipo += [
            .cable(desde: rueda, hasta: cruz),
            .tubo(de: d + [0, sube, 0.05], a: i + [0, sube, -0.05], radio: 0.015),
        ]
        for p in [d, i] {
            equipo += [
                .tubo(de: p - [0.07, 0, 0], a: p + [0.07, 0, 0], radio: 0.017),
                .tubo(de: p + [0.07, 0, 0], a: p + [0.07, sube, 0], radio: 0.011),
                .tubo(de: p - [0.07, 0, 0], a: p + [-0.07, sube, 0], radio: 0.011),
            ]
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Jalón supino: la barra larga con las palmas hacia uno, al ancho de los hombros; los codos bajan al frente.
    static func jalonSupino(abajo: Bool) -> Fase {
        var m = Maniqui()
        let asiento = sentadoEnJalon(&m, abajo: abajo)
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.19, h.y - 0.10, 0.21] : [h.x + 0.12, h.y + 0.56, 0.21]
        m.brazos(.objetivo(mano, polo: abajo ? [-0.2, -1, 0.2] : [0.6, -0.2, 0.5]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let rueda = V3(0.16, 2.30, 0)
        var equipo = marcoJalon(asiento, rueda: rueda)
        equipo += [.cable(desde: rueda, hasta: (manos[0] + manos[1]) / 2), .agarre(.barra(largo: 1.12), manos: manos)]
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Jalón a un brazo con el estribo; la otra mano se apoya en el rodillo de los muslos.
    static func jalonUnBrazo(abajo: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.48, 0)
        m.sentado(asiento: asiento, respaldo: abajo ? 10 : 2, cuello: abajo ? -4 : -14,
                  pies: [0.40, Proporciones.tobillo, 0.17], polo: [1, 0.6, 0.3])
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.10, h.y - 0.12, h.z + 0.04] : [h.x + 0.10, h.y + 0.56, h.z - 0.02]
        m.brazo(.derecho, .objetivo(mano, polo: abajo ? [-0.6, -1, 0.4] : [0.2, -0.2, 1]))
        m.brazo(.izquierdo, .objetivo([0.27, 0.795, -0.15], polo: [-1, -0.2, -0.5]), muneca: 40)
        let p = m.palma(.derecho)
        let rueda = V3(0.16, 2.30, h.z)
        var equipo = marcoJalon(asiento, rueda: rueda)
        equipo += [.cable(desde: rueda, hasta: p + [0, 0.09, 0]), .agarre(.estribo(eje: [1, 0, 0]), manos: [p])]
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Jalón en máquina de palancas: cada mango sube y baja en arco desde un eje al frente.
    static func jalonMaquina(abajo: Bool) -> Fase {
        var m = Maniqui()
        let asiento = sentadoEnJalon(&m, abajo: abajo)
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.12, h.y - 0.03, 0.36] : [h.x + 0.15, h.y + 0.54, 0.36]
        m.brazos(.objetivo(mano, polo: abajo ? [-0.5, -1, 0.7] : [0, -0.2, 1]))
        let pivote = V3(0.74, 1.34, 0.40)
        var equipo: [Equipo] = Maquinas.asiento(asiento, respaldo: nil)
        equipo += [
            .rodillo(centro: [0.30, 0.71, 0], largo: 0.42, radio: 0.05),
            .tubo(de: [0.30, 0.71, 0], a: [0.80, 0.71, 0], radio: 0.022),
            .caja(tam: [0.12, 1.40, 0.12], centro: [0.82, 0.70, 0], chaflan: 0.015),
            .caja(tam: [0.6, 0.04, 0.45], centro: [0.60, 0.02, 0]),
            .caja(tam: [0.10, 0.10, 0.92], centro: [pivote.x, pivote.y, 0]),
        ]
        equipo += Maquinas.palanca(pivote: pivote, mano: m.palma(.derecho), mango: [1, 0.3, 0])
        equipo += Maquinas.palanca(pivote: espejo(pivote), mano: m.palma(.izquierdo), mango: [1, 0.3, 0])
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Pullover en polea: de pie frente a la polea alta, la cadera atrás y los brazos casi rectos bajan la barra
    /// hasta los muslos.
    static func pulloverPolea(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.10, inclinacion: 24, cuello: -10, pies: 0.15, rodillas: 0.04)
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.18, h.y - 0.54, 0.22] : h + simd_normalize(V3(0.62, 0.62, 0)) * 0.585 + [0, 0, 0.04]
        m.brazos(.objetivo(mano, polo: [-1, -0.2, 0.6]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let centro = (manos[0] + manos[1]) / 2
        let rueda = V3(0.95, 2.05, 0)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: centro, agarre: .barra(largo: 0.56), manos: manos, haciaX: -1))
    }

    /// Remo con barra supino: el tronco más derecho que en el remo (unos 45°), las manos al ancho de los hombros y los
    /// codos pegados; la barra llega al ombligo.
    static func remoSupino(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.bisagra(inclinacion: 45, rodillas: 0.25, pies: 0.15, cuello: -12, cadera: [-0.25, 0.87, 0])
        let barra: V3
        let polo: V3
        if arriba {
            barra = m.punto(en: .torax, [0.13, -0.07, 0])
            polo = [-1, 0.5, 0.15]
        } else {
            let h = m.punto(en: .hombroD)
            barra = [h.x + 0.03, h.y - 0.585, 0]
            polo = [-1, 0.1, 0.3]
        }
        m.brazos(.objetivo(barra + [0, 0, 0.21], polo: polo))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Remo con pecho apoyado: de pie detrás de un banco inclinado, el pecho en el respaldo; las mancuernas cuelgan y
    /// suben a las costillas.
    static func remoPechoApoyado(arriba: Bool) -> Fase {
        var m = Maniqui()
        let incl: Float = 52
        m.tronco(cadera: [-0.30, 0.86, 0], inclinacion: incl, cuello: -16)
        m.piernas(.objetivo([-0.62, Proporciones.tobillo, 0.14], polo: [1, 0, 0.2]), pie: .plano(abierto: 10))
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? m.punto(en: .torax, [0.10, -0.02, 0.25]) : [h.x + 0.02, h.y - 0.585, 0.21]
        m.brazos(.objetivo(mano, polo: arriba ? [-0.8, 1, 0.2] : [-0.4, 0.2, 1]))
        // El respaldo bajo el pecho: paralelo al tronco, delante de él.
        let a = rad(incl)
        let arribaT = V3(sin(a), cos(a), 0), frente = V3(cos(a), -sin(a), 0)
        let cad = m.punto(en: .cadera)
        let centro = cad + arribaT * 0.30 + frente * 0.15
        let pie = centro - arribaT * 0.38
        return Fase(maniqui: m, equipo: [
            .caja(tam: [0.06, 0.80, 0.30], centro: centro, giro: -incl, chaflan: 0.025),
            .tubo(de: pie + frente * 0.03, a: [pie.x + 0.10, 0.06, 0], radio: 0.025),
            .tubo(de: centro + frente * 0.03, a: [centro.x + 0.30, 0.06, 0], radio: 0.025),
            .caja(tam: [0.80, 0.04, 0.40], centro: [centro.x + 0.10, 0.02, 0]),
        ] + m.mancuernas(eje: [1, 0, 0]))
    }

    /// Encogimientos: de pie con la carga colgando; arriba los hombros suben hacia las orejas, los brazos rectos.
    static func encogimientos(arriba: Bool, barra: Bool) -> Fase {
        var m = Maniqui()
        m.encogidos = arriba ? 0.06 : 0
        m.dePie(x: -0.015, inclinacion: 0, pies: 0.13)
        let h = m.punto(en: .hombroD)
        if barra {
            let b: V3 = [h.x + 0.085, h.y - 0.6, 0]
            m.brazos(.objetivo(b + [0, 0, 0.245], polo: [-0.4, 0, 1]))
            return Fase(maniqui: m, equipo: [.barra(centro: b)])
        }
        m.brazos(.objetivo([h.x + 0.02, h.y - 0.60, 0.26], polo: [-0.4, 0, 1]))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [1, 0, 0]))
    }

    /// Rack pull: la barra parte de los ganchos del rack a la altura de las rodillas y termina de pie.
    static func rackPull(arriba: Bool) -> Fase {
        // La postura de abajo fija la altura de los ganchos.
        var abajo = Maniqui()
        abajo.bisagra(inclinacion: 42, rodillas: 0.35, pies: 0.13, cuello: -16, cadera: [-0.27, 0.80, 0])
        let hA = abajo.punto(en: .hombroD)
        let barraAbajo: V3 = [hA.x + 0.03, hA.y - 0.59, 0]
        var m = Maniqui()
        let barra: V3
        if arriba {
            m.dePie(x: -0.015, inclinacion: -2, pies: 0.13)
            let h = m.punto(en: .hombroD)
            barra = [h.x + 0.085, h.y - 0.6, 0]
        } else {
            m = abajo
            barra = barraAbajo
        }
        m.brazos(.objetivo(barra + [0, 0, 0.245], polo: [-0.5, 0, 1]))
        return Fase(maniqui: m, equipo: [.rack(x: barraAbajo.x - 0.06, gancho: barraAbajo.y), .barra(centro: barra)])
    }

    /// Peso muerto con mancuernas: una a cada lado de los pies, agarre neutro; abajo a media espinilla.
    static func pesoMuertoMancuernas(arriba: Bool) -> Fase {
        var m = Maniqui()
        if arriba {
            m.dePie(x: -0.015, inclinacion: -2, pies: 0.13)
        } else {
            m.bisagra(inclinacion: 58, rodillas: 0.9, pies: 0.13, cuello: -24, cadera: [-0.29, 0.64, 0])
        }
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.01, h.y - 0.59, 0.25], polo: [-0.4, 0, 1]))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [1, 0, 0]))
    }

    // MARK: - Pierna y glúteo

    /// Sentadilla sin peso: los brazos al frente para equilibrar.
    static func sentadillaSinPeso(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.27, 0.54, 0], inclinacion: 38, lumbar: 0, toracica: -3, cuello: -18)
            m.brazos(.angulos(flexion: 124, abduccion: 6, rotacion: 0, doblez: 4))  // relativo al tronco inclinado
        } else {
            m.tronco(cadera: [-0.03, 0.955, 0], inclinacion: 2, cuello: -2)
            m.brazos(.angulos(flexion: 86, abduccion: 6, rotacion: 0, doblez: 4))
        }
        m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.165], polo: [1, 0.05, 0.38]), pie: .plano(abierto: 18))
        return Fase(maniqui: m, equipo: [])
    }

    /// Sentadilla sumo: los pies muy abiertos con las puntas afuera; una mancuerna cuelga parada entre las piernas,
    /// sujeta de la cabeza con las dos manos.
    static func sentadillaSumo(abajo: Bool) -> Fase {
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
        return Fase(maniqui: m, equipo: [.mancuerna(centro: c - [0, 0.11, 0], eje: [0, 1, 0])])
    }

    /// Zancadas con la barra en la espalda: el paso de la zancada con la barra como en la sentadilla.
    static func zancadaBarra(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.04, 0.58, 0], inclinacion: 6, cuello: -4)
            m.pierna(.derecho, .objetivo([0.40, Proporciones.tobillo, 0.12], polo: [1, 0.1, 0.1]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .objetivo([-0.52, 0.11, -0.12], polo: [0.6, -1, 0]), pie: .angulo(52))
        } else {
            m.dePie(pies: 0.12)
        }
        let barra = m.punto(en: .torax, [-0.085, 0.262, 0])
        m.brazos(.objetivo(barra + m.direccion(en: .torax, [0, 0, 0.36]), polo: m.direccion(en: .torax, [-0.8, -1, 0.35])))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Peso muerto con piernas rígidas: las rodillas casi rectas y la cadera muy atrás; la barra baja casi al piso.
    static func pesoMuertoPiernasRigidas(abajo: Bool) -> Fase {
        var m = Maniqui()
        let barra: V3
        if abajo {
            m.bisagra(inclinacion: 84, rodillas: 0.06, pies: 0.13, cuello: -24, cadera: [-0.40, 0.86, 0])
            let h = m.punto(en: .hombroD)
            barra = [h.x + 0.03, h.y - 0.59, 0]
        } else {
            m.dePie(x: -0.015, inclinacion: -2, pies: 0.13)
            let h = m.punto(en: .hombroD)
            barra = [h.x + 0.085, h.y - 0.6, 0]
        }
        m.brazos(.objetivo(barra + [0, 0, 0.245], polo: [-0.4, 0, 1]))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Prensa a una pierna: un pie al centro de la plataforma; la otra pierna descansa con el pie en la base.
    static func prensaUnaPierna(abajo: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.45, 0)
        m.tronco(cadera: asiento + [0.02, 0.11, 0], inclinacion: -58, cuello: 30)
        let cadera = m.punto(en: .musloD)
        let dir = V3(cos(rad(45)), sin(rad(45)), 0)
        let alcance: Float = abajo ? 0.50 : 0.80
        let tobillo = cadera + dir * alcance + [0.04, -0.02, 0.02]
        let plataforma = V3(tobillo.x, tobillo.y, 0) + dir * 0.07
        // Empuja la izquierda; la derecha (del lado de la cámara) descansa con el pie en la base, para que se vea.
        m.pierna(.izquierdo, .objetivo(espejo(tobillo), polo: [-0.6, 1, -0.2]), pie: .angulo(abajo ? -20 : 15))
        // La libre, estirada al frente y abierta hacia la cámara: a 48 pt se ve una pierna arriba y otra abajo.
        m.pierna(.derecho, .objetivo([0.62, 0.13, 0.34], polo: [0.4, 1, 0.3]), pie: .angulo(-10))
        m.brazos(.objetivo(m.punto(en: .cadera, [0.0, -0.05, 0.30]), polo: [-0.5, 0.3, 1]))
        return Fase(maniqui: m, equipo: Maquinas.prensa(asiento: asiento, plataforma: plataforma))
    }

    /// Pantorrilla en la prensa: las piernas casi rectas y solo las puntas en el borde de abajo de la plataforma.
    static func pantorrillaPrensa(arriba: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.45, 0)
        m.tronco(cadera: asiento + [0.02, 0.11, 0], inclinacion: -58, cuello: 30)
        let cadera = m.punto(en: .musloD)
        let dir = V3(cos(rad(45)), sin(rad(45)), 0)
        let plano = V3(-sin(rad(45)), cos(rad(45)), 0)   // a lo largo de la plataforma, hacia arriba
        let tobillo = cadera + dir * 0.82 + [0.04, -0.02, 0.06]
        let angulo: Float = arriba ? 28 : -14
        m.piernas(.objetivo(tobillo, polo: [-0.6, 1, 0.35]), pie: .angulo(angulo))
        let a = rad(angulo)
        let empuje = 0.07 * cos(a) + 0.14 * sin(a)
        let plataforma = V3(tobillo.x, tobillo.y, 0) + dir * empuje + plano * 0.40
        m.brazos(.objetivo(m.punto(en: .cadera, [0.0, -0.05, 0.30]), polo: [-0.5, 0.3, 1]))
        return Fase(maniqui: m, equipo: Maquinas.prensa(asiento: asiento, plataforma: plataforma))
    }

    /// Hip thrust a una pierna, sin carga: la espalda alta en el banco, los brazos abiertos sobre él y la otra pierna
    /// estirada en línea con el muslo.
    static func hipThrustUnaPierna(arriba: Bool) -> Fase {
        var m = Maniqui()
        let hombro = V3(-0.42, 0.50, 0)
        let ang: Float = arriba ? 90 : 62
        let dir = V3(sin(rad(ang)), -cos(rad(ang)), 0)
        let cadera = hombro + dir * 0.47
        m.tronco(cadera: cadera, inclinacion: -ang, lumbar: arriba ? -4 : 0, cuello: arriba ? 30 : 18)
        m.pierna(.derecho, .objetivo([0.42, Proporciones.tobillo, 0.12], polo: [1, 0.7, 0.3]), pie: .plano(abierto: 8))
        m.pierna(.izquierdo, .angulos(flexion: arriba ? 4 : 32, abduccion: 2, doblez: 6), pie: .angulo(8))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x - 0.10, 0.44 + 0.035, 0.46], polo: [0.2, 1, 0.3]), muneca: 10)
        return Fase(maniqui: m, equipo: bancoAtravesado, giro: 180)
    }

    /// El banco atravesado del hip thrust (a lo largo de Z), con el cojín detrás de los hombros.
    static let bancoAtravesado: [Equipo] = [
        .caja(tam: [0.29, 0.06, 1.10], centro: [-0.55, 0.41, 0], chaflan: 0.025),
        .caja(tam: [0.05, 0.36, 0.05], centro: [-0.55, 0.20, 0.42]),
        .caja(tam: [0.05, 0.36, 0.05], centro: [-0.55, 0.20, -0.42]),
        .caja(tam: [0.40, 0.03, 0.06], centro: [-0.55, 0.015, 0.42]),
        .caja(tam: [0.40, 0.03, 0.06], centro: [-0.55, 0.015, -0.42]),
    ]

    /// Hip thrust en máquina: la espalda en el respaldo, el cojín de la palanca sobre la cadera y las manos en los
    /// mangos a los lados.
    static func hipThrustMaquina(arriba: Bool) -> Fase {
        var m = Maniqui()
        let hombro = V3(-0.42, 0.50, 0)
        let ang: Float = arriba ? 90 : 62
        let dir = V3(sin(rad(ang)), -cos(rad(ang)), 0)
        let cadera = hombro + dir * 0.47
        m.tronco(cadera: cadera, inclinacion: -ang, lumbar: arriba ? -4 : 0, cuello: arriba ? 30 : 18)
        m.piernas(.objetivo([0.50, Proporciones.tobillo + 0.05, 0.18], polo: [1, 0.7, 0.3]), pie: .plano(abierto: 10))
        let cojin = m.punto(en: .cadera, [0.16, -0.05, 0])
        let pivote = V3(0.62, 0.30, 0.34)
        var equipo: [Equipo] = [
            // Respaldo bajo y la base con la plataforma de los pies.
            .caja(tam: [0.32, 0.07, 0.50], centro: [-0.58, 0.42, 0], giro: -12, chaflan: 0.025),
            .tubo(de: [-0.60, 0.06, 0], a: [-0.58, 0.38, 0], radio: 0.03),
            .caja(tam: [1.70, 0.05, 0.80], centro: [0.0, 0.025, 0]),
            .caja(tam: [0.60, 0.05, 0.62], centro: [0.48, 0.075, 0], chaflan: 0.015),
            .rodillo(centro: cojin, largo: 0.50, radio: 0.065),
            .caja(tam: [0.10, 0.30, 0.08], centro: [pivote.x, 0.15, 0.34]),
            .caja(tam: [0.10, 0.30, 0.08], centro: [pivote.x, 0.15, -0.34]),
        ]
        for s: Float in [1, -1] {
            let p = V3(pivote.x, pivote.y, s * pivote.z)
            let fin = cojin + [0, 0, s * 0.30]
            equipo += [.tubo(de: p, a: fin, radio: 0.025), .tubo(de: fin - [0, 0, s * 0.05], a: fin, radio: 0.025)]
        }
        let h = m.punto(en: .hombroD)
        // Los mangos: salen del extremo del cojín, a los lados de la cadera.
        let mango = cojin + [-0.10, 0.04, 0.36]
        m.brazos(.objetivo(mango, polo: [0.2, 1, 0.5]))
        equipo += [
            .tubo(de: cojin + [0, 0, 0.30], a: mango + [0.02, 0, 0], radio: 0.018),
            .tubo(de: espejo(cojin + [0, 0, 0.30]), a: espejo(mango) + [0.02, 0, 0], radio: 0.018),
        ]
        _ = h
        return Fase(maniqui: m, equipo: equipo, giro: 180)
    }

    // MARK: - Core

    /// Elevación de piernas acostado en el piso: las piernas rectas suben de casi el piso a la vertical; las manos
    /// planas a los lados de la cadera.
    static func elevacionPiernasAcostado(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0.0, 0.108, 0], inclinacion: -90, lumbar: 0, toracica: 0, cuello: 2)
        m.piernas(.angulos(flexion: arriba ? 86 : 12, abduccion: 2, doblez: arriba ? 8 : 4), pie: .angulo(arriba ? 24 : 18))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.56, 0.035, 0.25], polo: [0, 0.2, 1]), muneca: 10)
        return Fase(maniqui: m, equipo: [])
    }

    /// Abdominales completos: de acostado a sentado, los pies plantados y los brazos cruzados sobre el pecho.
    static func abdominalCompleto(arriba: Bool) -> Fase {
        var m = Maniqui()
        if arriba {
            m.tronco(cadera: [0, 0.10, 0], inclinacion: -28, lumbar: 10, toracica: 12, cuello: 4)
        } else {
            m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, cuello: 2)
        }
        m.piernas(.objetivo([0.46, Proporciones.tobillo, 0.15], polo: [0.2, 1, 0.2]), pie: .plano(abierto: 8))
        m.brazo(.derecho, .objetivo(m.punto(en: .torax, [0.16, 0.21, -0.12]), polo: m.direccion(en: .torax, [0.2, -1, 0.6])))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .torax, [0.22, 0.15, 0.12]), polo: m.direccion(en: .torax, [0.2, -1, -0.6])))
        return Fase(maniqui: m, equipo: [])
    }
}
