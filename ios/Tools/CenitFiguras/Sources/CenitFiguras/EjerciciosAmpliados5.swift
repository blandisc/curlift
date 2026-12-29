import simd

/// Tanda 5 de la biblioteca ampliada: pierna y glúteo. Las variantes de zancada buscan su diferencia visible: la sentadilla
/// dividida empieza ya con un pie adelante (la zancada empieza de pie), la zancada hacia atrás deja el pie de adelante donde
/// estaba y el tronco se inclina, la lateral abre de lado y la cruzada lleva el pie de atrás por detrás del otro.
extension Ejercicios {
    static let tanda5: [Ejercicio] = [
        Ejercicio(id: "box-squat", nombre: "Sentadilla al cajón", grupo: .pierna, foco: focoPierna,
                  inicio: sentadillaCajon(abajo: false), final: sentadillaCajon(abajo: true)),
        Ejercicio(id: "pendulum-squat", nombre: "Sentadilla péndulo", grupo: .pierna, foco: focoPierna,
                  inicio: sentadillaPendulo(abajo: false), final: sentadillaPendulo(abajo: true)),
        Ejercicio(id: "sissy-squat", nombre: "Sentadilla sissy", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: sentadillaSissy(abajo: false), final: sentadillaSissy(abajo: true)),
        Ejercicio(id: "split-squat", nombre: "Sentadilla dividida", grupo: .pierna, foco: focoPierna,
                  inicio: sentadillaDividida(abajo: false), final: sentadillaDividida(abajo: true)),
        Ejercicio(id: "jump-squat", nombre: "Sentadilla con salto", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: sentadillaSalto(arriba: false), final: sentadillaSalto(arriba: true)),
        Ejercicio(id: "wall-sit", nombre: "Sentadilla en pared", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: sentadillaPared(abajo: false), final: sentadillaPared(abajo: true)),
        Ejercicio(id: "standing-leg-curl", nombre: "Curl femoral de pie", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: curlFemoralDePie(doblado: false), final: curlFemoralDePie(doblado: true)),
        Ejercicio(id: "nordic-curl", nombre: "Curl nórdico", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: curlNordico(abajo: false), final: curlNordico(abajo: true)),
        Ejercicio(id: "single-leg-rdl", nombre: "Peso muerto a una pierna", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: rumanoUnaPierna(abajo: false), final: rumanoUnaPierna(abajo: true)),
        Ejercicio(id: "trap-bar-deadlift", nombre: "Peso muerto con barra hexagonal", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: pesoMuertoHex(arriba: false), final: pesoMuertoHex(arriba: true)),
        Ejercicio(id: "reverse-lunge", nombre: "Zancadas hacia atrás", grupo: .pierna, foco: focoPierna,
                  inicio: zancadaAtras(abajo: false), final: zancadaAtras(abajo: true)),
        Ejercicio(id: "lateral-lunge", nombre: "Zancadas laterales", grupo: .pierna, foco: [.tronco, .piernas, .carga],
                  inicio: zancadaLateral(abajo: false), final: zancadaLateral(abajo: true)),
        Ejercicio(id: "curtsy-lunge", nombre: "Zancada cruzada", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: zancadaCruzada(abajo: false), final: zancadaCruzada(abajo: true)),
        Ejercicio(id: "step-up", nombre: "Subidas al cajón", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: subidaCajon(arriba: false), final: subidaCajon(arriba: true)),
        Ejercicio(id: "hip-adduction", nombre: "Aductor en máquina", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: maquinaCadera(abiertas: true, cojinAdentro: true),
                  final: maquinaCadera(abiertas: false, cojinAdentro: true)),
        Ejercicio(id: "hip-abduction", nombre: "Abductor en máquina", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: maquinaCadera(abiertas: false, cojinAdentro: false),
                  final: maquinaCadera(abiertas: true, cojinAdentro: false)),
        Ejercicio(id: "seated-calf-raise", nombre: "Pantorrilla sentado", grupo: .pierna, foco: [.piernas],
                  inicio: pantorrillaSentado(arriba: false), final: pantorrillaSentado(arriba: true)),
        Ejercicio(id: "single-leg-calf-raise", nombre: "Pantorrilla a una pierna", grupo: .pierna, foco: [.piernas],
                  inicio: pantorrillaUnaPierna(arriba: false), final: pantorrillaUnaPierna(arriba: true)),
        Ejercicio(id: "box-jump", nombre: "Saltos al cajón", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: saltoCajon(arriba: false), final: saltoCajon(arriba: true)),
        Ejercicio(id: "sled-push", nombre: "Empuje de trineo", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: empujeTrineo(paso: false), final: empujeTrineo(paso: true)),
        Ejercicio(id: "power-clean", nombre: "Cargada de potencia", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: cargada(arriba: false), final: cargada(arriba: true)),
        Ejercicio(id: "db-thruster", nombre: "Thruster con mancuernas", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: thruster(arriba: false), final: thruster(arriba: true)),
        Ejercicio(id: "cable-hip-abduction", nombre: "Abducción en polea", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: abduccionPolea(afuera: false), final: abduccionPolea(afuera: true)),
        Ejercicio(id: "cable-kickback", nombre: "Patada de glúteo en polea", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: patadaGluteoPolea(atras: false), final: patadaGluteoPolea(atras: true)),
        Ejercicio(id: "machine-glute-kickback", nombre: "Patada de glúteo en máquina", grupo: .pierna,
                  foco: [.tronco, .piernas],
                  inicio: patadaGluteoMaquina(atras: false), final: patadaGluteoMaquina(atras: true)),
        Ejercicio(id: "cable-pull-through", nombre: "Pull through en polea", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: pullThrough(arriba: false), final: pullThrough(arriba: true)),
    ]

    // MARK: - Sentadillas

    /// Sentadilla al cajón: la barra en la espalda; abajo se sienta un instante en el cajón con las espinillas casi
    /// verticales.
    static func sentadillaCajon(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.33, 0.56, 0], inclinacion: 38, lumbar: 0, toracica: -3, cuello: -20)
        } else {
            m.tronco(cadera: [-0.03, 0.955, 0], inclinacion: 3, cuello: -2)
        }
        let barra = m.punto(en: .torax, [-0.085, 0.262, 0])
        m.brazos(.objetivo(barra + m.direccion(en: .torax, [0, 0, 0.36]), polo: m.direccion(en: .torax, [-0.8, -1, 0.35])))
        m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.19], polo: [1, 0.05, 0.45]), pie: .plano(abierto: 20))
        return Fase(maniqui: m, equipo: [.caja(tam: [0.40, 0.44, 0.44], centro: [-0.40, 0.22, 0], chaflan: 0.02),
                                         .barra(centro: barra)])
    }

    /// Sentadilla péndulo: la espalda en el respaldo y los hombros bajo los cojines; el carro baja en arco desde un
    /// eje atrás y arriba, y la plataforma va inclinada.
    static func sentadillaPendulo(abajo: Bool) -> Fase {
        var m = Maniqui()
        let cadera: V3 = abajo ? [-0.30, 0.52, 0] : [-0.12, 0.98, 0]
        let ang: Float = abajo ? 30 : 10   // el respaldo se recuesta desde la vertical
        m.tronco(cadera: cadera, inclinacion: -ang, cuello: abajo ? -2 : 4)
        m.piernas(.objetivo([0.20, 0.17, 0.17], polo: [1, 0.1, 0.4]), pie: .angulo(-14))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo(h + [0.08, 0.12, 0.05], polo: [0.3, -1, 0.5]))
        let espalda = m.punto(en: .torax, [-0.16, 0.06, 0])
        let pivote = V3(-0.95, 1.85, 0)
        var equipo: [Equipo] = [
            .caja(tam: [0.07, 0.78, 0.40], centro: espalda + m.direccion(en: .torax, [0, -0.12, 0]), giro: ang,
                  chaflan: 0.025),
            .caja(tam: [0.16, 0.08, 0.13], centro: h + [-0.02, 0.09, 0.02], giro: ang),
            .caja(tam: [0.16, 0.08, 0.13], centro: espejo(h) + [-0.02, 0.09, -0.02], giro: ang),
            .caja(tam: [0.50, 0.05, 0.62], centro: [0.24, 0.12, 0], giro: 18, chaflan: 0.015),
            .tubo(de: [0.24, 0.05, 0], a: [0.24, 0.10, 0], radio: 0.03),
            .caja(tam: [1.70, 0.05, 0.70], centro: [-0.35, 0.025, 0]),
            .tubo(de: [-0.95, 0.05, 0.36], a: [-0.95, 1.90, 0.36], radio: 0.035),
            .tubo(de: [-0.95, 0.05, -0.36], a: [-0.95, 1.90, -0.36], radio: 0.035),
            .tubo(de: pivote + [0, 0, -0.40], a: pivote + [0, 0, 0.40], radio: 0.035),
        ]
        let respaldo = espalda + m.direccion(en: .torax, [-0.05, 0.20, 0])
        for s: Float in [-1, 1] {
            equipo.append(.tubo(de: pivote + [0, 0, s * 0.30], a: respaldo + [0, 0, s * 0.22], radio: 0.025))
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Sentadilla sissy: sobre las puntas, las rodillas van muy adelante y el tronco se recuesta en línea con los
    /// muslos; una mano se sostiene de un poste.
    static func sentadillaSissy(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            let rodilla = V3(0.30, 0.27, 0)
            let a: Float = 44   // del muslo respecto al piso, hacia atrás
            let cadera = rodilla + V3(-cos(rad(a)), sin(rad(a)), 0) * Proporciones.muslo
            m.tronco(cadera: cadera, inclinacion: -(90 - a) + 8, cuello: 16)
            m.piernas(.objetivo([0.0, 0.14, 0.13], polo: [1, 0, 0.12]), pie: .angulo(42))
        } else {
            m.tronco(cadera: [-0.02, 0.97, 0], inclinacion: -2, cuello: 0)
            m.piernas(.objetivo([0.0, 0.14, 0.13], polo: [1, 0, 0.12]), pie: .angulo(30))
        }
        let poste = V3(0.20, 0, -0.42)
        let h = m.punto(en: .hombroI)
        m.brazo(.izquierdo, .objetivo([poste.x - 0.03, h.y - 0.25, poste.z + 0.04], polo: [-0.2, -1, -0.4]))
        m.brazo(.derecho, .angulos(flexion: 70, abduccion: 8, rotacion: 0, doblez: 20))
        return Fase(maniqui: m, equipo: [.tubo(de: poste, a: poste + [0, 1.45, 0], radio: 0.03),
                                         .caja(tam: [0.30, 0.03, 0.30], centro: poste + [0, 0.015, 0])])
    }

    /// Sentadilla dividida: empieza ya con un pie adelante y el otro atrás sobre la punta; solo sube y baja la cadera.
    static func sentadillaDividida(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: abajo ? [-0.07, 0.57, 0] : [-0.07, 0.87, 0], inclinacion: 4, cuello: -2)
        m.pierna(.derecho, .objetivo([0.34, Proporciones.tobillo, 0.12], polo: [1, 0.1, 0.1]), pie: .plano(abierto: 6))
        m.pierna(.izquierdo, .objetivo([-0.52, 0.11, -0.12], polo: abajo ? [0.6, -1, 0] : [1, -0.2, 0]),
                 pie: .angulo(abajo ? 52 : 44))
        // Una mancuerna al pecho (como la copa): se distingue de las zancadas con mancuernas a los lados.
        let centro = m.punto(en: .torax, [0.20, 0.06, 0])
        let arriba = m.direccion(en: .torax, [0, 1, 0])
        let tope = centro + arriba * 0.10
        m.brazos(.objetivo(tope + m.direccion(en: .torax, [0.02, -0.02, 0.075]), polo: m.direccion(en: .torax, [0.1, -1, 0.35])))
        return Fase(maniqui: m, equipo: [.mancuerna(centro: centro, eje: arriba)])
    }

    /// Sentadilla con salto: abajo en cuclillas con los brazos atrás; arriba en el aire, el cuerpo estirado y las
    /// puntas de los pies hacia abajo.
    static func sentadillaSalto(arriba: Bool) -> Fase {
        var m = Maniqui()
        if arriba {
            m.tronco(cadera: [-0.02, 0.955, 0], inclinacion: -2, cuello: 0)
            m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.15], polo: [1, 0, 0.2]), pie: .angulo(55))
            m.brazos(.angulos(flexion: -20, abduccion: 14, rotacion: 0, doblez: 10))
            m.raiz.y += 0.20
        } else {
            m.tronco(cadera: [-0.25, 0.58, 0], inclinacion: 40, lumbar: 0, toracica: -3, cuello: -18)
            m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.165], polo: [1, 0.05, 0.38]), pie: .plano(abierto: 16))
            m.brazos(.angulos(flexion: -40, abduccion: 10, rotacion: 0, doblez: 8))
        }
        return Fase(maniqui: m, equipo: [])
    }

    /// Sentadilla en pared: la espalda pegada a la pared; baja hasta que los muslos quedan paralelos al piso y las
    /// rodillas sobre los tobillos.
    static func sentadillaPared(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.28, 0.52, 0], inclinacion: 0, cuello: 0)
            m.piernas(.objetivo([0.16, Proporciones.tobillo, 0.15], polo: [1, 0.3, 0.2]), pie: .plano(abierto: 8))
        } else {
            m.tronco(cadera: [-0.30, 0.90, 0], inclinacion: 0, cuello: 0)
            m.piernas(.objetivo([0.10, Proporciones.tobillo, 0.15], polo: [1, 0, 0.2]), pie: .plano(abierto: 8))
        }
        // Las manos al frente del pecho, lejos de los muslos (revisión ficha por ficha: abajo se apoyaban en los muslos,
        // justo el error que dice la guía).
        m.brazos(.objetivo(m.punto(en: .torax, [0.17, 0.15, 0.10]), polo: m.direccion(en: .torax, [0, -1, 0.8])))
        return Fase(maniqui: m, equipo: [.caja(tam: [0.06, 1.90, 0.90], centro: [-0.47, 0.95, 0], chaflan: 0.01)])
    }

    // MARK: - Femoral y bisagra

    /// Curl femoral de pie: de frente a la máquina, el muslo derecho contra el cojín; el talón sube hacia el glúteo.
    static func curlFemoralDePie(doblado: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.04, 0.955, 0], inclinacion: 14, cuello: -6)
        m.pierna(.izquierdo, .objetivo([0.02, Proporciones.tobillo, -0.13], polo: [1, 0, -0.1]), pie: .plano(abierto: 8))
        m.pierna(.derecho, .angulos(flexion: 10, abduccion: 2, doblez: doblado ? 100 : 6), pie: .angulo(6))
        let h = m.punto(en: .hombroD)
        let mango = V3(0.42, h.y - 0.24, 0.24)
        m.brazos(.objetivo(mango, polo: [-0.4, -1, 0.3]))
        let rodilla = m.punto(en: .rodillaD)
        let rodillo = m.punto(en: .tobilloD, [-0.075, 0.04, 0])
        var equipo: [Equipo] = Maquinas.columna(x: 0.62, alto: 1.55)
        equipo += [
            .caja(tam: [0.08, 0.26, 0.30], centro: [rodilla.x + 0.10, rodilla.y + 0.18, 0.12], chaflan: 0.02),
            .tubo(de: [rodilla.x + 0.14, rodilla.y + 0.18, 0.12], a: [0.62, rodilla.y + 0.18, 0.12], radio: 0.025),
            .rodillo(centro: rodillo, largo: 0.24, radio: 0.05),
            .tubo(de: [rodilla.x, rodilla.y, 0.30], a: rodillo + [0, 0, 0.12], radio: 0.02),
            .volante(centro: [rodilla.x, rodilla.y, 0.31], radio: 0.06, grosor: 0.04),
            .tubo(de: mango + [0, 0, -0.44], a: mango + [0, 0, 0.06], radio: 0.018),
            .tubo(de: mango + [0, 0, -0.19], a: [0.62, mango.y, 0], radio: 0.025),
            .caja(tam: [0.40, 0.04, 0.50], centro: [0.05, 0.02, -0.10]),
        ]
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Curl nórdico: de rodillas con los tobillos sujetos; el cuerpo baja recto de las rodillas a la cabeza y las manos
    /// se preparan para frenar.
    static func curlNordico(abajo: Bool) -> Fase {
        var m = Maniqui()
        let rodilla = V3(-0.06, 0.08, 0)
        let a: Float = abajo ? 58 : 4   // del muslo respecto a la vertical, hacia adelante
        let cadera = rodilla + V3(sin(rad(a)), cos(rad(a)), 0) * Proporciones.muslo
        m.tronco(cadera: cadera, inclinacion: a, cuello: abajo ? -16 : -2)
        let tobillo = V3(rodilla.x - Proporciones.pierna + 0.01, 0.075, 0.12)
        m.piernas(.objetivo(tobillo, polo: [0, -1, 0]), pie: .angulo(30))
        if abajo {
            let h = m.punto(en: .hombroD)
            m.brazos(.objetivo([h.x + 0.24, h.y - 0.46, 0.24], polo: [-0.6, 0.4, 1]), muneca: 30)
        } else {
            m.brazos(.objetivo(m.punto(en: .torax, [0.17, 0.15, 0.10]), polo: m.direccion(en: .torax, [0, -1, 0.8])))
        }
        return Fase(maniqui: m, equipo: [
            .caja(tam: [0.40, 0.04, 0.44], centro: [rodilla.x - 0.06, 0.02, 0], chaflan: 0.015),
            .rodillo(centro: [tobillo.x, tobillo.y + 0.085, 0], largo: 0.40, radio: 0.045),
            .tubo(de: [tobillo.x - 0.06, 0.02, 0], a: [tobillo.x - 0.06, tobillo.y + 0.085, 0], radio: 0.025),
        ])
    }

    /// Peso muerto a una pierna: de pie sobre la izquierda con la mancuerna en la mano derecha; abajo el tronco y la
    /// pierna derecha quedan en línea, casi horizontales.
    static func rumanoUnaPierna(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.12, 0.90, 0], inclinacion: 78, cuello: -24)
            m.pierna(.derecho, .angulos(flexion: -6, abduccion: 2, doblez: 6), pie: .angulo(-4))
        } else {
            m.tronco(cadera: [-0.03, 0.95, 0], inclinacion: 2, cuello: -2)
            m.pierna(.derecho, .angulos(flexion: -12, abduccion: 2, doblez: 40), pie: .angulo(20))
        }
        m.pierna(.izquierdo, .objetivo([0.0, Proporciones.tobillo, -0.08], polo: [1, 0, -0.1]), pie: .plano(abierto: 6))
        let h = m.punto(en: .hombroD)
        m.brazo(.derecho, .objetivo([h.x + 0.05, h.y - 0.58, h.z - 0.03], polo: [-0.4, 0, 1]))
        m.brazo(.izquierdo, .angulos(flexion: abajo ? 30 : 6, abduccion: 30, rotacion: 0, doblez: 14))
        return Fase(maniqui: m, equipo: [.mancuerna(centro: m.palma(.derecho), eje: [1, 0, 0])])
    }

    /// Peso muerto con barra hexagonal: dentro del marco con los mangos a los lados; la cadera más baja y el tronco más
    /// derecho que con barra recta.
    static func pesoMuertoHex(arriba: Bool) -> Fase {
        var m = Maniqui()
        let alturaMango: Float = Equipo.radioDisco
        let centro: V3
        if arriba {
            m.dePie(x: -0.04, inclinacion: -2, pies: 0.13)
            let h = m.punto(en: .hombroD)
            centro = [h.x, h.y - 0.63, 0]
        } else {
            m.tronco(cadera: [-0.20, 0.62, 0], inclinacion: 42, toracica: -2, cuello: -20)
            m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.13], polo: [1, 0, 0.3]), pie: .plano(abierto: 10))
            let h = m.punto(en: .hombroD)
            m.raiz.x += 0.0 - h.x + 0.02
            centro = [0.02, alturaMango, 0]
        }
        m.brazos(.objetivo(centro + [0, 0, 0.255], polo: [-0.5, 0, 1]))
        return Fase(maniqui: m, equipo: [.barraHex(centro: centro)])
    }

    // MARK: - Zancadas y cajón

    /// Zancadas hacia atrás: de pie; abajo el pie derecho se queda donde estaba, el izquierdo da el paso largo atrás y
    /// el tronco se inclina un poco al frente.
    static func zancadaAtras(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.36, 0.58, 0], inclinacion: 26, cuello: -10)
            m.pierna(.derecho, .objetivo([0.06, Proporciones.tobillo, 0.12], polo: [1, 0.1, 0.1]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .objetivo([-1.02, 0.11, -0.12], polo: [0.6, -1, 0]), pie: .angulo(52))
        } else {
            m.dePie(pies: 0.12)
        }
        m.brazos(.angulos(flexion: abajo ? 10 : 0, abduccion: 8, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [1, 0, 0]))
    }

    /// Zancadas laterales: la mancuerna al pecho; abajo el pie derecho da un paso largo de lado, esa rodilla se dobla
    /// sobre el pie y la pierna izquierda queda estirada.
    static func zancadaLateral(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.20, 0.62, 0.30], inclinacion: 34, cuello: -16)
            m.pierna(.derecho, .objetivo([0.02, Proporciones.tobillo, 0.64], polo: [1, 0.05, 0.3]), pie: .plano(abierto: 18))
            m.pierna(.izquierdo, .objetivo([0.0, Proporciones.tobillo, -0.24], polo: [1, 0, 0]), pie: .plano(abierto: 14))
        } else {
            m.dePie(pies: 0.12)
        }
        let centro = m.punto(en: .torax, [0.20, 0.06, 0])
        let arriba = m.direccion(en: .torax, [0, 1, 0])
        let tope = centro + arriba * 0.10
        // Cada brazo por separado: la cadera se corre en Z y el espejo de `brazos` es respecto a z = 0.
        m.brazo(.derecho, .objetivo(tope + m.direccion(en: .torax, [0.02, -0.02, 0.075]),
                                    polo: m.direccion(en: .torax, [0.1, -1, 0.35])))
        m.brazo(.izquierdo, .objetivo(tope + m.direccion(en: .torax, [0.02, -0.02, -0.075]),
                                      polo: m.direccion(en: .torax, [0.1, -1, -0.35])))
        return Fase(maniqui: m, equipo: [.mancuerna(centro: centro, eje: arriba)], giro: -40)
    }

    /// Zancada cruzada: el pie izquierdo va atrás y cruza por detrás del derecho, como en una reverencia; las dos
    /// rodillas se doblan.
    static func zancadaCruzada(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            // El pie izquierdo cruza por detrás del derecho hasta quedar del otro lado (revisión de los 212: antes solo
            // salía en diagonal y se leía como zancada hacia atrás). Revisión ficha por ficha: la pierna de atrás iba casi
            // recta; ahora la rodilla se dobla y baja hasta casi tocar el piso, detrás del pie de adelante.
            m.tronco(cadera: [-0.08, 0.55, 0.0], inclinacion: 10, cuello: -4)
            m.pierna(.derecho, .objetivo([0.14, Proporciones.tobillo, 0.0], polo: [1, 0.1, 0.05]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .objetivo([-0.44, 0.13, 0.26], polo: [0.2, -1, 0.3]), pie: .angulo(52))
        } else {
            m.dePie(pies: 0.12)
        }
        m.brazos(.angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [1, 0, 0]), giro: -58)
    }

    /// Subidas al cajón: el pie derecho arriba del cajón; sube hasta quedar de pie sobre él con la rodilla izquierda
    /// arriba.
    static func subidaCajon(arriba: Bool) -> Fase {
        var m = Maniqui()
        let alto: Float = 0.46
        if arriba {
            m.tronco(cadera: [0.26, Maniqui.alturaCaderaDePie + alto, 0], inclinacion: 2, cuello: -2)
            m.pierna(.derecho, .objetivo([0.30, alto + Proporciones.tobillo, 0.12], polo: [1, 0, 0.1]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .angulos(flexion: 80, abduccion: 2, doblez: 90), pie: .angulo(10))
        } else {
            m.tronco(cadera: [-0.06, 0.86, 0], inclinacion: 14, cuello: -6)
            m.pierna(.derecho, .objetivo([0.30, alto + Proporciones.tobillo, 0.12], polo: [1, 0.2, 0.1]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .objetivo([-0.16, Proporciones.tobillo + 0.02, -0.12], polo: [1, 0, 0]), pie: .angulo(16))
        }
        m.brazos(.angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: [.caja(tam: [0.46, alto, 0.56], centro: [0.34, alto / 2, 0], chaflan: 0.02)]
                    + m.mancuernas(eje: [1, 0, 0]))
    }

    // MARK: - Máquinas de cadera y pantorrilla

    /// Aductor y abductor en máquina: sentado con las piernas en los soportes. En el aductor los cojines van por dentro
    /// de las rodillas (de abiertas a cerradas); en el abductor, por fuera (de cerradas a abiertas). De frente a la
    /// cámara para que se vea la apertura.
    static func maquinaCadera(abiertas: Bool, cojinAdentro: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.50, 0)
        m.tronco(cadera: asiento + [0.02, 0.10, 0], inclinacion: -16, cuello: 4)
        m.piernas(.angulos(flexion: 84, abduccion: abiertas ? 36 : 4, doblez: 78), pie: .angulo(4))
        m.brazos(.objetivo(m.punto(en: .cadera, [0.02, -0.04, 0.30]), polo: [-1, 0, 0.3]))
        var equipo = Maquinas.asiento(asiento, respaldo: 16, alto: 0.72, ancho: 0.40)
        for lado in [Lado.derecho, .izquierdo] {
            let s = lado.signo
            let rodilla = m.punto(en: lado == .derecho ? .rodillaD : .rodillaI)
            let tobillo = m.punto(en: lado == .derecho ? .tobilloD : .tobilloI)
            let cadera = m.punto(en: lado == .derecho ? .musloD : .musloI)
            let muslo = simd_normalize(rodilla - cadera)
            let fuera = simd_normalize(simd_cross([0, 1, 0], muslo)) * (-s)
            let lateral = cojinAdentro ? -fuera : fuera
            let cojin = rodilla - muslo * 0.08 + lateral * 0.08
            equipo += [
                .caja(tam: [0.22, 0.20, 0.06], centro: cojin, giro: 0, chaflan: 0.02),
                .caja(tam: [0.24, 0.04, 0.14], centro: tobillo + [0.02, -0.08, 0], chaflan: 0.01),
                .tubo(de: cojin + [0, -0.10, 0], a: tobillo + [-0.06, -0.08, 0], radio: 0.02),
                .tubo(de: [asiento.x + 0.10, 0.40, s * 0.08], a: cojin + [-0.08, -0.10, 0], radio: 0.025),
            ]
        }
        equipo.append(.caja(tam: [0.12, 0.10, 0.20], centro: [asiento.x + 0.10, 0.40, 0]))
        return Fase(maniqui: m, equipo: equipo, giro: -48)
    }

    /// Pantorrilla sentado: las puntas en el escalón y el cojín sobre las rodillas; los talones bajan y suben.
    static func pantorrillaSentado(arriba: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.46, 0)
        let escalon: Float = 0.12
        let sube: Float = arriba ? 0.08 : 0
        m.sentado(asiento: asiento, respaldo: -6, cuello: -4,
                  pies: [0.44, escalon + Proporciones.tobillo - 0.02 + sube, 0.14], polo: [1, 0.6, 0.2],
                  pie: .angulo(arriba ? 36 : -22))
        let rodilla = m.punto(en: .rodillaD)
        let cojin = V3(rodilla.x - 0.06, rodilla.y + 0.09, 0)
        m.brazos(.objetivo(cojin + [0.04, 0.06, 0.24], polo: [-0.4, -1, 0.5]))
        var equipo = Maquinas.asiento(asiento, respaldo: nil)
        equipo += [
            .caja(tam: [0.30, escalon, 0.50], centro: [0.56, escalon / 2, 0], chaflan: 0.015),
            .rodillo(centro: cojin, largo: 0.48, radio: 0.05),
            .tubo(de: cojin + [0.06, 0.06, 0.24], a: cojin + [0.06, 0.06, -0.24], radio: 0.018),
            .caja(tam: [1.10, 0.04, 0.50], centro: [0.15, 0.02, 0]),
        ]
        // La palanca a cada lado: del cojín de las rodillas a su eje, al frente junto al escalón.
        for s: Float in [-1, 1] {
            let pivote = V3(0.74, 0.30, s * 0.28)
            equipo += [
                .tubo(de: cojin + [0, 0, s * 0.26], a: pivote, radio: 0.025),
                .tubo(de: pivote, a: [pivote.x, 0.04, pivote.z], radio: 0.03),
                .volante(centro: pivote + [0, 0, s * 0.02], radio: 0.05, grosor: 0.04),
            ]
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Pantorrilla a una pierna: la punta derecha en el escalón y el pie izquierdo enganchado atrás; la mano izquierda
    /// se sostiene de un poste y la derecha lleva la mancuerna.
    static func pantorrillaUnaPierna(arriba: Bool) -> Fase {
        var m = Maniqui()
        let escalon: Float = 0.12
        let sube: Float = arriba ? 0.09 : 0
        m.tronco(cadera: [-0.01, Maniqui.alturaCaderaDePie + escalon - 0.02 + sube, 0], inclinacion: 2)
        m.pierna(.derecho, .objetivo([0.0, escalon + Proporciones.tobillo - 0.02 + sube, 0.10], polo: [1, 0, 0.1]),
                 pie: .angulo(arriba ? 32 : -16))
        m.pierna(.izquierdo, .angulos(flexion: -4, abduccion: 0, doblez: 70), pie: .angulo(20))
        let hI = m.punto(en: .hombroI)
        let poste = V3(0.30, 0, -0.40)
        m.brazo(.izquierdo, .objetivo([poste.x - 0.03, hI.y - 0.12, poste.z + 0.04], polo: [-0.3, -1, -0.3]))
        m.brazo(.derecho, .angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: [
            .caja(tam: [0.34, escalon, 0.50], centro: [0.24, escalon / 2, 0], chaflan: 0.015),
            .tubo(de: poste, a: poste + [0, 1.55, 0], radio: 0.03),
            .caja(tam: [0.30, 0.03, 0.30], centro: poste + [0, 0.015, 0]),
            .mancuerna(centro: m.palma(.derecho), eje: [1, 0, 0]),
        ])
    }

    // MARK: - Potencia

    /// Saltos al cajón: abajo, frente al cajón con las rodillas dobladas y los brazos atrás; arriba, ya sobre el cajón en
    /// una sentadilla corta con los brazos al frente.
    static func saltoCajon(arriba: Bool) -> Fase {
        var m = Maniqui()
        let alto: Float = 0.60
        let cajon = V3(0.62, alto / 2, 0)
        if arriba {
            m.tronco(cadera: [0.42, alto + 0.68, 0], inclinacion: 30, cuello: -12)
            m.piernas(.objetivo([0.64, alto + Proporciones.tobillo, 0.15], polo: [1, 0.05, 0.35]), pie: .plano(abierto: 12))
            m.brazos(.angulos(flexion: 70, abduccion: 8, rotacion: 0, doblez: 14))
        } else {
            m.tronco(cadera: [-0.24, 0.68, 0], inclinacion: 40, cuello: -16)
            m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.15], polo: [1, 0.05, 0.35]), pie: .plano(abierto: 12))
            m.brazos(.angulos(flexion: -46, abduccion: 8, rotacion: 0, doblez: 8))
        }
        return Fase(maniqui: m, equipo: [.caja(tam: [0.50, alto, 0.60], centro: cajon, chaflan: 0.02)])
    }

    /// Empuje de trineo: inclinado al frente con los brazos estirados en los postes; las piernas se alternan como al
    /// correr.
    static func empujeTrineo(paso: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.30, 0.86, 0], inclinacion: 52, lumbar: 0, cuello: -26)
        let adelante = V3(0.02, Proporciones.tobillo + 0.02, 0.12)
        let atras = V3(-0.78, Proporciones.tobillo + 0.03, -0.12)
        if paso {
            m.pierna(.derecho, .objetivo(espejo(atras), polo: [1, 0, 0]), pie: .angulo(40))
            m.pierna(.izquierdo, .objetivo(espejo(adelante), polo: [1, 0.4, 0]), pie: .angulo(26))
        } else {
            m.pierna(.derecho, .objetivo(adelante, polo: [1, 0.4, 0]), pie: .angulo(26))
            m.pierna(.izquierdo, .objetivo(atras, polo: [1, 0, 0]), pie: .angulo(40))
        }
        let h = m.punto(en: .hombroD)
        let x = h.x + 0.52 + 0.36
        m.brazos(.objetivo([x - 0.36, h.y - 0.08, 0.22], polo: [-0.3, -1, 0.3]))
        return Fase(maniqui: m, equipo: Maquinas.trineo(x: x, alto: h.y + 0.02))
    }

    /// Cargada de potencia: abajo la posición de arranque del peso muerto; arriba la barra recibida sobre los hombros,
    /// los codos altos al frente y las rodillas un poco dobladas.
    static func cargada(arriba: Bool) -> Fase {
        var m = Maniqui()
        let barra: V3
        if arriba {
            m.tronco(cadera: [-0.12, 0.84, 0], inclinacion: 10, cuello: -4)
            m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.19], polo: [1, 0.05, 0.4]), pie: .plano(abierto: 18))
            barra = m.punto(en: .torax, [0.16, 0.235, 0])
            m.brazos(.objetivo(barra + m.direccion(en: .torax, [-0.02, -0.03, 0.25]), polo: m.direccion(en: .torax, [1, -0.35, 0.45])))
        } else {
            m.bisagra(inclinacion: 58, rodillas: 1, pies: 0.14, cuello: -24, cadera: [-0.31, 0.66, 0])
            barra = [0.085, Equipo.radioDisco, 0]
            m.brazos(.objetivo(barra + [0, 0, 0.26], polo: [-0.5, 0, 1]))
        }
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Thruster con mancuernas: abajo en sentadilla con las mancuernas en los hombros; arriba de pie con los brazos
    /// estirados sobre la cabeza.
    static func thruster(arriba: Bool) -> Fase {
        var m = Maniqui()
        if arriba {
            m.dePie(x: -0.02, inclinacion: 0, lumbar: -2, cuello: 2, pies: 0.17)
            let h = m.punto(en: .hombroD)
            m.brazos(.objetivo([h.x + 0.01, h.y + 0.57, h.z + 0.04], polo: [0.25, 0, 1]))
        } else {
            m.tronco(cadera: [-0.25, 0.54, 0], inclinacion: 28, lumbar: 0, toracica: -2, cuello: -14)
            m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.17], polo: [1, 0.05, 0.4]), pie: .plano(abierto: 18))
            let h = m.punto(en: .hombroD)
            m.brazos(.objetivo(h + m.direccion(en: .torax, [0.12, 0.08, 0.02]), polo: m.direccion(en: .torax, [1, -1, 0.3])))
        }
        return Fase(maniqui: m, equipo: m.mancuernas(eje: m.direccion(en: .munecaD, [0, 0, 1])))
    }

    // MARK: - Glúteo en polea y máquina

    /// Abducción en polea: de lado a la polea baja (a la izquierda), la tobillera en el pie derecho; la pierna sube de
    /// lado. De frente a la cámara.
    static func abduccionPolea(afuera: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.02, 0.955, -0.02], inclinacion: 2, cuello: 0)
        m.pierna(.izquierdo, .objetivo([0.0, Proporciones.tobillo, -0.12], polo: [1, 0, 0]), pie: .plano(abierto: 8))
        m.pierna(.derecho, .angulos(flexion: 4, abduccion: afuera ? 38 : 4, doblez: 2), pie: .angulo(0))
        let hI = m.punto(en: .hombroI)
        let rueda = V3(0.06, 0.14, -0.62)
        m.brazo(.izquierdo, .objetivo([hI.x + 0.06, 1.05, rueda.z + 0.07], polo: [-0.3, -1, -0.4]))
        m.brazo(.derecho, .objetivo(m.punto(en: .cadera, [0.04, 0.06, 0.20]), polo: [-0.6, -0.2, 1]))
        let tobillo = m.punto(en: .tobilloD)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1), .cable(desde: rueda, hasta: tobillo),
                                         .tubo(de: tobillo + [0, 0, -0.05], a: tobillo + [0, 0, 0.05], radio: 0.05)],
                    giro: -48)
    }

    /// Patada de glúteo en polea: de frente a la polea baja con las manos en la torre; la pierna derecha (con la
    /// tobillera) va de abajo de la cadera hacia atrás.
    static func patadaGluteoPolea(atras: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.10, 0.94, 0], inclinacion: 26, cuello: -10)
        m.pierna(.izquierdo, .objetivo([0.0, Proporciones.tobillo, -0.12], polo: [1, 0, 0]), pie: .plano(abierto: 8))
        m.pierna(.derecho, .angulos(flexion: atras ? -36 : 6, abduccion: 2, doblez: atras ? 8 : 18), pie: .angulo(atras ? 30 : 6))
        let rueda = V3(0.62, 0.12, 0.10)
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([0.56, h.y - 0.20, 0.10], polo: [-0.2, -1, 0.3]))
        let tobillo = m.punto(en: .tobilloD)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: -1), .cable(desde: rueda, hasta: tobillo),
                                         .tubo(de: tobillo + [0, 0, -0.05], a: tobillo + [0, 0, 0.05], radio: 0.05)])
    }

    /// Patada de glúteo en máquina: los antebrazos en el cojín y el pie derecho en la plataforma, que empuja hacia atrás
    /// y arriba hasta estirar la cadera.
    static func patadaGluteoMaquina(atras: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.12, 0.95, 0], inclinacion: 58, cuello: -14)
        m.pierna(.izquierdo, .objetivo([-0.04, Proporciones.tobillo, -0.12], polo: [1, 0, 0]), pie: .plano(abierto: 6))
        m.pierna(.derecho, .angulos(flexion: atras ? -30 : 58, abduccion: 2, doblez: atras ? 18 : 104), pie: .angulo(0))
        let cojin = m.punto(en: .torax, [0.18, 0.18, 0]) * V3(1, 0, 0) + V3(0.10, 1.02, 0)
        m.brazos(.objetivo(cojin + [0.18, 0.06, 0.15], polo: [-0.6, -0.6, 0.6]), muneca: 10)
        let tobillo = m.punto(en: .tobilloD)
        let suela = tobillo + m.direccion(en: .tobilloD, [0.02, -0.07, 0])
        let pivote = V3(-0.30, 0.55, 0.32)
        var equipo: [Equipo] = [
            .caja(tam: [0.40, 0.07, 0.40], centro: cojin, chaflan: 0.025),
            .tubo(de: cojin - [0, 0.04, 0], a: [cojin.x, 0.04, 0], radio: 0.035),
            .caja(tam: [1.30, 0.04, 0.55], centro: [-0.10, 0.02, 0]),
            .caja(tam: [0.06, 0.24, 0.20], centro: suela, giro: atras ? -20 : 40, chaflan: 0.01),
            .tubo(de: pivote, a: suela + [0, 0, 0.12], radio: 0.022),
            .volante(centro: pivote, radio: 0.06, grosor: 0.04),
            .tubo(de: pivote, a: [pivote.x, 0.04, pivote.z], radio: 0.03),
        ]
        equipo.append(.tubo(de: [cojin.x, 0.55, 0], a: [pivote.x, 0.55, pivote.z], radio: 0.025))
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Pull through en polea: de espaldas a la polea baja con la cuerda entre las piernas; abajo una bisagra con las
    /// manos entre los muslos, arriba de pie apretando el glúteo.
    static func pullThrough(arriba: Bool) -> Fase {
        var m = Maniqui()
        let rueda = V3(-1.05, 0.14, 0)
        if arriba {
            m.dePie(x: -0.02, inclinacion: -2, cuello: 0, pies: 0.22, abierto: 16)
        } else {
            m.bisagra(inclinacion: 68, rodillas: 0.25, pies: 0.22, cuello: -24, cadera: [-0.24, 0.86, 0])
        }
        let cad = m.punto(en: .cadera)
        let manos: V3 = arriba ? [cad.x + 0.20, cad.y - 0.14, 0.06] : [cad.x + 0.02, 0.50, 0.05]
        m.brazos(.objetivo(manos, polo: arriba ? [-0.4, -1, 0.5] : [-0.2, 0.2, 1]))
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        let nudo = (d + i) / 2 + simd_normalize(rueda - (d + i) / 2) * 0.16
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1), .cable(desde: rueda, hasta: nudo),
                                         .agarre(.cuerda(nudo: nudo), manos: [d, i])])
    }
}
