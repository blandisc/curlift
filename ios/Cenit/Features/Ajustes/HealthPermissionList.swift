import SwiftUI
import CenitDesign

/// Lo que Cénit lee y guarda en Apple Salud, dicho igual en la bienvenida ("Conecta Apple Salud") y en Ajustes → Apple
/// Salud. Tiene que coincidir con `HealthKitAuthorizer.readTypes` y `shareTypes` (`SaludIntegracionTests` lo revisa).
struct HealthPermissionList: View {
    /// Una fila: qué es, para qué y si Cénit lo lee, lo guarda o las dos.
    struct Item {
        enum Access: Hashable { case reads, saves, readsAndSaves }
        var systemImage: String
        var title: LocalizedStringResource
        var detail: LocalizedStringResource
        var access: Access
    }

    static let items: [Item] = [
        Item(systemImage: "heart", title: "Pulso", detail: "Para el descanso por pulso y tu zona", access: .reads),
        Item(systemImage: "dumbbell", title: "Entrenamientos",
             detail: "Cada sesión, también las que registras a mano; los de otras apps, para no repetirlos", access: .readsAndSaves),
        Item(systemImage: "flame", title: "Calorías", detail: "Las de cada sesión", access: .readsAndSaves),
        Item(systemImage: "gauge.with.dots.needle.67percent", title: "Esfuerzo", detail: "«¿Qué tan dura fue?» de cada sesión",
             access: .readsAndSaves),
        Item(systemImage: "scalemass", title: "Peso", detail: "El que anotas en Curlift; también lo lee para Cuerpo", access: .readsAndSaves),
        Item(systemImage: "ruler", title: "Estatura, grasa, masa magra e IMC", detail: "Para Cuerpo y las calorías", access: .reads),
        Item(systemImage: "birthday.cake", title: "Fecha de nacimiento", detail: "Para tu perfil, el pulso y las calorías", access: .reads),
    ]

    var body: some View {
        ForEach([Item.Access.readsAndSaves, .reads, .saves], id: \.self) { access in
            let items = Self.items.filter { $0.access == access }
            if !items.isEmpty {
                SettingsDetailCard {
                    Self.accessText(access).cenitText(.rowTitle).accessibilityAddTraits(.isHeader)
                    ForEach(items, id: \.systemImage) { item in
                        PermissionRow(systemImage: item.systemImage, title: Text(item.title), detail: Text(item.detail))
                            .accessibilityValue(Self.accessText(access))
                    }
                }
            }
        }
    }

    static func accessText(_ access: Item.Access) -> Text {
        switch access {
        case .reads: Text("Lee")
        case .saves: Text("Guarda")
        case .readsAndSaves: Text("Lee y guarda")
        }
    }
}
