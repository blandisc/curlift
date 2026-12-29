import simd

/// Tanda 4 de la biblioteca ampliada: brazos, hombro, pecho y espalda. Las variantes que antes se veían iguales buscan su
/// diferencia visible: el cruce de poleas alto baja las manos cruzadas con un pie adelante; el tríceps supino y el curl
/// invertido giran la palma (`girarPalma`).
extension Ejercicios {
    static let tanda4: [Ejercicio] = [
        // Brazos
        Ejercicio(id: "db-preacher-curl", nombre: "Curl predicador con mancuerna", grupo: .brazos,
                  inicio: curlPredicadorMancuerna(arriba: false), final: curlPredicadorMancuerna(arriba: true)),
        Ejercicio(id: "machine-curl", nombre: "Curl en máquina", grupo: .brazos,
                  inicio: curlMaquina(arriba: false), final: curlMaquina(arriba: true)),
        Ejercicio(id: "bayesian-curl", nombre: "Curl bayesiano", grupo: .brazos,
                  inicio: curlBayesiano(arriba: false), final: curlBayesiano(arriba: true)),
        Ejercicio(id: "concentration-curl", nombre: "Curl concentrado", grupo: .brazos,
                  inicio: curlConcentrado(arriba: false), final: curlConcentrado(arriba: true)),
        Ejercicio(id: "spider-curl", nombre: "Curl araña", grupo: .brazos,
                  inicio: curlArana(arriba: false), final: curlArana(arriba: true)),
        Ejercicio(id: "zottman-curl", nombre: "Curl Zottman", grupo: .brazos,
                  inicio: curlZottman(bajando: false), final: curlZottman(bajando: true)),
        Ejercicio(id: "reverse-curl", nombre: "Curl invertido", grupo: .brazos,
                  inicio: curlInvertido(arriba: false), final: curlInvertido(arriba: true)),
        Ejercicio(id: "wrist-curl", nombre: "Curl de muñeca", grupo: .brazos,
                  inicio: curlMuneca(arriba: false), final: curlMuneca(arriba: true)),
        Ejercicio(id: "reverse-wrist-curl", nombre: "Curl de muñeca invertido", grupo: .brazos,
                  inicio: curlMunecaInvertido(arriba: false), final: curlMunecaInvertido(arriba: true)),
        Ejercicio(id: "dead-hang", nombre: "Colgarse de la barra", grupo: .brazos, foco: [.tronco, .brazos, .carga],
                  inicio: colgarse(), final: colgarse()),
        Ejercicio(id: "reverse-grip-pushdown", nombre: "Tríceps en polea con agarre supino", grupo: .brazos,
                  inicio: tricepsSupino(abajo: false), final: tricepsSupino(abajo: true)),
        Ejercicio(id: "db-overhead-extension", nombre: "Extensión de tríceps en copa", grupo: .brazos,
                  inicio: extensionCopa(arriba: false), final: extensionCopa(arriba: true)),
        Ejercicio(id: "cable-kickback-triceps", nombre: "Patada de tríceps en polea", grupo: .brazos,
                  inicio: patadaTricepsPolea(extendido: false), final: patadaTricepsPolea(extendido: true)),
        Ejercicio(id: "bench-dip", nombre: "Fondos en banco", grupo: .brazos, foco: [.tronco, .brazos, .muslos],
                  inicio: fondosBanco(abajo: false), final: fondosBanco(abajo: true)),
        Ejercicio(id: "machine-triceps-extension", nombre: "Extensión de tríceps en máquina", grupo: .brazos,
                  inicio: extensionTricepsMaquina(extendido: false), final: extensionTricepsMaquina(extendido: true)),
        Ejercicio(id: "machine-dip", nombre: "Fondos en máquina", grupo: .brazos,
                  inicio: fondosMaquina(abajo: false), final: fondosMaquina(abajo: true)),

        // Hombro
        Ejercicio(id: "machine-shoulder-press", nombre: "Press de hombro en máquina", grupo: .hombro,
                  inicio: pressHombroMaquina(arriba: false), final: pressHombroMaquina(arriba: true)),
        Ejercicio(id: "cable-lateral-raise", nombre: "Elevaciones laterales en polea", grupo: .hombro,
                  inicio: elevacionLateralPolea(arriba: false), final: elevacionLateralPolea(arriba: true)),
        Ejercicio(id: "machine-lateral-raise", nombre: "Elevaciones laterales en máquina", grupo: .hombro,
                  inicio: elevacionLateralMaquina(arriba: false), final: elevacionLateralMaquina(arriba: true)),
        Ejercicio(id: "reverse-pec-deck", nombre: "Pájaros en máquina", grupo: .hombro,
                  inicio: pajarosMaquina(abiertos: false), final: pajarosMaquina(abiertos: true)),
        Ejercicio(id: "cable-rear-delt-fly", nombre: "Pájaros en polea", grupo: .hombro,
                  inicio: pajarosPolea(abiertos: false), final: pajarosPolea(abiertos: true)),
        Ejercicio(id: "landmine-press", nombre: "Press landmine", grupo: .hombro,
                  inicio: pressLandmine(arriba: false), final: pressLandmine(arriba: true)),
        Ejercicio(id: "push-press", nombre: "Push press", grupo: .hombro, foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: pushPress(arriba: false), final: pushPress(arriba: true)),
        Ejercicio(id: "y-raise", nombre: "Elevación en Y", grupo: .hombro,
                  inicio: elevacionY(arriba: false), final: elevacionY(arriba: true)),
        Ejercicio(id: "pike-push-up", nombre: "Lagartijas en pica", grupo: .hombro, foco: [.tronco, .brazos, .piernas],
                  inicio: lagartijaPica(abajo: false), final: lagartijaPica(abajo: true)),
        Ejercicio(id: "band-pull-apart", nombre: "Apertura con banda", grupo: .hombro,
                  inicio: aperturaBanda(abiertos: false), final: aperturaBanda(abiertos: true)),
        Ejercicio(id: "cable-external-rotation", nombre: "Rotación externa en polea", grupo: .hombro,
                  inicio: rotacionExterna(afuera: false), final: rotacionExterna(afuera: true)),

        // Pecho
        Ejercicio(id: "decline-db-press", nombre: "Press declinado con mancuernas", grupo: .pecho,
                  inicio: pressMancuernas(angulo: -18, abajo: false), final: pressMancuernas(angulo: -18, abajo: true)),
        Ejercicio(id: "floor-press", nombre: "Press en el piso", grupo: .pecho,
                  inicio: pressPiso(abajo: false), final: pressPiso(abajo: true)),
        Ejercicio(id: "cable-chest-press", nombre: "Press de pecho en polea", grupo: .pecho,
                  inicio: pressPolea(extendido: false), final: pressPolea(extendido: true)),
        Ejercicio(id: "high-cable-crossover", nombre: "Cruce de poleas alto", grupo: .pecho,
                  inicio: crucePoleas(juntas: false), final: crucePoleas(juntas: true)),
        Ejercicio(id: "db-pullover", nombre: "Pullover con mancuerna", grupo: .pecho,
                  inicio: pulloverMancuerna(atras: false), final: pulloverMancuerna(atras: true)),
        Ejercicio(id: "chest-dip", nombre: "Fondos para pecho", grupo: .pecho,
                  inicio: fondosPecho(abajo: false), final: fondosPecho(abajo: true)),

        // Espalda
        Ejercicio(id: "single-arm-cable-row", nombre: "Remo a un brazo en polea", grupo: .espalda,
                  inicio: remoUnBrazoPolea(jalado: false), final: remoUnBrazoPolea(jalado: true)),
        Ejercicio(id: "meadows-row", nombre: "Remo Meadows", grupo: .espalda,
                  inicio: remoMeadows(arriba: false), final: remoMeadows(arriba: true)),
        Ejercicio(id: "machine-high-row", nombre: "Remo alto en máquina", grupo: .espalda,
                  inicio: remoAltoMaquina(jalado: false), final: remoAltoMaquina(jalado: true)),
        Ejercicio(id: "inverted-row", nombre: "Remo invertido", grupo: .espalda, foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: remoInvertido(arriba: false), final: remoInvertido(arriba: true)),
        Ejercicio(id: "back-extension", nombre: "Hiperextensiones", grupo: .espalda, foco: [.tronco, .brazos, .muslos],
                  inicio: hiperextension(arriba: false), final: hiperextension(arriba: true)),
        Ejercicio(id: "superman", nombre: "Superman", grupo: .espalda, foco: [.tronco, .brazos, .piernas],
                  inicio: superman(arriba: false), final: superman(arriba: true)),
    ]

    // MARK: - Ayudas

    /// Un banco plano atravesado (a lo largo de Z) con el cojín centrado en `x` a esa altura.
    static func bancoTransversal(x: Float, altura h: Float = 0.44) -> [Equipo] {
        [
            .caja(tam: [0.29, 0.06, 1.10], centro: [x, h - 0.03, 0], chaflan: 0.025),
            .caja(tam: [0.05, h - 0.08, 0.05], centro: [x, (h - 0.08) / 2, 0.42]),
            .caja(tam: [0.05, h - 0.08, 0.05], centro: [x, (h - 0.08) / 2, -0.42]),
            .caja(tam: [0.40, 0.03, 0.06], centro: [x, 0.015, 0.42]),
            .caja(tam: [0.40, 0.03, 0.06], centro: [x, 0.015, -0.42]),
        ]
    }

    /// El cojín del predicador bajo los brazos (sigue al brazo que baja a ~45°), con su poste y su base.
    static func cojinPredicador(hombro h: V3, brazo: V3) -> [Equipo] {
        let normal = simd_normalize(V3(0.70, 0.72, 0))
        let centro = V3(h.x, h.y, 0) + brazo * 0.16 * V3(1, 1, 0) - normal * 0.075
        return [
            .caja(tam: [0.07, 0.28, 0.46], centro: centro, giro: 44, chaflan: 0.03),
            .tubo(de: centro - normal * 0.05 + [0, -0.12, 0], a: [centro.x - 0.02, 0.05, 0], radio: 0.03),
            .caja(tam: [0.40, 0.04, 0.40], centro: [centro.x, 0.02, 0]),
        ]
    }

    // MARK: - Brazos

    /// Curl predicador con mancuerna: el brazo derecho sobre el cojín; el izquierdo descansa encima.
    static func curlPredicadorMancuerna(arriba: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.04, 0.56, 0)
        m.sentado(asiento: asiento, respaldo: -12, cuello: arriba ? -6 : -14, pies: [0.40, Proporciones.tobillo, 0.17])
        let h = m.punto(en: .hombroD)
        let brazo = simd_normalize(V3(0.72, -0.70, -0.08))
        let codo = h + brazo * Proporciones.brazo
        let antebrazo: V3 = arriba ? simd_normalize([-0.05, 1, -0.02]) : simd_normalize([0.80, -0.55, 0])
        m.brazo(.derecho, .objetivo(codo + antebrazo * (Proporciones.antebrazo + Proporciones.palma), polo: codo - h))
        let codoI = espejo(codo)
        m.brazo(.izquierdo, .objetivo(codoI + simd_normalize(V3(0.75, -0.30, 0.10)) * 0.32, polo: espejo(codo - h)), muneca: 20)
        var equipo: [Equipo] = Maquinas.asiento(asiento, respaldo: nil)
        equipo += cojinPredicador(hombro: h, brazo: brazo)
        equipo.append(.mancuerna(centro: m.palma(.derecho), eje: [0, 0, 1]))
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Curl en máquina: los brazos sobre el cojín y las manos en los mangos de una palanca que gira junto al codo.
    static func curlMaquina(arriba: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.04, 0.56, 0)
        m.sentado(asiento: asiento, respaldo: -12, cuello: arriba ? -6 : -14, pies: [0.40, Proporciones.tobillo, 0.17])
        let h = m.punto(en: .hombroD)
        let brazo = simd_normalize(V3(0.72, -0.70, -0.08))
        let codo = h + brazo * Proporciones.brazo
        let antebrazo: V3 = arriba ? simd_normalize([0.05, 1, -0.02]) : simd_normalize([0.85, -0.45, 0])
        m.brazos(.objetivo(codo + antebrazo * (Proporciones.antebrazo + Proporciones.palma), polo: codo - h))
        var equipo: [Equipo] = Maquinas.asiento(asiento, respaldo: nil)
        equipo += cojinPredicador(hombro: h, brazo: brazo)
        for lado in [Lado.derecho, .izquierdo] {
            let s = lado.signo
            let mano = m.palma(lado)
            let eje = V3(codo.x + 0.02, codo.y - 0.02, s * (codo.z + 0.13))
            equipo += [
                .volante(centro: eje, radio: 0.06, grosor: 0.05),
                .tubo(de: eje, a: V3(mano.x, mano.y, eje.z), radio: 0.022),
                .tubo(de: V3(mano.x, mano.y, eje.z), a: mano - [0, 0, s * 0.05], radio: 0.017),
            ]
        }
        equipo.append(.tubo(de: [codo.x + 0.02, codo.y - 0.02, codo.z + 0.13], a: [codo.x + 0.02, codo.y - 0.02, -codo.z - 0.13],
                            radio: 0.02))
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Curl bayesiano: de espaldas a la polea baja, un paso al frente; el brazo derecho se queda atrás del cuerpo y dobla el
    /// codo sin adelantarlo. Más de perfil y con el brazo bien atrás (revisión de los 212: de 3/4 se leía como un curl de
    /// frente a la polea). Arriba la mano llega a la altura del hombro (revisión ficha por ficha: se quedaba en el abdomen y
    /// se leía como medio curl).
    static func curlBayesiano(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.02, 0.92, 0], inclinacion: 10, cuello: -6)
        m.pierna(.izquierdo, .objetivo([0.26, Proporciones.tobillo, -0.13], polo: [1, 0, -0.1]), pie: .plano(abierto: 6))
        m.pierna(.derecho, .objetivo([-0.32, Proporciones.tobillo + 0.03, 0.13], polo: [1, 0, 0.1]), pie: .angulo(22))
        m.brazo(.derecho, arriba ? .angulos(flexion: -34, abduccion: 6, rotacion: 0, doblez: 150)
                                : .angulos(flexion: -46, abduccion: 6, rotacion: 0, doblez: 6))
        m.brazo(.izquierdo, .angulos(flexion: 4, abduccion: 8, rotacion: 0, doblez: 12))
        let p = m.palma(.derecho)
        let rueda = V3(-0.82, 0.30, 0.22)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: p + simd_normalize(rueda - p) * 0.09,
                                                       agarre: .estribo(eje: [0, 0, 1]), manos: [p]), giro: 28)
    }

    /// Curl concentrado: sentado en el banco, inclinado al frente; el codo derecho contra la cara interna del muslo.
    static func curlConcentrado(arriba: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.10, 0.44, 0)
        m.sentado(asiento: asiento, respaldo: -34, lumbar: 6, cuello: -14, pies: [asiento.x + 0.48, Proporciones.tobillo, 0.30],
                  polo: [1, 0.3, 0.5])
        let rodD = m.punto(en: .rodillaD)
        let codo = rodD + [-0.12, 0.10, -0.07]
        let mano: V3 = arriba ? codo + simd_normalize(V3(-0.15, 0.95, -0.25)) * 0.32 : codo + [0.04, -0.32, -0.02]
        m.brazo(.derecho, .objetivo(mano, polo: codo - m.punto(en: .hombroD) + [0, 0, 0.05]))
        let rodI = m.punto(en: .rodillaI)
        m.brazo(.izquierdo, .objetivo(rodI + [0.02, 0.07, -0.02], polo: [-0.5, -0.2, -1]), muneca: 20)
        return Fase(maniqui: m, equipo: bancoTransversal(x: asiento.x) + [.mancuerna(centro: m.palma(.derecho), eje: [0, 0, 1])])
    }

    /// Curl araña: el pecho apoyado en el banco inclinado, los brazos cuelgan derecho y suben sin mover el codo.
    static func curlArana(arriba: Bool) -> Fase {
        var m = Maniqui()
        let incl: Float = 52
        let equipo = pechoEnBanco(&m, inclinacion: incl)
        let h = m.punto(en: .hombroD)
        let codo = h + [0.03, -Proporciones.brazo, 0.03]
        let mano: V3 = arriba ? codo + simd_normalize(V3(0.75, 0.65, 0)) * 0.32 : codo + [0.0, -0.32, 0]
        m.brazos(.objetivo(mano, polo: [-1, -0.2, 0.2]))
        return Fase(maniqui: m, equipo: equipo + m.mancuernas(eje: [0, 0, 1]))
    }

    /// De pie detrás de un banco inclinado con el pecho en el respaldo (el remo con pecho apoyado, el curl araña, la
    /// elevación en Y). Devuelve el banco.
    static func pechoEnBanco(_ m: inout Maniqui, inclinacion incl: Float) -> [Equipo] {
        m.tronco(cadera: [-0.30, 0.86, 0], inclinacion: incl, cuello: -16)
        m.piernas(.objetivo([-0.62, Proporciones.tobillo, 0.14], polo: [1, 0, 0.2]), pie: .plano(abierto: 10))
        let a = rad(incl)
        let arribaT = V3(sin(a), cos(a), 0), frente = V3(cos(a), -sin(a), 0)
        let cad = m.punto(en: .cadera)
        let centro = cad + arribaT * 0.30 + frente * 0.15
        let pie = centro - arribaT * 0.38
        return [
            .caja(tam: [0.06, 0.80, 0.30], centro: centro, giro: -incl, chaflan: 0.025),
            .tubo(de: pie + frente * 0.03, a: [pie.x + 0.10, 0.06, 0], radio: 0.025),
            .tubo(de: centro + frente * 0.03, a: [centro.x + 0.30, 0.06, 0], radio: 0.025),
            .caja(tam: [0.80, 0.04, 0.40], centro: [centro.x + 0.10, 0.02, 0]),
        ]
    }

    /// Curl Zottman: sube con las palmas arriba y, ya arriba, gira las palmas hacia abajo para bajar despacio.
    static func curlZottman(bajando: Bool) -> Fase {
        var m = Maniqui()
        m.dePie()
        if bajando {
            m.brazos(.angulos(flexion: 8, abduccion: 8, rotacion: 0, doblez: 78), muneca: -14)
            m.girarPalma(.derecho, 170); m.girarPalma(.izquierdo, 170)
        } else {
            m.brazos(.angulos(flexion: 14, abduccion: 8, rotacion: 0, doblez: 128))
        }
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [0, 0, 1]))
    }

    /// Curl invertido: la barra con las palmas hacia abajo; sube hasta que el antebrazo pasa la horizontal.
    static func curlInvertido(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: arriba ? -2 : 0)
        if arriba {
            m.brazos(.angulos(flexion: 12, abduccion: 4, rotacion: 0, doblez: 100), muneca: -34)
        } else {
            m.brazos(.angulos(flexion: 6, abduccion: 4, rotacion: 0, doblez: 12), muneca: -26)
        }
        m.girarPalma(.derecho, 170); m.girarPalma(.izquierdo, 170)
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        // Barra corta con discos chicos y la muñeca extendida: se distingue del curl con barra a 48 px.
        return Fase(maniqui: m, equipo: [.barra(centro: c, largo: 1.0, radioDisco: 0.09)])
    }

    /// Curl de muñeca: sentado en la punta del banco, los antebrazos sobre los muslos con las palmas arriba; solo la
    /// muñeca sube la barra.
    static func curlMuneca(arriba: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.10, 0.44, 0)
        m.sentado(asiento: asiento, respaldo: -30, lumbar: 4, cuello: -18, pies: [asiento.x + 0.46, Proporciones.tobillo, 0.16])
        let rod = m.punto(en: .rodillaD)
        let codo = m.punto(en: .musloD) + (rod - m.punto(en: .musloD)) * 0.35 + [0, 0.07, -0.02]
        let muneca = V3(rod.x + 0.10, rod.y + 0.05, rod.z - 0.03)
        let dir = simd_normalize(muneca - codo)
        m.brazos(.objetivo(codo + dir * (Proporciones.antebrazo + Proporciones.palma), polo: [0, -1, 0.3]),
                 muneca: arriba ? 65 : -65)
        m.girarPalma(.derecho, -90); m.girarPalma(.izquierdo, -90)
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: bancoTransversal(x: asiento.x) + [.barra(centro: c, largo: 1.0, radioDisco: 0.10)])
    }

    /// Curl de muñeca invertido: de rodillas junto al banco, los antebrazos encima con las palmas abajo; la muñeca sube
    /// la barra hacia atrás.
    static func curlMunecaInvertido(arriba: Bool) -> Fase {
        var m = Maniqui()
        let banco: Float = 0.38
        m.deRodillas(x: -0.14, inclinacion: 60, cuello: -22)
        let h = m.punto(en: .hombroD)
        // Los codos en el banco bajo los hombros y las muñecas por fuera del canto.
        let codo = V3(h.x, 0.44 + 0.04, h.z + 0.01)
        let muneca = V3(banco + 0.17, 0.44 + 0.035, h.z - 0.02)
        let dir = simd_normalize(muneca - codo)
        m.brazos(.objetivo(codo + dir * (Proporciones.antebrazo + Proporciones.palma), polo: [-0.3, -1, 0.1]),
                 muneca: arriba ? 65 : -65)
        m.girarPalma(.derecho, 90); m.girarPalma(.izquierdo, 90)
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: bancoTransversal(x: banco) + [.barra(centro: c, largo: 1.0, radioDisco: 0.10)])
    }

    /// Colgarse de la barra: colgado con los brazos rectos (por tiempo: las dos fases son iguales).
    static func colgarse() -> Fase {
        var m = Maniqui()
        let h = alturaBarraDominadas
        m.colgado(barra: h, manos: 0.38, piernas: 6, doblez: 10)
        return Fase(maniqui: m, equipo: [.barraDominadas(altura: h)], piso: false)
    }

    /// Tríceps en polea con agarre supino: la barra corta con las palmas hacia arriba y los codos pegados.
    static func tricepsSupino(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: 8, cuello: -6, pies: 0.15, rodillas: 0.03)
        let codo = m.punto(en: .hombroD) + [0.02, -Proporciones.brazo, -0.01]
        let mano: V3 = abajo ? codo + [0.14, -0.30, -0.06] : codo + [0.29, 0.12, -0.06]
        m.brazos(.objetivo(mano, polo: [-1, 0.1, 0.15]), muneca: abajo ? 10 : 20)
        m.girarPalma(.derecho, -170); m.girarPalma(.izquierdo, -170)
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let centro = (manos[0] + manos[1]) / 2
        let rueda = V3(0.80, 2.05, -0.05)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: centro, agarre: .barra(largo: 0.36), manos: manos, haciaX: -1))
    }

    /// Extensión de tríceps en copa: de pie, una mancuerna sujeta con las dos manos baja detrás de la cabeza.
    static func extensionCopa(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 0, lumbar: -2, cuello: arriba ? 2 : -4, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let mano: V3
        let polo: V3
        if arriba {
            mano = [h.x - 0.02, h.y + 0.565, 0.05]
            polo = [0.2, -0.2, 1]
        } else {
            mano = m.punto(en: .cabeza, [-0.15, -0.02, 0.05])
            polo = [0.5, 1, 0.5]
        }
        m.brazos(.objetivo(mano, polo: polo))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [.mancuerna(centro: c - [0, 0.10, 0], eje: [0, 1, 0])])
    }

    /// Patada de tríceps en polea: inclinado al frente de la polea baja, el brazo pegado al tronco y el antebrazo que
    /// se estira atrás; la otra mano en el muslo.
    static func patadaTricepsPolea(extendido: Bool) -> Fase {
        var m = Maniqui()
        m.bisagra(inclinacion: 58, rodillas: 0.3, pies: 0.15, cuello: -20, cadera: [-0.22, 0.86, 0])
        let h = m.punto(en: .hombroD)
        let atras = m.direccion(en: .torax, [0, -1, 0])
        let codo = h + atras * Proporciones.brazo + [0, 0.03, 0.03]
        let antebrazo: V3 = extendido ? atras : [0.08, -1, 0]
        m.brazo(.derecho, .objetivo(codo + simd_normalize(antebrazo) * (Proporciones.antebrazo + Proporciones.palma),
                                    polo: [-0.3, 1, 0.1]))
        let rodI = m.punto(en: .rodillaI)
        m.brazo(.izquierdo, .objetivo(rodI + [-0.06, 0.12, -0.02], polo: [-0.5, 0, -1]), muneca: 20)
        let p = m.palma(.derecho)
        let rueda = V3(0.82, 0.18, 0.20)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: p + simd_normalize(rueda - p) * 0.09,
                                                       agarre: .estribo(eje: [0, 0, 1]), manos: [p], haciaX: -1))
    }

    /// Fondos en banco: las manos en el canto del banco detrás de la cadera y los talones al frente. Arranca con los
    /// brazos extendidos y la cadera ya fuera del banco, al frente (revisión de los 212: sentada se leía como «sentado»);
    /// la cadera baja derecho doblando los codos hacia atrás.
    static func fondosBanco(abajo: Bool) -> Fase {
        var m = Maniqui()
        let banco: Float = -0.40
        let manos = V3(banco + 0.10, 0.44 + 0.035, 0.20)
        let cadera: V3 = abajo ? [banco + 0.38, 0.28, 0] : [banco + 0.38, 0.54, 0]
        m.tronco(cadera: cadera, inclinacion: abajo ? -2 : -4, cuello: abajo ? -6 : -2)
        // Las piernas casi estiradas, los talones lejos: así no se lee como sentado en una silla.
        m.piernas(.objetivo([0.66, Proporciones.tobillo, 0.14], polo: [0.4, 1, 0.1]), pie: .angulo(-20))
        m.brazos(.objetivo(manos, polo: [-1, 0.2, 0.2]), muneca: 60)
        return Fase(maniqui: m, equipo: bancoTransversal(x: banco))
    }

    /// Extensión de tríceps en máquina: sentado con la espalda en el respaldo, los brazos al frente sobre el cojín; los
    /// mangos van de junto a la cara al frente y abajo.
    static func extensionTricepsMaquina(extendido: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.48, 0)
        m.sentado(asiento: asiento, respaldo: 8, cuello: -4, pies: [0.46, Proporciones.tobillo, 0.17])
        let h = m.punto(en: .hombroD)
        let brazo = simd_normalize(V3(0.88, -0.42, -0.10))
        let codo = h + brazo * Proporciones.brazo
        let antebrazo: V3 = extendido ? simd_normalize([0.85, -0.45, -0.05]) : simd_normalize([-0.30, 0.95, -0.05])
        m.brazos(.objetivo(codo + antebrazo * (Proporciones.antebrazo + Proporciones.palma), polo: codo - h))
        var equipo = Maquinas.asiento(asiento, respaldo: 8, alto: 0.70)
        // El cojín bajo los brazos, inclinado como ellos, y su poste.
        let normal = simd_normalize(V3(0.42, 0.88, 0))
        let centro = V3(h.x, h.y, 0) + brazo * 0.17 * V3(1, 1, 0) - normal * 0.07
        equipo += [
            .caja(tam: [0.30, 0.06, 0.48], centro: centro, giro: -26, chaflan: 0.025),
            .tubo(de: centro - normal * 0.04, a: [centro.x + 0.05, 0.05, 0], radio: 0.03),
            .caja(tam: [0.40, 0.04, 0.40], centro: [centro.x + 0.05, 0.02, 0]),
        ]
        for lado in [Lado.derecho, .izquierdo] {
            let s = lado.signo
            let mano = m.palma(lado)
            let eje = V3(codo.x, codo.y, s * (codo.z + 0.13))
            equipo += [
                .volante(centro: eje, radio: 0.06, grosor: 0.05),
                .tubo(de: eje, a: V3(mano.x, mano.y, eje.z), radio: 0.022),
                .tubo(de: V3(mano.x, mano.y, eje.z), a: mano - [0, 0, s * 0.05], radio: 0.017),
            ]
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Fondos en máquina: sentado, los mangos a los lados del tronco; los brazos empujan hasta quedar rectos junto a la
    /// cadera.
    static func fondosMaquina(abajo: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.48, 0)
        m.sentado(asiento: asiento, respaldo: 6, cuello: -2, pies: [0.46, Proporciones.tobillo, 0.17])
        let h = m.punto(en: .hombroD)
        let mano: V3 = abajo ? [h.x + 0.06, h.y - 0.55, 0.30] : [h.x - 0.02, h.y - 0.22, 0.30]
        m.brazos(.objetivo(mano, polo: [-1, 0.3, 0.3]))
        var equipo = Maquinas.asiento(asiento, respaldo: 6, alto: 0.80)
        for lado in [Lado.derecho, .izquierdo] {
            let s = lado.signo
            let p = m.palma(lado)
            let pivote = V3(-0.30, 1.05, s * 0.36)
            equipo += [
                .tubo(de: pivote, a: V3(p.x, p.y, s * 0.36), radio: 0.024),
                .tubo(de: V3(p.x - 0.07, p.y, s * 0.36), a: V3(p.x + 0.08, p.y, p.z), radio: 0.018),
                .tubo(de: [-0.30, 0.04, s * 0.36], a: pivote, radio: 0.03),
                .volante(centro: pivote + [0, 0, s * 0.02], radio: 0.06, grosor: 0.04),
            ]
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    // MARK: - Hombro

    /// Press de hombro en máquina: sentado con la espalda en el respaldo; los mangos salen de palancas que giran detrás
    /// de los hombros.
    static func pressHombroMaquina(arriba: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.46, 0)
        m.sentado(asiento: asiento, respaldo: 10, cuello: 2, pies: [0.48, Proporciones.tobillo, 0.18])
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x + 0.05, h.y + 0.57, 0.17] : [h.x + 0.07, h.y + 0.10, 0.36]
        m.brazos(.objetivo(mano, polo: arriba ? [0, -0.2, 1] : [-0.1, -1, 0.5]))
        var equipo = Maquinas.asiento(asiento, respaldo: 10, alto: 0.80)
        equipo += Maquinas.columna(x: -0.52, alto: 1.95)
        equipo.append(.caja(tam: [0.10, 0.10, 0.96], centro: [-0.42, 1.30, 0]))
        for lado in [Lado.derecho, .izquierdo] {
            let s = lado.signo
            let p = m.palma(lado)
            let pivote = V3(-0.42, 1.30, s * 0.44)
            let fin = V3(p.x - 0.07, p.y, s * 0.44)
            equipo += [
                .tubo(de: pivote, a: fin, radio: 0.024),
                .tubo(de: fin, a: p + [0.07, 0, 0], radio: 0.018),
                .volante(centro: pivote + [0, 0, s * 0.03], radio: 0.06, grosor: 0.04),
            ]
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Elevación lateral en polea baja: la polea a la izquierda, el cable cruza por delante y el brazo derecho sube de
    /// lado; la mano izquierda se sostiene de la torre.
    static func elevacionLateralPolea(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.02, inclinacion: 4, cuello: -2, pies: 0.16)
        let h = m.punto(en: .hombroD)
        if arriba {
            m.brazo(.derecho, .angulos(flexion: 14, abduccion: 84, rotacion: 0, doblez: 14))
        } else {
            m.brazo(.derecho, .objetivo([h.x + 0.14, h.y - 0.55, 0.03], polo: [-0.3, 0, 1]))
        }
        let rueda = V3(0.10, 0.18, -0.64)
        m.brazo(.izquierdo, .objetivo([0.04, 1.05, -0.55], polo: [-0.5, -1, -0.3]))
        let p = m.palma(.derecho)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1),
                                         .cable(desde: rueda, hasta: p + simd_normalize(rueda - p) * 0.09),
                                         .agarre(.estribo(eje: [1, 0, 0]), manos: [p])])
    }

    /// Elevación lateral en máquina: sentado, los codos doblados contra los cojines de las palancas, que giran frente a
    /// los hombros.
    static func elevacionLateralMaquina(arriba: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.48, 0)
        m.sentado(asiento: asiento, respaldo: 2, cuello: 0, pies: [0.46, Proporciones.tobillo, 0.17])
        m.brazos(.angulos(flexion: 8, abduccion: arriba ? 82 : 14, rotacion: 0, doblez: 88))
        let h = m.punto(en: .hombroD)
        var equipo = Maquinas.asiento(asiento, respaldo: 2, alto: 0.70)
        let frente = h.x + 0.30
        equipo += [
            .tubo(de: [frente, 0.04, 0], a: [frente, h.y + 0.02, 0], radio: 0.035),
            .caja(tam: [0.40, 0.04, 0.40], centro: [frente, 0.02, 0]),
            .tubo(de: [frente, h.y + 0.02, -0.24], a: [frente, h.y + 0.02, 0.24], radio: 0.03),
        ]
        for lado in [Lado.derecho, .izquierdo] {
            let s = lado.signo
            let codo = m.punto(en: lado == .derecho ? .codoD : .codoI)
            let hombro = m.punto(en: lado == .derecho ? .hombroD : .hombroI)
            // El cojín por fuera del brazo, junto al codo.
            let d = simd_normalize(codo - hombro)
            let afuera = simd_normalize(V3(0, -d.z * s, d.y * s) * s)
            let cojin = codo + afuera * 0.065 + [0.02, 0, 0]
            let pivote = V3(frente, h.y + 0.02, s * 0.24)
            equipo += [
                .tubo(de: cojin - [0.08, 0, 0], a: cojin + [0.08, 0, 0], radio: 0.045),
                .tubo(de: pivote, a: V3(frente, cojin.y, cojin.z), radio: 0.022),
                .tubo(de: V3(frente, cojin.y, cojin.z), a: cojin + [0.08, 0, 0], radio: 0.022),
            ]
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Pájaros en máquina: sentado de frente a la máquina con el pecho en el cojín; los brazos casi rectos abren de
    /// adelante hacia los lados.
    static func pajarosMaquina(abiertos: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.46, 0)
        m.sentado(asiento: asiento, respaldo: -6, cuello: -2)
        let h = m.punto(en: .hombroD)
        let mano: V3 = abiertos ? [h.x + 0.04, h.y - 0.04, 0.64] : [h.x + 0.47, h.y - 0.04, 0.10]
        m.brazos(.objetivo(mano, polo: abiertos ? [-1, 0.2, 0.3] : [-0.3, -1, 0.5]))
        var equipo: [Equipo] = Maquinas.asiento(asiento, respaldo: nil)
        let pecho = V3(h.x + 0.19, h.y - 0.22, 0)
        equipo += [
            .caja(tam: [0.07, 0.40, 0.34], centro: pecho, giro: -6, chaflan: 0.025),
            .tubo(de: pecho + [0.05, -0.15, 0], a: [pecho.x + 0.05, 0.05, 0], radio: 0.03),
            .caja(tam: [0.50, 0.04, 0.45], centro: [pecho.x, 0.02, 0]),
        ]
        equipo += Maquinas.columna(x: h.x + 0.62, alto: 1.95)
        let eje = V3(h.x + 0.30, h.y + 0.42, 0.14)
        equipo.append(.caja(tam: [0.40, 0.07, 0.44], centro: [eje.x + 0.14, eje.y + 0.02, 0]))
        for lado in [Lado.derecho, .izquierdo] {
            let p = m.palma(lado)
            let pivote = V3(eje.x, eje.y, lado.signo * eje.z)
            let codo = V3(p.x, eje.y, p.z)
            equipo += [
                .tubo(de: pivote, a: codo, radio: 0.022),
                .tubo(de: codo, a: p + [0, 0.08, 0], radio: 0.022),
                .tubo(de: p - [0, 0.08, 0], a: p + [0, 0.08, 0], radio: 0.018),
                .tubo(de: pivote - [0, 0.05, 0], a: pivote + [0, 0.05, 0], radio: 0.035),
            ]
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Pájaros en polea: de pie entre dos poleas a la altura de los hombros, los cables cruzados; los brazos abren hacia
    /// los lados.
    static func pajarosPolea(abiertos: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: 2, cuello: -2, pies: 0.16, rodillas: 0.02)
        let h = m.punto(en: .hombroD)
        let manoD: V3 = abiertos ? [h.x + 0.05, h.y + 0.01, 0.64] : [h.x + 0.47, h.y - 0.02, -0.06]
        m.brazo(.derecho, .objetivo(manoD, polo: [-1, -0.1, 0.3]))
        m.brazo(.izquierdo, .objetivo(espejo(manoD) + (abiertos ? .zero : V3(0.03, 0.04, 0)), polo: [-1, -0.1, -0.3]))
        let ruedaI = V3(1.05, h.y, -0.55), ruedaD = espejo(ruedaI)
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        return Fase(maniqui: m, equipo: [
            .torre(polea: ruedaI, haciaX: -1), .torre(polea: ruedaD, haciaX: -1),
            .cable(desde: ruedaI, hasta: d), .cable(desde: ruedaD, hasta: i),
            .agarre(.estribo(eje: [0, 1, 0]), manos: [d, i]),
        ])
    }

    /// Press landmine: de pie con un pie adelante; la punta de la barra (anclada en el piso al frente) sube del pecho
    /// hacia arriba y al frente.
    static func pressLandmine(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.06, 0.92, 0], inclinacion: arriba ? 12 : 5, cuello: -4)
        m.pierna(.izquierdo, .objetivo([0.24, Proporciones.tobillo, -0.13], polo: [1, 0, -0.1]), pie: .plano(abierto: 6))
        m.pierna(.derecho, .objetivo([-0.34, Proporciones.tobillo + 0.03, 0.13], polo: [1, 0, 0.1]), pie: .angulo(24))
        let h = m.punto(en: .hombroD)
        let punta: V3 = arriba ? [h.x + 0.46, h.y + 0.30, 0] : [h.x + 0.17, h.y - 0.08, 0]
        m.brazo(.derecho, .objetivo(punta + [0, 0, 0.05], polo: arriba ? [-0.2, -1, 0.5] : [0.2, -1, 0.4]))
        m.brazo(.izquierdo, .objetivo(punta + [0.02, 0, -0.05], polo: arriba ? [-0.2, -1, -0.5] : [0.2, -1, -0.4]))
        return Fase(maniqui: m, equipo: landmine(punta: punta, ancla: [1.85, 0.06, 0]))
    }

    /// La barra en landmine: anclada en el piso, la funda con un disco cerca de la punta que se sujeta.
    static func landmine(punta: V3, ancla: V3, radioDisco: Float = 0.17) -> [Equipo] {
        let dir = simd_normalize(ancla - punta)
        return [
            .caja(tam: [0.20, 0.08, 0.20], centro: [ancla.x, 0.04, ancla.z]),
            .tubo(de: ancla, a: punta + dir * 0.30, radio: 0.016),
            .tubo(de: punta - dir * 0.07, a: punta + dir * 0.34, radio: 0.026),
            .disco(centro: punta + dir * 0.22, eje: dir, radio: radioDisco),
        ]
    }

    /// Push press: abajo la barra en las clavículas con las rodillas un poco dobladas (el impulso); arriba los brazos
    /// rectos y las piernas estiradas.
    static func pushPress(arriba: Bool) -> Fase {
        var m = Maniqui()
        let barra: V3
        let polo: V3
        if arriba {
            m.dePie(inclinacion: 0, lumbar: -2, cuello: 4)
            let h = m.punto(en: .hombroD)
            barra = [h.x - 0.01, h.y + 0.59, 0]
            polo = [0.25, 0, 1]
        } else {
            m.dePie(x: -0.04, inclinacion: -2, lumbar: -2, cuello: -4, rodillas: 0.11)
            barra = m.punto(en: .torax, [0.16, 0.262, 0])
            polo = [1, -1.1, 0.4]
        }
        m.brazos(.objetivo(barra + [0, 0, 0.265], polo: polo))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    /// Elevación en Y: el pecho en el banco inclinado; los brazos casi rectos suben de colgar a formar una Y con el
    /// tronco.
    static func elevacionY(arriba: Bool) -> Fase {
        var m = Maniqui()
        let equipo = pechoEnBanco(&m, inclinacion: 52)
        if arriba {
            m.brazos(.angulos(flexion: 158, abduccion: 34, rotacion: 0, doblez: 6))
        } else {
            let h = m.punto(en: .hombroD)
            m.brazos(.objetivo([h.x + 0.04, h.y - 0.58, 0.22], polo: [-0.4, 0.2, 1]))
        }
        return Fase(maniqui: m, equipo: equipo + m.mancuernas(eje: m.pulgar(.derecho)))
    }

    /// Lagartijas en pica: la cadera arriba (una V al revés) y la cabeza baja hacia el piso frente a las manos.
    static func lagartijaPica(abajo: Bool) -> Fase {
        var m = Maniqui()
        let cadera: V3 = abajo ? [-0.03, 0.86, 0] : [-0.10, 0.90, 0]
        m.tronco(cadera: cadera, inclinacion: abajo ? 150 : 128, cuello: abajo ? 4 : -6)
        m.piernas(.objetivo([-0.50, Proporciones.tobillo + 0.03, 0.12], polo: [1, 0, 0]), pie: .angulo(34))
        m.brazos(.objetivo([0.32, 0.035, 0.24], polo: abajo ? [-0.6, 0.4, 1] : [-1, 0, 0.4]), muneca: Maniqui.munecaEnElPiso)
        return Fase(maniqui: m, equipo: [], giro: 20)
    }

    /// Apertura con banda: los brazos rectos al frente sostienen la banda y abren hasta estirarla frente al pecho.
    static func aperturaBanda(abiertos: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.015, cuello: 0, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let mano: V3 = abiertos ? [h.x + 0.17, h.y - 0.02, 0.64] : [h.x + 0.56, h.y - 0.03, 0.14]
        m.brazos(.objetivo(mano, polo: [-0.3, -1, 0.3]))
        let d = m.palma(.derecho), i = m.palma(.izquierdo)
        return Fase(maniqui: m, equipo: [.banda(puntos: [d + [0, 0.02, 0], i + [0, 0.02, 0]], radio: 0.013)])
    }

    /// Rotación externa en polea: de lado a la polea (a la izquierda), el codo derecho pegado al costado a 90°; el
    /// antebrazo gira de frente al ombligo hacia afuera.
    static func rotacionExterna(afuera: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.015, cuello: 0, pies: 0.16)
        let h = m.punto(en: .hombroD)
        let codo = h + [0.03, -Proporciones.brazo, 0.03]
        let dir: V3 = afuera ? simd_normalize([0.25, 0, 0.97]) : simd_normalize([0.55, 0, -0.84])
        m.brazo(.derecho, .objetivo(codo + dir * 0.315, polo: [-0.3, -1, 0.15]))
        m.brazo(.izquierdo, .angulos(flexion: 2, abduccion: 8, rotacion: 0, doblez: 10))
        let p = m.palma(.derecho)
        let rueda = V3(0.30, p.y, -0.85)
        return Fase(maniqui: m, equipo: [.torre(polea: rueda, haciaX: 1),
                                         .cable(desde: rueda, hasta: p + simd_normalize(rueda - p) * 0.08),
                                         .agarre(.estribo(eje: [0, 1, 0]), manos: [p])], giro: -35)
    }

    // MARK: - Pecho

    /// Press en el piso: acostado con las rodillas dobladas; abajo los brazos tocan el piso con los codos a 45°.
    static func pressPiso(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.acostado(sobre: 0, x: 0.30, pies: [0.76, Proporciones.tobillo, 0.18])
        let h = m.punto(en: .hombroD)
        let barra: V3 = abajo ? [h.x + 0.08, 0.40, 0] : [h.x + 0.04, h.y + 0.555, 0]
        m.brazos(.objetivo(barra + [0, 0, 0.40], polo: abajo ? [0.4, -1, 1] : [0.25, -0.45, 1]))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)], giro: 180)
    }

    /// Press de pecho en polea: de pie con un pie adelante entre dos poleas a la altura del pecho; las manos empujan al
    /// frente.
    static func pressPolea(extendido: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.06, 0.92, 0], inclinacion: 10, cuello: -6)
        m.pierna(.derecho, .objetivo([0.24, Proporciones.tobillo, 0.13], polo: [1, 0, 0.1]), pie: .plano(abierto: 6))
        m.pierna(.izquierdo, .objetivo([-0.36, Proporciones.tobillo + 0.03, -0.13], polo: [1, 0, -0.1]), pie: .angulo(24))
        let h = m.punto(en: .hombroD)
        let mano: V3 = extendido ? [h.x + 0.55, h.y - 0.05, 0.10] : m.punto(en: .torax, [0.10, 0.20, 0.30])
        m.brazos(.objetivo(mano, polo: extendido ? [-0.2, -1, 0.5] : m.direccion(en: .torax, [-0.9, -0.35, 0.8])))
        let rueda = V3(-0.58, 1.30, 0.62)
        var equipo: [Equipo] = []
        for (p, r) in [(m.palma(.derecho), rueda), (m.palma(.izquierdo), espejo(rueda))] {
            equipo += Maquinas.polea(r, enganche: p + simd_normalize(r - p) * 0.09, agarre: .estribo(eje: [0, 1, 0]), manos: [p])
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Cruce de poleas alto: un pie adelante y el tronco inclinado; las manos bajan desde arriba y se cruzan frente a la
    /// cadera (las aperturas en polea cierran a la altura del pecho, con los pies juntos).
    static func crucePoleas(juntas: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.06, 0.92, 0], inclinacion: 28, cuello: -16)
        m.pierna(.derecho, .objetivo([0.30, Proporciones.tobillo, 0.13], polo: [1, 0, 0.1]), pie: .plano(abierto: 6))
        m.pierna(.izquierdo, .objetivo([-0.44, Proporciones.tobillo + 0.03, -0.13], polo: [1, 0, -0.1]), pie: .angulo(24))
        let h = m.punto(en: .hombroD)
        let mano: V3 = juntas ? [h.x + 0.34, h.y - 0.50, -0.06] : [h.x + 0.0, h.y + 0.30, 0.64]
        m.brazo(.derecho, .objetivo(mano, polo: [-0.4, -0.4, 0.6]))
        m.brazo(.izquierdo, .objetivo(espejo(mano) + (juntas ? V3(0.04, 0.05, 0) : .zero), polo: [-0.4, -0.4, -0.6]))
        let rueda = V3(-0.30, 2.25, 1.15)
        var equipo: [Equipo] = []
        for (p, r) in [(m.palma(.derecho), rueda), (m.palma(.izquierdo), espejo(rueda))] {
            let eje = simd_normalize(m.direccion(en: .munecaD, [0, 0, 1]))
            equipo += Maquinas.polea(r, enganche: p + simd_normalize(r - p) * 0.09, agarre: .estribo(eje: eje), manos: [p])
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Pullover con mancuerna: acostado en el banco, las dos manos sostienen una mancuerna sobre el pecho y la llevan
    /// atrás de la cabeza con los codos apenas doblados.
    static func pulloverMancuerna(atras: Bool) -> Fase {
        var m = Maniqui()
        m.acostado(sobre: 0.44, x: 0.30, pies: [0.86, Proporciones.tobillo, 0.25])
        let h = m.punto(en: .hombroD)
        let manos: V3 = atras ? [h.x - 0.50, h.y + 0.16, 0.05] : [h.x + 0.02, h.y + 0.57, 0.05]
        m.brazos(.objetivo(manos, polo: atras ? [0, 1, 0.4] : [0.4, 0.2, 0.5]))
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        let dir = simd_normalize(c - V3(h.x, h.y, 0))
        return Fase(maniqui: m, equipo: [.banco(desde: -0.74, hasta: 0.46), .mancuerna(centro: c + dir * 0.10, eje: dir)],
                    giro: 180)
    }

    /// Fondos para pecho: en las paralelas con el tronco inclinado al frente y las rodillas dobladas atrás; los codos
    /// se abren un poco.
    static func fondosPecho(abajo: Bool) -> Fase {
        var m = Maniqui()
        let alto: Float = 1.22
        if abajo {
            m.tronco(cadera: [-0.25, 1.00, 0], inclinacion: 40, cuello: -18)
            m.brazos(.objetivo([0.02, alto + 0.035, 0.27], polo: [-1, 0.6, 0.6]))
        } else {
            m.tronco(cadera: [-0.12, 1.30, 0], inclinacion: 22, cuello: -10)
            m.brazos(.objetivo([0.02, alto + 0.035, 0.27], polo: [-1, 0, 0.5]))
        }
        m.piernas(.angulos(flexion: -6, abduccion: 2, doblez: 86), pie: .angulo(30))
        return Fase(maniqui: m, equipo: [.paralelas(altura: alto, x: 0.0)])
    }

    // MARK: - Espalda

    /// Remo a un brazo en polea: de pie con el pie izquierdo adelante, el tronco un poco inclinado; el codo derecho va
    /// atrás pegado al cuerpo.
    static func remoUnBrazoPolea(jalado: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.08, 0.90, 0], inclinacion: 22, cuello: -8)
        m.pierna(.izquierdo, .objetivo([0.24, Proporciones.tobillo, -0.14], polo: [1, 0, -0.1]), pie: .plano(abierto: 6))
        m.pierna(.derecho, .objetivo([-0.36, Proporciones.tobillo + 0.03, 0.14], polo: [1, 0, 0.1]), pie: .angulo(24))
        let h = m.punto(en: .hombroD)
        let mano: V3 = jalado ? m.punto(en: .torax, [0.08, 0.02, 0.25]) : [h.x + 0.55, h.y - 0.12, h.z - 0.07]
        m.brazo(.derecho, .objetivo(mano, polo: jalado ? [-1, 0.3, 0.3] : [-0.3, -1, 0.3]))
        m.brazo(.izquierdo, .angulos(flexion: 6, abduccion: 8, rotacion: 0, doblez: 10))
        let p = m.palma(.derecho)
        let rueda = V3(1.05, 1.10, h.z - 0.07)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: p + simd_normalize(rueda - p) * 0.09,
                                                       agarre: .estribo(eje: [0, 1, 0]), manos: [p], haciaX: -1))
    }

    /// Remo Meadows: la barra en landmine atravesada al frente (anclada a la izquierda); con el pie izquierdo adelante y
    /// el antebrazo izquierdo en la rodilla, la mano derecha jala la punta hasta la cadera.
    static func remoMeadows(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.bisagra(inclinacion: 58, rodillas: 0.3, pies: 0.15, cuello: -18, cadera: [-0.22, 0.86, 0])
        m.pierna(.izquierdo, .objetivo([0.20, Proporciones.tobillo, -0.16], polo: [1, 0, -0.2]), pie: .plano(abierto: 8))
        m.pierna(.derecho, .objetivo([-0.22, Proporciones.tobillo, 0.18], polo: [1, 0, 0.3]), pie: .plano(abierto: 14))
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x - 0.14, h.y - 0.13, h.z + 0.10] : [h.x + 0.10, h.y - 0.56, h.z + 0.10]
        m.brazo(.derecho, .objetivo(mano, polo: arriba ? [-0.5, 1, 0.3] : [-0.5, 0.1, 0.4]))
        let rodI = m.punto(en: .rodillaI)
        m.brazo(.izquierdo, .objetivo(rodI + [0.02, 0.10, -0.01], polo: [-0.4, -0.2, -1]), muneca: 20)
        let p = m.palma(.derecho)
        return Fase(maniqui: m, equipo: landmine(punta: p, ancla: [p.x + 0.05, 0.05, -1.75], radioDisco: 0.13))
    }

    /// Remo alto en máquina: sentado con el pecho en el cojín; los mangos, arriba y al frente, bajan hacia los hombros
    /// con los codos atrás.
    static func remoAltoMaquina(jalado: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.48, 0)
        m.sentado(asiento: asiento, respaldo: jalado ? 2 : -10, cuello: jalado ? -2 : -10,
                  pies: [0.46, Proporciones.tobillo, 0.17])
        let h = m.punto(en: .hombroD)
        let mano: V3 = jalado ? [h.x - 0.02, h.y - 0.16, 0.30] : [h.x + 0.40, h.y + 0.36, 0.26]
        m.brazos(.objetivo(mano, polo: jalado ? [-1, -0.3, 0.4] : [0, -1, 0.6]))
        var equipo: [Equipo] = Maquinas.asiento(asiento, respaldo: nil)
        let pecho = V3(0.26, 1.06, 0)
        equipo += [
            .caja(tam: [0.07, 0.36, 0.32], centro: pecho, giro: -4, chaflan: 0.025),
            .tubo(de: pecho + [0.04, -0.15, 0], a: [pecho.x + 0.06, 0.05, 0], radio: 0.03),
            .tubo(de: [0.80, 0.04, 0], a: [0.80, 2.02, 0], radio: 0.04),
            .caja(tam: [0.60, 0.04, 0.45], centro: [0.55, 0.02, 0]),
            .caja(tam: [0.10, 0.10, 0.74], centro: [0.76, 1.98, 0]),
        ]
        for lado in [Lado.derecho, .izquierdo] {
            let p = m.palma(lado)
            let pivote = V3(0.72, 1.98, lado.signo * 0.33)
            equipo += [
                .tubo(de: pivote, a: p + [0, 0.07, 0], radio: 0.022),
                .tubo(de: p - [0, 0.08, 0], a: p + [0, 0.08, 0], radio: 0.018),
            ]
        }
        return Fase(maniqui: m, equipo: equipo)
    }

    /// Remo invertido: colgado bajo una barra baja con el cuerpo recto y los talones en el piso; el pecho sube hasta la
    /// barra.
    static func remoInvertido(arriba: Bool) -> Fase {
        var m = Maniqui()
        let tobillo = V3(0.90, 0.07, 0)
        let ang: Float = arriba ? 42 : 22
        let dir = V3(-cos(rad(ang)), sin(rad(ang)), 0)
        let cadera = tobillo + dir * 0.905
        m.tronco(cadera: cadera, inclinacion: -(90 - ang), cuello: arriba ? 8 : 2)
        m.piernas(.objetivo([tobillo.x, tobillo.y, 0.12], polo: [0, 1, 0]), pie: .angulo(10))
        let barra = V3(-0.27, 1.15, 0)
        m.brazos(.objetivo(barra + [0, 0, 0.30], polo: arriba ? [1, -0.3, 1] : [0.3, -0.2, 1]))
        return Fase(maniqui: m, equipo: [.rack(x: barra.x - 0.11, gancho: barra.y), .barra(centro: barra)], giro: 180)
    }

    /// Hiperextensiones en el banco de 45°: los pies bajo el rodillo y la cadera en el cojín; el tronco baja hacia el
    /// piso y sube hasta quedar en línea con las piernas.
    static func hiperextension(arriba: Bool) -> Fase {
        var m = Maniqui()
        let tobillo = V3(-0.62, 0.30, 0)
        let largo = V3(cos(rad(45)), sin(rad(45)), 0)   // de los tobillos a la cadera
        let frente = V3(cos(rad(45)), -sin(rad(45)), 0) // hacia donde mira el frente de los muslos
        let cadera = tobillo + largo * 0.86
        m.tronco(cadera: cadera, inclinacion: arriba ? 45 : 140, lumbar: arriba ? 0 : 8, cuello: arriba ? -8 : 10)
        m.piernas(.objetivo([tobillo.x, tobillo.y, 0.12], polo: [1, 0, 0]), pie: .angulo(-4))
        m.brazo(.derecho, .objetivo(m.punto(en: .torax, [0.16, 0.21, -0.12]), polo: m.direccion(en: .torax, [0.2, -1, 0.6])))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .torax, [0.22, 0.15, 0.12]), polo: m.direccion(en: .torax, [0.2, -1, -0.6])))
        let cojin = cadera - largo * 0.16 + frente * 0.11
        let rodillo = tobillo - largo * 0.02 - frente * 0.08
        let placa = tobillo - largo * 0.10 + frente * 0.04
        return Fase(maniqui: m, equipo: [
            .caja(tam: [0.07, 0.30, 0.42], centro: cojin, giro: -45, chaflan: 0.025),
            .rodillo(centro: rodillo, largo: 0.36, radio: 0.045),
            .caja(tam: [0.05, 0.26, 0.40], centro: placa, giro: 45, chaflan: 0.01),
            .tubo(de: cojin + frente * 0.05, a: [placa.x + 0.08, 0.06, 0], radio: 0.03),
            .tubo(de: placa - largo * 0.10, a: [placa.x - 0.14, 0.06, 0], radio: 0.03),
            .tubo(de: rodillo, a: placa + frente * 0.04, radio: 0.02),
            .caja(tam: [1.10, 0.05, 0.50], centro: [placa.x + 0.30, 0.025, 0]),
        ], giro: 25)
    }

    /// Superman: boca abajo en el piso con los brazos al frente; el pecho, los brazos y las piernas se despegan a la vez.
    static func superman(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.10, 0.11, 0], inclinacion: arriba ? 74 : 90, lumbar: arriba ? -10 : 0, toracica: arriba ? -8 : 0,
                 cuello: arriba ? -14 : -4)
        m.brazos(.angulos(flexion: arriba ? 158 : 176, abduccion: 12, rotacion: 0, doblez: 4))
        m.piernas(.angulos(flexion: arriba ? -24 : 0, abduccion: 4, doblez: 2), pie: .angulo(arriba ? 30 : 40))
        return Fase(maniqui: m, equipo: [], giro: 30)
    }
}
