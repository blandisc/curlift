import Foundation

/// Los textos del Apple Watch: su propio catálogo (`Resources/Watch.xcstrings`, español base e inglés).
///
/// Todo texto de la app del reloj sale de aquí, también los de VoiceOver. Los números llegan ya formateados cuando
/// dependen de la unidad (`CenitFormat.weight`, `CenitFormat.mass`).
public enum WatchText {
    /// El catálogo del reloj (`Watch.xcstrings`).
    public static let table = "Watch"
    public static var bundle: Bundle { language ?? .module }
    /// Solo las pruebas: el catálogo de un idioma (`es.lproj`), para dibujar las pantallas en español aunque la Mac esté en
    /// inglés.
    @TaskLocal public static var language: Bundle?
    /// El catálogo en ese idioma («es», «en»), dentro del paquete.
    public static func catalog(_ code: String) -> Bundle? {
        Bundle.module.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:))
    }

    /// El «·» nunca empieza renglón; va pegado a lo de antes con un
    /// espacio duro. Todo texto del reloj con «·» pasa por aquí (lo revisa `WatchGlassRuleTests`).
    public static func glued(_ text: String) -> String {
        text.replacingOccurrences(of: " · ", with: "\u{00A0}· ")
    }

    // MARK: Ficha del ejercicio

    public static var exerciseHint: String { String(localized: "Abrir ficha del ejercicio", table: table, bundle: bundle) }
    public static var exerciseTechnique: String { String(localized: "Técnica", table: table, bundle: bundle) }
    public static var exerciseMuscles: String { String(localized: "Músculos", table: table, bundle: bundle) }
    public static var exerciseEquipment: String { String(localized: "Equipo", table: table, bundle: bundle) }
    public static var exerciseAlternatives: String { String(localized: "Alternativas", table: table, bundle: bundle) }
    public static var exerciseProgress: String { String(localized: "Progreso", table: table, bundle: bundle) }
    public static var exerciseHistory: String { String(localized: "Historial", table: table, bundle: bundle) }
    public static var exerciseNote: String { String(localized: "Tu nota", table: table, bundle: bundle) }
    public static var exerciseMax: String { String(localized: "1RM estimado", table: table, bundle: bundle) }
    public static var exerciseChange: String { String(localized: "Cambio en 30 días", table: table, bundle: bundle) }
    public static var exerciseLast: String { String(localized: "Última vez", table: table, bundle: bundle) }
    public static var exerciseBest: String { String(localized: "Tu mejor marca", table: table, bundle: bundle) }
    public static var exerciseVideo: String { String(localized: "Video en iPhone", table: table, bundle: bundle) }
    public static var exerciseSent: String { String(localized: "Solicitud enviada al iPhone", table: table, bundle: bundle) }
    public static var exerciseConnect: String { String(localized: "Busca este ejercicio en Biblioteca en tu iPhone para ver el video.", table: table, bundle: bundle) }
    public static var exerciseUnavailable: String { String(localized: "La ficha aún no está disponible en el reloj.", table: table, bundle: bundle) }
    public static var exerciseEmpty: String { String(localized: "Sin series anteriores", table: table, bundle: bundle) }
    public static var switchTo: String { String(localized: "Cambiar por", table: table, bundle: bundle) }
    public static var perSide: String { String(localized: "Discos por lado", table: table, bundle: bundle) }
    public static var barOnly: String { String(localized: "Solo la barra", table: table, bundle: bundle) }
    /// Los discos no arman el peso exacto: cuánto suman y cuánto tocaba.
    public static func platesOff(_ total: String, _ wanted: String) -> String {
        String(localized: "Suman \(total), no \(wanted)", table: table, bundle: bundle)
    }
    public static var restEnded: String { String(localized: "Terminó el descanso", table: table, bundle: bundle) }
    public static var exerciseBack: String { String(localized: "Volver a la sesión", table: table, bundle: bundle) }

    // MARK: Arriba

    /// "Serie 3 de 3".
    public static func set(_ number: Int, of count: Int) -> String {
        String(localized: "Serie \(number) de \(count)", table: table, bundle: bundle)
    }

    /// "Serie 3 hecha".
    public static func setDone(_ number: Int) -> String {
        String(localized: "Serie \(number) hecha", table: table, bundle: bundle)
    }

    /// "Sigue 1 de 3".
    public static func next(_ number: Int, of count: Int) -> String {
        String(localized: "Sigue \(number) de \(count)", table: table, bundle: bundle)
    }

    /// "Sin iPhone 2/5" (el ejercicio 2 de 5).
    public static func noPhone(_ number: Int, of count: Int) -> String {
        String(localized: "Sin iPhone \(number)/\(count)", table: table, bundle: bundle)
    }

    // MARK: El número

    /// "¿Fueron 10 reps?".
    public static func wereThereReps(_ reps: Int) -> String {
        String(localized: "¿Fueron \(reps) reps?", table: table, bundle: bundle)
    }

    /// "reps", junto al número.
    public static var reps: String { String(localized: "reps", table: table, bundle: bundle) }

    /// "s", junto a los segundos de una serie por tiempo.
    public static var seconds: String { String(localized: "s", table: table, bundle: bundle) }

    /// "kg × 10" o "32 × 10".
    public static func times(_ left: String, _ reps: Int) -> String {
        String(localized: "\(left) × \(reps)", table: table, bundle: bundle)
    }

    /// "de 2:00".
    public static func of(_ total: String) -> String {
        String(localized: "de \(total)", table: table, bundle: bundle)
    }


    // MARK: Abajo del número

    /// "Antes 32 × 10 · sube 2 kg".
    public static func lastTime(_ load: String, up: String) -> String {
        glued(String(localized: "Antes \(load) · \(up)", table: table, bundle: bundle))
    }

    /// "Antes 32 × 10".
    public static func lastTime(_ load: String) -> String {
        String(localized: "Antes \(load)", table: table, bundle: bundle)
    }

    public static var firstTime: String { String(localized: "Primera vez", table: table, bundle: bundle) }

    /// "sube 2 kg".
    public static func up(_ mass: String) -> String {
        String(localized: "sube \(mass)", table: table, bundle: bundle)
    }

    /// "sube 2 reps".
    public static func upReps(_ reps: Int) -> String {
        String(localized: "sube \(reps) reps", table: table, bundle: bundle)
    }

    public static var turnCrown: String { String(localized: "Gira si contó mal", table: table, bundle: bundle) }

    /// "3 series por mandar".
    public static func toSend(_ count: Int) -> String {
        String(localized: "\(count) series por mandar", table: table, bundle: bundle)
    }

    public static var allSent: String { String(localized: "Todo enviado", table: table, bundle: bundle) }

    // MARK: Botones

    public static var done: String { String(localized: "Hecha", table: table, bundle: bundle) }
    /// «Corregir» (no «Cambiar»): dice lo que hace, arreglar lo que se anotó.
    public static var change: String { String(localized: "Corregir", table: table, bundle: bundle) }
    public static var save: String { String(localized: "Guardar", table: table, bundle: bundle) }
    public static var start: String { String(localized: "Empezar", table: table, bundle: bundle) }
    public static var endWorkout: String { String(localized: "Terminar entrenamiento", table: table, bundle: bundle) }

    // MARK: Fuera del entrenamiento

    public static var today: String { String(localized: "Hoy", table: table, bundle: bundle) }
    /// "5 ejercicios".
    public static func exercises(_ count: Int) -> String {
        String(localized: "\(count) ejercicios", table: table, bundle: bundle)
    }
    public static var openPhone: String { String(localized: "Abre Curlift en tu iPhone", table: table, bundle: bundle) }
    public static var toDownload: String {
        String(localized: "Así baja tu rutina al reloj", table: table, bundle: bundle)
    }
    public static var connecting: String { String(localized: "Conectando con tu iPhone", table: table, bundle: bundle) }
    public static var loadingPhoneWorkout: String { String(localized: "Cargando tu entrenamiento", table: table, bundle: bundle) }
    public static var finished: String { String(localized: "Terminaste", table: table, bundle: bundle) }
    public static var savedToHealth: String { String(localized: "Se guardó en Salud", table: table, bundle: bundle) }

    // MARK: Tus rutinas

    /// El título de la lista de rutinas del reloj.
    public static var yourRoutines: String { String(localized: "Tus rutinas", table: table, bundle: bundle) }
    /// Arriba, cuando elegiste otra que no es la de hoy.
    public static var chosen: String { String(localized: "Elegida", table: table, bundle: bundle) }
    /// «Descartar» sin iPhone y su pregunta.
    public static var discard: String { String(localized: "Descartar", table: table, bundle: bundle) }
    public static var discardQuestion: String { String(localized: "¿Descartar?", table: table, bundle: bundle) }
    public static var notSavedAnywhere: String { String(localized: "No se guardó en Salud ni en Curlift", table: table, bundle: bundle) }

    // MARK: Sesiones esperando

    /// "2 sesiones esperando": lo hecho sin iPhone que lleva más de un día sin llegar.
    public static func sessionsWaiting(_ count: Int) -> String {
        String(localized: "\(count) sesiones esperando", table: table, bundle: bundle)
    }
    public static var openPhoneForHistory: String {
        String(localized: "Abre Curlift en tu iPhone para verlas en tu historial", table: table, bundle: bundle)
    }

    // MARK: Cambiar

    public static var weight: String { String(localized: "Peso", table: table, bundle: bundle) }
    public static var repsTitle: String { String(localized: "Reps", table: table, bundle: bundle) }

    // MARK: VoiceOver

    /// "34 kilos, 10 repeticiones".
    public static func loadAccessibility(_ weight: String, reps: Int, pounds: Bool) -> String {
        pounds
            ? String(localized: "\(weight) libras, \(reps) repeticiones", table: table, bundle: bundle)
            : String(localized: "\(weight) kilos, \(reps) repeticiones", table: table, bundle: bundle)
    }

    /// "10 repeticiones".
    public static func repsAccessibility(_ reps: Int) -> String {
        String(localized: "\(reps) repeticiones", table: table, bundle: bundle)
    }

    /// "45 segundos".
    public static func secondsAccessibility(_ seconds: Int) -> String {
        String(localized: "\(seconds) segundos", table: table, bundle: bundle)
    }

    /// "Quedan 0:48 de descanso, de 2:00".
    public static func restLeft(_ left: String, of total: String) -> String {
        String(localized: "Quedan \(left) de descanso, de \(total)", table: table, bundle: bundle)
    }

    /// "Llevas 1:12 de descanso".
    public static func restSoFar(_ elapsed: String) -> String {
        String(localized: "Llevas \(elapsed) de descanso", table: table, bundle: bundle)
    }

    /// "Pulso 118".
    public static func heartRate(_ bpm: Int) -> String {
        String(localized: "Pulso \(bpm)", table: table, bundle: bundle)
    }

    /// "Tiempo de la sesión 31:05".
    public static func sessionTime(_ time: String) -> String {
        String(localized: "Tiempo de la sesión \(time)", table: table, bundle: bundle)
    }

    /// "Hace 0:04".
    public static func ago(_ time: String) -> String {
        String(localized: "Hace \(time)", table: table, bundle: bundle)
    }

    /// "2 de 3 series hechas".
    public static func setsDone(_ done: Int, of count: Int) -> String {
        String(localized: "\(done) de \(count) series hechas", table: table, bundle: bundle)
    }

    public static var crownHint: String {
        String(localized: "Gira la Digital Crown para corregir", table: table, bundle: bundle)
    }

    /// "Se confirma sola en 4 segundos".
    public static func confirmsIn(_ seconds: Int) -> String {
        String(localized: "Se confirma sola en \(seconds) segundos", table: table, bundle: bundle)
    }

    // MARK: Contó la serie

    /// "planeadas", junto al número cuando el reloj no contó.
    public static var planned: String { String(localized: "planeadas", table: table, bundle: bundle) }
    public static var notCountedHere: String {
        glued(String(localized: "Aquí no cuento · gira", table: table, bundle: bundle))
    }
    public static var couldNotCount: String {
        glued(String(localized: "No pude contar · gira", table: table, bundle: bundle))
    }
    /// "Anotar 12": el reloj no contó y se anotan las planeadas (el botón dice qué hace, no "Bien" a secas).
    public static func logReps(_ reps: Int) -> String { String(localized: "Anotar \(reps)", table: table, bundle: bundle) }
    /// "¿10 o 9 reps?".
    public static func orReps(_ a: Int, _ b: Int) -> String {
        String(localized: "¿\(a) o \(b) reps?", table: table, bundle: bundle)
    }
    public static var notSure: String { String(localized: "No estoy seguro: revisa", table: table, bundle: bundle) }
    /// "Sí, 10".
    /// «Sí, 10 reps»: el botón dice lo que se guarda.
    public static func yesReps(_ reps: Int) -> String { String(localized: "Sí, \(reps) reps", table: table, bundle: bundle) }
    public static var notASet: String { String(localized: "No fue una serie", table: table, bundle: bundle) }
    public static var onlyEnd: String { String(localized: "Aquí solo marco el final", table: table, bundle: bundle) }

    // MARK: En serie

    /// "✓ Serie 3".
    public static func marked(_ number: Int) -> String { String(localized: "✓ Serie \(number)", table: table, bundle: bundle) }
    /// "Récord posible · antes 34 × 10".
    public static func recordPossible(before load: String) -> String {
        glued(String(localized: "Récord posible · antes \(load)", table: table, bundle: bundle))
    }
    public static var recordPossible: String { String(localized: "Récord posible", table: table, bundle: bundle) }
    /// "Récord · Press inclinado".
    public static func newRecord(_ exercise: String) -> String {
        glued(String(localized: "Récord · \(exercise)", table: table, bundle: bundle))
    }
    public static var crownWeight: String { String(localized: "Gira la corona para el peso", table: table, bundle: bundle) }
    /// "Drop · 2 de 3".
    public static func kindSet(_ kind: String, _ number: Int, of count: Int) -> String {
        glued(String(localized: "\(kind) · \(number) de \(count)", table: table, bundle: bundle))
    }
    public static var warmup: String { String(localized: "Calentamiento", table: table, bundle: bundle) }
    public static var failure: String { String(localized: "Al fallo", table: table, bundle: bundle) }
    public static var drop: String { String(localized: "Drop", table: table, bundle: bundle) }
    public static var amrap: String { String(localized: "AMRAP", table: table, bundle: bundle) }
    public static var restPause: String { String(localized: "Rest-pause", table: table, bundle: bundle) }
    public static var myoReps: String { String(localized: "Myo-reps", table: table, bundle: bundle) }
    public static var cluster: String { String(localized: "Cluster", table: table, bundle: bundle) }
    public static var emom: String { String(localized: "EMOM", table: table, bundle: bundle) }
    public static var oneSide: String { String(localized: "Un lado", table: table, bundle: bundle) }

    // MARK: Descanso

    /// "zona 3".
    public static func zone(_ zone: Int) -> String { String(localized: "zona \(zone)", table: table, bundle: bundle) }

    // MARK: Controles y rutina

    public static var pause: String { String(localized: "Pausar", table: table, bundle: bundle) }
    public static var resume: String { String(localized: "Seguir", table: table, bundle: bundle) }
    public static var finish: String { String(localized: "Terminar", table: table, bundle: bundle) }
    /// La confirmación de "Terminar".
    public static var finishQuestion: String { String(localized: "¿Terminar el entrenamiento?", table: table, bundle: bundle) }
    /// La pregunta corta, con lo que llevas abajo en grande.
    public static var finishShort: String { String(localized: "¿Terminar?", table: table, bundle: bundle) }
    /// "2 de 6 series".
    public static func setsOf(_ done: Int, _ total: Int) -> String {
        String(localized: "\(done) de \(total) series", table: table, bundle: bundle)
    }
    /// "Llevas 12 de 16 series".
    public static func setsSoFar(_ done: Int, of total: Int) -> String {
        String(localized: "Llevas \(done) de \(total) series", table: table, bundle: bundle)
    }
    /// RETOMAR-A: lo que quedó de una rutina que el reloj cerró a medias («Quedó a medias», «8 de 16 series · hace 12 min»).
    public static var leftHalfway: String { String(localized: "Quedó a medias", table: table, bundle: bundle) }
    public static func minutesAgo(_ minutes: Int) -> String {
        minutes < 60 ? String(localized: "hace \(minutes) min", table: table, bundle: bundle)
            : String(localized: "hace \(minutes / 60) h", table: table, bundle: bundle)
    }
    public static var keepTraining: String { String(localized: "Seguir entrenando", table: table, bundle: bundle) }
    public static var paused: String { String(localized: "En pausa", table: table, bundle: bundle) }
    public static var routine: String { String(localized: "Rutina", table: table, bundle: bundle) }
    /// "2/3".
    public static func doneOf(_ done: Int, _ total: Int) -> String {
        String(localized: "\(done)/\(total)", table: table, bundle: bundle)
    }
    /// "Ir a Fondos".
    public static func goTo(_ exercise: String) -> String { String(localized: "Ir a \(exercise)", table: table, bundle: bundle) }

    // MARK: Hoy y el resumen

    public static var todayIs: String { String(localized: "Hoy toca", table: table, bundle: bundle) }
    /// "+4 más".
    public static func more(_ count: Int) -> String { String(localized: "+\(count) más", table: table, bundle: bundle) }
    /// "3 series".
    public static func setsCount(_ sets: Int) -> String {
        String(localized: "\(sets) series", table: table, bundle: bundle)
    }
    /// "4×8".
    public static func setsByReps(_ sets: Int, _ reps: Int) -> String {
        String(localized: "\(sets)×\(reps)", table: table, bundle: bundle)
    }
    public static var minutes: String { String(localized: "min", table: table, bundle: bundle) }
    public static var setsTitle: String { String(localized: "Series", table: table, bundle: bundle) }
    public static var close: String { String(localized: "Listo", table: table, bundle: bundle) }

    // MARK: Grabar movimiento

    public static var autoDetect: String { String(localized: "Marcar las series solo", table: table, bundle: bundle) }

    public static var recordMotion: String { String(localized: "Grabar movimiento", table: table, bundle: bundle) }


    // MARK:

    /// Después de "Hecha".
    public static var howManyReps: String { String(localized: "¿Cuántas reps?", table: table, bundle: bundle) }
    /// "reps · con 34 kg", bajo el número que se corrige.
    public static func repsWith(_ load: String) -> String {
        glued(String(localized: "reps · con \(load)", table: table, bundle: bundle))
    }
    /// "reps · 34 kg".
    public static func repsAt(_ load: String) -> String {
        glued(String(localized: "reps · \(load)", table: table, bundle: bundle))
    }
    public static var turnCrownIfOther: String {
        String(localized: "Gira si fueron otras", table: table, bundle: bundle)
    }
    /// «Listo» que guarda lo que se ve (las reps, el final). En inglés «Save», no el «Close» de `close`.
    public static var ready: String { String(localized: "listo.guarda", defaultValue: "Listo", table: table, bundle: bundle) }
    public static var undo: String { String(localized: "Deshacer", table: table, bundle: bundle) }
    /// "Se queda en 3 segundos" (VoiceOver del botón "Listo").
    public static func staysIn(_ seconds: Int) -> String {
        String(localized: "Se queda en \(seconds) segundos", table: table, bundle: bundle)
    }
    /// "Ejercicio 2 de 5", arriba en la primera serie de cada ejercicio y en el descanso que cambia de ejercicio.
    public static func exercise(_ number: Int, of count: Int) -> String {
        String(localized: "Ejercicio \(number) de \(count)", table: table, bundle: bundle)
    }
    /// Con iPhone, pero sin conexión.
    public static var phoneUnreachable: String {
        String(localized: "Sin conexión al iPhone", table: table, bundle: bundle)
    }
    /// Una vez, al quedarse sin iPhone.
    public static var savedOnWatch: String { String(localized: "Se guarda en tu reloj", table: table, bundle: bundle) }
    /// El resumen de un entrenamiento sin iPhone.
    public static var arrivesLater: String {
        String(localized: "Llega a Curlift cuando tu iPhone esté cerca", table: table, bundle: bundle)
    }
    public static var anotherSet: String { String(localized: "Otra serie", table: table, bundle: bundle) }
    public static var skipExercise: String { String(localized: "Saltar ejercicio", table: table, bundle: bundle) }
    /// Elegir otro ejercicio (Controles) y la lista para elegirlo: «Sigue» y «o hacer ahora».
    public static var anotherExercise: String { String(localized: "Otro ejercicio", table: table, bundle: bundle) }
    public static var upNext: String { String(localized: "Sigue", table: table, bundle: bundle) }
    public static var orDoNow: String { String(localized: "o hacer ahora", table: table, bundle: bundle) }

    // MARK

    /// "Serie 3" (en color) y "de 4" (en gris).
    public static func setNumber(_ number: Int) -> String {
        String(localized: "Serie \(number)", table: table, bundle: bundle)
    }

    public static func ofCount(_ count: Int) -> String {
        String(localized: "de \(count)", table: table, bundle: bundle)
    }

    /// "a 34 kg" (las reps de «Hecha» a ese peso).
    public static func at(_ load: String) -> String {
        String(localized: "a \(load)", table: table, bundle: bundle)
    }

    public static var pulseRestTitle: String { String(localized: "Por pulso", table: table, bundle: bundle) }
    public static var rest: String { String(localized: "Descanso", table: table, bundle: bundle) }

    /// "Sigue 34 kg × 10": lo que sigue, en el renglón de lectura del descanso.
    public static func nextLoad(_ load: String) -> String {
        String(localized: "Sigue \(load)", table: table, bundle: bundle)
    }

    /// Por qué se propone otro peso, encima del botón.
    public static var tooHeavy: String { String(localized: "Salió pesada", table: table, bundle: bundle) }
    public static var repsToSpare: String { String(localized: "Sobraron reps", table: table, bundle: bundle) }

    /// «Usar 75 kg», otro peso para la serie que sigue.
    public static func useWeight(_ mass: String) -> String {
        glued(String(localized: "Usar \(mass)", table: table, bundle: bundle))
    }

    /// «Parar»: el botón de una serie por tiempo mientras corre.
    public static var cancelTimer: String { String(localized: "Cancelar inicio", table: table, bundle: bundle) }
    public static var logTimer: String { String(localized: "Registrar", table: table, bundle: bundle) }
    /// En inglés «Next», no el «Resume» de la pausa.
    public static var endRest: String { String(localized: "descanso.seguir", defaultValue: "Seguir", table: table, bundle: bundle) }
    public static var endRestHint: String { String(localized: "Terminar el descanso y ver la serie", table: table, bundle: bundle) }
    public static var phoneSaved: String { String(localized: "Ya está en el iPhone", table: table, bundle: bundle) }
    public static var discardAll: String { String(localized: "No se guarda", table: table, bundle: bundle) }
    public static var noHealthAction: String { String(localized: "Series en Curlift. Activa Salud en el iPhone.", table: table, bundle: bundle) }
    public static var stop: String { String(localized: "Parar", table: table, bundle: bundle) }

    /// "Sigue · serie 4 de 4".
    public static func nextSet(_ number: Int, of count: Int) -> String {
        glued(String(localized: "Sigue · serie \(number) de \(count)", table: table, bundle: bundle))
    }


    public static var record: String { String(localized: "Récord", table: table, bundle: bundle) }
    /// Arriba del descanso con récord, con la copa.
    public static var recordNew: String { String(localized: "Récord nuevo", table: table, bundle: bundle) }
    /// «36 kg × 8 · antes 34 × 8».
    public static func recordVersus(_ load: String, before: String) -> String {
        glued(String(localized: "\(load) · antes \(before)", table: table, bundle: bundle))
    }
    public static var notSureShort: String { String(localized: "Con duda", table: table, bundle: bundle) }
    public static var howManyDid: String { String(localized: "¿Cuántas hiciste?", table: table, bundle: bundle) }
    /// Las dos teclas («10 · plan», «9 · conté») y, si coincide, un renglón.
    public static var planHint: String { String(localized: "plan", table: table, bundle: bundle) }
    public static var countedHint: String { String(localized: "conté", table: table, bundle: bundle) }
    public static var countedSame: String { String(localized: "Conté las mismas", table: table, bundle: bundle) }
    public static var likely: String { String(localized: "probable", table: table, bundle: bundle) }

    // MARK: Rework del reloj

    /// El descanso se cierra con «−30» · «Empezar» · «+30».
    public static var minus30: String { String(localized: "−30", table: table, bundle: bundle) }
    public static var plus30Short: String { String(localized: "+30", table: table, bundle: bundle) }
    public static var minus30Accessibility: String {
        String(localized: "Quitar 30 segundos al descanso", table: table, bundle: bundle)
    }
    public static var plus30Accessibility: String {
        String(localized: "Agregar 30 segundos al descanso", table: table, bundle: bundle)
    }
    public static func startSetAccessibility(_ number: Int) -> String {
        String(localized: "Empezar la serie \(number)", table: table, bundle: bundle)
    }
    /// Descanso abierto: sin cuenta, lo dice el botón.
    public static var openRest: String { String(localized: "Descanso libre", table: table, bundle: bundle) }

    public static var beatsPerMinute: String { String(localized: "lpm", table: table, bundle: bundle) }
    public static func pulseGoal(_ bpm: Int) -> String {
        String(localized: "Meta \(bpm) lpm", table: table, bundle: bundle)
    }
    public static func minimumLeft(_ time: String) -> String {
        String(localized: "Quedan \(time) del mínimo", table: table, bundle: bundle)
    }
    public static func pulseRestAccessibility(_ bpm: Int, target: Int) -> String {
        String(localized: "Pulso \(bpm), baja a \(target)", table: table, bundle: bundle)
    }

    /// Serie por tiempo: la cuenta de 3-2-1.
    public static var getReady: String { String(localized: "Prepárate", table: table, bundle: bundle) }

    /// Drop: «Bajar a 18»; un lado: «Izquierdo hecho»; superserie: «Hecha · a A2».
    public static func dropTo(_ load: String) -> String { String(localized: "Bajar a \(load)", table: table, bundle: bundle) }
    public static var leftDone: String { String(localized: "Izquierdo hecho", table: table, bundle: bundle) }
    public static var rightDone: String { String(localized: "Derecho hecho", table: table, bundle: bundle) }
    public static var leftSide: String { String(localized: "Lado izquierdo", table: table, bundle: bundle) }
    public static var rightSide: String { String(localized: "Lado derecho", table: table, bundle: bundle) }
    public static func doneTo(_ next: String) -> String { glued(String(localized: "Hecha · a \(next)", table: table, bundle: bundle)) }

    /// El final: «Guardar en Salud» con el esfuerzo de la corona; una muy corta pregunta antes. El pulso se perdió (Salud no
    /// manda lecturas): lo dice en vez de esconder el número.
    public static var noPulse: String { String(localized: "Sin pulso", table: table, bundle: bundle) }
    /// En el lugar del número, junto al corazón apagado.
    public static let noPulseMark = "–"
    public static var saveToHealth: String { String(localized: "Guardar en Salud", table: table, bundle: bundle) }
    /// La duración ya va en el número grande: la pregunta no la repite (y así cabe en una línea en el Ultra 2).
    public static var saveShortQuestion: String { String(localized: "¿Guardar en Salud?", table: table, bundle: bundle) }
    /// Con más de un récord, el primero por nombre y «+1 récord» (o «+2 récords»).
    public static func moreRecords(_ count: Int) -> String {
        count == 1 ? String(localized: "+1 récord", table: table, bundle: bundle)
            : String(localized: "+\(count) récords", table: table, bundle: bundle)
    }
    /// «2 de 3», en gris junto al título de la serie y del descanso.
    public static func countOf(_ number: Int, _ count: Int) -> String {
        String(localized: "\(number) de \(count)", table: table, bundle: bundle)
    }
    public static var effort: String { String(localized: "Esfuerzo", table: table, bundle: bundle) }
    public static var effortCrownHint: String {
        String(localized: "Gira la corona para elegir el esfuerzo", table: table, bundle: bundle)
    }
    /// FINAL-A: aún no eliges esfuerzo.
    public static var chooseEffort: String { String(localized: "Elige tu esfuerzo", table: table, bundle: bundle) }
    public static var effortNotChosen: String { String(localized: "sin elegir", table: table, bundle: bundle) }
    /// CORREGIR-A: la tecla de Controles.
    public static var correctLastSet: String { String(localized: "Corregir serie", table: table, bundle: bundle) }
    /// RUTINA-A: el enlace del inicio.
    public static var anotherRoutine: String { String(localized: "Otra rutina", table: table, bundle: bundle) }
    /// PULSO-A: el título mientras corre el mínimo del descanso por pulso.
    public static var minimumTitle: String { String(localized: "Mínimo", table: table, bundle: bundle) }
    /// PULSO-A: «128 → 110», tu pulso y la meta.
    public static func pulseToGoal(_ bpm: String, _ goal: Int) -> String { "\(bpm) → \(goal)" }
    public static var effortEasy: String { String(localized: "Fácil", table: table, bundle: bundle) }
    public static var effortGood: String { String(localized: "Bien", table: table, bundle: bundle) }
    public static var effortHard: String { String(localized: "Duro", table: table, bundle: bundle) }
    public static var effortVeryHard: String { String(localized: "Muy duro", table: table, bundle: bundle) }
    public static var effortMax: String { String(localized: "Al límite", table: table, bundle: bundle) }

    /// Elegir rutina, Libre y su estado vacío.
    public static var free: String { String(localized: "Libre", table: table, bundle: bundle) }
    public static var freeDetail: String { String(localized: "Eliges cada ejercicio", table: table, bundle: bundle) }
    public static var trainFree: String { String(localized: "Entrenar libre", table: table, bundle: bundle) }
    public static var noRoutines: String { String(localized: "Aún no hay rutinas en tu reloj", table: table, bundle: bundle) }
    public static var noRoutinesDetail: String {
        String(localized: "Crea una en tu iPhone, o entrena libre y anota cada ejercicio aquí", table: table, bundle: bundle)
    }
    public static var chooseExercise: String { String(localized: "Elige un ejercicio", table: table, bundle: bundle) }
    /// Tras confirmar «Terminar», mientras el iPhone contesta.
    public static var finishing: String { String(localized: "Terminando…", table: table, bundle: bundle) }
    public static var tellingPhone: String { String(localized: "Avisándole a tu iPhone", table: table, bundle: bundle) }
    /// La salida si el iPhone no contesta (toda espera tiene salida).
    public static var finishOnWatch: String { String(localized: "Terminar en el reloj", table: table, bundle: bundle) }
    public static var phoneNotAnswering: String {
        // Lote 6: sin punto final (ninguna nota del reloj lo lleva); las dos frases, con «·» pegado.
        glued(String(localized: "Tu iPhone no contesta · Se guarda en Salud desde el reloj", table: table, bundle: bundle))
    }
    public static var finishFree: String { String(localized: "Terminar sesión", table: table, bundle: bundle) }

    // MARK: Lote 1, parte B: cómo terminó, sin permiso, sin conexión al empezar y los básicos de Libre

    /// El pulso sin lectura (no se traduce).
    public static let noReading = "—"
    /// Después del final, lo que pasó con el entrenamiento (con «Listo»).
    public static var discarded: String { String(localized: "Descartado", table: table, bundle: bundle) }
    public static var savedOnYourWatch: String { String(localized: "Se guardó en tu reloj", table: table, bundle: bundle) }
    public static var healthSaveFailed: String { String(localized: "No se pudo guardar en Salud", table: table, bundle: bundle) }
    public static var setsStayInCenit: String { String(localized: "Tus series sí quedan en Curlift", table: table, bundle: bundle) }
    public static var noHealthPermission: String { String(localized: "Sin permiso de Salud", table: table, bundle: bundle) }
    public static var enableHealthInSettings: String {
        String(localized: "Actívalo en Ajustes del iPhone", table: table, bundle: bundle)
    }
    /// El final sin iPhone: ya se guardó en Salud; el botón solo le liga el esfuerzo.
    public static var saveEffort: String { String(localized: "Guardar esfuerzo", table: table, bundle: bundle) }
    /// El final con iPhone y sin permiso de Salud: el iPhone lo guarda en Cénit.
    public static var saveToCenit: String { String(localized: "Guardar en Curlift", table: table, bundle: bundle) }
    /// El enlace del final con iPhone, que pregunta antes de descartar. El mismo verbo en el enlace y en su pregunta:
    /// «Descartar» → «¿Descartar?». El título de «Corregir»: «Corregir serie 3».
    public static func correctSet(_ number: Int) -> String {
        String(localized: "Corregir serie \(number)", table: table, bundle: bundle)
    }
    /// QUITAR-A: «No fue una serie» pregunta antes de quitarla.
    public static var removeQuestion: String { String(localized: "¿Quitarla?", table: table, bundle: bundle) }
    public static var remove: String { String(localized: "Quitar", table: table, bundle: bundle) }
    public static var goBack: String { String(localized: "Volver", table: table, bundle: bundle) }
    /// Junto al número, «kg ayuda» con la ayuda de la máquina.
    public static func assistUnit(_ unit: String) -> String { String(localized: "\(unit) ayuda", table: table, bundle: bundle) }
    /// El iPhone empezó y no contesta: seguir con la rutina que bajó, o salir sin guardar nada.
    public static var continueOnWatch: String { String(localized: "Seguir en el reloj", table: table, bundle: bundle) }
    public static var exitWithoutSaving: String { String(localized: "Salir sin guardar", table: table, bundle: bundle) }
    /// En la pregunta de descartar desde el final, la vuelta.
    public static var backToSummary: String { String(localized: "Volver al resumen", table: table, bundle: bundle) }

    // MARK: Lote 2: cada estado dice qué pasó

    /// Descartaste en el reloj y el iPhone aún no lo confirma: no se afirma como hecho.
    public static var discardPending: String { String(localized: "Por descartar", table: table, bundle: bundle) }
    public static var discardWhenNear: String {
        String(localized: "Se descarta cuando tu iPhone esté cerca", table: table, bundle: bundle)
    }
    /// El iPhone descartó la sesión mientras entrenabas en el reloj.
    public static var discardedOnPhone: String { String(localized: "Descartado en el iPhone", table: table, bundle: bundle) }
    /// Terminaste sin ninguna serie: no se guarda nada.
    public static var notSaved: String { String(localized: "No se guardó", table: table, bundle: bundle) }
    public static var noSets: String { String(localized: "Sin series", table: table, bundle: bundle) }
    /// «Salir sin guardar» con el iPhone sin contestar: la sesión del iPhone pudo quedar abierta.
    public static var leftWithoutSaving: String { String(localized: "Saliste sin guardar", table: table, bundle: bundle) }
    public static var finishOnPhoneIfOpen: String {
        String(localized: "Si sigue abierta en tu iPhone, termínala ahí", table: table, bundle: bundle)
    }
    /// Otra app tomó Salud a media sesión: Salud guardó solo una parte.
    public static var healthIncomplete: String { String(localized: "Salud guardó una parte", table: table, bundle: bundle) }
    public static var healthStoppedMidway: String {
        String(localized: "Salud dejó de medir a media sesión", table: table, bundle: bundle)
    }
    /// El aviso en la serie cuando Salud deja de medir.
    public static var healthStopped: String { String(localized: "Salud dejó de medir", table: table, bundle: bundle) }
    /// El iPhone contestó tarde y su sesión toma el lugar de la del reloj.
    public static var followsPhone: String { String(localized: "Sigues con tu iPhone", table: table, bundle: bundle) }
    /// «Otra serie» se ve, no solo vibra.
    public static var setAdded: String { String(localized: "Serie agregada", table: table, bundle: bundle) }
    /// Sin iPhone, el descanso por pulso va por su tiempo.
    public static var pulseFallback: String { String(localized: "Sin iPhone, va por tiempo", table: table, bundle: bundle) }
    /// Un básico sin carga previa: falta elegir el peso.
    public static var chooseWeight: String { String(localized: "Elige el peso con la corona", table: table, bundle: bundle) }
    /// La muy corta sin permiso de Salud se guarda solo en Cénit.
    public static var saveShortCenitQuestion: String { String(localized: "¿Guardar en Curlift?", table: table, bundle: bundle) }
    /// La rutina que bajó es de otro día («Del martes»).
    public static func fromDay(_ weekday: String) -> String {
        String(localized: "Del \(weekday)", table: table, bundle: bundle)
    }
    /// Esa rutina ya la hiciste en el reloj.
    public static var alreadyDone: String { String(localized: "Ya la hiciste", table: table, bundle: bundle) }
    /// Con qué sigue «Seguir en el reloj».
    public static func continuesWith(_ name: String) -> String {
        String(localized: "Sigue con \(name)", table: table, bundle: bundle)
    }
    /// En «Corregir», cómo se cambia el peso: tocarlo (con las reps elegidas) y luego cuánto salta la corona.
    public static var tapWeightToChange: String { String(localized: "Toca el peso para cambiarlo", table: table, bundle: bundle) }
    public static func crownStep(_ step: String) -> String {
        String(localized: "Corona: ±\(step)", table: table, bundle: bundle)
    }
    /// VoiceOver de la corona sobre el peso.
    public static var crownWeightHint: String {
        String(localized: "Desliza arriba o abajo para cambiar el peso", table: table, bundle: bundle)
    }

    /// Los básicos de Libre, siempre en el reloj (también sin iPhone y sin rutinas). Las claves y los nombres son los del
    /// catálogo del iPhone (`Seed.Catalog`); `WatchBasicsTests` lo revisa.
    public static var basicExercises: [(key: String, name: String)] {
        [("bench-press", String(localized: "Press banca", table: table, bundle: bundle)),
         ("squat", String(localized: "Sentadilla", table: table, bundle: bundle)),
         ("deadlift", String(localized: "Peso muerto", table: table, bundle: bundle)),
         ("overhead-press", String(localized: "Press militar", table: table, bundle: bundle)),
         ("barbell-row", String(localized: "Remo con barra", table: table, bundle: bundle)),
         ("lat-pulldown", String(localized: "Jalón al pecho", table: table, bundle: bundle)),
         ("pull-up", String(localized: "Dominadas", table: table, bundle: bundle)),
         ("leg-press", String(localized: "Prensa", table: table, bundle: bundle)),
         ("db-bench-press", String(localized: "Press con mancuernas", table: table, bundle: bundle)),
         ("lateral-raise", String(localized: "Elevaciones laterales", table: table, bundle: bundle)),
         ("barbell-curl", String(localized: "Curl con barra", table: table, bundle: bundle)),
         ("triceps-pushdown", String(localized: "Tríceps en polea", table: table, bundle: bundle))]
    }
}

