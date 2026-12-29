import simd

/// Tanda 11 de la biblioteca ampliada (cada movimiento con el equipo con que se hace): espalda, bíceps y antebrazo. Casi
/// todos reutilizan una postura que ya existe con otro equipo o agarre (la banda, la pesa rusa, la barra Z, la Smith, la
/// máquina de palancas); el remo foca, el pullover y la extensión lumbar en máquina tienen postura propia.
extension Ejercicios {
    static let tanda11: [Ejercicio] = [
        // Espalda
        Ejercicio(id: "negative-pull-up", nombre: "Dominadas negativas", grupo: .espalda,
                  inicio: dominadas(arriba: true), final: dominadas(arriba: false)),
        Ejercicio(id: "band-lat-pulldown", nombre: "Jalón con banda", grupo: .espalda,
                  inicio: jalonBanda(abajo: false), final: jalonBanda(abajo: true)),
        Ejercicio(id: "single-arm-machine-row", nombre: "Remo a un brazo en máquina", grupo: .espalda,
                  inicio: remoMaquinaUnBrazo(jalado: false), final: remoMaquinaUnBrazo(jalado: true)),
        Ejercicio(id: "machine-low-row", nombre: "Remo bajo en máquina", grupo: .espalda,
                  inicio: remoBajoMaquina(jalado: false), final: remoBajoMaquina(jalado: true)),
        Ejercicio(id: "wide-grip-cable-row", nombre: "Remo en polea baja con agarre abierto", grupo: .espalda,
                  inicio: remoPoleaAbierto(jalado: false), final: remoPoleaAbierto(jalado: true)),
        Ejercicio(id: "seal-row", nombre: "Remo foca", grupo: .espalda,
                  inicio: remoFoca(arriba: false), final: remoFoca(arriba: true)),
        Ejercicio(id: "band-row", nombre: "Remo con banda", grupo: .espalda,
                  inicio: remoBanda(jalado: false), final: remoBanda(jalado: true)),
        Ejercicio(id: "machine-pullover", nombre: "Pullover en máquina", grupo: .espalda,
                  inicio: pulloverMaquina(abajo: false), final: pulloverMaquina(abajo: true)),
        Ejercicio(id: "machine-back-extension", nombre: "Extensión lumbar en máquina", grupo: .espalda,
                  inicio: extensionLumbarMaquina(atras: false), final: extensionLumbarMaquina(atras: true)),
        Ejercicio(id: "single-arm-machine-pulldown", nombre: "Jalón a un brazo en máquina", grupo: .espalda,
                  inicio: jalonMaquinaUnBrazo(abajo: false), final: jalonMaquinaUnBrazo(abajo: true)),
        Ejercicio(id: "smith-deadlift", nombre: "Peso muerto en Smith", grupo: .espalda,
                  inicio: pesoMuertoSmith(arriba: false), final: pesoMuertoSmith(arriba: true)),
        Ejercicio(id: "kettlebell-deadlift", nombre: "Peso muerto con pesa rusa", grupo: .espalda,
                  inicio: pesoMuertoPesaRusa(arriba: false), final: pesoMuertoPesaRusa(arriba: true)),
        Ejercicio(id: "gorilla-row", nombre: "Remo gorila", grupo: .espalda,
                  inicio: remoGorila(arriba: false), final: remoGorila(arriba: true)),

        // Bíceps y antebrazo
        Ejercicio(id: "band-curl", nombre: "Curl con banda", grupo: .brazos,
                  inicio: curlBanda(arriba: false), final: curlBanda(arriba: true)),
        Ejercicio(id: "seated-db-curl", nombre: "Curl sentado con mancuernas", grupo: .brazos,
                  inicio: curlSentado(arriba: false), final: curlSentado(arriba: true)),
        Ejercicio(id: "db-reverse-curl", nombre: "Curl invertido con mancuernas", grupo: .brazos,
                  inicio: curlInvertidoMancuernas(arriba: false), final: curlInvertidoMancuernas(arriba: true)),
        Ejercicio(id: "cable-reverse-curl", nombre: "Curl invertido en polea", grupo: .brazos,
                  inicio: curlInvertidoPolea(arriba: false), final: curlInvertidoPolea(arriba: true)),
        Ejercicio(id: "ez-reverse-curl", nombre: "Curl invertido con barra Z", grupo: .brazos,
                  inicio: curlInvertidoBarraZ(arriba: false), final: curlInvertidoBarraZ(arriba: true)),
        Ejercicio(id: "curl-21s", nombre: "Curl 21", grupo: .brazos,
                  inicio: curlBarra(arriba: false), final: curl21(mitad: true)),
        Ejercicio(id: "trx-curl", nombre: "Curl en TRX", grupo: .brazos,
                  inicio: curlTRX(arriba: false), final: curlTRX(arriba: true)),
        Ejercicio(id: "plate-curl", nombre: "Curl con disco", grupo: .brazos,
                  inicio: curlDisco(arriba: false), final: curlDisco(arriba: true)),
        Ejercicio(id: "alternating-hammer-curl", nombre: "Curl martillo alterno", grupo: .brazos,
                  inicio: curlMartilloAlterno(arriba: false), final: curlMartilloAlterno(arriba: true)),
        Ejercicio(id: "db-wrist-curl", nombre: "Curl de muñeca con mancuernas", grupo: .brazos,
                  inicio: curlMunecaMancuernas(arriba: false, palmasArriba: true),
                  final: curlMunecaMancuernas(arriba: true, palmasArriba: true)),
        Ejercicio(id: "db-reverse-wrist-curl", nombre: "Curl de muñeca invertido con mancuernas", grupo: .brazos,
                  inicio: curlMunecaMancuernas(arriba: false, palmasArriba: false),
                  final: curlMunecaMancuernas(arriba: true, palmasArriba: false)),
    ]

    // MARK: - Espalda

    /// Jalón con banda: de rodillas frente a la barra de dominadas, la banda colgada de ella hasta cada mano.
    static func jalonBanda(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.deRodillas(x: -0.10, inclinacion: abajo ? -8 : 0, cuello: abajo ? -6 : -14)
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.12, h.y - 0.04, 0.34] : [h.x + 0.16, h.y + 0.54, 0.30]
        m.brazos(.objetivo(mano, polo: abajo ? [-0.6, -1, 0.7] : [0, -0.2, 1]))
        let alto: Float = 1.85
        let ancla = V3(h.x + 0.30, alto, 0)
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        return Fase(maniqui: m, equipo: [
            .barraDominadas(altura: alto, x: ancla.x),
            .banda(puntos: [d, ancla + [0, 0, 0.05], ancla - [0, 0, 0.05], i], radio: 0.011),
        ])
    }

    /// Remo a un brazo en máquina: el remo en máquina con el pecho en el cojín; jala el brazo derecho y el izquierdo
    /// se queda estirado en su mango.
    static func remoMaquinaUnBrazo(jalado: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.46, 0)
        m.sentado(asiento: asiento, respaldo: -6, cuello: -4, pies: [0.46, 0.12, 0.17])
        let h = m.punto(en: .hombroD), hI = m.punto(en: .hombroI)
        let mano: V3 = jalado ? [h.x + 0.00, h.y - 0.14, 0.27] : [h.x + 0.56, h.y - 0.10, 0.22]
        m.brazo(.derecho, .objetivo(mano, polo: jalado ? [-1, 0.1, 0.5] : [-0.2, -1, 0.6]))
        m.brazo(.izquierdo, .objetivo([hI.x + 0.56, hI.y - 0.10, -0.22], polo: [-0.2, -1, -0.6]))
        let pivote = V3(0.78, 1.70, 0.24)
        var equipo: [Equipo] = Maquinas.asiento(asiento, respaldo: nil)
        equipo += [
            .caja(tam: [0.07, 0.40, 0.34], centro: [0.34, 1.08, 0], giro: 6, chaflan: 0.025),
            .tubo(de: [0.38, 0.88, 0], a: [0.78, 0.80, 0], radio: 0.025),
            .caja(tam: [0.30, 0.04, 0.42], centro: [0.52, 0.06, 0], giro: 0),
            .caja(tam: [0.06, 0.20, 0.40], centro: [0.56, 0.14, 0], giro: -20),
        ]
        equipo += Maquinas.columna(x: 0.82, alto: 1.8)
        equipo += Maquinas.palanca(pivote: pivote, mano: m.palma(.derecho) + [0, 0, 0.06], mango: [0, 1, 0])
        equipo += Maquinas.palanca(pivote: espejo(pivote), mano: m.palma(.izquierdo) - [0, 0, 0.06], mango: [0, 1, 0])
        equipo.append(.caja(tam: [0.10, 0.10, 0.60], centro: [pivote.x, pivote.y, 0]))
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Remo bajo en máquina: el pecho en el cojín y los mangos abajo al frente, sobre palancas que salen del piso;
    /// las manos llegan a la cadera.
    static func remoBajoMaquina(jalado: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.46, 0)
        m.sentado(asiento: asiento, respaldo: jalado ? -2 : -10, cuello: -4, pies: [0.46, 0.12, 0.17])
        let h = m.punto(en: .hombroD)
        let mano: V3 = jalado ? [h.x - 0.06, h.y - 0.40, 0.25] : [h.x + 0.50, h.y - 0.34, 0.22]
        m.brazos(.objetivo(mano, polo: jalado ? [-1, 0.3, 0.3] : [-0.3, -1, 0.4]))
        let pivote = V3(0.80, 0.22, 0.26)
        var equipo: [Equipo] = Maquinas.asiento(asiento, respaldo: nil)
        equipo += [
            .caja(tam: [0.07, 0.40, 0.34], centro: [0.32, 1.02, 0], giro: 8, chaflan: 0.025),
            .tubo(de: [0.36, 0.82, 0], a: [0.84, 0.80, 0], radio: 0.025),
            .tubo(de: [0.84, 0.04, 0], a: [0.84, 0.80, 0], radio: 0.04),
            .caja(tam: [0.30, 0.04, 0.42], centro: [0.52, 0.06, 0], giro: 0),
            .caja(tam: [0.06, 0.20, 0.40], centro: [0.56, 0.14, 0], giro: -20),
            .caja(tam: [0.10, 0.10, 0.62], centro: [pivote.x, pivote.y, 0]),
            .caja(tam: [0.60, 0.04, 0.50], centro: [0.70, 0.02, 0]),
        ]
        equipo += Maquinas.palanca(pivote: pivote, mano: m.palma(.derecho) + [0, 0, 0.06], mango: [0, 1, 0])
        equipo += Maquinas.palanca(pivote: espejo(pivote), mano: m.palma(.izquierdo) - [0, 0, 0.06], mango: [0, 1, 0])
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Remo en polea baja con agarre abierto: la barra larga con las manos más abiertas que los hombros; los codos
    /// salen hacia los lados y la barra llega a la parte baja del pecho.
    static func remoPoleaAbierto(jalado: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.12, 0.40, 0)
        m.sentado(asiento: asiento, respaldo: jalado ? 4 : -16, cuello: jalado ? 4 : -8,
                  pies: [0.50, 0.30, 0.13], polo: [1, 0.7, 0.2], pie: .angulo(-12))
        let h = m.punto(en: .hombroD)
        let mano: V3 = jalado ? m.punto(en: .torax, [0.20, 0.06, 0.30]) : [h.x + 0.52, h.y - 0.12, 0.30]
        m.brazos(.objetivo(mano, polo: jalado ? [-0.6, 0.2, 1] : [-0.3, -1, 0.5]))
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
        equipo += Maquinas.polea(rueda, enganche: centro, agarre: .barra(largo: 0.86), manos: manos, haciaX: -1)
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Remo foca: boca abajo en un banco alto con los brazos colgando a los lados; la barra sube hasta tocar el banco
    /// por abajo.
    static func remoFoca(arriba: Bool) -> Fase {
        var m = Maniqui()
        let alto: Float = 0.80
        m.bocaAbajo(sobre: alto, x: -0.10, cuello: -14)
        m.piernas(.angulos(flexion: -4, abduccion: 3, doblez: 6), pie: .angulo(10))
        let h = m.punto(en: .hombroD)
        let barra: V3 = arriba ? [h.x + 0.02, alto - 0.10, 0] : [h.x + 0.04, h.y - 0.585, 0]
        m.brazos(.objetivo(barra + [0, 0, 0.27], polo: arriba ? [-0.4, 1, 0.6] : [-0.4, 0.1, 1]))
        return Fase(maniqui: m, equipo: [
            .caja(tam: [1.45, 0.08, 0.30], centro: [-0.18, alto - 0.04, 0], chaflan: 0.025),
            .tubo(de: [-0.80, 0.04, 0], a: [-0.80, alto - 0.08, 0], radio: 0.03),
            .tubo(de: [h.x + 0.20, 0.04, 0], a: [h.x + 0.20, alto - 0.08, 0], radio: 0.03),
            .caja(tam: [0.40, 0.03, 0.40], centro: [-0.80, 0.015, 0]),
            .caja(tam: [0.40, 0.03, 0.40], centro: [h.x + 0.20, 0.015, 0]),
            .barra(centro: barra),
        ], giro: 20)
    }

    /// Remo con banda: de pie frente a un poste con la banda a la altura del pecho; los codos van atrás.
    static func remoBanda(jalado: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.10, inclinacion: 4, cuello: -2, pies: 0.15, rodillas: 0.03)
        let h = m.punto(en: .hombroD)
        let mano: V3 = jalado ? m.punto(en: .torax, [0.10, -0.04, 0.24]) : [h.x + 0.56, h.y - 0.12, 0.20]
        m.brazos(.objetivo(mano, polo: jalado ? [-1, 0.2, 0.4] : [-0.3, -1, 0.4]))
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let ancla = V3(1.05, h.y - 0.12, 0)
        return Fase(maniqui: m, equipo: [
            .caja(tam: [0.10, 1.80, 0.10], centro: [ancla.x + 0.07, 0.90, 0], chaflan: 0.015),
            .caja(tam: [0.40, 0.03, 0.40], centro: [ancla.x + 0.07, 0.015, 0]),
            .banda(puntos: [d, ancla + [0, 0, 0.04], ancla - [0, 0, 0.04], i], radio: 0.011),
        ])
    }

    /// Pullover en máquina: sentado con el respaldo, los codos en los cojines; los brazos bajan en arco desde arriba
    /// de la cabeza hasta el abdomen, con el eje de la máquina a la altura de los hombros.
    static func pulloverMaquina(abajo: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.46, 0)
        m.sentado(asiento: asiento, respaldo: 8, cuello: -4, pies: [0.46, Proporciones.tobillo, 0.17])
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.30, h.y - 0.36, 0.20] : [h.x - 0.06, h.y + 0.50, 0.20]
        m.brazos(.objetivo(mano, polo: abajo ? [1, -0.4, 0.4] : [1, 0.2, 0.6]))
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let eje = V3(h.x, h.y, 0.36)
        var equipo: [Equipo] = Maquinas.asiento(asiento, respaldo: 8, alto: 0.80)
        equipo += [
            .tubo(de: d + [0, 0, 0.04], a: i - [0, 0, 0.04], radio: 0.018),
            .tubo(de: eje, a: d + [0, 0, 0.12], radio: 0.022),
            .tubo(de: espejo(eje), a: i - [0, 0, 0.12], radio: 0.022),
            .volante(centro: eje + [0, 0, 0.02], radio: 0.07, grosor: 0.04),
            .tubo(de: eje + [-0.05, 0, 0.02], a: [eje.x - 0.10, 0.04, 0.36], radio: 0.03),
        ]
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Extensión lumbar en máquina: sentado con la almohadilla en la espalda alta y los brazos cruzados; el tronco va
    /// de inclinado al frente a derecho.
    static func extensionLumbarMaquina(atras: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.48, 0)
        m.sentado(asiento: asiento, respaldo: atras ? 6 : -34, cuello: atras ? 0 : -14,
                  pies: [0.40, 0.14, 0.17], pie: .angulo(-6))
        m.brazo(.derecho, .objetivo(m.punto(en: .torax, [0.16, 0.21, -0.12]), polo: m.direccion(en: .torax, [0.2, -1, 0.6])))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .torax, [0.22, 0.15, 0.12]), polo: m.direccion(en: .torax, [0.2, -1, -0.6])))
        let cojin = m.punto(en: .torax, [-0.15, 0.16, 0])
        let pivote = V3(asiento.x - 0.16, asiento.y + 0.04, 0.26)
        var equipo: [Equipo] = Maquinas.asiento(asiento, respaldo: nil)
        equipo += [
            .caja(tam: [0.07, 0.26, 0.38], centro: cojin, giro: atras ? -6 : 34, chaflan: 0.025),
            .tubo(de: cojin + [-0.04, 0, 0.20], a: pivote, radio: 0.022),
            .volante(centro: pivote, radio: 0.06, grosor: 0.04),
            .caja(tam: [0.30, 0.04, 0.42], centro: [0.42, 0.06, 0]),
        ]
        equipo += Maquinas.columna(x: -0.60, alto: 1.4)
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Jalón a un brazo en máquina de palancas: el jalón en máquina con un solo mango; la otra mano en el rodillo.
    static func jalonMaquinaUnBrazo(abajo: Bool) -> Fase {
        var m = Maniqui()
        let asiento = sentadoEnJalon(&m, abajo: abajo)
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.10, h.y - 0.08, h.z + 0.10] : [h.x + 0.15, h.y + 0.54, 0.36]
        m.brazo(.derecho, .objetivo(mano, polo: abajo ? [-0.5, -1, 0.7] : [0, -0.2, 1]))
        m.brazo(.izquierdo, .objetivo([0.27, 0.795, -0.15], polo: [-1, -0.2, -0.5]), muneca: 40)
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
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Peso muerto en Smith: el peso muerto con la barra entre las guías.
    static func pesoMuertoSmith(arriba: Bool) -> Fase {
        var f = pesoMuerto(arriba: arriba)
        if case let .barra(c, _, _, _) = f.equipo.first { f.equipo.append(.smith(x: c.x)) }
        return f
    }

    /// Peso muerto con pesa rusa: una sola pesa entre los pies, tomada del asa con las dos manos.
    static func pesoMuertoPesaRusa(arriba: Bool) -> Fase {
        var m = Maniqui()
        if arriba {
            m.dePie(x: -0.015, inclinacion: -2, pies: 0.17)
        } else {
            m.bisagra(inclinacion: 52, rodillas: 0.9, pies: 0.17, cuello: -22, cadera: [-0.30, 0.66, 0])
        }
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.08, h.y - 0.60, 0.05], polo: [-0.3, 0, 1]))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [.kettlebell(centro: c - [0, 0.15, 0])])
    }

    /// Remo gorila: piernas abiertas y el tronco casi paralelo al piso; una pesa rusa sube a la cadera mientras la
    /// otra se queda en el piso.
    static func remoGorila(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.bisagra(inclinacion: 70, rodillas: 0.7, pies: 0.30, cuello: -24, cadera: [-0.26, 0.70, 0])
        let h = m.punto(en: .hombroD), hI = m.punto(en: .hombroI)
        let piso: Float = 0.30
        m.brazo(.izquierdo, .objetivo([hI.x + 0.04, piso, -0.14], polo: [-0.4, 0.1, -1]))
        let mano: V3 = arriba ? m.punto(en: .torax, [0.02, -0.06, 0.22]) : [h.x + 0.04, piso, 0.14]
        m.brazo(.derecho, .objetivo(mano, polo: arriba ? [-0.6, 1, 0.3] : [-0.4, 0.1, 1]))
        return Fase(maniqui: m, equipo: [.kettlebell(centro: m.palma(.derecho) - [0, 0.15, 0]),
                                         .kettlebell(centro: m.palma(.izquierdo) - [0, 0.15, 0])])
    }

    // MARK: - Bíceps y antebrazo

    /// Curl con banda: el curl con mancuernas con la banda que sale de debajo de los pies a cada mano.
    static func curlBanda(arriba: Bool) -> Fase {
        var f = curlMancuernas(arriba: arriba)
        let m = f.maniqui
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let pieD = m.punto(en: .tobilloD) + [0.06, -0.06, 0], pieI = m.punto(en: .tobilloI) + [0.06, -0.06, 0]
        f.equipo = [.banda(puntos: [d, pieD, pieI, i], radio: 0.011)]
        return f
    }

    /// Curl sentado con mancuernas: sentado en un banco atravesado, el tronco derecho.
    static func curlSentado(arriba: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.08, 0.44, 0)
        m.sentado(asiento: asiento, respaldo: 0, cuello: -4, pies: [asiento.x + 0.46, Proporciones.tobillo, 0.18])
        if arriba {
            m.brazos(.angulos(flexion: 14, abduccion: 10, rotacion: 0, doblez: 128))
        } else {
            m.brazos(.angulos(flexion: 2, abduccion: 14, rotacion: 0, doblez: 8))
        }
        return Fase(maniqui: m, equipo: bancoTransversal(x: asiento.x) + m.mancuernas(eje: [0, 0, 1]))
    }

    /// Los brazos del curl invertido (palmas abajo, muñecas rectas).
    static func brazosCurlInvertido(_ m: inout Maniqui, arriba: Bool) {
        if arriba {
            m.brazos(.angulos(flexion: 12, abduccion: 4, rotacion: 0, doblez: 100), muneca: -34)
        } else {
            m.brazos(.angulos(flexion: 6, abduccion: 4, rotacion: 0, doblez: 12), muneca: -26)
        }
        m.girarPalma(.derecho, 170); m.girarPalma(.izquierdo, 170)
    }

    /// Curl invertido con mancuernas: palmas abajo, una mancuerna en cada mano con el mango atravesado.
    static func curlInvertidoMancuernas(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: arriba ? -2 : 0)
        brazosCurlInvertido(&m, arriba: arriba)
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [0, 0, 1]))
    }

    /// Curl invertido en polea: palmas abajo con la barra recta de la polea baja.
    static func curlInvertidoPolea(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: arriba ? -2 : 0, pies: 0.15)
        brazosCurlInvertido(&m, arriba: arriba)
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let centro = (manos[0] + manos[1]) / 2
        let rueda = V3(0.62, 0.16, 0)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: centro, agarre: .barra(largo: 0.46), manos: manos, haciaX: -1))
    }

    /// Curl invertido con barra Z: palmas abajo en las curvas de afuera.
    static func curlInvertidoBarraZ(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: arriba ? -2 : 0)
        brazosCurlInvertido(&m, arriba: arriba)
        return Fase(maniqui: m, equipo: [barraZ(m)])
    }

    /// Curl 21: el curl con barra hasta la mitad (los antebrazos paralelos al piso), la primera de sus tres partes.
    static func curl21(mitad: Bool) -> Fase {
        var m = Maniqui()
        m.dePie()
        m.brazos(.angulos(flexion: 8, abduccion: 4, rotacion: 0, doblez: mitad ? 86 : 14))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [.barra(centro: c, largo: 1.25, radioDisco: 0.15)])
    }

    /// Curl en TRX: inclinado hacia atrás colgado de las asas con las palmas arriba; los codos se quedan altos y las
    /// manos llegan a la frente.
    static func curlTRX(arriba: Bool) -> Fase {
        var m = Maniqui()
        let tobillo = V3(0.55, 0.07, 0)
        let ang: Float = arriba ? 66 : 56
        let dir = V3(-cos(rad(ang)), sin(rad(ang)), 0)
        let cadera = tobillo + dir * 0.905
        m.tronco(cadera: cadera, inclinacion: -(90 - ang), cuello: arriba ? 4 : 0)
        m.piernas(.objetivo([tobillo.x, tobillo.y, 0.12], polo: [0, 1, 0]), pie: .angulo(10))
        let ancla = V3(-0.30, 2.55, 0)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? m.punto(en: .cabeza, [0.12, 0.04, 0.14]) : h + simd_normalize(ancla - h) * 0.57 + [0, 0, -0.02]
        m.brazos(.objetivo(mano, polo: arriba ? [0.5, -1, 0.6] : [0.3, -0.3, 1]))
        m.girarPalma(.derecho, -60); m.girarPalma(.izquierdo, -60)
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        return Fase(maniqui: m, equipo: [
            .banda(puntos: [ancla, d + [0, 0.05, 0]], radio: 0.012),
            .banda(puntos: [ancla, i + [0, 0.05, 0]], radio: 0.012),
            .tubo(de: d + [0, 0, -0.06], a: d + [0, 0, 0.06], radio: 0.016),
            .tubo(de: i + [0, 0, -0.06], a: i + [0, 0, 0.06], radio: 0.016),
            .caja(tam: [0.10, 0.06, 0.10], centro: ancla, chaflan: 0.01),
        ], giro: 180)
    }

    /// Curl con disco: las dos manos a los lados de un disco que sube de los muslos al pecho con los codos pegados.
    static func curlDisco(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: arriba ? -2 : 0, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x + 0.24, h.y - 0.08, 0.16] : [h.x + 0.14, h.y - 0.56, 0.16]
        m.brazos(.objetivo(mano, polo: arriba ? [-1, -0.4, 0.3] : [-0.4, 0, 1]))
        m.girarPalma(.derecho, -70); m.girarPalma(.izquierdo, -70)
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2 + [0.03, 0, 0]
        return Fase(maniqui: m, equipo: [.disco(centro: c, eje: [1, 0, 0], radio: 0.16)])
    }

    /// Curl martillo alterno: el martillo con un brazo arriba mientras el otro espera abajo.
    static func curlMartilloAlterno(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie()
        m.brazo(.izquierdo, .angulos(flexion: 2, abduccion: 7, rotacion: 0, doblez: 8))
        m.brazo(.derecho, arriba ? .angulos(flexion: 14, abduccion: 6, rotacion: 0, doblez: 128)
                                 : .angulos(flexion: 2, abduccion: 7, rotacion: 0, doblez: 8))
        return Fase(maniqui: m, equipo: [.mancuerna(centro: m.palma(.derecho), eje: m.pulgar(.derecho)),
                                         .mancuerna(centro: m.palma(.izquierdo), eje: espejo(m.pulgar(.derecho)))])
    }

    /// Curl de muñeca con mancuernas: sentado con los antebrazos en los muslos; solo las muñecas suben las mancuernas,
    /// con las palmas arriba (flexión) o abajo (extensión).
    static func curlMunecaMancuernas(arriba: Bool, palmasArriba: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.10, 0.44, 0)
        m.sentado(asiento: asiento, respaldo: -30, lumbar: 4, cuello: -18, pies: [asiento.x + 0.46, Proporciones.tobillo, 0.16])
        let rod = m.punto(en: .rodillaD)
        let codo = m.punto(en: .musloD) + (rod - m.punto(en: .musloD)) * 0.35 + [0, 0.07, -0.02]
        let muneca = V3(rod.x + 0.10, rod.y + 0.05, rod.z - 0.01)
        let dir = simd_normalize(muneca - codo)
        m.brazos(.objetivo(codo + dir * (Proporciones.antebrazo + Proporciones.palma), polo: [0, -1, 0.3]),
                 muneca: arriba ? 65 : -65)
        m.girarPalma(.derecho, palmasArriba ? -90 : 90); m.girarPalma(.izquierdo, palmasArriba ? -90 : 90)
        return Fase(maniqui: m, equipo: bancoTransversal(x: asiento.x) + m.mancuernas(eje: [0, 0, 1]))
    }
}
