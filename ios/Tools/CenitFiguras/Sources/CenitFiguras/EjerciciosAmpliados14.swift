import simd

/// Tanda 14 de la biblioteca ampliada: abdomen, cuerpo completo y cardio. Casi todo parte de una postura que ya había (la
/// plancha, el abdominal, el paseo del granjero, el thruster, correr) con otro equipo o un lado a la vez.
extension Ejercicios {
    static let tanda14: [Ejercicio] = [
        // Abdomen
        Ejercicio(id: "plank-shoulder-tap", nombre: "Toques de hombro en plancha", grupo: .core,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: toquesHombro(toca: false), final: toquesHombro(toca: true)),
        Ejercicio(id: "plank-up-down", nombre: "Plancha arriba-abajo", grupo: .core,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: planchaArribaAbajo(arriba: false), final: planchaArribaAbajo(arriba: true)),
        Ejercicio(id: "weighted-plank", nombre: "Plancha con disco", grupo: .core,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: planchaConDisco(), final: planchaConDisco()),
        Ejercicio(id: "weighted-crunch", nombre: "Abdominales con disco", grupo: .core,
                  inicio: abdominalConDisco(arriba: false), final: abdominalConDisco(arriba: true)),
        Ejercicio(id: "windshield-wipers", nombre: "Limpiaparabrisas", grupo: .core,
                  inicio: limpiaparabrisas(deLado: false), final: limpiaparabrisas(deLado: true)),
        Ejercicio(id: "toe-touch", nombre: "Toques de puntas", grupo: .core,
                  inicio: toquesPuntas(arriba: false), final: toquesPuntas(arriba: true)),
        Ejercicio(id: "torso-rotation-machine", nombre: "Rotación de torso en máquina", grupo: .core,
                  inicio: rotacionTorsoMaquina(girado: false), final: rotacionTorsoMaquina(girado: true)),
        Ejercicio(id: "hanging-oblique-knee-raise", nombre: "Elevación de rodillas oblicua colgado", grupo: .core,
                  inicio: rodillasOblicuas(arriba: false), final: rodillasOblicuas(arriba: true)),
        Ejercicio(id: "suitcase-carry", nombre: "Paseo de maleta", grupo: .core,
                  inicio: paseoMaleta(paso: 0), final: paseoMaleta(paso: 1)),
        Ejercicio(id: "kb-windmill", nombre: "Molino con pesa rusa", grupo: .core,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: molino(abajo: false), final: molino(abajo: true)),
        // Cuerpo completo
        Ejercicio(id: "barbell-thruster", nombre: "Thruster con barra", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: thrusterBarra(arriba: false), final: thrusterBarra(arriba: true)),
        Ejercicio(id: "sled-pull", nombre: "Arrastre de trineo", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: arrastreTrineo(paso: false), final: arrastreTrineo(paso: true)),
        Ejercicio(id: "bear-crawl", nombre: "Caminata de oso", grupo: .core,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: caminataOso(paso: 0), final: caminataOso(paso: 1)),
        // Cardio
        Ejercicio(id: "ski-erg", nombre: "Ergómetro de esquí", grupo: .cardio,
                  inicio: esquiadora(abajo: false), final: esquiadora(abajo: true)),
        Ejercicio(id: "high-knees", nombre: "Rodillas arriba", grupo: .cardio,
                  inicio: rodillasArriba(paso: 0), final: rodillasArriba(paso: 1)),
        Ejercicio(id: "butt-kicks", nombre: "Talones al glúteo", grupo: .cardio,
                  inicio: talonesGluteo(paso: 0), final: talonesGluteo(paso: 1)),
        Ejercicio(id: "skater-jump", nombre: "Saltos de patinador", grupo: .cardio,
                  inicio: patinador(derecha: true), final: patinador(derecha: false)),
        Ejercicio(id: "boxing-bag", nombre: "Costal de box", grupo: .cardio,
                  inicio: costal(golpe: false), final: costal(golpe: true)),
        Ejercicio(id: "hiking", nombre: "Senderismo", grupo: .cardio,
                  inicio: senderismo(paso: 0), final: senderismo(paso: 1)),
    ]

    // MARK: Abdomen

    /// Plancha alta; al tocar, la mano izquierda va al hombro derecho (el de la cámara).
    static func toquesHombro(toca: Bool) -> Fase {
        var m = Maniqui()
        m.plancha(hombros: 0.60, manosX: 0.34, pies: 0.10)
        if toca {
            m.brazo(.izquierdo, .objetivo(m.punto(en: .hombroD, [0.06, 0.02, 0.02]), polo: [-0.3, -1, -0.6]))
        }
        return Fase(maniqui: m, equipo: [])
    }

    /// Abajo en antebrazos; arriba en las manos, como lagartija.
    static func planchaArribaAbajo(arriba: Bool) -> Fase {
        var m = Maniqui()
        if arriba {
            m.plancha(hombros: 0.60, manosX: 0.34, pies: 0.10)
        } else {
            m.plancha(hombros: 0.36, manosX: 0.30, pies: 0.10, antebrazos: true, cuello: -12)
        }
        return Fase(maniqui: m, equipo: [])
    }

    /// Plancha en antebrazos con un disco sobre la espalda alta (isométrico: las dos fases son iguales).
    static func planchaConDisco() -> Fase {
        var m = Maniqui()
        m.plancha(hombros: 0.36, manosX: 0.30, pies: 0.10, antebrazos: true, cuello: -12)
        let espalda = m.direccion(en: .torax, [-1, 0, 0])
        let disco = m.punto(en: .torax, [0.02, 0.02, 0]) + espalda * 0.135
        return Fase(maniqui: m, equipo: [.disco(centro: disco, eje: espalda, radio: 0.17)])
    }

    /// Abdominal con un disco abrazado contra el pecho.
    static func abdominalConDisco(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, lumbar: arriba ? 12 : 0, toracica: arriba ? 30 : 0,
                 cuello: arriba ? 18 : 2)
        m.piernas(.objetivo([0.46, Proporciones.tobillo, 0.15], polo: [0.2, 1, 0.2]), pie: .plano(abierto: 8))
        let centro = m.punto(en: .torax, [0.04, 0.06, 0]) + m.direccion(en: .torax, [1, 0, 0]) * 0.12
        let lado = m.direccion(en: .torax, [0, 0, 1])
        m.brazo(.derecho, .objetivo(centro + lado * 0.10, polo: m.direccion(en: .torax, [-0.2, -1, 0.4])))
        m.brazo(.izquierdo, .objetivo(centro - lado * 0.10, polo: m.direccion(en: .torax, [-0.2, -1, -0.4])))
        return Fase(maniqui: m, equipo: [.disco(centro: centro, eje: m.direccion(en: .torax, [1, 0, 0]), radio: 0.15)])
    }

    /// Acostado con los brazos abiertos en el piso y las piernas juntas arriba; luego las piernas caen hacia un lado.
    /// Visto desde los pies para que se lea el arco.
    static func limpiaparabrisas(deLado: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, cuello: 4)
        let a: Float = deLado ? 52 : 0
        m.pierna(.derecho, .angulos(flexion: 86, abduccion: 2 + a, doblez: 6), pie: .angulo(14))
        m.pierna(.izquierdo, .angulos(flexion: 86, abduccion: 2 - a, doblez: 6), pie: .angulo(14))
        let h = m.punto(en: .hombroD)
        m.brazo(.derecho, .objetivo([h.x + 0.04, 0.04, h.z + 0.62], polo: [0, 1, 0]))
        m.brazo(.izquierdo, .objetivo([h.x + 0.04, 0.04, -h.z - 0.62], polo: [0, 1, 0]))
        return Fase(maniqui: m, equipo: [], giro: -55)
    }

    /// Piernas estiradas hacia el techo; los hombros se despegan y las manos van a las puntas.
    static func toquesPuntas(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, lumbar: arriba ? 10 : 0, toracica: arriba ? 30 : 0,
                 cuello: arriba ? 20 : 2)
        m.piernas(.angulos(flexion: 88, abduccion: 4, doblez: 4), pie: .angulo(10))
        if arriba {
            let pie = m.punto(en: .tobilloD)
            m.brazos(.objetivo([pie.x - 0.06, pie.y - 0.10, 0.10], polo: [0, -0.2, 1]))
        } else {
            m.brazos(.angulos(flexion: 90, abduccion: 6, doblez: 6))
        }
        return Fase(maniqui: m, equipo: [])
    }

    /// Máquina de rotación de torso: sentado con los muslos fijos, el pecho contra el cojín y las manos en los mangos;
    /// el torso gira y la máquina con él.
    static func rotacionTorsoMaquina(girado: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.06, 0.50, 0)
        m.sentado(asiento: asiento, cuello: -2)
        if girado { m.torcer(lumbar: 18, toracica: 30) }
        let frente = m.direccion(en: .torax, [1, 0, 0])
        let lado = m.direccion(en: .torax, [0, 0, 1])
        let cojin = m.punto(en: .torax, [0.20, 0.04, 0])
        m.brazo(.derecho, .objetivo(cojin + frente * 0.06 + lado * 0.20, polo: m.direccion(en: .torax, [-0.3, -1, 0.5])))
        m.brazo(.izquierdo, .objetivo(cojin + frente * 0.06 - lado * 0.20, polo: m.direccion(en: .torax, [-0.3, -1, -0.5])))
        let equipo: [Equipo] = [
            .caja(tam: [0.40, 0.08, 0.40], centro: asiento - [0, 0.04, 0], chaflan: 0.025),
            .tubo(de: [asiento.x, 0.02, 0], a: [asiento.x, asiento.y - 0.08, 0], radio: 0.04),
            .caja(tam: [0.10, 0.30, 0.40], centro: cojin + frente * 0.02, chaflan: 0.03),
            .tubo(de: cojin + frente * 0.06 + lado * 0.24, a: cojin + frente * 0.06 - lado * 0.24, radio: 0.016),
            .tubo(de: cojin + frente * 0.08, a: [cojin.x + 0.10, 0.02, 0], radio: 0.035),
            .caja(tam: [0.90, 0.04, 0.70], centro: [0.05, 0.02, 0]),
        ]
        return Fase(maniqui: m, equipo: equipo, giro: -20)
    }

    /// Colgado; las rodillas suben dobladas hacia un costado con un giro de cadera.
    static func rodillasOblicuas(arriba: Bool) -> Fase {
        var m = Maniqui()
        let h = alturaBarraDominadas
        m.colgado(barra: h, manos: 0.36, inclinacion: arriba ? -10 : -4, cuello: -8,
                  piernas: arriba ? 92 : 6, doblez: arriba ? 100 : 10)
        if arriba {
            m.pierna(.derecho, .angulos(flexion: 92, abduccion: 34, doblez: 100), pie: .angulo(28))
            m.pierna(.izquierdo, .angulos(flexion: 92, abduccion: -26, doblez: 100), pie: .angulo(28))
        }
        return Fase(maniqui: m, equipo: [.barraDominadas(altura: h)], piso: false, giro: 62)
    }

    /// Paseo con una sola mancuerna en la mano derecha; el tronco se mantiene derecho.
    static func paseoMaleta(paso: Int) -> Fase {
        var m = Maniqui()
        let (adelante, atras): (Lado, Lado) = paso == 0 ? (.derecho, .izquierdo) : (.izquierdo, .derecho)
        m.tronco(cadera: [-0.02, 0.92, 0], inclinacion: 1, cuello: -2)
        m.pierna(adelante, .angulos(flexion: 22, abduccion: 2, doblez: 8), pie: .angulo(-4))
        m.pierna(atras, .angulos(flexion: -16, abduccion: 2, doblez: 18), pie: .angulo(24))
        let h = m.punto(en: .hombroD)
        m.brazo(.derecho, .objetivo([h.x + 0.02, h.y - 0.58, h.z + 0.10], polo: [-0.4, 0, 1]))
        m.brazo(.izquierdo, .angulos(flexion: paso == 0 ? 16 : -14, abduccion: 8, doblez: 14))
        return Fase(maniqui: m, equipo: [.mancuerna(centro: m.palma(.derecho), eje: [1, 0, 0])])
    }

    /// Molino: la pesa arriba con el brazo derecho estirado; la cadera se va a un lado y la mano izquierda baja
    /// por la pierna hasta el pie. De frente.
    static func molino(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.dePie(x: 0.02, inclinacion: 0, cuello: 0, pies: 0.30, abierto: 24)
            m.inclinarDeLado(lumbar: -40, toracica: -50)
            m.torcer(lumbar: 6, toracica: 14)
        } else {
            m.dePie(x: 0.0, inclinacion: 0, cuello: 0, pies: 0.30, abierto: 24)
        }
        let h = m.punto(en: .hombroD)
        let arriba = h + m.direccion(en: .torax, [0, 1, 0]) * 0.02 + (abajo ? V3(0, 0.62, 0.10) : V3(0, 0.60, 0.04))
        m.brazo(.derecho, .objetivo(arriba, polo: [0.3, 0, 1]))
        if abajo {
            let tobillo = m.punto(en: .tobilloI)
            m.brazo(.izquierdo, .objetivo(tobillo + [0.04, 0.22, 0.02], polo: [0, 0, -1]))
        } else {
            m.brazo(.izquierdo, .angulos(flexion: 2, abduccion: 12, doblez: 8))
        }
        let p = m.palma(.derecho)
        return Fase(maniqui: m, equipo: [.kettlebell(centro: p + [-0.04, 0.09, 0.02], arriba: [0.4, -1, 0])], giro: -70)
    }

    // MARK: Cuerpo completo

    /// Thruster con barra: abajo en sentadilla frontal con la barra en los hombros; arriba, la barra sobre la cabeza.
    static func thrusterBarra(arriba: Bool) -> Fase {
        var m = Maniqui()
        let barra: V3
        if arriba {
            m.dePie(x: -0.02, inclinacion: 0, lumbar: -2, cuello: 2, pies: 0.17)
            let h = m.punto(en: .hombroD)
            barra = [h.x + 0.02, h.y + 0.60, 0]
            m.brazos(.objetivo(barra + [0, 0, 0.25], polo: [0.25, 0, 1]))
        } else {
            m.tronco(cadera: [-0.22, 0.52, 0], inclinacion: 22, lumbar: 0, toracica: -2, cuello: -10)
            m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.17], polo: [1, 0.05, 0.4]), pie: .plano(abierto: 18))
            barra = m.punto(en: .torax, [0.16, 0.235, 0])
            m.brazos(.objetivo(barra + m.direccion(en: .torax, [-0.02, -0.03, 0.25]),
                               polo: m.direccion(en: .torax, [1, -0.35, 0.45])))
        }
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Arrastre de trineo: de frente al trineo, caminando hacia atrás; las manos jalan las correas con los brazos
    /// estirados y la cadera baja.
    static func arrastreTrineo(paso: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.30, 0.78, 0], inclinacion: -8, cuello: 6)
        let adelante = V3(-0.08, Proporciones.tobillo + 0.01, 0.12)
        let atras = V3(-0.62, Proporciones.tobillo + 0.03, -0.12)
        if paso {
            m.pierna(.derecho, .objetivo(espejo(atras), polo: [1, 0.2, 0]), pie: .angulo(26))
            m.pierna(.izquierdo, .objetivo(espejo(adelante), polo: [1, 0.2, 0]), pie: .plano(abierto: 8))
        } else {
            m.pierna(.derecho, .objetivo(adelante, polo: [1, 0.2, 0]), pie: .plano(abierto: 8))
            m.pierna(.izquierdo, .objetivo(atras, polo: [1, 0.2, 0]), pie: .angulo(26))
        }
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.52, h.y - 0.30, 0.16], polo: [-0.2, -1, 0.3]))
        let x: Float = 1.35
        var equipo = Maquinas.trineo(x: x, alto: 0.40)
        for lado in [Lado.derecho, .izquierdo] {
            let p = m.palma(lado) + [0.03, 0, 0]
            let fin = V3(x - 0.36, 0.36, 0.22 * lado.signo)
            var puntos: [V3] = []
            for k in 0...12 {
                let t = Float(k) / 12
                puntos.append(p + (fin - p) * t - [0, sin(t * .pi) * 0.03, 0])
            }
            equipo.append(.banda(puntos: puntos, radio: 0.012))
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Caminata de oso: en cuatro apoyos con las rodillas despegadas a un palmo del piso; mano y pie contrarios
    /// avanzan juntos.
    static func caminataOso(paso: Int) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.25, 0.62, 0], inclinacion: 82, cuello: -14)
        let muslo = m.punto(en: .musloD)
        let (pie, mano): (Lado, Lado) = paso == 0 ? (.derecho, .izquierdo) : (.izquierdo, .derecho)
        m.pierna(pie, .objetivo([muslo.x - 0.10, Proporciones.tobillo, 0.12 * pie.signo], polo: [1, -0.2, 0]),
                 pie: .angulo(30))
        let otro: Lado = pie == .derecho ? .izquierdo : .derecho
        m.pierna(otro, .objetivo([muslo.x - 0.38, Proporciones.tobillo, 0.12 * otro.signo], polo: [1, -0.2, 0]),
                 pie: .angulo(40))
        let h = m.punto(en: .hombroD)
        m.brazo(mano, .objetivo([h.x + 0.18, 0.035, 0.20 * mano.signo], polo: [-1, 0.2, 0.3 * mano.signo]))
        let otraMano: Lado = mano == .derecho ? .izquierdo : .derecho
        m.brazo(otraMano, .objetivo([h.x - 0.02, 0.035, 0.20 * otraMano.signo], polo: [-1, 0.2, 0.3 * otraMano.signo]))
        return Fase(maniqui: m, equipo: [])
    }

    // MARK: Cardio

    /// Ergómetro de esquí (SkiErg): de pie frente a la torre; arriba los brazos estirados en los mangos; abajo la cadera
    /// se dobla y las manos llegan a los muslos.
    static func esquiadora(abajo: Bool) -> Fase {
        var m = Maniqui()
        let mano: V3
        if abajo {
            m.bisagra(inclinacion: 40, rodillas: 0.45, pies: 0.15, cuello: -14)
            let cad = m.punto(en: .cadera)
            mano = [cad.x + 0.30, cad.y - 0.12, 0.22]
            m.brazos(.objetivo(mano, polo: [-1, 0, 0.3]))
        } else {
            m.dePie(x: -0.06, inclinacion: 4, cuello: -2, pies: 0.15, rodillas: 0.02)
            let h = m.punto(en: .hombroD)
            mano = [h.x + 0.30, h.y + 0.42, 0.22]
            m.brazos(.objetivo(mano, polo: [-0.3, -0.4, 1]))
        }
        let torre: Float = 0.62
        var equipo: [Equipo] = [
            .caja(tam: [0.22, 2.10, 0.30], centro: [torre, 1.05, 0], chaflan: 0.03),
            .caja(tam: [0.60, 0.04, 0.70], centro: [torre - 0.10, 0.02, 0]),
        ]
        for lado in [Lado.derecho, .izquierdo] {
            let p = m.palma(lado)
            equipo.append(.cable(desde: [torre - 0.11, 2.0, 0.10 * lado.signo], hasta: p + [0, 0.04, 0]))
            equipo.append(.agarre(.estribo(eje: [0, 1, 0]), manos: [p]))
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Rodillas arriba: corriendo en el lugar, la rodilla sube a la altura de la cadera.
    static func rodillasArriba(paso: Int) -> Fase {
        var m = Maniqui()
        let (d, i): (Lado, Lado) = paso == 0 ? (.derecho, .izquierdo) : (.izquierdo, .derecho)
        m.tronco(cadera: [-0.03, 0.95, 0], inclinacion: 2, cuello: -4)
        m.pierna(d, .angulos(flexion: 90, abduccion: 2, doblez: 96), pie: .angulo(22))
        m.pierna(i, .objetivo([0.0, Proporciones.tobillo + 0.02, 0.11 * i.signo], polo: [1, 0, 0]), pie: .angulo(26))
        m.brazo(d, .angulos(flexion: -30, abduccion: 6, doblez: 86))
        m.brazo(i, .angulos(flexion: 44, abduccion: 6, doblez: 86))
        return Fase(maniqui: m, equipo: [], giro: -30)
    }

    /// Talones al glúteo: corriendo en el lugar, el talón sube hasta tocar el glúteo y la rodilla apunta al piso.
    static func talonesGluteo(paso: Int) -> Fase {
        var m = Maniqui()
        let (d, i): (Lado, Lado) = paso == 0 ? (.derecho, .izquierdo) : (.izquierdo, .derecho)
        m.tronco(cadera: [-0.03, 0.94, 0], inclinacion: 4, cuello: -4)
        m.pierna(d, .angulos(flexion: -6, abduccion: 2, doblez: 140), pie: .angulo(30))
        m.pierna(i, .objetivo([0.0, Proporciones.tobillo + 0.02, 0.11 * i.signo], polo: [1, 0, 0]), pie: .angulo(26))
        m.brazo(d, .angulos(flexion: 36, abduccion: 6, doblez: 86))
        m.brazo(i, .angulos(flexion: -28, abduccion: 6, doblez: 86))
        return Fase(maniqui: m, equipo: [], giro: -30)
    }

    /// Saltos de patinador: cae sobre una pierna doblada con el tronco al frente; la otra queda cruzada atrás.
    /// De frente, para que se vea el salto de lado a lado.
    static func patinador(derecha: Bool) -> Fase {
        var m = Maniqui()
        let s: Float = derecha ? 1 : -1
        let apoyo: Lado = derecha ? .derecho : .izquierdo
        let libre: Lado = derecha ? .izquierdo : .derecho
        m.tronco(cadera: [-0.16, 0.74, 0.10 * s], inclinacion: 30, cuello: -14)
        m.pierna(apoyo, .objetivo([0.02, Proporciones.tobillo, 0.18 * s], polo: [1, 0.1, 0.1 * s]), pie: .plano(abierto: 8))
        m.pierna(libre, .objetivo([-0.40, Proporciones.tobillo + 0.10, 0.14 * s], polo: [1, -0.3, 0]), pie: .angulo(30))
        m.brazo(apoyo, .angulos(flexion: -34, abduccion: 10, doblez: 30))
        m.brazo(libre, .angulos(flexion: 52, abduccion: 20, doblez: 30))
        return Fase(maniqui: m, equipo: [], giro: -70)
    }

    /// Costal de box: en guardia frente al costal colgado; el golpe es un directo con la mano de atrás.
    static func costal(golpe: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.12, 0.90, 0], inclinacion: 6, cuello: -6)
        if golpe { m.torcer(lumbar: -10, toracica: -22) }
        m.pierna(.izquierdo, .objetivo([0.14, Proporciones.tobillo, -0.16], polo: [1, 0, 0]), pie: .plano(abierto: 14))
        m.pierna(.derecho, .objetivo([-0.30, Proporciones.tobillo + 0.02, 0.16], polo: [1, 0, 0.2]), pie: .angulo(22))
        let cabeza = m.punto(en: .cabeza)
        m.brazo(.izquierdo, .objetivo(cabeza + [0.24, -0.10, -0.08], polo: [-0.2, -1, -0.4]))
        if golpe {
            let h = m.punto(en: .hombroD)
            m.brazo(.derecho, .objetivo([h.x + 0.62, h.y - 0.02, 0.02], polo: [0, -1, 0.6]))
        } else {
            m.brazo(.derecho, .objetivo(cabeza + [0.16, -0.12, 0.10], polo: [-0.2, -1, 0.4]))
        }
        let x: Float = 0.72
        let equipo: [Equipo] = [
            .tubo(de: [x, 0.62, 0], a: [x, 1.62, 0], radio: 0.17),
            .tubo(de: [x, 1.62, 0], a: [x, 2.05, 0], radio: 0.008),
        ]
        return Fase(maniqui: m, equipo: equipo, giro: -15)
    }

    /// Senderismo: subiendo, un pie apoyado en una roca más alta y el tronco un poco al frente.
    static func senderismo(paso: Int) -> Fase {
        var m = Maniqui()
        if paso == 0 {
            m.tronco(cadera: [-0.10, 0.96, 0], inclinacion: 12, cuello: -8)
            m.pierna(.derecho, .objetivo([0.22, 0.26 + Proporciones.tobillo, 0.11], polo: [1, 0.2, 0.1]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .objetivo([-0.30, Proporciones.tobillo + 0.02, -0.11], polo: [1, 0, 0]), pie: .angulo(24))
            m.brazo(.derecho, .angulos(flexion: -18, abduccion: 6, doblez: 18))
            m.brazo(.izquierdo, .angulos(flexion: 24, abduccion: 6, doblez: 22))
        } else {
            m.tronco(cadera: [0.12, 1.16, 0], inclinacion: 8, cuello: -6)
            m.pierna(.derecho, .objetivo([0.20, 0.26 + Proporciones.tobillo, 0.11], polo: [1, 0.2, 0.1]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .angulos(flexion: 30, abduccion: 2, doblez: 70), pie: .angulo(10))
            m.brazo(.derecho, .angulos(flexion: 22, abduccion: 6, doblez: 18))
            m.brazo(.izquierdo, .angulos(flexion: -18, abduccion: 6, doblez: 18))
        }
        return Fase(maniqui: m, equipo: [.caja(tam: [0.50, 0.26, 0.60], centro: [0.24, 0.13, 0], chaflan: 0.06)])
    }
}
