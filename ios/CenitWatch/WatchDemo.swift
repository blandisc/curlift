#if DEBUG
import Foundation
import CenitCore
import CenitMotion
import CenitDesign

/// Debug: cada estado del reloj con sus datos, para capturarlo en el simulador (`-cenitRelojDemo <nombre>`; la lista
/// completa está en `names`). Cada demo empieza limpia (sin la confianza del conteo que guardó el simulador) y con la hora
/// quieta (`frozenAt`): cada captura sale igual. Con `-cenitRelojRutinas` abre «Tus rutinas». No abre entrenamiento ni toca
/// Salud.
@MainActor
enum WatchDemo {
    /// Todas las demos, en el orden del mapa del reloj.
    static let names = [
        // Fuera del entrenamiento
        "inicio", "inicio-sin-rutina", "inicio-elegida", "inicio-libre", "sesiones-esperando", "rutinas", "rutinas-vacio",
        "inicio-a-medias", "conectando", "sin-conexion-inicio",
        // La serie
        "serie", "ficha", "ficha-discos", "serie-larga", "serie-pulso", "serie-corona", "record-posible", "calentamiento", "marcada", "sin-iphone",
        "serie-sin-permiso", "drop", "un-lado", "superserie", "por-tiempo-reposo", "cuenta-321", "por-tiempo", "ultimos-3",
        // Después de «Hecha»
        "cuantas-reps", "conto", "duda", "sin-contar", "corregir",
        // El descanso
        "descanso-tiempo", "descanso", "descanso-corona", "descanso-record", "descanso-pulso", "descanso-piso",
        "descanso-abierto", "descanso-serie", "descanso-otro-peso", "descanso-acabado",
        // Libre, Controles, la rutina y la pausa
        "libre", "libre-terminar", "libre-basicos", "controles", "corregir-serie", "quitar-serie", "terminar", "descartar", "rutina-sesion", "pausa",
        // Terminar
        "terminando", "final", "final-no-guardar", "final-reloj", "resumen", "muy-corta", "guardado", "descartado",
        "guardado-reloj", "no-se-pudo-guardar", "sin-permiso",
        // Lote 2: los estados de la cacería
        "inicio-otro-dia", "inicio-ya-hecha", "serie-sin-conexion", "descanso-sin-conexion", "descanso-pulso-sin-lectura",
        "descanso-pausa", "descanso-sin-pulso", "serie-elegir-peso", "serie-salud-detenida", "serie-sigue-iphone",
        "serie-agregada", "drop-ultimo", "un-lado-derecho", "superserie-a2", "por-tiempo-marcada", "reloj-3h",
        "libre-iphone", "controles-libre", "controles-pausa", "controles-sin-iphone", "controles-conectando",
        "pausa-terminar", "corregir-peso", "terminando-espera", "final-sin-permiso", "final-sin-records",
        "final-pendiente", "muy-corta-cenit", "por-descartar", "descartado-iphone", "sin-series", "salir-sin-guardar",
        "salud-incompleta",
        // Lote 5: «¿Terminar?» sin iPhone, con «Descartar».
        "terminar-sin-iphone",
    ]

    /// Variantes que se suman a cualquier demo: `-cenitRelojMunecaAbajo` (la muñeca abajo, D6/S19), `-cenitRelojLetra xxxl`
    /// (la letra más grande que deja ese reloj; también `xl`, `xxl`, `ax1`…`ax5`) y `-cenitRelojDespues` (el aviso de la
    /// serie ya se leyó).
    static var wristDown: Bool { ProcessInfo.processInfo.arguments.contains("-cenitRelojMunecaAbajo") }
    /// `-cenitRelojDespues`: el aviso de la serie ya se leyó: vuelve el ejercicio y queda su símbolo junto a «2 de 3» (sin
    /// él, la demo se queda en los primeros 3 s, con el aviso completo).
    static var noticeSettled: Bool { ProcessInfo.processInfo.arguments.contains("-cenitRelojDespues") }
    static var letter: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let i = arguments.firstIndex(of: "-cenitRelojLetra"), arguments.indices.contains(i + 1) else { return nil }
        return arguments[i + 1]
    }


    /// Los nombres de la demo en el idioma de la interfaz (en inglés salía «Possible Record» junto a «Press inclinado»).
    /// Nada de la demo se escribe en un solo idioma: `WatchDemoLanguageTests` lo vigila.
    static let demoNames: [String: (es: String, en: String)] = [
        "press-start": ("Apoya la espalda en el banco inclinado.", "Rest your back on the incline bench."),
        "press-move": ("Empuja las mancuernas hacia arriba y baja con control.", "Press the dumbbells up and lower with control."),
        "press-muscle": ("Pecho y tríceps", "Chest and triceps"),
        "press-equipment": ("Mancuernas", "Dumbbells"),
        "incline-press": ("Press inclinado", "Incline press"),
        "bench-press": ("Press banca", "Bench press"),
        "row": ("Remo con barra", "Barbell row"),
        "squat": ("Sentadilla", "Squat"),
        "lateral-raise": ("Elevaciones laterales", "Lateral raises"),
        "leg-press": ("Prensa", "Leg press"),
        "leg-curl": ("Curl de pierna", "Leg curl"),
        "lunge": ("Zancadas", "Lunges"),
        "calf-raise": ("Pantorrilla", "Calf raises"),
        "dips": ("Fondos", "Dips"),
        "plank": ("Plancha", "Plank"),
        "db-lateral-raise": ("Elevaciones laterales con mancuernas", "Dumbbell lateral raises"),
        "db-row": ("Remo con mancuerna", "Dumbbell row"),
        "empuje-b": ("Empuje B", "Push B"),
        "pierna-a": ("Pierna A", "Legs A"),
    ]

    static var inclineDetail: WatchExerciseDetail {
        var detail = WatchExerciseDetail(technique: [localized("press-start"), localized("press-move")],
                            muscle: localized("press-muscle"), equipment: localized("press-equipment"),
                            last: "34 kg × 10", best: "34 kg × 10", note: nil, hasVideo: true,
                            alternatives: [localized("bench-press"), localized("dips")],
                            history: isEnglish
                                ? ["Oct 22 · 34 kg × 10", "Oct 15 · 32 kg × 10", "Oct 8 · 30 kg × 10"]
                                : ["22 oct · 34 kg × 10", "15 oct · 32 kg × 10", "8 oct · 30 kg × 10"],
                            oneRepMax: "42 kg", change30Days: "+16 %")
        detail.lastIsRecord = true
        detail.swaps = [WatchSwap(key: "bench-press", name: localized("bench-press"), weight: 60, reps: 8),
                        WatchSwap(key: "dips", name: localized("dips"), weight: nil, reps: 10, isBodyweight: true)]
        // `ficha-discos` (DISCOS-A): como si fuera de barra.
        if name == "ficha-discos" {
            detail.plates = [25, 20, 15, 10, 5, 2.5, 1.25].map { PlateStock(weight: $0) }
            detail.plateUnit = .kilograms
            detail.lastIsRecord = false
        }
        return detail
    }

    /// El nombre en español o en inglés, según el idioma con el que abrió el reloj.
    static func localized(_ key: String, english: Bool = isEnglish) -> String {
        guard let pair = demoNames[key] else { return key }
        return english ? pair.en : pair.es
    }

    static var isEnglish: Bool { Bundle.main.preferredLocalizations.first?.hasPrefix("en") ?? false }

    /// `-cenitRelojReps <n>` en `conto`: las reps que dejó la corona.
    static var turnedReps: Int? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let i = arguments.firstIndex(of: "-cenitRelojReps"), arguments.indices.contains(i + 1) else { return nil }
        return Int(arguments[i + 1])
    }

    /// La demo de este arranque (`-cenitRelojDemo`).
    static var name: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let i = arguments.firstIndex(of: "-cenitRelojDemo"), arguments.indices.contains(i + 1) else { return nil }
        return arguments[i + 1]
    }

    static var isLive: Bool { ProcessInfo.processInfo.arguments.contains("-cenitRelojViva") }

    /// La hora de las pantallas en una demo: quieta (la cuenta del descanso del sistema sí corre).
    static var frozenAt: Date?
    /// `serie-corona`, `descanso-corona`: el peso que mueve la corona.
    static var crownWeight: Double?
    /// `descanso-record`: lo que se levantó en la serie récord.
    static var recordLoad: String?

    static func applyLaunchArgument() {
        guard let name else { return }
        show(name, now: .now)
    }

    @MainActor
    static func show(_ screen: String, now: Date) {
        let manager = WorkoutManager.shared
        let connector = WatchConnector.shared
        // `-cenitRelojViva`: con la hora corriendo, para recorrerla con toques (`CenitWatchUITests`).
        frozenAt = isLive ? nil : now
        // Sin la confianza del conteo guardada (la serie no dice «Aquí solo marco el final») y con el plan de demo.
        manager.loadDemoExtras()
        manager.loadDemoLeftover(nil)
        connector.forgetMemory()
        connector.loadDemo(plan: plan(day: now), catalog: catalog(day: now))
        if lote2(screen, now: now) { return }
        switch screen {
        case "serie", "ficha", "ficha-discos":
            // Serie 3 de 3 de press inclinado, 31:05 de sesión.
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-(31 * 60 + 5)))
            workout.complete(source: .manual, at: now.addingTimeInterval(-300))
            workout.complete(source: .manual, at: now.addingTimeInterval(-150))
            workout.endRest()
            manager.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: nil, heartRate: nil)
        case "conto":
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-1800))
            let end = now.addingTimeInterval(-4)
            workout.complete(source: .manual, at: end.addingTimeInterval(-300))
            workout.complete(source: .manual, at: end.addingTimeInterval(-150))
            let log = workout.complete(reps: 10, source: .watchAutomatic, at: end)
            var prompt = RepsPrompt(setID: UUID(), ref: log?.ref, logged: 10, weight: 34, setEnd: end, setNumber: 3, shownAt: now)
            // `-cenitRelojReps 12`: como si la corona ya hubiera movido el número.
            if let reps = turnedReps { prompt.turnCrown(to: reps, at: now) }
            manager.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: prompt, heartRate: 131)
        case "descanso":
            // Después de la última de press inclinado: sigue la 1 de 3 de elevaciones, 0:48 de 2:00.
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-1800))
            workout.complete(source: .manual, at: now.addingTimeInterval(-400))
            workout.complete(source: .manual, at: now.addingTimeInterval(-250))
            workout.complete(source: .manual, at: now.addingTimeInterval(-72))
            manager.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: nil, heartRate: 118)
        case "sin-iphone":
            var workout = OfflineWorkout(routine: legs(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-(12 * 60 + 40)))
            workout.complete(source: .manual, at: now.addingTimeInterval(-400))
            workout.complete(source: .manual, at: now.addingTimeInterval(-300))
            workout.complete(source: .manual, at: now.addingTimeInterval(-200))
            workout.complete(source: .manual, at: now.addingTimeInterval(-60))
            workout.endRest()
            manager.loadDemo(phone: nil, offline: workout, prompt: nil, heartRate: nil)
            // «Se guarda en tu reloj» se ve (la hora en que se perdió el iPhone).
            manager.loadDemoExtras(offlineSince: now)
        case "resumen":
            // «Terminaste»: Empuje B completo en 42 minutos.
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-42 * 60))
            for i in 0..<6 { workout.complete(source: .manual, at: now.addingTimeInterval(TimeInterval(-300 + i * 40))) }
            manager.loadDemoFinished(.init(routineName: localized("empuje-b"), minutes: 42, summary: WatchSetDisplay.Summary(workout.session),
                                           averageHeartRate: 124))
        case "descanso-pulso", "descanso-piso", "descanso-abierto":
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-1800))
            let restElapsed: TimeInterval = ProcessInfo.processInfo.arguments.contains("-cenitRelojMinimoCumplido") ? 135 : 94
            workout.complete(source: .manual, at: now.addingTimeInterval(-restElapsed))
            var state = WorkoutManager.state(of: workout)
            state.display?.zones = HeartRateZones(upperBounds: [104, 123, 141, 160, 190])
            switch screen {
            case "descanso-pulso":
                state.display?.pulseRest = .init(target: 110, minimumSeconds: 120, maximumSeconds: 240, peak: 152)
                state.display?.canShortenRest = true
            case "descanso-piso":
                state.display?.canShortenRest = false
            default:
                state.display?.rest = .init(startedAt: now.addingTimeInterval(-72), endsAt: nil)
            }
            manager.loadDemo(phone: state, offline: nil, prompt: nil, heartRate: screen == "descanso-pulso" ? 128 : 118)
        case "serie-pulso", "por-tiempo", "pausa", "drop", "un-lado", "superserie", "por-tiempo-reposo", "cuenta-321", "ultimos-3",
             "serie-larga", "serie-corona", "record-posible", "calentamiento", "marcada", "serie-sin-permiso", "controles",
             "corregir-serie", "quitar-serie", "terminar", "rutina-sesion", "terminando":
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-(31 * 60 + 5)))
            workout.complete(source: .manual, at: now.addingTimeInterval(-300))
            workout.endRest()
            var state = WorkoutManager.state(of: workout)
            switch screen {
            case "por-tiempo", "por-tiempo-reposo", "cuenta-321", "ultimos-3":
                state.display?.exercise = localized("plank")
                state.display?.seconds = 45
                state.isTimed = true
            case "serie-larga":
                state.display?.exercise = localized("db-lateral-raise")
            case "record-posible":
                state.display?.recordPossible = true
                state.display?.load.weight = 36
                // Lo que hay que superar: «antes 34 × 10».
                state.display?.lastTime = WatchLoad(weight: 34, reps: 10)
            case "calentamiento":
                state.display?.setKind = SetKind.warmup.rawValue
                state.display?.load.weight = 20
            case "pausa":
                state.display?.clockPausedAt = now.addingTimeInterval(-20)
            case "drop":
                state.display?.setKind = SetKind.drop.rawValue
                state.display?.dropWeights = [34, 26, 18]
                state.display?.dropStep = 1
                state.display?.load.weight = 26
            case "un-lado":
                state.display?.exercise = localized("db-row")
                state.display?.side = SetSide.left.rawValue
                state.display?.load.weight = 22
            case "superserie":
                state.display?.superset = .init(label: "A1", next: "A2", nextName: localized("dips"))
            default:
                break
            }
            manager.loadDemo(phone: state, offline: nil, prompt: nil, heartRate: ["serie-pulso", "por-tiempo", "pausa", "drop", "un-lado", "superserie"].contains(screen) ? 128 : nil,
                             // CORREGIR-A: la copia del iPhone dice cuál fue la última serie.
                             replica: ["controles", "corregir-serie", "quitar-serie"].contains(screen) ? workout : nil)
            switch screen {
            // Serie por tiempo: el 3-2-1 en «3», corriendo en 0:30 y los últimos 3 s (la hora quieta los deja ahí).
            case "cuenta-321": manager.loadDemoExtras(timedStart: now.addingTimeInterval(-0.5))
            case "por-tiempo": manager.loadDemoExtras(timedStart: now.addingTimeInterval(-(WorkoutManager.timedLeadIn + 15)))
            case "ultimos-3": manager.loadDemoExtras(timedStart: now.addingTimeInterval(-(WorkoutManager.timedLeadIn + 42)))
            case "serie-corona": crownWeight = 36
            case "serie-sin-permiso": manager.loadDemoExtras(healthDenied: true, workoutStart: now)
            case "terminando": manager.loadDemoExtras(finishRequestedAt: now.addingTimeInterval(-(WatchFinishingView.patience + 1)))
            case "marcada":
                if var done = state.display, let dot = done.dots.firstIndex(of: .current) {
                    done.dots[dot] = .done
                    manager.loadDemoExtras(marked: .init(display: done, setNumber: done.setNumber, dot: dot, at: now))
                }
            default: break
            }
        case "final", "muy-corta", "final-no-guardar", "final-reloj":
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-42 * 60))
            for i in 0..<6 { workout.complete(source: .manual, at: now.addingTimeInterval(TimeInterval(-300 + i * 40))) }
            var summary = WatchSetDisplay.Summary(workout.session)
            summary.recordLines = [.init(name: localized("incline-press"), load: WatchLoad(weight: 36, reps: 10))]
            let short = screen == "muy-corta"
            if screen == "final-reloj" { summary.recordLines = nil }
            manager.loadDemoFinished(.init(routineName: localized("empuje-b"), minutes: short ? 0 : 42, summary: summary,
                                           averageHeartRate: 124, seconds: short ? 40 : 42 * 60),
                                     offline: screen == "final-reloj")
        case "libre", "libre-terminar":
            let choices = [WatchSetDisplay.FreeChoice(key: "bench", name: localized("bench-press"), last: WatchLoad(weight: 60, reps: 8)),
                           WatchSetDisplay.FreeChoice(key: "row", name: localized("row"), last: WatchLoad(weight: 50, reps: 10)),
                           WatchSetDisplay.FreeChoice(key: "squat", name: localized("squat"), last: WatchLoad(weight: 80, reps: 6))]
            var workout = OfflineWorkout(freeNamed: "Libre", choices: choices, unit: .kilograms, startedAt: now.addingTimeInterval(-120))
            if screen == "libre-terminar" {
                // LIBRE-A: ya hay un ejercicio hecho.
                workout.addExercise(key: "bench")
                for _ in 0..<3 {
                    workout.complete(source: .manual, at: now.addingTimeInterval(-90))
                    workout.endRest()
                }
            }
            manager.loadDemo(phone: nil, offline: workout, prompt: nil, heartRate: nil)
        case "libre-basicos":
            // La persona nueva, sin rutinas: Libre trae los básicos.
            connector.loadDemo(plan: nil, catalog: nil)
            let workout = OfflineWorkout(freeNamed: WatchText.free, choices: connector.freeChoices(now: now), unit: .kilograms,
                                         startedAt: now.addingTimeInterval(-60))
            manager.loadDemo(phone: nil, offline: workout, prompt: nil, heartRate: nil)
        case "cuantas-reps", "duda", "sin-contar", "corregir":
            // «Serie 3 hecha · ¿Cuántas reps?» después de «Hecha» (la más usada), la duda, «aquí no cuento» y «Corregir».
            var workout = OfflineWorkout(routine: screen == "sin-contar" ? legs(day: now) : push(day: now), unit: .kilograms,
                                         startedAt: now.addingTimeInterval(-1800))
            let end = now.addingTimeInterval(-1)
            workout.complete(source: .manual, at: end.addingTimeInterval(-300))
            workout.complete(source: .manual, at: end.addingTimeInterval(-150))
            let log = workout.complete(reps: 10, source: .manual, at: end)
            let quality: RepCountQuality = switch screen {
            case "duda": .unsure
            case "sin-contar": .notCounted
            case "cuantas-reps": .notCounted
            default: .sure
            }
            let prompt = RepsPrompt(setID: UUID(), ref: log?.ref, logged: 10, weight: log?.performance.weight ?? 34, setEnd: end,
                                    setNumber: 3, shownAt: now, quality: quality, alternative: screen == "duda" ? 9 : nil,
                                    exercise: workout.display.exercise, exerciseKey: workout.display.exerciseID,
                                    confirmAfter: 600, isManual: screen == "cuantas-reps")
            manager.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: prompt, heartRate: nil)
        case "descanso-serie", "descanso-otro-peso", "descanso-acabado":
            // Entre series de press inclinado: corriendo, o ya acabado y esperando «Empezar».
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-1800))
            workout.complete(source: .manual, at: now.addingTimeInterval(screen == "descanso-acabado" ? -600 : -30))
            var state = WorkoutManager.state(of: workout)
            if screen == "descanso-otro-peso" { state.display?.offer = .init(weight: 32, harder: true) }
            manager.loadDemo(phone: state, offline: nil, prompt: nil, heartRate: 118)
        case "descanso-corona", "descanso-record":
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-1800))
            workout.complete(source: .manual, at: now.addingTimeInterval(-6))
            var state = WorkoutManager.state(of: workout)
            state.display?.canShortenRest = true
            if screen == "descanso-record" {
                // «Récord» en oro los primeros segundos del descanso (aquí se queda).
                let slot = state.display?.ref?.slot ?? ""
                state.display?.recordSet = SetRef(slot: slot, index: 0)
                WatchScreens.holdsRecord = true
                // «Récord · 36 kg × 8»: la carga de la serie récord.
                recordLoad = "36 kg × 8"
            } else {
                crownWeight = 36
            }
            manager.loadDemo(phone: state, offline: nil, prompt: nil, heartRate: 118)
        case "descartar":
            // Sin iPhone, «Descartar» en Controles y su pregunta.
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-300))
            workout.complete(source: .manual, at: now.addingTimeInterval(-120))
            workout.endRest()
            manager.loadDemo(phone: nil, offline: workout, prompt: nil, heartRate: nil, startedAlone: true)
        case "inicio", "inicio-elegida", "inicio-libre", "sesiones-esperando", "rutinas":
            manager.loadDemoExtras(chosenRoutineKey: screen == "inicio-elegida" ? "pierna-a"
                                       : screen == "inicio-libre" ? WatchSetDisplay.freeRoutineKey : nil, phase: .idle)
            if screen == "sesiones-esperando" { connector.loadDemo(plan: plan(day: now), catalog: catalog(day: now), waiting: 2) }
        case "inicio-a-medias":
            // RETOMAR-A: el reloj cerró la app a media rutina.
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-1800))
            workout.complete(source: .manual, at: now.addingTimeInterval(-900))
            workout.complete(source: .manual, at: now.addingTimeInterval(-720))
            manager.loadDemoExtras(phase: .idle)
            manager.loadDemoLeftover(.init(offline: workout, replica: nil, tookOver: true, startedAlone: true))
        case "inicio-sin-rutina", "rutinas-vacio":
            connector.loadDemo(plan: nil, catalog: nil)
            manager.loadDemoExtras(phase: .idle)
        case "conectando", "sin-conexion-inicio":
            // Empezó en el iPhone y el reloj espera su estado; a los 30 s, «Seguir en el reloj» o «Salir sin guardar».
            manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil, mirrored: true)
            manager.loadDemoExtras(phoneSilent: screen == "sin-conexion-inicio", workoutStart: now.addingTimeInterval(-40))
        case "guardado", "descartado", "guardado-reloj", "no-se-pudo-guardar", "sin-permiso":
            // Cómo terminó, con «Listo».
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-42 * 60))
            for i in 0..<6 { workout.complete(source: .manual, at: now.addingTimeInterval(TimeInterval(-300 + i * 40))) }
            let outcome: WatchOutcome = switch screen {
            case "guardado": .savedToHealth
            case "descartado": .discarded
            case "guardado-reloj": .savedOnWatch
            case "no-se-pudo-guardar": .healthFailed
            default: .healthDenied
            }
            manager.loadDemoExtras(outcome: outcome, outcomeSummary: .init(routineName: localized("empuje-b"), minutes: 42,
                                                                            summary: WatchSetDisplay.Summary(workout.session)),
                                   phase: .idle)
        case "descanso-tiempo":
            // `descanso-tiempo` (el riel): un descanso por tiempo a media rutina, entre la serie 1 y la 2 de press
            // inclinado: la 1 hecha abajo en el riel y la 2 cargándose.
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-1800))
            workout.complete(source: .manual, at: now.addingTimeInterval(-36))
            var state = WorkoutManager.state(of: workout)
            state.display?.canShortenRest = true
            manager.loadDemo(phone: state, offline: nil, prompt: nil, heartRate: 118)
        default:
            break
        }
    }

    /// Lote 2: los estados de la cacería (H). Devuelve si era uno de ellos.
    static func lote2(_ screen: String, now: Date) -> Bool {
        let manager = WorkoutManager.shared
        let connector = WatchConnector.shared
        /// Press inclinado, serie 2 de 3, con la sesión del iPhone.
        func midSet() -> OfflineWorkout {
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-(31 * 60 + 5)))
            workout.complete(source: .manual, at: now.addingTimeInterval(-300))
            workout.endRest()
            return workout
        }
        func resting() -> OfflineWorkout {
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-1800))
            workout.complete(source: .manual, at: now.addingTimeInterval(-36))
            return workout
        }
        func finished() -> FinishedSummaryBox {
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-42 * 60))
            for i in 0..<6 { workout.complete(source: .manual, at: now.addingTimeInterval(TimeInterval(-300 + i * 40))) }
            return FinishedSummaryBox(workout: workout, summary: .init(routineName: localized("empuje-b"), minutes: 42,
                                                                         summary: WatchSetDisplay.Summary(workout.session),
                                                                         averageHeartRate: 124, seconds: 42 * 60))
        }
        switch screen {
        case "inicio-otro-dia", "inicio-ya-hecha":
            // El plan bajó el martes y hoy es jueves; «ya la hiciste» si el reloj la terminó solo.
            let tuesday = Calendar.current.startOfDay(for: now).addingTimeInterval(-2 * 86_400)
            connector.loadDemo(plan: WatchPlan(createdAt: tuesday, unit: .kilograms, today: push(day: tuesday), next: nil),
                               catalog: nil)
            if screen == "inicio-ya-hecha" { connector.markDone("empuje-b", at: tuesday.addingTimeInterval(3600)) }
            manager.loadDemoExtras(phase: .idle)
        case "serie-sin-conexion", "descanso-sin-conexion":
            // Con la sesión del iPhone y sin conexión con él.
            let workout = screen == "serie-sin-conexion" ? midSet() : resting()
            manager.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: nil, heartRate: 118, mirrored: false)
        case "descanso-pulso-sin-lectura":
            var state = WorkoutManager.state(of: resting())
            state.display?.pulseRest = .init(target: 110, minimumSeconds: 120, maximumSeconds: 240, peak: 152)
            manager.loadDemo(phone: state, offline: nil, prompt: nil, heartRate: nil)
        case "descanso-pausa":
            var state = WorkoutManager.state(of: resting())
            state.display?.clockPausedAt = now.addingTimeInterval(-10)
            manager.loadDemo(phone: state, offline: nil, prompt: nil, heartRate: nil)
        case "descanso-sin-pulso":
            // Sin iPhone el descanso por pulso va por su tiempo.
            var workout = OfflineWorkout(routine: pulse(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-600))
            workout.complete(source: .manual, at: now.addingTimeInterval(-20))
            manager.loadDemo(phone: nil, offline: workout, prompt: nil, heartRate: nil)
        case "serie-elegir-peso":
            // Un básico sin carga previa.
            connector.loadDemo(plan: nil, catalog: nil)
            var workout = OfflineWorkout(freeNamed: WatchText.free, choices: connector.freeChoices(now: now), unit: .kilograms,
                                         startedAt: now.addingTimeInterval(-90))
            workout.addExercise(key: "bench-press")
            manager.loadDemo(phone: nil, offline: workout, prompt: nil, heartRate: nil)
        case "serie-salud-detenida", "serie-sigue-iphone", "serie-agregada":
            manager.loadDemo(phone: WorkoutManager.state(of: midSet()), offline: nil, prompt: nil, heartRate: nil)
            manager.loadDemoExtras(healthStoppedAt: screen == "serie-salud-detenida" ? now : nil,
                                   followedPhoneAt: screen == "serie-sigue-iphone" ? now : nil,
                                   setAddedAt: screen == "serie-agregada" ? now : nil)
        case "drop-ultimo", "un-lado-derecho", "superserie-a2", "por-tiempo-marcada", "reloj-3h":
            let start = screen == "reloj-3h" ? now.addingTimeInterval(-3 * 3600) : now.addingTimeInterval(-(31 * 60 + 5))
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: start)
            workout.complete(source: .manual, at: now.addingTimeInterval(-300))
            workout.endRest()
            var state = WorkoutManager.state(of: workout)
            switch screen {
            case "drop-ultimo":
                state.display?.setKind = SetKind.drop.rawValue
                state.display?.dropWeights = [34, 26, 18]
                state.display?.dropStep = 2
                state.display?.load.weight = 18
            case "un-lado-derecho":
                state.display?.exercise = localized("db-row")
                state.display?.side = SetSide.right.rawValue
                state.display?.load.weight = 22
            case "superserie-a2":
                state.display?.exercise = localized("dips")
                state.display?.superset = .init(label: "A2")
            case "por-tiempo-marcada":
                state.display?.exercise = localized("plank")
                state.display?.seconds = 45
                state.isTimed = true
            default: break
            }
            manager.loadDemo(phone: state, offline: nil, prompt: nil, heartRate: 128)
            if screen == "por-tiempo-marcada", var done = state.display, let dot = done.dots.firstIndex(of: .current) {
                done.dots[dot] = .done
                manager.loadDemoExtras(marked: .init(display: done, setNumber: done.setNumber, dot: dot, at: now))
            }
        case "libre-iphone":
            // Libre con iPhone: los ejercicios que manda el iPhone y luego los básicos.
            let choices = [WatchSetDisplay.FreeChoice(key: "bench-press", name: localized("bench-press"), last: WatchLoad(weight: 60, reps: 8))]
            let workout = OfflineWorkout(freeNamed: WatchText.free, choices: choices, unit: .kilograms,
                                         startedAt: now.addingTimeInterval(-120))
            manager.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: nil, heartRate: nil)
        case "controles-libre":
            let workout = OfflineWorkout(freeNamed: WatchText.free, choices: connector.freeChoices(now: now), unit: .kilograms,
                                         startedAt: now.addingTimeInterval(-120))
            manager.loadDemo(phone: nil, offline: workout, prompt: nil, heartRate: nil, startedAlone: true)
        case "controles-pausa", "pausa-terminar":
            var state = WorkoutManager.state(of: midSet())
            state.display?.clockPausedAt = now.addingTimeInterval(-20)
            manager.loadDemo(phone: state, offline: nil, prompt: nil, heartRate: nil)
        case "controles-sin-iphone", "terminar-sin-iphone":
            manager.loadDemo(phone: nil, offline: midSet(), prompt: nil, heartRate: nil, startedAlone: true)
        case "controles-conectando":
            // Sin sesión que mostrar, «Pausar» se apaga.
            manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil, mirrored: true)
            manager.loadDemoExtras(workoutStart: now.addingTimeInterval(-40))
        case "corregir-peso":
            var workout = OfflineWorkout(routine: push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-1800))
            let end = now.addingTimeInterval(-4)
            let log = workout.complete(reps: 10, source: .watchAutomatic, at: end)
            let prompt = RepsPrompt(setID: UUID(), ref: log?.ref, logged: 10, weight: 34, setEnd: end, setNumber: 1, shownAt: now,
                                    confirmAfter: 600)
            manager.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: prompt, heartRate: nil)
        case "terminando-espera":
            manager.loadDemo(phone: WorkoutManager.state(of: midSet()), offline: nil, prompt: nil, heartRate: nil)
            manager.loadDemoExtras(finishRequestedAt: now.addingTimeInterval(-2))
        case "final-sin-permiso", "final-sin-records":
            let box = finished()
            manager.loadDemoFinished(box.summary)
            if screen == "final-sin-permiso" { manager.loadDemoExtras(healthDenied: true, phase: .finished) }
        case "final-pendiente":
            // Sin iPhone, la última serie: «Terminaste» antes de cerrar Salud, con «Otra serie».
            let box = finished()
            manager.loadDemo(phone: nil, offline: box.workout, prompt: nil, heartRate: nil, startedAlone: true)
            manager.loadDemoPending(box.summary)
        case "muy-corta-cenit":
            let box = finished()
            var short = box.summary
            short.minutes = 0
            short.seconds = 40
            manager.loadDemoFinished(short)
            manager.loadDemoExtras(healthDenied: true, phase: .finished)
        case "por-descartar", "descartado-iphone", "sin-series", "salir-sin-guardar", "salud-incompleta":
            let outcome: WatchOutcome = switch screen {
            case "por-descartar": .discardPending
            case "descartado-iphone": .discardedOnPhone
            case "sin-series": .noSets
            case "salir-sin-guardar": .leftOnPhone
            default: .healthIncomplete
            }
            manager.loadDemoExtras(outcome: outcome, outcomeSummary: finished().summary, phase: .idle)
        default:
            return false
        }
        return true
    }

    struct FinishedSummaryBox {
        var workout: OfflineWorkout
        var summary: WorkoutManager.FinishedSummary
    }

    /// Una rutina con descanso por pulso.
    static func pulse(day: Date) -> WatchPlannedRoutine {
        let exercises = [SessionExercise(exerciseID: "bench-press", name: localized("bench-press"),
                                         sets: Array(repeating: SetSpec(weight: 60, reps: 8), count: 3))]
        let session = WorkoutSession(routineID: "empuje-b", routineName: localized("empuje-b"), exercises: exercises,
                                     restPreferences: RestPreferences(always: .heartRateBelow(bpm: 110)), startedAt: day)
        return WatchPlannedRoutine(key: "empuje-b", name: localized("empuje-b"), trainingType: "empuje", day: day, session: session,
                                   lastTimes: [:])
    }

    /// El plan de las demos: Empuje B hoy y Pierna A después; «Tus rutinas» trae las dos.
    static func plan(day: Date) -> WatchPlan {
        WatchPlan(createdAt: day, unit: .kilograms, today: push(day: day), next: legs(day: day.addingTimeInterval(86_400)))
    }

    static func catalog(day: Date) -> WatchRoutineCatalog {
        WatchRoutineCatalog(createdAt: day, routines: [push(day: day), legs(day: day.addingTimeInterval(86_400))])
    }

    /// Empuje B: press inclinado 3 × 10 a 34 kg (antes 32 × 10) y elevaciones laterales 3 × 12.
    static func push(day: Date) -> WatchPlannedRoutine {
        let exercises = [
            SessionExercise(exerciseID: "incline-press", name: localized("incline-press"), sets: Array(repeating: SetSpec(weight: 34, reps: 10), count: 3)),
            SessionExercise(exerciseID: "lateral-raise", name: localized("lateral-raise"), sets: Array(repeating: SetSpec(weight: 8, reps: 12), count: 3)),
        ]
        let session = WorkoutSession(routineID: "empuje-b", routineName: localized("empuje-b"), exercises: exercises,
                                     restPreferences: RestPreferences(always: .automatic), startedAt: day)
        return WatchPlannedRoutine(key: "empuje-b", name: localized("empuje-b"), trainingType: "empuje", day: day, session: session,
                                   lastTimes: ["incline-press": WatchLoad(weight: 32, reps: 10)])
    }

    /// Pierna A: cinco ejercicios; el segundo es sentadilla 3 × 5 a 110 kg.
    static func legs(day: Date) -> WatchPlannedRoutine {
        let exercises = [
            SessionExercise(exerciseID: "leg-press", name: localized("leg-press"), sets: Array(repeating: SetSpec(weight: 160, reps: 10), count: 3)),
            SessionExercise(exerciseID: "squat", name: localized("squat"), sets: Array(repeating: SetSpec(weight: 110, reps: 5), count: 3)),
            SessionExercise(exerciseID: "leg-curl", name: localized("leg-curl"), sets: Array(repeating: SetSpec(weight: 40, reps: 12), count: 3)),
            SessionExercise(exerciseID: "lunge", name: localized("lunge"), sets: Array(repeating: SetSpec(weight: 20, reps: 10), count: 3)),
            SessionExercise(exerciseID: "calf-raise", name: localized("calf-raise"), sets: Array(repeating: SetSpec(weight: 60, reps: 15), count: 3)),
        ]
        let session = WorkoutSession(routineID: "pierna-a", routineName: localized("pierna-a"), exercises: exercises,
                                     restPreferences: RestPreferences(always: .automatic), startedAt: day)
        return WatchPlannedRoutine(key: "pierna-a", name: localized("pierna-a"), trainingType: "pierna", day: day, session: session, lastTimes: [:])
    }
}
#endif
