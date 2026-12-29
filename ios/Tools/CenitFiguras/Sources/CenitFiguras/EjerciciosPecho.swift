import simd

extension Ejercicios {
    static let pecho: [Ejercicio] = [
        Ejercicio(id: "bench-press", nombre: "Press banca", grupo: .pecho,
                  inicio: pressBarra(angulo: 0, abajo: false), final: pressBarra(angulo: 0, abajo: true)),
        Ejercicio(id: "incline-db-press", nombre: "Press inclinado", grupo: .pecho,
                  inicio: pressMancuernas(angulo: 38, abajo: false), final: pressMancuernas(angulo: 38, abajo: true)),
        Ejercicio(id: "db-bench-press", nombre: "Press con mancuernas", grupo: .pecho,
                  inicio: pressMancuernas(angulo: 0, abajo: false), final: pressMancuernas(angulo: 0, abajo: true)),
        Ejercicio(id: "incline-barbell-press", nombre: "Press inclinado con barra", grupo: .pecho,
                  inicio: pressBarra(angulo: 38, abajo: false), final: pressBarra(angulo: 38, abajo: true)),
        Ejercicio(id: "decline-press", nombre: "Press declinado", grupo: .pecho,
                  inicio: pressBarra(angulo: -18, abajo: false), final: pressBarra(angulo: -18, abajo: true)),
        Ejercicio(id: "smith-incline-press", nombre: "Press inclinado en Smith", grupo: .pecho,
                  inicio: pressBarra(angulo: 38, abajo: false, smith: true), final: pressBarra(angulo: 38, abajo: true, smith: true)),
        Ejercicio(id: "machine-chest-press", nombre: "Press en máquina", grupo: .pecho,
                  inicio: pressMaquina(respaldo: 10, extendido: false), final: pressMaquina(respaldo: 10, extendido: true)),
        Ejercicio(id: "incline-machine-press", nombre: "Press inclinado en máquina", grupo: .pecho,
                  inicio: pressMaquina(respaldo: 34, extendido: false), final: pressMaquina(respaldo: 34, extendido: true)),
        Ejercicio(id: "db-fly", nombre: "Aperturas con mancuernas", grupo: .pecho,
                  inicio: aperturas(angulo: 0, abiertas: false), final: aperturas(angulo: 0, abiertas: true)),
        Ejercicio(id: "incline-db-fly", nombre: "Aperturas inclinadas", grupo: .pecho,
                  inicio: aperturas(angulo: 38, abiertas: false), final: aperturas(angulo: 38, abiertas: true)),
        Ejercicio(id: "cable-fly", nombre: "Aperturas en polea", grupo: .pecho,
                  inicio: aperturasPolea(alta: true, juntas: false), final: aperturasPolea(alta: true, juntas: true)),
        Ejercicio(id: "low-cable-fly", nombre: "Aperturas en polea baja", grupo: .pecho,
                  inicio: aperturasPolea(alta: false, juntas: false), final: aperturasPolea(alta: false, juntas: true)),
        Ejercicio(id: "push-up", nombre: "Lagartijas", grupo: .pecho,
                  inicio: lagartija(abajo: false, piesElevados: false), final: lagartija(abajo: true, piesElevados: false)),
        Ejercicio(id: "feet-elevated-push-up", nombre: "Flexiones con pies elevados", grupo: .pecho,
                  inicio: lagartija(abajo: false, piesElevados: true), final: lagartija(abajo: true, piesElevados: true)),
    ]

    // MARK: - Tronco sobre un banco plano, inclinado o declinado

    /// Acuesta la figura en el banco del ángulo dado (0 plano, positivo inclinado, negativo declinado) y
    /// devuelve el banco. La cabeza va hacia −X.
    static func sobreBanco(_ m: inout Maniqui, angulo: Float) -> [Equipo] {
        if angulo == 0 {
            m.acostado(sobre: 0.44, x: 0.30, pies: [0.86, Proporciones.tobillo, 0.25])
            return [.banco(desde: -0.74, hasta: 0.46)]
        }
        if angulo > 0 {
            m.tronco(cadera: [0.075, 0.565, 0], inclinacion: -(90 - angulo), lumbar: -4, cuello: 8)
            m.piernas(.objetivo([0.56, Proporciones.tobillo, 0.22], polo: [1, 1.1, 0.3]), pie: .plano(abierto: 10))
            return [.bancoInclinado(bisagra: [0.0, 0.45, 0], angulo: angulo)]
        }
        // Declinado: la cabeza abajo y las piernas enganchadas en los rodillos al final del asiento.
        let bisagra = V3(0.0, 0.56, 0)
        let a = rad(-angulo)
        let dir = V3(-cos(a), -sin(a), 0)
        let normal = V3(-sin(a), cos(a), 0)
        let cadera = bisagra + dir * 0.06 + normal * 0.108
        m.tronco(cadera: cadera, inclinacion: -(90 - angulo), lumbar: -4, cuello: 6)
        let tobillo = V3(0.50, 0.30, 0.13)
        m.piernas(.objetivo(tobillo, polo: [1, 0.8, 0.2]), pie: .angulo(15))
        return [
            .bancoInclinado(bisagra: bisagra, angulo: angulo, largoAsiento: 0.40),
            .tubo(de: [0.42, 0.06, 0], a: [0.42, 0.42, 0], radio: 0.025),
            .rodillo(centro: [0.57, 0.27, 0], largo: 0.40, radio: 0.05),
            .tubo(de: [0.42, 0.40, 0], a: [0.57, 0.27, 0], radio: 0.02),
        ]
    }

    // MARK: - Press con barra (banca, inclinado, declinado y en Smith)

    /// `agarre`: de cada mano al centro de la barra (0.40 el normal; el cerrado, más angosto, con los codos pegados).
    static func pressBarra(angulo: Float, abajo: Bool, smith: Bool = false, agarre: Float = 0.40) -> Fase {
        var m = Maniqui()
        var equipo = sobreBanco(&m, angulo: angulo)
        // Abajo, la barra toca el pecho: el esternón en plano, la parte alta en inclinado y la baja en declinado.
        let cerrado = agarre < 0.40
        let alto: Float = angulo > 0 ? 0.20 : (angulo < 0 ? 0.07 : (cerrado ? 0.09 : 0.12))
        let pecho = m.punto(en: .torax, [0.125, alto, 0]) + [0, 0.016, 0]
        let h = m.punto(en: .hombroD)
        var barra: V3
        if abajo {
            barra = pecho
        } else if smith {
            // En Smith la barra sube derecho por las guías desde donde toca el pecho.
            let dx = pecho.x - h.x, dz: Float = agarre - h.z
            barra = [pecho.x, h.y + (max(0, 0.585 * 0.585 - dx * dx - dz * dz)).squareRoot(), 0]
        } else if cerrado {
            let dz = agarre - h.z
            barra = [h.x + 0.04, h.y + (0.585 * 0.585 - 0.04 * 0.04 - dz * dz).squareRoot(), 0]
        } else {
            barra = [h.x + 0.04, h.y + 0.555, 0]
        }
        if smith && abajo { barra = pecho }
        // En el cerrado los codos van pegados al cuerpo, hacia los pies.
        let polo: V3 = cerrado ? [0.9, -0.5, 0.35] : [0.25, -0.45, 1]
        m.brazos(.objetivo(barra + [0, 0, agarre], polo: polo))
        equipo.append(.barra(centro: barra))
        if smith { equipo.append(.smith(x: pecho.x)) }
        return Fase(maniqui: m, equipo: equipo, giro: 180)
    }

    // MARK: - Press con mancuernas (plano o inclinado)

    static func pressMancuernas(angulo: Float, abajo: Bool) -> Fase {
        var m = Maniqui()
        let banco = sobreBanco(&m, angulo: angulo)
        let mano: V3
        let polo: V3
        if abajo {
            // Mancuernas a los lados del pecho, codos por debajo del banco.
            mano = m.punto(en: .torax, [0.10, 0.21, 0.33])
            polo = m.direccion(en: .torax, [-0.9, -0.35, 0.8])
        } else {
            mano = m.punto(en: .torax, [0.595, 0.245, 0.13])
            polo = m.direccion(en: .torax, [-0.2, -0.3, 1])
        }
        m.brazos(.objetivo(mano, polo: polo))
        return Fase(maniqui: m, equipo: banco + m.mancuernasEnLaMano())
    }

    // MARK: - Aperturas con mancuernas

    static func aperturas(angulo: Float, abiertas: Bool) -> Fase {
        var m = Maniqui()
        let banco = sobreBanco(&m, angulo: angulo)
        let mano: V3
        let polo: V3
        if abiertas && angulo > 0 {
            // Inclinadas: los brazos casi rectos (codo a ~160°) abiertos en arco hasta la línea de los hombros (revisión
            // ficha por ficha: con la mano más cerca del hombro se leía como el fondo de un press).
            mano = m.punto(en: .torax, [0.02, 0.23, 0.72])
            polo = m.direccion(en: .torax, [-0.45, -0.3, 0.6])
        } else if abiertas {
            // Brazos abiertos a la altura del pecho, codos apenas doblados y un poco por debajo.
            mano = m.punto(en: .torax, [0.10, 0.20, 0.64])
            polo = m.direccion(en: .torax, [-0.45, -0.3, 0.6])
        } else {
            mano = m.punto(en: .torax, [0.58, 0.20, 0.08])
            polo = m.direccion(en: .torax, [0, -0.2, 1])
        }
        m.brazos(.objetivo(mano, polo: polo))
        // Agarre neutro: el mango a lo largo del cuerpo.
        let eje = m.direccion(en: .torax, [0, 1, 0])
        // Inclinadas: girada hacia la cámara para que el brazo de atrás también se vea abierto.
        return Fase(maniqui: m, equipo: banco + m.mancuernas(eje: eje), giro: angulo > 0 ? -16 : 0)
    }

    // MARK: - Press en máquina (sentado o inclinado)

    static func pressMaquina(respaldo: Float, extendido: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0, 0.46, 0)
        m.sentado(asiento: asiento, respaldo: respaldo, cuello: respaldo * 0.3)
        let h = m.punto(en: .hombroD)
        // El empuje sale perpendicular al tronco: horizontal sentado recto, hacia arriba si el respaldo se inclina.
        let empuje = m.direccion(en: .torax, [1, 0.10, 0])
        let mano: V3
        let polo: V3
        if extendido {
            mano = h + empuje * 0.57 + [0, -0.03, 0.04]
            polo = [-0.2, -1, 0.5]
        } else {
            mano = m.punto(en: .torax, [0.16, 0.20, 0.30])
            polo = m.direccion(en: .torax, [-0.6, -0.6, 0.6])
        }
        m.brazos(.objetivo(mano, polo: polo))
        let pivote = V3(-0.30, respaldo > 20 ? 0.30 : 1.62, 0.44)
        var equipo = Maquinas.asiento(asiento, respaldo: respaldo, alto: 0.72)
        equipo += Maquinas.columna(x: -0.62, alto: 1.75)
        let manoD = m.palma(.derecho), manoI = m.palma(.izquierdo)
        equipo += Maquinas.palanca(pivote: pivote, mano: manoD + [0, 0, 0.07], mango: [0, 1, 0.2])
        equipo += Maquinas.palanca(pivote: espejo(pivote), mano: manoI - [0, 0, 0.07], mango: [0, 1, -0.2])
        equipo.append(.caja(tam: [0.12, 0.12, 1.0], centro: [pivote.x, pivote.y, 0]))
        return Fase(maniqui: m, equipo: equipo)
    }

    // MARK: - Aperturas en polea (alta: de arriba hacia abajo; baja: de abajo hacia arriba)

    static func aperturasPolea(alta: Bool, juntas: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: alta ? 14 : 6, cuello: alta ? -8 : -2, pies: 0.17, rodillas: 0.03)
        let h = m.punto(en: .hombroD)
        let mano: V3
        if juntas {
            mano = alta ? [h.x + 0.40, h.y - 0.32, 0.06] : [h.x + 0.40, h.y + 0.02, 0.06]
        } else {
            mano = alta ? [h.x + 0.02, h.y + 0.12, 0.70] : [h.x + 0.0, h.y - 0.40, 0.58]
        }
        m.brazos(.objetivo(mano, polo: [-0.4, alta ? -0.4 : -1, 0.6]))
        let rueda = V3(-0.42, alta ? 2.0 : 0.22, 1.15)
        let manoD = m.palma(.derecho), manoI = m.palma(.izquierdo)
        var equipo: [Equipo] = []
        let eje = simd_normalize(m.direccion(en: .munecaD, [0, 0, 1]))
        equipo += Maquinas.polea(rueda, enganche: manoD + (rueda - manoD) * 0.0 + simd_normalize(rueda - manoD) * 0.09,
                                 agarre: .estribo(eje: eje), manos: [manoD])
        equipo += Maquinas.polea(espejo(rueda), enganche: manoI + simd_normalize(espejo(rueda) - manoI) * 0.09,
                                 agarre: .estribo(eje: espejo(eje)), manos: [manoI])
        return Fase(maniqui: m, equipo: equipo)
    }

    // MARK: - Lagartijas (en el piso o con los pies en un banco)

    static func lagartija(abajo: Bool, piesElevados: Bool) -> Fase {
        var m = Maniqui()
        let pies: Float = piesElevados ? 0.52 : 0.10
        m.plancha(hombros: abajo ? 0.25 : 0.60, manosX: 0.34, pies: pies)
        var equipo: [Equipo] = []
        if piesElevados {
            let t = m.punto(en: .tobilloD)
            equipo.append(.banco(desde: t.x - 0.36, hasta: t.x + 0.14))
        }
        if abajo {
            // Codos atrás a unos 45° del cuerpo.
            let h = m.punto(en: .hombroD)
            m.brazos(.objetivo([0.34, 0.035, 0.24], polo: [-1, 0.9, 0.55]), muneca: Maniqui.munecaEnElPiso)
            _ = h
        }
        return Fase(maniqui: m, equipo: equipo)
    }
}
