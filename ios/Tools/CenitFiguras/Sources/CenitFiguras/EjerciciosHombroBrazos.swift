import simd

extension Ejercicios {
    static let hombro: [Ejercicio] = [
        Ejercicio(id: "overhead-press", nombre: "Press militar", grupo: .hombro,
                  inicio: pressMilitar(arriba: false), final: pressMilitar(arriba: true)),
        Ejercicio(id: "db-shoulder-press", nombre: "Press militar con mancuernas", grupo: .hombro,
                  inicio: pressHombroMancuernas(arriba: false), final: pressHombroMancuernas(arriba: true)),
        Ejercicio(id: "lateral-raise", nombre: "Elevaciones laterales", grupo: .hombro,
                  inicio: elevacionLateral(arriba: false), final: elevacionLateral(arriba: true)),
        Ejercicio(id: "rear-delt-fly", nombre: "Pájaros", grupo: .hombro,
                  inicio: pajaros(abiertos: false), final: pajaros(abiertos: true)),
        Ejercicio(id: "face-pull", nombre: "Face pull", grupo: .hombro,
                  inicio: facePull(jalado: false), final: facePull(jalado: true)),
    ]

    static let brazos: [Ejercicio] = [
        Ejercicio(id: "hammer-curl", nombre: "Curl martillo", grupo: .brazos,
                  inicio: curlMartillo(arriba: false), final: curlMartillo(arriba: true)),
        Ejercicio(id: "barbell-curl", nombre: "Curl con barra", grupo: .brazos,
                  inicio: curlBarra(arriba: false), final: curlBarra(arriba: true)),
        Ejercicio(id: "triceps-pushdown", nombre: "Tríceps en polea", grupo: .brazos,
                  inicio: tricepsPolea(abajo: false), final: tricepsPolea(abajo: true)),
        Ejercicio(id: "overhead-triceps-extension", nombre: "Extensión de tríceps sobre la cabeza", grupo: .brazos,
                  inicio: extensionSobreCabeza(extendido: false), final: extensionSobreCabeza(extendido: true)),
        Ejercicio(id: "skull-crusher", nombre: "Press francés", grupo: .brazos,
                  inicio: pressFrances(abajo: false), final: pressFrances(abajo: true)),
        Ejercicio(id: "dips", nombre: "Fondos", grupo: .brazos,
                  inicio: fondos(abajo: false), final: fondos(abajo: true)),
    ]

    // MARK: - Press militar con barra

    static func pressMilitar(arriba: Bool) -> Fase {
        var m = Maniqui()
        let barra: V3
        let polo: V3
        if arriba {
            m.dePie(inclinacion: 0, lumbar: -2, cuello: 4)
            let h = m.punto(en: .hombroD)
            barra = [h.x - 0.01, h.y + 0.59, 0]
            polo = [0.25, 0, 1]
        } else {
            // La barra descansa al frente sobre las clavículas; codos al frente y abajo.
            m.dePie(inclinacion: -3, lumbar: -3, cuello: -4)
            barra = m.punto(en: .torax, [0.16, 0.262, 0])
            polo = [1, -1.1, 0.4]
        }
        m.brazos(.objetivo(barra + [0, 0, 0.265], polo: polo))
        return Fase(maniqui: m, equipo: [.barra(centro: barra)])
    }

    // MARK: - Press de hombro con mancuernas, sentado en un banco casi vertical

    static func pressHombroMancuernas(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.sentado(asiento: [0.06, 0.45, 0], respaldo: 10, cuello: 4, pies: [0.55, Proporciones.tobillo, 0.22])
        let h = m.punto(en: .hombroD)
        let mano: V3
        let polo: V3
        if arriba {
            mano = [h.x + 0.04, h.y + 0.58, 0.12]
            polo = [0, -0.2, 1]
        } else {
            mano = [h.x + 0.06, h.y + 0.10, 0.36]
            polo = [-0.1, -1, 0.5]
        }
        m.brazos(.objetivo(mano, polo: polo))
        return Fase(maniqui: m, equipo: [.bancoInclinado(bisagra: [0.0, 0.45, 0], angulo: 80, largoRespaldo: 0.78)]
                    + m.mancuernas(eje: [0, 0, 1]))
    }

    // MARK: - Elevaciones laterales

    static func elevacionLateral(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: 4, cuello: -2, pies: 0.15)
        if arriba {
            m.brazos(.angulos(flexion: 14, abduccion: 84, rotacion: 0, doblez: 16))
        } else {
            m.brazos(.angulos(flexion: 6, abduccion: 12, rotacion: 0, doblez: 14))
        }
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [1, 0, 0]))
    }

    // MARK: - Pájaros (deltoide posterior), inclinado

    static func pajaros(abiertos: Bool) -> Fase {
        var m = Maniqui()
        m.bisagra(inclinacion: 68, rodillas: 0.25, pies: 0.15)
        let h = m.punto(en: .hombroD)
        let mano: V3 = abiertos ? [h.x + 0.04, h.y - 0.06, h.z + 0.54] : [h.x + 0.05, h.y - 0.56, h.z - 0.06]
        m.brazos(.objetivo(mano, polo: abiertos ? [-0.2, 1, 0.2] : [-0.4, 0.2, 1]))
        // Girada hacia la cámara: de 3/4 puro los brazos abiertos se pierden de frente.
        return Fase(maniqui: m, equipo: m.mancuernas(eje: [1, 0, 0]), giro: -40)
    }

    // MARK: - Face pull: la cuerda de la polea alta hacia la cara, codos altos

    static func facePull(jalado: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.05, inclinacion: -6, lumbar: -2, cuello: 2, pies: 0.17, adelante: -0.02, rodillas: 0.02)
        let h = m.punto(en: .hombroD)
        let mano: V3 = jalado ? [h.x + 0.06, h.y + 0.10, h.z + 0.07] : [h.x + 0.52, h.y + 0.04, 0.08]
        m.brazos(.objetivo(mano, polo: jalado ? [-0.3, 0.4, 1] : [0, -0.4, 1]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let nudo = (manos[0] + manos[1]) / 2 + [jalado ? 0.22 : 0.12, 0.0, 0]
        let rueda = V3(1.05, 1.62, 0)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: nudo, agarre: .cuerda(nudo: nudo), manos: manos, haciaX: -1))
    }

    // MARK: - Curl martillo y curl con barra

    static func curlMartillo(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie()
        if arriba {
            m.brazos(.angulos(flexion: 14, abduccion: 6, rotacion: 0, doblez: 128))
        } else {
            m.brazos(.angulos(flexion: 2, abduccion: 7, rotacion: 0, doblez: 8))
        }
        return Fase(maniqui: m, equipo: [.mancuerna(centro: m.palma(.derecho), eje: m.pulgar(.derecho)),
                                         .mancuerna(centro: m.palma(.izquierdo), eje: espejo(m.pulgar(.derecho)))])
    }

    static func curlBarra(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(inclinacion: arriba ? -3 : 0)
        if arriba {
            m.brazos(.angulos(flexion: 16, abduccion: 4, rotacion: 0, doblez: 132))
        } else {
            m.brazos(.angulos(flexion: 6, abduccion: 4, rotacion: 0, doblez: 14))
        }
        let c = (m.palma(.derecho) + m.palma(.izquierdo)) / 2
        return Fase(maniqui: m, equipo: [.barra(centro: c, largo: 1.25, radioDisco: 0.15)])
    }

    // MARK: - Tríceps en polea alta con barra recta

    static func tricepsPolea(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: 10, cuello: -6, pies: 0.15, rodillas: 0.03)
        let codo = m.punto(en: .hombroD) + [0.03, -Proporciones.brazo, 0.01]
        let mano: V3 = abajo ? codo + [0.16, -0.30, -0.06] : codo + [0.30, 0.10, -0.06]
        m.brazos(.objetivo(mano, polo: [-1, 0.1, 0.25]))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let centro = (manos[0] + manos[1]) / 2
        let rueda = V3(0.80, 2.05, -0.05)
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: centro, agarre: .barra(largo: 0.42), manos: manos, haciaX: -1))
    }

    // MARK: - Extensión de tríceps sobre la cabeza, de espaldas a la polea, con cuerda

    static func extensionSobreCabeza(extendido: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.02, inclinacion: 28, cuello: -16, pies: 0.15, adelante: 0.05, rodillas: 0.05)
        let h = m.punto(en: .hombroD)
        let arriba = m.direccion(en: .torax, [0.15, 1, 0])
        let mano: V3
        let polo: V3
        if extendido {
            mano = h + simd_normalize(arriba + [0.25, 0, 0]) * 0.58 + [0, 0, -0.10]
            polo = [-0.4, -1, 0.3]
        } else {
            // Manos detrás de la cabeza, codos arriba y al frente.
            mano = m.punto(en: .cabeza, [-0.16, 0.04, 0.07])
            polo = m.direccion(en: .torax, [0.9, 0.8, 0.25])
        }
        m.brazos(.objetivo(mano, polo: polo))
        let manos = [m.palma(.derecho), m.palma(.izquierdo)]
        let rueda = V3(-0.75, 1.85, 0)
        let nudo = (manos[0] + manos[1]) / 2 + simd_normalize(rueda - (manos[0] + manos[1]) / 2) * 0.16
        return Fase(maniqui: m, equipo: Maquinas.polea(rueda, enganche: nudo, agarre: .cuerda(nudo: nudo), manos: manos))
    }

    // MARK: - Press francés, acostado con barra Z

    static func pressFrances(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.acostado(sobre: 0.44, x: 0.30, pies: [0.86, Proporciones.tobillo, 0.25])
        let h = m.punto(en: .hombroD)
        let barra: V3
        let polo: V3
        if abajo {
            // Codos fijos apuntando arriba; la barra baja a la frente.
            barra = m.punto(en: .cabeza, [0.17, 0.10, 0])
            polo = [0.5, 1, 0.1]
        } else {
            barra = [h.x - 0.08, h.y + 0.56, 0]
            polo = [0.4, 0.3, 0.2]
        }
        m.brazos(.objetivo(barra + [0, 0, 0.16], polo: polo))
        return Fase(maniqui: m, equipo: [.banco(desde: -0.74, hasta: 0.46), .barraZ(centro: barra)],
                    giro: 180)
    }

    // MARK: - Fondos en paralelas

    static func fondos(abajo: Bool) -> Fase {
        var m = Maniqui()
        let alto: Float = 1.22
        if abajo {
            m.tronco(cadera: [-0.16, 1.02, 0], inclinacion: 26, cuello: -14)
            m.brazos(.objetivo([0.02, alto + 0.035, 0.27], polo: [-1, 0.5, 0.2]))
        } else {
            m.tronco(cadera: [-0.06, 1.30, 0], inclinacion: 8, cuello: -4)
            m.brazos(.objetivo([0.02, alto + 0.035, 0.27], polo: [-1, 0, 0.3]))
        }
        m.piernas(.angulos(flexion: abajo ? -4 : 0, abduccion: 2, doblez: 78), pie: .angulo(30))
        return Fase(maniqui: m, equipo: [.paralelas(altura: alto, x: 0.0)])
    }
}
