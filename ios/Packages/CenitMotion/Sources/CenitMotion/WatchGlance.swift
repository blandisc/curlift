import Foundation
import Security
import CenitCore

/// Cénit fuera de la app del reloj: lo que leen el Smart Stack y las complicaciones.
///
/// La app del reloj lo escribe en `WatchGlanceStore` cada vez que cambia algo que se ve (la serie, el descanso, la rutina de
/// hoy) y la extensión de widgets lo lee para armar su línea de tiempo. Es un valor puro: la línea de tiempo
/// (`moments(from:)`) se prueba sin reloj. Sin red: todo sale del reloj.
public struct WatchGlance: Codable, Hashable, Sendable {
    /// Una rutina, en corto: lo que cabe en la carátula.
    public struct Routine: Codable, Hashable, Sendable {
        public var name: String
        /// `TrainingType.rawValue`.
        public var trainingType: String
        /// El día en que toca (a las 0:00).
        public var day: Date
        public var exerciseCount: Int
        public var setCount: Int

        public init(name: String, trainingType: String, day: Date, exerciseCount: Int, setCount: Int) {
            self.name = name
            self.trainingType = trainingType
            self.day = day
            self.exerciseCount = exerciseCount
            self.setCount = setCount
        }

        public init(_ routine: WatchPlannedRoutine) {
            self.init(name: routine.name, trainingType: routine.trainingType, day: routine.day,
                      exerciseCount: routine.session.exercises.count,
                      setCount: routine.session.exercises.reduce(0) { $0 + $1.workingSetCount })
        }
    }

    /// La sesión en curso, como se ve desde la carátula.
    public struct Session: Codable, Hashable, Sendable {
        public var routineName: String
        public var trainingType: String
        public var clockStart: Date
        public var clockPausedAt: Date?
        /// En serie, el ejercicio de ahora; en descanso, el que sigue.
        public var exercise: String
        public var setNumber: Int
        public var setCount: Int
        public var load: WatchLoad
        /// Serie por tiempo: sus segundos.
        public var seconds: Int?
        public var unit: WeightUnit
        /// Descansando: desde cuándo y hasta cuándo (nil: descanso por pulso o manual, sin fin fijo).
        public var restStartedAt: Date?
        public var restEndsAt: Date?
        public var isFinished: Bool
        /// Las series hechas y las de toda la rutina (el aro de la complicación). Nil sin la lista.
        public var setsDone: Int?
        public var setsTotal: Int?
        /// El iPhone lleva la sesión: su Live Activity ya sube sola al Smart Stack del reloj, así que este widget no pide
        /// subir (no se duplica la tarjeta). Sin iPhone, el widget es el que sube.
        public var phoneLeads: Bool

        public init(routineName: String, trainingType: String, clockStart: Date, clockPausedAt: Date? = nil,
                    exercise: String, setNumber: Int, setCount: Int, load: WatchLoad, seconds: Int? = nil,
                    unit: WeightUnit, restStartedAt: Date? = nil, restEndsAt: Date? = nil, isFinished: Bool = false,
                    setsDone: Int? = nil, setsTotal: Int? = nil, phoneLeads: Bool) {
            self.routineName = routineName
            self.trainingType = trainingType
            self.clockStart = clockStart
            self.clockPausedAt = clockPausedAt
            self.exercise = exercise
            self.setNumber = setNumber
            self.setCount = setCount
            self.load = load
            self.seconds = seconds
            self.unit = unit
            self.restStartedAt = restStartedAt
            self.restEndsAt = restEndsAt
            self.isFinished = isFinished
            self.setsDone = setsDone
            self.setsTotal = setsTotal
            self.phoneLeads = phoneLeads
        }

        /// Lo que dibuja la pantalla del reloj, en corto.
        public init(routineName: String, display d: WatchSetDisplay, phoneLeads: Bool) {
            let progress = d.setsProgress
            self.init(routineName: routineName, trainingType: d.trainingType, clockStart: d.clockStart,
                      clockPausedAt: d.clockPausedAt, exercise: d.exercise, setNumber: d.setNumber, setCount: d.setCount,
                      load: d.load, seconds: d.seconds, unit: d.unit,
                      restStartedAt: d.phase == .resting ? d.rest?.startedAt : nil,
                      restEndsAt: d.phase == .resting ? d.rest?.endsAt : nil,
                      isFinished: d.phase == .finished, setsDone: progress?.done, setsTotal: progress?.total,
                      phoneLeads: phoneLeads)
        }

        public var isResting: Bool { restStartedAt != nil }
    }

    /// El último entrenamiento que se terminó en el reloj: «Hecha hoy» y a qué hora sueles entrenar.
    public struct Finished: Codable, Hashable, Sendable {
        public var routineName: String
        public var trainingType: String
        public var startedAt: Date
        public var endedAt: Date
        public var sets: Int

        public init(routineName: String, trainingType: String, startedAt: Date, endedAt: Date, sets: Int) {
            self.routineName = routineName
            self.trainingType = trainingType
            self.startedAt = startedAt
            self.endedAt = endedAt
            self.sets = sets
        }
    }

    public var updatedAt: Date
    public var session: Session?
    /// La rutina de hoy y la siguiente del plan (con su día): la línea de tiempo cambia sola a medianoche.
    public var today: Routine?
    public var next: Routine?
    public var timeZoneID: String?
    public var lastFinished: Finished?
    /// A qué hora empezaron los últimos entrenamientos (minutos desde las 0:00, el más nuevo al final): con eso la tarjeta
    /// sube sola a la hora en que sueles entrenar.
    public var usualStarts: [Int]

    public init(updatedAt: Date, session: Session? = nil, today: Routine? = nil, next: Routine? = nil,
                timeZoneID: String? = nil, lastFinished: Finished? = nil, usualStarts: [Int] = []) {
        self.updatedAt = updatedAt
        self.session = session
        self.today = today
        self.next = next
        self.timeZoneID = timeZoneID
        self.lastFinished = lastFinished
        self.usualStarts = usualStarts
    }

    /// Cuántos inicios se recuerdan para la hora de siempre.
    public static let usualStartsKept = 10
    /// Una sesión que lleva más que esto sin cambiar se da por perdida (la app se cerró sin avisar): la carátula vuelve a
    /// la rutina de hoy en vez de quedarse en «Serie 3 de 4» para siempre.
    public static let staleSession: TimeInterval = 3 * 3600
    /// La tarjeta sube desde un poco antes de la hora de siempre y se queda arriba un rato.
    public static let usualLead: TimeInterval = 15 * 60
    public static let usualWindow: TimeInterval = 90 * 60

    public var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        if let timeZoneID, let zone = TimeZone(identifier: timeZoneID) { calendar.timeZone = zone }
        return calendar
    }

    /// La rutina que toca el día de `date`, con la misma regla que el reloj (`WatchPlan.routine(on:)`).
    public func routine(on date: Date) -> Routine? {
        switch WatchPlan.pick(today: today?.day, next: next?.day, on: date, calendar: calendar) {
        case .today: today
        case .next: next
        case nil: nil
        }
    }

    /// Ya se entrenó el día de `date` (en el reloj).
    public func finished(on date: Date) -> Finished? {
        lastFinished.flatMap { calendar.isDate($0.endedAt, inSameDayAs: date) ? $0 : nil }
    }

    /// La hora de siempre (minutos desde las 0:00): la mediana de los últimos inicios. Con menos de tres, no se sabe.
    public var usualStart: Int? {
        guard usualStarts.count >= 3 else { return nil }
        let sorted = usualStarts.sorted()
        return sorted[sorted.count / 2]
    }

    /// Suma un inicio a la hora de siempre.
    public mutating func remember(start date: Date) {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        usualStarts.append((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
        if usualStarts.count > Self.usualStartsKept { usualStarts.removeFirst(usualStarts.count - Self.usualStartsKept) }
    }

    /// Lo mismo sin contar la hora en que se escribió (para no recargar los widgets si nada que se ve cambió).
    public func sameContent(as other: WatchGlance) -> Bool {
        var a = self, b = other
        a.updatedAt = .distantPast
        b.updatedAt = .distantPast
        return a == b
    }

    // MARK: - La línea de tiempo

    /// Un momento de la carátula, desde `date`.
    public struct Moment: Hashable, Sendable {
        public enum Kind: Hashable, Sendable {
            /// Fuera del entrenamiento: lo que toca (o nada) y si ya se hizo hoy.
            case idle(Routine?, done: Finished?)
            /// En serie (también al acabar el descanso: toca la serie que seguía).
            case working(Session)
            /// En pausa: nada cuenta.
            case paused(Session)
            /// Descansando.
            case resting(Session)
            /// Ya no queda nada: falta guardar.
            case finished(Session)
        }

        public var date: Date
        public var kind: Kind
        /// Qué tanto debe subir en el Smart Stack (0: nada) y por cuánto tiempo.
        public var relevance: Float
        public var relevanceDuration: TimeInterval

        public init(date: Date, kind: Kind, relevance: Float = 0, relevanceDuration: TimeInterval = 0) {
            self.date = date
            self.kind = kind
            self.relevance = relevance
            self.relevanceDuration = relevanceDuration
        }
    }

    /// Lo que sube entrenando sin iPhone, y fuera a la hora de siempre.
    public static let sessionRelevance: Float = 100
    public static let usualRelevance: Float = 60

    /// Los momentos desde `now`: el de ahora y los que vienen solos (acaba el descanso, empieza el día siguiente, llega la
    /// hora de siempre). Siempre hay al menos uno.
    public func moments(from now: Date) -> [Moment] {
        if let session, now.timeIntervalSince(updatedAt) < Self.staleSession {
            return sessionMoments(session, from: now)
        }
        return idleMoments(from: now)
    }

    /// Cuándo vale la pena volver a armar la línea de tiempo: con sesión, al darla por perdida (cada cambio ya la recarga); sin
    /// ella, a medianoche.
    public func refresh(after now: Date) -> Date {
        let calendar = self.calendar
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(86_400)
        guard session != nil, now.timeIntervalSince(updatedAt) < Self.staleSession else { return midnight }
        return updatedAt.addingTimeInterval(Self.staleSession)
    }

    /// La rutina es de un día que todavía no llega: hoy no toca.
    public func isUpcoming(_ routine: Routine, on date: Date) -> Bool {
        calendar.startOfDay(for: routine.day) > calendar.startOfDay(for: date)
    }

    private func sessionMoments(_ session: Session, from now: Date) -> [Moment] {
        let relevance = session.phoneLeads ? 0 : Self.sessionRelevance
        let lasting = Self.staleSession
        if session.isFinished {
            return [Moment(date: now, kind: .finished(session), relevance: relevance, relevanceDuration: lasting)]
        }
        if session.clockPausedAt != nil {
            return [Moment(date: now, kind: .paused(session), relevance: relevance, relevanceDuration: lasting)]
        }
        guard session.isResting else {
            return [Moment(date: now, kind: .working(session), relevance: relevance, relevanceDuration: lasting)]
        }
        var moments = [Moment(date: now, kind: .resting(session), relevance: relevance,
                              relevanceDuration: session.restEndsAt.map { max($0.timeIntervalSince(now), 0) } ?? lasting)]
        // Al acabar el descanso toca la serie que seguía (la del descanso), aunque el reloj no haya escrito todavía.
        if let end = session.restEndsAt, end > now {
            var working = session
            working.restStartedAt = nil
            working.restEndsAt = nil
            moments.append(Moment(date: end, kind: .working(working), relevance: relevance, relevanceDuration: lasting))
        }
        return moments
    }

    private func idleMoments(from now: Date) -> [Moment] {
        let calendar = self.calendar
        let startOfToday = calendar.startOfDay(for: now)
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) else {
            return [Moment(date: now, kind: .idle(routine(on: now), done: finished(on: now)))]
        }
        var moments = [Moment(date: now, kind: .idle(routine(on: now), done: finished(on: now)))]
        // La hora de siempre, hoy, si todavía no llega, hay rutina y no se ha entrenado.
        if let usual = usualStart, routine(on: now) != nil, finished(on: now) == nil,
           let at = calendar.date(byAdding: .minute, value: usual, to: startOfToday)?.addingTimeInterval(-Self.usualLead) {
            if at > now {
                moments.append(Moment(date: at, kind: .idle(routine(on: at), done: nil), relevance: Self.usualRelevance,
                                      relevanceDuration: Self.usualWindow))
            } else if now < at.addingTimeInterval(Self.usualWindow) {
                moments[0].relevance = Self.usualRelevance
                moments[0].relevanceDuration = at.addingTimeInterval(Self.usualWindow).timeIntervalSince(now)
            }
        }
        // A medianoche cambia lo que toca.
        moments.append(Moment(date: tomorrow, kind: .idle(routine(on: tomorrow), done: finished(on: tomorrow))))
        return moments.sorted { $0.date < $1.date }
    }
}

extension WatchPlan {
    /// Cuál de las dos rutinas toca el día de `date` (la regla de `routine(on:)`, también para la carátula).
    public enum Pick: Sendable { case today, next }

    public static func pick(today: Date?, next: Date?, on date: Date, calendar: Calendar) -> Pick? {
        if let today, calendar.isDate(today, inSameDayAs: date) { return .today }
        if let next, calendar.isDate(next, inSameDayAs: date) || next < date { return .next }
        if today != nil { return .today }
        return next != nil ? .next : nil
    }
}

/// Donde la app del reloj deja lo que se ve en la carátula y la extensión lo lee: el llavero que comparten las dos (como
/// `TodayGlanceStore` en el iPhone), que no pide dar de alta nada en la cuenta de Apple. No guarda nada secreto.
public enum WatchGlanceStore {
    /// El `kind` del widget del reloj (para recargarlo desde la app).
    public static let widgetKind = "com.cenit.app.watchkitapp.hoy"
    /// Info.plist de la app y de la extensión: el grupo con el prefijo del equipo ya puesto.
    static let groupKey = "CenitGrupoDeCaratula"

    static func encode(_ glance: WatchGlance) -> Data? { try? WatchJSON.encoder().encode(glance) }
    static func decode(_ data: Data) -> WatchGlance? { try? WatchJSON.decoder().decode(WatchGlance.self, from: data) }

    private static func query() -> [String: Any]? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: groupKey) as? String, !group.isEmpty else { return nil }
        return [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "com.cenit.app.caratula",
                kSecAttrAccount as String: "hoy", kSecAttrAccessGroup as String: group]
    }

    public static func load() -> WatchGlance? {
        guard var item = query() else { return nil }
        item[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(item as CFDictionary, &result) == errSecSuccess else { return nil }
        return (result as? Data).flatMap(decode)
    }

    /// Verdadero si quedó guardado.
    @discardableResult
    public static func save(_ glance: WatchGlance) -> Bool {
        guard var item = query(), let data = encode(glance) else { return false }
        let status = SecItemUpdate(item as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        item[kSecValueData as String] = data
        // La carátula también se dibuja con el reloj bloqueado.
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}
