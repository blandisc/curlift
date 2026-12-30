import SwiftUI
import CenitCore
import CenitDesign

/// Lo que enseña la raíz de la Biblioteca: abre en los programas y los ejercicios quedan a un toque.
enum LibraryShelf: String, CaseIterable {
    case programs, exercises

    var title: Text {
        switch self {
        case .programs: Text("Programas")
        case .exercises: Text("Ejercicios")
        }
    }

    var prompt: Text {
        switch self {
        case .programs: Text("Buscar un programa")
        case .exercises: Text("Buscar ejercicio")
        }
    }
}

/// Todos los programas por lo que necesitas, con el mismo renglón del recorrido. Tocar uno abre su ficha.
struct LibraryPrograms: View {
    @Binding var need: ProgramNeed?
    let query: String
    /// El que sigues, con su palomita.
    let activeID: String?
    let onOpen: (Program) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let groups = Self.groups(need: need, query: query)
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            CenitCarousel {
                FilterChip(title: Text("Todos"), type: nil, isOn: need == nil) { need = nil }
                ForEach(ProgramNeed.allCases) { option in
                    FilterChip(title: Text(verbatim: option.title), type: nil, isOn: option == need) { need = option == need ? nil : option }
                }
            }
            .sensoryFeedback(.selection, trigger: need)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("¿Qué necesitas?"))
            if groups.isEmpty {
                CenitEmptyState(systemImage: "magnifyingglass", title: Text("Ningún programa se llama así"))
                if need != nil {
                    Button("Quitar filtros") { need = nil }
                        .buttonStyle(.cenitCapsule(.secondary, size: .compact))
                }
            }
            VStack(alignment: .leading, spacing: CenitSpacing.block) {
                ForEach(groups, id: \.need) { group in
                    CenitSection(Text(verbatim: group.need.title)) {
                        LazyVStack(spacing: CenitSpacing.item) {
                            ForEach(group.programs) { program in
                                Button { onOpen(program) } label: {
                                    RecorridoProgramRow(programID: program.id, title: Text(verbatim: program.recorridoName), gear: program.recorridoWeek,
                                                        isOn: program.id == activeID, isLargeType: typeSize >= .xxxLarge)
                                }
                                .buttonStyle(CenitPressStyle())
                                .accessibilityValue(program.id == activeID ? Text("Es el que sigues") : Text(verbatim: ""))
                                .accessibilityHint(Text("Ver el programa"))
                                .accessibilityIdentifier("biblioteca.programa.\(program.id)")
                            }
                        }
                    }
                }
            }
        }
    }

    struct Group {
        let need: ProgramNeed
        let programs: [Program]
    }

    /// Los grupos con algo que enseñar. Se busca por nombre, por lo que necesitas, por los días y por el equipo.
    static func groups(need: ProgramNeed?, query: String, english: Bool = AppLanguage.isEnglish) -> [Group] {
        let text = query.trimmingCharacters(in: .whitespaces)
        return (need.map { [$0] } ?? ProgramNeed.allCases).compactMap { need in
            let found = text.isEmpty ? need.programs : need.programs.filter { program in
                let equipment = ProgramGuide.guide(program.id)?.equipment.resolved(english: english) ?? ""
                return [program.name.resolved(english: english), need.title, program.recorridoWeek, equipment].contains { $0.localizedStandardContains(text) }
            }
            return found.isEmpty ? nil : Group(need: need, programs: found)
        }
    }
}
