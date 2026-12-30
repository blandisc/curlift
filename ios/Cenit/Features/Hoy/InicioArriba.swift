import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

// La parte de arriba del Inicio: la entrada (`InicioEntrada.swift`) y una tarjeta por entrenamiento. El movimiento vive en
// `InicioMazo.swift`; aquí está qué tarjetas hay, qué dice cada una y qué hace.

// MARK: - Qué tarjetas hay

/// Un día con su lugar en la semana: el mismo que se toca en la semana abierta.
struct HoySlot: Identifiable, Hashable {
    var id: Date { day.date }
    var day: HoyData.Day
    /// 0: esta semana; 1: la que viene.
    var week: Int
    var index: Int
}

@MainActor
final class HoyDayLabels {
    var names: [HoyData.Day: String] = [:]
    var dates: [Date: String] = [:]
    var short: [Date: String] = [:]
    var marks: [HoySlot: HoyMarks<HoySlot>.Mark] = [:]
    var inks: [HoySlot: HoyEntry.Ink] = [:]
    var records: [HoySlot: HoyEntry.Ink] = [:]
    #if DEBUG
    static var markPasses = 0
    #endif
}

/// Esta semana y la que viene, para saber qué tarjetas van y cómo se dice cada día.
@MainActor
struct HoyDeckWeek {
    let now: HoyData
    let next: HoyData

    var today: HoyData.Day { now.days[now.todayIndex] }
    var todaySlot: HoySlot { HoySlot(day: today, week: 0, index: now.todayIndex) }

    /// Los días con rutina y hoy. Si a esta semana ya no le queda nada después de hoy, de hoy en adelante: enseña lo que viene.
    /// También al traer una de la otra semana a hoy: las demás siguen a la vista y no parece que se perdieron.
    var slots: [HoySlot] {
        let this = Self.all(now, week: 0), ahead = this.contains { $0.day.kind == .planned }
        let window = !ahead ? Array((this.dropFirst(now.todayIndex) + Self.all(next, week: 1)).prefix(7)) : this
        return window.filter { $0.id == today.date || $0.day.kind == .done || $0.day.kind == .planned }
    }

    /// Con el día elegido en la semana, si no tiene tarjeta: entra en su fecha y se va al elegir otro.
    func slots(with chosen: HoySlot) -> [HoySlot] {
        let slots = slots
        guard !slots.contains(where: { $0.id == chosen.id }) else { return slots }
        return (slots + [chosen]).sorted { $0.id < $1.id }
    }

    private static func all(_ data: HoyData, week: Int) -> [HoySlot] {
        data.days.enumerated().map { HoySlot(day: $0.element, week: week, index: $0.offset) }
    }

    func isToday(_ slot: HoySlot) -> Bool { slot.week == 0 && slot.index == now.todayIndex }

    func name(_ day: HoyData.Day) -> String {
        if let stored = now.labels.names[day] { return stored }
        let text = now.routine(day.routineKey)?.localizedName ?? day.workoutName ?? ""
        now.labels.names[day] = text
        return text
    }

    /// «Mañana», «El lunes» o, lejos, «Mar 5 de ene».
    func when(_ day: HoyData.Day) -> String {
        if let stored = now.labels.dates[day.date] { return stored }
        let text = dateText(day)
        now.labels.dates[day.date] = text
        return text
    }

    private func dateText(_ day: HoyData.Day) -> String {
        let calendar = WeekPlan.calendar
        let distance = calendar.dateComponents([.day], from: today.date, to: day.date).day ?? 0
        if distance == 0 { return String(localized: "Hoy") }
        if distance == 1 { return String(localized: "Mañana") }
        guard abs(distance) < 7 else { return HoyView.horizonDate(day.date) }
        return String(localized: "El \(day.date.formatted(.dateTime.weekday(.wide)))", comment: "Inicio: el día de una tarjeta, El lunes")
    }

    /// Dentro de una frase: «mañana», «el lunes».
    func whenInSentence(_ day: HoyData.Day) -> String {
        let text = when(day)
        // En inglés los días de la semana van con mayúscula; hoy y mañana, no.
        return Locale.current.language.languageCode == .spanish || [String(localized: "Hoy"), String(localized: "Mañana")].contains(text) ? text.inSentence : text
    }

    /// «Lun»: lo que dice la que solo se asoma.
    func label(_ slot: HoySlot) -> String {
        if isToday(slot) { return String(localized: "Hoy") }
        if let stored = now.labels.short[slot.id] { return stored }
        let day = slot.day.date.formatted(.dateTime.weekday(.abbreviated)).replacingOccurrences(of: ".", with: "")
        let text = day.prefix(1).uppercased(with: .autoupdatingCurrent) + day.dropFirst()
        now.labels.short[slot.id] = text
        return text
    }

    /// «Hacerla hoy» se ofrece en lo que viene, si hoy no has entrenado y no hay nada abierto.
    func canDoToday(_ slot: HoySlot) -> Bool {
        !isToday(slot) && slot.day.kind == .planned && [0, 1].contains(slot.week) && !today.isDoneToday && now.routine(slot.day.routineKey) != nil
    }
}

// MARK: - Lo que dice una tarjeta

enum HoyCardAction {
    case start(Routine), free, summary(PersistentIdentifier), change(HoySlot), train(HoySlot), doToday(HoySlot), pending(HoySlot)
    case open(String), move(HoySlot), mobility, resume, finish, discard
}

/// Las palabras y los botones de un día. No sabe si está abierta ni dónde queda: eso es del mazo.
struct HoyCard: View {
    let slot: HoySlot
    let week: HoyDeckWeek
    let session: SessionModel?
    let reachable: HoyReachableRecord?
    let records: [HoyDoneRecord]
    let act: (HoyCardAction) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    @Environment(\.hoyCardHeight) private var height

    /// De las palabras a los botones.
    static let beforeActions: CGFloat = 20

    private var day: HoyData.Day { slot.day }
    private var isToday: Bool { week.isToday(slot) }
    private var routine: Routine? { week.now.routine(day.routineKey) }
    private var isPast: Bool { day.date < week.today.date }

    var body: some View {
        VStack(alignment: .leading, spacing: Self.beforeActions) {
            VStack(alignment: .leading, spacing: CenitSpacing.item) { words }.modifier(HoyTurn(id: turn))
            // Con otra rutina «Empezar» se queda quieto; si el día pasa a ser otra cosa, cambian igual que las palabras.
            VStack(spacing: 0) { buttons }.modifier(HoyTurn(id: "\(day.kind)\(session != nil)"))
        }
        .padding(.horizontal, HoyCardFrame<EmptyView>.inset)
        .padding(.top, height < HoyCardFrame<EmptyView>.height ? HoyCardFrame<EmptyView>.inset : CenitSpacing.block)
        // Un botón sin caja ya trae su aire.
        .padding(.bottom, endsQuiet ? CenitSpacing.item : HoyCardFrame<EmptyView>.inset)
        .background { if readsHigh { shade } }
        .foregroundStyle(CenitColor.label)
    }

    /// A medias o ya hecha dice más y sus palabras suben hasta lo más claro de la foto.
    private var readsHigh: Bool { isToday && (session != nil || day.kind == .done) || height < Self.low }
    /// En una tarjeta más baja que esto las palabras quedan sobre lo claro de la foto.
    private static let low: CGFloat = 320

    /// La sombra que sube con las palabras: el velo de la foto empieza más abajo y las dejaba sobre las lomas claras.
    private var shade: some View {
        LinearGradient(stops: [
            .init(color: CenitColor.Hero.scrim.color.opacity(0), location: 0),
            .init(color: CenitColor.Hero.scrim.color.opacity(CenitAlpha.half), location: 0.22),
            .init(color: CenitColor.Hero.scrim.color.opacity(CenitAlpha.half), location: 1),
        ], startPoint: .top, endPoint: .bottom)
        .padding(.top, -CenitSpacing.block) // diseño: libre — empieza a oscurecer antes de la primera palabra
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Lo que hace distinta a la tarjeta: su rutina o el entrenamiento abierto.
    private var turn: String { session.map { "s\($0.session.startedAt.timeIntervalSince1970)" } ?? "\(day.date)\(day.kind)\(day.routineKey ?? "")" }

    // MARK: Palabras

    /// Las palabras dejan pasar el toque a la foto: toda la tarjeta abre lo mismo, menos sus botones.
    @ViewBuilder
    private var words: some View {
        if let session, isToday {
            HoySessionWords(session: session).allowsHitTesting(false)
        } else {
            title
            if let detail {
                TrainingSummaryText(detail).cenitText(.supporting, numeric: true).fixedSize(horizontal: false, vertical: true).allowsHitTesting(false)
            }
            if isToday, day.kind == .today, let reachable {
                HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                    Image(systemName: "trophy.fill").cenitIcon(.chevron).accessibilityHidden(true)
                    let phrase = HoyReachableRecord.keepingUnits(HoyReachableRecord.phrase(reachable.line))
                    ViewThatFits(in: .horizontal) {
                        Text(verbatim: phrase).fixedSize()
                        WrappedRecordText(record: reachable)
                    }
                    .cenitFont(.meta, weight: .semibold, numeric: true)
                    .accessibilityElement().accessibilityLabel(Text(verbatim: phrase))
                }
                .foregroundStyle(CenitColor.Topic.record)
                .allowsHitTesting(false)
            }
            if day.isDoneToday, !records.isEmpty { HoyDoneRecordRows(records: records).allowsHitTesting(false) }
            // Con letra muy grande, después de sus datos: entre el nombre y ellos los separaba.
            if isToday, day.kind == .today, typeSize.isAccessibilitySize { change.padding(.top, CenitSpacing.item) }
        }
    }

    /// El nombre va entero: con «Cambiar» al lado si caben en un renglón y, si no, «Cambiar» sube junto al día y el nombre
    /// usa los renglones que necesite.
    @ViewBuilder
    private var title: some View {
        if isToday, day.kind == .today, !typeSize.isAccessibilitySize {
            ViewThatFits(in: .horizontal) {
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    eyebrow
                    HStack(spacing: CenitSpacing.group) {
                        name.lineLimit(1)
                        Spacer(minLength: 0)
                        change
                    }
                }
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    HStack(spacing: CenitSpacing.group) {
                        eyebrow
                        Spacer(minLength: 0)
                        change
                    }
                    name.fixedSize(horizontal: false, vertical: true)
                }
            }
        } else {
            eyebrow
            name.fixedSize(horizontal: false, vertical: true)
        }
    }

    private var eyebrow: some View { Text(verbatim: moment).cenitFont(.supporting, weight: .medium).allowsHitTesting(false) }

    private var name: some View {
        Text(verbatim: titleText).cenitFont(.screenTitle).accessibilityAddTraits(.isHeader).allowsHitTesting(false)
    }

    private var change: some View {
        Button { act(.change(slot)) } label: {
            Label("Cambiar", systemImage: CenitSymbol.replace)
                .labelStyle(.titleAndIcon)
                .cenitFont(.supporting, weight: .semibold)
                .padding(.horizontal, CenitSpacing.controlPadding)
                .frame(height: CenitButtonHeight.filter)
                .glassEffect(.regular.interactive(), in: Capsule())
                .cenitTouchTarget(CenitButtonHeight.filter)
        }
        .buttonStyle(.cenitPress)
        .fixedSize()
        .accessibilityIdentifier("inicio.cambiar")
        .accessibilityHint(Text("Mover a otro día o hacer otra rutina"))
    }

    /// Hoy o un día que viene, sin rutina porque ninguna de las tuyas tiene día.
    private var choosesDaily: Bool { week.now.choosesDaily && !isPast }

    private var titleText: String {
        if day.kind == .rest { return Self.openDay(choosesDaily: choosesDaily).title }
        return week.name(day)
    }

    /// Lo que dice un día sin rutina: descanso solo si tu semana lo pone; si tus rutinas no tienen día, eliges tú.
    static func openDay(choosesDaily: Bool) -> (title: String, detail: String) {
        choosesDaily
            ? (String(localized: "Elige qué entrenar"), String(localized: "Tus rutinas no tienen día fijo. Toca Entrenar y elige una."))
            : (String(localized: "Descanso"), String(localized: "Recupera hoy. Si quieres moverte, diez minutos de movilidad."))
    }

    private var moment: String {
        switch day.kind {
        case .done:
            let sets = day.doneSets ?? day.pastSets ?? 0, when = week.whenInSentence(day)
            return sets == 1 ? String(localized: "Hecho \(when) · 1 serie", comment: "Inicio: Hecho el lunes · 1 serie")
                : String(localized: "Hecho \(when) · \(sets) series", comment: "Inicio: Hecho el lunes · 18 series")
        case .today:
            // Tras una semana o más sin entrenar, en el mismo lugar que «Hoy toca», sin culpa ni signos.
            return week.now.isComeback ? String(localized: "Retomas hoy", comment: "Portada de hoy tras una semana o más sin entrenar")
                : String(localized: "Hoy toca")
        case .missed: return String(localized: "Quedó pendiente \(week.whenInSentence(day))", comment: "Inicio: Quedó pendiente el sábado")
        case .planned, .rest: return week.when(day)
        }
    }

    /// Cuánto dura y qué trabaja; hecho, lo que duró de verdad.
    private var detail: String? {
        if day.kind == .rest { return isToday || choosesDaily ? Self.openDay(choosesDaily: choosesDaily).detail : nil }
        let minutes = day.kind == .done ? day.minutes : routine?.estimatedMinutes
        let parts = [minutes.map { String(localized: "\($0) min") }, routine.map(HoyData.muscleList)].compactMap(\.self).filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    // MARK: Botones

    private var endsQuiet: Bool {
        guard isToday, session == nil else { return false }
        return day.kind != .rest || !week.now.routines.isEmpty
    }

    @ViewBuilder
    private var buttons: some View {
        if let session, isToday {
            sessionButtons(session)
        } else {
            switch day.kind {
            case .today:
                if let routine {
                    pair { CapsuleButton("Empezar", fullWidth: true) { act(.start(routine)) }.modifier(HoyButtonPlace(routineKey: routine.key)) } quiet: { free }
                }
            case .done:
                pair {
                    CapsuleButton("Ver resumen", role: .secondary, fullWidth: true) { if let id = day.workoutID { act(.summary(id)) } }
                } quiet: { if isToday { free } }
            case .rest where isToday:
                rest
            case .rest:
                if !isPast, session == nil, !week.now.routines.isEmpty {
                    CapsuleButton("Entrenar este día", role: .secondary, fullWidth: true) { act(.train(slot)) }
                }
            case .planned:
                if session != nil { EmptyView() } else if week.canDoToday(slot) {
                    CapsuleButton("Hacerla hoy", role: .secondary, fullWidth: true) { act(.doToday(slot)) }
                } else if let routine {
                    CapsuleButton("Ver rutina", role: .secondary, fullWidth: true) { act(.open(routine.key)) }
                }
            case .missed:
                if session == nil, routine != nil {
                    CapsuleButton("Hacerla hoy", role: .secondary, fullWidth: true) { act(.pending(slot)) }
                }
            }
        }
    }

    /// En un descanso ningún botón empuja; si tus rutinas no tienen día, elegir es lo principal.
    @ViewBuilder
    private var rest: some View {
        if choosesDaily {
            pair { CapsuleButton("Entrenar", fullWidth: true) { act(.train(slot)) } } quiet: { HoyQuietButton("Movilidad 10 min") { act(.mobility) } }
        } else {
            pair { CapsuleButton("Movilidad 10 min", role: .secondary, fullWidth: true) { act(.mobility) } } quiet: {
                if !week.now.routines.isEmpty {
                    HoyQuietButton("Entrenar") { act(.train(slot)) }.accessibilityHint(Text("Elegir una rutina para hacer este día"))
                }
            }
        }
    }

    private var free: some View { HoyQuietButton("Empezar sin rutina") { act(.free) } }

    private func pair(@ViewBuilder main: () -> some View, @ViewBuilder quiet: () -> some View) -> some View {
        VStack(spacing: 0) {
            main()
            quiet()
        }
    }

    private func sessionButtons(_ session: SessionModel) -> some View {
        VStack(spacing: CenitSpacing.item) {
            CapsuleButton("Seguir entrenando", fullWidth: true) { act(.resume) }
            let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CenitSpacing.item)) : AnyLayout(HStackLayout(spacing: CenitSpacing.item))
            row {
                if session.hasLoggedSets { CapsuleButton("Terminar", role: .secondary, size: .compact, fullWidth: true) { act(.finish) } }
                CapsuleButton("Descartar", role: .destructive, size: .compact, fullWidth: true) { act(.discard) }
            }
        }
    }
}

// MARK: - El entrenamiento a medias

/// Qué es, desde cuándo y dónde te quedaste, con un tramo por ejercicio.
struct HoySessionWords: View {
    let session: SessionModel
    @Environment(AppModel.self) private var app

    static let bar: CGFloat = 6
    /// Horas sin una serie para decir que se quedó a medias.
    static let idle: TimeInterval = 2 * 3600

    var body: some View {
        Text(verbatim: Self.moment(session, now: app.now)).cenitFont(.supporting, weight: .medium, numeric: true)
        Text(verbatim: session.session.routineName).cenitFont(.screenTitle).fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        Text(verbatim: Self.place(session, now: app.now)).cenitText(.supporting, numeric: true).fixedSize(horizontal: false, vertical: true)
        if !session.session.exercises.isEmpty { progress.padding(.top, CenitSpacing.inline) }
    }

    static func idleHours(_ session: SessionModel, now: Date) -> Int? {
        var quiet = now.timeIntervalSince(session.lastActivity)
        #if DEBUG
        quiet += LaunchFlags.double("cenitSinTerminar") * 3600
        #endif
        return quiet >= idle ? Int(quiet / 3600) : nil
    }

    /// A medias, hace cuánto; en curso, lo que llevas o lo que falta del descanso.
    static func moment(_ session: SessionModel, now: Date) -> String {
        if let hours = idleHours(session, now: now) {
            return session.hasLoggedSets
                ? String(localized: "A medias · última serie hace \(hours) h", comment: "Inicio: un entrenamiento que se quedó abierto")
                : String(localized: "A medias · desde hace \(hours) h", comment: "Inicio: un entrenamiento abierto sin series")
        }
        if let rest = SessionBar(model: session, onOpen: {}).restValue {
            return String(localized: "Descanso · \(rest)", comment: "Inicio con la sesión abierta: lo que falta del descanso")
        }
        return String(localized: "En curso · \(SessionText.clock(session.elapsed))")
    }

    static func place(_ session: SessionModel, now: Date) -> String {
        guard let exercise = session.currentExercise ?? session.session.exercises.last else { return String(localized: "Todavía sin ejercicios", comment: "Inicio: un entrenamiento libre recién abierto") }
        return idleHours(session, now: now) == nil ? String(localized: "Vas en \(exercise.name)", comment: "Inicio: el ejercicio donde vas, Vas en Press banca")
            : String(localized: "Te quedaste en \(exercise.name)", comment: "Inicio: el ejercicio donde vas, Te quedaste en Press banca")
    }

    /// Lleno lo hecho, tenue lo que falta.
    private var progress: some View {
        HStack(spacing: CenitSpacing.inline) {
            ForEach(session.session.exercises, id: \.id) { exercise in
                let done = exercise.sets.indices.count { session.session.status(of: SetRef(slot: exercise.id, index: $0)) == .done }
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(CenitColor.tertiaryLabel)
                        Capsule().fill(session.type.color).frame(width: proxy.size.width * CGFloat(done) / CGFloat(max(1, exercise.sets.count)))
                    }
                }
                .frame(height: Self.bar)
            }
        }
        .accessibilityHidden(true)
    }

    /// La foto de una sesión: la de su rutina o la de su tipo; libre, la del descanso.
    @MainActor
    static func picture(_ session: SessionModel, data: HoyData) -> HoyCardArt.Picture {
        if session.isFree { return .init(layers: [HoyRest.image(for: data.now)], lifted: true) }
        let theme = RoutineArt.theme(name: session.session.routineName, type: session.type)
        return .init(layers: [data.routine(session.routineKey)?.coverImage ?? RoutineArt.hero(theme: theme, key: session.routineKey)])
    }
}

/// Terminar desde el Inicio: lo que hiciste y qué se guarda.
struct HoyFinishSheet: View {
    let session: SessionModel
    let onSave: () -> Void
    let onContinue: () -> Void

    var body: some View {
        let done = session.progress.done
        HoySheetScreen(title: Text("Terminar \(session.session.routineName)", comment: "Inicio: terminar el entrenamiento abierto, Terminar Empuje B"),
                       subtitle: Text(session.pendingWorkCount > 0 ? "Lo que falta queda como no hecho." : "Hiciste todo."), clearsCamera: true, trailing: { EmptyView() }) {
            VStack(spacing: 0) {
                ForEach(rows, id: \.id) { row in
                    if row.id != rows.first?.id { CenitSeparator() }
                    HStack(spacing: CenitSpacing.group) {
                        Text(verbatim: row.name).cenitFont(.bodyText).frame(maxWidth: .infinity, alignment: .leading)
                        Text("\(row.done) de \(row.total) series").cenitText(.supporting, numeric: true)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .cenitListRow()
                    .accessibilityElement(children: .combine)
                }
                if untouched > 0 {
                    if !rows.isEmpty { CenitSeparator() }
                    (untouched == 1 ? Text("1 ejercicio sin empezar", comment: "Terminar desde el Inicio: los ejercicios sin ninguna serie")
                        : Text("\(untouched) ejercicios sin empezar", comment: "Terminar desde el Inicio: los ejercicios sin ninguna serie"))
                        .cenitText(.supporting, numeric: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cenitListRow()
                }
            }
        } footer: {
            CapsuleButton(.primary, fullWidth: true, action: onSave) {
                done == 1 ? Text("Guardar 1 serie", comment: "Terminar el entrenamiento desde el Inicio") : Text("Guardar \(done) series", comment: "Terminar el entrenamiento desde el Inicio")
            }
            CapsuleButton("Seguir entrenando", role: .secondary, fullWidth: true, action: onContinue)
        }
    }

    private var untouched: Int { session.session.exercises.count - rows.count }

    private var rows: [(id: String, name: String, done: Int, total: Int)] {
        session.session.exercises.compactMap { exercise in
            let done = exercise.sets.indices.count { session.session.status(of: SetRef(slot: exercise.id, index: $0)) == .done }
            return done == 0 ? nil : (exercise.id, exercise.name, done, exercise.sets.count)
        }
    }
}

/// Lo que se pierde al descartar, contado en el momento: si el reloj manda otra serie con la hoja abierta, la cuenta sube.
struct HoyDiscardSheet: View {
    let session: SessionModel
    let onDiscard: () -> Void
    let onKeep: () -> Void

    var body: some View {
        let sets = session.progress.done
        CenitConfirmSheet(title: session.hasLoggedSets ? Text("¿Descartar \(session.session.routineName)?", comment: "Inicio: descartar el entrenamiento abierto, ¿Descartar Empuje B?") : Text("No registraste series"),
                          message: Text(verbatim: Self.message(sets: sets, logged: session.hasLoggedSets, watchAway: session.watchRecords && session.watchLink != .connected)),
                          confirm: !session.hasLoggedSets || sets == 0 ? Text("Descartar") : sets == 1 ? Text("Descartar 1 serie") : Text("Descartar \(sets) series"),
                          cancel: session.hasLoggedSets ? Text("Conservar el entrenamiento") : Text("Seguir entrenando"), onConfirm: onDiscard, onCancel: onKeep)
    }

    static func message(sets: Int, logged: Bool, watchAway: Bool) -> String {
        let lost = if !logged { String(localized: "Un entrenamiento sin series no cuenta para tu semana ni se guarda en Salud.") }
            else if sets == 1 { String(localized: "Se borra la serie que ya hiciste. No se puede deshacer.", comment: "Descartar el entrenamiento abierto con una serie") }
            else if sets == 0 { String(localized: "Se borra la serie que llevas a medias. No se puede deshacer.", comment: "Descartar el entrenamiento abierto con una serie empezada") }
            else { String(localized: "Se borran las \(sets) series que ya hiciste. No se puede deshacer.", comment: "Descartar el entrenamiento abierto") }
        guard watchAway else { return lost }
        return lost + " " + String(localized: "Tu reloj no está conectado: si seguiste entrenando allá, eso sí se guarda.", comment: "Descartar el entrenamiento abierto con el reloj lejos")
    }
}

/// La foto del descanso: tres que rotan, una por día, siempre la misma para el mismo día.
enum HoyRest {
    static let images = ["descanso-1", "descanso-2", "descanso-3"]
    static func image(for date: Date) -> String {
        images[(WeekPlan.calendar.ordinality(of: .day, in: .era, for: date) ?? 0) % images.count]
    }
}

// MARK: - El mazo del Inicio

/// Las tarjetas con lo que hacen: sus hojas, su menú y sus avisos.
struct HoyTop: View {
    let week: HoyDeckWeek
    let slots: [HoySlot]
    let settled: Int
    let motion: HoyDeckMotion
    private var at: Int { motion.front(settled) }
    /// Lo que ordena las rutinas al ponerle una a un descanso: lo que más le falta a tu semana.
    let goal: Int
    let reachable: HoyReachableRecord?
    let records: [HoyDoneRecord]
    @Binding var notice: HoyNotice?
    let onShow: (HoySlot) -> Void
    /// La que llegó con el dedo. Nil con la semana abierta: ahí el día se marca desde que sueltas.
    var onLand: ((HoySlot) -> Void)?
    let onMove: (HoySlot) -> Void
    let onAdapt: (Routine) -> Void
    /// Dejar pasar una que quedó pendiente.
    let onSkip: (HoySlot) -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// El día que se está cambiando, o al que se le pone rutina.
    @State private var changing: HoySlot?
    @State private var chosen: (HoyChange, HoySlot)?
    @State private var pending: HoySlot?
    @State private var resuming: Routine?
    @State private var ending: End?
    @State private var ended: (End, SessionModel)?
    @State private var mobility = false
    @State private var isVisible = false
    /// Cada toque de Empezar: un toque medio en la mano.
    @State private var starts = 0

    private enum End: String, Identifiable {
        case finish, discard
        var id: String { rawValue }
    }

    private var session: SessionModel? { app.session.flatMap { $0.isFinished || $0.isDiscarded ? nil : $0 } }
    private var front: HoySlot? { slots.indices.contains(at) ? slots[at] : nil }

    var body: some View {
        let showsSession = isVisible && session != nil && front.map(week.isToday) == true, usual = Set(week.slots.map(\.id))
        HoyDeck(slots: slots, settled: settled, motion: motion, look: look, isVisit: { !usual.contains($0.id) }, zooms: week.isToday, onSelect: onShow, onLand: onLand, onPhoto: photo) { slot in
            menu(slot)
        } card: { slot in
            HoyCard(slot: slot, week: week, session: session, reachable: week.isToday(slot) ? reachable : nil,
                    records: week.isToday(slot) ? records : []) { act($0) }
        }
        .animation(CenitMotion.animation(CenitMotion.travel, reduceMotion: reduceMotion), value: week.today.routineKey)
        .sensoryFeedback(.impact(weight: .medium), trigger: starts)
        .onScrollVisibilityChange(threshold: 0.6) { isVisible = $0 }
        .onChange(of: showsSession, initial: true) { _, shows in app.homeShowsSession = shows }
        .onDisappear { app.homeShowsSession = false }
        .sheet(item: $changing, onDismiss: applyChange) { changeSheet($0) }
        .sheet(item: $pending, onDismiss: startPending) { slot in
            if let routine = week.now.routine(slot.day.routineKey) {
                HoyResumeSheet(day: slot.day, routine: routine) {
                    resuming = routine
                    pending = nil
                } onSkip: {
                    pending = nil
                    onSkip(slot)
                }
            }
        }
        .sheet(item: $ending, onDismiss: applyEnd) { end in
            if let session {
                switch end {
                case .finish:
                    HoyFinishSheet(session: session) { ended = (.finish, session); ending = nil } onContinue: { ending = nil; app.presentSession() }
                case .discard:
                    HoyDiscardSheet(session: session) { ended = (.discard, session) } onKeep: {}
                }
            }
        }
        .sheet(isPresented: $mobility) { MobilitySheet() }
        .task { await demo() }
    }

    // MARK: Cómo se ve

    private func look(_ slot: HoySlot) -> HoyCardLook {
        let routine = week.now.routine(slot.day.routineKey), isToday = week.isToday(slot), session = isToday ? session : nil
        let ink = Self.ink(slot, week: week, session: self.session, broke: !records.isEmpty)
        return HoyCardLook(art: art(slot, routine: routine, session: session), frame: ink.color, line: ink.line,
                           record: isToday && session == nil && slot.day.isDoneToday && !records.isEmpty ? "\(slot.day.date)" : nil,
                           label: week.label(slot), spoken: spoken(slot), opens: session != nil ? String(localized: "Seguir entrenando") : routine.map { _ in String(localized: "Abrir \(week.name(slot.day))") })
    }

    private func art(_ slot: HoySlot, routine: Routine?, session: SessionModel?) -> HoyCardArt.Picture {
        if let session { return HoySessionWords.picture(session, data: week.now) }
        if let routine { return .init(layers: [routine.coverImage]) }
        guard let name = slot.day.workoutName else { return .init(layers: [HoyRest.image(for: slot.day.date)], lifted: true) }
        return .init(layers: [RoutineArt.hero(theme: RoutineArt.theme(name: name, type: slot.day.type ?? .empuje), key: slot.day.routineKey ?? name)])
    }

    /// El color de una tarjeta y lo que mide su orilla: de ahí salen su marco, el hilo que llega a ella y el nombre de arriba.
    /// Gruesa, la que toca hoy, la que llevas a medias y la del récord, que va en dorado; las demás, delgada.
    static func ink(_ slot: HoySlot, week: HoyDeckWeek, session: SessionModel?, broke: Bool) -> HoyEntry.Ink {
        let cache = week.now.labels
        if !week.isToday(slot) || session == nil {
            if let saved = broke ? cache.records[slot] : cache.inks[slot] { return saved }
            let result = makeInk(slot, week: week, session: nil, broke: broke)
            if broke { cache.records[slot] = result } else { cache.inks[slot] = result }
            return result
        }
        return makeInk(slot, week: week, session: session, broke: broke)
    }

    private static func makeInk(_ slot: HoySlot, week: HoyDeckWeek, session: SessionModel?, broke: Bool) -> HoyEntry.Ink {
        let isToday = week.isToday(slot), open = isToday && session.map { !$0.isFinished && !$0.isDiscarded } == true
        if isToday, !open, slot.day.isDoneToday, broke { return .init(color: CenitColor.Topic.record, line: CenitStroke.today) }
        let thick = open || isToday && showsTodayFrame(kind: slot.day.kind, hasRoutine: week.now.routine(slot.day.routineKey) != nil)
        return .init(color: week.color(slot, session: session) ?? CenitColor.quietThread, line: thick ? CenitStroke.today : CenitStroke.hairline)
    }

    static func showsTodayFrame(kind: HoyData.Day.Kind, hasRoutine: Bool) -> Bool { kind == .today && hasRoutine }

    private func spoken(_ slot: HoySlot) -> String {
        let name = slot.day.kind == .rest ? String(localized: "Descanso") : week.name(slot.day)
        return "\(week.when(slot.day)), \(name)"
    }

    /// Un círculo por tarjeta, junto a la fecha.
    static func mark(_ slot: HoySlot, week: HoyDeckWeek, session: SessionModel?) -> HoyMarks<HoySlot>.Mark {
        if week.isToday(slot), session != nil { return makeMark(slot, week: week, session: session) }
        if let saved = week.now.labels.marks[slot] { return saved }
        let result = makeMark(slot, week: week, session: nil)
        week.now.labels.marks[slot] = result
        return result
    }

    private static func makeMark(_ slot: HoySlot, week: HoyDeckWeek, session: SessionModel?) -> HoyMarks<HoySlot>.Mark {
        #if DEBUG
        HoyDayLabels.markPasses += 1
        #endif
        let day = slot.day, isToday = week.isToday(slot)
        let name = day.kind == .rest ? String(localized: "Descanso") : week.name(day)
        let when = week.when(day), letter = day.date.formatted(.dateTime.weekday(.narrow))
        if isToday, let session, !session.isFinished, !session.isDiscarded {
            return .init(color: session.isFree ? CenitColor.label : session.type.color, style: .today, letter: letter, spoken: "\(when), \(session.session.routineName)")
        }
        let color = (day.type ?? week.now.routine(day.routineKey)?.trainingType)?.color ?? CenitColor.label
        switch day.kind {
        case .done: return .init(color: color, style: .done, letter: letter, spoken: String(localized: "\(when): \(name), hecho"))
        case .today: return .init(color: color, style: .today, letter: letter, spoken: "\(when), \(name)")
        case .planned, .missed: return .init(color: color, style: .planned, letter: letter, spoken: "\(when), \(name)")
        case .rest: return .init(color: CenitColor.quietThread, style: .rest, letter: letter, spoken: "\(when), \(name)")
        }
    }

    // MARK: Qué hace

    private func act(_ action: HoyCardAction) {
        switch action {
        case .start(let routine): start(routine)
        case .free: app.startFree(context: context)
        case .summary(let id): HoyActions(app: app, context: context).openSummary(id)
        case .change(let slot), .train(let slot): changing = slot
        case .doToday(let slot): bring(slot)
        case .pending(let slot): pending = slot
        case .open(let key): HoyActions(app: app, context: context).openRoutine(key)
        case .move(let slot): onMove(slot)
        case .mobility: mobility = true
        case .resume: app.presentSession()
        case .finish: ending = .finish
        case .discard: ending = .discard
        }
    }

    private func photo(_ slot: HoySlot) {
        if session != nil, week.isToday(slot) { app.presentSession() } else if let key = week.now.routine(slot.day.routineKey)?.key { act(.open(key)) }
    }

    private func start(_ routine: Routine) {
        starts += 1
        app.start(routine, context: context)
    }

    private func say(_ text: String, undoing swaps: [DaySwap] = []) {
        let undo: (() -> Void)? = swaps.isEmpty ? nil : { [context] in DaySwap.undo(swaps, in: context) }
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { notice = HoyNotice(text: text, undo: undo) }
    }

    /// «Hacerla hoy»: pasa a hoy, y la que hoy tenías, a su día.
    private func bring(_ slot: HoySlot) {
        guard let routine = week.now.routine(slot.day.routineKey) else { return }
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) {
            guard let done = DaySwap.bringToToday(routine.key, from: slot.day.date, now: app.now, in: context) else {
                return say(String(localized: "Ya no se puede: tu semana cambió.", comment: "Inicio: Hacerla hoy cuando ese día cambió mientras tanto"))
            }
            onShow(week.todaySlot)
            let text = done.moved.map {
                String(localized: "Hoy \(routine.localizedName). \($0.routine.localizedName) pasa al \($0.to.formatted(.dateTime.weekday(.wide)))",
                       comment: "Inicio: Hacerla hoy cuando hoy ya tenía rutina, Hoy Pierna. Empuje B pasa al sábado")
            }
            say(text ?? String(localized: "Hoy toca \(routine.localizedName)", comment: "Inicio: aviso corto tras ponerla hoy"), undoing: done.swaps)
        }
    }

    // MARK: Cambiar, o ponerle rutina a un descanso

    private func data(_ slot: HoySlot) -> HoyData { slot.week == 1 ? week.next : week.now }

    @ViewBuilder
    private func changeSheet(_ slot: HoySlot) -> some View {
        let data = data(slot), isToday = week.isToday(slot), day = slot.day
        let routine = day.kind == .rest ? nil : data.routine(day.routineKey)
        let others = routine == nil ? data.assignmentOptions(goal: goal).map(\.routine) : data.routines.filter { $0.key != routine?.key }
        let moments = Dictionary(data.routines.compactMap { other in data.moment(of: other, changing: day).map { (other.key, $0) } }, uniquingKeysWith: { first, _ in first })
        HoyChangeList(routine: routine, others: others, day: day, when: moments, canMove: routine != nil && slot.week == 0,
                      canAdapt: isToday && routine != nil && session == nil, canPhone: isToday && routine != nil && app.canChooseStartDevice(),
                      canRest: isToday && routine != nil && data.original[WeekPlan.mondayBasedWeekday(day.date)] == nil && !data.choosesDaily,
                      isRestDay: !data.choosesDaily, program: ProgramStore.active(in: context)?.program?.name.resolved(english: AppLanguage.isEnglish), canFollow: session == nil, choose: { choose($0, for: slot) }, isToday: isToday)
    }

    // Primero baja la hoja y luego cambia la rutina: rehacer la semana a media caída la congelaba.
    private func choose(_ change: HoyChange, for slot: HoySlot) {
        guard changing?.id == slot.id else { return }
        chosen = (change, slot)
        changing = nil
    }

    private func applyChange() {
        guard let (change, slot) = chosen else { return }
        chosen = nil
        let routine = week.now.routine(slot.day.routineKey)
        switch change {
        case .routine(let other): put(other, on: slot)
        case .move: onMove(slot)
        case .adapt: if let routine { onAdapt(routine) }
        case .phoneOnly: if let routine { app.start(routine, context: context, phoneOnly: true) }
        case .program: app.entrenarRoute = .explore
        case .rest:
            withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { DaySwap.restToday(now: app.now, in: context) }
            say(String(localized: "Hoy descansas", comment: "Inicio: aviso corto tras quitarle la rutina a hoy"))
        }
    }

    /// Solo esa semana: el día queda con la otra rutina.
    private func put(_ other: Routine, on slot: HoySlot) {
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) {
            let swap = DaySwap.assign(weekStart: data(slot).weekStart, weekday: WeekPlan.mondayBasedWeekday(slot.day.date), routineKey: other.key, in: context)
            say(week.isToday(slot) ? String(localized: "Hoy toca \(other.localizedName)", comment: "Inicio: aviso corto tras ponerla hoy")
                : String(localized: "\(week.when(slot.day)) toca \(other.localizedName)", comment: "Inicio: El viernes toca Pierna"), undoing: [swap])
        }
    }

    // MARK: Lo pendiente y la sesión abierta

    private func startPending() {
        guard let routine = resuming else { return }
        resuming = nil
        if !routine.isDeleted { start(routine) }
    }

    private func applyEnd() {
        guard let (end, model) = ended else { return }
        ended = nil
        // El reloj pudo terminarla mientras la hoja estaba abierta.
        guard model === app.session, !model.isFinished, !model.isDiscarded else { return }
        switch end {
        case .finish:
            model.finish()
            app.presentSession()
        case .discard:
            let name = model.session.routineName
            withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) {
                model.discard()
                app.close()
            }
            say(String(localized: "Descartaste \(name)", comment: "Inicio: aviso corto tras descartar el entrenamiento abierto"))
        }
    }

    // MARK: Menú

    /// Mantener presionada una tarjeta: lo que más haces con ese día.
    @ViewBuilder
    private func menu(_ slot: HoySlot) -> some View {
        let day = slot.day, isToday = week.isToday(slot)
        if let routine = week.now.routine(day.routineKey), session == nil {
            switch day.kind {
            case .done:
                Button("Ver resumen", systemImage: "doc.text") { if let id = day.workoutID { act(.summary(id)) } }
                if isToday { Button("Repetir la rutina", systemImage: "arrow.clockwise") { start(routine) } }
            case .today, .planned:
                if isToday { Button("Empezar", systemImage: "play.fill") { start(routine) } }
                if week.canDoToday(slot) { Button("Hacerla hoy", systemImage: "arrow.uturn.up") { bring(slot) } }
                Button("Ver la rutina", systemImage: "list.bullet") { act(.open(routine.key)) }
                if slot.week == 0 { Button("Mover a otro día", systemImage: "calendar") { onMove(slot) } }
                if week.now.routines.count > 1 { Button("Cambiar la rutina", systemImage: CenitSymbol.replace) { changing = slot } }
            case .missed, .rest: EmptyView()
            }
        }
    }

    // MARK: Capturas

    /// `-cenitHoja cambiar | entrenar | terminar | descartar`: esa hoja abierta. `-cenitElige Pierna` y `-cenitSesion YES`: la
    /// escoge en «Cambiar» y la empieza. `-cenitEmpezar`: toca Empezar solo y luego la minimiza.
    private func demo() async {
        #if DEBUG
        let today = week.todaySlot, name = LaunchFlags.string("cenitElige")
        let other = week.now.routines.first { $0.localizedName == name }
        if let sheet = LaunchFlags.string("cenitHoja") {
            try? await Task.sleep(for: .seconds(1))
            switch sheet {
            case "cambiar", "entrenar": changing = today
            case "terminar": ending = .finish
            case "descartar": ending = .discard
            default: break
            }
        }
        if today.day.kind == .today, let other, other.key != today.day.routineKey { put(other, on: today) }
        if app.session == nil, let routine = other ?? week.now.routine(today.day.routineKey) {
            if LaunchFlags.bool("cenitSesion") {
                try? await Task.sleep(for: .seconds(1))
                start(routine)
            } else if DemoClock.autoStart {
                try? await Task.sleep(for: .seconds(2))
                start(routine)
                try? await Task.sleep(for: .seconds(3))
                app.minimize()
            }
        }
        #endif
    }
}

// MARK: - Avisos cortos

/// Lo que acaba de pasar y, si se puede, cómo regresarlo.
struct HoyNotice: Identifiable {
    let id = UUID()
    var text: String
    var undo: (() -> Void)?
}

struct HoyNoticeToast: ViewModifier {
    @Binding var notice: HoyNotice?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let seconds: TimeInterval = 5

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let notice {
                Group {
                    if let undo = notice.undo {
                        UndoToast(Text(verbatim: notice.text), actionTitle: Text("Deshacer")) {
                            close()
                            undo()
                        }
                    } else {
                        UndoToast(Text(verbatim: notice.text))
                    }
                }
                .padding(.horizontal, CenitSpacing.screenMargin)
                .padding(.bottom, CenitSpacing.group)
                .frame(maxWidth: CenitWidth.form)
                .id(notice.id)
                .transition(CenitMotion.transition(.move(edge: .bottom).combined(with: .opacity), reduceMotion: reduceMotion))
                .task {
                    AccessibilityNotification.Announcement(notice.text).post()
                    // Con VoiceOver no hay prisa: se va al hacer otra cosa.
                    guard notice.undo == nil || !UIAccessibility.isVoiceOverRunning else { return }
                    try? await Task.sleep(for: .seconds(Self.seconds))
                    if !Task.isCancelled { close() }
                }
            }
        }
    }

    private func close() {
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { notice = nil }
    }
}
