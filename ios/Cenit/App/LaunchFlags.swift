import Foundation

/// Las banderas de arranque `-cenit…` (pantallas de demostración, semillas, relojes fijos, estados falsos de Salud, fallas
/// de guardado inyectadas): solo existen en Debug. En una compilación Release se leen siempre vacías, así que nadie puede
/// abrir la app de verdad con datos falsos ni inyectarle fallas. "Cénit muestra" (una compilación Release con la
/// condición MUESTRA) no depende de ninguna: abre su demo por la condición (`DemoScreen.fromLaunchArguments`).
///
/// Toda lectura de una bandera `-cenit…` pasa por aquí; las preferencias que la app guarda (`cenitUltimoRespaldo`,
/// `cenitDatosBorrados`…) no son banderas y se leen directo.
enum LaunchFlags {
    /// Hay banderas (Debug).
    static var areEnabled: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    /// `-cenitScreen hoy` → "hoy".
    static func string(_ key: String, _ defaults: UserDefaults = .standard) -> String? {
        areEnabled ? defaults.string(forKey: key) : nil
    }

    /// `-cenitFresh YES` → true.
    static func bool(_ key: String, _ defaults: UserDefaults = .standard) -> Bool {
        areEnabled && defaults.bool(forKey: key)
    }

    /// `-cenitPesoAnotado 78.6` → 78.6 (0 sin la bandera, como `UserDefaults.double`).
    static func double(_ key: String, _ defaults: UserDefaults = .standard) -> Double {
        areEnabled ? defaults.double(forKey: key) : 0
    }

    /// `-cenitCuerpoPunto 3` → 3; nil sin la bandera.
    static func integer(_ key: String, _ defaults: UserDefaults = .standard) -> Int? {
        guard areEnabled, defaults.object(forKey: key) != nil else { return nil }
        return defaults.integer(forKey: key)
    }

    /// El valor que sigue a un argumento (`-cenitSalud real` → "real"), leído de los argumentos del proceso.
    static func argument(_ name: String, in arguments: [String] = ProcessInfo.processInfo.arguments) -> String? {
        guard areEnabled, let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    /// El argumento está, con o sin valor (`-cenitRelojSimulado`).
    static func has(_ name: String, in arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        areEnabled && arguments.contains(name)
    }
}
