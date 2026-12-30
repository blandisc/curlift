import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

struct TuProgramWeek: View {
    let program: EnrolledProgram
    let now: Date
    @Query(sort: \Routine.createdAt) private var routines: [Routine]
    @Query(filter: #Predicate<Workout> { $0.endedAt != nil }, sort: \Workout.startedAt) private var workouts: [Workout]
    @Query(sort: \DaySwap.createdAt) private var swaps: [DaySwap]

    static func plan(_ program: EnrolledProgram, workouts: [Workout], swaps: [DaySwap], now: Date) -> [Int: String] {
        let schedule = HoyData.programSchedule(program, workouts: workouts, now: now)
        guard schedule.isActive, let monday = WeekPlan.week(containing: now).first else { return [:] }
        let finished = workouts.filter { $0.startedAt < now }.map { HoyData.Finished(date: $0.startedAt, key: $0.routineKey) }
        let changes = HoyData.Swap.applicable(swaps.map(\.value), weekStart: monday, now: now, shifted: schedule.shifted,
                                              finished: finished, program: schedule.routineKeys, counted: schedule.counted)
        var week = WeekSwap.apply(schedule.byWeekday, changes: changes.map(\.change))
        // La proyección solo incluye lo pendiente. Conserva también las sesiones ya acreditadas.
        let counted = Set(schedule.counted)
        for workout in workouts where counted.contains(workout.startedAt) && workout.startedAt >= monday && workout.startedAt <= now {
            week[WeekPlan.mondayBasedWeekday(workout.startedAt)] = workout.routineKey
        }
        return week
    }

    var body: some View {
        let week = Self.plan(program, workouts: workouts, swaps: swaps, now: now)
        HStack(alignment: .bottom, spacing: CenitSpacing.inline) {
            ForEach(RoutineDays.week, id: \.self) { day in
                let key = week[day]
                let routine = routines.first { $0.key == key }
                VStack(spacing: CenitSpacing.inline) {
                    Text(WeekPlan.initial(day)).cenitFont(.chartLabel).lineLimit(1).minimumScaleFactor(CenitShrink.number)
                    Capsule().fill(routine?.trainingType.color ?? CenitColor.Chart.track.color)
                        .frame(height: key == nil ? CenitSpacing.inline : CenitSpacing.group)
                        .frame(height: CenitSpacing.group, alignment: .bottom)
                }
            }
        }
    }
}

struct TuWeekControls: View {
    let tu: SettingsAccount
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduced

    @Environment(AppModel.self) private var app
    private var selected: Set<Int> { tu.selectedDays(app.now) }

    private func toggle(_ day: Int) {
        var choice = selected
        if choice.isEmpty {
            choice = FirstRun.proposedWeekdays(count: OnboardingModel.dayOptions.first ?? 2, from: app.now)
            if !choice.contains(day), let first = choice.sorted().first {
                choice.remove(first)
                choice.insert(day)
            }
        } else if choice.contains(day) {
            choice.remove(day)
        } else { choice.insert(day) }
        guard OnboardingModel.dayOptions.contains(choice.count) else { return }
        let state = OnboardingState.current(in: context)
        withAnimation(reduced ? nil : CenitMotion.settle) {
            state.daysPerWeek = choice.count
            state.plannedWeekdays = choice
        }
        context.saveOrReport()
    }

    private func adjust(_ delta: Int) {
        let value = TuData.weeklyTarget(tu.goals) + delta
        guard TuData.range(.workouts).range.contains(value) else { return }
        let goals = WeeklyGoals.current(in: context)
        goals.workouts = value
        goals.setByYouAt = .now
        context.saveOrReport()
    }

    private func step(_ delta: Int) -> some View {
        Button { adjust(delta) } label: {
            Image(systemName: delta < 0 ? "minus" : "plus").cenitIcon(.inButton)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(width: CenitButtonHeight.compact, height: CenitButtonHeight.compact)
                .background(CenitFill(), in: Circle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityLabel(delta < 0 ? Text("Reducir meta") : Text("Aumentar meta"))
        .disabled(!TuData.range(.workouts).range.contains(TuData.weeklyTarget(tu.goals) + delta))
    }

    private var headingHeight: CGFloat {
        [CenitTextStyle.supporting.lineHeight, CenitSpacing.inline, CenitTextStyle.meta.lineHeight].reduce(0, +)
    }

    static func canToggle(_ day: Int, selected: Set<Int>) -> Bool {
        selected.isEmpty || OnboardingModel.dayOptions.contains(selected.count + (selected.contains(day) ? -1 : 1))
    }

    private var days: some View {
        ForEach(RoutineDays.week, id: \.self) { day in
            let available = Self.canToggle(day, selected: selected)
            Button { toggle(day) } label: {
                let trains = selected.contains(day)
                let color = CenitColor.Progress.advance.color
                Text(WeekPlan.initial(day)).cenitFont(.supporting, weight: .semibold)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(trains ? CenitColor.Progress.onAdvance.color : CenitColor.secondaryLabel)
                    .frame(width: CenitButtonHeight.roundInRow, height: CenitButtonHeight.roundInRow)
                    .background(trains ? color : Color.clear, in: Circle())
                    .overlay(Circle().strokeBorder(trains ? color : CenitColor.secondaryLabel, lineWidth: CenitStroke.hairline))
                    .frame(minWidth: CenitButtonHeight.minTapTarget, maxWidth: .infinity, alignment: .leading)
                    .cenitTouchTarget(height: CenitButtonHeight.roundInRow)
            }
            .buttonStyle(.plain)
            .disabled(!available)
            .opacity(available ? 1 : CenitAlpha.muted)
            .accessibilityLabel(Text(RoutineDays.dayName(day)))
            .accessibilityAddTraits(selected.contains(day) ? .isSelected : [])
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: MosaicMetrics.wideGap) {
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                Button { tu.present(.days) } label: {
                    MosaicHeading(title: Text("Días por semana"), value: Text(TuData.daysValue(tu.days)))
                        .cenitTouchTarget(height: headingHeight)
                }
                .buttonStyle(.cenitPress)
                .accessibilityLabel(Text("Días por semana"))
                .accessibilityValue(Text(TuData.spokenDays(tu.days)))
                if tu.suggestsDays {
                    Text("Días sugeridos").cenitText(.meta)
                        #if DEBUG
                        .measureMosaic(.wideValue)
                        #endif
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) { days }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: CenitButtonHeight.minTapTarget), spacing: 0)],
                          spacing: CenitSpacing.group) { days }
            }
            .wideDrawing()
        }
        .mosaicCard()

        VStack(alignment: .leading, spacing: MosaicMetrics.wideGap) {
            Button { tu.push(.goals) } label: {
                MosaicHeading(title: Text("Metas de la semana"), value: Text(TuData.goalsValue(tu.goals)))
                    .cenitTouchTarget(height: headingHeight)
            }
            .buttonStyle(.cenitPress)
            HStack(spacing: CenitSpacing.group) {
                step(-1)
                Text(TuData.weeklyTarget(tu.goals), format: .number)
                    .cenitFont(.displayTitle, weight: .bold, numeric: true)
                    .accessibilityLabel(Text(TuData.goalsValue(tu.goals)))
                step(1)
            }
            .wideDrawing()
        }
        .mosaicCard()
    }
}

enum MosaicPanel: Hashable { case rest, alerts, reminder }

enum MosaicMetrics {
    static let gap = CenitSpacing.cardGap
    static let inset = CenitSpacing.group
    static let art = CenitButtonHeight.minTapTarget
    static let primaryTitle = CenitTextStyle.rowTitle
    static let symbol = CenitButtonHeight.roundInRow
    static let wideGap = CenitSpacing.group
    static let arrow = CenitSpacing.screenMargin
}

extension Image {
    func secondaryMosaicSymbol() -> some View {
        mosaicSymbol().foregroundStyle(CenitColor.secondaryLabel)
    }

    func mosaicSymbol() -> some View {
        resizable().scaledToFit().frame(height: MosaicMetrics.symbol, alignment: .bottomLeading)
    }
}

extension View {
    func wideDrawing() -> some View {
        self
        #if DEBUG
            .measureMosaic(.wideArt)
        #endif
    }

    func mosaicCard(small: Bool = false, padded: Bool = true) -> some View {
        padding(padded ? MosaicMetrics.inset : 0)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cenitRaisedCard()
            #if DEBUG
            .measureMosaic(small ? .small : .wide)
            #endif
            .contentShape(Rectangle())
    }

    func mosaicArt(control: Bool = false) -> some View {
        frame(maxWidth: .infinity, minHeight: control ? MosaicMetrics.art : MosaicMetrics.symbol, alignment: .bottomLeading)
            #if DEBUG
            .measureMosaic(.art)
            #endif
            .accessibilityHidden(!control)
    }
}

struct MosaicTitle: View {
    let title: Text
    var arrow: String? = "chevron.right"
    var style: CenitTextStyle = .supporting

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
            title.cenitFont(style, weight: .semibold)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let arrow {
                // Una línea con la misma fuente sitúa el centro aun si el título se parte.
                Text(verbatim: "M").cenitFont(style, weight: .semibold).fixedSize().hidden()
                    .frame(width: MosaicMetrics.arrow)
                    .overlay(alignment: .trailing) {
                        Image(systemName: arrow).cenitIcon(.chevron)
                            .dynamicTypeSize(...DynamicTypeSize.large)
                            .foregroundStyle(CenitColor.secondaryLabel)
                    }
                    .accessibilityHidden(true)
            }
        }
        .multilineTextAlignment(.leading)
    }
}

struct MosaicHeading: View {
    let title: Text
    let value: Text
    var arrow: String? = "chevron.right"
    var style: CenitTextStyle = .supporting
    var small = false

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            MosaicTitle(title: title, arrow: arrow, style: style)
                #if DEBUG
                .measureMosaic(small ? .title : nil)
                #endif
            value.cenitText(.meta).multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                #if DEBUG
                .measureMosaic(small ? .value : .wideValue)
                #endif
        }
        // EqualRow propone la altura de la vecina. Solo crece el espacio bajo el valor.
        .frame(maxWidth: .infinity, minHeight: small ? CenitButtonHeight.minTapTarget : nil,
               maxHeight: small ? .infinity : nil, alignment: .topLeading)
        .contentShape(Rectangle())
    }
}

#if DEBUG
/// Marcos reales para las pruebas de distribución, incluidos los que quedan fuera de la pantalla.
struct MosaicFrame: Equatable, Sendable {
    enum Kind: Sendable { case small, wide, art, title, value, wideArt, wideValue }
    let kind: Kind
    let rect: CGRect
}

struct MosaicFrames: PreferenceKey {
    static let defaultValue: [MosaicFrame] = []
    static func reduce(value: inout [MosaicFrame], nextValue: () -> [MosaicFrame]) {
        value += nextValue()
    }
}

extension View {
    func measureMosaic(_ kind: MosaicFrame.Kind?) -> some View {
        background {
            if let kind {
                GeometryReader { proxy in
                    Color.clear.preference(key: MosaicFrames.self, value: [.init(kind: kind, rect: proxy.frame(in: .global))])
                }
            }
        }
    }
}
#endif
