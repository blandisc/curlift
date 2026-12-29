import simd

/// Tanda 6 de la biblioteca ampliada (Free Exercise DB): pecho y hombro. Casi todos parten de una postura ya hecha (el press
/// en banco, las aperturas, la polea, la elevación lateral) y cambian lo que se ve distinto: el agarre, el equipo, un brazo
/// o el ángulo del banco.
extension Ejercicios {
    static let tanda6: [Ejercicio] = [
        // Pecho
        Ejercicio(id: "wide-grip-bench-press", nombre: "Press banca con agarre abierto", grupo: .pecho,
                  inicio: pressBarraAbierto(abajo: false), final: pressBarraAbierto(abajo: true)),
        Ejercicio(id: "smith-decline-press", nombre: "Press declinado en Smith", grupo: .pecho,
                  inicio: pressBarra(angulo: -18, abajo: false, smith: true),
                  final: pressBarra(angulo: -18, abajo: true, smith: true)),
        Ejercicio(id: "decline-machine-press", nombre: "Press declinado en máquina", grupo: .pecho,
                  inicio: pressMaquinaDeclinado(extendido: false), final: pressMaquinaDeclinado(extendido: true)),
        Ejercicio(id: "incline-cable-press", nombre: "Press inclinado en polea", grupo: .pecho,
                  inicio: pressInclinadoPolea(arriba: false), final: pressInclinadoPolea(arriba: true)),
        Ejercicio(id: "decline-db-fly", nombre: "Aperturas declinadas", grupo: .pecho,
                  inicio: aperturas(angulo: -18, abiertas: false), final: aperturas(angulo: -18, abiertas: true)),
        Ejercicio(id: "single-arm-cable-fly", nombre: "Apertura en polea a un brazo", grupo: .pecho,
                  inicio: aperturaPoleaUnBrazo(junta: false), final: aperturaPoleaUnBrazo(junta: true)),
        Ejercicio(id: "flat-cable-fly", nombre: "Aperturas en polea en banco plano", grupo: .pecho,
                  inicio: aperturasPoleaPlano(abiertas: false), final: aperturasPoleaPlano(abiertas: true)),
        Ejercicio(id: "neutral-grip-db-press", nombre: "Press con mancuernas con agarre neutro", grupo: .pecho,
                  inicio: pressNeutro(angulo: 0, abajo: false), final: pressNeutro(angulo: 0, abajo: true)),
        Ejercicio(id: "incline-neutral-db-press", nombre: "Press inclinado con agarre neutro", grupo: .pecho,
                  inicio: pressNeutro(angulo: 38, abajo: false), final: pressNeutro(angulo: 38, abajo: true)),
        Ejercicio(id: "single-arm-db-press", nombre: "Press con mancuerna a un brazo", grupo: .pecho,
                  inicio: pressUnBrazo(abajo: false), final: pressUnBrazo(abajo: true)),
        Ejercicio(id: "db-floor-press", nombre: "Press en el piso con mancuernas", grupo: .pecho,
                  inicio: pressPisoMancuernas(abajo: false), final: pressPisoMancuernas(abajo: true)),
        Ejercicio(id: "plate-press", nombre: "Press Svend", grupo: .pecho,
                  inicio: pressSvend(extendido: false), final: pressSvend(extendido: true)),
        Ejercicio(id: "squeeze-press", nombre: "Press de mancuernas juntas", grupo: .pecho,
                  inicio: pressJuntas(abajo: false), final: pressJuntas(abajo: true)),
        Ejercicio(id: "archer-push-up", nombre: "Lagartijas arquero", grupo: .pecho, foco: [.tronco, .brazos, .piernas],
                  inicio: lagartijaArquero(abajo: false), final: lagartijaArquero(abajo: true)),
        Ejercicio(id: "reverse-grip-bench-press", nombre: "Press banca con agarre supino", grupo: .pecho,
                  inicio: pressBarraSupino(abajo: false), final: pressBarraSupino(abajo: true)),
        Ejercicio(id: "trx-push-up", nombre: "Lagartijas en TRX", grupo: .pecho, foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: lagartijaTRX(abajo: false), final: lagartijaTRX(abajo: true)),

        // Hombro
        Ejercicio(id: "single-arm-db-shoulder-press", nombre: "Press de hombro a un brazo", grupo: .hombro,
                  inicio: pressHombroUnBrazo(arriba: false), final: pressHombroUnBrazo(arriba: true)),
        Ejercicio(id: "behind-neck-press", nombre: "Press tras nuca", grupo: .hombro,
                  inicio: pressTrasNuca(arriba: false), final: pressTrasNuca(arriba: true)),
        Ejercicio(id: "kettlebell-press", nombre: "Press de hombro con pesa rusa", grupo: .hombro,
                  inicio: pressPesaRusa(arriba: false), final: pressPesaRusa(arriba: true)),
        Ejercicio(id: "seated-lateral-raise", nombre: "Elevaciones laterales sentado", grupo: .hombro,
                  inicio: elevacionLateralSentado(arriba: false), final: elevacionLateralSentado(arriba: true)),
        Ejercicio(id: "leaning-lateral-raise", nombre: "Elevaciones laterales inclinado", grupo: .hombro,
                  inicio: elevacionLateralInclinado(arriba: false), final: elevacionLateralInclinado(arriba: true)),
        Ejercicio(id: "band-lateral-raise", nombre: "Elevaciones laterales con banda", grupo: .hombro,
                  inicio: elevacionLateralBanda(arriba: false), final: elevacionLateralBanda(arriba: true)),
        Ejercicio(id: "plate-front-raise", nombre: "Elevaciones frontales con disco", grupo: .hombro,
                  inicio: elevacionFrontalDisco(arriba: false), final: elevacionFrontalDisco(arriba: true)),
        Ejercicio(id: "incline-rear-delt-fly", nombre: "Pájaros en banco inclinado", grupo: .hombro,
                  inicio: pajarosBanco(abiertos: false), final: pajarosBanco(abiertos: true)),
        Ejercicio(id: "band-external-rotation", nombre: "Rotación externa con banda", grupo: .hombro,
                  inicio: rotacionBanda(afuera: false), final: rotacionBanda(afuera: true)),
        Ejercicio(id: "cable-internal-rotation", nombre: "Rotación interna en polea", grupo: .hombro,
                  inicio: rotacionInterna(adentro: false), final: rotacionInterna(adentro: true)),
        Ejercicio(id: "handstand-push-up", nombre: "Lagartijas en parada de manos", grupo: .hombro,
                  foco: [.tronco, .brazos, .muslos],
                  inicio: paradaDeManos(abajo: false), final: paradaDeManos(abajo: true)),
        Ejercicio(id: "cable-upright-row", nombre: "Remo al mentón en polea", grupo: .hombro,
                  inicio: remoMentonPolea(arriba: false), final: remoMentonPolea(arriba: true)),
        Ejercicio(id: "neutral-grip-shoulder-press", nombre: "Press de hombro con agarre neutro", grupo: .hombro,
                  inicio: pressHombroNeutro(arriba: false), final: pressHombroNeutro(arriba: true)),
        Ejercicio(id: "band-face-pull", nombre: "Face pull con banda", grupo: .hombro,
                  inicio: facePullBanda(jalado: false), final: facePullBanda(jalado: true)),
        Ejercicio(id: "band-shoulder-press", nombre: "Press de hombro con banda", grupo: .hombro,
                  inicio: pressHombroBanda(arriba: false), final: pressHombroBanda(arriba: true)),
        Ejercicio(id: "z-press", nombre: "Press Z", grupo: .hombro, foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: pressZ(arriba: false), final: pressZ(arriba: true)),
        Ejercicio(id: "cuban-press", nombre: "Press cubano", grupo: .hombro,
                  inicio: pressCubano(girado: false), final: pressCubano(girado: true)),
        Ejercicio(id: "turkish-get-up", nombre: "Levantamiento turco", grupo: .hombro,
                  foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: levantamientoTurco(dePie: false), final: levantamientoTurco(dePie: true)),
    ]

    // MARK: - Pecho

    /// Press banca con agarre abierto: las manos bastante más afuera que en el normal; arriba los brazos en V.
    static func pressBarraAbierto(abajo: Bool) -> Fase {
        var m = Maniqui()
        var equipo = sobreBanco(&m, angulo: 0)
        let agarre: Float = 0.52
        let h = m.punto(en: .hombroD)
        let barra: V3 = abajo ? m.punto(en: .torax, [0.125, 0.12, 0]) + [0, 0.016, 0]
            : [h.x + 0.04, h.y + (0.585 * 0.585 - 0.04 * 0.04 - (agarre - h.z) * (agarre - h.z)).squareRoot() - 0.01, 0]
        m.brazos(.objetivo(barra + [0, 0, agarre], polo: [0.2, -0.45, 1]))
        equipo.append(.barra(centro: barra))
        return Fase(maniqui: m, equipo: equipo, giro: 180)
    }

    /// Press banca con agarre supino: como el cerrado (codos pegados) pero con las palmas hacia la cara.
    static func pressBarraSupino(abajo: Bool) -> Fase {
        var f = pressBarra(angulo: 0, abajo: abajo, agarre: 0.30)
        f.maniqui.girarPalma(.derecho, -150)
        f.maniqui.girarPalma(.izquierdo, -150)
        return f
    }

    /// Press declinado en máquina: sentado recto; las manijas salen a la altura del pecho bajo y empujan al frente y
    /// hacia abajo.
    static func pressMaquinaDeclinado(extendido: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.46, 0)
        m.sentado(asiento: asiento, respaldo: 10, cuello: 2)
        let h = m.punto(en: .hombroD)
        let mano: V3 = extendido ? h + simd_normalize(V3(1, -0.55, 0)) * 0.55 + [0, 0, 0.0]
            : m.punto(en: .torax, [0.16, 0.10, 0.30])
        m.brazos(.objetivo(mano, polo: extendido ? [-0.2, -1, 0.5] : m.direccion(en: .torax, [-0.6, -0.6, 0.6])))
        let pivote = V3(-0.30, 1.75, 0.44)
        var equipo = Maquinas.asiento(asiento, respaldo: 10, alto: 0.72)
        equipo += Maquinas.columna(x: -0.62, alto: 1.85)
        let manoD = m.palma(.derecho), manoI = m.palma(.izquierdo)
        equipo += Maquinas.palanca(pivote: pivote, mano: manoD + [0, 0, 0.07], mango: [0, 1, 0.2])
        equipo += Maquinas.palanca(pivote: espejo(pivote), mano: manoI - [0, 0, 0.07], mango: [0, 1, -0.2])
        equipo.append(.caja(tam: [0.12, 0.12, 1.0], centro: [pivote.x, pivote.y, 0]))
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Las dos poleas bajas a los lados del banco, con su estribo en cada mano.
    static func poleasALosLados(_ m: Maniqui, x: Float, eje: V3) -> [Equipo] {
        let rueda = V3(x, 0.20, 1.05)
        var equipo: [Equipo] = []
        for (p, r, e) in [(m.palma(.derecho), rueda, eje), (m.palma(.izquierdo), espejo(rueda), espejo(eje))] {
            equipo += Maquinas.polea(r, enganche: p + simd_normalize(r - p) * 0.09, agarre: .estribo(eje: e), manos: [p])
        }
        return equipo
    }

    /// Press inclinado en polea: el banco a 38° entre dos poleas bajas; las manos suben del pecho como en el press.
    static func pressInclinadoPolea(arriba: Bool) -> Fase {
        var m = Maniqui()
        let banco = sobreBanco(&m, angulo: 38)
        if arriba {
            m.brazos(.objetivo(m.punto(en: .torax, [0.595, 0.245, 0.13]), polo: m.direccion(en: .torax, [-0.2, -0.3, 1])))
        } else {
            m.brazos(.objetivo(m.punto(en: .torax, [0.10, 0.21, 0.33]), polo: m.direccion(en: .torax, [-0.9, -0.35, 0.8])))
        }
        let h = m.punto(en: .hombroD)
        return Fase(maniqui: m, equipo: banco + poleasALosLados(m, x: h.x, eje: m.direccion(en: .munecaD, [0, 0, 1])))
    }

    /// Aperturas en polea en banco plano: acostado entre dos poleas bajas; los brazos abren a la altura del pecho.
    static func aperturasPoleaPlano(abiertas: Bool) -> Fase {
        var m = Maniqui()
        let banco = sobreBanco(&m, angulo: 0)
        if abiertas {
            m.brazos(.objetivo(m.punto(en: .torax, [0.10, 0.20, 0.64]), polo: m.direccion(en: .torax, [-0.45, -0.3, 0.6])))
        } else {
            m.brazos(.objetivo(m.punto(en: .torax, [0.58, 0.20, 0.08]), polo: m.direccion(en: .torax, [0, -0.2, 1])))
        }
        let h = m.punto(en: .hombroD)
        return Fase(maniqui: m, equipo: banco + poleasALosLados(m, x: h.x, eje: m.direccion(en: .torax, [0, 1, 0])), giro: 180)
    }

    /// Apertura en polea a un brazo: de lado a la polea (a la derecha, a la altura del pecho); la mano derecha va en arco
    /// hasta el centro del pecho. La izquierda en la cintura.
    static func aperturaPoleaUnBrazo(junta: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: 6, cuello: -4, pies: 0.17, rodillas: 0.03)
        let h = m.punto(en: .hombroD)
        let mano: V3 = junta ? [h.x + 0.45, h.y - 0.08, 0.02] : [h.x + 0.0, h.y - 0.04, 0.68]
        m.brazo(.derecho, .objetivo(mano, polo: [-0.4, -0.6, 0.6]))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cadera, [0.06, 0.05, -0.20]), polo: [-0.6, 0, -1]))
        let rueda = V3(-0.10, h.y, 1.20)
        let p = m.palma(.derecho)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: p + simd_normalize(rueda - p) * 0.09,
                                                       agarre: .estribo(eje: [0, 1, 0]), manos: [p]), giro: 20)
    }

    /// Press con agarre neutro (plano o inclinado): los codos cerca del cuerpo y el mango a lo largo del tronco.
    static func pressNeutro(angulo: Float, abajo: Bool) -> Fase {
        var m = Maniqui()
        let banco = sobreBanco(&m, angulo: angulo)
        if abajo {
            m.brazos(.objetivo(m.punto(en: .torax, [0.12, 0.17, 0.27]), polo: m.direccion(en: .torax, [-0.9, -0.7, 0.35])))
        } else {
            m.brazos(.objetivo(m.punto(en: .torax, [0.595, 0.20, 0.13]), polo: m.direccion(en: .torax, [-0.2, -0.8, 0.5])))
        }
        return Fase(maniqui: m, equipo: banco + m.mancuernas(eje: m.direccion(en: .torax, [0, 1, 0])))
    }

    /// Press con mancuerna a un brazo: solo el derecho empuja; la mano izquierda descansa en el pecho.
    static func pressUnBrazo(abajo: Bool) -> Fase {
        var m = Maniqui()
        let banco = sobreBanco(&m, angulo: 0)
        if abajo {
            m.brazo(.derecho, .objetivo(m.punto(en: .torax, [0.10, 0.21, 0.33]), polo: m.direccion(en: .torax, [-0.9, -0.35, 0.8])))
        } else {
            m.brazo(.derecho, .objetivo(m.punto(en: .torax, [0.595, 0.245, 0.13]), polo: m.direccion(en: .torax, [-0.2, -0.3, 1])))
        }
        m.brazo(.izquierdo, .objetivo(m.punto(en: .torax, [0.15, 0.12, -0.05]), polo: m.direccion(en: .torax, [-0.3, -0.5, -1])))
        return Fase(maniqui: m, equipo: banco + [.mancuerna(centro: m.palma(.derecho), eje: m.direccion(en: .munecaD, [0, 0, 1]))])
    }

    /// Press en el piso con mancuernas: acostado con las rodillas dobladas; abajo los brazos tocan el piso.
    static func pressPisoMancuernas(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.acostado(sobre: 0, x: 0.30, pies: [0.76, Proporciones.tobillo, 0.18])
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.10, 0.30, 0.42] : [h.x + 0.04, h.y + 0.56, 0.14]
        m.brazos(.objetivo(mano, polo: abajo ? [0.4, -1, 1] : [0.2, -0.4, 1]))
        return Fase(maniqui: m, equipo: m.mancuernasEnLaMano())
    }

    /// Press Svend: de pie, el disco apretado entre las palmas frente al pecho; empuja al frente.
    static func pressSvend(extendido: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 2, cuello: -2, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let mano: V3 = extendido ? [h.x + 0.56, h.y - 0.08, 0.035] : [h.x + 0.20, h.y - 0.12, 0.035]
        m.brazos(.objetivo(mano, polo: [-0.3, -1, 0.6]))
        m.girarPalma(.derecho, -80)
        m.girarPalma(.izquierdo, -80)
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [.disco(centro: c, eje: [0, 0, 1], radio: 0.12)])
    }

    /// Press de mancuernas juntas: las dos mancuernas pegadas sobre el pecho, con el mango a lo largo del cuerpo.
    static func pressJuntas(abajo: Bool) -> Fase {
        var m = Maniqui()
        let banco = sobreBanco(&m, angulo: 0)
        if abajo {
            m.brazos(.objetivo(m.punto(en: .torax, [0.20, 0.16, 0.06]), polo: m.direccion(en: .torax, [-0.6, -0.4, 1])))
        } else {
            m.brazos(.objetivo(m.punto(en: .torax, [0.60, 0.16, 0.06]), polo: m.direccion(en: .torax, [-0.2, -0.5, 1])))
        }
        return Fase(maniqui: m, equipo: banco + m.mancuernas(eje: m.direccion(en: .torax, [0, 1, 0])), giro: 180)
    }

    /// Lagartijas arquero: las manos muy abiertas; abajo el pecho baja hacia la mano derecha con ese codo doblado y
    /// el brazo izquierdo estirado de lado.
    static func lagartijaArquero(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.plancha(hombros: abajo ? 0.30 : 0.58, manosX: 0.30, pies: 0.10)
        if abajo {
            m.brazo(.derecho, .objetivo([0.30, 0.035, 0.42], polo: [-0.6, 1, 0.5]), muneca: Maniqui.munecaEnElPiso)
            m.brazo(.izquierdo, .objetivo([0.30, 0.035, -0.62], polo: [-1, 0, -0.2]), muneca: Maniqui.munecaEnElPiso)
        } else {
            m.brazos(.objetivo([0.30, 0.035, 0.52], polo: [-0.6, 0, 1]), muneca: Maniqui.munecaEnElPiso)
        }
        return Fase(maniqui: m, equipo: [], giro: -25)
    }

    /// Lagartijas en TRX: el cuerpo inclinado al frente colgado de las manijas; las correas bajan de un anclaje alto
    /// detrás.
    static func lagartijaTRX(abajo: Bool) -> Fase {
        var m = Maniqui()
        // Cuerpo recto a ~40° del piso, apoyado en las puntas.
        let tobillo = V3(-0.95, Proporciones.tobillo + 0.03, 0)
        let ang: Float = abajo ? 0.62 : 0.78
        let dir = V3(cos(ang), sin(ang), 0)
        let cadera = tobillo + dir * 0.905
        m.tronco(cadera: cadera, inclinacion: 90 - ang * 180 / .pi, cuello: -10)
        m.piernas(.objetivo([tobillo.x, tobillo.y, 0.10], polo: [0, -1, 0.1]), pie: .angulo(40))
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.05, h.y - 0.05, 0.34] : [h.x + 0.20, h.y - 0.50, 0.20]
        m.brazos(.objetivo(mano, polo: abajo ? [-0.6, 0.5, 1] : [-0.6, 0, 1]))
        let ancla = V3(-1.30, 2.30, 0)
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        return Fase(maniqui: m, equipo: [
            .banda(puntos: [ancla, d + [0, 0.05, 0]], radio: 0.014), .banda(puntos: [ancla, i + [0, 0.05, 0]], radio: 0.014),
            .agarre(.estribo(eje: [0, 0, 1]), manos: [d, i]),
        ], giro: 15)
    }

    // MARK: - Hombro

    /// Press de hombro a un brazo, de pie: la mancuerna del hombro arriba; la mano izquierda en la cintura.
    static func pressHombroUnBrazo(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 0, lumbar: -2, cuello: 2, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x + 0.03, h.y + 0.58, 0.10] : [h.x + 0.08, h.y + 0.10, 0.30]
        m.brazo(.derecho, .objetivo(mano, polo: arriba ? [0, -0.2, 1] : [-0.1, -1, 0.5]))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cadera, [0.06, 0.05, -0.20]), polo: [-0.6, 0, -1]))
        return Fase(maniqui: m, equipo: [.mancuerna(centro: m.palma(.derecho), eje: [0, 0, 1])])
    }

    /// Press tras nuca: abajo la barra en los trapecios detrás de la cabeza; arriba, los brazos rectos.
    static func pressTrasNuca(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: arriba ? 0 : 4, lumbar: -2, cuello: arriba ? 4 : 10, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let barra: V3 = arriba ? [h.x - 0.06, h.y + 0.56, 0] : [h.x - 0.10, h.y + 0.10, 0]
        m.brazos(.objetivo(barra + [0, 0, 0.34], polo: arriba ? [-0.2, -0.3, 1] : [-0.2, -1, 0.6]))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)], giro: -20)
    }

    /// Press con pesa rusa: la pesa en el hombro con la bola sobre el antebrazo; arriba, el brazo recto.
    static func pressPesaRusa(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 0, lumbar: -2, cuello: 2, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x + 0.02, h.y + 0.58, 0.08] : [h.x + 0.16, h.y + 0.02, 0.10]
        m.brazo(.derecho, .objetivo(mano, polo: arriba ? [0, -0.2, 1] : [0.2, -1, 0.2]))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cadera, [0.06, 0.05, -0.20]), polo: [-0.6, 0, -1]))
        let p = m.palma(.derecho)
        let atras: V3 = arriba ? [-0.07, 0.02, 0.0] : [-0.05, -0.02, 0.07]
        return Fase(maniqui: m, equipo: [.kettlebell(centro: p + atras, arriba: simd_normalize(-atras))])
    }

    /// Elevaciones laterales sentado en la orilla del banco.
    static func elevacionLateralSentado(arriba: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.02, 0.46, 0)
        m.sentado(asiento: asiento, respaldo: -2, cuello: -2)
        if arriba {
            m.brazos(.angulos(flexion: 14, abduccion: 84, rotacion: 0, doblez: 16))
        } else {
            m.brazos(.angulos(flexion: 6, abduccion: 16, rotacion: 0, doblez: 14))
        }
        return Fase(maniqui: m, equipo: [.banco(desde: -0.80, hasta: 0.12, altura: 0.46)] + m.mancuernas(eje: [1, 0, 0]))
    }

    /// Elevación lateral inclinado: la mano izquierda en un poste y el cuerpo inclinado hacia la derecha; sube el brazo
    /// derecho.
    static func elevacionLateralInclinado(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.01, inclinacion: 2, cuello: -2, pies: 0.12)
        m.inclinarDeLado(lumbar: 7, toracica: 5)
        if arriba {
            m.brazo(.derecho, .angulos(flexion: 12, abduccion: 80, rotacion: 0, doblez: 14))
        } else {
            m.brazo(.derecho, .angulos(flexion: 6, abduccion: 4, rotacion: 0, doblez: 12))
        }
        let poste = V3(0.05, 0, -0.62)
        m.brazo(.izquierdo, .objetivo([poste.x, 1.12, poste.z + 0.04], polo: [-0.3, -1, -0.3]))
        return Fase(maniqui: m, equipo: [.tubo(de: poste, a: poste + [0, 1.9, 0], radio: 0.03),
                                         .caja(tam: [0.30, 0.04, 0.30], centro: [poste.x, 0.02, poste.z]),
                                         .mancuerna(centro: m.palma(.derecho), eje: [1, 0, 0])])
    }

    /// Elevaciones laterales con banda: la banda sale de debajo de los pies a cada mano.
    static func elevacionLateralBanda(arriba: Bool) -> Fase {
        var f = elevacionLateral(arriba: arriba)
        let m = f.maniqui
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let pieD = m.punto(en: .tobilloD) + [0.06, -0.06, 0], pieI = m.punto(en: .tobilloI) + [0.06, -0.06, 0]
        f.equipo = [.banda(puntos: [d, pieD, pieI, i], radio: 0.011)]
        return f
    }

    /// Elevación frontal con disco: las dos manos a los lados de un disco que sube de los muslos a los ojos.
    static func elevacionFrontalDisco(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 2, cuello: -2, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x + 0.56, h.y + 0.10, 0.17] : [h.x + 0.16, h.y - 0.54, 0.17]
        m.brazos(.objetivo(mano, polo: arriba ? [0, -1, 1] : [-0.4, 0, 1]))
        m.girarPalma(.derecho, -70)
        m.girarPalma(.izquierdo, -70)
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2 + [0.03, 0, 0]
        return Fase(maniqui: m, equipo: [.disco(centro: c, eje: [1, 0, 0], radio: 0.18)])
    }

    /// Pájaros en banco inclinado: el pecho en el respaldo; los brazos abren de colgar a la altura de los hombros.
    static func pajarosBanco(abiertos: Bool) -> Fase {
        var m = Maniqui()
        let equipo = pechoEnBanco(&m, inclinacion: 52)
        let h = m.punto(en: .hombroD)
        let mano: V3 = abiertos ? [h.x + 0.03, h.y - 0.04, h.z + 0.54] : [h.x + 0.06, h.y - 0.56, h.z - 0.04]
        m.brazos(.objetivo(mano, polo: abiertos ? [-0.2, 1, 0.2] : [-0.4, 0.2, 1]))
        return Fase(maniqui: m, equipo: equipo + m.mancuernas(eje: [1, 0, 0]), giro: -35)
    }

    /// El codo derecho pegado al costado a 90° (rotación externa o interna). `haciaAfuera`: el antebrazo apunta afuera;
    /// si no, cruza el abdomen.
    static func rotacionCodoPegado(haciaAfuera: Bool) -> Maniqui {
        var m = Maniqui()
        m.dePie(x: -0.015, cuello: 0, pies: 0.16)
        let h = m.punto(en: .hombroD)
        let codo = h + [0.03, -Proporciones.brazo, 0.03]
        let dir: V3 = haciaAfuera ? simd_normalize([0.25, 0, 0.97]) : simd_normalize([0.55, 0, -0.84])
        m.brazo(.derecho, .objetivo(codo + dir * 0.315, polo: [-0.3, -1, 0.15]))
        m.brazo(.izquierdo, .angulos(flexion: 2, abduccion: 8, rotacion: 0, doblez: 10))
        return m
    }

    /// Rotación externa con banda: la banda amarrada a un poste del lado izquierdo, a la altura del codo.
    static func rotacionBanda(afuera: Bool) -> Fase {
        let m = rotacionCodoPegado(haciaAfuera: afuera)
        let p = m.palma(.derecho)
        let poste = V3(0.30, 0, -0.85)
        return Fase(maniqui: m, equipo: [.tubo(de: poste, a: poste + [0, 1.6, 0], radio: 0.03),
                                         .banda(puntos: [[poste.x, p.y, poste.z + 0.03], p], radio: 0.012)], giro: -35)
    }

    /// Rotación interna en polea: la polea del lado derecho; el antebrazo va de afuera hacia el abdomen.
    static func rotacionInterna(adentro: Bool) -> Fase {
        let m = rotacionCodoPegado(haciaAfuera: !adentro)
        let p = m.palma(.derecho)
        let rueda = V3(0.30, p.y, 0.95)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1),
                                         .cable(desde: rueda, hasta: p + simd_normalize(rueda - p) * 0.08),
                                         .agarre(.estribo(eje: [0, 1, 0]), manos: [p])], giro: -75)
    }

    /// Lagartijas en parada de manos: de cabeza con los talones en la pared; la cabeza baja hacia el piso.
    static func paradaDeManos(abajo: Bool) -> Fase {
        var m = Maniqui()
        let alto: Float = abajo ? 1.34 : 1.60
        m.tronco(cadera: [-0.10, alto, 0], inclinacion: 176, cuello: -24)
        m.piernas(.angulos(flexion: -4, abduccion: 3, doblez: 4), pie: .angulo(10))
        m.brazos(.objetivo([0.06, 0.035, 0.27], polo: abajo ? [0.6, 0.4, 1] : [0.3, 0, 1]), muneca: Maniqui.munecaEnElPiso)
        return Fase(maniqui: m, equipo: [.caja(tam: [0.06, 2.4, 1.4], centro: [-0.30, 1.2, 0], chaflan: 0.01)], giro: 205)
    }

    /// Remo al mentón en polea: la barra corta del cable bajo sube pegada al cuerpo hasta el pecho alto.
    static func remoMentonPolea(arriba: Bool) -> Fase {
        var f = remoMenton(arriba: arriba)
        let m = f.maniqui
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let c = (manos[0] + manos[1]) / 2
        f.equipo = Maquinas.polea([0.62, 0.16, 0], enganche: c, agarre: .barra(largo: 0.50), manos: manos, haciaX: -1)
        return f
    }

    /// Press de hombro con agarre neutro: sentado, los codos al frente y el mango de adelante hacia atrás.
    static func pressHombroNeutro(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.sentado(asiento: [0.06, 0.45, 0], respaldo: 10, cuello: 4, pies: [0.55, Proporciones.tobillo, 0.22])
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x + 0.05, h.y + 0.58, 0.10] : [h.x + 0.14, h.y + 0.10, 0.22]
        m.brazos(.objetivo(mano, polo: arriba ? [0.4, -0.2, 1] : [1, -1, 0.35]))
        return Fase(maniqui: m, equipo: [.bancoInclinado(bisagra: [0.0, 0.45, 0], angulo: 80, largoRespaldo: 0.78)]
                    + m.mancuernas(eje: [1, 0, 0]))
    }

    /// Face pull con banda: la banda amarrada a un poste al frente, a la altura de la cara.
    static func facePullBanda(jalado: Bool) -> Fase {
        var f = facePull(jalado: jalado)
        let m = f.maniqui
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let poste = V3(1.05, 0, 0)
        let nudo = V3(poste.x - 0.03, 1.62, 0)
        f.equipo = [.tubo(de: poste, a: poste + [0, 1.9, 0], radio: 0.03),
                    .caja(tam: [0.30, 0.04, 0.30], centro: [poste.x, 0.02, 0]),
                    .banda(puntos: [d, nudo, i], radio: 0.012)]
        return f
    }

    /// Press de hombro con banda: de pie sobre la banda; sale de los pies a cada mano.
    static func pressHombroBanda(arriba: Bool) -> Fase {
        var f = pressHombroDePie(arriba: arriba)
        let m = f.maniqui
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let pieD = m.punto(en: .tobilloD) + [0.06, -0.06, 0], pieI = m.punto(en: .tobilloI) + [0.06, -0.06, 0]
        f.equipo = [.banda(puntos: [d, pieD, pieI, i], radio: 0.011)]
        return f
    }

    /// Press Z: sentado en el piso con las piernas estiradas; la barra sube de la barbilla a los brazos rectos.
    static func pressZ(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.10, 0.10, 0], inclinacion: 0, lumbar: 2, cuello: arriba ? 4 : -2)
        m.piernas(.objetivo([0.80, 0.07, 0.20], polo: [0, 1, 0.1]), pie: .angulo(-10))
        let h = m.punto(en: .hombroD)
        let barra: V3 = arriba ? [h.x + 0.01, h.y + 0.585, 0] : m.punto(en: .torax, [0.17, 0.262, 0])
        m.brazos(.objetivo(barra + [0, 0, 0.265], polo: arriba ? [0.25, 0, 1] : [1, -1.1, 0.4]))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Press cubano: los codos a la altura de los hombros con los antebrazos colgando; luego giran hacia arriba.
    static func pressCubano(girado: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 0, cuello: 0, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let codo = h + [0.02, -0.02, Proporciones.brazo]
        let mano: V3 = girado ? codo + [0.02, 0.30, 0] : codo + [0.08, -0.30, -0.02]
        m.brazos(.objetivo(mano, polo: [-0.3, 0, 1]))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [1, 0, 0]), giro: -20)
    }

    /// Levantamiento turco: al principio acostado con la pesa arriba en la mano derecha y esa rodilla doblada; al final
    /// de pie con la pesa arriba.
    static func levantamientoTurco(dePie: Bool) -> Fase {
        var m = Maniqui()
        if dePie {
            m.dePie(inclinacion: 0, cuello: 4, pies: 0.15)
            m.brazo(.derecho, .angulos(flexion: 172, abduccion: 8, rotacion: 0, doblez: 2))
            m.brazo(.izquierdo, .angulos(flexion: 4, abduccion: 10, rotacion: 0, doblez: 10))
        } else {
            m.acostado(sobre: 0, x: 0.25)
            m.pierna(.derecho, .objetivo([0.68, Proporciones.tobillo, 0.22], polo: [0.25, 1, 0.45]), pie: .plano(abierto: 10))
            m.pierna(.izquierdo, .angulos(flexion: -84, abduccion: 20, doblez: 4), pie: .angulo(20))
            let h = m.punto(en: .hombroD)
            m.brazo(.derecho, .objetivo([h.x + 0.02, h.y + 0.60, h.z], polo: [0.3, 0, 1]))
            m.brazo(.izquierdo, .objetivo([h.x + 0.30, 0.035, -0.55], polo: [0, 1, -0.4]))
        }
        let p = m.palma(.derecho)
        return Fase(maniqui: m, equipo: [.kettlebell(centro: p + [-0.04, 0.09, 0.02], arriba: [0.4, -1, 0])], giro: dePie ? -15 : 160)
    }
}
