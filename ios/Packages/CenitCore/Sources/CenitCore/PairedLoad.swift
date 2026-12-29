import Synchronization

/// En un ejercicio con dos mancuernas se anota lo que pesa una; el volumen cuenta las dos. La app registra al arrancar qué
/// ejercicios van con un par (`register`); todo volumen pasa por `factor`.
public enum PairedLoad {
    private static let ids = Mutex<Set<String>>([])

    public static func register(_ exerciseIDs: Set<String>) { ids.withLock { $0 = exerciseIDs } }

    /// 2 si el ejercicio va con dos mancuernas, 1 si no.
    public static func factor(_ exerciseID: String) -> Double { ids.withLock { $0.contains(exerciseID) } ? 2 : 1 }
}
