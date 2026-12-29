import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// Metas de la semana: entrenamientos, minutos y calorías con − y +, la barra de cada meta con la raya de tu promedio real
/// de las últimas 8 semanas, y cuál ves primero en "Tu semana" de Entrenar. Se abre desde Tú y desde "Metas" de Entrenar.
/// Todo se guarda en `WeeklyGoals` al tocar.
struct GoalsView: View {
    var onBack: () -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Query(filter: #Predicate<Workout> { $0.endedAt != nil }, sort: \Workout.startedAt) private var workouts: [Workout]
    @Query private var goalsList: [WeeklyGoals]
    @Query private var onboardingStates: [OnboardingState]

    static func scheduleNote(days: Int?, sessions: Int) -> String? {
        guard let days, days > 0, days != sessions else { return nil }
        return String(localized: "Días por semana: \(days). Meta de sesiones: \(sessions). Cambiar la meta no mueve tus días.")
    }

    var body: some View {
        let data = TuData(now: app.now, workouts: workouts, goal: goalsList.first?.workouts, pauses: goalsList.first?.pauses ?? [])
        ScrollView {
            VStack(alignment: .leading, spacing: CenitSpacing.block) {
                ScreenHeader(title: Text("Metas de la semana"), subtitle: Text("Son la línea de meta de «Tu semana» en Entrenar."),
                             onBack: onBack)
                VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                    // Solo las metas que se ven en la app. Los minutos (no van en Cómo vas) y "Lo que ves primero en
                    // Entrenar" no movían nada: se quitaron de aquí; lo guardado se conserva. Las dos filas se acomodan
                    // igual: si a una no le cabe el control al lado, en las dos va debajo.
                    ViewThatFits(in: .horizontal) {
                        goalRows(data: data, stacked: false)
                        goalRows(data: data, stacked: true)
                    }
                    Text("La raya es tu promedio de las últimas 8 semanas.")
                        .cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, CenitSpacing.screenMargin)
            .padding(.horizontal, CenitSpacing.inline)
            .padding(.bottom, CenitSpacing.screenBottom)
            .frame(maxWidth: sizeClass == .regular ? TuView.regularWidth : .infinity, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .cenitBalancedEdges()
        .cenitPushedPage()
        .foregroundStyle(CenitColor.label)
        .ownHeader()
        .task {
            if goalsList.isEmpty {
                _ = WeeklyGoals.current(in: context)
                context.saveOrReport()
            }
        }
    }

    /// Las metas que se ven en Metas: entrenamientos y calorías.
    static let shownMetrics: [WeekMetric] = [.workouts, .calories]

    private func value(_ metric: WeekMetric) -> Binding<Int> {
        Binding {
            let goals = goalsList.first
            return switch metric {
            case .workouts: goals?.workouts ?? 5
            case .minutes: goals?.minutes ?? 250
            case .calories: goals?.kilocalories ?? 2000
            }
        } set: { value in
            let goals = WeeklyGoals.current(in: context)
            switch metric {
            case .workouts: goals.workouts = value
            case .minutes: goals.minutes = value
            case .calories: goals.kilocalories = value
            }
            goals.setByYouAt = .now
            context.saveOrReport()
        }
    }

    private func goalRows(data: TuData, stacked: Bool) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            ForEach(Self.shownMetrics, id: \.self) { goalRow($0, data: data, stacked: stacked) }
        }
    }

    private func goalRow(_ metric: WeekMetric, data: TuData, stacked: Bool) -> some View {
        let goal = value(metric)
        let average = data.sessionCount > 0 ? data.averages[metric] : nil
        let scale = TuData.scale(metric, goal: Double(goal.wrappedValue), average: average ?? 0)
        let limits = TuData.range(metric)
        return VStack(alignment: .leading, spacing: CenitSpacing.group) {
            if stacked {
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    goalTitle(metric, data: data)
                    stepper(metric, goal: goal, limits: limits)
                }
            } else {
                HStack(spacing: CenitSpacing.group) {
                    goalTitle(metric, data: data).frame(maxWidth: .infinity, alignment: .leading)
                    stepper(metric, goal: goal, limits: limits)
                }
            }
            GoalSegments(filled: Double(goal.wrappedValue) / scale, marker: average.map { $0 / scale },
                         segments: metric == .workouts ? Int(scale.rounded(.up)) : GoalSegments.defaultSegments)
            if metric == .workouts,
               let note = Self.scheduleNote(days: onboardingStates.first?.daysPerWeek, sessions: goal.wrappedValue) {
                // Su largo no decide cómo se acomodan las filas.
                Text(note).cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
                    .frame(idealWidth: 0, maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(data.goalAccessibility(metric, goal: goal.wrappedValue)))
    }

    private func goalTitle(_ metric: WeekMetric, data: TuData) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            Text(TuData.goalName(metric)).cenitFont(.rowTitle)
            Text(data.averageLine(metric)).cenitFont(.meta, numeric: true).foregroundStyle(CenitColor.secondaryLabel)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func stepper(_ metric: WeekMetric, goal: Binding<Int>, limits: (range: ClosedRange<Int>, step: Int)) -> some View {
        CenitStepper(Text(TuData.goalName(metric)), value: goal, in: limits.range, step: limits.step) { TuData.goalNumber($0) }
            .fixedSize()
    }
}

/// La cabecera de las pantallas empujadas de Tú: atrás (redondo de 40), el título grande y una línea de apoyo.
struct ScreenHeader: View {
    let title: Text
    var subtitle: Text?
    var onBack: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            RoundIconButton(Text("Atrás"), systemImage: "chevron.left", action: onBack)
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                title.cenitFont(.screenTitle).accessibilityAddTraits(.isHeader)
                subtitle?.cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, CenitSpacing.group)
    }
}
