import simd

/// Tanda 16 de la biblioteca ampliada: variantes de agarre y postura de pierna, glúteo y abdomen. Cada una parte de la
/// postura del ejercicio base y cambia lo que se ve distinto: dónde van los pies (prensa, Smith, sumo), la plataforma del
/// déficit, el pie de apoyo de las variantes en B, una sola pierna en los curl femorales, el tronco inclinado en el abductor
/// o la polea que va de abajo hacia arriba. Las variantes con pausa repiten la figura de su base: la pausa no se ve en una
/// foto.
extension Ejercicios {
    static let tanda16: [Ejercicio] = [
        Ejercicio(id: "low-bar-squat", nombre: "Sentadilla con barra baja", grupo: .pierna, foco: focoPierna,
                  inicio: sentadillaBarraBaja(abajo: false), final: sentadillaBarraBaja(abajo: true)),
        Ejercicio(id: "heel-elevated-goblet-squat", nombre: "Sentadilla con copa con talones elevados", grupo: .pierna,
                  foco: focoPierna, inicio: copaTalones(abajo: false), final: copaTalones(abajo: true)),
        Ejercicio(id: "leg-press-high-feet", nombre: "Prensa con pies altos", grupo: .pierna, foco: [.piernas, .tronco],
                  inicio: prensaPies(abajo: false, alto: 0.13, abiertos: 0.10), final: prensaPies(abajo: true, alto: 0.13, abiertos: 0.10)),
        Ejercicio(id: "leg-press-low-feet", nombre: "Prensa con pies bajos", grupo: .pierna, foco: [.piernas, .tronco],
                  inicio: prensaPies(abajo: false, alto: -0.12, abiertos: 0.10), final: prensaPies(abajo: true, alto: -0.12, abiertos: 0.10)),
        Ejercicio(id: "leg-press-wide-stance", nombre: "Prensa con pies abiertos", grupo: .pierna, foco: [.piernas, .tronco],
                  inicio: prensaPies(abajo: false, alto: 0.02, abiertos: 0.24), final: prensaPies(abajo: true, alto: 0.02, abiertos: 0.24)),
        Ejercicio(id: "wide-stance-squat", nombre: "Sentadilla sumo con barra", grupo: .pierna, foco: focoPierna,
                  inicio: sentadillaAbierta(abajo: false), final: sentadillaAbierta(abajo: true)),
        Ejercicio(id: "smith-squat-feet-forward", nombre: "Sentadilla en Smith con pies adelantados", grupo: .pierna,
                  foco: focoPierna, inicio: smithPiesAdelante(abajo: false), final: smithPiesAdelante(abajo: true)),
        Ejercicio(id: "deficit-deadlift", nombre: "Peso muerto con déficit", grupo: .espalda,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: pesoMuertoDeficit(arriba: false), final: pesoMuertoDeficit(arriba: true)),
        Ejercicio(id: "pause-deadlift", nombre: "Peso muerto con pausa", grupo: .espalda,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: pesoMuertoPausa(), final: pesoMuerto(arriba: true)),
        Ejercicio(id: "deficit-sumo-squat", nombre: "Sentadilla sumo con déficit", grupo: .pierna, foco: focoPierna,
                  inicio: sumoDeficit(abajo: false), final: sumoDeficit(abajo: true)),
        Ejercicio(id: "front-foot-elevated-split-squat", nombre: "Sentadilla dividida con pie delantero elevado",
                  grupo: .pierna, foco: focoPierna, inicio: divididaPieElevado(abajo: false), final: divididaPieElevado(abajo: true)),
        Ejercicio(id: "deficit-reverse-lunge", nombre: "Zancadas hacia atrás con déficit", grupo: .pierna, foco: focoPierna,
                  inicio: zancadaAtrasDeficit(abajo: false), final: zancadaAtrasDeficit(abajo: true)),
        Ejercicio(id: "lateral-step-up", nombre: "Subida lateral al cajón", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: subidaLateral(arriba: false), final: subidaLateral(arriba: true)),
        Ejercicio(id: "single-leg-lying-leg-curl", nombre: "Curl femoral acostado a una pierna", grupo: .pierna,
                  foco: [.piernas], inicio: curlFemoralUnaPierna(doblado: false), final: curlFemoralUnaPierna(doblado: true)),
        Ejercicio(id: "single-leg-seated-leg-curl", nombre: "Curl femoral sentado a una pierna", grupo: .pierna,
                  foco: [.piernas], inicio: curlSentadoUnaPierna(doblado: false), final: curlSentadoUnaPierna(doblado: true)),
        Ejercicio(id: "pause-hip-thrust", nombre: "Hip thrust con pausa", grupo: .pierna, foco: focoPierna,
                  inicio: hipThrust(arriba: false), final: hipThrust(arriba: true)),
        Ejercicio(id: "frog-pump", nombre: "Frog pumps", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: frogPump(arriba: false), final: frogPump(arriba: true)),
        Ejercicio(id: "b-stance-hip-thrust", nombre: "Hip thrust en B", grupo: .pierna, foco: focoPierna,
                  inicio: hipThrustB(arriba: false), final: hipThrustB(arriba: true)),
        Ejercicio(id: "b-stance-rdl", nombre: "Peso muerto rumano en B", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas, .carga], inicio: rumanoB(abajo: false), final: rumanoB(abajo: true)),
        Ejercicio(id: "lean-forward-hip-abduction", nombre: "Abductor en máquina inclinado al frente", grupo: .pierna,
                  foco: [.tronco, .piernas], inicio: abductorInclinado(abiertas: false), final: abductorInclinado(abiertas: true)),
        Ejercicio(id: "glute-back-extension", nombre: "Hiperextensiones para glúteo", grupo: .pierna,
                  foco: [.tronco, .brazos, .muslos],
                  inicio: hiperextensionGluteo(arriba: false), final: hiperextensionGluteo(arriba: true)),
        Ejercicio(id: "single-leg-box-squat", nombre: "Sentadilla a una pierna al banco", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: sentadillaUnaPiernaBanco(abajo: false), final: sentadillaUnaPiernaBanco(abajo: true)),
        Ejercicio(id: "feet-elevated-glute-bridge", nombre: "Puente de glúteo con pies elevados", grupo: .pierna,
                  foco: [.tronco, .piernas], inicio: puentePiesElevados(arriba: false), final: puentePiesElevados(arriba: true)),
        // Abdomen
        Ejercicio(id: "high-plank", nombre: "Plancha con brazos estirados", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: planchaAlta(), final: planchaAlta()),
        Ejercicio(id: "side-plank-hip-dip", nombre: "Plancha lateral con bajada de cadera", grupo: .core,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: planchaLateralCadera(arriba: true), final: planchaLateralCadera(arriba: false)),
        Ejercicio(id: "legs-up-crunch", nombre: "Crunch con piernas elevadas", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: crunchPiernasArriba(arriba: false), final: crunchPiernasArriba(arriba: true)),
        Ejercicio(id: "standing-cable-crunch", nombre: "Crunch en polea de pie", grupo: .core, foco: [.tronco, .brazos, .carga],
                  inicio: crunchPoleaDePie(abajo: false), final: crunchPoleaDePie(abajo: true)),
        Ejercicio(id: "plank-leg-raise", nombre: "Plancha con elevación de pierna", grupo: .core,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: planchaPierna(arriba: false), final: planchaPierna(arriba: true)),
        Ejercicio(id: "low-to-high-woodchop", nombre: "Leñador en polea de abajo hacia arriba", grupo: .core,
                  foco: [.tronco, .brazos, .carga], inicio: lenadorArriba(arriba: false), final: lenadorArriba(arriba: true)),
        Ejercicio(id: "half-kneeling-pallof-press", nombre: "Press Pallof con media rodilla", grupo: .core,
                  foco: [.tronco, .brazos, .carga],
                  inicio: pallofRodilla(extendido: false), final: pallofRodilla(extendido: true)),
    ]

    /// Sube toda la figura `alto` metros (para pararla sobre un disco o un escalón). Las extremidades que tocan algo
    /// en el piso se colocan después.
    static func subir(_ m: inout Maniqui, _ alto: Float) {
        m.raiz += [0, alto, 0]
    }

    // MARK: - Sentadillas

    /// Sentadilla con barra baja: la barra más abajo en la espalda, el torso más inclinado y la cadera más atrás.
    static func sentadillaBarraBaja(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.34, 0.56, 0], inclinacion: 52, lumbar: 0, toracica: -3, cuello: -30, cabeza: -6)
        } else {
            m.tronco(cadera: [-0.05, 0.955, 0], inclinacion: 8, cuello: -6)
        }
        let barra = m.punto(en: .torax, [-0.10, 0.19, 0])
        m.brazos(.objetivo(barra + m.direccion(en: .torax, [0, 0, 0.42]), polo: m.direccion(en: .torax, [-1, -0.6, 0.35])))
        m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.19], polo: [1, 0.05, 0.42]), pie: .plano(abierto: 22))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Sentadilla con copa con los talones sobre un disco: el torso derecho y las rodillas muy al frente.
    static func copaTalones(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.10, 0.48, 0], inclinacion: 12, lumbar: 2, cuello: -6)
        } else {
            m.tronco(cadera: [-0.02, 0.98, 0], inclinacion: 2, cuello: -2)
        }
        let centro = m.punto(en: .torax, [0.20, 0.06, 0])
        let arriba = m.direccion(en: .torax, [0, 1, 0])
        let tope = centro + arriba * 0.10
        m.brazos(.objetivo(tope + m.direccion(en: .torax, [0.02, -0.02, 0.075]), polo: m.direccion(en: .torax, [0.1, -1, 0.35])))
        m.piernas(.objetivo([0.0, Proporciones.tobillo + 0.035, 0.13], polo: [1, 0.05, 0.3]), pie: .angulo(abajo ? 8 : 14))
        return Fase(maniqui: m, equipo: [.mancuerna(centro: centro, eje: arriba),
                                         .disco(centro: [-0.03, 0.03, 0], eje: [0, 1, 0], radio: 0.21)])
    }

    /// Sentadilla sumo con barra: los pies muy abiertos, las puntas afuera y el torso más derecho.
    static func sentadillaAbierta(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.20, 0.57, 0], inclinacion: 30, lumbar: 0, toracica: -3, cuello: -16)
        } else {
            m.tronco(cadera: [-0.03, 0.93, 0], inclinacion: 3, cuello: -2)
        }
        let barra = m.punto(en: .torax, [-0.085, 0.262, 0])
        m.brazos(.objetivo(barra + m.direccion(en: .torax, [0, 0, 0.36]), polo: m.direccion(en: .torax, [-0.8, -1, 0.35])))
        m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.34], polo: [0.55, 0, 1]), pie: .plano(abierto: 34))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Sentadilla en Smith con los pies unos 30 cm al frente de la barra: la espalda recargada y el torso casi vertical.
    static func smithPiesAdelante(abajo: Bool) -> Fase {
        var m = Maniqui()
        let guia: Float = -0.10
        if abajo {
            m.tronco(cadera: [-0.16, 0.52, 0], inclinacion: 10, lumbar: 0, cuello: -6)
        } else {
            m.tronco(cadera: [-0.10, 0.94, 0], inclinacion: -6, cuello: 2)
        }
        _ = sobreElPie(&m, en: m.punto(en: .torax, [-0.085, 0.262, 0]), sobre: guia)
        let barra = m.punto(en: .torax, [-0.085, 0.262, 0])
        m.brazos(.objetivo(barra + m.direccion(en: .torax, [0, 0, 0.36]), polo: m.direccion(en: .torax, [-0.8, -1, 0.35])))
        m.piernas(.objetivo([0.26, Proporciones.tobillo, 0.165], polo: [1, 0.05, 0.38]), pie: .plano(abierto: 16))
        return Fase(maniqui: m, equipo: [.barra(centro: barra), .smith(x: guia)])
    }

    /// Sentadilla sumo con déficit: un pie en cada escalón y la mancuerna baja entre los dos.
    static func sumoDeficit(abajo: Bool) -> Fase {
        var m = Maniqui()
        let alto: Float = 0.20
        if abajo {
            m.tronco(cadera: [-0.12, 0.54, 0], inclinacion: 16, lumbar: 0, cuello: -8)
        } else {
            m.tronco(cadera: [-0.02, 0.93, 0], inclinacion: 2, cuello: -2)
        }
        m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.36], polo: [0.55, 0, 1]), pie: .plano(abierto: 34))
        subir(&m, alto)
        let h = m.punto(en: .hombroD)
        let baja = (0.58 * 0.58 - (h.z - 0.05) * (h.z - 0.05)).squareRoot()
        m.brazos(.objetivo([h.x + 0.04, h.y - baja, 0.05], polo: [-0.5, 0, 1]))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [
            .mancuerna(centro: c - [0, 0.11, 0], eje: [0, 1, 0]),
            .caja(tam: [0.42, alto, 0.30], centro: [0.02, alto / 2, 0.40], chaflan: 0.015),
            .caja(tam: [0.42, alto, 0.30], centro: [0.02, alto / 2, -0.40], chaflan: 0.015),
        ])
    }

    /// Sentadilla dividida con el pie de adelante sobre un disco: baja más que la normal; una mancuerna en cada mano.
    static func divididaPieElevado(abajo: Bool) -> Fase {
        var m = Maniqui()
        let alto: Float = 0.08
        m.tronco(cadera: abajo ? [-0.08, 0.52, 0] : [-0.07, 0.87, 0], inclinacion: 6, cuello: -3)
        m.pierna(.derecho, .objetivo([0.34, Proporciones.tobillo + alto, 0.12], polo: [1, 0.1, 0.1]), pie: .plano(abierto: 6))
        m.pierna(.izquierdo, .objetivo([-0.54, 0.11, -0.12], polo: abajo ? [0.6, -1, 0] : [1, -0.2, 0]),
                 pie: .angulo(abajo ? 52 : 44))
        m.brazos(.angulos(flexion: 6, abduccion: 10, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: [.caja(tam: [0.34, alto, 0.30], centro: [0.38, alto / 2, 0.10], chaflan: 0.015)]
                    + m.mancuernas(eje: [1, 0, 0]))
    }

    /// Zancada hacia atrás desde un escalón: el pie de adelante se queda arriba y el de atrás baja al piso.
    static func zancadaAtrasDeficit(abajo: Bool) -> Fase {
        var m = Maniqui()
        let alto: Float = 0.10
        if abajo {
            m.tronco(cadera: [-0.36, 0.60 + alto * 0.6, 0], inclinacion: 24, cuello: -10)
            m.pierna(.derecho, .objetivo([0.06, Proporciones.tobillo + alto, 0.12], polo: [1, 0.1, 0.1]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .objetivo([-1.02, 0.11, -0.12], polo: [0.6, -1, 0]), pie: .angulo(52))
        } else {
            m.dePie(pies: 0.12)
            subir(&m, alto)
        }
        m.brazos(.angulos(flexion: abajo ? 10 : 0, abduccion: 8, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: [.caja(tam: [0.50, alto, 0.56], centro: [0.02, alto / 2, 0], chaflan: 0.015)]
                    + m.mancuernas(eje: [1, 0, 0]))
    }

    /// Subida lateral al cajón: el cajón al lado derecho y el pie de ese lado arriba; se sube de lado.
    static func subidaLateral(arriba: Bool) -> Fase {
        var m = Maniqui()
        let alto: Float = 0.30
        let z: Float = 0.34
        if arriba {
            m.tronco(cadera: [-0.02, Maniqui.alturaCaderaDePie + alto - 0.02, 0.20], inclinacion: 2, cuello: -2)
            m.pierna(.derecho, .objetivo([0.0, alto + Proporciones.tobillo, z], polo: [1, 0, 0.1]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .angulos(flexion: 10, abduccion: 0, doblez: 30), pie: .angulo(20))
        } else {
            m.tronco(cadera: [-0.06, 0.80, 0.08], inclinacion: 18, cuello: -8)
            m.pierna(.derecho, .objetivo([0.0, alto + Proporciones.tobillo, z], polo: [1, 0.1, 0.2]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .objetivo([0.02, Proporciones.tobillo, -0.12], polo: [1, 0, 0]), pie: .plano(abierto: 6))
        }
        m.brazos(.angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: [.caja(tam: [0.50, alto, 0.42], centro: [0.0, alto / 2, z + 0.04], chaflan: 0.02)]
                    + m.mancuernas(eje: [1, 0, 0]))
    }

    /// Sentadilla a una pierna hasta tocar el banco con la cadera: la otra pierna estirada al frente y los brazos
    /// al frente para equilibrar.
    static func sentadillaUnaPiernaBanco(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.30, 0.54, 0], inclinacion: 36, lumbar: 4, cuello: -18)
        } else {
            m.tronco(cadera: [-0.03, 0.95, 0], inclinacion: 4, cuello: -2)
        }
        m.pierna(.derecho, .objetivo([0.0, Proporciones.tobillo, 0.10], polo: [1, 0.05, 0.2]), pie: .plano(abierto: 8))
        m.pierna(.izquierdo, .angulos(flexion: abajo ? 72 : 30, abduccion: 2, doblez: abajo ? 6 : 10), pie: .angulo(-6))
        m.brazos(.angulos(flexion: 84, abduccion: 8, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: [.caja(tam: [0.40, 0.46, 0.44], centro: [-0.42, 0.23, 0], chaflan: 0.02)])
    }

    // MARK: - Prensa

    /// Prensa a 45° con los pies en otro lugar de la plataforma: `alto` sube (o baja, negativo) los pies por la
    /// plataforma y `abiertos` es la separación de cada pie al centro. La plataforma no se mueve de su lugar.
    static func prensaPies(abajo: Bool, alto: Float, abiertos: Float) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.45, 0)
        m.tronco(cadera: asiento + [0.02, 0.11, 0], inclinacion: -58, cuello: 30)
        let cadera = m.punto(en: .musloD)
        let dir = V3(cos(rad(45)), sin(rad(45)), 0)
        let subePlataforma = V3(-sin(rad(45)), cos(rad(45)), 0)
        let alcance: Float = abajo ? 0.50 : 0.80
        let base = cadera + dir * alcance + [0.04, -0.02, 0]
        let plataforma = V3(base.x, base.y, 0) + dir * 0.07
        let tobillo = base + subePlataforma * alto + [0, 0, abiertos]
        let poloRodilla: V3 = abiertos > 0.15 ? [-0.5, 0.7, 1] : [-0.6, 1, 0.35]
        m.piernas(.objetivo(tobillo, polo: poloRodilla), pie: .angulo(abajo ? -20 + alto * 60 : 15))
        m.brazos(.objetivo(m.punto(en: .cadera, [0.0, -0.05, 0.30]), polo: [-0.5, 0.3, 1]))
        return Fase(maniqui: m, equipo: Maquinas.prensa(asiento: asiento, plataforma: plataforma))
    }

    // MARK: - Peso muerto

    /// Peso muerto con déficit: parado sobre una plataforma baja, la barra en el piso.
    static func pesoMuertoDeficit(arriba: Bool) -> Fase {
        var m = Maniqui()
        let alto: Float = 0.05
        let barra: V3
        if arriba {
            m.dePie(x: -0.015, inclinacion: -2, pies: 0.13)
            subir(&m, alto)
            let h = m.punto(en: .hombroD)
            barra = [h.x + 0.085, h.y - 0.6, 0]
        } else {
            m.bisagra(inclinacion: 64, rodillas: 1, pies: 0.13, cuello: -27, cadera: [-0.32, 0.62, 0])
            subir(&m, alto)
            barra = [0.085, Equipo.radioDisco, 0]
        }
        m.brazos(.objetivo(barra + [0, 0, 0.245], polo: arriba ? [-0.4, 0, 1] : [-0.5, 0, 1]))
        return Fase(maniqui: m, equipo: [.barra(centro: barra),
                                         .caja(tam: [0.40, alto, 0.62], centro: [-0.04, alto / 2, 0], chaflan: 0.01)])
    }

    /// Peso muerto con pausa: la barra quieta justo abajo de las rodillas.
    static func pesoMuertoPausa() -> Fase {
        var m = Maniqui()
        m.bisagra(inclinacion: 52, rodillas: 0.45, pies: 0.13, cuello: -22, cadera: [-0.27, 0.76, 0])
        let h = m.punto(en: .hombroD)
        let barra = V3(h.x + 0.05, h.y - 0.60, 0)
        m.brazos(.objetivo(barra + [0, 0, 0.245], polo: [-0.4, 0, 1]))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Peso muerto rumano en B: el pie izquierdo atrás, apoyado solo en la punta, y una mancuerna en cada mano.
    static func rumanoB(abajo: Bool) -> Fase {
        var m = Maniqui()
        let mano: V3
        if abajo {
            m.bisagra(inclinacion: 72, rodillas: 0.15, pies: 0.13, cuello: -22, cadera: [-0.26, 0.86, 0])
            let h = m.punto(en: .hombroD)
            mano = [h.x + 0.04, h.y - 0.57, 0.16]
        } else {
            m.dePie(x: -0.015, inclinacion: -2, pies: 0.13)
            let h = m.punto(en: .hombroD)
            mano = [h.x + 0.085, h.y - 0.58, 0.16]
        }
        m.pierna(.izquierdo, .objetivo([-0.24, Proporciones.tobillo + 0.05, -0.12], polo: [1, 0, 0]), pie: .angulo(48))
        m.brazos(.objetivo(mano, polo: [-0.4, 0, 1]))
        return Fase(maniqui: m, equipo: m.mancuernasEnLaMano())
    }

    // MARK: - Femorales

    /// Curl femoral acostado con una pierna: la izquierda queda fuera del rodillo, estirada y un poco abierta.
    static func curlFemoralUnaPierna(doblado: Bool) -> Fase {
        var f = curlFemoral(doblado: doblado)
        f.maniqui.pierna(.izquierdo, .angulos(flexion: -4, abduccion: 14, doblez: 4), pie: .angulo(30))
        return f
    }

    /// Curl femoral sentado con una pierna: la izquierda queda fuera del rodillo, doblada y abierta.
    static func curlSentadoUnaPierna(doblado: Bool) -> Fase {
        var f = curlFemoralSentado(doblado: doblado)
        f.maniqui.pierna(.izquierdo, .angulos(flexion: 80, abduccion: 22, doblez: 84), pie: .angulo(6))
        return f
    }

    // MARK: - Glúteo

    /// Frog pumps: acostado, las plantas juntas y las rodillas abiertas a los lados.
    static func frogPump(arriba: Bool) -> Fase {
        var m = Maniqui()
        let hombro = V3(-0.58, 0.10, 0)
        let ang: Float = arriba ? 116 : 92
        let dir = V3(sin(rad(ang)), -cos(rad(ang)), 0)
        let cadera = hombro + dir * 0.47
        m.tronco(cadera: cadera, inclinacion: -ang, lumbar: 0, cuello: arriba ? 26 : 4)
        m.piernas(.objetivo([0.04, 0.08, 0.04], polo: [0.2, 0.5, 1]), pie: .angulo(20))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.46, 0.035, 0.26], polo: [0, 1, 0.4]), muneca: 10)
        return Fase(maniqui: m, equipo: [])
    }

    /// Hip thrust en B: el pie izquierdo adelante, apoyado en el talón; el derecho hace el trabajo.
    static func hipThrustB(arriba: Bool) -> Fase {
        var f = hipThrust(arriba: arriba)
        f.maniqui.pierna(.izquierdo, .objetivo([0.70, Proporciones.tobillo, -0.16], polo: [1, 0.7, -0.3]), pie: .angulo(-24))
        // La barra se queda sobre la cadera: los brazos no cambian.
        return f
    }

    /// Abductor con el tronco inclinado al frente y las manos en las manijas del frente.
    static func abductorInclinado(abiertas: Bool) -> Fase {
        var f = maquinaCadera(abiertas: abiertas, cojinAdentro: false)
        var m = f.maniqui
        m.tronco(cadera: V3(0, 0.50, 0) + [0.02, 0.10, 0], inclinacion: 32, cuello: -14)
        m.piernas(.angulos(flexion: 84 + 32, abduccion: abiertas ? 36 : 4, doblez: 78), pie: .angulo(4))
        m.brazos(.objetivo(m.punto(en: .cadera, [0.30, 0.02, 0.24]), polo: [-0.3, -1, 0.5]))
        // Las piernas quedan donde estaban: el muslo gira lo mismo que se inclinó el tronco.
        f.maniqui = m
        return f
    }

    /// Hiperextensiones para glúteo: la espalda alta redonda y la barbilla adentro; el movimiento sale de la cadera.
    static func hiperextensionGluteo(arriba: Bool) -> Fase {
        var f = hiperextension(arriba: arriba)
        f.maniqui[.torax] = rotZ(-22)
        f.maniqui[.cuello] = rotZ(-24)
        f.maniqui.brazo(.derecho, .objetivo(f.maniqui.punto(en: .torax, [0.16, 0.21, -0.12]),
                                            polo: f.maniqui.direccion(en: .torax, [0.2, -1, 0.6])))
        f.maniqui.brazo(.izquierdo, .objetivo(f.maniqui.punto(en: .torax, [0.22, 0.15, 0.12]),
                                              polo: f.maniqui.direccion(en: .torax, [0.2, -1, -0.6])))
        return f
    }

    /// Puente de glúteo con los talones sobre un banco.
    static func puentePiesElevados(arriba: Bool) -> Fase {
        var m = Maniqui()
        let hombro = V3(-0.62, 0.10, 0)
        let ang: Float = arriba ? 112 : 84
        let dir = V3(sin(rad(ang)), -cos(rad(ang)), 0)
        let cadera = hombro + dir * 0.47
        m.tronco(cadera: cadera, inclinacion: -ang, lumbar: 0, cuello: arriba ? 30 : 4)
        let alto: Float = 0.44
        m.piernas(.objetivo([0.30, alto + 0.05, 0.15], polo: [0.3, 1, 0.25]), pie: .angulo(-10))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.46, 0.035, 0.26], polo: [0, 1, 0.4]), muneca: 10)
        return Fase(maniqui: m, equipo: [.caja(tam: [0.40, alto, 0.60], centro: [0.40, alto / 2, 0], chaflan: 0.02)])
    }

    // MARK: - Abdomen

    /// Plancha alta: sobre las manos con los brazos estirados (isométrico).
    static func planchaAlta() -> Fase {
        var m = Maniqui()
        m.plancha(hombros: 0.56, manosX: 0.30, pies: 0.10, cuello: -10)
        return Fase(maniqui: m, equipo: [])
    }

    /// Plancha lateral en antebrazo: la cadera arriba en línea o abajo casi en el piso.
    static func planchaLateralCadera(arriba: Bool) -> Fase {
        var m = Maniqui()
        let deLado = simd_quatf(simd_float3x3(columns: ([0, 0, 1], [1, 0, 0], [0, 1, 0])))
        let tobillos = V3(-0.86, 0.15, 0)
        let a: Float = arriba ? 17 : 6
        let dir = V3(cos(rad(a)), sin(rad(a)), 0)
        let cadera = tobillos + dir * 0.905
        m.raiz = cadera
        let torso: Float = arriba ? 0 : 12  // abajo, la cadera cae y el torso sube hacia el hombro de apoyo
        m[.cadera] = simd_normalize(rotZ(a + torso) * deLado)
        m[.cuello] = rotZ(4)
        // Las piernas apuntan a los tobillos en el piso aunque el tronco se doble en la cadera.
        m.pierna(.izquierdo, .objetivo(tobillos + [0, -0.09, 0], polo: [0, 0, 1]), pie: .angulo(10))
        m.pierna(.derecho, .objetivo(tobillos + [0.06, 0.08, 0], polo: [0, 0, 1]), pie: .angulo(10))
        let hI = m.punto(en: .hombroI)
        m.brazo(.izquierdo, .objetivo([hI.x + 0.03, 0.045, 0.27], polo: [0, -1, -0.2]))
        let hD = m.punto(en: .hombroD)
        m.brazo(.derecho, .objetivo(m.punto(en: .cadera, [0, 0.02, 0]) * V3(1, 1, 0) + [0, hD.y > 0 ? 0.06 : 0, 0.12],
                                    polo: [0, 0, 1]))
        return Fase(maniqui: m, equipo: [])
    }

    /// Crunch con las piernas arriba: rodillas y cadera dobladas a 90°.
    static func crunchPiernasArriba(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, lumbar: arriba ? 10 : 0, toracica: arriba ? 30 : 0,
                 cuello: arriba ? 18 : 2)
        m.piernas(.angulos(flexion: 90, abduccion: 4, doblez: 88), pie: .angulo(6))
        m.brazos(.objetivo(m.punto(en: .cabeza, [-0.07, 0.07, 0.10]), polo: m.direccion(en: .torax, [0.1, 0.4, 1])))
        return Fase(maniqui: m, equipo: [])
    }

    /// Crunch en polea de pie: de espaldas a la torre, la cuerda junto a la cabeza; se enrolla el tronco.
    static func crunchPoleaDePie(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: 0, cuello: abajo ? 16 : 2, pies: 0.15, rodillas: 0.05)
        if abajo {
            m[.cadera] = rotZ(-12)
            m[.lumbar] = rotZ(-28); m[.torax] = rotZ(-30)
            m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.15], polo: [1, 0, 0.2]), pie: .plano(abierto: 10))
        }
        let manoD = m.punto(en: .cabeza, [0.05, 0.03, 0.11])
        m.brazo(.derecho, .objetivo(manoD, polo: m.direccion(en: .torax, [1, -0.3, 0.6])))
        m.brazo(.izquierdo, .objetivo(espejoEn(m, manoD), polo: m.direccion(en: .torax, [1, -0.3, -0.6])))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let medio = (manos[0] + manos[1]) / 2
        let rueda = V3(-0.55, 2.10, 0)
        let nudo = medio + simd_normalize(rueda - medio) * 0.14
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: nudo, agarre: .cuerda(nudo: nudo), manos: manos,
                                                       haciaX: -1))
    }

    /// Plancha en antebrazos levantando una pierna estirada.
    static func planchaPierna(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.plancha(hombros: 0.36, manosX: 0.30, pies: 0.10, antebrazos: true, cuello: -12)
        if arriba {
            let t = m.punto(en: .tobilloI)
            m.pierna(.izquierdo, .objetivo([t.x - 0.04, t.y + 0.30, -0.10], polo: [0, -1, 0]), pie: .angulo(38))
        }
        return Fase(maniqui: m, equipo: [])
    }

    /// Leñador de abajo hacia arriba: la polea baja a la izquierda; las manos van de la rodilla izquierda a arriba
    /// del hombro derecho.
    static func lenadorArriba(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.02, cuello: -4, pies: 0.24, rodillas: arriba ? 0.02 : 0.10)
        m.torcer(lumbar: arriba ? 12 : -12, toracica: arriba ? 26 : -24)
        if !arriba { m.inclinarDeLado(lumbar: -4, toracica: -4) }
        let manos: V3 = arriba ? [0.16, 1.74, 0.30] : m.punto(en: .cadera, [0.22, -0.30, -0.20])
        m.brazo(.derecho, .objetivo(manos + [0, 0.0, 0.05], polo: [0, -1, 0.4]))
        m.brazo(.izquierdo, .objetivo(manos + [0, 0.0, -0.05], polo: [0, -1, -0.4]))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        let rueda = V3(0.10, 0.22, -1.05)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1), .cable(desde: rueda, hasta: c),
                                         .agarre(.estribo(eje: [0, 0, 1]), manos: [c])])
    }

    /// Press Pallof con una rodilla en el piso: la de cerca de la torre abajo y el pie de lejos al frente.
    static func pallofRodilla(extendido: Bool) -> Fase {
        var m = Maniqui()
        m.deRodillas(x: -0.10, inclinacion: 0, cuello: -2)
        m.pierna(.derecho, .objetivo([0.38, Proporciones.tobillo, 0.14], polo: [1, 0.2, 0.1]), pie: .plano(abierto: 6))
        let pecho = m.punto(en: .torax, [0.16, 0.14, 0])
        let manos: V3 = extendido ? pecho + [0.42, 0.02, 0] : pecho + [0.06, -0.01, 0]
        m.brazo(.derecho, .objetivo(manos + [0, 0, 0.04], polo: [-0.3, -1, 0.6]))
        m.brazo(.izquierdo, .objetivo(manos + [0, 0, -0.04], polo: [-0.3, -1, -0.6]))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        let rueda = V3(c.x - 0.05, c.y, -1.10)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1), .cable(desde: rueda, hasta: c),
                                         .agarre(.estribo(eje: [0, 1, 0]), manos: [c])])
    }
}
