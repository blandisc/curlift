import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitMotion

/// `-cenitScreen <estado>` abre un estado de la app con los datos del diseño, en un almacén en memoria, para las capturas y
/// la comparación con los renders. Los nombres son los mismos que los de los renders (`01-hoy`, `04-ses-encurso`…). Con
/// `-cenitToday 2026-10-22` el día queda fijo (jueves 22 de octubre a las 9:41).
enum DemoScreen: String, CaseIterable {
    case hoy
    case hoyEntrenando = "hoy-entrenando"
    case hoyEntrenandoPulso = "hoy-entrenando-pulso"
    case sesAbierta = "ses-abierta"
    case sesEnCurso = "ses-encurso"
    case sesPeso = "ses-peso"
    case sesReps = "ses-reps"
    case sesRir = "ses-rir"
    case sesDescansoFC = "ses-descanso-fc"
    case sesSiguiente = "ses-siguiente"
    case sesTeclado = "ses-teclado"
    case sesDescansoTiempo = "ses-descanso-tiempo"
    case sesCalentamiento = "ses-calentamiento"
    /// El press banca en su primera serie de trabajo: 100 × 6 rompe el récord (se anuncia antes de hacerlo).
    case sesRecord = "ses-record"
    case sesSuperserie = "ses-superserie"
    case sesTipos = "ses-tipos"
    case sesUltima = "ses-ultima"
    // Subflujos de la sesión (hojas y pantallas del diseño).
    case sesEditarHecha = "ses-editarhecha"
    case sesHojaDescanso = "ses-hoja-descanso"
    case sesHojaNota = "ses-hoja-nota"
    /// Tocar "sube 2 kg": por qué (la explicación de la progresión).
    case sesPorque = "ses-porque"
    case sesMenu = "ses-menu"
    /// Acabado el press banca, en el descanso: «Sigue: press inclinado» y los demás con «Hacer ahora».
    case sesSigue = "ses-sigue"
    /// El press inclinado se quedó esperando y haces fondos: «Pendiente: press inclinado · te espera».
    case sesPendiente = "ses-pendiente"
    /// Acabaste fondos y la app te regresa al press inclinado («lo dejaste pendiente»).
    case sesVuelve = "ses-vuelve"
    case sesReemplazar = "ses-reemplazar"
    case sesOrdenar = "ses-ordenar"
    case sesQuitado = "ses-quitado"
    case sesSalir = "ses-salir"
    case sesPlan = "ses-plan"
    case sesAgregar = "ses-agregar"
    // La sesión en el gimnasio: discos por lado, tipo de una serie hecha, cronómetro con peso y tiempo, el lado de una por
    // lado, crear desde Agregar y la nota en el Fin.
    case sesDiscos = "ses-discos"
    case sesTipoHecha = "ses-tipo-hecha"
    case sesCronometro = "ses-cronometro"
    case sesLado = "ses-lado"
    case sesAgregarCrear = "ses-agregar-crear"
    case finNota = "fin-nota"
    case fin
    /// El Fin de una sesión completa sin récords (revisar el Fin sin lista de récords).
    case finSinRecords = "fin-sin-records"
    case finAntes = "fin-antes"
    // Entrenar (la pestaña principal con la constancia del diseño), Esta semana de Tu progreso con su métrica, Rutinas y
    // programas, el Detalle de rutina (con foto y sin foto) y Editar rutina v2.
    case entrenar
    case entrenarEntrenamientos = "entrenar-entrenamientos"
    case entrenarCalorias = "entrenar-calorias"
    case rutinas
    case rutina
    case rutinaSinFoto = "rutina-sin-foto"
    /// La ficha del press inclinado abierta desde Empuje B (con lo que toca hoy en la rutina).
    case fichaRutina = "ficha-rutina"
    case editarRutina = "editar-rutina"
    // Programas (Programa v2 y Explorar programas v2): ver `ProgramDemo`.
    case programa
    case explorar
    case entrenarConPrograma = "entrenar-con-programa"
    /// Días de la rutina v1: la hoja abierta y, en el cambio, con el lunes tomado de Pierna.
    case diasRutina = "dias-rutina"
    case diasRutinaCambio = "dias-rutina-cambio"
    // Importar plan v3: los cuatro pasos y el archivo elegido. Ver `ImportDemo`.
    case importarOrigen = "importar-origen"
    case importarIA = "importar-ia"
    case importarArchivo = "importar-archivo"
    case importarArchivoElegido = "importar-archivo-elegido"
    case importarRevision = "importar-revision"
    /// "Revisa tu plan" del CSV de Strong cuando ya se habían importado 150 de sus 214 sesiones (no se repiten).
    case importarRepetidas = "importar-repetidas"
    // Tu progreso, Historial v2 y Sesión pasada v1 (`FinV3` pasada): ver `ProgresoDemo`.
    case progreso
    case historial
    case sesionPasada = "sesion-pasada"
    case sesionPasadaMenu = "sesion-pasada-menu"
    /// La Sesión pasada con la hoja Editar abierta: la hora (inicio y fin) y las series.
    case sesionPasadaEditar = "sesion-pasada-editar"
    /// El Historial con "Registrar una sesión" abierta.
    case historialRegistrar = "historial-registrar"
    // Biblioteca v4, Ficha v6 y Nuevo ejercicio v1. Ver `LibraryDemo`.
    case biblioteca
    case bibliotecaMusculo = "biblioteca-musculo"
    case bibliotecaBuscar = "biblioteca-buscar"
    case bibliotecaDeslizar = "biblioteca-deslizar"
    case fichaSesion = "ficha-sesion"
    case fichaBiblioteca = "ficha-biblioteca"
    case fichaMenuSesion = "ficha-menu-sesion"
    case fichaMenuBiblioteca = "ficha-menu-biblioteca"
    case nuevoEjercicio = "nuevo-ejercicio"
    // Antes de empezar v1 y Primer día v1: almacén con solo el catálogo. Ver `InicioDemo`.
    case inicioBienvenida = "inicio-bienvenida"
    case inicioObjetivo = "inicio-objetivo"
    case inicioPlan = "inicio-plan"
    case inicioHistorial = "inicio-historial"
    case primerHoy = "primer-hoy"
    case primerProgreso = "primer-progreso"
    // Tú v2, Metas de la semana, Gimnasios y discos y Ajustes. Ver `TuDemo`.
    case tu
    case tuMetas = "metas"
    case tuGimnasio = "gimnasio"
    case tuAjustes = "ajustes"
    /// «Cómo usar Curlift»: la portada, un tema (`-cenitTema reloj`), su búsqueda (`-cenitGuiaBusca`) y «Pruébalo».
    case guia
    case guiaTema = "guia-tema"
    /// Lo nuevo: la hoja sobre el Inicio y su lugar en Ajustes.
    case novedades
    case novedadesLugar = "novedades-lugar"
    // Tu asistente v1. Ver `AssistantDemo`.
    case tuDias = "tu-dias"
    case asistente
    case asistenteConectar = "asistente-conectar"
    // Claude y ChatGPT: lo que proponen, la hoja de Ajustes y la de conectar. Ver `AssistantDemo`.
    case asistenteRevisar = "asistente-revisar"
    case claudeAjustes = "claude-ajustes"
    case claudeConectar = "claude-conectar"
    // Chat con tu asistente v1. Ver `ChatDemo`.
    case chatVacio = "chat-vacio"
    case chatConversacion = "chat-conversacion"
    // Agregados v1.
    /// La serie 2 del press inclinado la contó el reloj (34 × 9): el aviso con "Corregir" y el relojito bajo el punto.
    case agregadoOrigen = "agregado-origen"
    /// La misma, con la hoja de editar serie hecha abierta: "La contó tu reloj: 9 reps · revísala", "Eran 10" y "Está bien".
    case agregadoOrigenHoja = "agregado-origen-hoja"
    /// El Fin con la frase del resumen bajo el título.
    case agregadoFin = "agregado-fin"
    /// El Fin con "Sube tu Training Max · press banca · 140 → 145" en Récords.
    case agregadoTM = "agregado-tm"
    /// Programa (5/3/1) con "Training Max 145 kg · subió hoy" y "se queda: la AMRAP pedía 5 y salieron 4".
    case agregadoTMPrograma = "agregado-tm-programa"
    /// La galería del sistema de diseño (`CenitDesignGallery`).
    case galeria
    /// Empieza la Live Activity con el ejemplo del diseño (`-cenitLiveState activo|tiempo|pulso`).
    case liveDemo = "live-demo"
    // Pendientes v1.
    /// Tus récords, desde "Todos" de Tu progreso (3 meses).
    case records
    /// Sesión libre recién empezada (0:42), sin ejercicios.
    case libre
    /// Cómo sube del press inclinado, sobre Editar Empuje B.
    case sube
    /// El Fin de Empuje B con la hoja de Compartir (como texto o como imagen).
    case compartir
    /// "Cénit muestra" (condición de compilación MUESTRA): año y medio de historial, abierta en Entrenar, sin
    /// empujar nada, en un almacén en memoria: los datos guardados en el iPhone no se tocan.
    case muestra

    static func fromLaunchArguments(_ defaults: UserDefaults = .standard) -> DemoScreen? {
        #if MUESTRA
        return LaunchFlags.string("cenitScreen", defaults).flatMap(DemoScreen.init(rawValue:)) ?? .muestra
        #elseif VACIA
        // "Cénit vacía" (condición de compilación VACIA): como alguien que acaba de terminar la bienvenida, sin un solo
        // entrenamiento, en un almacén en memoria.
        return LaunchFlags.string("cenitScreen", defaults).flatMap(DemoScreen.init(rawValue:)) ?? .primerHoy
        #elseif DEBUG
        (LaunchFlags.argument("-cenitScreen") ?? LaunchFlags.string("cenitScreen", defaults))
            .flatMap(DemoScreen.init(rawValue:))
        #else
        // La app real nunca abre una demo (y su código de datos de ejemplo ni se compila).
        nil
        #endif
    }

    /// Pasos hechos de los 21 de Empuje B.
    var stepsDone: Int {
        switch self {
        case .hoy, .galeria, .liveDemo: 0
        case .entrenar, .entrenarEntrenamientos, .entrenarCalorias, .rutinas, .rutina, .rutinaSinFoto, .fichaRutina, .editarRutina, .diasRutina, .diasRutinaCambio: 0
        case .programa, .explorar, .entrenarConPrograma, .agregadoTMPrograma: 0
        case .importarOrigen, .importarIA, .importarArchivo, .importarArchivoElegido, .importarRevision, .importarRepetidas: 0
        case .progreso, .historial, .historialRegistrar, .sesionPasada, .sesionPasadaMenu, .sesionPasadaEditar: 0
        case .inicioBienvenida, .inicioObjetivo, .inicioPlan, .inicioHistorial, .primerHoy, .primerProgreso: 0
        case .tu, .tuMetas, .tuGimnasio, .tuAjustes, .guia, .guiaTema, .novedades, .novedadesLugar, .tuDias, .asistente, .asistenteConectar, .asistenteRevisar, .claudeAjustes, .claudeConectar,
             .chatVacio, .chatConversacion: 0
        case .records, .libre, .sube, .muestra: 0
        case .compartir: 21
        case .sesCalentamiento: 0
        case .sesRecord: 2
        case .agregadoOrigen, .agregadoOrigenHoja: 7
        case .agregadoFin, .agregadoTM: 21
        case .sesAbierta, .sesSigue, .sesPendiente, .sesVuelve: 6
        case .hoyEntrenando, .hoyEntrenandoPulso, .sesEnCurso, .sesPeso, .sesReps, .sesTeclado, .sesRir: 7
        case .sesEditarHecha, .sesHojaDescanso, .sesHojaNota, .sesPorque, .sesMenu, .sesReemplazar, .sesOrdenar, .sesSalir, .sesPlan,
             .sesAgregar, .sesAgregarCrear: 7
        case .sesDiscos: 0
        case .sesTipoHecha: 1
        case .sesCronometro: 3
        case .sesLado: 5
        case .finNota: 21
        case .sesQuitado: 6
        case .sesDescansoFC, .sesSiguiente, .sesDescansoTiempo: 8
        case .sesSuperserie: 14
        case .sesTipos: 15
        case .sesUltima: 20
        case .fin, .finSinRecords: 21
        case .finAntes: 16
        // Biblioteca y ficha: la sesión de hoy con el press inclinado a la mitad (34 × 10, 10).
        case .biblioteca, .bibliotecaMusculo, .bibliotecaBuscar, .bibliotecaDeslizar, .fichaSesion, .fichaBiblioteca,
             .fichaMenuSesion, .fichaMenuBiblioteca, .nuevoEjercicio: 8
        }
    }

    /// Los estados de la Biblioteca, la Ficha y Nuevo ejercicio (`LibraryDemo`).
    var isLibrary: Bool {
        [.biblioteca, .bibliotecaMusculo, .bibliotecaBuscar, .bibliotecaDeslizar, .fichaSesion, .fichaBiblioteca,
         .fichaMenuSesion, .fichaMenuBiblioteca, .nuevoEjercicio].contains(self)
    }

    /// Minutos desde que empezó la sesión (9:41) hasta "ahora" en la captura.
    var minutesIn: Double {
        switch self {
        case .hoy, .galeria, .liveDemo: 0
        case .entrenar, .entrenarEntrenamientos, .entrenarCalorias, .rutinas, .rutina, .rutinaSinFoto, .fichaRutina, .editarRutina, .diasRutina, .diasRutinaCambio: 0
        case .programa, .explorar, .entrenarConPrograma, .agregadoTMPrograma: 0
        case .importarOrigen, .importarIA, .importarArchivo, .importarArchivoElegido, .importarRevision, .importarRepetidas: 0
        case .progreso, .historial, .historialRegistrar, .sesionPasada, .sesionPasadaMenu, .sesionPasadaEditar: 0
        case .inicioBienvenida, .inicioObjetivo, .inicioPlan, .inicioHistorial, .primerHoy, .primerProgreso: 0
        case .tu, .tuMetas, .tuGimnasio, .tuAjustes, .guia, .guiaTema, .novedades, .novedadesLugar, .tuDias, .asistente, .asistenteConectar, .asistenteRevisar, .claudeAjustes, .claudeConectar,
             .chatVacio, .chatConversacion: 0
        case .fin, .finSinRecords, .agregadoFin, .agregadoTM, .compartir, .finNota: 56
        case .finAntes: 41
        case .records, .sube, .muestra: 0
        case .libre: 42.0 / 60
        default: 31 + 5.0 / 60
        }
    }

    var opensSession: Bool {
        ![.hoy, .novedades, .hoyEntrenando, .hoyEntrenandoPulso, .galeria, .liveDemo].contains(self) && !isEntrenar && !isProgram && !isProgreso
            && importStep == nil && !isFirstRun && !isTu
    }

    /// Los estados de la pestaña Tú.
    var isTu: Bool { [.tu, .tuMetas, .tuGimnasio, .tuAjustes, .guia, .guiaTema, .novedadesLugar, .tuDias, .asistente, .asistenteConectar, .asistenteRevisar, .claudeAjustes,
                         .claudeConectar, .chatVacio, .chatConversacion].contains(self) }

    /// Los estados de Tu progreso (también el Historial y la sesión pasada, que se abren desde ahí): Entrenar con la ruta
    /// empujada (`HoyView.openDemo`).
    var isProgreso: Bool {
        [.progreso, .historial, .historialRegistrar, .sesionPasada, .sesionPasadaMenu, .sesionPasadaEditar, .records, .muestra].contains(self)
    }

    /// Los estados de programas (se abren desde Rutinas y programas, en Entrenar). Rutinas y programas va aquí: muestra la
    /// tarjeta de tu programa (el del diseño).
    var isProgram: Bool { [.programa, .explorar, .entrenarConPrograma, .agregadoTMPrograma, .rutinas].contains(self) }

    /// Los estados con la constancia del diseño: la pestaña Entrenar, el detalle y el editor, y Esta semana de Tu progreso
    /// con su métrica (`entrenar-entrenamientos`, `entrenar-calorias`: Tu progreso empujado).
    var isEntrenar: Bool {
        [.entrenar, .entrenarEntrenamientos, .entrenarCalorias, .rutina, .rutinaSinFoto, .fichaRutina, .editarRutina, .diasRutina,
         .diasRutinaCambio, .sube].contains(self)
    }

    /// La métrica de "Esta semana" en el render del mismo nombre.
    var metric: WeekMetric {
        switch self {
        case .entrenarEntrenamientos: .workouts
        case .entrenarCalorias: .calories
        default: .minutes
        }
    }

#if DEBUG || MUESTRA || VACIA
    /// Prepara el estado en el modelo de la app.
    @MainActor
    func prepare(app: AppModel, context: ModelContext, today: Date) {
        // `-cenitHoy hecho | racha-rota`: ya entrenaste hoy o la racha rota (sobre la Entrenar de siempre).
        if [.hoy, .novedades, .hoyEntrenando].contains(self) { HoyDemo.prepare(context: context, today: today) }
        #if DEBUG
        // `-cenitLento 12` (pruebas): todo se mueve doce veces más despacio.
        CenitMotion.slowdown = LaunchFlags.double("cenitLento")
        #endif
        // `-cenitSinPeso YES` (capturas): Cuerpo sin lecturas.
        if LaunchFlags.bool("cenitSinPeso") { SimulatedHealth.simulatesBodyMass = false }
        // `-cenitPesoEscaso YES` (capturas): cuatro lecturas en un año, con huecos de meses, como Salud en acceso limitado.
        if LaunchFlags.bool("cenitPesoEscaso") { SimulatedHealth.sparseBodyMass = true }
        // `-cenitPesoUno YES` (capturas): una sola lectura.
        if LaunchFlags.bool("cenitPesoUno") { SimulatedHealth.singleBodyMass = true }
        guard self != .hoy, self != .novedades, self != .galeria, self != .liveDemo, importStep == nil else { return }
        if isFirstRun {
            prepareFirstRun(app: app, context: context, today: today)
            return
        }
        if isProgreso {
                        ProgresoDemo.prepare(app: app, context: context, today: today)
            return
        }
        if isTu {
            TuDemo.prepare(app: app, context: context, today: today)
            return
        }
        if isLibrary {
            LibraryDemo.prepare(self, app: app, context: context, today: today)
            return
        }
        if isProgram {
            app.tab = .entrenar
            if self == .agregadoTMPrograma {
                ProgramDemo.prepareTrainingMax(context: context, today: today)
            } else if self != .explorar {
                ProgramDemo.prepare(context: context, today: today)
            }
            return
        }
        if isEntrenar {
            app.tab = .entrenar
            Self.seedConsistency(context: context, today: today)
            WeeklyGoals.current(in: context).metric = metric
            try? context.save()
            return
        }
        #if DEBUG && targetEnvironment(simulator)
        // Captura del componente real con pulso simulado y reloj en marcha. Las capturas fijas no cambian.
        if self == .sesDescansoFC, LaunchFlags.bool("cenitAnimarPulso") {
            let key = Seed.pushKey
            guard let routine = try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first else { return }
            let clock = SystemClock()
            let now = clock.now
            let start = now.addingTimeInterval(-minutesIn * 60)
            let model = Self.push(routine: routine, context: context, start: start, clock: clock, rest: restSetting)
            let secondsBetweenSets: TimeInterval = 150
            model.simulate(count: stepsDone, from: start, spacing: secondsBetweenSets)
            model.simulateRest(startedAt: now.addingTimeInterval(-8))
            app.setClock(clock)
            app.adopt(model, presented: true)
            return
        }
        #endif
        let now = today.addingTimeInterval(minutesIn * 60)
        let clock = FixedClock(now: now)
        app.setClock(clock)
        if self == .libre {
            app.adopt(SessionModel(freeWith: context, clock: clock, start: today), presented: true)
            return
        }
        let model: SessionModel?
        if self == .sesTipos {
            model = Self.legsCases(context: context, start: today, clock: clock)
        } else if isGym {
            model = Self.gymCases(context: context, start: today, clock: clock)
        } else {
            let key = Seed.pushKey
            guard let routine = try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first
            else { return }
            model = Self.push(routine: routine, context: context, start: today, clock: clock, rest: restSetting)
        }
        guard let model else { return }
        let start = today
        let spacing = min(150, (minutesIn * 60 - 60) / Double(max(stepsDone, 1)))
        switch self {
        case .sesRir:
            model.simulate(count: stepsDone, from: start, spacing: spacing)
            model.complete()
        case .fin, .finSinRecords, .finAntes, .agregadoFin, .agregadoTM, .compartir, .finNota:
            model.simulate(count: stepsDone, from: start, spacing: spacing)
            model.finish()
            if self == .finSinRecords { model.demoDropRecords() }
            model.setSessionEffort(.veryHard)
            if self == .finNota { model.setNote(String(localized: "Me molestó el hombro izquierdo en el press. La próxima, calentar más.")) }
            if self == .agregadoTM { model.simulateTrainingMax([ProgramDemo.benchTrainingMaxUp(at: now)]) }
        case .agregadoOrigen, .agregadoOrigenHoja:
            // La serie 2 del press inclinado: el reloj la marcó con 9 reps (se planearon 10), 4 s antes de ahora.
            model.simulate(count: stepsDone, from: start, spacing: spacing)
            model.completeFromWatch(WatchSetReport(ref: model.current, start: now.addingTimeInterval(-40),
                                                   end: now.addingTimeInterval(-4), estimatedReps: 9, confidence: 0.8,
                                                   repConfidence: 0.8, mobility: .moving))
            model.endRest(ready: false)
        case .sesTipos:
            model.simulate(count: stepsDone, from: start, spacing: spacing)
            model.showsLegend = true
        case .sesCronometro:
            model.simulate(count: stepsDone, from: start, spacing: spacing)
            model.simulateStopwatch(startedAt: now.addingTimeInterval(-23))
        case .sesLado:
            // La primera búlgara se hizo solo del izquierdo: la placa propone el derecho.
            model.simulate(count: stepsDone, from: start, spacing: spacing)
            model.setSide(.left)
            model.complete()
            model.endRest(ready: false)
        default:
            model.simulate(count: stepsDone, from: start, spacing: spacing)
        }
        switch self {
        case .sesPeso: model.toggle(.weight)
        case .sesReps: model.toggle(.reps)
        case .sesTeclado: model.toggle(.keypad)
        case .sesDescansoFC: model.simulateRest(startedAt: now.addingTimeInterval(-84))
        case .sesDescansoTiempo, .hoyEntrenando, .sesSigue: model.simulateRest(startedAt: now.addingTimeInterval(-72))
        case .sesPendiente: model.doNow(model.session.exercises[4].id)
        case .sesVuelve:
            model.doNow(model.session.exercises[4].id)
            model.simulate(count: 3, from: now.addingTimeInterval(-400), spacing: spacing)
            model.simulateRest(startedAt: now.addingTimeInterval(-30))
        case .hoyEntrenandoPulso: model.simulateRest(startedAt: now.addingTimeInterval(-84))
        default: break
        }
        prepareSubflow(model)
        app.adopt(model, presented: opensSession)
    }

    /// Abre la hoja o el modo del subflujo, como en el render del mismo nombre.
    @MainActor
    private func prepareSubflow(_ model: SessionModel) {
        let incline = "incline-db-press"
        switch self {
        case .sesEditarHecha: model.destination = .editDoneSet(SetRef(slot: incline, index: 0))
        case .agregadoOrigenHoja: model.destination = .editDoneSet(SetRef(slot: incline, index: 1))
        case .sesHojaDescanso: if let ref = model.current { model.destination = .rest(ref) }
        case .sesHojaNota:
            model.saveNote(slot: incline, pinned: String(localized: "Banco en la muesca 3. Mancuernas del rack izquierdo."), today: nil)
            model.destination = .note(slot: incline)
        case .sesPorque: model.destination = .why(slot: incline)
        case .sesMenu: model.destination = .exerciseMenu(slot: incline)
        case .sesReemplazar: model.destination = .replace(slot: incline)
        case .sesOrdenar:
            model.isReordering = true
            model.liftedBlock = model.session.blocks.first { $0.contains("lateral-raise") }
        case .sesQuitado: model.removeExercise(incline)
        case .sesSalir: model.destination = .exit
        case .sesPlan: model.destination = .plan
        case .sesAgregar, .sesAgregarCrear: model.destination = .addExercise
        case .sesTipoHecha: model.destination = .editDoneSet(SetRef(slot: "bench-press", index: 0))
        default: break
        }
    }

    /// Los estados de la sesión en el gimnasio con su rutina de prueba.
    private var isGym: Bool { [.sesDiscos, .sesTipoHecha, .sesCronometro, .sesLado].contains(self) }

    /// Press banca con barra (102.5 × 5), paseo del granjero (40 s con 24 kg) y búlgaras por lado (20 × 10).
    @MainActor
    private static func gymCases(context: ModelContext, start: Date, clock: FixedClock) -> SessionModel? {
        LibraryCatalog.ensure(in: context)
        func exercise(_ key: String) -> Exercise? {
            try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first
        }
        guard let bench = exercise("bench-press"), let farmer = exercise("farmer-walk"),
              let bulgarian = exercise("bulgarian-split-squat") else { return nil }
        let exercises: [SessionExercise] = [
            SessionExercise(exerciseID: bench.key, name: bench.localizedName, sets: Array(repeating: .work(102.5, reps: 5), count: 3)),
            SessionExercise(exerciseID: farmer.key, name: farmer.localizedName,
                            sets: Array(repeating: .timed(seconds: 40, weight: 24), count: 2)),
            SessionExercise(exerciseID: bulgarian.key, name: bulgarian.localizedName,
                            sets: Array(repeating: SetSpec(kind: .unilateral, weight: 20, reps: 10), count: 4)),
        ]
        let session = WorkoutSession(routineID: Seed.legsKey, routineName: String(localized: "Pierna"), exercises: exercises,
                                     restPreferences: RestPreferences(always: .defaultRecovery), startedAt: start)
        let empty = TrainingHistory(workouts: [])
        var info: [String: ExerciseInfo] = [:]
        for ex in [bench, farmer, bulgarian] { info[ex.key] = Planner.info(for: ex, history: empty) }
        info[bench.key]?.lastTime = SetPerformance(weight: 100, reps: 5)
        let store = SessionStore(context: context, routineName: session.routineName, routineKey: Seed.legsKey, type: .pierna,
                                 startedAt: start)
        return SessionModel(session: session, info: info, type: .pierna, routineKey: Seed.legsKey, store: store, clock: clock)
    }

    /// El modo de descanso del diseño: pulso (−30 %) salvo en las capturas de descanso por tiempo.
    private var restSetting: RestSetting {
        switch self {
        case .sesDescansoTiempo, .hoyEntrenando, .sesSigue, .sesVuelve: .automatic
        default: .defaultRecovery
        }
    }

    // MARK: Constancia del diseño

    /// Las 17 semanas de la constancia del diseño (el mismo generador: semilla 11, el plan de la semana, un día de descanso
    /// cambiado por Empuje de vez en cuando y la semana 10 sin entrenar). Las cinco semanas sembradas se ajustan a ese
    /// dibujo; la vez pasada de Empuje B pasa al domingo 18 (como "La última vez" de `RutinaV2`).
    @MainActor
    static func seedConsistency(context: ModelContext, today: Date) {
        let calendar = WeekPlan.calendar
        guard let thisMonday = WeekPlan.week(containing: today).first,
              let start = calendar.date(byAdding: .day, value: -16 * 7, to: thisMonday) else { return }
        let routines = (try? context.fetch(FetchDescriptor<Routine>())) ?? []
        let byType: [String: Routine] = [
            "pierna": routines.first { $0.key == Seed.legsKey }, "tiron": routines.first { $0.key == Seed.pullKey },
            "full": routines.first { $0.key == Seed.fullKey }, "empuje": routines.first { $0.key == Seed.pushKey },
        ].compactMapValues { $0 }
        let workouts = ((try? context.fetch(FetchDescriptor<Workout>())) ?? []).filter { $0.endedAt != nil }
        let plan: [String?] = ["pierna", "tiron", "full", "empuje", nil, "tiron", nil]
        var seed = 11
        func random() -> Double {
            seed = (seed * 9301 + 49297) % 233280
            return Double(seed) / 233280
        }
        var movedPush: Workout?
        for week in 0..<16 {
            for day in 0..<7 {
                let value = random()
                var kind = plan[day]
                if kind != nil, value < 0.18 { kind = nil }
                if plan[day] == nil, value > 0.88 { kind = "empuje" }
                if week == 9 { kind = nil }
                guard let date = calendar.date(byAdding: .day, value: week * 7 + day, to: start) else { continue }
                let existing = workouts.filter { calendar.isDate($0.startedAt, inSameDayAs: date) }
                if kind == nil {
                    for workout in existing {
                        // La vez pasada de Empuje B (jueves 15) se queda: se mueve al domingo 18.
                        if week == 15, workout.routineKey == Seed.pushKey { movedPush = workout } else { context.delete(workout) }
                    }
                    continue
                }
                guard existing.isEmpty, let kind, let routine = byType[kind],
                      let startedAt = calendar.date(bySettingHour: 19, minute: 0, second: 0, of: date) else { continue }
                if week == 15, kind == "empuje", let movedPush {
                    let length = (movedPush.endedAt ?? movedPush.startedAt).timeIntervalSince(movedPush.startedAt)
                    let shift = startedAt.timeIntervalSince(movedPush.startedAt)
                    movedPush.startedAt = startedAt
                    movedPush.endedAt = startedAt.addingTimeInterval(length)
                    for set in movedPush.sets ?? [] { set.completedAt = set.completedAt.addingTimeInterval(shift) }
                    continue
                }
                let workout = Workout(startedAt: startedAt, routineName: routine.name, routineKey: routine.key, type: routine.trainingType)
                workout.endedAt = startedAt.addingTimeInterval(Double(routine.estimatedMinutes) * 60)
                workout.activeKilocalories = Seed.kilocalories[routine.key]
                context.insert(workout)
            }
        }
        try? context.save()
    }

    // MARK: Sesiones del diseño

    /// Empuje B (21 pasos) con la vez pasada sembrada.
    @MainActor
    static func push(routine: Routine, context: ModelContext, start: Date, clock: SessionClock, rest: RestSetting) -> SessionModel {
        let history = TrainingHistory(context: context, before: start)
        let plan = Planner.plan(for: routine, history: history, now: start)
        let session = WorkoutSession(routineID: routine.key, routineName: routine.localizedName, exercises: plan.exercises,
                                     history: history.recordBook(), restPreferences: RestPreferences(always: rest), startedAt: start)
        let store = SessionStore(context: context, routineName: routine.localizedName, routineKey: routine.key,
                                 type: routine.trainingType, startedAt: start)
        return SessionModel(session: session, info: plan.info, type: routine.trainingType, routineKey: routine.key,
                            store: store, clock: clock)
    }

    /// "Todos los tipos de serie" (`datos: casos` del diseño): Pierna con calentamiento, por lado, un reemplazo, una primera
    /// vez, al fallo, por tiempo y un ejercicio saltado.
    @MainActor
    private static func legsCases(context: ModelContext, start: Date, clock: FixedClock) -> SessionModel? {
        func exercise(_ key: String) -> Exercise? {
            try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first
        }
        guard let squat = exercise("squat"), let bulgarian = exercise("bulgarian-split-squat"), let hack = exercise("hack-squat"),
              let press = exercise("leg-press"), let curl = exercise("seated-leg-curl"), let pullUp = exercise("pull-up"),
              let plank = exercise("plank"), let calf = exercise("calf-raise") else { return nil }
        let unilateral = SetSpec(kind: .unilateral, weight: 20, reps: 10)
        let exercises: [SessionExercise] = [
            SessionExercise(exerciseID: squat.key, name: squat.localizedName,
                            sets: [.warmup(40, reps: 10), .warmup(70, reps: 5), .warmup(90, reps: 3)]
                                + Array(repeating: .work(110, reps: 5), count: 3)),
            SessionExercise(exerciseID: bulgarian.key, name: bulgarian.localizedName, sets: Array(repeating: unilateral, count: 3)),
            SessionExercise(exerciseID: hack.key, name: hack.localizedName, sets: Array(repeating: .work(180, reps: 12), count: 3)),
            SessionExercise(exerciseID: curl.key, name: curl.localizedName, sets: Array(repeating: .work(40, reps: 12), count: 3)),
            SessionExercise(exerciseID: pullUp.key, name: pullUp.localizedName,
                            sets: [.work(5, reps: 6), .work(5, reps: 6), SetSpec(kind: .failure, weight: 5, reps: 6)]),
            SessionExercise(exerciseID: plank.key, name: plank.localizedName, sets: Array(repeating: .timed(seconds: 60), count: 3)),
            SessionExercise(exerciseID: calf.key, name: calf.localizedName, sets: Array(repeating: .work(60, reps: 15), count: 3)),
        ]
        let book = RecordBook(history: [squat.key: [SetPerformance(weight: 105, reps: 5)], pullUp.key: [SetPerformance(weight: 5, reps: 6)],
                                        bulgarian.key: [SetPerformance(weight: 20, reps: 10)], press.key: [SetPerformance(weight: 180, reps: 12)]])
        var session = WorkoutSession(routineID: Seed.legsKey, routineName: String(localized: "Pierna"), exercises: exercises,
                                     history: book, restPreferences: RestPreferences(always: .defaultRecovery), startedAt: start)
        session.replaceExercise(hack.key, with: press.key, name: press.localizedName, scope: .today, reason: .busy)
        session.skipExercise(calf.key)
        let empty = TrainingHistory(workouts: [])
        var info: [String: ExerciseInfo] = [:]
        for (ex, note, last) in [(squat, String(localized: "Rack 1"), SetPerformance(weight: 105, reps: 5)),
                                 (bulgarian, nil, SetPerformance(weight: 20, reps: 10)),
                                 (press, nil, SetPerformance(weight: 180, reps: 12)),
                                 (pullUp, String(localized: "la última al fallo"), SetPerformance(weight: 5, reps: 6)),
                                 (plank, nil, SetPerformance(weight: 0, reps: 45)),
                                 (calf, nil, SetPerformance(weight: 60, reps: 15))] as [(Exercise, String?, SetPerformance)] {
            var value = Planner.info(for: ex, note: note, history: empty)
            value.lastTime = last
            info[ex.key] = value
        }
        info[curl.key] = Planner.info(for: curl, history: empty)
        info[hack.key] = Planner.info(for: hack, history: empty)
        let store = SessionStore(context: context, routineName: session.routineName, routineKey: Seed.legsKey, type: .pierna,
                                 startedAt: start)
        return SessionModel(session: session, info: info, type: .pierna, routineKey: Seed.legsKey, store: store, clock: clock)
    }
#endif
}
