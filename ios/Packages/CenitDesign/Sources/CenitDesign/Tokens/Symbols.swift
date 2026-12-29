/// Un ícono, una idea. Los SF Symbols que se confundían tienen aquí un solo dueño: la ✕ era cerrar, deshacer, salir de la
/// sesión y dejar el programa; la superserie tenía dos dibujos y uno era el de reemplazar. Una pantalla pide el ícono por lo
/// que hace (`CenitSymbol.close`), nunca el nombre del símbolo; la guardia (`icono-con-dueño` en
/// `ios/scripts/design-lint-rules.json`) no deja escribirlos sueltos fuera de este archivo.
public enum CenitSymbol {
    /// ✕: cerrar una hoja, una pantalla a pantalla completa, una búsqueda o un flujo. Solo eso.
    public static let close = "xmark"
    /// ↗︎: hacer ese ejercicio ahora (los pendientes de la sesión que no son el que sigue).
    public static let doNow = "arrow.up.forward"
    /// ↩︎: deshacer lo que se acaba de cambiar (el cambio de peso o reps en la placa).
    public static let undo = "arrow.uturn.backward"
    /// La cadena: unir en superserie, en la sesión y en el editor de rutinas.
    public static let superset = "link"
    /// ⇄: reemplazar un ejercicio por otro, o un programa por otro.
    public static let replace = "arrow.left.arrow.right"
    /// Salir de algo que sigue (dejar el programa).
    public static let leave = "rectangle.portrait.and.arrow.right"
    /// Pausa: pausar la sesión, y el botón de la cabecera de la sesión que abre "Pausar o terminar".
    public static let pause = "pause.fill"
    /// ⌄: bajar la sesión sin pausarla: sigue corriendo en la barra de abajo. Los desplegables usan su propia flecha chica
    /// junto al texto (`cenitIcon(.chevron)`); este es el botón redondo de la cabecera de la sesión.
    public static let minimize = "chevron.down"
    /// Las conexiones con otras apps (Apple Salud, Technogym, tu modelo).
    public static let connections = "app.connected.to.app.below.fill"
    /// ↗: sale de Cénit hacia otra app o la web (la técnica en YouTube).
    public static let external = "arrow.up.right"
    /// ▶: reproducir (el video de técnica en la ficha, la figura animada).
    public static let play = "play.fill"

    /// Cada idea con su símbolo, para la prueba de que ninguno se repite.
    public static let all: [(name: String, symbol: String)] = [
        ("close", close), ("doNow", doNow), ("undo", undo), ("superset", superset), ("replace", replace), ("leave", leave), ("pause", pause),
        ("minimize", minimize),
        ("connections", connections), ("external", external), ("play", play),
    ]
}
