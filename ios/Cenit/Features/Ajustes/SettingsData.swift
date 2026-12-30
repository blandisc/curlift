import Foundation
import SwiftData
import UserNotifications
import AudioToolbox
import CenitCore
import CenitMotion

/// El texto de los valores de Ajustes.
enum SettingsText {
    /// El valor de la fila iCloud: "Solo en este iPhone", "Sincronización activada" o "Sin cuenta de iCloud".
    static func iCloudValue(_ status: CloudSync.Status) -> String {
        switch status {
        case .localOnly: String(localized: "Solo en este iPhone")
        case .syncing: String(localized: "Sincronización activada", comment: "Ajustes: los datos se copian a iCloud")
        case .noAccount: String(localized: "Sin cuenta de iCloud")
        }
    }

    /// Lo que dice la hoja de iCloud.
    static func iCloudDetail(_ status: CloudSync.Status) -> String {
        switch status {
        case .localOnly: String(localized: "Tus datos se guardan en este iPhone. Crea un respaldo en Archivos para conservar una copia.")
        case .syncing: String(localized: "iCloud sincroniza cambios entre equipos. Puede tardar. Un respaldo guarda una copia que puedes restaurar. Exportar te permite consultar los datos fuera de Curlift.")
        case .noAccount: String(localized: "Entra a iCloud en Configuración para copiar tus datos.")
        }
    }

    /// "Por pulso · mín. 2:00", "Automático", "Fijo · 2:30", "Manual".
    static func rest(_ setting: RestSetting?) -> String {
        let minimum = clock(RestDurations.heavyFloorSeconds)
        switch setting ?? .defaultRecovery {
        case .automatic: return String(localized: "Automático", comment: "Descanso por tipo de serie")
        case .fixed(let seconds): return String(localized: "Fijo · \(clock(seconds))")
        case .manual: return String(localized: "Manual", comment: "Descanso")
        case .heartRateRecovery: return String(localized: "Por pulso · mín. \(minimum)")
            .replacing(" \(minimum)", with: "\u{00A0}\(minimum)") // «mín.» y su tiempo no se separan
        case .heartRateBelow(let bpm): return String(localized: "Por pulso · \(bpm) lpm")
        case .heartRateZone(let zone): return String(localized: "Por pulso · zona \(zone)")
        }
    }

    /// "2:00".
    static func clock(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
    }

    static func warmup(_ on: Bool) -> String {
        on ? String(localized: "Automático", comment: "Calentamiento sugerido") : String(localized: "Apagado", comment: "Calentamiento")
    }

    static func sound(_ settings: AppSettings?) -> String {
        let on = (settings?.restEndSound ?? true) || (settings?.restEndVibration ?? true)
        return on ? String(localized: "Al terminar el descanso") : String(localized: "Apagados", comment: "Sonido y vibración")
    }

    static func yesNo(_ on: Bool) -> String { on ? String(localized: "Sí") : String(localized: "No") }

    /// "Recordatorio a las 7:00".
    static func reminder(_ settings: AppSettings?, authorized: Bool?, rest: Bool) -> String {
        guard let settings, settings.reminderEnabled else {
            return rest ? String(localized: "Al terminar el descanso") : String(localized: "Apagados", comment: "Avisos")
        }
        if authorized == false { return String(localized: "Sin permiso") }
        return String(localized: "Recordatorio a las \(time(settings.reminderMinutes))")
    }

    static func time(_ minutes: Int) -> String {
        reminderDate(minutes).formatted(.dateTime.hour(.defaultDigits(amPM: .abbreviated)).minute())
    }

    static func reminderDate(_ minutes: Int, on day: Date = .now) -> Date {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day) ?? day
    }

    static func hiddenCount(_ count: Int) -> String {
        count == 0 ? String(localized: "Ninguno", comment: "Ejercicios ocultos") : count.formatted()
    }
}

/// El Apple Watch en Ajustes. En la app real sale de WatchConnectivity; en las demos y las pruebas (Salud simulada) es
/// "Emparejado", como el diseño.
enum WatchStatus: Hashable {
    case none, appMissing, paired

    @MainActor static var current: WatchStatus {
        #if DEBUG
        // `-cenitRelojEstado sin | falta` (capturas).
        switch LaunchFlags.string("cenitRelojEstado") {
        case "sin": return .none
        case "falta": return .appMissing
        default: break
        }
        #endif
        guard HealthServices.mode == .healthKit else { return .paired }
        return WatchStatus(paired: WatchLink.isWatchPaired, appInstalled: WatchLink.isWatchAvailable)
    }

    init(paired: Bool, appInstalled: Bool) {
        self = !paired ? .none : appInstalled ? .paired : .appMissing
    }

    var value: String {
        switch self {
        case .none: String(localized: "Sin reloj", comment: "Apple Watch")
        case .appMissing: String(localized: "Falta Curlift", comment: "Apple Watch: emparejado pero sin la app")
        case .paired: String(localized: "Emparejado", comment: "Apple Watch")
        }
    }

    /// Lo que dice la hoja.
    var detail: String {
        switch self {
        case .none:
            String(localized: "Empareja tu reloj con este iPhone para contar series y medir el pulso.")
        case .appMissing:
            String(localized: "En la app Watch del iPhone, busca Curlift en Apps disponibles y toca Instalar.")
        case .paired:
            String(localized: "Curlift está instalado. Si falta algo, abre la app en el reloj y el iPhone.")
        }
    }
}

/// Apple Salud en Ajustes y Tú: el estado real del permiso (`HealthServices.connection`). Salud solo dice el permiso de
/// escritura (entrenamientos, calorías y esfuerzo); el de lectura nunca se sabe.
enum HealthStatus: Hashable {
    /// `denied`: se pidió y se negó todo (Salud lo deja saber para lo que se guarda). Solo se arregla en Salud.
    case unavailable, notConnected, denied, partial, connected

    @MainActor static var current: HealthStatus {
        let status = HealthStatus(HealthServices.connection)
        return status == .notConnected && HealthServices.isDenied ? .denied : status
    }

    init(_ connection: HealthConnection) {
        switch connection {
        case .unavailable: self = .unavailable
        case .notConnected: self = .notConnected
        case .partial: self = .partial
        case .connected: self = .connected
        }
    }

    var value: String {
        switch self {
        case .unavailable: String(localized: "No disponible", comment: "Apple Salud")
        case .notConnected: String(localized: "Sin conectar", comment: "Apple Salud")
        case .denied: String(localized: "Sin permiso", comment: "Apple Salud: se negó el permiso")
        case .partial: String(localized: "Faltan permisos", comment: "Apple Salud: falta una parte de los permisos")
        case .connected: String(localized: "Conectado", comment: "Apple Salud")
        }
    }

    /// Lo que dice la hoja.
    var detail: String {
        switch self {
        case .unavailable:
            String(localized: "Este equipo no tiene Apple Salud. Curlift funciona igual, sin pulso ni calorías de Salud.")
        case .notConnected:
            String(localized: "Conecta Apple Salud para ver tu pulso durante el descanso, tus calorías y tu peso, y para guardar tus sesiones en Salud. Si ya dijiste que no, cámbialo en Salud: Perfil, Apps, Curlift.")
        case .denied:
            String(localized: "Curlift no puede guardar sesiones en Salud. Para dar permiso, abre Salud y toca tu perfil › Apps › Curlift.")
        case .partial:
            String(localized: "Faltan permisos para guardar datos. Si ya los negaste, abre Salud y toca tu perfil › Apps › Curlift.")
        case .connected:
            String(localized: "Curlift puede guardar sesiones, esfuerzo y peso. Solo lee los datos que permites en Salud. Si el reloj ya guardó la sesión, Curlift no la duplica.")
        }
    }

    var canRequestAccess: Bool { self == .notConnected || self == .partial }

    /// La dirección que abre la app Salud.
    static let healthAppURL = URL(string: "x-apple-health://")!
}

/// El recordatorio para entrenar (Avisos). **Una sola fuente: `AppSettings.reminderEnabled`** (la bienvenida también
/// escribe ahí). Solo avisa los días que tienen rutina en el plan y todavía no entrenaste: un aviso por día, para los
/// próximos `horizon` días, con el nombre de la rutina. Se vuelve a programar al abrir y al salir de la app (`refresh`),
/// así sigue los cambios de días, del programa y lo que ya hiciste hoy.
@MainActor
enum Reminder {
    /// El aviso diario de antes (se quita al programar).
    static let identifier = "cenit.recordatorio"
    static let prefix = "cenit.recordatorio."
    /// Días hacia adelante que se programan (iOS guarda hasta 64 avisos pendientes).
    static let horizon = 14

    /// Un aviso: cuándo suena y qué rutina toca.
    struct Entry: Equatable {
        var date: Date
        var routineName: String
    }

    /// Los avisos que tocan desde `now`: los días con rutina en el plan (con el programa y los días movidos), a la hora
    /// elegida, sin los descansos, sin hoy si ya entrenaste y sin las horas que ya pasaron.
    static func entries(minutes: Int, now: Date, routines: [Routine], workouts: [Workout], program: EnrolledProgram?,
                        swaps: [HoyData.Swap]) -> [Entry] {
        let calendar = WeekPlan.calendar
        let today = calendar.startOfDay(for: now)
        guard let last = calendar.date(byAdding: .day, value: horizon, to: today) else { return [] }
        let names = Dictionary(routines.map { ($0.key, $0.localizedName) }, uniquingKeysWith: { a, _ in a })
        var result: [Entry] = []
        for offset in 0...(horizon / 7 + 1) {
            let week = HoyData(now: now, routines: routines, workouts: workouts, program: program, weekOffset: offset, swaps: swaps)
            for day in week.days where day.date >= today && day.date < last {
                guard day.kind == .today || day.kind == .planned, let key = day.routineKey, let name = names[key] else { continue }
                let fire = SettingsText.reminderDate(minutes, on: day.date)
                guard fire > now else { continue }
                result.append(Entry(date: fire, routineName: name))
            }
        }
        return result.sorted { $0.date < $1.date }
    }

    private static var revision = 0

    /// Pide permiso (la primera vez) y programa los avisos de `entries`. Devuelve si hay permiso.
    static func schedule(_ entries: [Entry], requestPermission: Bool = true) async throws -> Bool {
        revision += 1
        let operation = revision
        let center = UNUserNotificationCenter.current()
        let granted: Bool
        if requestPermission { granted = try await center.requestAuthorization(options: [.alert, .sound]) }
        else { granted = await isAuthorized() }
        guard revision == operation else { throw CancellationError() }
        guard granted else { return false }
        // La misma fecha sustituye su aviso. Retirar los obsoletos solo tras registrar todos.
        var retained: Set<String> = []
        for entry in entries {
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Curlift")
            content.body = String(localized: "Hoy toca \(entry.routineName). Es hora de entrenar.", comment: "Aviso del día que toca")
            content.sound = .default
            let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: entry.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            let id = identifier(for: entry.date)
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            guard revision == operation else { throw CancellationError() }
            retained.insert(id)
        }
        await removePending(except: retained, operation: operation)
        return true
    }

    static func identifier(for date: Date) -> String {
        var localDay = Date.ISO8601FormatStyle().year().month().day()
        localDay.timeZone = .current
        return prefix + date.formatted(localDay)
    }

    /// Lee los ajustes y el plan del almacén y vuelve a programar (o quita) los avisos. No pide permiso: si no lo hay, no
    /// hace nada (Ajustes lo pide al encenderlos).
    static func refresh(in context: ModelContext, now: Date) async {
        ReminderMigration.run(in: context)
        do {
            guard let settings = try context.fetch(FetchDescriptor<AppSettings>()).first, settings.reminderEnabled else {
                cancel()
                return
            }
            let entries = try plannedEntries(in: context, minutes: settings.reminderMinutes, now: now)
            _ = try await schedule(entries, requestPermission: false)
        } catch {
            // Una lectura fallida no significa que se hayan desactivado. Reintentar al volver.
            return
        }
    }

    /// Los avisos del plan guardado.
    static func plannedEntries(in context: ModelContext, minutes: Int, now: Date) throws -> [Entry] {
        let routines = try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))
        let workouts = try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))
        let swaps = try context.fetch(FetchDescriptor<DaySwap>(sortBy: [SortDescriptor(\.createdAt)])).map(\.value)
        let active = FetchDescriptor<EnrolledProgram>(predicate: #Predicate { $0.endedAt == nil },
                                                      sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
        return try entries(minutes: minutes, now: now, routines: routines, workouts: workouts,
                           program: context.fetch(active).first, swaps: swaps)
    }

    static func cancel() {
        revision += 1
        let operation = revision
        Task { await removePending(except: [], operation: operation) }
    }

    private static func removePending(except retained: Set<String>, operation: Int) async {
        let center = UNUserNotificationCenter.current()
        let ids = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) && !retained.contains($0) }
        guard revision == operation else { return }
        center.removePendingNotificationRequests(withIdentifiers: ids + [identifier])
    }

    static func isAuthorized() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional
    }
}

/// Antes, la bienvenida guardaba "Avisos" en `OnboardingState.remindersEnabled` y Ajustes leía
/// `AppSettings.reminderEnabled` (apagado por omisión): quien los permitió en la bienvenida los veía "Apagados". Una sola
/// vez, se copia lo de la bienvenida a Ajustes, la única fuente desde ahora.
///
/// Solo para las bienvenidas que lo preguntaban. La ya no, y `remindersEnabled` nace en sí: copiarlo le encendía el
/// recordatorio a quien nunca lo pidió.
@MainActor
enum ReminderMigration {
    static let doneKey = "cenitAvisosUnificados"
    /// 20 nov 2026, 00:00 UTC: desde aquí la bienvenida no pregunta por los avisos.
    static let stoppedAsking = Date(timeIntervalSince1970: 1_795_132_800)

    static func run(in context: ModelContext, defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: doneKey) else { return }
        do {
            if let state = try context.fetch(FetchDescriptor<OnboardingState>()).first, let completedAt = state.completedAt,
               completedAt < stoppedAsking, state.remindersEnabled {
                let existing = try context.fetch(FetchDescriptor<AppSettings>()).first
                let settings = existing ?? AppSettings()
                if existing == nil { context.insert(settings) }
                settings.reminderEnabled = true
                guard context.saveOrReport() else { return }
            }
            defaults.set(true, forKey: doneKey)
        } catch {
            // No marcar la migración como terminada si aún no se pudo leer el almacén.
            return
        }
    }
}

/// Exportar: todas las series en CSV con las columnas de Strong (las lee Importar plan de Cénit, Hevy y las hojas de
/// cálculo). Los pesos van en kilos.
@MainActor
enum DataExport {
    /// Las columnas de Strong, con `Weight Unit` (como las versiones de Strong que la traen): Importar plan lo vuelve a leer
    /// en la unidad correcta.
    static let header = "Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Weight Unit,Reps,Distance,Seconds,Notes,Workout Notes,RPE"

    /// El peso en la unidad elegida (`unit`), limpio a centésimas de esa unidad: 135 lb guardadas (61.23496995 kg) salen
    /// "135" con "lbs", y Importar las vuelve a guardar en kilos exactos.
    static func csv(_ workouts: [Workout], unit: MassUnit = WeightDisplay.unit) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        var lines = [header]
        let number = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...2)).grouping(.never)
            .locale(Locale(identifier: "en_US_POSIX"))
        let unitName = unit == .pounds ? "lbs" : "kg"
        for workout in workouts.filter({ $0.endedAt != nil }).sorted(by: { $0.startedAt < $1.startedAt }) {
            let minutes = Int(TrainingWeekData.minutes(of: workout).rounded())
            let duration = minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
            var order: [String: Int] = [:]
            for set in workout.sortedSets {
                let exercise = set.exercise?.localizedName ?? set.slot
                let setOrder: String
                switch set.kind {
                case .warmup: setOrder = "W"
                case .drop: setOrder = "D"
                case .failure: setOrder = "F"
                default:
                    order[exercise, default: 0] += 1
                    setOrder = String(order[exercise, default: 0])
                }
                let weight = (unit.value(set.weight) * 100).rounded() / 100
                let fields = [formatter.string(from: workout.startedAt), workout.routineName, duration, exercise, setOrder,
                              weight.formatted(number), unitName, set.kind.isTimed ? "0" : String(set.reps), "0",
                              set.seconds.map(String.init) ?? "0", set.note ?? "", workout.notes ?? "",
                              set.rpe.map { $0.formatted(number) } ?? ""]
                lines.append(fields.map(escape).joined(separator: ","))
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Escribe el CSV en un archivo temporal para compartirlo.
    static func file(_ workouts: [Workout], now: Date, unit: MassUnit = WeightDisplay.unit) throws -> URL {
        let day = now.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
        let url = FileManager.default.temporaryDirectory.appending(path: "curlift-\(day).csv")
        try csv(workouts, unit: unit).write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    static func escape(_ field: String) -> String {
        // `isNewline` y no "\n": en Swift "\r\n" (un texto pegado) es un solo carácter y partía la fila.
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}

/// "Borrar todos mis datos": sesiones, rutinas, programas, metas, gimnasios, perfil, ajustes, cambios del asistente y
/// ejercicios propios. La biblioteca vuelve a su catálogo de fábrica y Cénit no vuelve a sembrar el ejemplo al abrir.
@MainActor
enum DataReset {
    private static let erasedKey = "cenitDatosBorrados"

    /// Se borraron los datos: el arranque no siembra las rutinas ni el historial de ejemplo.
    /// Una instalación real ya nunca siembra el ejemplo (ver `CenitApp`); la marca queda como registro.
    static var wasErased: Bool { UserDefaults.standard.bool(forKey: erasedKey) }

    /// La fecha de creación de un ejercicio recién sembrado viaja en el mismo guardado
    /// que elimina los datos. Una preferencia escrita después dejaría una ventana al cerrar.
    static func recoverRecordings(in context: ModelContext, recordings: MotionRecordingArchive) throws {
        try recordings.recoverErase { date in
            let catalog = try context.fetch(FetchDescriptor<Exercise>())
            return catalog.contains { !$0.isCustom && $0.createdAt == date }
        }
    }

    static func eraseAll(in context: ModelContext, defaults: UserDefaults = .standard,
                         recordings: MotionRecordingArchive, save: @escaping (ModelContext) throws -> Void = { try $0.save() }) throws {
        // Aislar el borrado para que un error en una tabla no deje eliminaciones para el autoguardado.
        if context.hasChanges { try context.save() }
        try recoverRecordings(in: context, recordings: recordings)
        do {
            for model in CenitSchema.models {
                try delete(model, in: context)
            }
            // El catálogo también forma parte del único guardado que confirma el borrado.
            try LibraryCatalog.reset(in: context, defaults: defaults) { database in
                let date = Date.now
                guard let exercise = database.insertedModelsArray.first(where: { $0 is Exercise }) as? Exercise else {
                    throw CocoaError(.fileWriteUnknown)
                }
                exercise.createdAt = date
                var saved = false
                do {
                    try recordings.eraseRecordings(catalogDate: date) {
                        try save(database)
                        saved = true
                    }
                } catch {
                    // Tras guardar, terminar también el cierre de sesión. La limpieza se reintenta al abrir.
                    guard saved else { throw error }
                    SaveProblems.current.report(error, target: nil, origin: #function)
                }
            }
        } catch {
            context.rollback()
            throw error
        }
        PlanArchiveFolder.clear(in: defaults)
        LightWeek.replaceAll([], defaults: defaults)
        HealthProfileSync.forget(defaults)
        AcceptedLoad.removeAll(defaults)
        defaults.removeObject(forKey: PlanBackup.failureKey)
        defaults.removeObject(forKey: YouTubeTerms.acceptedKey)
        ChatStore.reset()
        Reminder.cancel()
        // Lo de la bienvenida ya se borró: no hay nada que copiar a Ajustes.
        defaults.set(true, forKey: ReminderMigration.doneKey)
        defaults.set(true, forKey: erasedKey)
        GymStore.publish(context: context)
    }

    private static func delete<T: PersistentModel>(_ type: T.Type, in context: ModelContext) throws {
        for item in try context.fetch(FetchDescriptor<T>()) { context.delete(item) }
    }
}

/// El sonido al terminar el descanso (Ajustes, "Sonido y vibración").
enum RestEndSound {
    /// Un sonido corto del sistema.
    static func play() { AudioServicesPlaySystemSound(1007) }
}
