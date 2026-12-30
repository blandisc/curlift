import SwiftUI
import SwiftData
import HealthKit
import HealthKitUI
import CenitCore
import CenitDesign

/// "Registrar una sesión": una que hiciste y no anotaste. Se elige qué fue (una rutina o vacía), cuándo empezó y cuánto
/// duró; al registrarla abre la Sesión pasada con Editar, para corregir pesos, agregar series o ejercicios. Con rutina llega
/// con sus series hechas con lo de la última vez antes de esa fecha (`PastSession.logForgotten`).
///
/// Al registrarla va a Apple Salud como entrenamiento de fuerza (`PastSession.sendToHealth`). Si Cénit todavía no tiene
/// permiso de guardar entrenamientos, se pide aquí al tocar Registrar. Si en Salud hay un entrenamiento de fuerza reciente
/// de otra app sin sesión en Cénit, se ofrece precargar su fecha, hora y duración (y al guardar se liga a ese, sin
/// duplicar).
struct LogForgottenSheet: View {
    let now: Date
    /// Ya registrada: su identificador (para abrirla).
    var onLogged: (PersistentIdentifier) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var routines: [Routine]
    @Query(filter: #Predicate<Workout> { $0.endedAt != nil }) private var workouts: [Workout]

    /// La rutina elegida (su clave); nil: vacía.
    @State private var routineKey: String?
    @State private var reviewed: PastSession.CopiedPlan?
    @State private var confirmingDiscard = false
    @State private var initialStart: Date
    private var hasDraft: Bool {
        reviewed != nil || routineKey != nil || start != initialStart || minutes != Self.defaultMinutes
    }
    @State private var customDuration = false
    @State private var start: Date
    @State private var minutes = Self.defaultMinutes
    /// Un entrenamiento de fuerza de otra app, sin sesión en Cénit.
    @State private var suggestion: HealthWorkoutInfo?
    @State private var appliedSuggestion: HealthWorkoutInfo?
    @State private var missingSuggestion = false
    private var usedSuggestion: Bool {
        guard let suggestion = appliedSuggestion, Self.minutesRange.contains(Int(suggestion.duration / 60)) else { return false }
        return start == min(suggestion.start, now) && minutes == Self.suggestedMinutes(suggestion)
    }
    /// Qué pasa en Salud al registrar.
    @State private var permission: BodyWeightHealth.Permission = .saves
    @State private var healthRequest = false
    @State private var registering = false
    @State private var saveFailed = false
    @Environment(\.openURL) private var openURL
    private static let store = HKHealthStore()

    /// Lo que dura si la rutina no lo dice.
    static let defaultMinutes = 60
    static let minutesRange = 5...240
    static let minutesStep = 5
    /// El punto del tipo junto al nombre (el del Historial).
    private static let typeDot: CGFloat = HistorialView.typeDot

    init(now: Date, day: Date? = nil, onLogged: @escaping (PersistentIdentifier) -> Void) {
        self.now = now
        self.onLogged = onLogged
        let initialStart = Self.defaultStart(now: now, day: day)
        _initialStart = State(initialValue: initialStart)
        _start = State(initialValue: initialStart)
    }

    /// Ayer a la misma hora, en punto: lo más común es acordarse al día siguiente.
    static func defaultStart(now: Date, day: Date? = nil, calendar: Calendar = WeekPlan.calendar) -> Date {
        if let day, day < now,
           let chosen = calendar.date(bySettingHour: calendar.component(.hour, from: now), minute: 0, second: 0, of: day) {
            return chosen
        }
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        return calendar.dateInterval(of: .hour, for: yesterday)?.start ?? yesterday
    }

    private var ordered: [Routine] { Routine.ordered(routines) }
    private var chosen: Routine? { routineKey.flatMap { key in routines.first { $0.key == key } } }
    private var end: Date { start.addingTimeInterval(TimeInterval(minutes * 60)) }

    static func canRegister(start: Date, minutes: Int, now: Date) -> Bool {
        minutesRange.contains(minutes) && start.addingTimeInterval(TimeInterval(minutes * 60)) <= now
    }

    private var validTime: Bool { Self.canRegister(start: start, minutes: minutes, now: now) }

    var body: some View {
        CenitSheetScreen(Text("Registrar una sesión"), subtitle: Text("Una que hiciste y no anotaste"), fit: .large, pinned: true) {
            HoySheetClose {
                if hasDraft { confirmingDiscard = true } else { dismiss() }
            }
            .disabled(registering)
        } content: {
            if let reviewed {
                review(reviewed)
            } else {
                if let suggestion {
                    ActionRow(systemImage: usedSuggestion ? "checkmark.circle" : "heart.text.square",
                              title: Text(Self.suggestionTitle(suggestion, now: now)),
                              subtitle: Text(usedSuggestion ? Self.usedLine(suggestion) : Self.useLine(suggestion))) {
                        use(suggestion)
                    }
                }
                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                    Text("Cuándo").cenitFont(.rowTitle).accessibilityAddTraits(.isHeader)
                    SeparatedRows {
                        HistoryField(label: Text("Empezó")) {
                            DatePicker(selection: $start, in: Date.distantPast...now, displayedComponents: [.date, .hourAndMinute]) {
                                Text("Empezó")
                            }
                            .labelsHidden()
                        }
                        .cenitListRow()
                        HistoryField(label: Text("Duró")) {
                            CenitStepper(Text("Duró"), value: Binding(get: { minutes }, set: { minutes = $0; customDuration = true }), in: Self.minutesRange, step: Self.minutesStep) {
                                String(localized: "\($0) min", comment: "Registrar una sesión: lo que duró")
                            }
                        }
                        .cenitListRow()
                    }
                    if !validTime {
                        Text("La sesión terminaría en el futuro. Ajusta el inicio o la duración.")
                            .cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
                    } else if let other = overlapping {
                        Text("Se encima con \(other.routineName) (\(other.startedAt.formatted(date: .omitted, time: .shortened)))")
                            .cenitFont(.meta, weight: .semibold)
                            .foregroundStyle(CenitColor.Progress.due.color)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                    Text("Qué hiciste").cenitFont(.rowTitle).accessibilityAddTraits(.isHeader)
                    SeparatedRows {
                        ForEach(ordered, id: \.key) { routine in
                            choice(Text(routine.localizedName), detail: Text("Con lo de la última vez"),
                                   type: routine.trainingType, selected: routineKey == routine.key) { pick(routine) }
                        }
                        choice(Text("Vacía"), detail: Text("Agregas tú los ejercicios"), type: nil, selected: routineKey == nil) {
                            routineKey = nil
                        }
                    }
                }
            }
            if missingSuggestion {
                Text("Ya no encontramos ese entrenamiento en Salud. Revisa los datos antes de registrar.")
                    .cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
            }
            Text(Self.healthLine(permission, matchesSuggestion: usedSuggestion))
                .cenitText(.supporting)
                .fixedSize(horizontal: false, vertical: true)
            if permission == .denied {
                CapsuleButton("Dar permiso en Salud", role: .secondary, size: .compact) { openURL(HealthStatus.healthAppURL) }
            }
        } footer: {
            if reviewed == nil {
                CapsuleButton("Revisar sesión", role: .primary, fullWidth: true) {
                    reviewed = PastSession.preview(routine: chosen, start: start, context: context)
                }
                .disabled(!validTime)
            } else {
                CapsuleButton("Registrar", role: .primary, fullWidth: true, action: tapRegister)
                    .disabled(registering || !validTime || routineMissing)
            }
        }
        .id(reviewed != nil)
        .interactiveDismissDisabled(hasDraft || registering)
        .cenitConfirm(isPresented: $confirmingDiscard, title: Text("¿Descartar los cambios?"),
                      confirm: Text("Descartar"), cancel: Text("Seguir editando")) { dismiss() }
        .onAppear { permission = HealthServices.workoutPermission }
        .task { await findSuggestion() }
        .healthDataAccessRequest(store: Self.store, shareTypes: HealthKitAuthorizer.workoutShareTypes,
                                 readTypes: HealthKitAuthorizer.readTypes, trigger: healthRequest) { _ in
            Task { @MainActor in
                permission = HealthServices.workoutPermission
                register()
            }
        }
    }

    // MARK: Salud

    /// "Encontramos un entrenamiento de fuerza de 52 min ayer a las 7:10".
    static func suggestionTitle(_ workout: HealthWorkoutInfo, now: Date, calendar: Calendar = WeekPlan.calendar) -> String {
        let minutes = Int(workout.duration / 60)
        let time = workout.start.formatted(date: .omitted, time: .shortened)
        let day: String
        if calendar.isDate(workout.start, inSameDayAs: now) {
            day = String(localized: "hoy", comment: "Registrar una sesión: el día del entrenamiento de Salud")
        } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(workout.start, inSameDayAs: yesterday) {
            day = String(localized: "ayer", comment: "Registrar una sesión: el día del entrenamiento de Salud")
        } else {
            let date = workout.start.formatted(.dateTime.weekday(.wide).day().month(.wide)).replacingOccurrences(of: ",", with: "")
            day = String(localized: "el \(date)", comment: "Registrar una sesión: el martes 13 de octubre")
        }
        return String(localized: "Encontramos un entrenamiento de fuerza de \(minutes) min \(day) a las \(time)",
                      comment: "Registrar una sesión: un entrenamiento de otra app en Salud")
    }

    /// "De Entrenamiento · Usar estos datos".
    static func useLine(_ workout: HealthWorkoutInfo) -> String {
        workout.sourceName.isEmpty ? String(localized: "En Apple Salud · Usar estos datos")
            : String(localized: "De \(workout.sourceName) · Usar estos datos", comment: "Registrar una sesión: de qué app viene")
    }

    static func usedLine(_ workout: HealthWorkoutInfo) -> String {
        String(localized: "Con su fecha, hora y duración", comment: "Registrar una sesión: ya se usaron los datos de Salud")
    }

    /// Lo que dice la hoja de Salud al registrar.
    static func healthLine(_ permission: BodyWeightHealth.Permission, matchesSuggestion: Bool) -> String {
        switch permission {
        case .saves where matchesSuggestion:
            String(localized: "Ya está en Apple Salud: Curlift la liga a ese entrenamiento y no guarda otro. Después corriges pesos, series y ejercicios.")
        case .saves:
            String(localized: "También se guarda en Apple Salud como entrenamiento de fuerza. Después corriges pesos, series y ejercicios.")
        case .asks:
            String(localized: "Al registrarla, Curlift te pide permiso para guardarla también en Apple Salud. Después corriges pesos, series y ejercicios.")
        case .denied:
            String(localized: "Se guarda solo en Curlift: Apple Salud no tiene permiso para tus entrenamientos. Después corriges pesos, series y ejercicios.")
        case .unavailable:
            String(localized: "Se guarda solo en Curlift: este equipo no tiene Apple Salud. Después corriges pesos, series y ejercicios.")
        }
    }

    private func use(_ workout: HealthWorkoutInfo) {
        start = min(workout.start, now)
        minutes = Self.suggestedMinutes(workout)
        appliedSuggestion = workout
        customDuration = true
    }

    static func suggestedMinutes(_ workout: HealthWorkoutInfo) -> Int {
        // Mantén los minutos completos de Salud. El paso del control solo aplica a los ajustes manuales.
        let wholeMinutes = Int(workout.duration / 60)
        return min(max(wholeMinutes, Self.minutesRange.lowerBound), Self.minutesRange.upperBound)
    }

    private func findSuggestion() async {
        guard appliedSuggestion == nil, !missingSuggestion else { return }
        #if DEBUG
        // `-cenitSaludSugerencia YES` (capturas): un entrenamiento de fuerza de 52 min ayer a las 7:10, de Entrenamiento.
        if LaunchFlags.bool("cenitSaludSugerencia") {
            let calendar = WeekPlan.calendar
            let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
            let begin = calendar.date(bySettingHour: 7, minute: 10, second: 0, of: yesterday) ?? yesterday
            suggestion = HealthWorkoutInfo(id: UUID(), start: begin, end: begin.addingTimeInterval(52 * 60), isCenit: false,
                                           activeKilocalories: nil, sourceName: String(localized: "Entrenamiento"))
            return
        }
        #endif
        guard HealthServices.mode == .healthKit else { return }
        let found = await HealthServices.health.foreignStrengthWorkouts(from: now.addingTimeInterval(-HealthForeignWorkouts.lookback), to: now)
        let sessions = workouts.compactMap { workout in workout.endedAt.map { DateInterval(start: workout.startedAt, end: max($0, workout.startedAt)) } }
        let linked = Set(workouts.compactMap { $0.healthWorkoutID.flatMap(UUID.init(uuidString:)) })
        suggestion = HealthForeignWorkouts.suggestion(found, sessions: sessions, linked: linked, now: now)
    }

    /// Una fila que se elige: el punto del tipo, el nombre, su línea y la palomita.
    private func choice(_ title: Text, detail: Text, type: TrainingType?, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CenitSpacing.group) {
                if let type {
                    TypeDot(type, filled: true, diameter: Self.typeDot)
                } else {
                    Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
                        .frame(width: Self.typeDot, height: Self.typeDot)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    title.cenitFont(.bodyText).fixedSize(horizontal: false, vertical: true)
                    detail.cenitText(.meta)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if selected {
                    Image(systemName: "checkmark").cenitIcon(.inRow).foregroundStyle(CenitColor.label).accessibilityHidden(true)
                }
            }
            .foregroundStyle(CenitColor.label)
            .cenitListRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private func pick(_ routine: Routine) {
        routineKey = routine.key
        if !customDuration, !usedSuggestion, routine.estimatedMinutes > 0 {
            let rounded = (routine.estimatedMinutes + Self.minutesStep / 2) / Self.minutesStep * Self.minutesStep
            minutes = min(max(rounded, Self.minutesRange.lowerBound), Self.minutesRange.upperBound)
        }
    }

    /// Otra sesión terminada que se cruza con esta (igual se puede registrar).
    private var overlapping: Workout? {
        workouts.first { other in
            guard let otherEnd = other.endedAt else { return false }
            return other.startedAt < end && otherEnd > start
        }
    }

    private var routineMissing: Bool {
        (routineKey != nil && chosen == nil) || reviewed?.contains { exercise, item in
            exercise.isDeleted || exercise.modelContext == nil || exercise.key != item.exerciseID
        } == true
    }

    private func review(_ plan: PastSession.CopiedPlan) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            Button("Volver a editar") { reviewed = nil; saveFailed = false }
                .disabled(registering)
                .cenitTouchTarget(text: .bodyText)
            Text(chosen?.localizedName ?? String(localized: "Sesión libre")).cenitFont(.rowTitle)
            Text("\(start.formatted(date: .abbreviated, time: .shortened)) · \(minutes) min").cenitText(.supporting)
            if let other = overlapping {
                Text("Se encima con \(other.routineName) (\(other.startedAt.formatted(date: .omitted, time: .shortened)))")
                    .cenitText(.supporting)
            }
            if saveFailed {
                Text("No se guardó. Conservamos la revisión para que puedas volver a registrar.")
                    .cenitText(.supporting)
            }
            if routineMissing {
                Text("La rutina ya no está disponible. Vuelve a elegir.").cenitText(.supporting)
            } else if plan.isEmpty {
                Text("Sin series. Agrega los ejercicios después de registrar.").cenitText(.supporting)
            } else {
                Text("Se marcarán como hechas. Copiamos los valores anteriores o, si faltan, los de la rutina.")
                    .cenitText(.supporting)
                ForEach(plan.indices, id: \.self) { index in
                    let (exercise, item) = plan[index]
                    Text(item.name).cenitFont(.bodyText)
                    Text(item.sets.map { Self.reviewText($0, exercise: exercise) }.joined(separator: "  ·  "))
                        .cenitText(.supporting)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    static func reviewText(_ spec: SetSpec, exercise: Exercise) -> String {
        if spec.kind.isTimed { return SessionText.timed(spec.seconds ?? 0, weight: spec.weight) }
        let weights = [spec.weight] + (spec.kind == .drop ? spec.dropWeights : [])
        let text = weights.map {
            SessionText.load(weight: $0, reps: spec.reps ?? 0, pair: PairedDumbbells.shows(in: spec.kind, key: exercise.key) && PairedDumbbells.isPair(exercise),
                             bodyweight: exercise.isBodyweight)
        }.joined(separator: " → ")
        return spec.kind == .unilateral ? SessionText.perSide(text, side: spec.side) : text
    }

    private func tapRegister() {
        guard !registering, reviewed != nil, !routineMissing else { return }
        registering = true
        // El permiso de guardar entrenamientos se pide aquí, en contexto; se registra conteste lo que conteste.
        if permission == .asks, HealthServices.mode == .healthKit {
            healthRequest.toggle()
        } else {
            register()
        }
    }

    private func register() {
        guard usedSuggestion, let selected = appliedSuggestion else { return save(suggestion: nil) }
        Task { @MainActor in
            guard let verified = await PastSession.verifiedSuggestion(selected) else {
                reviewed = nil
                missingSuggestion = true
                suggestion = nil
                appliedSuggestion = nil
                registering = false
                return
            }
            save(suggestion: verified)
        }
    }

    private func save(suggestion: HealthWorkoutInfo?) {
        guard validTime, !routineMissing, let reviewed else { registering = false; return }
        let workout = PastSession.insertForgotten(routine: chosen, start: start, minutes: minutes, now: now, context: context, reviewed: reviewed, suggestion: suggestion)
        guard SaveProblems.current.saveDraft(context, revert: { context.delete(workout) }) else {
            saveFailed = true
            registering = false
            return
        }
        let id = workout.persistentModelID
        let context = context
        Task { @MainActor in await PastSession.sendToHealth(workout, context: context, suggestion: suggestion?.id) }
        dismiss()
        onLogged(id)
    }
}

/// La etiqueta y el selector pasan juntos a dos renglones cuando falta ancho.
struct HistoryField<Control: View>: View {
    let label: Text
    @ViewBuilder var control: Control
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Con letra de accesibilidad siempre uno debajo del otro: en un renglón, «Duró» quedaba pegado a su − y +.
        let stacked = VStack(alignment: .leading, spacing: CenitSpacing.item) {
            label.cenitFont(.bodyText)
            control
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        Group {
            if typeSize.isAccessibilitySize {
                stacked
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 0) {
                        label.cenitFont(.bodyText).fixedSize()
                        Spacer(minLength: CenitSpacing.item)
                        control.fixedSize()
                    }
                    stacked
                }
            }
        }
    }
}
