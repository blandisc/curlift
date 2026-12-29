import simd

/// Tanda 9 de la biblioteca ampliada (Free Exercise DB): abdomen, cuerpo completo y cardio. Trae el balón (`Equipo.balon`):
/// el medicinal se sujeta y la pelota de ejercicio sostiene el cuerpo.
extension Ejercicios {
    static let tanda9: [Ejercicio] = [
        Ejercicio(id: "oblique-crunch", nombre: "Crunch oblicuo", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: crunchOblicuo(arriba: false), final: crunchOblicuo(arriba: true)),
        Ejercicio(id: "heel-touch", nombre: "Toques de talón", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: toquesTalon(derecha: false), final: toquesTalon(derecha: true)),
        Ejercicio(id: "flutter-kicks", nombre: "Tijeras acostado", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: tijerasAcostado(derecha: true), final: tijerasAcostado(derecha: false)),
        Ejercicio(id: "bench-knee-tuck", nombre: "Rodillas al pecho en banco", grupo: .core,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: rodillasBanco(recogidas: false), final: rodillasBanco(recogidas: true)),
        Ejercicio(id: "ball-crunch", nombre: "Crunch en pelota", grupo: .core, foco: [.tronco, .brazos, .muslos],
                  inicio: crunchPelota(arriba: false), final: crunchPelota(arriba: true)),
        Ejercicio(id: "ball-knee-tuck", nombre: "Rodillas al pecho en pelota", grupo: .core,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: rodillasPelota(recogidas: false), final: rodillasPelota(recogidas: true)),
        Ejercicio(id: "landmine-rotation", nombre: "Rotación con landmine", grupo: .core,
                  inicio: rotacionLandmine(abajo: false), final: rotacionLandmine(abajo: true)),
        Ejercicio(id: "med-ball-slam", nombre: "Slam con balón medicinal", grupo: .core, foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: slamBalon(abajo: false), final: slamBalon(abajo: true)),
        Ejercicio(id: "wall-ball", nombre: "Wall ball", grupo: .pierna, foco: [.tronco, .brazos, .muslos, .carga],
                  inicio: wallBall(arriba: false), final: wallBall(arriba: true)),
        Ejercicio(id: "recumbent-bike", nombre: "Bicicleta reclinada", grupo: .cardio, foco: [.tronco, .brazos, .piernas],
                  inicio: biciReclinada(angulo: 20), final: biciReclinada(angulo: 200)),
    ]

    // MARK: - Abdomen en el piso

    /// El tobillo derecho cruzado sobre la rodilla izquierda; arriba, el codo izquierdo va hacia esa rodilla.
    static func crunchOblicuo(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, lumbar: arriba ? 10 : 0, toracica: arriba ? 26 : 0,
                 cuello: arriba ? 16 : 2)
        if arriba { m.torcer(lumbar: 10, toracica: 24) }
        m.pierna(.izquierdo, .objetivo([0.46, Proporciones.tobillo, -0.13], polo: [0.2, 1, -0.1]), pie: .plano(abierto: 8))
        let rodilla = m.punto(en: .rodillaI)
        m.pierna(.derecho, .objetivo(rodilla + [0.02, 0.06, 0.10], polo: [0.1, 0.5, 1]), pie: .angulo(10))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cabeza, [-0.07, 0.07, -0.10]), polo: m.direccion(en: .torax, [0.3, 0.4, -1])))
        m.brazo(.derecho, .objetivo(m.punto(en: .cabeza, [-0.07, 0.07, 0.10]), polo: m.direccion(en: .torax, [0.1, 0.4, 1])))
        return Fase(maniqui: m, equipo: [])
    }

    /// Los hombros despegados todo el tiempo; el tronco se dobla de lado hasta que la mano toca el talón.
    static func toquesTalon(derecha: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, lumbar: 8, toracica: 20, cuello: 14)
        m.inclinarDeLado(lumbar: derecha ? 8 : -8, toracica: derecha ? 14 : -14)
        m.piernas(.objetivo([0.40, Proporciones.tobillo, 0.24], polo: [0.2, 1, 0.3]), pie: .plano(abierto: 8))
        let lado: Lado = derecha ? .derecho : .izquierdo
        let otro: Lado = derecha ? .izquierdo : .derecho
        let s: Float = derecha ? 1 : -1
        let talon = m.punto(en: derecha ? .tobilloD : .tobilloI, [-0.05, -0.02, 0.05 * s])
        m.brazo(lado, .objetivo(talon, polo: [0, 1, s]))
        let hombro = m.punto(en: otro == .derecho ? .hombroD : .hombroI)
        m.brazo(otro, .objetivo(hombro + [0.50, -0.06, -0.10 * s], polo: [0, 1, -s]))
        return Fase(maniqui: m, equipo: [])
    }

    /// Las piernas estiradas y despegadas, una arriba y la otra abajo.
    static func tijerasAcostado(derecha: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0.0, 0.108, 0], inclinacion: -90, cuello: 10)
        m.pierna(.derecho, .angulos(flexion: derecha ? 34 : 12, abduccion: 2, doblez: 4), pie: .angulo(22))
        m.pierna(.izquierdo, .angulos(flexion: derecha ? 12 : 34, abduccion: 2, doblez: 4), pie: .angulo(22))
        let cad = m.punto(en: .cadera)
        m.brazos(.objetivo([cad.x - 0.02, 0.04, 0.09], polo: [0, 1, 0.6]), muneca: 10)
        return Fase(maniqui: m, equipo: [])
    }

    /// Sentado en la orilla del banco, recargado atrás sobre las manos: las piernas se estiran y se recogen al pecho.
    static func rodillasBanco(recogidas: Bool) -> Fase {
        var m = Maniqui()
        let asiento = V3(0.12, 0.44, 0)
        m.sentado(asiento: asiento, respaldo: recogidas ? 30 : 44, lumbar: recogidas ? 14 : 4, cuello: recogidas ? 10 : 18,
                  pies: recogidas ? [asiento.x + 0.30, 0.78, 0.12] : [asiento.x + 0.92, 0.62, 0.12],
                  polo: [1, 1, 0.2], pie: .angulo(20))
        m.brazos(.objetivo([asiento.x - 0.20, asiento.y + 0.03, 0.21], polo: [-1, 0, 0.3]), muneca: 40)
        return Fase(maniqui: m, equipo: [.banco(desde: -0.75, hasta: asiento.x + 0.12)])
    }

    // MARK: - Con pelota

    static let pelota: Float = 0.30

    /// La espalda baja sobre la pelota y los pies en el piso; arriba, el tronco se enrolla.
    static func crunchPelota(arriba: Bool) -> Fase {
        var m = Maniqui()
        let bola = V3(-0.05, pelota, 0)
        m.tronco(cadera: [0.24, 0.60, 0], inclinacion: arriba ? -70 : -88, lumbar: arriba ? 12 : -8,
                 toracica: arriba ? 26 : -10, cuello: arriba ? 18 : 0)
        m.piernas(.objetivo([0.66, Proporciones.tobillo, 0.18], polo: [0.3, 1, 0.3]), pie: .plano(abierto: 10))
        m.brazos(.objetivo(m.punto(en: .cabeza, [-0.07, 0.07, 0.10]), polo: m.direccion(en: .torax, [0.1, 0.4, 1])))
        return Fase(maniqui: m, equipo: [.balon(centro: bola, radio: pelota)])
    }

    /// Plancha alta con las espinillas sobre la pelota; recogidas, las rodillas al pecho y la pelota rueda hacia
    /// las manos.
    static func rodillasPelota(recogidas: Bool) -> Fase {
        var m = Maniqui()
        let manosX: Float = 0.42
        let espinilla: Float = 2 * pelota + 0.04
        if recogidas {
            m.tronco(cadera: [-0.12, 0.86, 0], inclinacion: 106, lumbar: 18, cuello: -10)
            m.brazos(.objetivo([manosX, 0.035, 0.22], polo: [-1, 0, 0.6]), muneca: Maniqui.munecaEnElPiso)
            m.piernas(.objetivo([-0.40, espinilla, 0.10], polo: [1, -0.4, 0.1]), pie: .angulo(30))
            let tobillo = m.punto(en: .tobilloD)
            let bola = V3(tobillo.x + 0.06, pelota, 0)
            return Fase(maniqui: m, equipo: [.balon(centro: bola, radio: pelota)])
        }
        m.plancha(hombros: 0.62, manosX: manosX, pies: espinilla)
        let tobillo = m.punto(en: .tobilloD)
        let bola = V3(tobillo.x + 0.16, pelota, 0)
        return Fase(maniqui: m, equipo: [.balon(centro: bola, radio: pelota)])
    }

    // MARK: - Cuerpo completo

    /// De frente a la landmine: la punta pasa en arco de arriba al centro hacia la cadera derecha (del lado de la
    /// cámara; a la izquierda la taparía el cuerpo).
    static func rotacionLandmine(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.04, inclinacion: abajo ? 10 : 6, cuello: -4, pies: 0.24, rodillas: 0.05)
        if abajo { m.torcer(lumbar: 14, toracica: 30) }
        let h = m.punto(en: .hombroD)
        let punta: V3 = abajo ? [h.x + 0.30, 0.86, 0.34] : [h.x + 0.52, h.y + 0.12, 0]
        m.brazo(.derecho, .objetivo(punta + [0, 0, 0.05], polo: [0, -1, 0.5]))
        m.brazo(.izquierdo, .objetivo(punta + [0.02, 0, -0.05], polo: [0, -1, -0.5]))
        return Fase(maniqui: m, equipo: landmine(punta: punta, ancla: [1.75, 0.06, 0]))
    }

    static let balonMedicinal: Float = 0.11

    /// Arriba, el balón sobre la cabeza con los brazos estirados; abajo, ya lanzado contra el piso.
    static func slamBalon(abajo: Bool) -> Fase {
        var m = Maniqui()
        let centro: V3
        if abajo {
            m.bisagra(inclinacion: 58, rodillas: 0.45, pies: 0.20, cuello: -26, cadera: [-0.26, 0.76, 0])
            centro = [0.30, balonMedicinal, 0]
            m.brazos(.objetivo(centro + [-0.02, 0.06, 0.12], polo: [0, 0.3, 1]))
        } else {
            m.dePie(x: -0.02, inclinacion: -6, lumbar: -4, cuello: 6, pies: 0.20)
            let h = m.punto(en: .hombroD)
            centro = [h.x - 0.02, h.y + 0.70, 0]
            m.brazos(.objetivo(centro + [0, -0.02, 0.12], polo: [0.25, 0, 1]))
        }
        return Fase(maniqui: m, equipo: [.balon(centro: centro, radio: balonMedicinal)])
    }

    /// Abajo, en sentadilla con el balón frente al pecho; arriba, de pie con los brazos estirados y el balón ya
    /// saliendo hacia la pared.
    static func wallBall(arriba: Bool) -> Fase {
        var m = Maniqui()
        let centro: V3
        if arriba {
            m.dePie(x: -0.02, inclinacion: 0, lumbar: -2, cuello: -8, pies: 0.20)
            let h = m.punto(en: .hombroD)
            centro = [h.x + 0.18, h.y + 0.74, 0]
            m.brazos(.objetivo(centro + [-0.06, -0.10, 0.10], polo: [0.25, 0, 1]))
        } else {
            m.tronco(cadera: [-0.25, 0.54, 0], inclinacion: 26, lumbar: 0, toracica: -2, cuello: -14)
            m.piernas(.objetivo([0.0, Proporciones.tobillo, 0.18], polo: [1, 0.05, 0.4]), pie: .plano(abierto: 18))
            centro = m.punto(en: .torax, [0.25, 0.10, 0])
            m.brazos(.objetivo(centro + m.direccion(en: .torax, [-0.02, -0.04, 0.12]), polo: m.direccion(en: .torax, [0, -1, 0.6])))
        }
        return Fase(maniqui: m, equipo: [.balon(centro: centro, radio: balonMedicinal)])
    }

    // MARK: - Cardio

    /// Sentado bajo con respaldo; los pedales quedan al frente a la altura de la cadera.
    static func biciReclinada(angulo: Float) -> Fase {
        var m = Maniqui()
        let asiento = V3(-0.30, 0.56, 0)
        let eje = V3(0.52, 0.50, 0)
        m.sentado(asiento: asiento, respaldo: 26, cuello: 14)
        let a = rad(angulo)
        let biela = V3(cos(a), sin(a), 0) * 0.17
        let pedalD = eje + biela + [0, 0, 0.11], pedalI = eje - biela - [0, 0, 0.11]
        m.pierna(.derecho, .objetivo(pedalD + [-0.05, 0.02, 0], polo: [0.4, 1, 0.1]), pie: .angulo(-10))
        m.pierna(.izquierdo, .objetivo(pedalI + [-0.05, 0.02, 0], polo: [0.4, 1, -0.1]), pie: .angulo(-10))
        let manija = V3(asiento.x + 0.06, asiento.y + 0.08, 0.30)
        m.brazos(.objetivo(manija, polo: [-1, 0, 0.4]))
        return Fase(maniqui: m, equipo: Maquinas.biciReclinada(asiento: asiento, eje: eje, angulo: angulo, manija: manija))
    }
}

extension Maquinas {
    /// Bicicleta reclinada: asiento bajo con respaldo, las bielas al frente y una manija a cada lado del asiento.
    static func biciReclinada(asiento: V3, eje: V3, angulo: Float, manija: V3) -> [Equipo] {
        let a = rad(angulo)
        let biela = V3(cos(a), sin(a), 0) * 0.17
        let base: Float = 0.05
        let respaldoCentro = asiento + [-0.30, 0.34, 0]
        return [
            .caja(tam: [0.44, 0.07, 0.42], centro: asiento - [0.02, 0.035, 0], chaflan: 0.03),
            .caja(tam: [0.08, 0.62, 0.40], centro: respaldoCentro, giro: 26, chaflan: 0.03),
            .tubo(de: asiento - [0, 0.07, 0], a: [asiento.x, base, 0], radio: 0.035),
            .tubo(de: respaldoCentro + [0.05, -0.20, 0], a: asiento - [0.12, 0.06, 0], radio: 0.025),
            .tubo(de: [asiento.x, 0.18, 0], a: eje - [0.08, 0.05, 0], radio: 0.035),
            .caja(tam: [0.30, 0.34, 0.16], centro: eje + [0.10, -0.10, 0], chaflan: 0.05),
            .tubo(de: eje + [0.12, 0.05, 0], a: eje + [0.30, 0.58, 0], radio: 0.025),
            .caja(tam: [0.10, 0.16, 0.30], centro: eje + [0.32, 0.66, 0], giro: 30, chaflan: 0.02),
            .caja(tam: [1.6, 0.05, 0.50], centro: [(asiento.x + eje.x) / 2, 0.025, 0]),
            .tubo(de: manija - [0.16, 0, 0], a: manija + [0.10, 0, 0], radio: 0.016),
            .tubo(de: [manija.x - 0.16, manija.y, -manija.z], a: [manija.x + 0.10, manija.y, -manija.z], radio: 0.016),
            .tubo(de: manija - [0.16, 0, 0], a: asiento - [0.16, 0.04, -manija.z + 0.06], radio: 0.016),
            .tubo(de: [manija.x - 0.16, manija.y, -manija.z], a: asiento - [0.16, 0.04, manija.z - 0.06], radio: 0.016),
            .tubo(de: eje + [0, 0, 0.09], a: eje + biela + [0, 0, 0.09], radio: 0.012),
            .tubo(de: eje - [0, 0, 0.09], a: eje - biela - [0, 0, 0.09], radio: 0.012),
        ]
    }
}
