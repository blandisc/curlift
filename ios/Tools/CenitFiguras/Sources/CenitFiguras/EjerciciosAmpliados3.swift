import simd

/// Tanda 3 de la biblioteca ampliada: core, cardio, brazos y hombro. Aquí aparecen los giros que el maniquí no usaba
/// (`girarPalma`, `torcer`, `inclinarDeLado`) y el equipo nuevo (rueda abdominal, silla romana, elíptica, escaladora, bici
/// de aire, bicicleta, cuerdas de batalla).
extension Ejercicios {
    static let tanda3: [Ejercicio] = [
        // Core
        Ejercicio(id: "side-plank", nombre: "Plancha lateral", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: planchaLateral(), final: planchaLateral()),
        Ejercicio(id: "hollow-hold", nombre: "Posición de canoa", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: canoa(), final: canoa()),
        Ejercicio(id: "cable-crunch", nombre: "Crunch en polea", grupo: .core, foco: [.tronco, .brazos, .carga],
                  inicio: crunchPolea(abajo: false), final: crunchPolea(abajo: true)),
        Ejercicio(id: "machine-crunch", nombre: "Crunch en máquina", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: crunchMaquina(abajo: false), final: crunchMaquina(abajo: true)),
        Ejercicio(id: "decline-crunch", nombre: "Abdominales en banco declinado", grupo: .core,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: crunchDeclinado(arriba: false), final: crunchDeclinado(arriba: true)),
        Ejercicio(id: "bicycle-crunch", nombre: "Abdominales bicicleta", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: bicicletaAbdominal(derecha: true), final: bicicletaAbdominal(derecha: false)),
        Ejercicio(id: "reverse-crunch", nombre: "Abdominales inversos", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: crunchInverso(arriba: false), final: crunchInverso(arriba: true)),
        Ejercicio(id: "v-up", nombre: "Abdominales en V", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: abdominalV(cerrado: false), final: abdominalV(cerrado: true)),
        Ejercicio(id: "toes-to-bar", nombre: "Pies a la barra", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: piesALaBarra(arriba: false), final: piesALaBarra(arriba: true)),
        Ejercicio(id: "ab-wheel", nombre: "Rueda abdominal", grupo: .core, foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: ruedaAbdominal(estirado: false), final: ruedaAbdominal(estirado: true)),
        Ejercicio(id: "russian-twist", nombre: "Giros rusos", grupo: .core,
                  inicio: girosRusos(derecha: false), final: girosRusos(derecha: true)),
        Ejercicio(id: "cable-woodchop", nombre: "Leñador en polea", grupo: .core,
                  inicio: lenador(abajo: false), final: lenador(abajo: true)),
        Ejercicio(id: "pallof-press", nombre: "Press Pallof", grupo: .core,
                  inicio: pallof(extendido: false), final: pallof(extendido: true)),
        Ejercicio(id: "dead-bug", nombre: "Dead bug", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: deadBug(estirado: false), final: deadBug(estirado: true)),
        Ejercicio(id: "bird-dog", nombre: "Bird dog", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: birdDog(estirado: false), final: birdDog(estirado: true)),
        Ejercicio(id: "stomach-vacuum", nombre: "Vacío abdominal", grupo: .core, foco: [.tronco, .brazos, .muslos],
                  inicio: vacioAbdominal(adentro: false), final: vacioAbdominal(adentro: true)),
        Ejercicio(id: "side-bend", nombre: "Inclinaciones laterales con mancuerna", grupo: .core,
                  inicio: inclinacionLateral(abajo: false), final: inclinacionLateral(abajo: true)),
        Ejercicio(id: "farmer-walk", nombre: "Paseo del granjero", grupo: .core, foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: paseoGranjero(paso: 0), final: paseoGranjero(paso: 1)),
        Ejercicio(id: "captains-chair-knee-raise", nombre: "Elevación de rodillas en silla romana", grupo: .core,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: sillaRomana(arriba: false), final: sillaRomana(arriba: true)),

        // Cardio
        Ejercicio(id: "elliptical", nombre: "Elíptica", grupo: .cardio, foco: [.tronco, .brazos, .piernas],
                  inicio: eliptica(paso: 0), final: eliptica(paso: 1)),
        Ejercicio(id: "stair-climber", nombre: "Escaladora", grupo: .cardio, foco: [.tronco, .brazos, .piernas],
                  inicio: escaladora(paso: 0), final: escaladora(paso: 1)),
        Ejercicio(id: "battle-ropes", nombre: "Cuerdas de batalla", grupo: .cardio, foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: cuerdasBatalla(arriba: true), final: cuerdasBatalla(arriba: false)),
        Ejercicio(id: "mountain-climber", nombre: "Escaladores", grupo: .cardio, foco: [.tronco, .brazos, .piernas],
                  inicio: escaladores(paso: 0), final: escaladores(paso: 1)),
        Ejercicio(id: "jumping-jacks", nombre: "Saltos de tijera", grupo: .cardio, foco: [.tronco, .brazos, .piernas],
                  inicio: saltosTijera(abiertos: false), final: saltosTijera(abiertos: true)),
        Ejercicio(id: "air-bike", nombre: "Bicicleta de aire", grupo: .cardio, foco: [.tronco, .piernas, .brazos],
                  inicio: biciAire(angulo: 20), final: biciAire(angulo: 200)),
        Ejercicio(id: "running", nombre: "Correr", grupo: .cardio, foco: [.tronco, .brazos, .piernas],
                  inicio: correrAfuera(paso: 0), final: correrAfuera(paso: 1)),
        Ejercicio(id: "walking", nombre: "Caminar", grupo: .cardio, foco: [.tronco, .brazos, .piernas],
                  inicio: caminar(paso: 0), final: caminar(paso: 1)),
        Ejercicio(id: "cycling", nombre: "Ciclismo", grupo: .cardio, foco: [.tronco, .piernas, .brazos],
                  inicio: ciclismo(angulo: 20), final: ciclismo(angulo: 200)),
        Ejercicio(id: "swimming", nombre: "Nadar", grupo: .cardio, foco: [.tronco, .brazos, .piernas],
                  inicio: nadar(paso: 0), final: nadar(paso: 1)),
    ]

    // MARK: - Core

    /// Plancha lateral sobre el antebrazo izquierdo, de frente a la cámara: el cuerpo recto de los pies a la cabeza y
    /// el brazo de arriba hacia el techo.
    static func planchaLateral() -> Fase {
        var m = Maniqui()
        // De lado: el frente del cuerpo mira a +Z (la cámara), la cabeza hacia +X y el lado derecho arriba.
        let deLado = simd_quatf(simd_float3x3(columns: ([0, 0, 1], [1, 0, 0], [0, 1, 0])))
        let a: Float = 15
        let dir = V3(cos(rad(a)), sin(rad(a)), 0)
        let tobillos = V3(-0.86, 0.15, 0)
        let cadera = tobillos + dir * 0.905
        m.raiz = cadera
        m[.cadera] = simd_normalize(rotZ(a) * deLado)
        m[.cuello] = rotZ(4)
        m.pierna(.izquierdo, .objetivo(tobillos + [0, -0.09, 0], polo: [0, 0, 1]), pie: .angulo(10))
        m.pierna(.derecho, .objetivo(tobillos + [0.06, 0.08, 0], polo: [0, 0, 1]), pie: .angulo(10))
        let hI = m.punto(en: .hombroI)
        m.brazo(.izquierdo, .objetivo([hI.x + 0.03, 0.045, 0.27], polo: [0, -1, -0.2]))
        let hD = m.punto(en: .hombroD)
        m.brazo(.derecho, .objetivo(hD + [0.02, 0.57, 0.02], polo: [0, 0, 1]))
        return Fase(maniqui: m, equipo: [])
    }

    /// Posición de canoa: boca arriba, la espalda baja pegada al piso, los hombros y las piernas despegados y los
    /// brazos estirados atrás de la cabeza.
    static func canoa() -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.11, 0], inclinacion: -78, lumbar: 4, toracica: 8, cuello: 10)
        m.piernas(.angulos(flexion: 14, abduccion: 1, doblez: 3), pie: .angulo(26))
        m.brazos(.angulos(flexion: 168, abduccion: 6, doblez: 4))
        return Fase(maniqui: m, equipo: [])
    }

    /// Crunch en polea alta: de rodillas frente a la polea, la cuerda junto a la cabeza; la espalda se enrolla.
    static func crunchPolea(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.deRodillas(x: -0.10, inclinacion: 38, cuello: 14)
            m[.lumbar] = rotZ(-26); m[.torax] = rotZ(-24)
        } else {
            m.deRodillas(x: 0, inclinacion: 14, cuello: 4)
        }
        let manoD = m.punto(en: .cabeza, [0.05, 0.03, 0.11])
        m.brazo(.derecho, .objetivo(manoD, polo: m.direccion(en: .torax, [1, -0.3, 0.6])))
        m.brazo(.izquierdo, .objetivo(espejoEn(m, manoD), polo: m.direccion(en: .torax, [1, -0.3, -0.6])))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let medio = (manos[0] + manos[1]) / 2
        let rueda = V3(0.72, 2.05, 0)
        let nudo = medio + simd_normalize(rueda - medio) * 0.14
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: nudo, agarre: .cuerda(nudo: nudo), manos: manos,
                                                       haciaX: -1))
    }

    /// El reflejo en Z de un punto del lado derecho, respecto al plano medio del cuerpo (la figura no está girada).
    static func espejoEn(_ m: Maniqui, _ p: V3) -> V3 { espejo(p) }

    /// Crunch en máquina: sentado, las manos en los mangos junto a los hombros; el cojín del pecho baja con el tronco.
    static func crunchMaquina(abajo: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.48, 0)
        m.sentado(asiento: asiento, respaldo: abajo ? -26 : 6, lumbar: abajo ? 18 : 0, cuello: abajo ? 8 : 0,
                  pies: [0.42, 0.14, 0.15], polo: [1, 0.6, 0.3], pie: .angulo(-6))
        if abajo { m[.torax] = rotZ(-16) }
        // Los mangos sobre los hombros, al frente; las palancas bajan por los costados hasta el eje junto a la cadera.
        let manoD = m.punto(en: .torax, [0.12, 0.31, 0.19])
        m.brazos(.objetivo(manoD, polo: m.direccion(en: .torax, [0.2, -1, 0.5])))
        let pivote = V3(0.10, 0.66, 0.31)
        var equipo = Maquinas.asiento(asiento, respaldo: 6, alto: 0.70)
        equipo += [
            .rodillo(centro: [0.40, 0.26, 0], largo: 0.36, radio: 0.045),
            .tubo(de: [0.40, 0.05, 0], a: [0.40, 0.26, 0], radio: 0.025),
            .caja(tam: [0.50, 0.04, 0.80], centro: [0.10, 0.02, 0]),
        ]
        for s: Float in [1, -1] {
            let mano = s > 0 ? m.palma(.derecho) : m.palma(.izquierdo)
            let p = V3(pivote.x, pivote.y, s * pivote.z)
            let codo = V3(mano.x, mano.y, s * pivote.z)
            equipo += [
                .tubo(de: [p.x, 0.04, p.z], a: p, radio: 0.03),
                .tubo(de: p, a: codo, radio: 0.022),
                .tubo(de: codo, a: mano + [0, 0, s * 0.06], radio: 0.018),
                .volante(centro: p + [0, 0, s * 0.02], radio: 0.06, grosor: 0.04),
            ]
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Abdominales en banco declinado: las piernas enganchadas en los rodillos y los brazos cruzados; el tronco sube
    /// del banco hacia las rodillas.
    static func crunchDeclinado(arriba: Bool) -> Fase {
        var m = Maniqui()
        let equipo = sobreBanco(&m, angulo: -18)
        if arriba {
            m.tronco(cadera: m.raiz, inclinacion: -38, lumbar: 14, toracica: 12, cuello: 10)
            m.piernas(.objetivo([0.50, 0.30, 0.13], polo: [1, 0.8, 0.2]), pie: .angulo(15))
        } else {
            m[.cuello] = rotZ(-18)
        }
        m.brazo(.derecho, .objetivo(m.punto(en: .torax, [0.16, 0.21, -0.12]), polo: m.direccion(en: .torax, [0.2, -1, 0.6])))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .torax, [0.22, 0.15, 0.12]), polo: m.direccion(en: .torax, [0.2, -1, -0.6])))
        return Fase(maniqui: m, equipo: equipo, giro: 180)
    }

    /// Abdominales bicicleta: el codo derecho va a la rodilla izquierda mientras la otra pierna se estira; luego al revés.
    static func bicicletaAbdominal(derecha: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, lumbar: 8, toracica: 22, cuello: 14)
        m.torcer(lumbar: derecha ? -10 : 10, toracica: derecha ? -22 : 22)
        let (dobla, estira): (Lado, Lado) = derecha ? (.izquierdo, .derecho) : (.derecho, .izquierdo)
        m.pierna(dobla, .angulos(flexion: 92, abduccion: 2, doblez: 104), pie: .angulo(20))
        m.pierna(estira, .angulos(flexion: 34, abduccion: 2, doblez: 6), pie: .angulo(20))
        m.brazo(.derecho, .objetivo(m.punto(en: .cabeza, [-0.07, 0.07, 0.10]), polo: m.direccion(en: .torax, [0.3, 0.4, 1])))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cabeza, [-0.07, 0.07, -0.10]), polo: m.direccion(en: .torax, [0.3, 0.4, -1])))
        return Fase(maniqui: m, equipo: [])
    }

    /// Abdominales inversos: boca arriba con la cadera y las rodillas a 90°; la pelvis se enrolla y las rodillas van
    /// al pecho. Las manos planas a los lados.
    static func crunchInverso(arriba: Bool) -> Fase {
        var m = Maniqui()
        if arriba {
            m.tronco(cadera: [-0.04, 0.20, 0], inclinacion: -126, lumbar: 26, toracica: 10, cuello: 2)
        } else {
            m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, cuello: 2)
        }
        m.piernas(.angulos(flexion: 88, abduccion: 2, doblez: 96), pie: .angulo(16))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.52, 0.035, 0.26], polo: [0, 0.4, 1]), muneca: 10)
        return Fase(maniqui: m, equipo: [])
    }

    /// Abdominales en V: de acostado y estirado (los brazos atrás de la cabeza) a la V, las manos hacia las espinillas.
    static func abdominalV(cerrado: Bool) -> Fase {
        var m = Maniqui()
        if cerrado {
            m.tronco(cadera: [0, 0.10, 0], inclinacion: -44, lumbar: 6, toracica: 6, cuello: 8)
            m.piernas(.angulos(flexion: 92, abduccion: 2, doblez: 4), pie: .angulo(26))
            m.brazos(.angulos(flexion: 96, abduccion: 4, doblez: 4))
        } else {
            m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, cuello: 2)
            m.piernas(.angulos(flexion: 6, abduccion: 2, doblez: 2), pie: .angulo(24))
            m.brazos(.angulos(flexion: 172, abduccion: 4, doblez: 4))
        }
        return Fase(maniqui: m, equipo: [])
    }

    /// Pies a la barra: colgado, las piernas casi rectas suben hasta tocar la barra; el cuerpo se va un poco atrás.
    static func piesALaBarra(arriba: Bool) -> Fase {
        var m = Maniqui()
        let h = alturaBarraDominadas
        m.colgado(barra: h, manos: 0.36, inclinacion: arriba ? -30 : -4, cuello: arriba ? 4 : -8,
                  piernas: arriba ? 146 : 4, doblez: arriba ? 12 : 4)
        return Fase(maniqui: m, equipo: [.barraDominadas(altura: h)], piso: false, giro: 14)
    }

    /// Rueda abdominal: de rodillas con la rueda bajo los hombros; rueda al frente hasta quedar estirado cerca del piso.
    static func ruedaAbdominal(estirado: Bool) -> Fase {
        var m = Maniqui()
        let rodilla = V3(-0.42, 0.055, 0)
        let rueda: V3
        if estirado {
            let ang: Float = 13
            let dir = V3(cos(rad(ang)), sin(rad(ang)), 0)
            let cadera = rodilla + dir * 0.45
            m.tronco(cadera: [cadera.x, cadera.y, 0], inclinacion: 90 - ang, lumbar: 2, cuello: -6)
            let h = m.punto(en: .hombroD)
            rueda = [h.x + 0.55, 0.095, 0]
        } else {
            m.tronco(cadera: [-0.30, 0.52, 0], inclinacion: 64, lumbar: 12, toracica: 6, cuello: -18)
            let h = m.punto(en: .hombroD)
            rueda = [h.x + 0.06, 0.095, 0]
        }
        m.piernas(.objetivo([rodilla.x - 0.42, 0.06, 0.12], polo: [1, -0.3, 0]), pie: .angulo(35))
        m.brazos(.objetivo(rueda + [0, 0, 0.105], polo: [-0.3, -1, 0.3]))
        return Fase(maniqui: m, equipo: [.ruedaAbdominal(centro: rueda)])
    }

    /// Giros rusos: sentado en V con los pies despegados; el disco va de un lado de la cadera al otro con el tronco.
    static func girosRusos(derecha: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.10, 0], inclinacion: -48, lumbar: 4, toracica: 6, cuello: 8)
        // Del centro (el disco frente al ombligo) al lado derecho (junto a la cadera, del lado de la cámara): girar a la
        // izquierda lo esconde detrás de los muslos.
        if derecha { m.torcer(lumbar: 16, toracica: 30) }
        m.piernas(.angulos(flexion: 96, abduccion: 4, doblez: 92), pie: .angulo(16))
        let frente = m.direccion(en: .torax, [1, 0, 0])
        let lado = m.direccion(en: .torax, [0, 0, 1])
        let centro = m.punto(en: .torax, derecha ? [0.34, -0.18, 0] : [0.36, -0.04, 0])
        m.brazo(.derecho, .objetivo(centro + lado * 0.11, polo: m.direccion(en: .torax, [0, -1, 0.6])))
        m.brazo(.izquierdo, .objetivo(centro - lado * 0.11, polo: m.direccion(en: .torax, [0, -1, -0.6])))
        return Fase(maniqui: m, equipo: [.disco(centro: centro, eje: frente, radio: 0.12)])
    }

    /// Leñador en polea: de lado a la polea alta (a la izquierda), las dos manos en el estribo bajan en diagonal hasta
    /// la cadera derecha mientras el tronco gira.
    static func lenador(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.02, cuello: -4, pies: 0.24, rodillas: abajo ? 0.07 : 0.02)
        m.torcer(lumbar: abajo ? 10 : -12, toracica: abajo ? 24 : -26)
        if abajo { m.inclinarDeLado(lumbar: 4, toracica: 4) }
        let manos: V3 = abajo ? m.punto(en: .cadera, [0.20, -0.06, 0.22]) : [0.18, 1.78, -0.30]
        m.brazo(.derecho, .objetivo(manos + [0, 0.0, 0.05], polo: [0, -1, 0.4]))
        m.brazo(.izquierdo, .objetivo(manos + [0, 0.0, -0.05], polo: [0, -1, -0.4]))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        let rueda = V3(0.10, 2.10, -1.05)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1), .cable(desde: rueda, hasta: c),
                                         .agarre(.estribo(eje: [0, 0, 1]), manos: [c])])
    }

    /// Press Pallof: de lado a la polea a la altura del pecho; las manos empujan el estribo al frente sin dejar que el
    /// cable gire el tronco.
    static func pallof(extendido: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.02, cuello: -2, pies: 0.22, rodillas: 0.05)
        let pecho = m.punto(en: .torax, [0.16, 0.14, 0])
        let manos: V3 = extendido ? pecho + [0.42, 0.02, 0] : pecho + [0.06, -0.01, 0]
        m.brazo(.derecho, .objetivo(manos + [0, 0, 0.04], polo: [-0.3, -1, 0.6]))
        m.brazo(.izquierdo, .objetivo(manos + [0, 0, -0.04], polo: [-0.3, -1, -0.6]))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        let rueda = V3(c.x - 0.05, c.y, -1.10)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1), .cable(desde: rueda, hasta: c),
                                         .agarre(.estribo(eje: [0, 1, 0]), manos: [c])])
    }

    /// Dead bug: boca arriba, los brazos al techo y las rodillas a 90°; el brazo derecho va atrás y la pierna izquierda
    /// se estira cerca del piso.
    static func deadBug(estirado: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, cuello: 4)
        m.pierna(.derecho, .angulos(flexion: 90, abduccion: 3, doblez: 90), pie: .angulo(10))
        m.brazo(.izquierdo, .angulos(flexion: 92, abduccion: 4, doblez: 4))
        if estirado {
            m.pierna(.izquierdo, .angulos(flexion: 14, abduccion: 3, doblez: 4), pie: .angulo(20))
            m.brazo(.derecho, .angulos(flexion: 168, abduccion: 4, doblez: 4))
        } else {
            m.pierna(.izquierdo, .angulos(flexion: 90, abduccion: 3, doblez: 90), pie: .angulo(10))
            m.brazo(.derecho, .angulos(flexion: 92, abduccion: 4, doblez: 4))
        }
        return Fase(maniqui: m, equipo: [])
    }

    /// Bird dog: en cuatro puntos; el brazo derecho al frente y la pierna izquierda atrás, en línea con la espalda.
    static func birdDog(estirado: Bool) -> Fase {
        var m = Maniqui()
        m.cuatroApoyos(x: -0.25, cuello: -10)
        if estirado {
            m.brazo(.derecho, .angulos(flexion: 172, abduccion: 4, doblez: 4))
            m.pierna(.izquierdo, .angulos(flexion: 2, abduccion: 2, doblez: 4), pie: .angulo(20))
        }
        return Fase(maniqui: m, equipo: [])
    }

    /// Vacío abdominal: de pie, inclinado con las manos en los muslos; al sacar el aire la espalda se redondea un poco y
    /// el abdomen se mete.
    static func vacioAbdominal(adentro: Bool) -> Fase {
        var m = Maniqui()
        m.bisagra(inclinacion: 34, rodillas: 0.35, pies: 0.15, cuello: -6, lumbar: adentro ? 8 : 0)
        if adentro { m[.torax] = rotZ(-10) }
        let rodD = m.punto(en: .rodillaD)
        m.brazos(.objetivo(rodD + [0.04, 0.10, 0.01], polo: [-0.4, -0.3, 1]))
        return Fase(maniqui: m, equipo: [])
    }

    /// Inclinaciones laterales: la mancuerna en la mano derecha baja por el costado con el tronco; la otra mano detrás
    /// de la cabeza.
    static func inclinacionLateral(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.015, cuello: 0, pies: 0.16)
        m.inclinarDeLado(lumbar: abajo ? 12 : -4, toracica: abajo ? 14 : -4)
        m[.cuello] = simd_normalize(m[.cuello] * rotX(abajo ? 6 : -2))
        let h = m.punto(en: .hombroD)
        m.brazo(.derecho, .objetivo([h.x + 0.02, h.y - 0.57, h.z + 0.07], polo: [-0.4, 0, 1]))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cabeza, [-0.04, 0.06, -0.11]), polo: m.direccion(en: .torax, [0, 0.6, -1])))
        return Fase(maniqui: m, equipo: [.mancuerna(centro: m.palma(.derecho), eje: [1, 0, 0])], giro: -45)
    }

    /// Paseo del granjero: caminando erguido con una mancuerna pesada en cada mano, los brazos rectos a los lados.
    static func paseoGranjero(paso: Int) -> Fase {
        var m = Maniqui()
        let (adelante, atras): (Lado, Lado) = paso == 0 ? (.derecho, .izquierdo) : (.izquierdo, .derecho)
        m.tronco(cadera: [-0.02, 0.92, 0], inclinacion: 1, cuello: -2)
        m.pierna(adelante, .angulos(flexion: 22, abduccion: 2, doblez: 8), pie: .angulo(-4))
        m.pierna(atras, .angulos(flexion: -16, abduccion: 2, doblez: 18), pie: .angulo(24))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.02, h.y - 0.58, h.z + 0.10], polo: [-0.4, 0, 1]))
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [1, 0, 0]))
    }

    /// Silla romana: la espalda en el respaldo y los antebrazos en los cojines; las rodillas suben al pecho.
    static func sillaRomana(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 1.20, 0], inclinacion: arriba ? -8 : -3, lumbar: arriba ? 8 : 0, cuello: arriba ? 0 : -4)
        if arriba {
            m.piernas(.angulos(flexion: 104, abduccion: 3, doblez: 96), pie: .angulo(20))
        } else {
            m.piernas(.angulos(flexion: 4, abduccion: 3, doblez: 6), pie: .angulo(24))
        }
        // Los codos bajo los hombros, en los cojines; las manos en los mangos al frente.
        let h = m.punto(en: .hombroD)
        let codoY = h.y - Proporciones.brazo
        m.brazos(.objetivo([h.x + 0.30, codoY + 0.03, h.z + 0.04], polo: [-0.3, -1, 0.1]))
        let atras = m.punto(en: .torax, [-0.14, 0.10, 0]).x - 0.04
        var equipo: [Equipo] = [
            .caja(tam: [0.07, 0.62, 0.40], centro: [atras, h.y - 0.22, 0], chaflan: 0.025),
            .caja(tam: [0.70, 0.04, 0.80], centro: [0.0, 0.02, 0]),
        ]
        for s: Float in [1, -1] {
            let z = s * (h.z + 0.04)
            equipo += [
                .caja(tam: [0.36, 0.07, 0.11], centro: [h.x + 0.12, codoY - 0.05, z], chaflan: 0.025),
                .tubo(de: [h.x + 0.29, codoY - 0.05, z], a: [h.x + 0.29, codoY + 0.07, z], radio: 0.016),
                .tubo(de: [atras - 0.06, 0.04, s * 0.30], a: [atras - 0.06, codoY - 0.05, s * 0.30], radio: 0.03),
                .tubo(de: [atras - 0.06, codoY - 0.05, s * 0.30], a: [h.x - 0.06, codoY - 0.05, z], radio: 0.025),
                .tubo(de: [atras - 0.06, 0.04, s * 0.30], a: [0.32, 0.04, s * 0.30], radio: 0.025),
            ]
        }
        equipo.append(.tubo(de: [atras - 0.06, codoY - 0.30, -0.30], a: [atras - 0.06, codoY - 0.30, 0.30], radio: 0.025))
        return Fase(maniqui: m, equipo: equipo)
    }

    // MARK: - Cardio

    /// Elíptica: de pie sobre los pedales; el pie de adelante va arriba y la mano del mismo lado atrás.
    static func eliptica(paso: Int) -> Fase {
        var m = Maniqui()
        let (adelante, atras): (Lado, Lado) = paso == 0 ? (.derecho, .izquierdo) : (.izquierdo, .derecho)
        m.tronco(cadera: [-0.10, 1.25, 0], inclinacion: 5, cuello: -6)
        let pieAdelante = V3(0.14, 0.46, 0.15 * adelante.signo), pieAtras = V3(-0.32, 0.34, 0.15 * atras.signo)
        m.pierna(adelante, .objetivo(pieAdelante + [0, 0.07, 0], polo: [1, 0, 0.15 * adelante.signo]), pie: .angulo(-6))
        m.pierna(atras, .objetivo(pieAtras + [0, 0.09, 0], polo: [1, 0, 0.15 * atras.signo]), pie: .angulo(18))
        let h = m.punto(en: .hombroD)
        let manoAtras = V3(h.x + 0.16, h.y - 0.22, 0.25 * adelante.signo)
        let manoAdelante = V3(h.x + 0.42, h.y - 0.08, 0.25 * atras.signo)
        m.brazo(adelante, .objetivo(manoAtras, polo: [-1, -0.4, 0.4 * adelante.signo]))
        m.brazo(atras, .objetivo(manoAdelante, polo: [-0.4, -1, 0.4 * atras.signo]))
        let pies = paso == 0 ? (pieAdelante, pieAtras) : (pieAtras, pieAdelante)
        let manos = (m.palma(.derecho), m.palma(.izquierdo))
        return Fase(maniqui: m, equipo: Maquinas.eliptica(pieD: pies.0, pieI: pies.1, manoD: manos.0, manoI: manos.1))
    }

    /// Escaladora: un pie dos escalones arriba con la rodilla doblada y el otro abajo casi estirado; las manos en los
    /// pasamanos.
    static func escaladora(paso: Int) -> Fase {
        var m = Maniqui()
        let (arriba, abajo): (Lado, Lado) = paso == 0 ? (.derecho, .izquierdo) : (.izquierdo, .derecho)
        m.tronco(cadera: [-0.24, 1.08, 0], inclinacion: 12, cuello: -10)
        let alto = Maquinas.escalon(2), bajo = Maquinas.escalon(0)
        m.pierna(arriba, .objetivo([alto.x - 0.02, alto.y + 0.07, 0.11 * arriba.signo], polo: [1, 0.2, 0.1 * arriba.signo]),
                 pie: .plano(abierto: 6))
        m.pierna(abajo, .objetivo([bajo.x + 0.04, bajo.y + 0.09, 0.11 * abajo.signo], polo: [1, 0, 0.1 * abajo.signo]),
                 pie: .angulo(16))
        m.brazos(.objetivo([0.10, 1.12, 0.31], polo: [-1, -0.5, 0.5]))
        return Fase(maniqui: m, equipo: Maquinas.escaladora())
    }

    /// Cuerdas de batalla: en media sentadilla, una cuerda gruesa en cada mano hasta el ancla al frente; los brazos
    /// suben y bajan y la onda corre por la cuerda.
    static func cuerdasBatalla(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.20, 0.74, 0], inclinacion: 22, cuello: -12)
        m.piernas(.objetivo([0.02, Proporciones.tobillo, 0.20], polo: [1, 0.1, 0.4]), pie: .plano(abierto: 14))
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x + 0.40, h.y + 0.02, 0.20] : [h.x + 0.36, h.y - 0.42, 0.20]
        m.brazos(.objetivo(mano, polo: [-0.6, -1, 0.5]))
        let ancla = V3(1.75, 0.08, 0)
        var equipo: [Equipo] = [.caja(tam: [0.12, 0.16, 0.30], centro: [ancla.x + 0.06, 0.08, 0], chaflan: 0.02)]
        for lado in [Lado.derecho, .izquierdo] {
            let p = m.palma(lado) + [0.06, 0, 0]
            let fin = ancla + [0, 0, 0.08 * lado.signo]
            var puntos: [V3] = []
            for k in 0...28 {
                let t = Float(k) / 28
                let base = p + (fin - p) * t
                let onda = sin(t * 3.2 * .pi + (arriba ? 0 : .pi)) * 0.16 * (1 - t)
                puntos.append(base + [0, onda, 0])
            }
            equipo.append(.banda(puntos: puntos, radio: 0.02))
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Escaladores: en plancha alta, una rodilla llega al pecho y luego la otra.
    static func escaladores(paso: Int) -> Fase {
        var m = Maniqui()
        m.plancha(hombros: 0.60, manosX: 0.34, pies: 0.10)
        let lado: Lado = paso == 0 ? .derecho : .izquierdo
        let cad = m.punto(en: .cadera)
        m.pierna(lado, .objetivo([cad.x + 0.30, 0.16, 0.10 * lado.signo], polo: [1, -0.6, 0.1 * lado.signo]), pie: .angulo(34))
        return Fase(maniqui: m, equipo: [])
    }

    /// Saltos de tijera: de pie con los pies juntos y los brazos abajo; luego los pies abiertos y los brazos arriba.
    static func saltosTijera(abiertos: Bool) -> Fase {
        var m = Maniqui()
        if abiertos {
            m.dePie(x: -0.01, cuello: -2, pies: 0.40, abierto: 18, rodillas: 0.03)
            m.brazos(.angulos(flexion: 8, abduccion: 158, rotacion: 0, doblez: 10))
        } else {
            m.dePie(x: -0.01, cuello: -2, pies: 0.10)
            m.brazos(.angulos(flexion: 2, abduccion: 10, rotacion: 0, doblez: 8))
        }
        return Fase(maniqui: m, equipo: [], giro: -45)
    }

    /// Bicicleta de aire: pedalea y empuja y jala las palancas con los brazos, al revés de las piernas.
    static func biciAire(angulo: Float) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.30, 0.90, 0)
        let eje = V3(0.02, 0.33, 0)
        m.tronco(cadera: asiento + [0.02, 0.10, 0], inclinacion: 18, cuello: -12)
        let a = rad(angulo)
        let biela = V3(cos(a), sin(a), 0) * 0.17
        let pedalD = eje + biela + [0, 0, 0.11], pedalI = eje - biela - [0, 0, 0.11]
        m.pierna(.derecho, .objetivo(pedalD + [-0.04, 0.06, 0], polo: [1, 0.3, 0.1]), pie: .angulo(12))
        m.pierna(.izquierdo, .objetivo(pedalI + [-0.04, 0.06, 0], polo: [1, 0.3, -0.1]), pie: .angulo(12))
        let empuja = cos(a) > 0   // la pierna derecha va adelante: el brazo derecho jala
        let h = m.punto(en: .hombroD)
        let cerca = V3(h.x + 0.24, h.y - 0.26, 0.26), lejos = V3(h.x + 0.50, h.y - 0.16, 0.26)
        let manoD = empuja ? cerca : lejos, manoI = espejo(empuja ? lejos : cerca)
        m.brazo(.derecho, .objetivo(manoD, polo: [-1, -0.4, 0.5]))
        m.brazo(.izquierdo, .objetivo(manoI, polo: [-1, -0.4, -0.5]))
        return Fase(maniqui: m, equipo: Maquinas.biciAire(asiento: asiento, eje: eje, angulo: angulo,
                                                          manoD: m.palma(.derecho), manoI: m.palma(.izquierdo)))
    }

    /// Correr afuera: la zancada larga con un pie en el aire, los brazos al revés de las piernas; sin caminadora.
    static func correrAfuera(paso: Int) -> Fase {
        var m = Maniqui()
        let (d, i): (Lado, Lado) = paso == 0 ? (.derecho, .izquierdo) : (.izquierdo, .derecho)
        m.tronco(cadera: [-0.05, 0.93, 0], inclinacion: 10, cuello: -10)
        m.pierna(d, .angulos(flexion: 34, abduccion: 2, doblez: 26), pie: .angulo(4))
        m.pierna(i, .angulos(flexion: -26, abduccion: 2, doblez: 92), pie: .angulo(30))
        m.brazo(d, .angulos(flexion: -38, abduccion: 6, doblez: 90))
        m.brazo(i, .angulos(flexion: 46, abduccion: 6, doblez: 84))
        return Fase(maniqui: m, equipo: [])
    }

    /// Caminar: el paso con el talón adelante y la punta de atrás despegando; los brazos se balancean poco.
    static func caminar(paso: Int) -> Fase {
        var m = Maniqui()
        let (d, i): (Lado, Lado) = paso == 0 ? (.derecho, .izquierdo) : (.izquierdo, .derecho)
        m.tronco(cadera: [-0.02, 0.925, 0], inclinacion: 2, cuello: -4)
        m.pierna(d, .angulos(flexion: 22, abduccion: 2, doblez: 4), pie: .angulo(-10))
        m.pierna(i, .angulos(flexion: -16, abduccion: 2, doblez: 16), pie: .angulo(26))
        m.brazo(d, .angulos(flexion: -20, abduccion: 6, doblez: 14))
        m.brazo(i, .angulos(flexion: 22, abduccion: 6, doblez: 18))
        return Fase(maniqui: m, equipo: [])
    }

    /// Ciclismo en bicicleta de ruta: inclinado hacia el manubrio, las manos arriba de las palancas.
    static func ciclismo(angulo: Float) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.36, 0.96, 0)
        let eje = V3(0.0, 0.30, 0)
        let manubrio = V3(0.40, 0.98, 0)
        m.tronco(cadera: asiento + [0.02, 0.10, 0], inclinacion: 52, cuello: -34)
        let a = rad(angulo)
        let biela = V3(cos(a), sin(a), 0) * 0.17
        let pedalD = eje + biela + [0, 0, 0.10], pedalI = eje - biela - [0, 0, 0.10]
        m.pierna(.derecho, .objetivo(pedalD + [-0.04, 0.06, 0], polo: [1, 0.3, 0.1]), pie: .angulo(12))
        m.pierna(.izquierdo, .objetivo(pedalI + [-0.04, 0.06, 0], polo: [1, 0.3, -0.1]), pie: .angulo(12))
        m.brazos(.objetivo(manubrio + [0.02, 0.03, 0.19], polo: [-0.3, -1, 0.5]))
        return Fase(maniqui: m, equipo: Maquinas.bicicleta(asiento: asiento, manubrio: manubrio, eje: eje, angulo: angulo))
    }

    /// Nadar (crol): boca abajo en el agua, el cuerpo rota hacia el brazo que jala; un brazo estirado al frente y el otro
    /// volviendo por fuera del agua con el codo alto. La línea del agua corre a los lados.
    static func nadar(paso: Int) -> Fase {
        var m = Maniqui()
        let (frente, recobra): (Lado, Lado) = paso == 0 ? (.derecho, .izquierdo) : (.izquierdo, .derecho)
        let agua: Float = 0.55
        m.tronco(cadera: [-0.10, agua - 0.03, 0], inclinacion: 88, cuello: -10)
        m[.cadera] = simd_normalize(m[.cadera] * rotY(frente == .derecho ? 26 : -26))
        m.brazo(frente, .angulos(flexion: 172, abduccion: 4, doblez: 6))
        m.brazo(recobra, .angulos(flexion: 28, abduccion: 74, doblez: 96))
        m.pierna(frente, .angulos(flexion: 8, abduccion: 2, doblez: 8), pie: .angulo(40))
        m.pierna(recobra, .angulos(flexion: -8, abduccion: 2, doblez: 4), pie: .angulo(40))
        var equipo: [Equipo] = []
        for z: Float in [0.34, -0.34] {
            let puntos = (0...40).map { k -> V3 in
                let x = -1.25 + 2.5 * Float(k) / 40
                return [x, agua - 0.06 + 0.022 * sin(x * 18), z]
            }
            equipo.append(.banda(puntos: puntos, radio: 0.008))
        }
        return Fase(maniqui: m, equipo: equipo, piso: false)
    }
}
