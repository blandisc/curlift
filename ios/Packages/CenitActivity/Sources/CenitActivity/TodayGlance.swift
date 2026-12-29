import CenitDesign
import Foundation
import Security

/// WG: lo que el widget de hoy sabe de tu semana. La app lo deja listo para varios días, así el widget pasa solo al día
/// siguiente aunque no abras Cénit.
public struct TodayGlance: Codable, Hashable, Sendable {
    public struct Routine: Codable, Hashable, Sendable {
        public var name: String
        public var type: TrainingType
        public var exercises: Int
        public var minutes: Int

        public init(name: String, type: TrainingType, exercises: Int, minutes: Int) {
            self.name = name
            self.type = type
            self.exercises = exercises
            self.minutes = minutes
        }
    }

    public struct Day: Codable, Hashable, Sendable {
        /// Año, mes y día en un número (20261222): no se corre al cambiar de zona horaria.
        public var stamp: Int
        public var routine: Routine?
        public var isDone: Bool

        public init(stamp: Int, routine: Routine?, isDone: Bool) {
            self.stamp = stamp
            self.routine = routine
            self.isDone = isDone
        }
    }

    /// Esta semana y la que sigue, de lunes a domingo.
    public var days: [Day]
    /// Tu meta de entrenamientos a la semana.
    public var goal: Int
    /// La sesión abierta, si hay una.
    public var openSession: Routine?
    /// Cuándo empezó: una sesión olvidada no deja el widget en «En curso» para siempre.
    public var openedAt: Date?
    /// Lo más que el widget cree que sigues entrenando sin que abras la app. La sesión no se pierde: al abrirla ahí está.
    public static let openLimit: TimeInterval = 4 * 3600

    public init(days: [Day], goal: Int, openSession: Routine? = nil, openedAt: Date? = nil) {
        self.days = days
        self.goal = goal
        self.openSession = openSession
        self.openedAt = openedAt
    }

    private var openEnds: Date? { openSession == nil ? nil : openedAt?.addingTimeInterval(Self.openLimit) }

    // MARK: Un día

    public enum Moment: Hashable, Sendable {
        case training(Routine)
        case today(Routine)
        case done(Routine)
        /// Hoy descansas; lo que sigue y en cuántos días.
        case rest(next: Routine?, inDays: Int)
        /// Sin rutinas o con lo guardado ya vencido.
        case empty
    }

    public struct Content: Hashable, Sendable {
        public var moment: Moment
        /// Los siete días de la semana de esa fecha.
        public var week: [Day]
        /// Qué lugar ocupa hoy en `week`.
        public var todayIndex: Int
        public var done: Int
        public var goal: Int

        public init(moment: Moment, week: [Day], todayIndex: Int, done: Int, goal: Int) {
            self.moment = moment
            self.week = week
            self.todayIndex = todayIndex
            self.done = done
            self.goal = goal
        }
    }

    public static func stamp(_ date: Date, calendar: Calendar = .current) -> Int {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return (c.year ?? 0) * 10_000 + (c.month ?? 0) * 100 + (c.day ?? 0)
    }

    /// Lo que toca mostrar en una fecha.
    public func content(at date: Date, calendar: Calendar = .current) -> Content {
        let stamp = Self.stamp(date, calendar: calendar)
        guard let index = days.firstIndex(where: { $0.stamp == stamp }) else {
            return Content(moment: .empty, week: [], todayIndex: 0, done: 0, goal: goal)
        }
        let start = index / 7 * 7
        let week = Array(days[start..<min(start + 7, days.count)])
        let next = days.indices.first { $0 > index && days[$0].routine != nil && !days[$0].isDone }
        let today = days[index]
        let moment: Moment = if let openSession, openEnds.map({ date < $0 }) ?? true { .training(openSession) }
            else if let routine = today.routine { today.isDone ? .done(routine) : .today(routine) }
            else if days.allSatisfy({ $0.routine == nil }) { .empty }
            else { .rest(next: next.flatMap { days[$0].routine }, inDays: next.map { $0 - index } ?? 0) }
        return Content(moment: moment, week: week, todayIndex: index - start, done: week.count(where: \.isDone), goal: goal)
    }

    /// Cuándo cambia el widget: ahora, cuando una sesión olvidada deja de contar y cada medianoche mientras haya días guardados.
    public func dates(from now: Date, calendar: Calendar = .current) -> [Date] {
        let today = calendar.startOfDay(for: now)
        let midnights = (1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let known = Set(days.map(\.stamp))
        let ends = openEnds.map { $0 > now ? [$0] : [] } ?? []
        return [now] + (ends + midnights.filter { known.contains(Self.stamp($0, calendar: calendar)) }).sorted()
    }
}

/// Donde la app deja lo de hoy y el widget lo lee: el llavero que comparten los dos (no pide dar de alta nada en la cuenta
/// de Apple, como sí lo pediría un App Group). No guarda nada secreto ni toca lo demás del llavero.
public enum TodayGlanceStore {
    public static let widgetKind = "com.cenit.app.widgets.hoy"
    /// Info.plist de la app y de la extensión: el grupo con el prefijo del equipo ya puesto.
    static let groupKey = "CenitGrupoDeHoy"

    private static func query() -> [String: Any]? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: groupKey) as? String, !group.isEmpty else { return nil }
        return [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "com.cenit.app.hoy",
                kSecAttrAccount as String: "semana", kSecAttrAccessGroup as String: group]
    }

    /// Verdadero si cambió algo (y hay que volver a dibujar el widget).
    @discardableResult
    public static func save(_ glance: TodayGlance) -> Bool {
        guard glance != load(), var item = query(), let data = try? JSONEncoder().encode(glance) else { return false }
        let status = SecItemUpdate(item as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        item[kSecValueData as String] = data
        // El widget también se dibuja con el iPhone bloqueado.
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    public static func load() -> TodayGlance? {
        guard var item = query() else { return nil }
        item[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(item as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(TodayGlance.self, from: data)
    }
}

extension TodayGlance {
    /// Para la galería de widgets y las pruebas: una semana a medias.
    public static func sample(now: Date, calendar: Calendar = .current) -> TodayGlance {
        let push = Routine(name: "Empuje B", type: .empuje, exercises: 5, minutes: 52)
        let pull = Routine(name: "Tirón A", type: .tiron, exercises: 6, minutes: 55)
        let legs = Routine(name: "Pierna", type: .pierna, exercises: 5, minutes: 60)
        let plan: [Routine?] = [pull, nil, legs, nil, push, nil, nil]
        let index = (calendar.component(.weekday, from: now) + 5) % 7
        // Hoy siempre toca Empuje B, sea el día que sea.
        let days = (0..<14).compactMap { offset -> Day? in
            guard let date = calendar.date(byAdding: .day, value: offset - index, to: now) else { return nil }
            let routine = offset == index ? push : plan[(offset - index + 11) % 7]
            return Day(stamp: stamp(date, calendar: calendar), routine: routine, isDone: offset < index && routine != nil)
        }
        return TodayGlance(days: days, goal: 4)
    }
}
