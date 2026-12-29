import Foundation

/// Ejercicios con forma fija, como el curl 21. La forma viene puesta (21 = 7 abajo, 7 arriba y 7 completas): en la sesión
/// solo se anota el peso.
struct FixedForm: Equatable {
    let reps: Int
    let parts: String

    static func of(_ exerciseID: String) -> FixedForm? {
        switch exerciseID {
        case "curl-21s":
            FixedForm(reps: 21, parts: String(localized: "7 abajo · 7 arriba · 7 completas",
                                                comment: "La forma fija del curl 21"))
        default: nil
        }
    }
}
