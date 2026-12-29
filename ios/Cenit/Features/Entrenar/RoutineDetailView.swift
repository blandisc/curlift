import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitImport

/// Detalle de rutina: la foto encabeza la columna, con los músculos, el nombre y una línea callada (ejercicios · minutos ·
/// días); debajo los días (un día, una rutina), los ejercicios con lo que toca la próxima vez y la última vez. Empezar va
/// fijo abajo en vidrio. Barra del sistema sobre la foto: regreso y Editar.
struct RoutineDetailView: View {
    let routineKey: String

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.cenitPageMargins) private var margins
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Routine.createdAt) private var routines: [Routine]
    @Query(sort: \Workout.startedAt) private var workouts: [Workout]

    @State private var editor: RoutineEditorTarget?
    @State private var confirmsDelete = false
    /// La Ficha v6 de un ejercicio de la rutina.
    @State private var ficha: RoutineFicha?
    /// La nota cuando, al tomar un día, otra rutina se queda sin días.
    @State private var daysNote: String?
    /// La foto ya salió por arriba: vuelve el efecto de orilla del sistema bajo la barra.
    @State private var pastStage = false
    /// El récord a tu alcance en esta rutina, calculado al abrir y al cambiar el historial.
    @State private var reachable: HoyReachableRecord?
    /// El tamaño visible, para saber si los controles caben a los lados.
    @State private var screenSize: CGSize = .zero

    private var routine: Routine? { routines.first { $0.key == routineKey } }

    /// Alto de la foto: lo justo para el nombre, los datos y el récord, y que la lista se vea al abrir.
    static let stageHeight: CGFloat = 220
    /// Con letra de accesibilidad, el nombre en varios renglones necesita más alto.
    static let stageLargeTextHeight: CGFloat = 360
    /// Con espacio lateral para los controles, el contenido puede pasar por arriba sin cubrirlos.
    static func showsTopVeil(regular: Bool, size: CGSize, scrolled: Bool) -> Bool {
        scrolled && !(regular && size.width > size.height)
    }

    /// La columna del número del ejercicio en la lista.
    static let numberColumn: CGFloat = 16
    /// La figura del ejercicio en la lista: el círculo de superserie, 44.
    static let figure: CGFloat = ExerciseImage.Size.superset.diameter
    /// Las barritas de la última vez: ancho, alto mínimo y alto de la gráfica.
    static let barWidth: CGFloat = 8
    static let barMinHeight: CGFloat = 6
    static let barsHeight: CGFloat = 32
    private var columnWidth: CGFloat { sizeClass == .regular ? RoutinesView.regularWidth : .infinity }

    var body: some View {
        Group {
            if let routine {
                content(routine, data: RoutineDetailData(routine: routine, routines: routines, workouts: workouts, now: app.now))
                    .trainingType(routine.trainingType)
            } else {
                // La rutina se borró (o llegó una llave vieja): se dice, con la salida a la vista.
                ContentUnavailableView {
                    Label("Esta rutina ya no existe", systemImage: "list.bullet.rectangle")
                } actions: {
                    Button("Volver") { dismiss() }.buttonStyle(.cenitCapsule(.secondary, size: .compact))
                }
            }
        }
        .cenitBalancedEdges()
        .cenitStagePage()
        .foregroundStyle(CenitColor.label)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        // Empezar va pegado abajo: aquí el dock se esconde (con la transición del sistema) para no apilar dos barras.
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    // Empezar arranca con el reloj; dejarlo fuera es la excepción y vive aquí y en «Cambiar».
                    if let routine, app.session == nil, app.canChooseStartDevice() {
                        Button("Solo en el iPhone", systemImage: "iphone") {
                            app.start(routine, context: context, phoneOnly: true)
                        }
                    }
                    if let routine {
                        let shared = SharedRoutine(routine)
                        if shared.canShare {
                            ShareLink(item: SharedRoutineFile(routine: shared), preview: SharePreview(shared.name)) {
                                Label("Pasar la rutina", systemImage: "square.and.arrow.up")
                            }
                        }
                    }
                    Button { duplicate() } label: { Label("Duplicar", systemImage: "plus.square.on.square") }
                    Button(role: .destructive) { confirmsDelete = true } label: { Label("Borrar rutina", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .accessibilityLabel(Text("Más opciones de la rutina"))
            }
        }
        .fullScreenCover(item: $editor) { RoutineEditorView(target: $0) }
        .fullScreenCover(item: $ficha) { target in
            NavigationStack {
                FichaView(key: target.key, origin: .routine(name: routine?.localizedName ?? "", number: target.number,
                                                           routineKey: routineKey, itemID: target.id),
                          onClose: { ficha = nil })
            }
            .cenitBalancedEdges()
        }
        // La hoja de Cénit, con el botón que dice qué conservas.
        .cenitConfirm(isPresented: $confirmsDelete, title: Text("¿Borrar esta rutina?"),
                      message: Text(routine.map { RoutineDeletion.message(RoutineDeletion.impact(of: $0, context: context)) } ?? ""),
                      confirm: Text("Borrar rutina"), cancel: Text("Conservar la rutina")) { delete() }
        // Borrada desde el editor: el detalle ya no tiene qué mostrar.
        .onChange(of: routine == nil) { _, gone in if gone { dismiss() } }
    }

    private func content(_ routine: Routine, data: RoutineDetailData) -> some View {
        let page = ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    RoutineStage(routine: routine, data: data, reachable: reachable,
                                 height: typeSize.isAccessibilitySize ? Self.stageLargeTextHeight : Self.stageHeight)
                        .padding(.top, CenitSpacing.item)
                    VStack(alignment: .leading, spacing: CenitStage<EmptyView>.blockGap) {
                        RoutineNotesCard(routine: routine)
                        exercises(routine, data: data)
                        days(routine, data: data)
                        if let last = data.last { lastTime(last, data: data) }
                        Color.clear.frame(height: CenitStroke.outline).id("fondo")
                    }
                    .padding(.top, CenitSpacing.group)
                    .padding(.bottom, CenitSpacing.screenBottom)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(margins)
                .frame(maxWidth: columnWidth)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            // Sobre la foto, sin el velo de la orilla; al pasarla, vuelve para que el texto no choque con la barra.
            .scrollEdgeEffectHidden(true, for: .top)
            // Al pasar la foto, un velo del fondo bajo Atrás y Editar: el título que sube ya no se les encima.
            .overlay(alignment: .top) {
                EntrenarVeil()
                    .frame(height: CenitButtonHeight.round + CenitSpacing.block) // diseño: libre — cubre los botones flotantes y un respiro
                    .ignoresSafeArea(edges: [.top, .horizontal])
                    .opacity(Self.showsTopVeil(regular: sizeClass == .regular, size: screenSize, scrolled: pastStage) ? 1 : 0)
                    .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion), value: pastStage)
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { screenSize = $0 }
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > CenitSpacing.group
            } action: { _, past in pastStage = past }
            .task {
                // `-cenitScroll fondo` (capturas): la última vez, después de que la lista se acomoda.
                // `-cenitScreen ficha-rutina`: la ficha del segundo ejercicio, abierta desde aquí.
                if DemoScreen.fromLaunchArguments() == .fichaRutina, let row = data.rows.dropFirst().first {
                    try? await Task.sleep(for: .milliseconds(600))
                    ficha = RoutineFicha(key: row.key, number: row.number, id: row.id)
                }
                guard DemoClock.scrollTarget == "fondo" else { return }
                try? await Task.sleep(for: .milliseconds(400))
                proxy.scrollTo("fondo", anchor: .bottom)
            }
            .task(id: [workouts.count, ModelSaves.revision]) {
                let finished = workouts.filter { $0.endedAt != nil && $0.startedAt < app.now }
                reachable = HoyReachableRecord.pick(routine: routine, history: TrainingHistory(workouts: finished), now: app.now)
            }
        }
        // El texto del selector se lee sobre el fondo de la página, sin ejercicios debajo.
        return VStack(spacing: 0) {
            page.clipped()
            startBar(routine)
        }
    }

    // MARK: Días

    private func days(_ routine: Routine, data: RoutineDetailData) -> some View {
        // Con letra de accesibilidad, lo de la derecha baja a su línea (la cabecera de sección ya lo hace).
        CenitSection(Text("Días"), icon: "calendar") {
            HStack(spacing: CenitSpacing.item) {
                ForEach(RoutineDays.week, id: \.self) { weekday in dayTile(weekday, routine: routine, data: data) }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            if let daysNote {
                Text(daysNote).cenitText(.meta)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        } trailing: {
            Text("Toca para cambiar").cenitText(.meta)
        }
    }

    /// El día libre o de otra rutina: gris normal, que se lee (antes el libre iba a 2:1). El dueño se sabe por su nombre.
    static let restDayInk = CenitColor.Hex.secondaryLabel

    private func dayTile(_ weekday: Int, routine: Routine, data: RoutineDetailData) -> some View {
        let owner = data.days.owner(of: weekday)
        let isMine = data.days.selected.contains(weekday)
        let shape = RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous)
        let who: String = switch owner {
        // El día propio ya va lleno del color de la rutina: no hace falta decir "esta".
        case .this: ""
        case .other(let other): RoutineDetailData.shortName(other.name)
        case .free: ""
        }
        return Button { toggle(weekday, routine: routine, data: data) } label: {
            // La letra siempre al centro, a la misma altura en los siete días (con dueño subía y sin él no); el dueño va
            // abajo, chico, sin empujarla.
            Text(verbatim: WeekPlan.initial(weekday)).cenitFont(.chip, weight: .bold)
            .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.primary)
            .overlay(alignment: .bottom) {
                if !who.isEmpty {
                    Text(verbatim: who).cenitFont(.legend, weight: .semibold).opacity(CenitAlpha.secondary)
                        .lineLimit(1).minimumScaleFactor(CenitShrink.tight)
                        .padding(.horizontal, CenitSpacing.inline)
                        .padding(.bottom, CenitSpacing.inline)
                }
            }
            .foregroundStyle(isMine ? CenitColor.onPrimaryAction : Color(dynamic: Self.restDayInk))
            .background {
                // Sin colores por tipo; el día de esta rutina en blanco.
                if isMine { shape.fill(CenitColor.label) } else { Color.clear.cenitRaisedCard(cornerRadius: CenitRadius.row) }
            }
            .contentShape(shape)
        }
        .buttonStyle(.cenitPress)
        .accessibilityLabel(Text(verbatim: "\(RoutineDays.dayName(weekday)), \(RoutineDays.ownerAccessibility(owner))"))
        .accessibilityValue(isMine ? Text("elegido") : Text("no elegido"))
    }

    /// Un día es de una sola rutina (Días de la rutina v1): tomar uno ajeno se lo quita a la otra.
    private func toggle(_ weekday: Int, routine: Routine, data: RoutineDetailData) {
        var days = data.days
        days.toggle(weekday)
        let note = days.note()
        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) {
            routine.weekdays = days.selected
            for other in routines where other.key != routine.key && !other.weekdays.isDisjoint(with: days.selected) {
                other.weekdays.subtract(days.selected)
            }
            daysNote = note
        }
        context.saveOrReport()
    }

    // MARK: Ejercicios

    /// Una sola tarjeta con todos los ejercicios, un renglón cada uno con lo que toca hoy; tocarlo abre su ficha. Se cambian
    /// en «Editar», el único botón que edita.
    private func exercises(_ routine: Routine, data: RoutineDetailData) -> some View {
        CenitSection(Text("Ejercicios"), icon: "list.bullet") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(data.rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { RowSeparator() }
                    exerciseRow(row)
                }
            }
            .cenitRaisedCard()
        } trailing: {
            Button { editor = .edit(routine.key) } label: {
                Text("Editar").cenitFont(.supporting, weight: .semibold).cenitTouchTarget(text: .supporting)
            }
            .buttonStyle(.plain)
        }
    }

    private func exerciseRow(_ row: RoutineDetailData.Row) -> some View {
        Button { ficha = RoutineFicha(key: row.key, number: row.number, id: row.id) } label: {
            HStack(spacing: CenitSpacing.group) {
                ZStack {
                    Circle().fill(CenitColor.fill)
                    if let artwork = row.artwork {
                        ExerciseArtworkSilhouette(artwork, framing: .open, color: CenitColor.secondaryLabel).padding(CenitSpacing.item)
                    } else {
                        OwnExercisePictogram(key: row.key).padding(CenitSpacing.inline)
                    }
                }
                .frame(width: Self.figure, height: Self.figure)
                CenitAdaptiveRow {
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        Text(row.name).cenitFont(.bodyText, weight: .semibold).lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                        Text(verbatim: row.detail).cenitText(.meta, numeric: true)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let up = row.up {
                        // En lila, el color de tu fuerza.
                        Text(up).cenitFont(.meta, weight: .semibold, numeric: true)
                            .foregroundStyle(CenitColor.Progress.strong.color)
                    }
                }
            }
            .padding(.horizontal, CenitSpacing.cardPadding)
            .padding(.vertical, CenitSpacing.group)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Ver la ficha del ejercicio"))
        .accessibilityIdentifier("rutina.ejercicio.\(row.key)")
    }

    // MARK: La última vez

    private func lastTime(_ last: Workout, data: RoutineDetailData) -> some View {
        CenitSection(Text("La última vez"), icon: "clock.arrow.circlepath") {
            Button {
                // La Sesión pasada, empujada encima del detalle en la pila de Entrenar.
                app.showsTu = false
                app.tab = .entrenar
                app.entrenarRoute = .session(last.persistentModelID)
            } label: {
                HStack(spacing: CenitSpacing.cardGap) {
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        Text(HoyData.dayName(last.startedAt)).cenitFont(.rowTitle)
                        Text(data.lastLine).cenitText(.meta, numeric: true)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(alignment: .bottom, spacing: CenitSpacing.line) {
                        let bars = data.lastBars
                        ForEach(Array(bars.enumerated()), id: \.offset) { index, value in
                            RoundedRectangle(cornerRadius: CenitRadius.tick, style: .continuous)
                                // El color de una rutina no codifica un dato: la última vez en la etiqueta, las de antes en gris medio.
                                .fill(index == bars.count - 1 ? CenitColor.label : CenitColor.Chart.muted.color)
                                .frame(width: Self.barWidth, height: max(Self.barMinHeight, Self.barsHeight * value))
                        }
                    }
                    .frame(height: Self.barsHeight, alignment: .bottom)
                    .accessibilityHidden(true)
                    Image(systemName: "chevron.right")
                        .cenitIcon(.chevron)
                        .foregroundStyle(CenitColor.tertiaryLabel)
                        .accessibilityHidden(true)
                }
                .padding(CenitSpacing.cardPadding)
                .cenitRaisedCard()
                .contentShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            }
            .buttonStyle(.cenitPress)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text("Abre la sesión"))
        }
    }

    // MARK: Empezar

    private func startBar(_ routine: Routine) -> some View {
        Group {
            // Con esta rutina en curso, la misma barra de la sesión que va sobre el dock (aquí el dock se esconde).
            if let session = app.session, session.routineKey == routine.key, !session.isFinished {
                SessionBar(model: session) { app.presentSession() }
                    .onAppear { app.routineShowsSessionBar = true }
                    .onDisappear { app.routineShowsSessionBar = false }
            } else {
                Button("Empezar") { app.start(routine, context: context) }
                    .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
            }
        }
        .padding(margins)
        .padding(.top, CenitSpacing.screenMargin)
        .padding(.bottom, CenitSpacing.item)
        .frame(maxWidth: columnWidth)
        .frame(maxWidth: .infinity)
    }

    // MARK: Acciones

    private func duplicate() {
        guard let routine else { return }
        RoutineDraft.duplicate(routine, existing: routines.map(\.name), context: context, now: app.now)
    }

    private func delete() {
        guard let routine else { return }
        RoutineDeletion.delete(routine, context: context)
        dismiss()
    }
}

// MARK: - El escenario


/// La foto de la rutina de orilla a orilla (420 de alto, esquinas de abajo de 40) con su degradado oscuro arriba (para la
/// barra) y abajo (para el texto). Sin foto propia, la imagen abstracta de su tipo (`Routine.coverImage`).
private struct RoutineStage: View {

    let routine: Routine
    let data: RoutineDetailData
    var reachable: HoyReachableRecord? = nil
    var height: CGFloat = RoutineDetailView.stageHeight
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous)
        Color.clear
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .background { backdrop }
            .overlay {
                LinearGradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .clear, location: 0.46),
                    .init(color: CenitColor.RoutineStage.fade.color, location: 1),
                ], startPoint: .top, endPoint: .bottom)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    Text(HoyData.muscles(of: routine)).cenitFont(.meta).opacity(CenitAlpha.secondary).lineLimit(2)
                    Text(routine.localizedName)
                        .cenitFont(.screenTitle)
                        .lineLimit(2)
                        .minimumScaleFactor(CenitShrink.tight)
                        .accessibilityAddTraits(.isHeader)
                    // Antes, tres cápsulas de vidrio iguales; ahora una línea callada: son datos, no botones.
                    Text(verbatim: data.chips.joined(separator: " · "))
                        .cenitFont(.supporting, weight: .semibold, numeric: true)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(Text(verbatim: data.spokenChips.joined(separator: ", ")))
                    // El motivo para empezar, antes de tocar Empezar.
                    if let reachable { RoutineRecordLine(record: reachable) }
                }
                .foregroundStyle(CenitColor.onImageLabel)
                .padding(.horizontal, CenitSpacing.cardPadding)
                .padding(.bottom, CenitSpacing.cardPadding)
                // La foto mide 360: con letra de accesibilidad el texto no sube hasta la barra (Atrás y Editar).
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .accessibilityElement(children: .combine)
            }
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(LinearGradient(stops: [
                .init(color: .clear, location: 0),
                .init(color: CenitColor.RoutineStage.sideEdge.color, location: 0.35),
                .init(color: CenitColor.RoutineStage.bottomEdge.color, location: 1),
            ], startPoint: .top, endPoint: .bottom), lineWidth: CenitStroke.separator)
        }
        .background {
            // La base negra bajo la foto (para que su sombra sea plena): el negro de la placa oscura.
            shape.fill(Color(darkPlate: CenitColor.DarkPlate.island))
                .shadow(color: CenitColor.RoutineStage.shadow.color, radius: scheme == .dark ? 24 : 16, y: scheme == .dark ? 24 : 12)
        }
    }

    private var backdrop: some View {
        Image(routine.coverImage).resizable().scaledToFill()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .cenitClipped()
            .accessibilityHidden(true)
    }

}

/// «🏆 Récord posible · Press militar con manc… 18 kg × 10» (la cápsula dorada se partía en dos renglones, pesaba y el trofeo
/// quedaba arriba): un renglón dorado sin caja; si no cabe, se corta el nombre del ejercicio y nunca el peso. Misma frase
/// que Entrenar para VoiceOver.
struct RoutineRecordLine: View {
    let record: HoyReachableRecord
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Lo que sigue al nombre en la línea («18 kg × 10», «7 reps con 100 kg»); vacío si la línea no empieza con él.
    static func figures(of record: HoyReachableRecord) -> (name: String, figures: String) {
        let name = record.exerciseName
        guard !name.isEmpty, record.line.hasPrefix(name) else { return (record.line, "") }
        return (name, String(record.line.dropFirst(name.count)).trimmingCharacters(in: .whitespaces))
    }

    var body: some View {
        let parts = Self.figures(of: record)
        HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
            Image(systemName: "trophy.fill").cenitIcon(.chevron)
            if typeSize.isAccessibilitySize {
                // En un renglón, el nombre desaparecía y el peso se salía de la portada.
                Text(verbatim: HoyReachableRecord.phrase(record.line)).fixedSize(horizontal: false, vertical: true)
            } else {
                Text(verbatim: HoyReachableRecord.prefix).fixedSize()
                Text(verbatim: parts.name).lineLimit(1).truncationMode(.tail)
                    .foregroundStyle(CenitColor.onImageLabel)
                if !parts.figures.isEmpty { Text(verbatim: parts.figures).fixedSize() }
            }
        }
        .cenitFont(.meta, weight: .semibold, numeric: true)
        .foregroundStyle(CenitColor.Topic.record)
        // Va sobre la foto, que siempre es oscura: el dorado de oscuro también en claro (el de claro no se leía).
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(HoyReachableRecord.phrase(record.line)))
    }
}

/// La raya de 0.5 pt entre filas de una tarjeta.
struct RowSeparator: View {
    var body: some View {
        CenitSeparator().padding(.horizontal, CenitSpacing.rowInset)
    }
}

// MARK: - Datos

/// Lo que muestra el detalle, calculado de la rutina, las otras rutinas y el historial.
@MainActor
struct RoutineDetailData {
    struct Row: Identifiable {
        var id: PersistentIdentifier
        /// El ejercicio del catálogo (para abrir su ficha).
        var key: String
        var number: Int
        var name: String
        /// "4 × 6 · 100 kg".
        var detail: String
        /// "sube 2.5 kg", "+1 rep".
        var up: String?
        var artwork: ExerciseArtwork?
        /// Las series de trabajo.
        var sets: Int = 0
        /// Lo que toca hoy en cada serie: "6 reps · 100 kg", "45 s", "10 reps · elige peso".
        var target: String = ""
        /// "La última vez 97.5 kg · 6 reps". Nil: primera vez.
        var last: String? = nil
    }

    let routine: Routine
    let now: Date
    let history: TrainingHistory
    let plan: Planner.Plan
    let last: Workout?
    /// De quién es cada día (Días de la rutina v1).
    let days: RoutineDays

    init(routine: Routine, routines: [Routine], workouts: [Workout], now: Date) {
        self.routine = routine
        self.now = now
        let finished = workouts.filter { $0.endedAt != nil && $0.startedAt < now }
        history = TrainingHistory(workouts: finished)
        plan = Planner.plan(for: routine, history: history, now: now)
        last = history.workouts.last { $0.routineKey == routine.key }
        days = RoutineDays(others: routines.filter { $0.key != routine.key }.map {
            RoutineDays.Other(key: $0.key, name: $0.localizedName, type: $0.trainingType, weekdays: $0.weekdays)
        }, selected: routine.weekdays)
    }

    /// "Pierna", "Tirón", "Full": la primera palabra de otra rutina bajo su día (hasta 6 letras; más largas, 5 y punto).
    static func shortName(_ name: String) -> String {
        let word = name.split(separator: " ").first.map(String.init) ?? name
        return word.count > 6 ? String(word.prefix(5)) + "." : word
    }

    /// "6 ejercicios", "55 min" y el día ("Jueves", "Martes y sábado", "Sin día").
    var chips: [String] {
        let weekdays = routine.weekdays
        let day: String
        if weekdays.isEmpty {
            day = routine.trainingType == .rapido ? String(localized: "Cuando quieras") : String(localized: "Sin día")
        } else if weekdays.count == 1, let only = weekdays.first {
            day = RoutineDays.dayName(only)
        } else {
            day = RoutineDays.value(weekdays)
        }
        return [String(localized: "\(routine.sortedItems.count) ejercicios"), String(localized: "\(routine.estimatedMinutes) min"), day]
    }

    /// Los mismos datos para VoiceOver, con los nombres de los días en lugar de sus iniciales.
    var spokenChips: [String] {
        routine.weekdays.count < 3 ? chips : Array(chips.dropLast()) + [RoutineDays.spoken(routine.weekdays)]
    }

    // MARK: Ejercicios

    var rows: [Row] {
        zip(plan.exercises, plan.routineItems).enumerated().map { index, pair in
            let (exercise, item) = pair
            let info = item.info
            var detail = Self.prescription(exercise, info: info)
            if exercise.supersetGroup != nil { detail += " · " + String(localized: "superserie") }
            return Row(id: item.id, key: exercise.exerciseID, number: index + 1, name: exercise.name, detail: detail,
                       up: Self.up(info.proposal), artwork: exercise.artwork,
                       sets: exercise.sets.filter(\.kind.isWorking).count,
                       target: Self.target(exercise, info: info), last: Self.lastTime(info))
        }
    }

    static func dotKind(_ kind: SetKind) -> SetDot.Kind {
        switch kind {
        case .warmup: .warmup
        case .drop: .drop
        case .failure, .amrap: .failure
        case .unilateral: .perSide
        case .timed: .timed
        default: .normal
        }
    }

    /// "4 × 6 · 100 kg" (o "3 × 45 s", "3 × 10 · peso corporal"): la próxima sesión, de `Planner`.
    static func prescription(_ exercise: SessionExercise, info: ExerciseInfo?) -> String {
        let working = exercise.sets.filter(\.kind.isWorking)
        guard let first = working.first else { return "" }
        if first.kind.isTimed {
            return String(localized: "\(working.count) × \(SessionText.seconds(first.seconds ?? 0))")
        }
        // Sin peso todavía (una rutina nueva o la sugerida): "elige peso", no "0 kg".
        if first.weight == 0, !(info?.isBodyweight ?? false) {
            return String(localized: "\(working.count) × \(first.reps ?? 0) · elige peso", comment: "Detalle de rutina: sin peso todavía")
        }
        return String(localized: "\(working.count) × \(first.reps ?? 0) · \(mass(first, info: info))")
    }

    /// "100 kg", o "2× 34 kg" si se carga una mancuerna en cada mano.
    private static func mass(_ spec: SetSpec, info: ExerciseInfo?) -> String {
        if let info, info.isPair, spec.weight > 0, PairedDumbbells.shows(in: spec.kind, key: info.key) { return SessionText.pairMass(spec.weight) }
        return SessionText.mass(spec.weight, bodyweight: info?.isBodyweight ?? false)
    }

    /// Lo que toca en cada serie: "6 reps · 100 kg", "45 s", "10 reps · peso corporal", "10 reps · elige peso".
    static func target(_ exercise: SessionExercise, info: ExerciseInfo?) -> String {
        guard let first = exercise.sets.first(where: \.kind.isWorking) else { return "" }
        if first.kind.isTimed { return SessionText.seconds(first.seconds ?? 0) }
        let reps = String(localized: "\(first.reps ?? 0) reps")
        if first.weight == 0, !(info?.isBodyweight ?? false) {
            return String(localized: "\(reps) · elige peso", comment: "Detalle de rutina: 10 reps · elige peso")
        }
        return "\(reps) · \(mass(first, info: info))"
    }

    /// "La última vez 97.5 kg · 6 reps". Nil: primera vez.
    static func lastTime(_ info: ExerciseInfo?) -> String? {
        // Por tiempo (T1-B): "La última vez 45 s".
        if let seconds = info?.lastSeconds { return String(localized: "La última vez \(SessionText.seconds(seconds))") }
        guard let info, let last = info.lastTime else { return nil }
        let text = SessionText.load(weight: last.weight, reps: last.reps, pair: info.isPair, bodyweight: info.isBodyweight)
        return String(localized: "La última vez \(text)", comment: "Detalle de rutina: La última vez 97.5 kg · 6 reps")
    }

    /// Lo que sube la próxima vez: "sube 2.5 kg" o "+1 rep". Nil si se queda.
    static func up(_ proposal: ProgressionProposal?) -> String? {
        guard let proposal else { return nil }
        switch proposal.change {
        // Con su unidad (un número dice de qué es): "sube 2.5 kg". La llave del catálogo es la misma ("sube %@").
        case .increase: return String(localized: "sube \(MassText.string(proposal.delta))", comment: "Detalle de rutina: sube 2.5 kg")
        case .addReps: return String(localized: "+1 rep", comment: "Detalle de rutina: una rep más la próxima vez")
        case .hold, .decrease: return nil
        }
    }

    // MARK: La última vez

    /// "52 min · 21 de 22 series · 2 récords".
    var lastLine: AttributedString {
        guard let last else { return AttributedString() }
        let minutes = Int(TrainingWeekData.minutes(of: last))
        let done = last.sortedSets.filter { $0.kind.isWorking }.count
        let planned = routine.workingSetCount
        let sets = planned > 0 && done < planned ? String(localized: "\(done) de \(planned) series") : String(localized: "\(done) series")
        var line = AttributedString("\(String(localized: "\(minutes) min")) · \(sets)")
        let records = recordCount(last)
        if records > 0 {
            var tail = AttributedString(" · " + (records == 1 ? String(localized: "1 récord") : String(localized: "\(records) récords")))
            // Se nota por el blanco, no por el color de la rutina.
            tail.foregroundColor = CenitColor.label
            tail.font = CenitTextStyle.meta.font.weight(.semibold)
            line += tail
        }
        return line
    }

    /// Ejercicios con récord esa vez, contra lo de antes.
    private func recordCount(_ workout: Workout) -> Int {
        var book = TrainingHistory(workouts: history.workouts.filter { $0.startedAt < workout.startedAt }).recordBook()
        var exercises: Set<String> = []
        for set in workout.sortedSets where set.kind.countsForRecords {
            guard let key = set.exercise?.key else { continue }
            for performance in [set.performance] + set.dropSegments where !book.register(performance, exerciseID: key).isEmpty {
                exercises.insert(key)
            }
        }
        return exercises.count
    }

    /// Las últimas seis veces de la rutina, una barrita cada una: lo que levantaste (peso × reps) contra la mayor.
    var lastBars: [Double] {
        let recent = history.workouts.filter { $0.routineKey == routine.key }.suffix(6)
        let volumes = recent.map { workout in
            workout.sortedSets.filter { $0.kind.isWorking }.reduce(0.0) { $0 + max($1.weight, 1) * Double(max($1.reps, 1)) * PairedLoad.factor($1.exercise?.key ?? "") }
        }
        let top = volumes.max() ?? 0
        guard top > 0 else { return [] }
        return volumes.map { $0 / top }
    }
}

/// La ficha que se abre desde el detalle: el ejercicio y su número en la rutina.
struct RoutineFicha: Identifiable, Hashable {
    var key: String
    var number: Int
    var id: PersistentIdentifier
}
