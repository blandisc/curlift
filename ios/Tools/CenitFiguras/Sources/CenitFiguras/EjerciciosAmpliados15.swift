import simd

/// Tanda 15 de la biblioteca ampliada: variantes de agarre y postura de pecho,
/// espalda, hombro, bíceps y tríceps. Casi todas parten de la postura del movimiento base (el press banca, el jalón, el peso
/// muerto, el press francés…) y cambian lo que distingue a la variante: el ancho de las manos, el ángulo del banco, un brazo
/// a la vez, la cuerda en lugar de la barra, de rodillas o de lado.
extension Ejercicios {
    static let tanda15: [Ejercicio] = [
        // Pecho
        Ejercicio(id: "pause-bench-press", nombre: "Press banca con pausa", grupo: .pecho,
                  inicio: pressBarra(angulo: 0, abajo: false), final: pressBarra(angulo: 0, abajo: true)),
        Ejercicio(id: "feet-up-bench-press", nombre: "Press banca con pies arriba", grupo: .pecho,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: pressPiesArriba(abajo: false), final: pressPiesArriba(abajo: true)),
        Ejercicio(id: "low-incline-db-press", nombre: "Press inclinado bajo con mancuernas", grupo: .pecho,
                  inicio: pressMancuernas(angulo: 18, abajo: true), final: pressMancuernas(angulo: 18, abajo: false)),
        Ejercicio(id: "single-arm-incline-db-press", nombre: "Press inclinado a un brazo con mancuerna", grupo: .pecho,
                  inicio: pressInclinadoUnBrazo(abajo: true), final: pressInclinadoUnBrazo(abajo: false)),
        Ejercicio(id: "alternating-db-bench-press", nombre: "Press banca alterno con mancuernas", grupo: .pecho,
                  inicio: pressMancuernasAlterno(abajo: false), final: pressMancuernasAlterno(abajo: true)),
        Ejercicio(id: "single-arm-machine-chest-press", nombre: "Press en máquina a un brazo", grupo: .pecho,
                  inicio: pressMaquinaUnBrazo(extendido: false), final: pressMaquinaUnBrazo(extendido: true)),
        Ejercicio(id: "single-arm-cable-chest-press", nombre: "Press de pecho en polea a un brazo", grupo: .pecho,
                  inicio: pressPoleaUnBrazo(extendido: false), final: pressPoleaUnBrazo(extendido: true)),
        Ejercicio(id: "close-grip-incline-press", nombre: "Press inclinado cerrado con barra", grupo: .pecho,
                  inicio: pressBarra(angulo: 30, abajo: false, agarre: 0.20), final: pressBarra(angulo: 30, abajo: true, agarre: 0.20)),
        // Espalda
        Ejercicio(id: "kneeling-single-arm-pulldown", nombre: "Jalón a un brazo con media rodilla", grupo: .espalda,
                  foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: jalonRodillaUnBrazo(abajo: false), final: jalonRodillaUnBrazo(abajo: true)),
        Ejercicio(id: "rope-straight-arm-pulldown", nombre: "Jalón con brazos rectos con cuerda", grupo: .espalda,
                  inicio: pulloverCuerda(abajo: false), final: pulloverCuerda(abajo: true)),
        Ejercicio(id: "reverse-grip-cable-row", nombre: "Remo en polea baja con agarre supino", grupo: .espalda,
                  inicio: remoPoleaSupino(jalado: false), final: remoPoleaSupino(jalado: true)),
        Ejercicio(id: "wide-grip-barbell-row", nombre: "Remo con barra con agarre abierto", grupo: .espalda,
                  inicio: remoAbierto(arriba: false), final: remoAbierto(arriba: true)),
        Ejercicio(id: "reverse-grip-db-row", nombre: "Remo con mancuernas con agarre supino", grupo: .espalda,
                  inicio: remoMancuernasSupino(arriba: false), final: remoMancuernasSupino(arriba: true)),
        Ejercicio(id: "feet-elevated-inverted-row", nombre: "Remo invertido con pies elevados", grupo: .espalda,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: remoInvertidoPiesElevados(arriba: false), final: remoInvertidoPiesElevados(arriba: true)),
        Ejercicio(id: "snatch-grip-deadlift", nombre: "Peso muerto con agarre de arranque", grupo: .espalda,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: pesoMuertoArranque(arriba: false), final: pesoMuertoArranque(arriba: true)),
        // Hombro
        Ejercicio(id: "side-lying-lateral-raise", nombre: "Elevaciones laterales acostado de lado", grupo: .hombro,
                  inicio: lateralDeLado(arriba: false), final: lateralDeLado(arriba: true)),
        Ejercicio(id: "side-lying-rear-delt-fly", nombre: "Pájaro acostado de lado", grupo: .hombro,
                  inicio: pajaroDeLado(arriba: false), final: pajaroDeLado(arriba: true)),
        Ejercicio(id: "behind-back-cable-lateral-raise", nombre: "Elevaciones laterales en polea por detrás", grupo: .hombro,
                  inicio: lateralPoleaPorDetras(arriba: false), final: lateralPoleaPorDetras(arriba: true)),
        Ejercicio(id: "hammer-front-raise", nombre: "Elevaciones frontales con agarre neutro", grupo: .hombro,
                  inicio: frontalNeutra(arriba: false), final: frontalNeutra(arriba: true)),
        Ejercicio(id: "rope-front-raise", nombre: "Elevaciones frontales con cuerda en polea", grupo: .hombro,
                  inicio: frontalCuerda(arriba: false), final: frontalCuerda(arriba: true)),
        Ejercicio(id: "wide-grip-upright-row", nombre: "Remo al mentón con agarre abierto", grupo: .hombro,
                  inicio: remoMentonAbierto(arriba: false), final: remoMentonAbierto(arriba: true)),
        Ejercicio(id: "rope-upright-row", nombre: "Remo al mentón con cuerda en polea", grupo: .hombro,
                  inicio: remoMentonCuerda(arriba: false), final: remoMentonCuerda(arriba: true)),
        Ejercicio(id: "half-kneeling-landmine-press", nombre: "Press landmine de rodillas a un brazo", grupo: .hombro,
                  foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: landmineRodilla(arriba: false), final: landmineRodilla(arriba: true)),
        // Bíceps
        Ejercicio(id: "wide-grip-barbell-curl", nombre: "Curl con barra agarre abierto", grupo: .brazos,
                  inicio: curlBarraAncho(abduccion: 16, arriba: false), final: curlBarraAncho(abduccion: 16, arriba: true)),
        Ejercicio(id: "close-grip-barbell-curl", nombre: "Curl con barra agarre cerrado", grupo: .brazos,
                  inicio: curlBarraAncho(abduccion: -3, arriba: false), final: curlBarraAncho(abduccion: -3, arriba: true)),
        Ejercicio(id: "ez-bar-cable-curl", nombre: "Curl en polea con barra Z", grupo: .brazos,
                  inicio: curlPoleaBarraZ(arriba: false), final: curlPoleaBarraZ(arriba: true)),
        Ejercicio(id: "hammer-preacher-curl", nombre: "Curl martillo en predicador", grupo: .brazos,
                  inicio: curlPredicadorMartillo(arriba: false), final: curlPredicadorMartillo(arriba: true)),
        Ejercicio(id: "single-arm-high-cable-curl", nombre: "Curl en polea alta a un brazo", grupo: .brazos,
                  inicio: curlPoleaAltaUnBrazo(arriba: false), final: curlPoleaAltaUnBrazo(arriba: true)),
        Ejercicio(id: "ez-bar-spider-curl", nombre: "Curl araña con barra Z", grupo: .brazos,
                  inicio: curlAranaBarraZ(arriba: false), final: curlAranaBarraZ(arriba: true)),
        // Tríceps
        Ejercicio(id: "ez-bar-skull-crusher", nombre: "Press francés con barra Z", grupo: .brazos,
                  inicio: pressFrances(abajo: false), final: pressFrances(abajo: true)),
        Ejercicio(id: "incline-skull-crusher", nombre: "Press francés en banco inclinado", grupo: .brazos,
                  inicio: pressFrancesBanco(angulo: 30, abajo: false), final: pressFrancesBanco(angulo: 30, abajo: true)),
        Ejercicio(id: "decline-skull-crusher", nombre: "Press francés declinado", grupo: .brazos,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: pressFrancesBanco(angulo: -20, abajo: false), final: pressFrancesBanco(angulo: -20, abajo: true)),
        Ejercicio(id: "ez-bar-overhead-extension", nombre: "Extensión de tríceps con barra Z sobre la cabeza", grupo: .brazos,
                  inicio: extensionBarraZArriba(arriba: false), final: extensionBarraZArriba(arriba: true)),
        Ejercicio(id: "tate-press", nombre: "Press Tate", grupo: .brazos,
                  inicio: pressTate(abajo: false), final: pressTate(abajo: true)),
        Ejercicio(id: "cross-body-cable-extension", nombre: "Extensión de tríceps cruzada en polea", grupo: .brazos,
                  inicio: extensionCruzada(extendido: false), final: extensionCruzada(extendido: true)),
        Ejercicio(id: "feet-elevated-bench-dip", nombre: "Fondos en banco con pies elevados", grupo: .brazos,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: fondosBancoPiesElevados(abajo: false), final: fondosBancoPiesElevados(abajo: true)),
        Ejercicio(id: "assisted-dip", nombre: "Fondos asistidos en máquina", grupo: .brazos,
                  foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: fondosAsistidos(abajo: false), final: fondosAsistidos(abajo: true)),
    ]

    // MARK: Pecho

    /// Press banca con las piernas arriba: las rodillas dobladas sobre la cadera y los pies en el aire.
    static func pressPiesArriba(abajo: Bool) -> Fase {
        var f = pressBarra(angulo: 0, abajo: abajo)
        f.maniqui.piernas(.angulos(flexion: 95, abduccion: 6, doblez: 90), pie: .angulo(10))
        return f
    }

    /// Press inclinado con una mancuerna; la otra mano descansa sobre el abdomen.
    static func pressInclinadoUnBrazo(abajo: Bool) -> Fase {
        var m = Maniqui()
        let banco = sobreBanco(&m, angulo: 30)
        if abajo {
            m.brazo(.derecho, .objetivo(m.punto(en: .torax, [0.10, 0.21, 0.33]), polo: m.direccion(en: .torax, [-0.9, -0.35, 0.8])))
        } else {
            m.brazo(.derecho, .objetivo(m.punto(en: .torax, [0.595, 0.245, 0.13]), polo: m.direccion(en: .torax, [-0.2, -0.3, 1])))
        }
        m.brazo(.izquierdo, .objetivo(m.punto(en: .torax, [0.15, 0.12, -0.05]), polo: m.direccion(en: .torax, [-0.3, -0.5, -1])))
        return Fase(maniqui: m, equipo: banco + [.mancuerna(centro: m.palma(.derecho), eje: m.direccion(en: .munecaD, [0, 0, 1]))])
    }

    /// Press plano alterno: arriba las dos; luego baja solo la derecha mientras la izquierda espera arriba.
    static func pressMancuernasAlterno(abajo: Bool) -> Fase {
        var m = Maniqui()
        let banco = sobreBanco(&m, angulo: 0)
        let arriba = m.punto(en: .torax, [0.595, 0.245, 0.13])
        let poloArriba = m.direccion(en: .torax, [-0.2, -0.3, 1])
        if abajo {
            m.brazo(.derecho, .objetivo(m.punto(en: .torax, [0.10, 0.21, 0.33]), polo: m.direccion(en: .torax, [-0.9, -0.35, 0.8])))
        } else {
            m.brazo(.derecho, .objetivo(arriba, polo: poloArriba))
        }
        m.brazo(.izquierdo, .objetivo(espejo(arriba), polo: espejo(poloArriba)))
        return Fase(maniqui: m, equipo: banco + m.mancuernasEnLaMano())
    }

    /// Press en máquina con un brazo; la otra mano sujeta el asiento.
    static func pressMaquinaUnBrazo(extendido: Bool) -> Fase {
        var f = pressMaquina(respaldo: 8, extendido: extendido)
        var m = f.maniqui
        m.brazo(.izquierdo, .objetivo([0.10, 0.60, -0.24], polo: [-1, 0, -0.3]))
        // La palanca izquierda se queda atrás, sin mano.
        let quieta = pressMaquina(respaldo: 8, extendido: false).maniqui.palma(.izquierdo)
        var equipo = Maquinas.asiento([0, 0.46, 0], respaldo: 8, alto: 0.72)
        equipo += Maquinas.columna(x: -0.62, alto: 1.75)
        let pivote = V3(-0.30, 1.62, 0.44)
        equipo += Maquinas.palanca(pivote: pivote, mano: m.palma(.derecho) + [0, 0, 0.07], mango: [0, 1, 0.2])
        equipo += Maquinas.palanca(pivote: espejo(pivote), mano: quieta - [0, 0, 0.07], mango: [0, 1, -0.2])
        equipo.append(.caja(tam: [0.12, 0.12, 1.0], centro: [pivote.x, pivote.y, 0]))
        f.maniqui = m
        f.equipo = equipo
        return f
    }

    /// Press de pecho en polea con un brazo, de pie en zancada corta, la otra mano en la cadera.
    static func pressPoleaUnBrazo(extendido: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.06, 0.92, 0], inclinacion: 10, cuello: -6)
        m.pierna(.izquierdo, .objetivo([0.24, Proporciones.tobillo, -0.13], polo: [1, 0, -0.1]), pie: .plano(abierto: 6))
        m.pierna(.derecho, .objetivo([-0.36, Proporciones.tobillo + 0.03, 0.13], polo: [1, 0, 0.1]), pie: .angulo(24))
        let h = m.punto(en: .hombroD)
        let mano: V3 = extendido ? [h.x + 0.55, h.y - 0.05, 0.08] : m.punto(en: .torax, [0.10, 0.20, 0.30])
        m.brazo(.derecho, .objetivo(mano, polo: extendido ? [-0.2, -1, 0.5] : m.direccion(en: .torax, [-0.9, -0.35, 0.8])))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cadera, [0.06, 0.05, -0.20]), polo: [-0.6, 0, -1]))
        let p = m.palma(.derecho)
        let rueda = V3(-0.58, 1.30, 0.62)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: p + simd_normalize(rueda - p) * 0.09,
                                                       agarre: .estribo(eje: [0, 1, 0]), manos: [p]))
    }

    // MARK: Espalda

    /// De rodillas con una pierna al frente (media rodilla), jalando un estribo de la polea alta con un brazo.
    static func jalonRodillaUnBrazo(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.deRodillas(x: -0.10, inclinacion: abajo ? -4 : 4, cuello: abajo ? -4 : -14)
        let muslo = m.punto(en: .musloI)
        m.pierna(.izquierdo, .objetivo([muslo.x + 0.46, Proporciones.tobillo, -0.13], polo: [1, 1, 0]), pie: .plano(abierto: 4))
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.08, h.y - 0.14, h.z + 0.04] : [h.x + 0.14, h.y + 0.54, h.z - 0.02]
        m.brazo(.derecho, .objetivo(mano, polo: abajo ? [-0.6, -1, 0.4] : [0.2, -0.2, 1]))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .musloI, [0, -0.36, 0]) + [0, 0.06, 0], polo: [-1, 0, -0.4]))
        let p = m.palma(.derecho)
        let rueda = V3(h.x + 0.34, 2.10, h.z)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: -1),
                                         .cable(desde: rueda, hasta: p + [0, 0.09, 0]),
                                         .agarre(.estribo(eje: [1, 0, 0]), manos: [p])])
    }

    /// Jalón con brazos rectos con la cuerda: arriba las manos juntas; abajo se abren a los lados de los muslos.
    static func pulloverCuerda(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.10, inclinacion: 24, cuello: -10, pies: 0.15, rodillas: 0.04)
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.16, h.y - 0.54, 0.26] : h + simd_normalize(V3(0.62, 0.62, 0)) * 0.585 + [0, 0, -0.06]
        m.brazos(.objetivo(mano, polo: [-1, -0.2, 0.6]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let medio = (manos[0] + manos[1]) / 2
        let rueda = V3(0.95, 2.05, 0)
        let nudo = medio + simd_normalize(rueda - medio) * (abajo ? 0.24 : 0.12)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: nudo, agarre: .cuerda(nudo: nudo), manos: manos, haciaX: -1))
    }

    /// Remo en polea baja con barra recta y las palmas hacia arriba: los codos pegados, la barra al ombligo.
    static func remoPoleaSupino(jalado: Bool) -> Fase {
        var f = remoPoleaBaja(jalado: jalado)
        var m = f.maniqui
        let h = m.punto(en: .hombroD)
        let mano: V3 = jalado ? m.punto(en: .torax, [0.19, -0.08, 0.17]) : [h.x + 0.56, h.y - 0.20, 0.17]
        m.brazos(.objetivo(mano, polo: jalado ? [-1, -0.3, 0.2] : [-0.3, -1, 0.3]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let centro = (manos[0] + manos[1]) / 2
        let rueda = V3(0.86, 0.40, 0)
        f.equipo.removeLast(f.equipo.count - 5)
        f.equipo += Maquinas.polea(rueda, enganche: centro, agarre: .barra(largo: 0.56), manos: manos, haciaX: -1)
        f.maniqui = m
        return f
    }

    /// Remo con barra con las manos muy abiertas: la barra sube al pecho bajo y los codos se abren.
    static func remoAbierto(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.bisagra(inclinacion: 62, rodillas: 0.25, pies: 0.15, cuello: -18, cadera: [-0.21, 0.865, 0])
        let barra: V3
        let polo: V3
        if arriba {
            barra = m.punto(en: .torax, [0.16, 0.10, 0])
            polo = [-0.3, 1, 1]
        } else {
            let h = m.punto(en: .hombroD)
            barra = [h.x + 0.03, h.y - 0.55, 0]
            polo = [-0.2, 0.2, 1]
        }
        m.brazos(.objetivo(barra + [0, 0, 0.44], polo: polo))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Remo con dos mancuernas y las palmas al frente: los codos pegados al cuerpo, hacia la cadera.
    static func remoMancuernasSupino(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.bisagra(inclinacion: 50, rodillas: 0.25, pies: 0.15, cuello: -16, cadera: [-0.19, 0.885, 0])
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? m.punto(en: .torax, [0.20, -0.14, 0.20]) : [h.x + 0.06, h.y - 0.575, 0.19]
        m.brazos(.objetivo(mano, polo: arriba ? [-1, 0.5, 0.1] : [-0.4, 0.2, 1]))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [0, 0, 1]))
    }

    /// Remo invertido con los talones sobre un banco: el cuerpo queda casi horizontal.
    static func remoInvertidoPiesElevados(arriba: Bool) -> Fase {
        var m = Maniqui()
        let tobillo = V3(1.00, 0.50, 0)
        let ang: Float = arriba ? 22 : 6
        let dir = V3(-cos(rad(ang)), sin(rad(ang)), 0)
        let cadera = tobillo + dir * 0.905
        m.tronco(cadera: cadera, inclinacion: -(90 - ang), cuello: arriba ? 8 : 2)
        m.piernas(.objetivo([tobillo.x, tobillo.y, 0.12], polo: [0, 1, 0]), pie: .angulo(10))
        let barra = V3(-0.30, 1.00, 0)
        m.brazos(.objetivo(barra + [0, 0, 0.30], polo: arriba ? [1, -0.3, 1] : [0.3, -0.2, 1]))
        return Fase(maniqui: m, equipo: [.rack(x: barra.x - 0.11, gancho: barra.y), .barra(centro: barra),
                                         .banco(desde: 0.80, hasta: 1.30, altura: 0.44)], giro: 180)
    }

    /// Peso muerto con agarre de arranque: las manos casi en los discos y la cadera más abajo.
    static func pesoMuertoArranque(arriba: Bool) -> Fase {
        var m = Maniqui()
        let barra: V3
        let polo: V3
        if arriba {
            m.dePie(x: -0.015, inclinacion: -2, pies: 0.13)
            let h = m.punto(en: .hombroD)
            barra = [h.x + 0.07, h.y - 0.50, 0]
            polo = [-0.4, 0, 1]
        } else {
            m.bisagra(inclinacion: 54, rodillas: 1, pies: 0.15, cuello: -25, cadera: [-0.30, 0.58, 0])
            barra = [0.085, Equipo.radioDisco, 0]
            polo = [-0.5, 0.1, 1]
        }
        m.brazos(.objetivo(barra + [0, 0, 0.56], polo: polo))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    // MARK: Hombro

    /// Sobre un banco, acostado de lado sobre la izquierda; la cadera arriba del banco.
    static func deLadoEnBanco(_ m: inout Maniqui) -> [Equipo] {
        deLadoEnElPiso(&m)
        m.raiz += [0, 0.40, 0]
        let hI = m.punto(en: .hombroI)
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cabeza, [0, 0, -0.12]) + [0.05, -0.02, 0], polo: [0, 1, -0.4]))
        _ = hI
        return [.banco(desde: -0.80, hasta: 0.50)]
    }

    /// Elevación lateral acostado de lado: la mancuerna sube del muslo hasta que el brazo apunta al techo.
    static func lateralDeLado(arriba: Bool) -> Fase {
        var m = Maniqui()
        let banco = deLadoEnBanco(&m)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? h + [0.04, 0.58, 0] : m.punto(en: .musloD, [0, -0.14, 0.06])
        m.brazo(.derecho, .objetivo(mano, polo: [-1, 0.2, 0]))
        return Fase(maniqui: m, equipo: banco + [.mancuerna(centro: m.palma(.derecho), eje: [1, 0, 0])])
    }

    /// Pájaro acostado de lado: la mancuerna empieza frente al pecho, cerca del banco, y sube por detrás del hombro.
    static func pajaroDeLado(arriba: Bool) -> Fase {
        var m = Maniqui()
        let banco = deLadoEnBanco(&m)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? h + [-0.06, 0.57, 0] : h + [0.50, -0.26, 0]
        m.brazo(.derecho, .objetivo(mano, polo: arriba ? [1, 0.2, 0.3] : [0, 1, 0.3]))
        return Fase(maniqui: m, equipo: banco + [.mancuerna(centro: m.palma(.derecho), eje: [0, 0, 1])])
    }

    /// Elevación lateral en polea con el cable por detrás del cuerpo: la polea baja queda atrás del lado izquierdo.
    static func lateralPoleaPorDetras(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.02, inclinacion: 4, cuello: -2, pies: 0.16)
        let h = m.punto(en: .hombroD)
        if arriba {
            m.brazo(.derecho, .angulos(flexion: 4, abduccion: 84, rotacion: 0, doblez: 14))
        } else {
            m.brazo(.derecho, .objetivo([h.x + 0.02, h.y - 0.55, 0.02], polo: [-0.3, 0, 1]))
        }
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cadera, [0.06, 0.05, -0.20]), polo: [-0.6, 0, -1]))
        let rueda = V3(-0.40, 0.18, -0.40)
        let p = m.palma(.derecho)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1),
                                         .cable(desde: rueda, hasta: p + simd_normalize(rueda - p) * 0.09),
                                         .agarre(.estribo(eje: [1, 0, 0]), manos: [p])])
    }

    /// Elevación frontal con las palmas viéndose entre sí (agarre de martillo).
    static func frontalNeutra(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 2, cuello: -2, pies: 0.15)
        m.brazos(.angulos(flexion: arriba ? 86 : 8, abduccion: arriba ? 6 : 6, rotacion: 0, doblez: 8))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: arriba ? [0, 1, 0] : [1, 0, 0]).enumerated().map { i, e in
            if case let .mancuerna(c, _) = e { return .mancuerna(centro: c, eje: arriba ? [0, 1, 0] : [1, 0, 0]) }
            return e
        })
    }

    /// Elevación frontal con la cuerda de la polea baja entre las piernas, de espaldas a la polea.
    static func frontalCuerda(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 2, cuello: -2, pies: 0.17)
        m.brazos(.angulos(flexion: arriba ? 86 : 12, abduccion: 2, rotacion: 0, doblez: 8))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let medio = (manos[0] + manos[1]) / 2
        let rueda = V3(-0.42, 0.16, 0)
        let nudo = medio + simd_normalize(rueda - medio) * 0.14
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1), .cable(desde: rueda, hasta: nudo),
                                         .agarre(.cuerda(nudo: nudo), manos: manos)])
    }

    /// Remo al mentón con las manos más abiertas que los hombros: los codos suben a la altura del hombro.
    static func remoMentonAbierto(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 0, cuello: arriba ? 2 : 0, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let barra: V3 = arriba ? [h.x + 0.12, h.y - 0.10, 0] : [h.x + 0.09, h.y - 0.54, 0]
        m.brazos(.objetivo(barra + [0, 0, 0.30], polo: arriba ? [-0.3, 1, 1] : [-0.3, 0, 1]))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [.barra(centro: c, largo: 1.25, radioDisco: 0.15)])
    }

    /// Remo al mentón con la cuerda en la polea baja: las manos se separan arriba a los lados de la cara.
    static func remoMentonCuerda(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 0, cuello: arriba ? 2 : 0, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x + 0.14, h.y - 0.04, 0.16] : [h.x + 0.10, h.y - 0.56, 0.05]
        m.brazos(.objetivo(mano, polo: arriba ? [-0.4, 1, 1] : [-0.3, 0, 1]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let medio = (manos[0] + manos[1]) / 2
        let rueda = V3(0.62, 0.16, 0)
        let nudo = medio + simd_normalize(rueda - medio) * (arriba ? 0.20 : 0.12)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: nudo, agarre: .cuerda(nudo: nudo), manos: manos, haciaX: -1))
    }

    /// Press landmine con un brazo, con la rodilla del mismo lado en el piso y el otro pie al frente.
    static func landmineRodilla(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.deRodillas(x: -0.10, inclinacion: arriba ? 10 : 4, cuello: -4)
        let muslo = m.punto(en: .musloI)
        m.pierna(.izquierdo, .objetivo([muslo.x + 0.46, Proporciones.tobillo, -0.14], polo: [1, 1, 0]), pie: .plano(abierto: 4))
        let h = m.punto(en: .hombroD)
        let punta: V3 = arriba ? [h.x + 0.44, h.y + 0.30, h.z - 0.10] : [h.x + 0.16, h.y - 0.08, h.z - 0.02]
        m.brazo(.derecho, .objetivo(punta, polo: arriba ? [-0.2, -1, 0.5] : [0.2, -1, 0.4]))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .musloI, [0, -0.36, 0]) + [0, 0.06, 0], polo: [-1, 0, -0.4]))
        let p = m.palma(.derecho)
        return Fase(maniqui: m, equipo: landmine(punta: p, ancla: [1.75, 0.06, 0]))
    }

    // MARK: Bíceps

    /// Curl con barra recta; `abduccion` abre (agarre abierto) o cierra (agarre cerrado) las manos.
    static func curlBarraAncho(abduccion: Float, arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: arriba ? -3 : 0)
        if arriba {
            m.brazos(.angulos(flexion: 16, abduccion: abduccion, rotacion: 0, doblez: 132))
        } else {
            m.brazos(.angulos(flexion: 6, abduccion: abduccion, rotacion: 0, doblez: 14))
        }
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [.barra(centro: c, largo: 1.25, radioDisco: 0.15)])
    }

    /// Curl en polea baja con la barra Z enganchada al cable.
    static func curlPoleaBarraZ(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: arriba ? -3 : 0, pies: 0.15)
        m.brazos(arriba ? .angulos(flexion: 14, abduccion: 4, rotacion: 0, doblez: 128)
                        : .angulos(flexion: 8, abduccion: 4, rotacion: 0, doblez: 14))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let c = (manos[0] + manos[1]) / 2
        let rueda = V3(0.62, 0.16, 0)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: -1),
                                         .cable(desde: rueda, hasta: c + simd_normalize(rueda - c) * 0.03),
                                         .barraZ(centro: c)])
    }

    /// Curl predicador con una mancuerna en agarre de martillo (el mango vertical).
    static func curlPredicadorMartillo(arriba: Bool) -> Fase {
        var f = curlPredicadorMancuerna(arriba: arriba)
        let m = f.maniqui
        f.equipo.removeLast()
        f.equipo.append(.mancuerna(centro: m.palma(.derecho), eje: m.direccion(en: .munecaD, [1, 0, 0])))
        return f
    }

    /// Curl en polea alta con un brazo: el codo a la altura del hombro, la otra mano en la cadera.
    static func curlPoleaAltaUnBrazo(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: 0, pies: 0.16)
        let h = m.punto(en: .hombroD)
        let codo = h + [0.02, 0.02, Proporciones.brazo]
        let mano: V3 = arriba ? codo + [0.04, 0.24, -0.22] : codo + [0.02, 0.01, Proporciones.antebrazo + Proporciones.palma]
        m.brazo(.derecho, .objetivo(mano, polo: [0, -0.4, 1]))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cadera, [0.06, 0.05, -0.20]), polo: [-0.6, 0, -1]))
        let p = m.palma(.derecho)
        let rueda = V3(0.02, 1.62, 1.10)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1), .cable(desde: rueda, hasta: p + simd_normalize(rueda - p) * 0.09),
                                         .agarre(.estribo(eje: [0, 1, 0]), manos: [p])])
    }

    /// Curl araña con la barra Z: el pecho en el respaldo inclinado y los brazos colgando derecho.
    static func curlAranaBarraZ(arriba: Bool) -> Fase {
        var m = Maniqui()
        let equipo = pechoEnBanco(&m, inclinacion: 52)
        let h = m.punto(en: .hombroD)
        let codo = h + [0.03, -Proporciones.brazo, -0.02]
        let mano: V3 = arriba ? codo + simd_normalize(V3(0.75, 0.65, 0)) * 0.32 : codo + [0.0, -0.32, 0]
        m.brazos(.objetivo(mano, polo: [-1, -0.2, 0.2]))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: equipo + [.barraZ(centro: c)])
    }

    // MARK: Tríceps

    /// Press francés con barra Z en un banco inclinado o declinado: los codos fijos, la barra baja detrás de la frente.
    static func pressFrancesBanco(angulo: Float, abajo: Bool) -> Fase {
        var m = Maniqui()
        let banco = sobreBanco(&m, angulo: angulo)
        let h = m.punto(en: .hombroD)
        // A lo largo del tronco hacia la cabeza y perpendicular a él (hacia el techo).
        let haciaCabeza = m.direccion(en: .torax, [0, 1, 0])
        let alTecho = m.direccion(en: .torax, [1, 0, 0])
        let codo = h + simd_normalize(alTecho * 0.92 + haciaCabeza * 0.38) * Proporciones.brazo
        let barra: V3 = abajo ? codo + simd_normalize(haciaCabeza * 0.9 - alTecho * 0.2) * 0.30
                              : h + simd_normalize(alTecho * 0.96 + haciaCabeza * 0.15) * 0.57
        m.brazos(.objetivo(V3(barra.x, barra.y, 0.16), polo: abajo ? haciaCabeza + alTecho : alTecho * 0.4 + haciaCabeza * 0.3))
        let c = V3(barra.x, barra.y, 0)
        return Fase(maniqui: m, equipo: banco + [.barraZ(centro: c)], giro: 180)
    }

    /// Extensión de tríceps sobre la cabeza con barra Z, de pie.
    static func extensionBarraZArriba(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 0, lumbar: -2, cuello: arriba ? 2 : -4, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let c: V3 = arriba ? [h.x - 0.02, h.y + 0.56, 0] : m.punto(en: .cabeza, [-0.16, -0.02, 0])
        m.brazos(.objetivo(c + [0, 0, 0.10], polo: arriba ? [0.2, -0.2, 1] : [0.5, 1, 0.5]))
        let b = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [.barraZ(centro: b)])
    }

    /// Press Tate: acostado, las mancuernas arriba con las palmas a los pies; los codos se abren y las mancuernas
    /// bajan hasta tocar el pecho.
    static func pressTate(abajo: Bool) -> Fase {
        var m = Maniqui()
        let banco = sobreBanco(&m, angulo: 0)
        let mano: V3
        let polo: V3
        if abajo {
            mano = m.punto(en: .torax, [0.20, 0.12, 0.10])
            polo = m.direccion(en: .torax, [0.2, 0.3, 1])
        } else {
            mano = m.punto(en: .torax, [0.595, 0.20, 0.17])
            polo = m.direccion(en: .torax, [-0.1, -0.2, 1])
        }
        m.brazos(.objetivo(mano, polo: polo))
        return Fase(maniqui: m, equipo: banco + m.mancuernas(eje: m.direccion(en: .torax, [0, 1, 0])))
    }

    /// Extensión cruzada en polea: de pie, el estribo de la polea alta del lado contrario; el brazo se estira hacia
    /// el costado a la altura del pecho.
    static func extensionCruzada(extendido: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.02, inclinacion: 4, cuello: -2, pies: 0.16)
        let h = m.punto(en: .hombroD)
        let codo = h + [0.10, -0.12, -0.06]
        let mano: V3 = extendido ? codo + simd_normalize(V3(0.10, -0.15, 1)) * 0.32 : codo + [0.12, 0.04, -0.29]
        m.brazo(.derecho, .objetivo(mano, polo: [-0.2, -1, 0]))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cadera, [0.06, 0.05, -0.20]), polo: [-0.6, 0, -1]))
        let p = m.palma(.derecho)
        let rueda = V3(0.10, 1.80, -0.70)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1),
                                         .cable(desde: rueda, hasta: p + simd_normalize(rueda - p) * 0.09),
                                         .agarre(.estribo(eje: [1, 0, 0]), manos: [p])])
    }

    /// Fondos en banco con los talones en otro banco al frente.
    static func fondosBancoPiesElevados(abajo: Bool) -> Fase {
        var m = Maniqui()
        let banco: Float = -0.40
        let manos = V3(banco + 0.10, 0.44 + 0.035, 0.20)
        let cadera: V3 = abajo ? [banco + 0.36, 0.30, 0] : [banco + 0.38, 0.56, 0]
        m.tronco(cadera: cadera, inclinacion: abajo ? -2 : -4, cuello: abajo ? -6 : -2)
        m.piernas(.objetivo([0.62, 0.50, 0.12], polo: [0.2, 1, 0.1]), pie: .angulo(-20))
        m.brazos(.objetivo(manos, polo: [-1, 0.2, 0.2]), muneca: 60)
        return Fase(maniqui: m, equipo: bancoTransversal(x: banco) + bancoTransversal(x: 0.70))
    }

    /// Fondos asistidos en máquina: las rodillas sobre el cojín que empuja hacia arriba.
    static func fondosAsistidos(abajo: Bool) -> Fase {
        var f = fondos(abajo: abajo)
        var m = f.maniqui
        m.piernas(.angulos(flexion: abajo ? 2 : 0, abduccion: 2, doblez: 90), pie: .angulo(30))
        f.maniqui = m
        let rodilla = m.punto(en: .rodillaD)
        f.equipo += [
            .caja(tam: [0.30, 0.07, 0.46], centro: [rodilla.x - 0.08, rodilla.y - 0.08, 0], chaflan: 0.03),
            .tubo(de: [rodilla.x - 0.08, rodilla.y - 0.11, 0], a: [-0.55, 0.40, 0], radio: 0.025),
            .caja(tam: [0.14, 2.10, 0.70], centro: [-0.62, 1.05, 0]),
        ]
        return f
    }
}
