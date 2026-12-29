import simd

/// Tanda 17 de la biblioteca ampliada: calentar y estirar. Movilidad, estiramientos y calentamientos dinámicos de todo el
/// cuerpo (`LibraryCatalog.mobility` en la app). Inicio: la postura de arranque; final: el estiramiento sostenido o el otro
/// extremo del movimiento. Casi todos parten de una postura base (de pie, en cuatro puntos, de rodillas, sentado o acostado
/// en el piso, de lado).
extension Ejercicios {
    static let tanda17: [Ejercicio] = [
        // Cuello y hombro
        Ejercicio(id: "neck-side-stretch", nombre: "Estiramiento lateral de cuello", grupo: .hombro,
                  inicio: movCuelloLateral(estira: false), final: movCuelloLateral(estira: true)),
        Ejercicio(id: "neck-flexion-stretch", nombre: "Estiramiento de cuello hacia adelante", grupo: .hombro,
                  inicio: movCuelloAdelante(estira: false), final: movCuelloAdelante(estira: true)),
        Ejercicio(id: "neck-rolls", nombre: "Rotaciones de cuello", grupo: .hombro,
                  inicio: movCuelloCirculo(fase: 0), final: movCuelloCirculo(fase: 1)),
        Ejercicio(id: "shoulder-rolls", nombre: "Rotaciones de hombros", grupo: .hombro,
                  inicio: movHombrosCirculo(arriba: false), final: movHombrosCirculo(arriba: true)),
        Ejercicio(id: "arm-circles", nombre: "Rotaciones de brazos", grupo: .hombro,
                  inicio: movCirculosBrazos(adelante: true), final: movCirculosBrazos(adelante: false)),
        Ejercicio(id: "arm-swings", nombre: "Balanceo de brazos", grupo: .hombro,
                  inicio: movBalanceoBrazos(cruzados: false), final: movBalanceoBrazos(cruzados: true)),
        Ejercicio(id: "cross-body-shoulder-stretch", nombre: "Estiramiento de hombro cruzado", grupo: .hombro,
                  inicio: movHombroCruzado(estira: false), final: movHombroCruzado(estira: true)),
        Ejercicio(id: "band-dislocates", nombre: "Dislocaciones de hombro con banda", grupo: .hombro,
                  foco: [.tronco, .brazos, .carga],
                  inicio: movDislocaciones(atras: false), final: movDislocaciones(atras: true)),
        Ejercicio(id: "wall-slide", nombre: "Deslizamientos en la pared", grupo: .hombro,
                  inicio: movDeslizamientoPared(arriba: false), final: movDeslizamientoPared(arriba: true)),
        Ejercicio(id: "sleeper-stretch", nombre: "Estiramiento del durmiente", grupo: .hombro,
                  foco: [.tronco, .brazos],
                  inicio: movDurmiente(estira: false), final: movDurmiente(estira: true)),
        // Pecho y brazos
        Ejercicio(id: "doorway-chest-stretch", nombre: "Estiramiento de pecho en el marco", grupo: .pecho,
                  inicio: movPechoMarco(estira: false), final: movPechoMarco(estira: true)),
        Ejercicio(id: "behind-back-chest-stretch", nombre: "Estiramiento de pecho con manos atrás", grupo: .pecho,
                  inicio: movPechoManosAtras(arriba: false), final: movPechoManosAtras(arriba: true)),
        Ejercicio(id: "overhead-triceps-stretch", nombre: "Estiramiento de tríceps", grupo: .brazos,
                  inicio: movTricepsArriba(estira: false), final: movTricepsArriba(estira: true)),
        Ejercicio(id: "biceps-wall-stretch", nombre: "Estiramiento de bíceps en la pared", grupo: .brazos,
                  inicio: movBicepsPared(estira: false), final: movBicepsPared(estira: true)),
        Ejercicio(id: "wrist-flexor-stretch", nombre: "Estiramiento de antebrazo con la palma al frente", grupo: .brazos,
                  inicio: movMuneca(estira: false, flexores: true), final: movMuneca(estira: true, flexores: true)),
        Ejercicio(id: "wrist-extensor-stretch", nombre: "Estiramiento de antebrazo con la palma abajo", grupo: .brazos,
                  inicio: movMuneca(estira: false, flexores: false), final: movMuneca(estira: true, flexores: false)),
        Ejercicio(id: "quadruped-wrist-rocks", nombre: "Movilidad de muñecas en cuatro puntos", grupo: .brazos,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movMunecasCuatroPuntos(adelante: false), final: movMunecasCuatroPuntos(adelante: true)),
        // Espalda y tronco
        Ejercicio(id: "rack-lat-stretch", nombre: "Estiramiento de dorsal en el rack", grupo: .espalda,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movDorsalRack(estira: false), final: movDorsalRack(estira: true)),
        Ejercicio(id: "standing-side-stretch", nombre: "Estiramiento lateral de pie", grupo: .core,
                  inicio: movLateralDePie(estira: false), final: movLateralDePie(estira: true)),
        Ejercicio(id: "upper-back-stretch", nombre: "Estiramiento de espalda alta", grupo: .espalda,
                  inicio: movEspaldaAlta(estira: false), final: movEspaldaAlta(estira: true)),
        Ejercicio(id: "child-pose", nombre: "Postura del niño", grupo: .espalda, foco: [.tronco, .brazos, .piernas],
                  inicio: movNino(abajo: false), final: movNino(abajo: true)),
        Ejercicio(id: "cat-cow", nombre: "Gato-vaca", grupo: .espalda, foco: [.tronco, .brazos, .piernas],
                  inicio: movGatoVaca(gato: true), final: movGatoVaca(gato: false)),
        Ejercicio(id: "thread-the-needle", nombre: "Rotación torácica en cuatro puntos", grupo: .espalda,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movHiloAguja(abajo: false), final: movHiloAguja(abajo: true)),
        Ejercicio(id: "open-book", nombre: "Libro abierto", grupo: .espalda, foco: [.tronco, .brazos, .piernas],
                  inicio: movLibroAbierto(abierto: false), final: movLibroAbierto(abierto: true)),
        Ejercicio(id: "seated-spinal-twist", nombre: "Torsión de columna sentado", grupo: .espalda,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movTorsionSentado(gira: false), final: movTorsionSentado(gira: true)),
        Ejercicio(id: "lying-spinal-twist", nombre: "Torsión de espalda acostado", grupo: .espalda,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movTorsionAcostado(gira: false), final: movTorsionAcostado(gira: true)),
        Ejercicio(id: "knee-to-chest-stretch", nombre: "Rodilla al pecho acostado", grupo: .espalda,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movRodillaPechoAcostado(arriba: false), final: movRodillaPechoAcostado(arriba: true)),
        Ejercicio(id: "cobra-stretch", nombre: "Estiramiento de abdomen en cobra", grupo: .core,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movCobra(arriba: false), final: movCobra(arriba: true)),
        Ejercicio(id: "bench-thoracic-stretch", nombre: "Estiramiento de dorsal en banco", grupo: .espalda,
                  foco: [.tronco, .brazos, .muslos],
                  inicio: movToracicaBanco(abajo: false), final: movToracicaBanco(abajo: true)),
        Ejercicio(id: "foam-roller-thoracic-extension", nombre: "Movilidad torácica en rodillo", grupo: .espalda,
                  foco: [.tronco, .brazos, .carga],
                  inicio: movToracicaRodillo(atras: false), final: movToracicaRodillo(atras: true)),
        Ejercicio(id: "standing-torso-rotation", nombre: "Rotaciones de tronco de pie", grupo: .core,
                  inicio: movRotacionTronco(derecha: true), final: movRotacionTronco(derecha: false)),
        Ejercicio(id: "standing-windmill", nombre: "Molino de pie", grupo: .core,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movMolinoDePie(abajo: false), final: movMolinoDePie(abajo: true)),
        Ejercicio(id: "scorpion-stretch", nombre: "Escorpión boca abajo", grupo: .espalda,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movEscorpion(cruza: false), final: movEscorpion(cruza: true)),
        // Cadera y glúteo
        Ejercicio(id: "kneeling-hip-flexor-stretch", nombre: "Estiramiento de flexor de cadera de rodillas", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movFlexorCadera(estira: false), final: movFlexorCadera(estira: true)),
        Ejercicio(id: "pigeon-stretch", nombre: "Estiramiento de paloma", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: movPaloma(abajo: false), final: movPaloma(abajo: true)),
        Ejercicio(id: "figure-four-stretch", nombre: "Estiramiento de glúteo acostado", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movFiguraCuatro(jala: false), final: movFiguraCuatro(jala: true)),
        Ejercicio(id: "seated-glute-stretch", nombre: "Estiramiento de glúteo sentado", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movGluteoSentado(adelante: false), final: movGluteoSentado(adelante: true)),
        Ejercicio(id: "standing-figure-four-stretch", nombre: "Estiramiento de glúteo de pie", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movGluteoDePie(abajo: false), final: movGluteoDePie(abajo: true)),
        Ejercicio(id: "hip-90-90", nombre: "Movilidad de cadera 90/90", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: mov9090(adelante: false), final: mov9090(adelante: true)),
        Ejercicio(id: "standing-hip-opener", nombre: "Apertura de cadera de pie", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movAperturaCadera(abierta: false), final: movAperturaCadera(abierta: true)),
        Ejercicio(id: "standing-knee-hug", nombre: "Rodilla al pecho de pie", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movRodillaPechoDePie(arriba: false), final: movRodillaPechoDePie(arriba: true)),
        Ejercicio(id: "it-band-stretch", nombre: "Estiramiento de banda iliotibial de pie", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movBandaIT(estira: false), final: movBandaIT(estira: true)),
        // Muslo
        Ejercicio(id: "standing-quad-stretch", nombre: "Estiramiento de cuádriceps de pie", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movCuadricepsDePie(estira: false), final: movCuadricepsDePie(estira: true)),
        Ejercicio(id: "kneeling-quad-stretch", nombre: "Estiramiento de cuádriceps de rodillas", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movCuadricepsRodillas(estira: false), final: movCuadricepsRodillas(estira: true)),
        Ejercicio(id: "side-lying-quad-stretch", nombre: "Estiramiento de cuádriceps acostado de lado", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movCuadricepsDeLado(estira: false), final: movCuadricepsDeLado(estira: true)),
        Ejercicio(id: "couch-stretch", nombre: "Estiramiento de cuádriceps en banco", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movCuadricepsBanco(arriba: false), final: movCuadricepsBanco(arriba: true)),
        Ejercicio(id: "standing-hamstring-stretch", nombre: "Estiramiento de femoral con el pie en banco", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movFemoralBanco(abajo: false), final: movFemoralBanco(abajo: true)),
        Ejercicio(id: "seated-hamstring-stretch", nombre: "Estiramiento de femoral sentado", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movFemoralSentado(abajo: false), final: movFemoralSentado(abajo: true)),
        Ejercicio(id: "band-hamstring-stretch", nombre: "Estiramiento de femoral acostado con banda", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: movFemoralBanda(arriba: false), final: movFemoralBanda(arriba: true)),
        Ejercicio(id: "half-kneeling-hamstring-stretch", nombre: "Estiramiento de femoral de rodillas", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movFemoralRodillas(atras: false), final: movFemoralRodillas(atras: true)),
        Ejercicio(id: "butterfly-stretch", nombre: "Estiramiento de mariposa", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: movMariposa(adelante: false), final: movMariposa(adelante: true)),
        Ejercicio(id: "frog-stretch", nombre: "Estiramiento de rana", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: movRana(atras: false), final: movRana(atras: true)),
        Ejercicio(id: "standing-adductor-stretch", nombre: "Estiramiento de aductor de pie", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movAductorDePie(estira: false), final: movAductorDePie(estira: true)),
        Ejercicio(id: "straddle-stretch", nombre: "Estiramiento de aductores sentado", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movPiernasAbiertas(adelante: false), final: movPiernasAbiertas(adelante: true)),
        Ejercicio(id: "adductor-rock-back", nombre: "Estiramiento de aductor en cuatro puntos", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movAductorCuatro(atras: false), final: movAductorCuatro(atras: true)),
        // Pantorrilla y tobillo
        Ejercicio(id: "wall-calf-stretch", nombre: "Estiramiento de pantorrilla en la pared", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movPantorrillaPared(estira: false, rodilla: false),
                  final: movPantorrillaPared(estira: true, rodilla: false)),
        Ejercicio(id: "wall-soleus-stretch", nombre: "Estiramiento de sóleo en la pared", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movPantorrillaPared(estira: false, rodilla: true),
                  final: movPantorrillaPared(estira: true, rodilla: true)),
        Ejercicio(id: "step-calf-stretch", nombre: "Estiramiento de pantorrilla en escalón", grupo: .pierna,
                  foco: [.piernas],
                  inicio: movPantorrillaEscalon(abajo: false), final: movPantorrillaEscalon(abajo: true)),
        Ejercicio(id: "band-calf-stretch", nombre: "Estiramiento de pantorrilla sentado con banda", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas, .carga],
                  inicio: movPantorrillaBanda(jala: false), final: movPantorrillaBanda(jala: true)),
        Ejercicio(id: "ankle-mobility", nombre: "Movilidad de tobillo de rodillas", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movTobillo(adelante: false), final: movTobillo(adelante: true)),
        Ejercicio(id: "kneeling-shin-stretch", nombre: "Estiramiento de tibial de rodillas", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movTibialRodillas(atras: false), final: movTibialRodillas(atras: true)),
        // Calentamiento dinámico
        Ejercicio(id: "worlds-greatest-stretch", nombre: "El mejor estiramiento del mundo", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movMejorEstiramiento(arriba: false), final: movMejorEstiramiento(arriba: true)),
        Ejercicio(id: "spiderman-lunge", nombre: "Zancadas Spiderman", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: movSpiderman(adelante: false), final: movSpiderman(adelante: true)),
        Ejercicio(id: "lunge-with-twist", nombre: "Zancadas con giro", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: movZancadaGiro(abajo: false), final: movZancadaGiro(abajo: true)),
        Ejercicio(id: "inchworm", nombre: "Caminata de gusano", grupo: .core, foco: [.tronco, .brazos, .piernas],
                  inicio: movGusano(plancha: false), final: movGusano(plancha: true)),
        Ejercicio(id: "downward-dog", nombre: "Perro boca abajo", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: movPerro(arriba: false), final: movPerro(arriba: true)),
        Ejercicio(id: "leg-swing-front", nombre: "Balanceo de pierna al frente", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movBalanceoFrente(adelante: false), final: movBalanceoFrente(adelante: true)),
        Ejercicio(id: "leg-swing-side", nombre: "Balanceo de pierna lateral", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movBalanceoLado(afuera: false), final: movBalanceoLado(afuera: true)),
        Ejercicio(id: "frankenstein-walk", nombre: "Patadas al frente caminando", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movPatadaFrente(arriba: false), final: movPatadaFrente(arriba: true)),
        Ejercicio(id: "deep-squat-hold", nombre: "Sentadilla profunda sostenida", grupo: .pierna,
                  foco: [.tronco, .brazos, .piernas],
                  inicio: movSentadillaProfunda(abajo: false), final: movSentadillaProfunda(abajo: true)),
        Ejercicio(id: "carioca", nombre: "Carioca", grupo: .pierna, foco: [.tronco, .brazos, .piernas],
                  inicio: movCarioca(cruzaAdelante: true), final: movCarioca(cruzaAdelante: false)),
    ]

    // MARK: - Bases

    /// Media rodilla: el pie derecho adelante plantado y la rodilla izquierda en el piso.
    static func movMediaRodilla(_ m: inout Maniqui, x: Float = 0, alto: Float = 0.55, inclinacion: Float = 0,
                                adelante: Float = 0.46, cuello: Float = 0) {
        m.tronco(cadera: [x, alto, 0], inclinacion: inclinacion, cuello: cuello)
        m.pierna(.derecho, .objetivo([x + adelante, Proporciones.tobillo, 0.13], polo: [1, 0.2, 0.1]), pie: .plano(abierto: 6))
        m.pierna(.izquierdo, .objetivo([x - 0.44, 0.09, -0.12], polo: [0.4, -1, 0]), pie: .angulo(40))
    }

    /// Cuatro puntos con la columna a elección (`lumbar`/`toracica`) y las manos bajo los hombros.
    static func movCuatro(_ m: inout Maniqui, x: Float = -0.25, alto: Float = 0.53, inclinacion: Float = 86,
                          lumbar: Float = 0, toracica: Float = 0, cuello: Float = -10, manos: Float = 0.02) {
        m.tronco(cadera: [x, alto, 0], inclinacion: inclinacion, lumbar: lumbar, toracica: toracica, cuello: cuello)
        let muslo = m.punto(en: .musloD)
        m.piernas(.objetivo([muslo.x - 0.42, 0.055, 0.11], polo: [0.4, -1, 0]), pie: .angulo(35))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + manos, 0.035, 0.20], polo: [-1, 0.2, 0.3]), muneca: 0)
    }

    /// Sentado en el piso: la cadera a 0.10 sobre el piso.
    static func movSentadoPiso(_ m: inout Maniqui, inclinacion: Float = 0, lumbar: Float = 0, cuello: Float = 0) {
        m.tronco(cadera: [0, 0.11, 0], inclinacion: inclinacion, lumbar: lumbar, cuello: cuello)
    }

    static func movPiso(_ largo: Float = 1.9, x: Float = 0) -> Equipo {
        .caja(tam: [largo, 0.03, 0.80], centro: [x, 0.015, 0.0])
    }

    /// Un poste del rack o el marco de una puerta, vertical.
    static func movPoste(_ p: V3, alto: Float = 1.9) -> [Equipo] {
        [.tubo(de: [p.x, 0, p.z], a: [p.x, alto, p.z], radio: 0.035), .caja(tam: [0.18, 0.02, 0.18], centro: [p.x, 0.01, p.z])]
    }

    /// Una pared delgada de frente (en X), angosta para no tapar la figura.
    static func movPared(x: Float, z: Float = 0, ancho: Float = 0.70) -> Equipo {
        .caja(tam: [0.06, 1.95, ancho], centro: [x, 0.975, z])
    }

    // MARK: - Cuello y hombro

    static func movCuelloLateral(estira: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(pies: 0.13)
        if estira {
            m[.cuello] = rotX(-38)
            m[.cabeza] = rotX(-18)
            let c = m.punto(en: .cabeza, [0, 0.10, 0.07])
            m.brazo(.izquierdo, .objetivo(c, polo: [0, 0.4, -1]))
        } else {
            m.brazo(.izquierdo, .angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        }
        m.brazo(.derecho, .angulos(flexion: 0, abduccion: 14, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: [])
    }

    static func movCuelloAdelante(estira: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(cuello: estira ? 38 : 0, pies: 0.13)
        if estira { m[.cabeza] = rotZ(-12) }
        let c = m.punto(en: .cabeza, [-0.07, 0.08, 0])
        m.brazos(.objetivo(c + [0, 0, 0.05], polo: [0.3, 0.2, 1]))
        return Fase(maniqui: m, equipo: [])
    }

    static func movCuelloCirculo(fase: Int) -> Fase {
        var m = Maniqui()
        m.dePie(cuello: fase == 0 ? 34 : -4, pies: 0.13)
        if fase == 1 { m[.cuello] = simd_normalize(m[.cuello] * rotX(30)); m[.cabeza] = rotX(12) }
        let cadera = m.punto(en: .cadera)
        m.brazos(.objetivo(cadera + [0.02, 0.10, 0.20], polo: [-0.6, -0.2, 1]))
        return Fase(maniqui: m, equipo: [])
    }

    static func movHombrosCirculo(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.encogidos = arriba ? 0.06 : 0
        m.dePie(toracica: arriba ? -8 : 16, cuello: arriba ? 0 : 10, pies: 0.13)
        m.brazos(.angulos(flexion: arriba ? -6 : 8, abduccion: 8, rotacion: 0, doblez: 8))
        return Fase(maniqui: m, equipo: [])
    }

    static func movCirculosBrazos(adelante: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(pies: 0.14)
        m.brazos(.angulos(flexion: adelante ? 30 : -18, abduccion: adelante ? 78 : 96, rotacion: 0, doblez: 2))
        return Fase(maniqui: m, equipo: [])
    }

    static func movBalanceoBrazos(cruzados: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(pies: 0.14)
        if cruzados {
            let h = m.punto(en: .hombroD)
            m.brazo(.derecho, .objetivo([h.x + 0.22, h.y - 0.06, -0.22], polo: [0, -1, 0]))
            m.brazo(.izquierdo, .objetivo([h.x + 0.16, h.y + 0.02, 0.20], polo: [0, -1, 0]))
        } else {
            m.brazos(.angulos(flexion: -20, abduccion: 88, rotacion: 0, doblez: 4))
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movHombroCruzado(estira: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(pies: 0.13)
        let h = m.punto(en: .hombroD)
        if estira {
            m.brazo(.derecho, .objetivo([h.x + 0.20, h.y - 0.04, -0.42], polo: [0, -1, 0]))
            let codo = m.punto(en: .codoD)
            m.brazo(.izquierdo, .objetivo(codo + [0.07, -0.02, 0.0], polo: [-0.2, -1, -0.6]))
        } else {
            m.brazo(.derecho, .angulos(flexion: 88, abduccion: 4, rotacion: 0, doblez: 2))
            m.brazo(.izquierdo, .angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movDislocaciones(atras: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(pies: 0.14)
        let h = m.punto(en: .hombroD)
        let mano: V3 = atras ? [h.x - 0.16, h.y + 0.52, 0.62] : [h.x + 0.40, h.y - 0.50, 0.50]
        m.brazos(.objetivo(mano, polo: [0, -1, 0.3]))
        return Fase(maniqui: m, equipo: [.banda(puntos: [m.palma(.derecho), m.palma(.izquierdo)], radio: 0.012)])
    }

    static func movDeslizamientoPared(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: -0.05, pies: 0.14, adelante: 0.10)
        let h = m.punto(en: .hombroD)
        let mano: V3 = arriba ? [h.x - 0.06, h.y + 0.58, h.z + 0.26] : [h.x - 0.06, h.y + 0.20, h.z + 0.36]
        m.brazos(.objetivo(mano, polo: [-0.2, -1, 0.6]))
        return Fase(maniqui: m, equipo: [movPared(x: -0.22, ancho: 0.95)])
    }

    /// Acostado sobre el lado izquierdo; el brazo de abajo al frente con el codo a 90° y la mano hacia arriba;
    /// la otra mano lo empuja hacia el piso.
    static func movDurmiente(estira: Bool) -> Fase {
        var m = Maniqui()
        deLadoEnElPiso(&m)
        m.pierna(.izquierdo, .angulos(flexion: 40, abduccion: 0, doblez: 70), pie: .angulo(0))
        m.pierna(.derecho, .angulos(flexion: 46, abduccion: 0, doblez: 76), pie: .angulo(0))
        let hI = m.punto(en: .hombroI)
        let codo = hI + [0.0, 0.0, 0.29]
        let mano: V3 = estira ? codo + [0.20, -0.08, 0.10] : codo + [0.0, 0.25, 0.0]
        m.brazo(.izquierdo, .objetivo(mano, polo: [0, 0, 1]))
        m.brazo(.derecho, .objetivo(m.palma(.izquierdo) + [0, 0.07, 0.02], polo: [0, 1, 0.6]))
        return Fase(maniqui: m, equipo: [movPiso(1.6, x: -0.10)])
    }

    // MARK: - Pecho y brazos

    static func movPechoMarco(estira: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(x: estira ? 0.08 : -0.02, pies: 0.13, adelante: estira ? 0.10 : 0)
        let h = m.punto(en: .hombroD)
        let poste = V3(estira ? h.x - 0.16 : h.x + 0.02, 0, h.z + 0.34)
        m.brazo(.derecho, .objetivo([poste.x + 0.0, h.y + 0.26, poste.z - 0.05], polo: [0, -1, 0.2]))
        m.brazo(.izquierdo, .angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: movPoste(poste, alto: 2.05))
    }

    static func movPechoManosAtras(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(toracica: arriba ? -8 : 0, cuello: arriba ? -6 : 0, pies: 0.13)
        let c = m.punto(en: .cadera)
        let mano: V3 = arriba ? c + [-0.42, 0.10, 0.03] : c + [-0.20, -0.04, 0.03]
        m.brazos(.objetivo(mano, polo: [0.2, -0.2, 1]))
        return Fase(maniqui: m, equipo: [])
    }

    static func movTricepsArriba(estira: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(pies: 0.13)
        if estira {
            m.brazo(.derecho, .angulos(flexion: 165, abduccion: 4, rotacion: 0, doblez: 150))
            let codo = m.punto(en: .codoD)
            m.brazo(.izquierdo, .objetivo(codo + [0.02, 0.03, -0.02], polo: [0.4, 0.2, -1]))
        } else {
            m.brazo(.derecho, .angulos(flexion: 172, abduccion: 6, rotacion: 0, doblez: 4))
            m.brazo(.izquierdo, .angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movBicepsPared(estira: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(pies: 0.13, giro: estira ? -18 : 0)
        let h = m.punto(en: .hombroD)
        let pared = V3(-0.40, 0, 0.62)
        m.brazo(.derecho, .objetivo([pared.x + 0.02, h.y - 0.02, pared.z - 0.05], polo: [0, -1, 0]))
        m.brazo(.izquierdo, .angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: [.caja(tam: [0.90, 1.95, 0.05], centro: [pared.x, 0.975, pared.z + 0.02])])
    }

    static func movMuneca(estira: Bool, flexores: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(pies: 0.13)
        let w: Float = estira ? (flexores ? -72 : 72) : 0
        m.brazo(.derecho, .angulos(flexion: 88, abduccion: 4, rotacion: 0, doblez: 2), muneca: w)
        if flexores { m.girarPalma(.derecho, 0) } else { m.girarPalma(.derecho, 0) }
        if estira {
            let dedos = m.punto(en: .munecaD, [0, -0.13, 0])
            m.brazo(.izquierdo, .objetivo(dedos + [0.04, 0, -0.03], polo: [-0.3, -1, -0.5]))
        } else {
            m.brazo(.izquierdo, .angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movMunecasCuatroPuntos(adelante: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [adelante ? -0.14 : -0.32, 0.53, 0], inclinacion: adelante ? 80 : 92, cuello: -10)
        let muslo = m.punto(en: .musloD)
        m.piernas(.objetivo([muslo.x - 0.42, 0.055, 0.11], polo: [0.4, -1, 0]), pie: .angulo(35))
        m.brazos(.objetivo([0.24, 0.035, 0.20], polo: [-1, 0.2, 0.3]), muneca: 0)
        return Fase(maniqui: m, equipo: [])
    }

    // MARK: - Espalda y tronco

    static func movDorsalRack(estira: Bool) -> Fase {
        var m = Maniqui()
        if estira {
            m.bisagra(inclinacion: 82, rodillas: 0.35, cuello: -2)
        } else {
            m.bisagra(inclinacion: 30, rodillas: 0.1)
        }
        let poste = V3(0.72, 0, 0)
        m.brazos(.objetivo([poste.x - 0.04, estira ? 0.92 : 1.12, 0.05], polo: [0, -1, 0.4]))
        return Fase(maniqui: m, equipo: movPoste(poste, alto: 2.1))
    }

    static func movLateralDePie(estira: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(pies: 0.15)
        if estira { m.inclinarDeLado(lumbar: -12, toracica: -20) }
        m.brazos(.angulos(flexion: 172, abduccion: 8, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: [])
    }

    static func movEspaldaAlta(estira: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(toracica: estira ? 26 : 0, cuello: estira ? 26 : 0, pies: 0.13, rodillas: estira ? 0.04 : 0)
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.52, h.y - 0.06, 0.03], polo: [0, -1, 0.3]))
        return Fase(maniqui: m, equipo: [])
    }

    static func movNino(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.36, 0.29, 0], inclinacion: 100, lumbar: 8, toracica: 4, cuello: -4)
            let c = m.punto(en: .cadera)
            m.piernas(.objetivo([c.x - 0.05, 0.07, 0.10], polo: [1, 0, 0.1]), pie: .angulo(40))
            let h = m.punto(en: .hombroD)
            m.brazos(.objetivo([h.x + 0.50, 0.035, 0.20], polo: [0, 1, 0]), muneca: 20)
        } else {
            movCuatro(&m)
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movGatoVaca(gato: Bool) -> Fase {
        var m = Maniqui()
        if gato {
            movCuatro(&m, lumbar: 16, toracica: 18, cuello: 30)
        } else {
            movCuatro(&m, lumbar: -16, toracica: -10, cuello: -34)
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movHiloAguja(abajo: Bool) -> Fase {
        var m = Maniqui()
        movCuatro(&m)
        if abajo {
            m.torcer(lumbar: -10, toracica: -34)
            let hI = m.punto(en: .hombroI)
            m.brazo(.izquierdo, .objetivo([hI.x + 0.02, 0.035, -0.20], polo: [-1, 0.2, -0.3]))
            let hD = m.punto(en: .hombroD)
            m.brazo(.derecho, .objetivo([hD.x + 0.02, 0.05, -0.55], polo: [0, 1, 0]))
        } else {
            m.torcer(lumbar: 10, toracica: 30)
            let hI = m.punto(en: .hombroI)
            m.brazo(.izquierdo, .objetivo([hI.x + 0.02, 0.035, -0.20], polo: [-1, 0.2, -0.3]))
            let hD = m.punto(en: .hombroD)
            m.brazo(.derecho, .objetivo(hD + [0.02, 0.55, 0.18], polo: [-1, 0, 0]))
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movLibroAbierto(abierto: Bool) -> Fase {
        var m = Maniqui()
        deLadoEnElPiso(&m)
        m.pierna(.izquierdo, .angulos(flexion: 80, abduccion: 0, doblez: 90), pie: .angulo(0))
        m.pierna(.derecho, .angulos(flexion: 84, abduccion: 0, doblez: 90), pie: .angulo(0))
        if abierto { m.torcer(lumbar: 0, toracica: -60) }
        let hI = m.punto(en: .hombroI)
        m.brazo(.izquierdo, .objetivo([hI.x + 0.02, 0.06, hI.z + 0.56], polo: [0, 1, 0]))
        let hD = m.punto(en: .hombroD)
        let mano: V3 = abierto ? [hD.x + 0.02, 0.10, hD.z - 0.52] : [hI.x + 0.02, 0.14, hI.z + 0.54]
        m.brazo(.derecho, .objetivo(mano, polo: [0, 1, 0]))
        return Fase(maniqui: m, equipo: [movPiso(1.6, x: -0.10)])
    }

    static func movTorsionSentado(gira: Bool) -> Fase {
        var m = Maniqui()
        movSentadoPiso(&m, inclinacion: 2)
        m.pierna(.izquierdo, .angulos(flexion: 88, abduccion: 4, doblez: 2), pie: .angulo(-6))
        m.pierna(.derecho, .objetivo([0.34, Proporciones.tobillo, -0.16], polo: [0.6, 1, 0.3]), pie: .plano(abierto: 0))
        if gira { m.torcer(lumbar: 14, toracica: 30) }
        let rodilla = m.punto(en: .rodillaD)
        m.brazo(.izquierdo, .objetivo(rodilla + [0.02, -0.02, 0.10], polo: [0, -1, -0.4]))
        m.brazo(.derecho, .objetivo([-0.26, 0.04, gira ? 0.10 : 0.24], polo: [-0.2, 0.4, 1]))
        return Fase(maniqui: m, equipo: [])
    }

    static func movTorsionAcostado(gira: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, cuello: 4)
        let a: Float = gira ? 62 : 0
        m.pierna(.derecho, .angulos(flexion: 70, abduccion: 2 - a, doblez: 90), pie: .angulo(14))
        m.pierna(.izquierdo, .angulos(flexion: 70, abduccion: 2 + a, doblez: 90), pie: .angulo(14))
        let h = m.punto(en: .hombroD)
        m.brazo(.derecho, .objetivo([h.x + 0.04, 0.04, h.z + 0.62], polo: [0, 1, 0]))
        m.brazo(.izquierdo, .objetivo([h.x + 0.04, 0.04, -h.z - 0.62], polo: [0, 1, 0]))
        return Fase(maniqui: m, equipo: [], giro: -55)
    }

    static func movRodillaPechoAcostado(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, cuello: arriba ? 10 : 2)
        m.pierna(.izquierdo, .angulos(flexion: -2, abduccion: 3, doblez: 4), pie: .angulo(20))
        if arriba {
            m.pierna(.derecho, .angulos(flexion: 128, abduccion: 6, doblez: 130), pie: .angulo(10))
        } else {
            m.pierna(.derecho, .objetivo([0.42, Proporciones.tobillo, 0.13], polo: [0.2, 1, 0.2]), pie: .plano(abierto: 6))
        }
        let r = m.punto(en: .rodillaD)
        let t = m.punto(en: .tobilloD)
        let agarre = r + simd_normalize(t - r) * 0.08
        if arriba {
            m.brazos(.objetivo(agarre, polo: [0, 0.3, 1]))
        } else {
            m.brazos(.objetivo([0.10, 0.04, 0.26], polo: [0, 1, 0.3]))
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movCobra(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.10, 0], inclinacion: 90, lumbar: arriba ? -34 : 0, toracica: arriba ? -22 : 0,
                 cuello: arriba ? 0 : -16)
        let h = m.punto(en: .hombroD)
        if arriba {
            m.brazos(.objetivo([h.x + 0.06, 0.035, 0.22], polo: [-1, 0, 0.3]), muneca: Maniqui.munecaEnElPiso)
        } else {
            m.brazos(.objetivo([h.x + 0.10, 0.035, 0.24], polo: [-1, 0.6, 0.6]), muneca: Maniqui.munecaEnElPiso)
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movToracicaBanco(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.20, 0.53, 0], inclinacion: abajo ? 98 : 70, lumbar: abajo ? -6 : 0,
                 toracica: abajo ? -16 : 0, cuello: abajo ? 6 : -8)
        let muslo = m.punto(en: .musloD)
        m.piernas(.objetivo([muslo.x - 0.42, 0.055, 0.12], polo: [0.4, -1, 0]), pie: .angulo(35))
        let nuca = m.punto(en: .cabeza, [-0.06, 0.06, 0])
        m.brazos(.objetivo(nuca + m.direccion(en: .torax, [0, 0, 0.05]), polo: m.direccion(en: .torax, [0.2, 1, 0.5])))
        return Fase(maniqui: m, equipo: [.banco(desde: 0.26, hasta: 1.05, altura: 0.42)])
    }

    static func movToracicaRodillo(atras: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0.05, 0.108, 0], inclinacion: atras ? -86 : -72, toracica: atras ? -24 : 6,
                 cuello: atras ? -6 : 18)
        m.piernas(.objetivo([0.48, Proporciones.tobillo, 0.14], polo: [0.2, 1, 0.2]), pie: .plano(abierto: 6))
        let nuca = m.punto(en: .cabeza, [-0.06, 0.06, 0])
        m.brazos(.objetivo(nuca + m.direccion(en: .torax, [0, 0, 0.05]), polo: m.direccion(en: .torax, [0.3, 1, 0.6])))
        let espalda = m.punto(en: .torax, [-0.10, 0.06, 0])
        return Fase(maniqui: m, equipo: [.rodillo(centro: [espalda.x, 0.075, 0], largo: 0.90, radio: 0.075)])
    }

    static func movRotacionTronco(derecha: Bool) -> Fase {
        var m = Maniqui()
        m.dePie(pies: 0.16)
        m.torcer(lumbar: derecha ? 16 : -16, toracica: derecha ? 30 : -30)
        m.brazos(.angulos(flexion: 30, abduccion: 70, rotacion: 0, doblez: 70))
        return Fase(maniqui: m, equipo: [])
    }

    static func movMolinoDePie(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.bisagra(inclinacion: 80, rodillas: 0.15, pies: 0.32)
            m.torcer(lumbar: 10, toracica: 30)
            let pieI = m.punto(en: .tobilloI)
            m.brazo(.derecho, .objetivo(pieI + [0.10, 0.04, 0], polo: [0, 0, 1]))
            let hI = m.punto(en: .hombroI)
            m.brazo(.izquierdo, .objetivo(hI + [0, 0.56, -0.10], polo: [1, 0, 0]))
        } else {
            m.dePie(pies: 0.32)
            m.brazos(.angulos(flexion: 0, abduccion: 88, rotacion: 0, doblez: 2))
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movEscorpion(cruza: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.10, 0], inclinacion: 90, cuello: -6)
        if cruza { m.torcer(lumbar: 30, toracica: 6) }
        let h = m.punto(en: .hombroD)
        m.brazo(.derecho, .objetivo([h.x - 0.04, 0.04, h.z + 0.60], polo: [0, 1, 0]))
        m.brazo(.izquierdo, .objetivo([h.x - 0.04, 0.04, -h.z - 0.60], polo: [0, 1, 0]))
        m.pierna(.izquierdo, .angulos(flexion: 0, abduccion: 4, doblez: 4), pie: .angulo(30))
        if cruza {
            m.pierna(.derecho, .objetivo([-0.40, 0.30, -0.55], polo: [-0.3, 1, 0.3]), pie: .angulo(20))
        } else {
            m.pierna(.derecho, .angulos(flexion: 0, abduccion: 4, doblez: 4), pie: .angulo(30))
        }
        return Fase(maniqui: m, equipo: [])
    }

    // MARK: - Cadera y glúteo

    static func movFlexorCadera(estira: Bool) -> Fase {
        var m = Maniqui()
        movMediaRodilla(&m, x: estira ? 0.08 : 0, alto: estira ? 0.50 : 0.55, inclinacion: estira ? -6 : 0,
                        adelante: estira ? 0.38 : 0.46)
        if estira {
            m.brazo(.izquierdo, .angulos(flexion: 172, abduccion: 4, rotacion: 0, doblez: 4))
            m.brazo(.derecho, .objetivo(m.punto(en: .cadera, [0.04, 0.12, 0.18]), polo: [-0.6, -0.2, 1]))
        } else {
            m.brazos(.objetivo(m.punto(en: .cadera, [0.04, 0.12, 0.18]), polo: [-0.6, -0.2, 1]))
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movPaloma(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.02, 0.22, 0], inclinacion: abajo ? 72 : 6, lumbar: abajo ? 8 : 0, cuello: abajo ? -10 : 0)
        m.pierna(.derecho, .objetivo([0.24, 0.08, -0.18], polo: [0.6, 0.1, 1]), pie: .angulo(0))
        m.pierna(.izquierdo, .objetivo([-0.84, 0.07, -0.12], polo: [0, -1, 0]), pie: .angulo(40))
        let h = m.punto(en: .hombroD)
        if abajo {
            m.brazos(.objetivo([h.x + 0.36, 0.035, 0.20], polo: [-0.4, 0.4, 0.4]), muneca: 20)
        } else {
            m.brazos(.objetivo([0.24, 0.035, 0.28], polo: [-1, 0.3, 0.3]), muneca: Maniqui.munecaEnElPiso)
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movFiguraCuatro(jala: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, cuello: jala ? 10 : 4)
        if jala {
            m.pierna(.izquierdo, .angulos(flexion: 88, abduccion: 2, doblez: 92), pie: .angulo(10))
        } else {
            m.pierna(.izquierdo, .objetivo([0.44, Proporciones.tobillo, -0.13], polo: [0.2, 1, -0.2]), pie: .plano(abierto: 6))
        }
        let rI = m.punto(en: .rodillaI)
        m.pierna(.derecho, .objetivo(rI + [0.0, 0.07, 0.06], polo: [0.3, 0.2, 1]), pie: .angulo(0))
        if jala {
            let muslo = (m.punto(en: .musloI) + rI) / 2
            m.brazos(.objetivo(muslo + [0, 0.04, 0], polo: [0, 0.3, 1]))
        } else {
            m.brazos(.objetivo([0.10, 0.04, 0.26], polo: [0, 1, 0.3]))
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movGluteoSentado(adelante: Bool) -> Fase {
        var m = Maniqui()
        m.sentado(asiento: [0, 0.44, 0], respaldo: adelante ? -30 : -2, lumbar: adelante ? 4 : 0, cuello: adelante ? -10 : 0)
        m.pierna(.izquierdo, .objetivo([0.46, Proporciones.tobillo, -0.17], polo: [1, 0.4, -0.3]), pie: .plano(abierto: 8))
        let rI = m.punto(en: .rodillaI)
        m.pierna(.derecho, .objetivo(rI + [0.0, 0.08, 0.05], polo: [0.3, 0.3, 1]), pie: .angulo(0))
        let rD = m.punto(en: .rodillaD)
        let tD = m.punto(en: .tobilloD)
        m.brazo(.derecho, .objetivo(rD + [0, 0.05, 0], polo: [-0.2, -1, 0.5]))
        m.brazo(.izquierdo, .objetivo(tD + [0, 0.05, 0], polo: [-0.2, -1, -0.5]))
        return Fase(maniqui: m, equipo: [.banco(desde: -0.40, hasta: 0.25, altura: 0.44)])
    }

    static func movGluteoDePie(abajo: Bool) -> Fase {
        var m = Maniqui()
        let baja: Float = abajo ? 0.24 : 0.06
        m.tronco(cadera: [abajo ? -0.20 : -0.05, Maniqui.alturaCaderaDePie - baja, 0], inclinacion: abajo ? 34 : 6)
        m.pierna(.izquierdo, .objetivo([0, Proporciones.tobillo, -0.10], polo: [1, 0, -0.1]), pie: .plano(abierto: 6))
        let rI = m.punto(en: .rodillaI)
        m.pierna(.derecho, .objetivo(rI + [0.04, 0.08, 0.05], polo: [0.3, 0.3, 1]), pie: .angulo(0))
        m.brazos(.angulos(flexion: 80, abduccion: 10, rotacion: 0, doblez: 10))
        return Fase(maniqui: m, equipo: [])
    }

    static func mov9090(adelante: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.12, 0], inclinacion: adelante ? 34 : 0, lumbar: adelante ? 4 : 0, cuello: adelante ? -10 : 0)
        m.pierna(.derecho, .objetivo([0.36, 0.07, -0.16], polo: [0.5, 0.2, 1]), pie: .angulo(0))
        m.pierna(.izquierdo, .objetivo([-0.40, 0.07, -0.42], polo: [0.2, 0.2, -1]), pie: .angulo(30))
        if adelante {
            let h = m.punto(en: .hombroD)
            m.brazos(.objetivo([h.x + 0.24, 0.035, 0.22], polo: [-1, 0.3, 0.3]), muneca: Maniqui.munecaEnElPiso)
        } else {
            m.brazos(.objetivo([-0.04, 0.035, 0.30], polo: [-1, 0.2, 0.4]), muneca: Maniqui.munecaEnElPiso)
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movAperturaCadera(abierta: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.02, Maniqui.alturaCaderaDePie - 0.02, 0], inclinacion: 2)
        m.pierna(.izquierdo, .objetivo([0, Proporciones.tobillo, -0.10], polo: [1, 0, -0.1]), pie: .plano(abierto: 6))
        m.pierna(.derecho, .angulos(flexion: abierta ? 70 : 90, abduccion: abierta ? 68 : 6, rotacion: abierta ? -20 : 0,
                                    doblez: 95), pie: .angulo(0))
        m.brazos(.objetivo(m.punto(en: .cadera, [0.02, 0.10, 0.20]), polo: [-0.6, -0.2, 1]))
        return Fase(maniqui: m, equipo: [])
    }

    static func movRodillaPechoDePie(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.02, Maniqui.alturaCaderaDePie, 0], inclinacion: 2)
        m.pierna(.izquierdo, .objetivo([0, Proporciones.tobillo, -0.10], polo: [1, 0, -0.1]), pie: .plano(abierto: 6))
        if arriba {
            m.pierna(.derecho, .angulos(flexion: 120, abduccion: 4, doblez: 125), pie: .angulo(10))
            let r = m.punto(en: .rodillaD), t = m.punto(en: .tobilloD)
            m.brazos(.objetivo(r + simd_normalize(t - r) * 0.10 + [0.02, 0, 0], polo: [0, -0.4, 1]))
        } else {
            m.pierna(.derecho, .objetivo([0, Proporciones.tobillo, 0.10], polo: [1, 0, 0.1]), pie: .plano(abierto: 6))
            m.brazos(.angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movBandaIT(estira: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.01, Maniqui.alturaCaderaDePie - 0.02, estira ? 0.08 : 0], inclinacion: 2)
        m.pierna(.izquierdo, .objetivo([0.04, Proporciones.tobillo, -0.06], polo: [1, 0, 0]), pie: .plano(abierto: 4))
        m.pierna(.derecho, .objetivo([-0.10, Proporciones.tobillo, -0.22], polo: [1, 0, 0.2]), pie: .plano(abierto: 4))
        if estira { m.inclinarDeLado(lumbar: -12, toracica: -18) }
        m.brazo(.derecho, .angulos(flexion: 170, abduccion: 10, rotacion: 0, doblez: 6))
        m.brazo(.izquierdo, .objetivo(m.punto(en: .cadera, [0.02, 0.10, -0.20]), polo: [-0.6, -0.2, -1]))
        return Fase(maniqui: m, equipo: [])
    }

    // MARK: - Muslo

    static func movCuadricepsDePie(estira: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.02, Maniqui.alturaCaderaDePie - 0.02, 0], inclinacion: 2)
        m.pierna(.izquierdo, .objetivo([0, Proporciones.tobillo, -0.10], polo: [1, 0, -0.1]), pie: .plano(abierto: 6))
        if estira {
            m.pierna(.derecho, .angulos(flexion: -8, abduccion: 2, doblez: 150), pie: .angulo(40))
            m.brazo(.derecho, .objetivo(m.punto(en: .tobilloD, [0, 0, 0.04]), polo: [0, 1, 0.5]))
            m.brazo(.izquierdo, .angulos(flexion: 20, abduccion: 60, rotacion: 0, doblez: 6))
        } else {
            m.pierna(.derecho, .objetivo([0, Proporciones.tobillo, 0.10], polo: [1, 0, 0.1]), pie: .plano(abierto: 6))
            m.brazos(.angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movCuadricepsRodillas(estira: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [estira ? 0.06 : 0, estira ? 0.52 : 0.55, 0], inclinacion: estira ? -4 : 2)
        m.pierna(.derecho, .objetivo([0.46, Proporciones.tobillo, 0.13], polo: [1, 0.2, 0.1]), pie: .plano(abierto: 6))
        if estira {
            m.pierna(.izquierdo, .objetivo([-0.20, 0.42, -0.12], polo: [0.4, -1, 0]), pie: .angulo(40))
            m.brazo(.izquierdo, .objetivo(m.punto(en: .tobilloI, [0, 0, -0.04]), polo: [0, 1, -0.5]))
        } else {
            m.pierna(.izquierdo, .objetivo([-0.44, 0.09, -0.12], polo: [0.4, -1, 0]), pie: .angulo(40))
            m.brazo(.izquierdo, .objetivo(m.punto(en: .cadera, [0.04, 0.12, -0.18]), polo: [-0.6, -0.2, -1]))
        }
        let r = m.punto(en: .rodillaD)
        m.brazo(.derecho, .objetivo(r + [0, 0.06, 0], polo: [-0.3, -1, 0.5]))
        return Fase(maniqui: m, equipo: [])
    }

    static func movCuadricepsDeLado(estira: Bool) -> Fase {
        var m = Maniqui()
        deLadoEnElPiso(&m)
        m.pierna(.izquierdo, .angulos(flexion: 30, abduccion: 0, doblez: 60), pie: .angulo(0))
        if estira {
            m.pierna(.derecho, .angulos(flexion: -12, abduccion: 4, doblez: 145), pie: .angulo(40))
            m.brazo(.derecho, .objetivo(m.punto(en: .tobilloD, [0, 0, 0.04]), polo: [0, 1, 0.5]))
        } else {
            m.pierna(.derecho, .angulos(flexion: 4, abduccion: 4, doblez: 6), pie: .angulo(10))
        }
        return Fase(maniqui: m, equipo: [movPiso(1.9, x: -0.30)])
    }

    static func movCuadricepsBanco(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [arriba ? -0.10 : -0.02, 0.55, 0], inclinacion: arriba ? -2 : 34, cuello: arriba ? 0 : -14)
        m.pierna(.derecho, .objetivo([0.40, Proporciones.tobillo, 0.13], polo: [1, 0.2, 0.1]), pie: .plano(abierto: 6))
        m.pierna(.izquierdo, .objetivo([-0.42, 0.49, -0.12], polo: [0.6, -1, 0]), pie: .angulo(40))
        let r = m.punto(en: .rodillaD)
        m.brazos(.objetivo(r + [0, 0.06, -0.02], polo: [-0.3, -1, 0.5]))
        return Fase(maniqui: m, equipo: [.banco(desde: -1.10, hasta: -0.36, altura: 0.44)])
    }

    static func movFemoralBanco(abajo: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.30, 0.92, 0], inclinacion: abajo ? 46 : 8, cuello: abajo ? -14 : 0)
        m.pierna(.izquierdo, .objetivo([-0.30, Proporciones.tobillo, -0.12], polo: [1, 0, -0.1]), pie: .plano(abierto: 6))
        m.pierna(.derecho, .objetivo([0.50, 0.50, 0.10], polo: [0, 1, 0.1]), pie: .angulo(-10))
        let r = m.punto(en: .rodillaD), t = m.punto(en: .tobilloD)
        let mano = abajo ? r + (t - r) * 0.5 : m.punto(en: .musloD) + (r - m.punto(en: .musloD)) * 0.6
        m.brazos(.objetivo(mano + [0, 0.05, 0], polo: [-0.3, -1, 0.5]))
        return Fase(maniqui: m, equipo: [.banco(desde: 0.35, hasta: 1.10, altura: 0.44)])
    }

    static func movFemoralSentado(abajo: Bool) -> Fase {
        var m = Maniqui()
        movSentadoPiso(&m, inclinacion: abajo ? 46 : 4, lumbar: abajo ? 12 : 0, cuello: abajo ? -4 : 0)
        m.piernas(.angulos(flexion: 90 + (abajo ? 46 : 4), abduccion: 4, doblez: 0), pie: .angulo(-10))
        let t = m.punto(en: .tobilloD)
        let mano: V3 = abajo ? [t.x + 0.06, 0.12, 0.12] : [t.x - 0.32, 0.12, 0.14]
        m.brazos(.objetivo(mano, polo: [-0.2, 1, 0.3]))
        return Fase(maniqui: m, equipo: [])
    }

    static func movFemoralBanda(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [0, 0.108, 0], inclinacion: -90, cuello: 6)
        m.pierna(.izquierdo, .angulos(flexion: -2, abduccion: 3, doblez: 4), pie: .angulo(20))
        m.pierna(.derecho, .angulos(flexion: arriba ? 84 : 48, abduccion: 4, doblez: 2), pie: .angulo(-8))
        let pie = m.punto(en: .tobilloD, [0.10, -0.05, 0])
        let h = m.punto(en: .hombroD)
        let medio = h + (pie - h) * 0.45
        m.brazos(.objetivo([medio.x, medio.y, 0.12], polo: [-0.2, -0.3, 1]))
        return Fase(maniqui: m, equipo: [.banda(puntos: [m.palma(.derecho), pie, m.palma(.izquierdo)], radio: 0.012)])
    }

    static func movFemoralRodillas(atras: Bool) -> Fase {
        var m = Maniqui()
        if atras {
            m.tronco(cadera: [-0.32, 0.55, 0], inclinacion: 40, cuello: -14)
            m.pierna(.derecho, .objetivo([0.42, Proporciones.tobillo + 0.02, 0.13], polo: [0, 1, 0.1]), pie: .angulo(-30))
            m.pierna(.izquierdo, .objetivo([-0.76, 0.09, -0.12], polo: [0.4, -1, 0]), pie: .angulo(40))
        } else {
            movMediaRodilla(&m)
        }
        let r = m.punto(en: .rodillaD)
        m.brazos(.objetivo(r + [atras ? 0.08 : 0, 0.06, 0], polo: [-0.3, -1, 0.5]))
        return Fase(maniqui: m, equipo: [])
    }

    static func movMariposa(adelante: Bool) -> Fase {
        var m = Maniqui()
        movSentadoPiso(&m, inclinacion: adelante ? 30 : 2, lumbar: adelante ? 8 : 0, cuello: adelante ? -6 : 0)
        m.piernas(.objetivo([0.30, 0.07, 0.04], polo: [0.4, 0.3, 1]), pie: .angulo(10))
        let t = m.punto(en: .tobilloD)
        m.brazos(.objetivo([t.x + 0.04, 0.10, 0.04], polo: [-0.2, -0.4, 1]))
        return Fase(maniqui: m, equipo: [])
    }

    static func movRana(atras: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [atras ? -0.30 : -0.20, 0.30, 0], inclinacion: atras ? 74 : 84, cuello: -8)
        let c = m.punto(en: .cadera)
        m.piernas(.objetivo([c.x - 0.38, 0.07, 0.46], polo: [0.2, -1, 0.4]), pie: .angulo(10))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + 0.24, 0.045, 0.13], polo: [-0.2, -1, 0.15]))
        return Fase(maniqui: m, equipo: [], giro: -50)
    }

    static func movAductorDePie(estira: Bool) -> Fase {
        var m = Maniqui()
        if estira {
            m.tronco(cadera: [-0.06, 0.70, 0.20], inclinacion: 18, cuello: -6)
            m.pierna(.derecho, .objetivo([0, Proporciones.tobillo, 0.48], polo: [1, 0.1, 0.6]), pie: .plano(abierto: 20))
            m.pierna(.izquierdo, .objetivo([0, Proporciones.tobillo, -0.52], polo: [1, 0.3, 0]), pie: .plano(abierto: 20))
        } else {
            m.dePie(pies: 0.50, abierto: 20)
        }
        let r = m.punto(en: .rodillaD)
        m.brazos(.objetivo(r + [0.04, 0.10, -0.04], polo: [-0.3, -1, 0.5]))
        return Fase(maniqui: m, equipo: [])
    }

    static func movPiernasAbiertas(adelante: Bool) -> Fase {
        var m = Maniqui()
        movSentadoPiso(&m, inclinacion: adelante ? 44 : 2, lumbar: adelante ? 10 : 0, cuello: adelante ? -10 : 0)
        let f: Float = 90 + (adelante ? 44 : 2)
        m.piernas(.angulos(flexion: f, abduccion: 42, doblez: 0), pie: .angulo(-10))
        let h = m.punto(en: .hombroD)
        let mano: V3 = adelante ? [h.x + 0.40, 0.035, 0.18] : [0.24, 0.035, 0.22]
        m.brazos(.objetivo(mano, polo: [-0.6, 0.4, 0.4]), muneca: Maniqui.munecaEnElPiso)
        return Fase(maniqui: m, equipo: [])
    }

    static func movAductorCuatro(atras: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [atras ? -0.42 : -0.25, atras ? 0.42 : 0.53, 0], inclinacion: atras ? 70 : 86, cuello: -10)
        let muslo = m.punto(en: .musloI)
        m.pierna(.izquierdo, .objetivo([muslo.x - 0.42, 0.055, -0.11], polo: [0.4, -1, 0]), pie: .angulo(35))
        m.pierna(.derecho, .objetivo([muslo.x - 0.02, Proporciones.tobillo, 0.86], polo: [0.2, 1, 0]), pie: .plano(abierto: 0))
        m.brazos(.objetivo([0.24, 0.035, 0.20], polo: [-1, 0.2, 0.3]), muneca: 0)
        return Fase(maniqui: m, equipo: [], giro: -20)
    }

    // MARK: - Pantorrilla y tobillo

    static func movPantorrillaPared(estira: Bool, rodilla: Bool) -> Fase {
        var m = Maniqui()
        let x: Float = estira ? 0.10 : -0.02
        m.tronco(cadera: [x, estira ? (rodilla ? 0.80 : 0.88) : 0.92, 0], inclinacion: estira ? 16 : 6)
        m.pierna(.derecho, .objetivo([0.34, Proporciones.tobillo, 0.12], polo: [1, 0.1, 0.1]), pie: .plano(abierto: 4))
        let atras: V3 = rodilla ? [-0.34, Proporciones.tobillo, -0.12] : [-0.52, Proporciones.tobillo, -0.12]
        m.pierna(.izquierdo, .objetivo(atras, polo: [1, 0, 0]), pie: .plano(abierto: 4))
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([0.72, h.y + 0.02, 0.22], polo: [0, -1, 0.2]))
        return Fase(maniqui: m, equipo: [movPared(x: 0.78, ancho: 0.80)])
    }

    static func movPantorrillaEscalon(abajo: Bool) -> Fase {
        var m = Maniqui()
        let escalon: Float = 0.16
        let baja: Float = abajo ? 0.05 : 0
        m.tronco(cadera: [-0.03, Maniqui.alturaCaderaDePie + escalon - 0.02 - baja, 0], inclinacion: 2)
        m.piernas(.objetivo([-0.02, escalon + Proporciones.tobillo - 0.02 - baja, 0.12], polo: [1, 0, 0.1]),
                  pie: .angulo(abajo ? -26 : 0))
        let hI = m.punto(en: .hombroI)
        let poste = V3(0.30, 0, -0.42)
        m.brazo(.izquierdo, .objetivo([poste.x - 0.03, hI.y - 0.12, poste.z + 0.04], polo: [-0.3, -1, -0.3]))
        m.brazo(.derecho, .angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        return Fase(maniqui: m, equipo: [.caja(tam: [0.30, escalon, 0.60], centro: [0.10, escalon / 2, 0], chaflan: 0.015)]
                    + movPoste(poste, alto: 1.6))
    }

    static func movPantorrillaBanda(jala: Bool) -> Fase {
        var m = Maniqui()
        movSentadoPiso(&m, inclinacion: 4)
        m.pierna(.derecho, .angulos(flexion: 94, abduccion: 4, doblez: 0), pie: .angulo(jala ? -32 : 10))
        m.pierna(.izquierdo, .objetivo([0.36, Proporciones.tobillo, -0.16], polo: [0.6, 1, -0.3]), pie: .plano(abierto: 4))
        let pie = m.punto(en: .tobilloD, [jala ? 0.14 : 0.10, jala ? -0.02 : -0.08, 0])
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([h.x + (jala ? 0.24 : 0.38), h.y - 0.20, 0.12], polo: [-0.2, -1, 1]))
        return Fase(maniqui: m, equipo: [.banda(puntos: [m.palma(.derecho), pie, m.palma(.izquierdo)], radio: 0.012)])
    }

    static func movTobillo(adelante: Bool) -> Fase {
        var m = Maniqui()
        movMediaRodilla(&m, x: adelante ? 0.10 : 0, alto: 0.55, inclinacion: adelante ? 10 : 2,
                        adelante: adelante ? 0.32 : 0.42)
        let r = m.punto(en: .rodillaD)
        m.brazos(.objetivo(r + [0, 0.07, 0], polo: [-0.3, -1, 0.5]))
        return Fase(maniqui: m, equipo: [])
    }

    static func movTibialRodillas(atras: Bool) -> Fase {
        var m = Maniqui()
        if atras {
            m.tronco(cadera: [-0.30, 0.36, 0], inclinacion: -34, cuello: 10)
            m.piernas(.objetivo([-0.44, 0.07, 0.11], polo: [1, 0.4, 0]), pie: .angulo(50))
            let h = m.punto(en: .hombroD)
            m.brazos(.objetivo([h.x - 0.22, 0.035, 0.22], polo: [1, 0, 0.3]), muneca: -40)
        } else {
            m.tronco(cadera: [-0.30, 0.30, 0], inclinacion: 4)
            m.piernas(.objetivo([-0.38, 0.07, 0.11], polo: [1, -0.4, 0]), pie: .angulo(50))
            m.brazos(.objetivo(m.punto(en: .musloD, [0, -0.30, 0]) + [0, 0.06, 0.02], polo: [-0.4, -1, 0.4]))
        }
        return Fase(maniqui: m, equipo: [])
    }

    // MARK: - Calentamiento dinámico

    static func movMejorEstiramiento(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.08, 0.50, 0], inclinacion: 70, cuello: -10)
        m.pierna(.derecho, .objetivo([0.40, Proporciones.tobillo, 0.16], polo: [1, 0.4, 0.3]), pie: .plano(abierto: 8))
        m.pierna(.izquierdo, .objetivo([-0.86, 0.10, -0.12], polo: [0, -1, 0]), pie: .angulo(38))
        if arriba { m.torcer(lumbar: 14, toracica: 40) }
        let hI = m.punto(en: .hombroI)
        m.brazo(.izquierdo, .objetivo([hI.x + 0.02, 0.035, -0.04], polo: [-1, 0.2, -0.3]), muneca: 20)
        if arriba {
            let hD = m.punto(en: .hombroD)
            m.brazo(.derecho, .objetivo(hD + [0, 0.56, 0.12], polo: [-1, 0, 0]))
        } else {
            let pie = m.punto(en: .tobilloD)
            m.brazo(.derecho, .objetivo([pie.x - 0.06, 0.06, 0.02], polo: [-1, 0.4, 0.4]))
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movSpiderman(adelante: Bool) -> Fase {
        var m = Maniqui()
        m.plancha(hombros: 0.60, manosX: 0.34, pies: 0.10)
        if adelante {
            m.pierna(.derecho, .objetivo([0.18, Proporciones.tobillo, 0.38], polo: [0.4, 1, 0.6]), pie: .plano(abierto: 20))
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movZancadaGiro(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.04, 0.58, 0], inclinacion: 4, cuello: -2)
            m.pierna(.derecho, .objetivo([0.40, Proporciones.tobillo, 0.12], polo: [1, 0.1, 0.1]), pie: .plano(abierto: 6))
            m.pierna(.izquierdo, .objetivo([-0.52, 0.11, -0.12], polo: [0.6, -1, 0]), pie: .angulo(52))
            m.torcer(lumbar: 16, toracica: 34)
        } else {
            m.dePie(pies: 0.12)
        }
        m.brazos(.angulos(flexion: 88, abduccion: 0, rotacion: 0, doblez: 4))
        return Fase(maniqui: m, equipo: [])
    }

    static func movGusano(plancha: Bool) -> Fase {
        var m = Maniqui()
        if plancha {
            m.plancha(hombros: 0.60, manosX: 0.70, pies: 0.10)
        } else {
            m.bisagra(inclinacion: 96, rodillas: 0.12, cuello: -4)
            m.brazos(.objetivo([0.28, 0.035, 0.20], polo: [-1, 0, 0.3]), muneca: Maniqui.munecaEnElPiso)
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movPerro(arriba: Bool) -> Fase {
        var m = Maniqui()
        if arriba {
            m.tronco(cadera: [-0.20, 0.92, 0], inclinacion: 132, cuello: 6)
            m.piernas(.objetivo([-0.62, Proporciones.tobillo, 0.12], polo: [1, 0, 0]), pie: .plano(abierto: 4))
            m.brazos(.objetivo([0.40, 0.035, 0.22], polo: [-1, 0, 0.3]), muneca: 40)
        } else {
            m.plancha(hombros: 0.60, manosX: 0.40, pies: 0.10)
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movBalanceoFrente(adelante: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.02, Maniqui.alturaCaderaDePie - 0.01, 0], inclinacion: adelante ? -4 : 6)
        m.pierna(.izquierdo, .objetivo([0, Proporciones.tobillo, -0.10], polo: [1, 0, -0.1]), pie: .plano(abierto: 6))
        m.pierna(.derecho, .angulos(flexion: adelante ? 62 : -30, abduccion: 4, doblez: adelante ? 6 : 14), pie: .angulo(adelante ? 0 : 20))
        let hI = m.punto(en: .hombroI)
        let poste = V3(0.0, 0, -0.50)
        m.brazo(.izquierdo, .objetivo([poste.x, hI.y - 0.10, poste.z + 0.04], polo: [-0.3, -1, -0.3]))
        m.brazo(.derecho, .angulos(flexion: adelante ? -20 : 30, abduccion: 10, rotacion: 0, doblez: 20))
        return Fase(maniqui: m, equipo: movPoste(poste, alto: 1.7))
    }

    static func movBalanceoLado(afuera: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.02, Maniqui.alturaCaderaDePie - 0.01, 0], inclinacion: 8)
        m.pierna(.izquierdo, .objetivo([0, Proporciones.tobillo, -0.10], polo: [1, 0, -0.1]), pie: .plano(abierto: 6))
        m.pierna(.derecho, .angulos(flexion: afuera ? 6 : 24, abduccion: afuera ? 44 : -26, doblez: 6), pie: .angulo(10))
        let poste = V3(0.52, 0, 0)
        let h = m.punto(en: .hombroD)
        m.brazos(.objetivo([poste.x - 0.04, h.y - 0.10, 0.06], polo: [0, -1, 0.4]))
        return Fase(maniqui: m, equipo: movPoste(poste, alto: 1.7))
    }

    static func movPatadaFrente(arriba: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.02, Maniqui.alturaCaderaDePie - 0.01, 0], inclinacion: arriba ? -4 : 2)
        m.pierna(.izquierdo, .objetivo([0, Proporciones.tobillo, -0.10], polo: [1, 0, -0.1]), pie: .plano(abierto: 6))
        if arriba {
            m.pierna(.derecho, .angulos(flexion: 78, abduccion: 0, doblez: 4), pie: .angulo(-6))
            let t = m.punto(en: .tobilloD)
            m.brazo(.izquierdo, .objetivo(t + [0.10, 0.02, -0.08], polo: [0, -1, -0.3]))
            m.brazo(.derecho, .angulos(flexion: -30, abduccion: 12, rotacion: 0, doblez: 12))
        } else {
            m.pierna(.derecho, .angulos(flexion: -18, abduccion: 2, doblez: 10), pie: .angulo(20))
            m.brazo(.izquierdo, .angulos(flexion: 88, abduccion: 4, rotacion: 0, doblez: 4))
            m.brazo(.derecho, .angulos(flexion: 0, abduccion: 10, rotacion: 0, doblez: 8))
        }
        return Fase(maniqui: m, equipo: [])
    }

    static func movSentadillaProfunda(abajo: Bool) -> Fase {
        var m = Maniqui()
        if abajo {
            m.tronco(cadera: [-0.20, 0.34, 0], inclinacion: 22, toracica: -4, cuello: -10)
            m.piernas(.objetivo([0.04, Proporciones.tobillo, 0.20], polo: [1, 0.3, 0.6]), pie: .plano(abierto: 24))
            let pecho = m.punto(en: .torax, [0.14, 0.12, 0])
            m.brazos(.objetivo(pecho + [0.08, 0, 0.02], polo: [0.2, -1, 1]))
        } else {
            m.dePie(pies: 0.20, abierto: 24)
            m.brazos(.angulos(flexion: 0, abduccion: 8, rotacion: 0, doblez: 6))
        }
        return Fase(maniqui: m, equipo: [])
    }

    /// Carioca: se avanza de lado (hacia +Z de la figura, a su derecha) cruzando el pie izquierdo por delante y
    /// por detrás.
    static func movCarioca(cruzaAdelante: Bool) -> Fase {
        var m = Maniqui()
        m.tronco(cadera: [-0.02, Maniqui.alturaCaderaDePie - 0.06, 0], inclinacion: 4)
        m.torcer(lumbar: cruzaAdelante ? -14 : 14, toracica: 0)
        m.pierna(.derecho, .objetivo([0.0, Proporciones.tobillo, 0.22], polo: [1, 0.2, 0.2]), pie: .plano(abierto: 6))
        let izq: V3 = cruzaAdelante ? [0.14, Proporciones.tobillo + 0.06, 0.30] : [-0.16, Proporciones.tobillo + 0.06, 0.30]
        m.pierna(.izquierdo, .objetivo(izq, polo: [1, 0.2, 0]), pie: .angulo(16))
        m.brazos(.angulos(flexion: 0, abduccion: 60, rotacion: 0, doblez: 10))
        return Fase(maniqui: m, equipo: [])
    }
}
