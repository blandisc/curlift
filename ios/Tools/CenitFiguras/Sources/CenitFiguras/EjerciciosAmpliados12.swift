import simd

/// Tanda 12 de la biblioteca ampliada: hombro y trapecio alto, cada movimiento común con el equipo con que se hace en el
/// gimnasio. Casi todo reutiliza una postura que ya había (la elevación frontal, el remo al mentón, los pájaros, los press)
/// con otro equipo o un brazo a la vez.
extension Ejercicios {
    static let tanda12: [Ejercicio] = [
        Ejercicio(id: "seated-front-raise", nombre: "Elevaciones frontales sentado", grupo: .hombro,
                  inicio: frontalSentado(arriba: false), final: frontalSentado(arriba: true)),
        Ejercicio(id: "alternating-front-raise", nombre: "Elevaciones frontales alternadas", grupo: .hombro,
                  inicio: frontalAlterna(arriba: false), final: frontalAlterna(arriba: true)),
        Ejercicio(id: "single-db-front-raise", nombre: "Elevación frontal con una mancuerna a dos manos", grupo: .hombro,
                  inicio: frontalUnaMancuerna(arriba: false), final: frontalUnaMancuerna(arriba: true)),
        Ejercicio(id: "ez-bar-front-raise", nombre: "Elevaciones frontales con barra Z", grupo: .hombro,
                  inicio: frontalBarraZ(arriba: false), final: frontalBarraZ(arriba: true)),
        Ejercicio(id: "band-front-raise", nombre: "Elevaciones frontales con banda", grupo: .hombro,
                  inicio: frontalBanda(arriba: false), final: frontalBanda(arriba: true)),
        Ejercicio(id: "single-arm-cable-front-raise", nombre: "Elevaciones frontales a un brazo en polea", grupo: .hombro,
                  inicio: frontalPoleaUnBrazo(arriba: false), final: frontalPoleaUnBrazo(arriba: true)),
        Ejercicio(id: "cable-y-raise", nombre: "Elevación en Y en polea", grupo: .hombro,
                  inicio: elevacionYPolea(arriba: false), final: elevacionYPolea(arriba: true)),
        Ejercicio(id: "trx-y-raise", nombre: "Elevación en Y en TRX", grupo: .hombro,
                  foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: elevacionYTRX(arriba: false), final: elevacionYTRX(arriba: true)),
        Ejercicio(id: "seated-rear-delt-fly", nombre: "Pájaros sentado", grupo: .hombro,
                  inicio: pajarosSentado(abiertos: false), final: pajarosSentado(abiertos: true)),
        Ejercicio(id: "single-arm-cable-rear-delt-fly", nombre: "Pájaro a un brazo en polea", grupo: .hombro,
                  inicio: pajaroPoleaUnBrazo(abierto: false), final: pajaroPoleaUnBrazo(abierto: true)),
        Ejercicio(id: "db-rear-delt-row", nombre: "Remo al deltoide posterior con mancuernas", grupo: .hombro,
                  inicio: remoPosteriorMancuernas(arriba: false), final: remoPosteriorMancuernas(arriba: true)),
        Ejercicio(id: "ez-bar-upright-row", nombre: "Remo al mentón con barra Z", grupo: .hombro,
                  inicio: remoMentonBarraZ(arriba: false), final: remoMentonBarraZ(arriba: true)),
        Ejercicio(id: "smith-upright-row", nombre: "Remo al mentón en Smith", grupo: .hombro,
                  inicio: remoMentonSmith(arriba: false), final: remoMentonSmith(arriba: true)),
        Ejercicio(id: "band-upright-row", nombre: "Remo al mentón con banda", grupo: .hombro,
                  inicio: remoMentonBanda(arriba: false), final: remoMentonBanda(arriba: true)),
        Ejercicio(id: "plate-loaded-shoulder-press", nombre: "Press de hombro en máquina de discos", grupo: .hombro,
                  inicio: pressHombroDiscos(arriba: false), final: pressHombroDiscos(arriba: true)),
        Ejercicio(id: "cable-shoulder-press", nombre: "Press de hombro en polea", grupo: .hombro,
                  inicio: pressHombroPolea(arriba: false), final: pressHombroPolea(arriba: true)),
        Ejercicio(id: "smith-behind-neck-press", nombre: "Press tras nuca en Smith", grupo: .hombro,
                  inicio: trasNucaSmith(arriba: false), final: trasNucaSmith(arriba: true)),
        Ejercicio(id: "alternating-db-shoulder-press", nombre: "Press de hombro alterno con mancuernas", grupo: .hombro,
                  inicio: pressHombroAlterno(arriba: false), final: pressHombroAlterno(arriba: true)),
        Ejercicio(id: "db-push-press", nombre: "Push press con mancuernas", grupo: .hombro,
                  foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: pushPressMancuernas(arriba: false), final: pushPressMancuernas(arriba: true)),
        Ejercicio(id: "elevated-pike-push-up", nombre: "Lagartijas en pica con pies elevados", grupo: .hombro,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: picaPiesElevados(abajo: false), final: picaPiesElevados(abajo: true)),
        Ejercicio(id: "behind-back-shrug", nombre: "Encogimientos con barra por detrás", grupo: .espalda,
                  inicio: encogimientosPorDetras(arriba: false), final: encogimientosPorDetras(arriba: true)),
        Ejercicio(id: "incline-db-shrug", nombre: "Encogimientos en banco inclinado", grupo: .espalda,
                  inicio: encogimientosInclinado(arriba: false), final: encogimientosInclinado(arriba: true)),
    ]

    // MARK: Elevaciones frontales

    /// Elevación frontal sentado al borde del banco.
    static func frontalSentado(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.sentado(asiento: [-0.02, 0.46, 0], respaldo: -2, cuello: -2)
        m.brazos(.angulos(flexion: arriba ? 86 : 8, abduccion: arriba ? 8 : 14, rotacion: 0, doblez: 8))
        return Fase(maniqui: m, equipo: [.banco(desde: -0.80, hasta: 0.12, altura: 0.46)]
                    + m.mancuernas(eje: arriba ? [0, 1, 0] : [1, 0, 0]))
    }

    /// Frontal alterna: abajo las dos; arriba solo la derecha.
    static func frontalAlterna(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 2, cuello: -2, pies: 0.15)
        m.brazo(.derecho, .angulos(flexion: arriba ? 86 : 8, abduccion: arriba ? 8 : 6, rotacion: 0, doblez: 8))
        m.brazo(.izquierdo, .angulos(flexion: 8, abduccion: 6, rotacion: 0, doblez: 8))
        return Fase(maniqui: m, equipo: [.mancuerna(centro: m.palma(.derecho), eje: arriba ? [0, 1, 0] : [1, 0, 0]),
                                         .mancuerna(centro: m.palma(.izquierdo), eje: [1, 0, 0])])
    }

    /// Una sola mancuerna a dos manos, las manos juntas en el mango.
    static func frontalUnaMancuerna(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 2, cuello: -2, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x + 0.58, h.y + 0.12, 0.05] : [h.x + 0.18, h.y - 0.52, 0.05]
        m.brazos(.objetivo(mano, polo: arriba ? [0, -1, 1] : [-0.4, 0, 1]))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2 + [0.02, 0, 0]
        return Fase(maniqui: m, equipo: [.mancuerna(centro: c, eje: [0, 0, 1])])
    }

    static func frontalBarraZ(arriba: Bool) -> Fase {
        var f = elevacionFrontalBarra(arriba: arriba, polea: false)
        f.equipo = [barraZ(f.maniqui)]
        return f
    }

    static func frontalBanda(arriba: Bool) -> Fase {
        var f = elevacionFrontal(arriba: arriba)
        let m = f.maniqui
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let pieD = m.punto(en: .tobilloD) + [0.06, -0.06, 0], pieI = m.punto(en: .tobilloI) + [0.06, -0.06, 0]
        f.equipo = [.banda(puntos: [d, pieD, pieI, i], radio: 0.011)]
        return f
    }

    /// De espaldas a la polea baja, un brazo; el otro en la cintura.
    static func frontalPoleaUnBrazo(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 2, cuello: -2, pies: 0.15)
        m.brazo(.derecho, .angulos(flexion: arriba ? 86 : 8, abduccion: 4, rotacion: 0, doblez: 8))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cadera, [0.06, 0.05, -0.20]), polo: [-0.6, 0, -1]))
        let p = m.palma(.derecho)
        let rueda = V3(-0.42, 0.16, 0.14)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1),
                                         .cable(desde: rueda, hasta: p + simd_normalize(rueda - p) * 0.09),
                                         .agarre(.estribo(eje: [0, 0, 1]), manos: [p])])
    }

    // MARK: Elevación en Y

    /// Entre dos poleas bajas al frente, los cables cruzados: abajo las manos frente a la cadera, arriba en Y.
    static func elevacionYPolea(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: 2, cuello: arriba ? 4 : -2, pies: 0.16)
        if arriba {
            m.brazos(.angulos(flexion: 150, abduccion: 36, rotacion: 0, doblez: 6))
        } else {
            let c = m.punto(en: .cadera, [0.22, 0.02, 0])
            m.brazo(.derecho, .objetivo(c + [0, 0, -0.06], polo: [-0.3, 0, 1]))
            m.brazo(.izquierdo, .objetivo(c + [0.03, 0.03, 0.06], polo: [-0.3, 0, -1]))
        }
        let ruedaI = V3(0.62, 0.16, -0.62), ruedaD = espejo(ruedaI)
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        return Fase(maniqui: m, equipo: [
            .torre(polea: ruedaI, haciaX: -1), .torre(polea: ruedaD, haciaX: -1),
            .cable(desde: ruedaI, hasta: d), .cable(desde: ruedaD, hasta: i),
            .agarre(.estribo(eje: [0, 1, 0]), manos: [d, i]),
        ])
    }

    /// TRX: el cuerpo recto inclinado hacia atrás; los brazos del frente (hacia el ancla) a la Y sobre la cabeza.
    static func elevacionYTRX(arriba: Bool) -> Fase {
        var m = Maniqui()
        let tobillo = V3(0.55, 0.07, 0)
        let ang: Float = arriba ? 66 : 60
        let dir = V3(-cos(rad(ang)), sin(rad(ang)), 0)
        let cadera = tobillo + dir * 0.905
        m.tronco(cadera: cadera, inclinacion: -(90 - ang), cuello: arriba ? 6 : 0)
        m.piernas(.objetivo([tobillo.x, tobillo.y, 0.12], polo: [0, 1, 0]), pie: .angulo(10))
        let ancla = V3(-0.10, 2.70, 0)
        let h = m.punto(en: .hombroD)
        if arriba {
            let arribaT = m.direccion(en: .torax, [0, 1, 0]), frente = m.direccion(en: .torax, [1, 0, 0])
            for lado in [Lado.derecho, .izquierdo] {
                let s = lado.signo
                let hl = m.punto(en: lado == .derecho ? .hombroD : .hombroI)
                let mano = hl + simd_normalize(arribaT * 0.85 + frente * 0.30 + V3(0, 0, s * 0.55)) * 0.58
                m.brazo(lado, .objetivo(mano, polo: [0, -0.3, s]))
            }
        } else {
            let mano = h + simd_normalize(ancla - h) * 0.57 + [0, 0, -0.06]
            m.brazos(.objetivo(mano, polo: [0.3, -0.3, 1]))
        }
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        return Fase(maniqui: m, equipo: [
            .banda(puntos: [ancla, d + [0, 0.05, 0]], radio: 0.012),
            .banda(puntos: [ancla, i + [0, 0.05, 0]], radio: 0.012),
            .tubo(de: d + [0, 0, -0.06], a: d + [0, 0, 0.06], radio: 0.016),
            .tubo(de: i + [0, 0, -0.06], a: i + [0, 0, 0.06], radio: 0.016),
            .caja(tam: [0.10, 0.06, 0.10], centro: ancla, chaflan: 0.01),
        ], giro: 180)
    }

    // MARK: Deltoide posterior

    /// Sentado al borde del banco con el pecho sobre los muslos; las mancuernas abren hacia los lados.
    static func pajarosSentado(abiertos: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.10, 0.46, 0)
        m.sentado(asiento: asiento, respaldo: -58, cuello: -24, pies: [asiento.x + 0.44, Proporciones.tobillo, 0.17])
        let h = m.punto(en: .hombroD)
        let mano: V3 = abiertos ? [h.x + 0.03, h.y - 0.05, h.z + 0.54] : [h.x + 0.04, max(h.y - 0.52, 0.12), h.z - 0.04]
        m.brazos(.objetivo(mano, polo: abiertos ? [-0.2, 1, 0.2] : [-0.4, 0.2, 1]))
        return Fase(maniqui: m, equipo: [.banco(desde: -0.80, hasta: 0.06, altura: 0.46)] + m.mancuernas(eje: [1, 0, 0]),
                    giro: -40)
    }

    /// Un brazo: el derecho jala el cable de la polea de la izquierda, a la altura del hombro.
    static func pajaroPoleaUnBrazo(abierto: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: 2, cuello: -2, pies: 0.16, rodillas: 0.02)
        let h = m.punto(en: .hombroD)
        let manoD: V3 = abierto ? [h.x + 0.05, h.y + 0.01, 0.64] : [h.x + 0.47, h.y - 0.02, -0.10]
        m.brazo(.derecho, .objetivo(manoD, polo: [-1, -0.1, 0.3]))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cadera, [0.06, 0.05, -0.20]), polo: [-0.6, 0, -1]))
        let rueda = V3(0.80, h.y, -0.70)
        let d = m.palma(.derecho)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: -1), .cable(desde: rueda, hasta: d),
                                         .agarre(.estribo(eje: [0, 1, 0]), manos: [d])], giro: -30)
    }

    /// El remo al deltoide posterior con una mancuerna en cada mano, los codos bien abiertos.
    static func remoPosteriorMancuernas(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.bisagra(inclinacion: 62, rodillas: 0.25, pies: 0.15, cuello: -18, cadera: [-0.21, 0.875, 0])
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x + 0.06, h.y - 0.24, h.z + 0.20] : [h.x + 0.04, h.y - 0.55, 0.24]
        m.brazos(.objetivo(mano, polo: arriba ? [-0.1, 1, 1] : [-0.3, 0.2, 1]))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [0, 0, 1]), giro: -20)
    }

    // MARK: Remo al mentón

    static func remoMentonBarraZ(arriba: Bool) -> Fase {
        var f = remoMenton(arriba: arriba)
        f.equipo = [barraZ(f.maniqui)]
        return f
    }

    static func remoMentonSmith(arriba: Bool) -> Fase {
        var f = remoMenton(arriba: arriba)
        let x = remoMenton(arriba: false).maniqui.palma(.derecho).x
        if case let .barra(c, _, _, _) = f.equipo.first {
            f.equipo = [.barra(centro: [x, c.y, 0]), .smith(x: x)]
        }
        return f
    }

    static func remoMentonBanda(arriba: Bool) -> Fase {
        var f = remoMenton(arriba: arriba)
        let m = f.maniqui
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let pieD = m.punto(en: .tobilloD) + [0.06, -0.06, 0], pieI = m.punto(en: .tobilloI) + [0.06, -0.06, 0]
        f.equipo = [.banda(puntos: [d, pieD, pieI, i], radio: 0.011)]
        return f
    }

    // MARK: Press

    /// La máquina de press de hombro con los discos colgados de cada brazo de la palanca.
    static func pressHombroDiscos(arriba: Bool) -> Fase {
        var f = pressHombroMaquina(arriba: arriba)
        let m = f.maniqui
        for lado in [Lado.derecho, .izquierdo] {
            let s = lado.signo
            let p = m.palma(lado)
            let pivote = V3(-0.42, 1.30, s * 0.44)
            let fin = V3(p.x - 0.07, p.y, s * 0.44)
            let cuerno = pivote + (fin - pivote) * 0.55
            f.equipo += [.tubo(de: cuerno, a: cuerno + [0, 0, s * 0.16], radio: 0.02),
                         .disco(centro: cuerno + [0, 0, s * 0.09], eje: [0, 0, 1], radio: 0.20)]
        }
        return f
    }

    /// De pie entre dos poleas bajas a los lados, un estribo en cada mano.
    static func pressHombroPolea(arriba: Bool) -> Fase {
        var f = pressHombroDePie(arriba: arriba)
        let m = f.maniqui
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let ruedaD = V3(-0.06, 0.16, 0.66), ruedaI = espejo(ruedaD)
        f.equipo = [
            .torre(polea: ruedaD, haciaX: 1), .torre(polea: ruedaI, haciaX: 1),
            .cable(desde: ruedaD, hasta: d), .cable(desde: ruedaI, hasta: i),
            .agarre(.estribo(eje: [1, 0, 0]), manos: [d, i]),
        ]
        f.giro = -20
        return f
    }

    /// Sentado en la Smith con la barra detrás de la cabeza.
    static func trasNucaSmith(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.sentado(asiento: [0.06, 0.45, 0], respaldo: 4, cuello: 10, pies: [0.55, Proporciones.tobillo, 0.22])
        let h = m.punto(en: .hombroD)
        let x = h.x - 0.08
        let barra: V3 = arriba ? [x, h.y + 0.56, 0] : [x, h.y + 0.10, 0]
        m.brazos(.objetivo(barra + [0, 0, 0.34], polo: arriba ? [-0.2, -0.3, 1] : [-0.2, -1, 0.6]))
        return Fase(maniqui: m, equipo: [.bancoInclinado(bisagra: [0.0, 0.45, 0], angulo: 84, largoRespaldo: 0.70),
                                         .barra(centro: barra), .smith(x: x)], giro: -20)
    }

    /// Sentado: abajo las dos en los hombros; arriba solo la derecha.
    static func pressHombroAlterno(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.sentado(asiento: [0.06, 0.45, 0], respaldo: 10, cuello: 4, pies: [0.55, Proporciones.tobillo, 0.22])
        let h = m.punto(en: .hombroD)
        let abajo: V3 = [h.x + 0.06, h.y + 0.10, 0.36]
        if arriba {
            m.brazo(.derecho, .objetivo([h.x + 0.04, h.y + 0.58, 0.12], polo: [0, -0.2, 1]))
        } else {
            m.brazo(.derecho, .objetivo(abajo, polo: [-0.1, -1, 0.5]))
        }
        m.brazo(.izquierdo, .objetivo(espejo(abajo), polo: [-0.1, -1, -0.5]))
        return Fase(maniqui: m, equipo: [.bancoInclinado(bisagra: [0.0, 0.45, 0], angulo: 80, largoRespaldo: 0.78)]
                    + m.mancuernas(eje: [0, 0, 1]))
    }

    /// El push press con una mancuerna en cada hombro.
    static func pushPressMancuernas(arriba: Bool) -> Fase {
        var m = Maniqui()
        if arriba {
            m.dePie(inclinacion: 0, lumbar: -2, cuello: 4)
            let h = m.punto(en: .hombroD)
            m.brazos(.objetivo([h.x + 0.02, h.y + 0.58, 0.14], polo: [0, -0.2, 1]))
        } else {
            m.dePie(x: -0.04, inclinacion: -2, lumbar: -2, cuello: -4, rodillas: 0.11)
            let h = m.punto(en: .hombroD)
            m.brazos(.objetivo([h.x + 0.08, h.y + 0.06, 0.30], polo: [0.6, -1, 0.5]))
        }
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [0, 0, 1]))
    }

    /// Pica con los pies en un cajón: la cadera más alta y el torso casi vertical.
    static func picaPiesElevados(abajo: Bool) -> Fase {
        var m = Maniqui()
        let caja: Float = 0.45
        let cadera: V3 = abajo ? [-0.02, 1.02, 0] : [-0.08, 1.06, 0]
        m.tronco(cadera: cadera, inclinacion: abajo ? 164 : 146, cuello: abajo ? 4 : -6)
        m.piernas(.objetivo([-0.52, caja + Proporciones.tobillo - 0.02, 0.12], polo: [1, 0, 0]), pie: .angulo(30))
        m.brazos(.objetivo([0.28, 0.035, 0.24], polo: abajo ? [-0.6, 0.4, 1] : [-1, 0, 0.4]), muneca: Maniqui.munecaEnElPiso)
        return Fase(maniqui: m, equipo: [.caja(tam: [0.40, caja, 0.50], centro: [-0.66, caja / 2, 0], chaflan: 0.02)],
                    giro: 20)
    }

    // MARK: Trapecio alto

    /// La barra detrás de la cadera, las palmas hacia atrás.
    static func encogimientosPorDetras(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.encogidos = arriba ? 0.06 : 0
        m.dePie(x: -0.015, inclinacion: 2, pies: 0.13)
        let h = m.punto(en: .hombroD)
        let b: V3 = [h.x - 0.16, h.y - 0.58, 0]
        m.brazos(.objetivo(b + [0, 0, 0.245], polo: [0.4, 0, 1]))
        return Fase(maniqui: m, equipo: [.barra(centro: b)], giro: 30)
    }

    /// El pecho en un banco inclinado y los brazos colgando; arriba los hombros suben y se juntan atrás.
    static func encogimientosInclinado(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.encogidos = arriba ? 0.06 : 0
        let equipo = pechoEnBanco(&m, inclinacion: 48)
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.02, h.y - 0.60, 0.22], polo: [-0.4, 0.2, 1]))
        return Fase(maniqui: m, equipo: equipo + m.mancuernas(eje: [1, 0, 0]), giro: -20)
    }
}
