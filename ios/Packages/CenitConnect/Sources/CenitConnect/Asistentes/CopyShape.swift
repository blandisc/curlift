import Foundation

/// Lo que se copia, campo por campo (los mismos nombres que `servicio/mcp/src/copia.ts`). Es la lista cerrada de lo que
/// puede salir: **aquí no existe** un campo para notas, esfuerzo, RPE, pulso, calorías, peso corporal, volumen ni 1RM.
/// Agregar uno rompe `AsistentesCopiaTests` a propósito.
public enum CopyShape {
    /// Un nombre como lo ve la persona: en un renglón, sin letras que no se ven (con ellas, una rutina copiada de alguien le
    /// puede hablar al asistente sin que se note) y de 80 como mucho.
    static func name(_ text: String) -> String {
        let visible = text.unicodeScalars.filter { scalar in
            // Los que unen letras y emojis se quedan.
            if scalar.value == 0x200C || scalar.value == 0x200D || scalar.properties.isWhitespace { return true }
            if (0xE0000...0xE0FFF).contains(scalar.value) { return false }
            return ![.control, .format, .privateUse, .unassigned].contains(scalar.properties.generalCategory)
        }
        let line = String(String.UnicodeScalarView(visible)).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return String(String.UnicodeScalarView(line.unicodeScalars.prefix(80)))
    }

    /// Una serie. Los pesos van en kilos; en un ejercicio con tu peso, solo lo que se agrega (o ayuda, en negativo).
    public struct Serie: Codable, Hashable, Sendable {
        public var k: Double
        public var r: Int?
        /// Segundos.
        public var s: Int?
        /// El tipo, si no es normal. «Al fallo» no se dice: es esfuerzo.
        public var t: String?
        /// El lado, si no son los dos.
        public var l: String?
        /// Kilos de los tramos siguientes de una serie descendente.
        public var d: [Double]?

        public init(k: Double, r: Int? = nil, s: Int? = nil, t: String? = nil, l: String? = nil, d: [Double]? = nil) {
            self.k = Self.clean(k)
            self.r = r
            self.s = s
            self.t = t.flatMap { ["normal", "failure"].contains($0) ? nil : $0 }
            self.l = l.flatMap { $0 == "both" ? nil : $0 }
            self.d = d.flatMap { $0.isEmpty ? nil : $0.map(Self.clean) }
        }

        /// A gramos: sin el ruido de pasar de libras a kilos.
        static func clean(_ kilograms: Double) -> Double { (kilograms * 1000).rounded() / 1000 }
    }

    struct Indice: Codable, Hashable {
        struct Ejercicio: Codable, Hashable { var id, es, en: String; var cp: Bool?; var veces: Int; var ultima: String }
        var al_dia: String
        var unidad: String
        var meses: [String]
        var ejercicios: [Ejercicio]
    }
    struct Semana: Codable, Hashable {
        struct Toca: Codable, Hashable { var id, nombre: String }
        struct Hecha: Codable, Hashable { var rutina: String; var minutos: Int }
        struct Dia: Codable, Hashable { var fecha: String; var toca: Toca?; var hechas: [Hecha] }
        var meta: Int?
        var dias: [Dia]
    }
    struct Programa: Codable, Hashable {
        struct Dia: Codable, Hashable { var es, en: String; var rutina: String? }
        var es, en: String
        var semana, semanas: Int
        var pausa: Bool
        var dias: [Dia]
    }
    struct Rutina: Codable, Hashable {
        struct Ejercicio: Codable, Hashable {
            var id, es, en: String
            var cp: Bool?
            /// El programa le pone el peso: no se puede proponer otro.
            var fijo: Bool?
            var series: [Serie]
            var min: Int?
            var max: Int?
        }
        var id, nombre: String
        var dias: [Int]
        var minutos: Int
        var ejercicios: [Ejercicio]
    }
    struct Marca: Codable, Hashable { var k: Double; var r: Int; var f: String }
    struct Record: Codable, Hashable { var id, es, en: String; var cp: Bool?; var peso: Marca?; var reps: Marca? }
    struct Sesion: Codable, Hashable {
        struct Ejercicio: Codable, Hashable { var id: String; var s: [Serie] }
        var f, rutina: String
        var minutos: Int
        var e: [Ejercicio]
    }
    struct DeEjercicio: Codable, Hashable { var f: String; var s: [Serie] }
}

/// Lo guardado en Cénit que hace falta para armar la copia. Lo llena la app (`AssistantCopyReader`), que ya no trae aquí
/// nada de Salud.
public struct CopySource: Sendable {
    public struct Exercise: Hashable, Sendable {
        public var id, es, en: String
        /// Con tu peso: los kilos son lo que se agrega.
        public var bodyweight: Bool
        public init(id: String, es: String, en: String, bodyweight: Bool) {
            self.id = id
            self.es = es
            self.en = en
            self.bodyweight = bodyweight
        }
    }
    public struct Routine: Hashable, Sendable {
        public struct Item: Hashable, Sendable {
            public var exercise: String
            public var sets: [CopyShape.Serie]
            public var reps: ClosedRange<Int>?
            /// El peso sale de un porcentaje del programa (Training Max), no de la rutina.
            public var weightFromProgram: Bool
            public init(exercise: String, sets: [CopyShape.Serie], reps: ClosedRange<Int>? = nil, weightFromProgram: Bool = false) {
                self.exercise = exercise
                self.sets = sets
                self.reps = reps
                self.weightFromProgram = weightFromProgram
            }
        }
        public var id, name: String
        /// 1 = lunes … 7 = domingo.
        public var weekdays: [Int]
        public var minutes: Int
        public var items: [Item]
        public init(id: String, name: String, weekdays: [Int], minutes: Int, items: [Item]) {
            self.id = id
            self.name = name
            self.weekdays = weekdays
            self.minutes = minutes
            self.items = items
        }
    }
    public struct Workout: Hashable, Sendable {
        public struct Item: Hashable, Sendable {
            public var exercise: String
            public var sets: [CopyShape.Serie]
            public init(exercise: String, sets: [CopyShape.Serie]) {
                self.exercise = exercise
                self.sets = sets
            }
        }
        public var start: Date
        public var routine: String
        public var minutes: Int
        public var items: [Item]
        public init(start: Date, routine: String, minutes: Int, items: [Item]) {
            self.start = start
            self.routine = routine
            self.minutes = minutes
            self.items = items
        }
    }
    public struct Program: Hashable, Sendable {
        public struct Day: Hashable, Sendable {
            public var es, en: String
            public var routine: String?
            public init(es: String, en: String, routine: String?) {
                self.es = es
                self.en = en
                self.routine = routine
            }
        }
        public var es, en: String
        public var week, weeks: Int
        public var paused: Bool
        public var days: [Day]
        public init(es: String, en: String, week: Int, weeks: Int, paused: Bool, days: [Day]) {
            self.es = es
            self.en = en
            self.week = week
            self.weeks = weeks
            self.paused = paused
            self.days = days
        }
    }

    public var now: Date
    /// Con la semana desde el lunes y la zona del teléfono.
    public var calendar: Calendar
    public var pounds: Bool
    public var exercises: [Exercise]
    public var routines: [Routine]
    /// Terminados, de cualquier orden.
    public var workouts: [Workout]
    public var program: Program?
    /// Qué rutina toca cada día («AAAA-MM-DD»), de esta semana y la siguiente.
    public var planned: [String: String]
    public var weeklyGoal: Int?

    public init(now: Date, calendar: Calendar, pounds: Bool, exercises: [Exercise], routines: [Routine], workouts: [Workout],
                program: Program?, planned: [String: String], weeklyGoal: Int?) {
        self.now = now
        self.calendar = calendar
        self.pounds = pounds
        self.exercises = exercises
        self.routines = routines
        self.workouts = workouts
        self.program = program
        self.planned = planned
        self.weeklyGoal = weeklyGoal
    }
}
