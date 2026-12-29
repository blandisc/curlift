import simd

/// Tanda 8 de la biblioteca ampliada (la biblioteca de Free Exercise DB): pierna y glúteo. Lo que ya había se reutiliza con
/// otro equipo (el rumano, la búlgara, la pantorrilla y el hip thrust en Smith); lo demás tiene postura propia.
extension Ejercicios {
    static let tanda8: [Ejercicio] = [
        Ejercicio(id: "smith-rdl", nombre: "Peso muerto rumano en Smith", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: rumanoSmith(abajo: false), final: rumanoSmith(abajo: true)),
        Ejercicio(id: "smith-bulgarian-split-squat", nombre: "Zancadas búlgaras en Smith", grupo: .pierna, foco: focoPierna,
                  inicio: bulgaraSmith(abajo: false), final: bulgaraSmith(abajo: true)),
        Ejercicio(id: "smith-hip-thrust", nombre: "Hip thrust en Smith", grupo: .pierna, foco: focoPierna,
                  inicio: hipThrustSmith(arriba: false), final: hipThrustSmith(arriba: true)),
        Ejercicio(id: "smith-calf-raise", nombre: "Pantorrilla en Smith", grupo: .pierna, foco: [.piernas, .carga],
                  inicio: pantorrillaSmith(arriba: false), final: pantorrillaSmith(arriba: true)),
        Ejercicio(id: "donkey-calf-raise", nombre: "Pantorrilla tipo burro", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: pantorrillaBurro(arriba: false), final: pantorrillaBurro(arriba: true)),
        Ejercicio(id: "belt-squat", nombre: "Sentadilla con cinturón", grupo: .pierna, foco: [.tronco, .piernas, .carga],
                  inicio: sentadillaCinturon(abajo: false), final: sentadillaCinturon(abajo: true)),
        Ejercicio(id: "pistol-squat", nombre: "Sentadilla pistola", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: sentadillaPistola(abajo: false), final: sentadillaPistola(abajo: true)),
        Ejercicio(id: "glute-ham-raise", nombre: "Elevación glúteo-femoral en GHD", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: curlGHD(arriba: false), final: curlGHD(arriba: true)),
        Ejercicio(id: "reverse-hyperextension", nombre: "Hiperextensión inversa", grupo: .pierna,
                  foco: [.tronco, .piernas],
                  inicio: hiperInversa(arriba: false), final: hiperInversa(arriba: true)),
        Ejercicio(id: "cable-hip-adduction", nombre: "Aducción en polea", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: aduccionPolea(adentro: false), final: aduccionPolea(adentro: true)),
        Ejercicio(id: "quadruped-glute-kickback", nombre: "Patada de glúteo en cuatro puntos", grupo: .pierna,
                  foco: [.tronco, .piernas],
                  inicio: patadaCuatroPuntos(arriba: false), final: patadaCuatroPuntos(arriba: true)),
        Ejercicio(id: "band-lateral-walk", nombre: "Caminata lateral con banda", grupo: .pierna, foco: [.tronco, .piernas],
                  inicio: caminataLateral(abierto: false), final: caminataLateral(abierto: true)),
    ]

    /// Peso muerto rumano en Smith: la bisagra del rumano con la barra entre las guías.
    static func rumanoSmith(abajo: Bool) -> Fase {
        var f = rumano(abajo: abajo)
        if case let .barra(c, _, _, _) = f.equipo.first { f.equipo.append(.smith(x: c.x)) }
        return f
    }

    /// Zancada búlgara en Smith: el pie de atrás en el banco y la barra de la Smith en la espalda; la barra baja derecho.
    static func bulgaraSmith(abajo: Bool) -> Fase {
        var m = Maniqui()
        let guia: Float = -0.10
        m.tronco(cadera: abajo ? [-0.14, 0.58, 0] : [-0.08, 0.90, 0], inclinacion: abajo ? 10 : 5, cuello: -4)
        _ = sobreElPie(&m, en: m.punto(en: .torax, [-0.085, 0.262, 0]), sobre: guia)
        let barra = m.punto(en: .torax, [-0.085, 0.262, 0])
        m.brazos(.objetivo(barra + m.direccion(en: .torax, [0, 0, 0.36]), polo: m.direccion(en: .torax, [-0.8, -1, 0.35])))
        m.pierna(.derecho, .objetivo([0.24, Proporciones.tobillo, 0.12], polo: [1, 0.1, 0.1]), pie: .plano(abierto: 6))
        m.pierna(.izquierdo, .objetivo([-0.70, 0.445, -0.12], polo: [0.6, -1, 0]), pie: .angulo(0))
        let pie = m.mundo()[Articulacion.tobilloI.rawValue].rot.act([1, 0, 0])
        let atras = simd_normalize(V3(-1, -0.12, 0))
        let giro = atan2(pie.x * atras.y - pie.y * atras.x, pie.x * atras.x + pie.y * atras.y)
        m[.tobilloI] = rotZ(giro * 180 / .pi)
        return Fase(maniqui: m, equipo: [.banco(desde: -1.20, hasta: -0.68), .barra(centro: barra), .smith(x: guia)],
                    giro: 24)
    }

    /// Hip thrust en Smith: el del banco con la barra de la Smith; las guías se quedan donde termina la barra arriba.
    static func hipThrustSmith(arriba: Bool) -> Fase {
        var f = hipThrust(arriba: arriba)
        var x: Float = 0
        if case let .barra(c, _, _, _) = hipThrust(arriba: true).equipo.last { x = c.x }
        f.equipo.append(.smith(x: x))
        return f
    }

    /// Pantorrilla en Smith: las puntas en un escalón y la barra de la Smith en la espalda.
    static func pantorrillaSmith(arriba: Bool) -> Fase {
        var m = Maniqui()
        let escalon: Float = 0.11
        let sube: Float = arriba ? 0.09 : 0
        let tobillo = V3(0.0, escalon + Proporciones.tobillo - 0.02 + sube, 0.13)
        m.tronco(cadera: [-0.01, Maniqui.alturaCaderaDePie + escalon - 0.02 + sube, 0], inclinacion: 2)
        m.piernas(.objetivo(tobillo, polo: [1, 0, 0.2]), pie: .angulo(arriba ? 32 : -16))
        let barra = m.punto(en: .torax, [-0.085, 0.262, 0])
        m.brazos(.objetivo(barra + m.direccion(en: .torax, [0, 0, 0.36]), polo: m.direccion(en: .torax, [-0.8, -1, 0.35])))
        return Fase(maniqui: m, equipo: [
            .caja(tam: [0.34, escalon, 0.60], centro: [0.26, escalon / 2, 0], chaflan: 0.015),
            .barra(centro: barra), .smith(x: barra.x),
        ])
    }

    /// Pantorrilla tipo burro: la cadera doblada casi a 90°, los antebrazos en un apoyo al frente y el cojín de la
    /// máquina sobre la cadera; las puntas en el escalón.
    static func pantorrillaBurro(arriba: Bool) -> Fase {
        var m = Maniqui()
        let escalon: Float = 0.11
        let sube: Float = arriba ? 0.08 : 0
        let tobillo = V3(0.0, escalon + Proporciones.tobillo - 0.02 + sube, 0.13)
        m.tronco(cadera: [-0.03, Maniqui.alturaCaderaDePie + escalon - 0.03 + sube, 0], inclinacion: 80, cuello: -24)
        m.piernas(.objetivo(tobillo, polo: [1, 0, 0.2]), pie: .angulo(arriba ? 32 : -16))
        let h = m.punto(en: .hombroD)
        let apoyo = V3(h.x + 0.22, Maniqui.alturaCaderaDePie + escalon - 0.03 + 0.02, 0)
        m.brazos(.objetivo([apoyo.x + 0.10, apoyo.y + 0.06, 0.16], polo: [-0.6, -1, 0.4]), muneca: 10)
        let cojin = m.punto(en: .cadera, [0.0, 0.0, 0]) + V3(-0.02, 0.15, 0)
        return Fase(maniqui: m, equipo: [
            .caja(tam: [0.34, escalon, 0.60], centro: [0.26, escalon / 2, 0], chaflan: 0.015),
            .caja(tam: [0.26, 0.08, 0.40], centro: cojin, chaflan: 0.03),
            .tubo(de: cojin + [-0.10, 0, 0.22], a: [-0.70, cojin.y, 0.22], radio: 0.025),
            .tubo(de: cojin + [-0.10, 0, -0.22], a: [-0.70, cojin.y, -0.22], radio: 0.025),
            .caja(tam: [0.30, 0.06, 0.44], centro: apoyo + [0.10, 0, 0], chaflan: 0.025),
            .tubo(de: apoyo + [0.10, -0.03, 0], a: [apoyo.x + 0.10, 0.04, 0], radio: 0.035),
        ] + Maquinas.columna(x: -0.72, alto: 1.6))
    }

    /// Sentadilla con cinturón: de pie en las dos plataformas, el cinturón en la cadera con la cadena hacia la palanca
    /// de abajo; las manos solo se apoyan en el manubrio del frente.
    static func sentadillaCinturon(abajo: Bool) -> Fase {
        var m = Maniqui()
        let plat: Float = 0.22
        if abajo {
            m.tronco(cadera: [-0.20, 0.56 + plat, 0], inclinacion: 22, lumbar: 0, toracica: -2, cuello: -10)
        } else {
            m.tronco(cadera: [-0.03, Maniqui.alturaCaderaDePie + plat, 0], inclinacion: 3, cuello: -2)
        }
        m.piernas(.objetivo([0.0, plat + Proporciones.tobillo, 0.20], polo: [1, 0.05, 0.38]), pie: .plano(abierto: 16))
        let manubrio = V3(0.34, plat + 0.95, 0)
        m.brazos(.objetivo(manubrio + [0, 0.02, 0.20], polo: [-0.3, -1, 0.4]))
        let cadera = m.punto(en: .cadera)
        let enganche = V3(cadera.x, cadera.y - 0.14, 0)
        return Fase(maniqui: m, equipo: [
            .caja(tam: [0.50, plat, 0.22], centro: [0.02, plat / 2, 0.24], chaflan: 0.012),
            .caja(tam: [0.50, plat, 0.22], centro: [0.02, plat / 2, -0.24], chaflan: 0.012),
            .caja(tam: [0.26, 0.05, 0.40], centro: cadera + [0, -0.02, 0], chaflan: 0.02),
            .tubo(de: enganche, a: [enganche.x, 0.10, 0], radio: 0.012),
            .tubo(de: [-0.85, 0.10, 0], a: [enganche.x + 0.05, 0.10, 0], radio: 0.03),
            .volante(centro: [-0.85, 0.10, 0], radio: 0.06, grosor: 0.05),
            .tubo(de: manubrio + [0, 0, -0.34], a: manubrio + [0, 0, 0.34], radio: 0.02),
            .tubo(de: manubrio + [0, 0, 0.34], a: [manubrio.x, 0.04, 0.34], radio: 0.03),
            .tubo(de: manubrio + [0, 0, -0.34], a: [manubrio.x, 0.04, -0.34], radio: 0.03),
        ])
    }

    /// Sentadilla pistola: de pie sobre la pierna derecha; la izquierda se estira al frente y los brazos equilibran.
    static func sentadillaPistola(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.22, 0.40, 0.02], inclinacion: 40, lumbar: 4, toracica: 2, cuello: -14)
            m.brazos(.angulos(flexion: 120, abduccion: 6, rotacion: 0, doblez: 4))
            m.pierna(.izquierdo, .angulos(flexion: 118, abduccion: 2, doblez: 4), pie: .angulo(-10))
        } else {
            m.tronco(cadera: [-0.03, 0.955, 0.02], inclinacion: 2, cuello: -2)
            m.brazos(.angulos(flexion: 86, abduccion: 6, rotacion: 0, doblez: 4))
            m.pierna(.izquierdo, .angulos(flexion: 55, abduccion: 2, doblez: 40), pie: .angulo(-10))
        }
        m.pierna(.derecho, .objetivo([0.0, Proporciones.tobillo, 0.10], polo: [1, 0.05, 0.2]), pie: .plano(abierto: 8))
        return Fase(maniqui: m, equipo: [], giro: 20)
    }

    /// Curl femoral en GHD: las rodillas en el cojín y los tobillos bajo el rodillo; el cuerpo recto sube de horizontal
    /// a vertical doblando las rodillas.
    static func curlGHD(arriba: Bool) -> Fase {
        var m = Maniqui()
        let rodilla = V3(0.0, 0.98, 0)
        let a: Float = arriba ? 8 : 84   // del muslo respecto a la vertical, hacia adelante
        let cadera = rodilla + V3(sin(rad(a)), cos(rad(a)), 0) * Proporciones.muslo
        m.tronco(cadera: cadera, inclinacion: a, cuello: arriba ? -4 : -20)
        let tobillo = V3(rodilla.x - Proporciones.pierna + 0.02, rodilla.y + 0.02, 0.12)
        m.piernas(.objetivo(tobillo, polo: [0, -1, 0]), pie: .angulo(-20))
        m.brazos(.objetivo(m.punto(en: .torax, [0.17, 0.15, 0.10]), polo: m.direccion(en: .torax, [0, -1, 0.8])))
        let cojin = rodilla + V3(0.06, -0.10, 0)
        let placa = V3(tobillo.x - 0.12, tobillo.y - 0.02, 0)
        return Fase(maniqui: m, equipo: [
            .caja(tam: [0.26, 0.12, 0.44], centro: cojin, chaflan: 0.05),
            .rodillo(centro: [tobillo.x, tobillo.y + 0.085, 0], largo: 0.40, radio: 0.045),
            .caja(tam: [0.04, 0.28, 0.40], centro: placa, chaflan: 0.01),
            .tubo(de: cojin - [0, 0.06, 0], a: [cojin.x, 0.04, 0], radio: 0.04),
            .tubo(de: placa - [0, 0.14, 0], a: [placa.x, 0.04, 0], radio: 0.04),
            .caja(tam: [0.90, 0.05, 0.50], centro: [(cojin.x + placa.x) / 2, 0.025, 0]),
        ])
    }

    /// Hiperextensión inversa: boca abajo con la cadera en la orilla del cojín y las manos en las manijas; las piernas
    /// rectas cuelgan y suben hasta quedar en línea con el tronco, con el rodillo del péndulo en los tobillos.
    static func hiperInversa(arriba: Bool) -> Fase {
        var m = Maniqui()
        let alto: Float = 1.0
        m.bocaAbajo(sobre: alto, x: -0.05, cuello: -24)
        m.piernas(.angulos(flexion: arriba ? -4 : 74, abduccion: 3, doblez: arriba ? 4 : 8), pie: .angulo(10))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.24, alto - 0.06, 0.24], polo: [-0.5, -0.4, 1]))
        let pivote = V3(-0.05, alto - 0.12, 0)
        let tobillo = m.punto(en: .tobilloD) * V3(1, 1, 0)
        let rodillo = tobillo + (simd_normalize(tobillo - pivote) * 0.02) + V3(0, 0.05, 0)
        return Fase(maniqui: m, equipo: [
            .caja(tam: [0.62, 0.08, 0.40], centro: [0.28, alto + 0.04, 0], chaflan: 0.025),
            .tubo(de: [h.x + 0.24, alto - 0.06, -0.30], a: [h.x + 0.24, alto - 0.06, 0.30], radio: 0.02),
            .tubo(de: [0.28, alto, 0], a: [0.28, 0.04, 0], radio: 0.045),
            .caja(tam: [1.20, 0.05, 0.60], centro: [0.10, 0.025, 0]),
            .volante(centro: pivote + [0, 0, 0.26], radio: 0.06, grosor: 0.04),
            .tubo(de: pivote + [0, 0, 0.26], a: rodillo + [0, 0, 0.26], radio: 0.022),
            .rodillo(centro: rodillo, largo: 0.44, radio: 0.05),
        ])
    }

    /// Aducción en polea: de lado a la polea baja con la tobillera en la pierna de adentro (la derecha); la pierna va de
    /// abierta hacia la polea a cruzar por delante de la otra. De frente a la cámara.
    static func aduccionPolea(adentro: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.02, 0.955, -0.04], inclinacion: 2, cuello: 0)
        m.pierna(.izquierdo, .objetivo([0.0, Proporciones.tobillo, -0.17], polo: [1, 0, 0]), pie: .plano(abierto: 8))
        m.pierna(.derecho, .angulos(flexion: adentro ? 10 : 4, abduccion: adentro ? -16 : 30, doblez: 2), pie: .angulo(0))
        let hD = m.punto(en: .hombroD)
        let rueda = V3(0.06, 0.14, 0.70)
        m.brazo(.derecho, .objetivo([hD.x + 0.06, 1.05, rueda.z - 0.07], polo: [-0.3, -1, 0.4]))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cadera, [0.04, 0.06, -0.20]), polo: [-0.6, -0.2, -1]))
        let tobillo = m.punto(en: .tobilloD)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1), .cable(desde: rueda, hasta: tobillo),
                                         .tubo(de: tobillo + [0, 0, -0.05], a: tobillo + [0, 0, 0.05], radio: 0.05)],
                    giro: -40)
    }

    /// Patada de glúteo en cuatro puntos: en cuatro apoyos; la pierna derecha, con la rodilla doblada a 90°, sube hasta
    /// que el muslo queda en línea con la espalda y la planta mira al techo.
    static func patadaCuatroPuntos(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.cuatroApoyos(x: -0.25, cuello: -10)
        if arriba {
            m.pierna(.derecho, .angulos(flexion: -6, abduccion: 2, doblez: 88), pie: .angulo(0))
        }
        return Fase(maniqui: m, equipo: [.caja(tam: [1.30, 0.03, 0.60], centro: [-0.05, 0.015, 0])], giro: 20)
    }

    /// Caminata lateral con banda: en media sentadilla con la banda en los tobillos; el pie derecho da un paso al lado
    /// estirando la banda. De frente a la cámara.
    static func caminataLateral(abierto: Bool) -> Fase {
        var m = Maniqui()
        let z: Float = abierto ? 0.11 : 0
        m.tronco(cadera: [-0.12, 0.80, z], inclinacion: 18, cuello: -8)
        m.pierna(.izquierdo, .objetivo([0.0, Proporciones.tobillo, -0.15], polo: [1, 0, -0.3]), pie: .plano(abierto: 6))
        m.pierna(.derecho, .objetivo([0.0, Proporciones.tobillo, abierto ? 0.40 : 0.15], polo: [1, 0, 0.3]),
                 pie: .plano(abierto: 6))
        m.brazos(.objetivo(m.punto(en: .torax, [0.30, -0.05, 0]) + [0.05, 0, 0], polo: [-0.4, -1, 0.6]))
        let d = m.punto(en: .tobilloD), i = m.punto(en: .tobilloI)
        return Fase(maniqui: m, equipo: [
            .banda(puntos: [d + [0.02, 0.03, 0.04], i + [0.02, 0.03, -0.04]], radio: 0.016),
        ], giro: -62)
    }
}
