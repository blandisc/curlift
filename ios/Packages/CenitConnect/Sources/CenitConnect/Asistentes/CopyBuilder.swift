import CenitCore
import Foundation

/// Arma la copia por trozos: un cambio en un entrenamiento de hoy vuelve a subir el mes y sus ejercicios, no cinco años.
public enum CopyBuilder {
    /// Lo más que pesa un trozo antes de cerrarlo. El servicio acepta 200,000 letras ya cifradas; esto deja aire.
    static let limit = 140_000

    /// Los trozos por nombre, ya escritos. Solo se copia lo que algún asistente puede leer: sin permiso de historial, los
    /// entrenamientos no salen del iPhone.
    public static func pieces(_ source: CopySource, permissions: Set<AssistantPermission>) -> [String: Data] {
        guard !permissions.isEmpty else { return [:] }
        let plan = permissions.contains(.routines)
        let history = permissions.contains(.history)
        var pieces: [String: Data] = [:]
        let names = Dictionary(source.exercises.map {
            ($0.id, CopySource.Exercise(id: $0.id, es: CopyShape.name($0.es), en: CopyShape.name($0.en), bodyweight: $0.bodyweight))
        }, uniquingKeysWith: { first, _ in first })
        let workouts = history ? source.workouts.sorted { $0.start > $1.start } : []

        func day(_ date: Date) -> String {
            let parts = source.calendar.dateComponents([.year, .month, .day], from: date)
            return pad(parts.year ?? 0, 4) + "-" + pad(parts.month ?? 0) + "-" + pad(parts.day ?? 0)
        }
        func minute(_ date: Date) -> String {
            let parts = source.calendar.dateComponents([.hour, .minute], from: date)
            return day(date) + "T" + pad(parts.hour ?? 0) + ":" + pad(parts.minute ?? 0)
        }
        func bodyweight(_ id: String) -> Bool? { names[id]?.bodyweight == true ? true : nil }

        // Los entrenamientos por mes y lo hecho por ejercicio, del más nuevo al más viejo.
        var months: [String] = []
        var byMonth: [String: [CopyShape.Sesion]] = [:]
        var order: [String] = []
        var byExercise: [String: [CopyShape.DeEjercicio]] = [:]
        for workout in workouts {
            let moment = minute(workout.start)
            let month = String(moment.prefix(7))
            if byMonth[month] == nil { months.append(month) }
            byMonth[month, default: []].append(.init(f: moment, rutina: CopyShape.name(workout.routine), minutos: workout.minutes,
                                                     e: workout.items.map { .init(id: $0.exercise, s: $0.sets) }))
            for item in workout.items where !item.sets.isEmpty {
                if byExercise[item.exercise] == nil { order.append(item.exercise) }
                byExercise[item.exercise, default: []].append(.init(f: String(moment.prefix(10)), s: item.sets))
            }
        }
        for (month, sessions) in byMonth { pieces["mes:\(month)"] = list(sessions) }
        for (id, days) in byExercise { pieces["ejercicio:\(id)"] = list(days) }
        if history {
            pieces["records"] = list(order.compactMap { id in
                record(byExercise[id] ?? [], id: id, name: names[id], bodyweight: bodyweight(id))
            })
        }

        if plan {
            pieces["rutinas"] = list(source.routines.map { routine in
                CopyShape.Rutina(id: routine.id, nombre: CopyShape.name(routine.name), dias: routine.weekdays.sorted(), minutos: routine.minutes,
                                 ejercicios: routine.items.map { item in
                                     .init(id: item.exercise, es: names[item.exercise]?.es ?? item.exercise,
                                           en: names[item.exercise]?.en ?? item.exercise, cp: bodyweight(item.exercise),
                                           fijo: item.weightFromProgram ? true : nil, series: item.sets,
                                           min: item.reps?.lowerBound, max: item.reps?.upperBound)
                                 })
            })
            if let program = source.program {
                pieces["programa"] = json(CopyShape.Programa(
                    es: CopyShape.name(program.es), en: CopyShape.name(program.en), semana: program.week, semanas: program.weeks, pausa: program.paused,
                    dias: program.days.map { .init(es: CopyShape.name($0.es), en: CopyShape.name($0.en), rutina: $0.routine) }))
            }
        }

        let monday = source.calendar.dateInterval(of: .weekOfYear, for: source.now)?.start ?? source.now
        let routineNames = Dictionary(source.routines.map { ($0.id, CopyShape.name($0.name)) }, uniquingKeysWith: { first, _ in first })
        let recent = Dictionary(grouping: workouts.prefix { $0.start >= monday }) { day($0.start) }
        pieces["semana"] = json(CopyShape.Semana(
            meta: plan ? source.weeklyGoal : nil,
            dias: (0..<14).compactMap { source.calendar.date(byAdding: .day, value: $0, to: monday) }.map { date in
                let key = day(date)
                let toca = plan ? source.planned[key].flatMap { id in routineNames[id].map { CopyShape.Semana.Toca(id: id, nombre: $0) } } : nil
                return .init(fecha: key, toca: toca, hechas: (recent[key] ?? []).reversed().map { .init(rutina: CopyShape.name($0.routine), minutos: $0.minutes) })
            }))

        pieces["indice"] = json(CopyShape.Indice(
            al_dia: stamp(history ? source.now : source.calendar.startOfDay(for: source.now), calendar: source.calendar), unidad: source.pounds ? "lb" : "kg", meses: months,
            ejercicios: order.map { id in
                .init(id: id, es: names[id]?.es ?? id, en: names[id]?.en ?? id, cp: bodyweight(id),
                      veces: byExercise[id]?.count ?? 0, ultima: byExercise[id]?.first?.f ?? "")
            }))
        return pieces
    }

    /// Lo más pesado y las más reps, con las mismas series que cuentan para un récord en Cénit.
    private static func record(_ days: [CopyShape.DeEjercicio], id: String, name: CopySource.Exercise?, bodyweight: Bool?) -> CopyShape.Record? {
        var weight: CopyShape.Marca?
        var reps: CopyShape.Marca?
        // Del más viejo al más nuevo: el récord es de la primera vez que se logró.
        for day in days.reversed() {
            for set in day.s where (set.t.flatMap(SetKind.init(rawValue:)) ?? .normal).countsForRecords {
                guard let done = set.r, done > 0 else { continue }
                if weight.map({ (set.k, done) > ($0.k, $0.r) }) ?? true { weight = .init(k: set.k, r: done, f: day.f) }
                if reps.map({ (done, set.k) > ($0.r, $0.k) }) ?? true { reps = .init(k: set.k, r: done, f: day.f) }
            }
        }
        // Con tu peso y sin agregar nada no hay «lo más pesado».
        if weight?.k == 0 { weight = nil }
        guard weight != nil || reps != nil else { return nil }
        return .init(id: id, es: name?.es ?? id, en: name?.en ?? id, cp: bodyweight, peso: weight, reps: reps)
    }

    // MARK: Escribir

    /// Siempre igual para el mismo contenido (llaves en orden), para que la versión solo cambie si algo cambió.
    static func json<T: Encodable>(_ value: T) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(value)) ?? Data("null".utf8)
    }

    /// Una lista que nunca pasa del límite: si no cabe, se queda lo primero (en el historial, lo más nuevo).
    static func list<T: Encodable>(_ items: [T], limit: Int = CopyBuilder.limit) -> Data {
        var out = Data("[".utf8)
        for item in items {
            let piece = json(item)
            guard out.count + piece.count + 2 <= limit else { break }
            if out.count > 1 { out.append(UInt8(ascii: ",")) }
            out.append(piece)
        }
        out.append(UInt8(ascii: "]"))
        return out
    }

    /// «2026-12-28T18:40:00-06:00»: la hora de la persona, no la del servidor.
    static func stamp(_ date: Date, calendar: Calendar) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = calendar.timeZone
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    private static func pad(_ value: Int, _ width: Int = 2) -> String {
        let text = String(value)
        return String(repeating: "0", count: max(0, width - text.count)) + text
    }
}
