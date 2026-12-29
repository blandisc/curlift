import Foundation
import CenitCore

/// "Tu reloj contó la serie" (Apple Watch v1): "¿Fueron 10 reps?" al soltar la pesa.
///
/// - La Digital Crown corrige el número (`turnCrown`).
/// - "Sí" confirma lo que se ve (`review`): si no se movió, `confirmed`; si se movió, `corrected`.
/// - Esperar 8 s sin tocar hace lo mismo que "Sí" (`isDue`). Tocar la corona vuelve a contar los 8 s.
/// - "Cambiar" deja corregir el peso y las reps (`review(weight:reps:)`).
///
/// La serie ya está marcada (en el iPhone o en la sesión del reloj) con origen `watchAutomatic` y estas reps; la revisión
/// la pasa a `watchConfirmed` o `watchCorrected` (`RepSource.reviewed`).
public struct RepsPrompt: Hashable, Sendable, Identifiable {
    /// Sin tocar nada, la serie se confirma a los 8 s.
    public static let autoConfirm: TimeInterval = 8
    /// Lo más que se puede marcar con la corona.
    public static let repRange: ClosedRange<Int> = 0...100

    /// El id de la serie del reloj (`WatchSetReport.id`).
    public let setID: UUID
    public let ref: SetRef?
    /// Las reps con que se marcó.
    public let logged: Int
    /// El peso con que se marcó (kilos).
    public let weight: Double
    /// Cuándo se soltó la pesa: el reloj de arriba cuenta desde aquí.
    public let setEnd: Date
    /// La serie i de k que se acaba de hacer: "Serie 3 hecha".
    public let setNumber: Int
    /// Qué tan bien contó. Sin contar o con duda, la pantalla lo dice.
    public private(set) var quality: RepCountQuality
    /// Con duda, lo que contó el motor (la otra opción de "¿10 o 9 reps?"). Nil si coincide con lo marcado.
    public private(set) var alternative: Int?
    /// El ejercicio de la serie ("Prensa"), para cuando no contó.
    public let exercise: String?
    /// La clave del ejercicio del catálogo (para lo que aprende el reloj, `RepTrust`).
    public let exerciseKey: String?
    /// Cuántos segundos sin tocar para confirmar solo: 8, o 3 con confianza ganada.
    public let confirmAfter: TimeInterval
    /// La serie la marcó la persona con "Hecha", no el reloj. Pregunta "¿Cuántas reps?" con "Listo" y "Deshacer"; no le
    /// enseña nada al reloj.
    public let isManual: Bool
    /// Lo que contó el reloj en una serie marcada con «Hecha» (nil: no contó). Sirve para compararlo con lo que la persona
    /// confirma, aunque no se enseñe.
    public private(set) var counted: Int?
    /// Ya se ganó decirlo («Conté 10, igual»).
    public private(set) var showsCount: Bool
    /// Lo que se ve ahora (la corona lo mueve).
    public private(set) var reps: Int
    /// Se movió el número con la corona (o con VoiceOver), aunque haya quedado igual.
    public private(set) var crownTurned = false
    /// La última vez que la persona tocó algo (o cuando apareció).
    public private(set) var lastTouch: Date
    private let shownAt: Date

    public var id: UUID { setID }

    public init(setID: UUID, ref: SetRef?, logged: Int, weight: Double, setEnd: Date, setNumber: Int, shownAt: Date,
                quality: RepCountQuality = .sure, alternative: Int? = nil, exercise: String? = nil, exerciseKey: String? = nil,
                confirmAfter: TimeInterval = RepsPrompt.autoConfirm, isManual: Bool = false, counted: Int? = nil,
                showsCount: Bool = false) {
        self.counted = counted
        self.showsCount = showsCount
        self.isManual = isManual
        self.setID = setID
        self.ref = ref
        self.logged = logged
        self.weight = weight
        self.setEnd = setEnd
        self.setNumber = setNumber
        self.quality = quality
        self.alternative = alternative == logged ? nil : alternative
        self.exercise = exercise
        self.exerciseKey = exerciseKey
        self.confirmAfter = confirmAfter
        self.reps = logged
        self.lastTouch = shownAt
        self.shownAt = shownAt
    }

    /// La corona: el número nuevo (acotado) y otros 8 s.
    /// `byButton`: el número se eligió con un botón («9» en «¿10 o 9 reps?»), no con la corona.
    public mutating func turnCrown(to value: Int, at date: Date, byButton: Bool = false) {
        if !byButton { crownTurned = true }
        reps = min(max(value, Self.repRange.lowerBound), Self.repRange.upperBound)
        lastTouch = date
    }

    /// Llegó el conteo de esta serie, con la pregunta ya abierta. Solo cambia lo que se ve si nadie la ha tocado: el número
    /// que la persona ya movió no se toca, y lo contado queda para comparar. True: ahora son dos teclas.
    public mutating func countArrived(_ reps: Int?, proposal: RepProposal) -> Bool {
        guard let reps else { return false }
        counted = reps
        guard isManual, !crownTurned, lastTouch == shownAt, self.reps == logged else { return false }
        showsCount = proposal != .silent
        guard case .differs(let other) = proposal else { return false }
        alternative = other
        quality = .unsure
        return true
    }

    /// Cuándo se confirma solo.
    public var deadline: Date { lastTouch.addingTimeInterval(confirmAfter) }

    /// Qué fracción de los 8 s pasó (0 a 1), para el contador del botón "Sí". Nil si duda: no se confirma sola.
    public func progress(at date: Date) -> Double? {
        guard confirmsAlone else { return nil }
        return min(max(date.timeIntervalSince(lastTouch) / confirmAfter, 0), 1)
    }

    /// Se confirma sola a los 8 s, salvo cuando el reloj duda del número.
    public var confirmsAlone: Bool { quality != .unsure }

    /// Ya pasaron los 8 s sin tocar (y se confirma sola).
    public func isDue(at date: Date) -> Bool { confirmsAlone && date >= deadline }

    /// Con VoiceOver, lo mínimo que espera antes de cerrarse sola: en 3 s no se alcanza a oír la pregunta ni a cambiar el número.
    public static let voiceOverConfirm: TimeInterval = 30

    public static func confirmAfter(_ seconds: TimeInterval, voiceOver: Bool) -> TimeInterval {
        voiceOver ? max(seconds, voiceOverConfirm) : seconds
    }

    /// "Sí" (o los 8 s): lo que se ve.
    public var review: SetReview { reps == logged ? .confirmed : .corrected(reps: reps) }

    /// "No fue una serie".
    public var notASet: SetReview { .notASet }

    /// "Cambiar": el peso (kilos) y las reps que eligió la persona.
    public func review(weight newWeight: Double, reps newReps: Int) -> SetReview {
        if abs(newWeight - weight) > 0.0001 { return .correctedLoad(weight: newWeight, reps: newReps) }
        return newReps == logged ? .confirmed : .corrected(reps: newReps)
    }
}

extension SetReview {
    /// El origen que deja esta revisión en una serie del reloj.
    public var repSource: RepSource {
        RepSource.watchAutomatic.reviewed(changed: self != .confirmed && self != .notASet)
    }
}
