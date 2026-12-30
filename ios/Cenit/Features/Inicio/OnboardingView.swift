import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitImport

/// El onboarding: la bienvenida, ¿qué buscas? y hoy entrenas; de ahí, la primera sesión de verdad. Tu historial queda a
/// un lado, desde «¿Ya entrenabas?» y «Tráela».
///
/// Entre pantallas no se mueven la barra de arriba ni el botón: el botón solo cambia su texto y lo de en medio cruza con
/// un solo movimiento.
struct OnboardingView: View {
    @State private var model: OnboardingModel
    var onFinish: (OnboardingModel.Exit) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// "Strong o Hevy" o "Con tu IA": Importar plan v3 desde tu historial.
    @State private var importing: ImportModel.Step?
    /// "Tengo un respaldo de Cénit": restaurar todo y entrar directo.
    @State private var restoring = false
    @Environment(AppModel.self) private var app
    private struct Adjustment: Identifiable {
        let id = UUID()
        let plan: FirstDayPlan
    }

    @State private var adjusting: Adjustment?
    @State private var pendingPlan: (original: FirstDayPlan, prepared: Planner.Plan)?
    @State private var planFailed = false

    private func firstPlan() -> FirstDayPlan? {
        do {
            let routines = try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))
            let state = try context.fetch(FetchDescriptor<OnboardingState>()).first
            planFailed = false
            return FirstDayPlan(routines: routines, focus: model.goal, onboarding: state, now: app.now, context: context)
        } catch {
            SaveProblems.current.report(error, target: nil, origin: #function)
            planFailed = true
            return nil
        }
    }

    private func confirm(_ plan: FirstDayPlan?, start: Bool, prepared: Planner.Plan? = nil) {
        guard let routine = plan?.confirmedRoutine(in: context) else { planFailed = true; return }
        if start {
            app.start(routine, context: context, preparedPlan: prepared)
            guard app.session != nil else { planFailed = true; return }
        }
        finish(start ? .start : .firstDay)
    }

    init(model: OnboardingModel, onFinish: @escaping (OnboardingModel.Exit) -> Void) {
        _model = State(initialValue: model)
        self.onFinish = onFinish
    }

    /// Ancho de lectura en tamaño regular.
    static let regularWidth: CGFloat = CenitWidth.form

    var body: some View {
        ZStack {
            if model.step == .welcome {
                WelcomeView(onStart: { model.next() }, onImport: { model.openHistory() })
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -OnboardingTravel.screen)))
            } else {
                steps
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: OnboardingTravel.screen)))
            }
        }
        .animation(CenitMotion.animation(CenitMotion.travel, reduceMotion: reduceMotion), value: model.step == .welcome)
    }

    /// ¿Qué buscas?, hoy entrenas y tu historial.
    private var steps: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                    topBar
                    ZStack(alignment: .topLeading) {
                        switch model.step {
                        case .welcome: EmptyView()
                        case .goal: goal.transition(stepTransition)
                        case .weight: OnboardingWeightStep(model: model).transition(stepTransition)
                        case .plan: OnboardingPlanStep(model: model).transition(stepTransition)
                        case .history: history.transition(stepTransition)
                        }
                    }
                    if model.step != .weight {
                        VStack(spacing: 0) {
                            Spacer(minLength: 0)
                            buttons
                        }
                    }
                }
                .padding(.horizontal, CenitSpacing.screenMargin)
                .padding(.horizontal, CenitSpacing.inline)
                .padding(.top, CenitSpacing.group)
                .padding(.bottom, CenitSpacing.item)
                .frame(maxWidth: sizeClass == .regular ? Self.regularWidth : .infinity)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .top)
                .animation(CenitMotion.animation(CenitMotion.travel, reduceMotion: reduceMotion), value: model.step)
            }
            .id(model.step)
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .cenitBalancedEdges()
        .cenitScreenBackground(ground: true)
        .foregroundStyle(CenitColor.label)
        .sheet(item: $adjusting, onDismiss: {
            guard let pending = pendingPlan else { return }
            pendingPlan = nil
            confirm(pending.original, start: true, prepared: pending.prepared)
        }) { request in
            let plan = request.plan
            HoyAdjustmentSheet(routine: plan.routine, starter: plan.starter, now: app.now) { preview in
                pendingPlan = (plan, preview)
                adjusting = nil
            }
        }
        .fullScreenCover(item: $importing) { step in
            ImportFlowView(model: ImportModel(step: step, library: { [context] in LibraryExercise.all(in: context) }),
                           programSink: EnrollingProgramSink(now: .now),
                           onSaved: { _ in finish(.firstDay) })
        }
    }

    /// Lo que se va sube y lo nuevo llega desde abajo.
    private var stepTransition: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(y: OnboardingTravel.screen)),
                                              removal: .opacity.combined(with: .offset(y: -OnboardingTravel.screen)))
    }

    private func finish(_ exit: OnboardingModel.Exit) {
        model.complete()
        onFinish(exit)
    }

    // MARK: Arriba

    /// Atrás a la izquierda y, en los dos pasos, las dos rayas de avance en ámbar a la derecha.
    private var topBar: some View {
        HStack {
            RoundIconButton(Text("Atrás"), systemImage: "chevron.left") { model.back() }
            Spacer()
            if let index = model.barIndex {
                OnboardingProgress(count: OnboardingModel.barSteps.count, filled: index + 1)
                    .accessibilityLabel(Text("Paso \(index + 1) de \(OnboardingModel.barSteps.count)"))
            }
        }
        .frame(minHeight: CenitButtonHeight.round)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    // MARK: ¿Qué buscas?

    private var goal: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            OnboardingTitle(step: Text("Paso 1 de 3 · Tu meta"), title: Text("¿Qué buscas?"), subtitle: Text("Con esto armamos tu rutina. Lo cambias cuando quieras."))
            VStack(spacing: CenitSpacing.item) {
                ForEach(TrainingFocus.allCases) { option in
                    OptionCard(title: Text(option.localizedName), detail: Text(option.detail), bars: option.glyph,
                               isSelected: model.goal == option) {
                        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { model.goal = option }
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("¿Qué buscas?"))
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                Text("¿Cuántos días por semana?").cenitFont(.rowTitle).accessibilityAddTraits(.isHeader)
                SegmentedCapsule(selection: Binding(get: { model.daysPerWeek }, set: { count in
                    withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { model.daysPerWeek = count }
                }), options: model.frequencyOptions.map { .init($0, title: Text($0.formatted())) })
                    .fixedSize(horizontal: false, vertical: true)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Text("Días por semana"))
                DayPicker(selection: model.weekdays) { day in
                    withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { model.toggle(day) }
                }
                if model.editedDays {
                    Text("Cambiar la frecuencia propone otros días. Puedes recuperar los que elegiste.").cenitText(.meta)
                } else {
                    Text("Días propuestos").cenitFont(.rowTitle)
                }
                Text(OnboardingModel.daysLine(model.weekdays))
                    .cenitFont(.meta)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .contentTransition(.opacity)
                    .fixedSize(horizontal: false, vertical: true)
                if model.previousDays != nil {
                    CapsuleButton("Recuperar mis días", role: .secondary, size: .filter) { model.restoreDays() }
                }
            }
            .padding(.horizontal, CenitSpacing.inline)
        }
    }

    // MARK: Tu historial

    private var history: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            OnboardingTitle(title: Text("¿Ya entrenabas con otra app?"),
                            subtitle: Text("Trae tu historial y Curlift sabrá tus pesos desde el primer día."))
            VStack(spacing: CenitSpacing.item) {
                LinkCard(systemImage: "iphone.and.arrow.forward", title: Text("Strong o Hevy"),
                         subtitle: Text("Tu historial y tus rutinas, en un CSV"), verticalPadding: CenitSpacing.cardPadding) { importing = .file }
                LinkCard(systemImage: "bubble.left.and.text.bubble.right", title: Text("Con tu IA"),
                         subtitle: Text("Pídele un plan a ChatGPT, Claude o Gemini"), verticalPadding: CenitSpacing.cardPadding) { importing = .ai }
                LinkCard(systemImage: "chart.bar.xaxis", title: Text("Explorar programas"),
                         subtitle: Text("Planes listos para empezar hoy"), verticalPadding: CenitSpacing.cardPadding) { finish(.explore) }
            }
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                Text("Restaurar una copia completa").cenitFont(.rowTitle)
                LinkCard(systemImage: "arrow.counterclockwise", title: Text("Tengo un respaldo de Curlift"),
                         subtitle: Text("Recupera todo lo que tenías"), verticalPadding: CenitSpacing.cardPadding) { restoring = true }
            }
            .sheet(isPresented: $restoring) {
                // Lo restaurado ya trae su bienvenida terminada: no se vuelve a guardar la de aquí.
                RestoreBackupSheet { onFinish(.firstDay) }
            }
        }
    }

    // MARK: Abajo

    @ViewBuilder
    private var buttons: some View {
        VStack(spacing: CenitSpacing.item) {
            switch model.step {
            case .welcome:
                EmptyView()
            case .goal:
                CapsuleButton("Guardar mi objetivo", fullWidth: true) { model.saveGoal() }
            case .weight:
                EmptyView()
            case .plan:
                if planFailed {
                    Text("No se pudo preparar tu rutina. Revisa el plan y vuelve a intentarlo.").cenitText(.supporting)
                }
                Text("No es consejo médico. Ante dolor, lesión o una condición de salud, consulta a un médico.")
                    .cenitText(.meta)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                CapsuleButton("Empezar ahora", fullWidth: true) { confirm(firstPlan(), start: true) }
                CapsuleButton("Adaptar solo hoy", role: .secondary, fullWidth: true) {
                    guard let plan = firstPlan() else { return }
                    adjusting = Adjustment(plan: plan)
                }
                Text("Si lo dejas para después, tu rutina queda en Entrenar con los días elegidos.").cenitText(.meta)
                Button { confirm(firstPlan(), start: false) } label: {
                    Text("Hoy no, lo dejo listo").cenitFont(.supporting, weight: .semibold)
                        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.compact)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                HStack(spacing: CenitSpacing.inline) {
                    Text("¿Ya tienes rutina?").foregroundStyle(CenitColor.secondaryLabel)
                    Button("Tráela") { model.openHistory() }.buttonStyle(.plain).cenitTouchTarget(text: .meta)
                    Text(verbatim: "·").foregroundStyle(CenitColor.secondaryLabel).accessibilityHidden(true)
                    Button("Elige un programa") { finish(.explore) }.buttonStyle(.plain).cenitTouchTarget(text: .meta)
                }
                .cenitFont(.meta, weight: .semibold)
                .frame(maxWidth: .infinity)
            case .history:
                CapsuleButton("Empezar de cero", fullWidth: true) { model.leaveHistory() }
            }
        }
        .animation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion), value: model.step)
    }
}

/// Lo que viaja lo que entra o sale: son distancias de movimiento, no de espacio.
enum OnboardingTravel {
    /// Una pantalla que cruza.
    static let screen: CGFloat = 24 // diseño: libre — distancia de movimiento, no de espacio
    /// Lo que nace (la placa) y lo que cambia dentro de ella.
    static let rise: CGFloat = 16 // diseño: libre — distancia de movimiento, no de espacio
    static let step: CGFloat = 12 // diseño: libre — distancia de movimiento, no de espacio
    static let nudge: CGFloat = 8 // diseño: libre — distancia de movimiento, no de espacio
}

/// Título y subtítulo de un paso.
struct OnboardingTitle: View {
    /// «Paso 2 de 3 · Tu peso»: dónde vas, arriba del título (9 dic).
    var step: Text? = nil
    let title: Text
    let subtitle: Text

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            if let step { step.cenitText(.meta) }
            title.cenitFont(.screenTitle).accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
            subtitle.cenitFont(.bodyText).foregroundStyle(CenitColor.secondaryLabel)
                .lineSpacing(CenitSpacing.line)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CenitSpacing.inline)
    }
}

/// Las rayas de avance de arriba: dos tramos ámbar que se llenan con un resorte (en lugar de «Paso 1 de 2»).
struct OnboardingProgress: View {
    let count: Int
    let filled: Int

    /// El ancho y el alto de cada raya (26 × 4).
    static let segment: CGFloat = 26
    static let height: CGFloat = StepBar.height

    var body: some View {
        HStack(spacing: CenitSpacing.inline) {
            ForEach(0..<count, id: \.self) { index in
                Capsule().fill(CenitColor.Chart.track.color)
                    .overlay(alignment: .leading) {
                        Capsule().fill(CenitColor.Progress.advance.color)
                            .scaleEffect(x: index < filled ? 1 : 0, anchor: .leading)
                    }
                    .frame(width: Self.segment, height: Self.height)
            }
        }
        .accessibilityElement(children: .ignore)
    }
}

/// Los siete días para escoger cuáles entrenas: el día elegido es una cápsula llena (lila, como el full body con el que
/// empiezas); el de descanso, un punto. Al menos uno queda prendido.
struct DayPicker: View {
    let selection: Set<Int>
    var onToggle: (Int) -> Void

    /// La cápsula del día (10 × 20) y el punto de descanso (4).
    static let capsule = CGSize(width: 10, height: 20)
    static let restDot: CGFloat = 4

    var body: some View {
        HStack(spacing: 0) {
            ForEach(1...7, id: \.self) { day in
                let on = selection.contains(day)
                Button { onToggle(day) } label: {
                    VStack(spacing: CenitSpacing.item) {
                        Text(verbatim: RecorridoWeek.initial(day))
                            .cenitFont(.chartLabel, weight: .semibold)
                            .foregroundStyle(on ? CenitColor.label : CenitColor.secondaryLabel)
                        ZStack {
                            Capsule().fill(TypeColor(.full))
                                .frame(width: Self.capsule.width, height: Self.capsule.height)
                                .scaleEffect(y: on ? 1 : WelcomeSample.dotRise, anchor: .bottom)
                                .opacity(on ? 1 : 0)
                            Circle().fill(CenitColor.tertiaryLabel)
                                .frame(width: Self.restDot, height: Self.restDot)
                                .opacity(on ? 0 : 1)
                        }
                        .frame(height: Self.capsule.height)
                    }
                    .padding(.vertical, CenitSpacing.item)
                    .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.compact)
                    .background {
                        RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous)
                            .fill(on ? AnyShapeStyle(TypeColor(.full, tint: .band)) : AnyShapeStyle(Color.clear))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(on && selection.count == 1)
                .sensoryFeedback(.selection, trigger: on)
                .accessibilityLabel(Text(RoutineDays.dayName(day)))
                .accessibilityValue(on ? Text("Entrenas") : Text("Descanso"))
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Qué días entrenas"))
    }
}

/// Hoy entrenas: tu primer entrenamiento armado con lo que elegiste. La placa entra y sus números ruedan; los ejercicios
/// llegan uno tras otro; debajo, tu semana con hoy marcado.
struct OnboardingPlanStep: View {
    let model: OnboardingModel

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var onboarding: [OnboardingState]
    @Query(sort: \Routine.createdAt) private var routines: [Routine]
    /// Lo que ya llegó: los números en cero y los ejercicios escondidos hasta que la placa aparece.
    @State private var shown = false

    var body: some View {
        let plan = FirstDayPlan(routines: routines, focus: model.goal, onboarding: onboarding.first, now: app.now, context: context)
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            OnboardingTitle(step: Text("Paso 3 de 3 · Tu plan"), title: model.trainsToday ? Text("Hoy entrenas") : Text("Tu primer entrenamiento"),
                            subtitle: Text("Desde la segunda vez, Curlift ya sabe cuánto subir."))
            plate(plan)
            FirstWeekStrip(days: FirstDayPlan.week(weekdays: plan.weekdays, now: app.now), now: app.now, routineName: plan.name)
                .trainingType(plan.type)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .opacity(shown ? 1 : 0)
        }
        .task {
            guard !shown else { return }
            if !reduceMotion { try? await Task.sleep(for: .milliseconds(150)) }
            withAnimation(CenitMotion.animation(CenitMotion.travel, reduceMotion: reduceMotion)) { shown = true }
        }
    }

    private func plate(_ plan: FirstDayPlan) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.cardGap) {
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                HStack(spacing: CenitSpacing.item) {
                    TypeDot(plan.type, filled: false, diameter: WelcomeSample.dot)
                    Text("Tu primer entrenamiento")
                }
                .cenitFont(.meta)
                .foregroundStyle(CenitColor.secondaryLabel)
                Text(plan.name).cenitFont(.displayTitle).accessibilityAddTraits(.isHeader)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.group) { stats(plan) }
                    VStack(alignment: .leading, spacing: CenitSpacing.inline) { stats(plan) }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(plan.meta))
            }
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                ForEach(plan.items) { item in
                    HStack(spacing: CenitSpacing.item) {
                        Text(item.name).cenitFont(.supporting)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: CenitSpacing.inline) {
                            ForEach(0..<item.sets, id: \.self) { _ in
                                TypeDot(plan.type, filled: false, diameter: WelcomeSample.dot)
                            }
                        }
                        .accessibilityHidden(true)
                    }
                    .opacity(shown ? 1 : 0)
                    .offset(x: shown ? 0 : -OnboardingTravel.step)
                    .animation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)
                        .delay(reduceMotion ? 0 : 0.15 + Double(item.id) * 0.055), value: shown)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text("\(item.name), \(item.sets) series"))
                }
            }
        }
        .padding(CenitSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cenitSurface(.plate)
        .trainingType(plan.type)
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : OnboardingTravel.rise)
    }

    @ViewBuilder
    private func stats(_ plan: FirstDayPlan) -> some View {
        stat(plan.minutes, Text("min"))
        stat(plan.items.count, Text("ejercicios"))
        stat(plan.setCount, Text("series"))
    }

    /// «45 min»: el número rueda desde cero cuando llega la placa.
    private func stat(_ value: Int, _ label: Text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.line) {
            Text(verbatim: (shown ? value : 0).formatted())
                .cenitFont(.rowTitle, weight: .bold, numeric: true)
                .contentTransition(.numericText(value: Double(shown ? value : 0)))
            label.cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
        }
    }
}

extension ImportModel.Step: Identifiable {
    var id: Self { self }
}
