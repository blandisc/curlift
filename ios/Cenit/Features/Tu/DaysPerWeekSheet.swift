import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

extension TuData {
    /// "3 · L, X y V": los días por semana y los que propone Cénit. Sin elegir, "–".
    static func daysValue(_ state: OnboardingState?) -> String {
        guard let state, state.daysPerWeek > 0 else { return "–" }
        let count = state.daysPerWeek.formatted()
        guard !state.plannedWeekdays.isEmpty else { return count }
        return "\(count) · \(RoutineDays.value(state.plannedWeekdays))"
    }

    /// Lo mismo para VoiceOver: "3 · lunes, miércoles y viernes".
    static func spokenDays(_ state: OnboardingState?) -> String {
        guard let state, state.daysPerWeek > 0, !state.plannedWeekdays.isEmpty else { return daysValue(state) }
        return "\(state.daysPerWeek.formatted()) · \(RoutineDays.spoken(state.plannedWeekdays))"
    }
}

/// "Días por semana" desde Tú: el mismo control de Antes de empezar (`SegmentedCapsule` de 2 a 6). Se guarda en
/// `OnboardingState` al tocar (alimenta Explorar y la sugerencia del primer día) y Cénit vuelve a proponer los días.
struct DaysPerWeekSheet: View {
    let now: Date

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var states: [OnboardingState]

    // Volver a una frecuencia durante esta edición recupera su selección manual.
    @State private var selections: [Int: Set<Int>] = [:]

    private var days: Binding<Int> {
        Binding(get: { states.first.map { $0.daysPerWeek > 0 ? $0.daysPerWeek : 3 } ?? 3 }) { value in
            let state = OnboardingState.current(in: context)
            let current = state.daysPerWeek
            guard current != value else { return }
            if current > 0 { selections[current] = state.plannedWeekdays }
            state.daysPerWeek = value
            state.plannedWeekdays = selections[value] ?? FirstRun.proposedWeekdays(count: value, from: now)
            context.saveOrReport()
        }
    }

    var body: some View {
        // La receta de hoja: título y "Listo" arriba, el control y lo que propone Cénit.
        CenitSheetScreen(Text("Días por semana"), subtitle: Text("Esto ajusta las recomendaciones. Los días ya programados se mantienen.")) {
            Button("Listo") { dismiss() }
                .buttonStyle(.cenitCapsule(.primary, size: .filter))
        } content: {
            SegmentedCapsule(selection: days, options: OnboardingModel.dayOptions.map { .init($0, title: Text($0.formatted())) })
                .fixedSize(horizontal: false, vertical: true)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("Días por semana"))
            Text(TuData.daysValue(states.first))
                .cenitText(.supporting)
                .accessibilityLabel(Text(TuData.spokenDays(states.first)))
        }
    }
}
