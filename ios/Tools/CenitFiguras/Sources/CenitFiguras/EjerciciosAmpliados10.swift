import simd

/// Tanda 10 de la biblioteca ampliada: pecho y tríceps en cada equipo del gimnasio. Casi todo parte de una postura que ya
/// había (el press en máquina, la lagartija, el press en el piso, el tríceps en polea, la extensión sobre la cabeza) con
/// otro equipo: los discos de la Hammer, el disco en la espalda, la banda, las pesas rusas y la barra V.
extension Ejercicios {
    static let tanda10: [Ejercicio] = [
        Ejercicio(id: "iso-lateral-chest-press", nombre: "Press de pecho en Hammer", grupo: .pecho,
                  inicio: pressHammer(extendido: false), final: pressHammer(extendido: true)),
        Ejercicio(id: "weighted-push-up", nombre: "Lagartijas con lastre", grupo: .pecho,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: lagartijaLastre(abajo: false), final: lagartijaLastre(abajo: true)),
        Ejercicio(id: "clap-push-up", nombre: "Lagartijas con aplauso", grupo: .pecho, foco: [.tronco, .brazos, .piernas],
                  inicio: lagartijaAplauso(arriba: false), final: lagartijaAplauso(arriba: true)),
        Ejercicio(id: "band-chest-press", nombre: "Press de pecho con banda", grupo: .pecho,
                  inicio: pressPechoBanda(extendido: false), final: pressPechoBanda(extendido: true)),
        Ejercicio(id: "band-chest-fly", nombre: "Aperturas de pecho con banda", grupo: .pecho,
                  inicio: aperturasBanda(juntas: false), final: aperturasBanda(juntas: true)),
        Ejercicio(id: "kb-floor-press", nombre: "Press en el piso con pesas rusas", grupo: .pecho,
                  inicio: pressPisoRusas(abajo: false), final: pressPisoRusas(abajo: true)),
        Ejercicio(id: "v-bar-pushdown", nombre: "Tríceps en polea con barra V", grupo: .brazos,
                  inicio: tricepsBarraV(abajo: false), final: tricepsBarraV(abajo: true)),
        Ejercicio(id: "single-arm-cable-overhead-extension", nombre: "Extensión de tríceps en polea sobre la cabeza a un brazo",
                  grupo: .brazos,
                  inicio: extensionPoleaUnBrazo(extendido: false), final: extensionPoleaUnBrazo(extendido: true)),
        Ejercicio(id: "band-pushdown", nombre: "Tríceps con banda", grupo: .brazos,
                  inicio: tricepsBanda(abajo: false), final: tricepsBanda(abajo: true)),
        Ejercicio(id: "band-overhead-extension", nombre: "Extensión de tríceps con banda sobre la cabeza", grupo: .brazos,
                  inicio: extensionBanda(extendido: false), final: extensionBanda(extendido: true)),
    ]

    // MARK: - Pecho

    /// Press en Hammer: el press en máquina con un disco cargado en cada palanca (la máquina de discos).
    static func pressHammer(extendido: Bool) -> Fase {
        var f = pressMaquina(respaldo: 0, extendido: extendido)
        let m = f.maniqui
        let pivote = V3(-0.30, 1.62, 0.44)
        for (mano, p, lado) in [(m.palma(.derecho), pivote, Float(1)), (m.palma(.izquierdo), espejo(pivote), Float(-1))] {
            let medio = p + (mano - p) * 0.45
            let cuerno = medio + V3(0, 0, 0.16 * lado)
            f.equipo.append(.tubo(de: medio, a: cuerno, radio: 0.02))
            f.equipo.append(.disco(centro: cuerno, eje: [0, 0, 1], radio: 0.20))
        }
        return f
    }

    /// Lagartijas con lastre: la lagartija de siempre con un disco plano sobre la parte alta de la espalda.
    static func lagartijaLastre(abajo: Bool) -> Fase {
        var f = lagartija(abajo: abajo, piesElevados: false)
        let m = f.maniqui
        let normal = simd_normalize(m.direccion(en: .torax, [-1, 0, 0]))
        let centro = m.punto(en: .torax, [-0.12, 0.06, 0]) + normal * 0.03
        f.equipo.append(.disco(centro: centro, eje: normal, radio: 0.17))
        return f
    }

    /// Lagartijas con aplauso: abajo, la lagartija; arriba, el cuerpo despegado del piso y las manos juntas bajo el pecho.
    static func lagartijaAplauso(arriba: Bool) -> Fase {
        guard arriba else { return lagartija(abajo: true, piesElevados: false) }
        var m = Maniqui()
        m.plancha(hombros: 0.72, manosX: 0.36, pies: 0.10)
        let h = m.punto(en: .hombroD)
        m.brazo(.derecho, .objetivo([h.x + 0.14, h.y - 0.40, 0.03], polo: [-1, 0.2, 0.6]))
        m.brazo(.izquierdo, .objetivo([h.x + 0.14, h.y - 0.40, -0.03], polo: [-1, 0.2, -0.6]))
        return Fase(maniqui: m, equipo: [])
    }

    /// La banda que pasa por la espalda, a la altura de las axilas, de una mano a la otra.
    static func bandaPorLaEspalda(_ m: Maniqui) -> Equipo {
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let atrasD = m.punto(en: .torax, [-0.13, 0.17, 0.20])
        let atrasI = m.punto(en: .torax, [-0.13, 0.17, -0.20])
        return .banda(puntos: [d, atrasD, atrasI, i], radio: 0.012)
    }

    /// Press de pecho con banda: la postura del press en polea (un pie adelante) con la banda por la espalda.
    static func pressPechoBanda(extendido: Bool) -> Fase {
        var f = pressPolea(extendido: extendido)
        f.equipo = [bandaPorLaEspalda(f.maniqui)]
        return f
    }

    /// Aperturas con banda: de pie, un pie adelante; los brazos abiertos a la altura del pecho se juntan al frente.
    static func aperturasBanda(juntas: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.06, 0.92, 0], inclinacion: 8, cuello: -4)
        m.pierna(.derecho, .objetivo([0.24, Proporciones.tobillo, 0.13], polo: [1, 0, 0.1]), pie: .plano(abierto: 6))
        m.pierna(.izquierdo, .objetivo([-0.36, Proporciones.tobillo + 0.03, -0.13], polo: [1, 0, -0.1]), pie: .angulo(24))
        let h = m.punto(en: .hombroD)
        let mano: V3 = juntas ? [h.x + 0.50, h.y - 0.06, 0.05] : [h.x + 0.12, h.y - 0.04, 0.68]
        m.brazo(.derecho, .objetivo(mano, polo: [-0.4, -0.6, 0.6]))
        m.brazo(.izquierdo, .objetivo(espejo(mano), polo: [-0.4, -0.6, -0.6]))
        return Fase(maniqui: m, equipo: [bandaPorLaEspalda(m)])
    }

    /// Press en el piso con pesas rusas: el de mancuernas con una pesa rusa en cada mano, la bola detrás de la muñeca.
    static func pressPisoRusas(abajo: Bool) -> Fase {
        var f = pressPisoMancuernas(abajo: abajo)
        let m = f.maniqui
        f.equipo = [Lado.derecho, .izquierdo].map { lado in
            let p = m.palma(lado)
            let codo = m.punto(en: lado == .derecho ? .codoD : .codoI)
            let atras = simd_normalize(codo - p)
            return .kettlebell(centro: p + atras * 0.09 + [0, 0.02, 0], arriba: -atras)
        }
        return f
    }

    // MARK: - Tríceps

    /// Tríceps con barra V: el tríceps en polea con las manos juntas y la barra en V colgando del cable.
    static func tricepsBarraV(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: 10, cuello: -6, pies: 0.15, rodillas: 0.03)
        let codo = m.punto(en: .hombroD) + [0.03, -Proporciones.brazo, 0.01]
        let mano: V3 = abajo ? codo + [0.16, -0.30, -0.12] : codo + [0.30, 0.10, -0.12]
        m.brazos(.objetivo(mano, polo: [-1, 0.1, 0.25]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let centro = (manos[0] + manos[1]) / 2
        let pico = centro + [0, 0.12, 0]
        let rueda = V3(0.80, 2.05, -0.05)
        return Fase(maniqui: m, equipo: [
            .torre(polea: rueda, haciaX: -1), .cable(desde: rueda, hasta: pico),
            .tubo(de: pico, a: manos[0] + [0, 0, 0.05], radio: 0.016),
            .tubo(de: pico, a: manos[1] - [0, 0, 0.05], radio: 0.016),
        ])
    }

    /// Extensión en polea sobre la cabeza a un brazo: de espaldas a la polea, el estribo en la mano derecha; la
    /// izquierda en la cintura.
    static func extensionPoleaUnBrazo(extendido: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.02, inclinacion: 10, cuello: -6, pies: 0.15, adelante: 0.05, rodillas: 0.04)
        let h = m.punto(en: .hombroD)
        let arriba = m.direccion(en: .torax, [0.10, 1, 0])
        let mano: V3
        let polo: V3
        if extendido {
            mano = h + simd_normalize(arriba) * 0.58 + [0, 0, -0.06]
            polo = [-0.4, -1, 0.3]
        } else {
            mano = m.punto(en: .cabeza, [-0.15, 0.02, 0.02])
            polo = m.direccion(en: .torax, [0.9, 0.9, 0.2])
        }
        m.brazo(.derecho, .objetivo(mano, polo: polo))
        m.brazo(.izquierdo, .angulos(flexion: 2, abduccion: 8, rotacion: 0, doblez: 12))
        let p = m.palma(.derecho)
        let rueda = V3(-0.75, 1.05, p.z)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: p + simd_normalize(rueda - p) * 0.09,
                                                       agarre: .estribo(eje: [0, 0, 1]), manos: [p]))
    }

    /// Tríceps con banda: la postura del tríceps en polea con la banda amarrada arriba de un poste al frente.
    static func tricepsBanda(abajo: Bool) -> Fase {
        var f = tricepsPolea(abajo: abajo)
        let m = f.maniqui
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let poste = V3(0.85, 0, 0)
        let nudo = V3(poste.x - 0.03, 1.95, 0)
        f.equipo = [.tubo(de: poste, a: poste + [0, 2.05, 0], radio: 0.03),
                    .caja(tam: [0.30, 0.04, 0.30], centro: [poste.x, 0.02, 0]),
                    .banda(puntos: [d, nudo, i], radio: 0.012)]
        return f
    }

    /// Extensión con banda sobre la cabeza: un pie adelante; la banda sale de debajo del pie de atrás y sube por la
    /// espalda a las manos.
    static func extensionBanda(extendido: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.04, 0.92, 0], inclinacion: 6, cuello: -4)
        m.pierna(.derecho, .objetivo([0.24, Proporciones.tobillo, 0.13], polo: [1, 0, 0.1]), pie: .plano(abierto: 6))
        m.pierna(.izquierdo, .objetivo([-0.34, Proporciones.tobillo + 0.03, -0.13], polo: [1, 0, -0.1]), pie: .angulo(24))
        let h = m.punto(en: .hombroD)
        let arriba = m.direccion(en: .torax, [0.10, 1, 0])
        let mano: V3
        let polo: V3
        if extendido {
            mano = h + simd_normalize(arriba) * 0.58 + [0, 0, -0.10]
            polo = [-0.4, -1, 0.3]
        } else {
            mano = m.punto(en: .cabeza, [-0.16, 0.04, 0.07])
            polo = m.direccion(en: .torax, [0.9, 0.8, 0.25])
        }
        m.brazos(.objetivo(mano, polo: polo))
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let centro = (d + i) / 2
        let pie = m.punto(en: .tobilloI) + [0.08, -0.06, 0]
        let espalda = m.punto(en: .torax, [-0.16, 0.10, 0])
        return Fase(maniqui: m, equipo: [.banda(puntos: [pie, espalda, centro], radio: 0.012)])
    }
}
