import Foundation

/// En qué ejercicios el reloj se anima a contar reps.
///
/// Donde la muñeca hace todo el recorrido, con los dos brazos a la vez y siempre por el mismo camino: curl, elevación
/// lateral, remo y jalón. Desde el 25 dic 2026, también donde ya hay pruebas con Apple Watch: sentadilla con barra, press
/// banca, peso muerto, press de hombro con mancuernas y tríceps. Entran comparando callados, como todos (`RepTrust`).
/// Fuera: máquinas de pierna y Smith, press con barra de hombro, inclinados, las variantes con pausa y los de un brazo.
/// También el jalón con banda: en las pruebas acertaba menos de la mitad de las series.
/// La lista es explícita, ejercicio por ejercicio: adivinar por el nombre dejaba pasar aductores, abdominales y los de un
/// solo brazo, donde el reloj puede ir en el otro.
public enum RepCountability {
    public static let keys: Set<String> = [
        // Curl
        "barbell-curl", "ez-bar-curl", "ez-bar-cable-curl", "ez-bar-spider-curl", "ez-reverse-curl", "db-curl", "seated-db-curl",
        "incline-db-curl", "hammer-curl", "incline-hammer-curl", "cable-curl", "cable-hammer-curl", "cable-preacher-curl",
        "cable-reverse-curl", "preacher-curl", "spider-curl", "reverse-curl", "db-reverse-curl", "band-curl", "machine-curl",
        "close-grip-barbell-curl", "wide-grip-barbell-curl", "plate-curl",
        // Elevación lateral
        "lateral-raise", "seated-lateral-raise", "machine-lateral-raise", "band-lateral-raise",
        // Remo
        "barbell-row", "pendlay-row", "seated-cable-row", "machine-row", "machine-high-row", "machine-low-row", "t-bar-row",
        "chest-supported-row", "chest-supported-t-bar-row", "seal-row", "smith-row", "bent-over-db-row", "reverse-grip-db-row",
        "reverse-grip-barbell-row", "wide-grip-barbell-row", "reverse-grip-cable-row", "wide-grip-cable-row", "band-row",
        // Jalón
        "lat-pulldown", "close-grip-lat-pulldown", "neutral-grip-lat-pulldown",
        "reverse-grip-lat-pulldown", "machine-lat-pulldown", "straight-arm-pulldown",
        "rope-straight-arm-pulldown",
        // Sentadilla con barra libre
        "squat", "low-bar-squat", "wide-stance-squat", "front-squat",
        // Press banca
        "bench-press", "close-grip-bench-press", "wide-grip-bench-press", "feet-up-bench-press", "db-bench-press",
        "neutral-grip-db-press",
        // Peso muerto con barra
        "deadlift", "sumo-deadlift", "romanian-deadlift",
        // Press de hombro con mancuernas
        "db-shoulder-press", "standing-db-shoulder-press", "neutral-grip-shoulder-press",
        // Tríceps: acostado, sobre la cabeza y en polea
        "skull-crusher", "ez-bar-skull-crusher", "db-skull-crusher", "cable-skull-crusher", "barbell-overhead-extension",
        "ez-bar-overhead-extension", "db-overhead-extension", "overhead-triceps-extension", "triceps-pushdown",
        "rope-pushdown", "v-bar-pushdown", "reverse-grip-pushdown",
    ]

    public static func counts(_ exerciseKey: String?) -> Bool {
        exerciseKey.map(keys.contains) ?? false
    }
}

/// Lo que el reloj contó en la serie que la persona acaba de marcar con «Hecha», y si ya se ganó decirlo.
///
/// Primero cuenta callado: compara su número con el que la persona confirma con un toque o con la corona. Cuando ya acertó
/// lo suficiente en ese ejercicio (`RepTrust.proposes`), lo enseña en la misma pantalla de «¿Cuántas reps?».
public enum RepProposal: Hashable, Sendable {
    /// No contó, o aún no es confiable: la pantalla queda igual que siempre.
    case silent
    /// Contó lo mismo que el plan: lo dice y se cierra sola.
    case matches
    /// Contó otra cosa: dos teclas, lo del plan y lo contado; no se cierra sola ni guarda nada sin un toque.
    case differs(Int)

    /// Lo que cabe pensar que es un conteo y no ruido: ni una rep suelta ni más del doble del plan.
    public static func isPlausible(_ counted: Int, planned: Int) -> Bool {
        counted >= 2 && counted <= max(planned * 2, planned + 5)
    }

    public static func make(counted: Int?, planned: Int, exerciseKey: String?, trust: RepTrust) -> RepProposal {
        guard let counted, RepCountability.counts(exerciseKey), trust.proposes(for: exerciseKey),
              isPlausible(counted, planned: planned) else { return .silent }
        return counted == planned ? .matches : .differs(counted)
    }

    /// Una serie que vio el detector vale si acaba de terminar: una vieja (de antes de caminar por agua) no cuenta.
    public static let freshness: TimeInterval = 25

    public static func isFresh(end: Date, now: Date) -> Bool {
        let ago = now.timeIntervalSince(end)
        return ago >= -1 && ago <= freshness
    }
}
