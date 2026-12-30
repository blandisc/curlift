import SwiftUI
import CenitCore
import CenitDesign

/// Fin v3: el resumen al terminar una sesión (completa o terminada antes).
///
/// El modo `.past` (sesión pasada desde el Historial) cambia la cabecera (atrás, fecha completa y ···) y el botón de abajo
/// ("Repetir esta sesión"); el menú ··· y sus acciones viven en `PastSessionView` (Features/Historial).
struct FinView: View {
    enum Mode: Hashable {
        /// Recién terminada: fecha y compartir arriba, "Guardar" abajo.
        case justFinished
        /// Abierta desde el Historial: atrás, fecha completa y ··· arriba; "Repetir esta sesión" abajo.
        case past
    }

    let summary: WorkoutSummary
    var routineKey: String = ""
    var mode: Mode = .justFinished
    var effort: EffortLevel?
    /// El pulso de la sesión (un pico y un valle por serie), de Salud.
    var trace: [Double]
    /// % del tiempo en cada zona. Nil: sin zonas de Salud (antes de iOS 27) o sin pulso; no se dibuja la barra.
    var zones: [Double]?
    /// Ejercicios con lastre sobre el peso corporal ("+10 × 8").
    var bodyweightIDs: Set<String> = []
    var pairIDs: Set<String> = []
    /// Los ejercicios (por lugar) con series que contó el reloj: el relojito va antes de su mejor serie (Sesión pasada).
    var watchSlots: Set<String> = []
    /// La frase del resumen (plantilla o Foundation Models, `CenitInsights`): bajo el título, en gris, siempre completa
    /// (Agregados v1), y en el texto de Compartir.
    var insight: String? = nil
    /// "Levantaste 8 % más que la vez pasada.": con récords, la frase se cambia por la lista y esta comparación sola.
    var comparison: String? = nil
    var previousVolume: Double? = nil
    /// Los Training Max que subieron al cerrar el ciclo en esta sesión: un récord más, con la escalera (Agregados v1).
    var trainingMax: [FinTrainingMax] = []
    /// La nota de la sesión. Con `onNote`, la sección "Nota" se escribe ahí mismo.
    var note: String = ""
    /// La nota «solo de hoy» de cada ejercicio (por lugar), bajo su nombre en «Lo que hiciste».
    var exerciseNotes: [String: String] = [:]
    var onEffort: (EffortLevel) -> Void
    var onNote: ((String) -> Void)? = nil
    var onSave: () -> Void
    /// La corrección se ofrece aparte. Continuar conserva lo registrado.
    var onContinue: (() -> Void)? = nil
    var extraSetExercise: String? = nil
    var onUndoFinalSet: () -> Void = {}
    @State private var choosingContinuation = false
    var onBack: () -> Void = {}
    var onMenu: () -> Void = {}
    var onRepeat: () -> Void = {}
    /// En el Historial lado a lado (tamaño regular) la sesión pasada no lleva "Atrás": la lista sigue a la izquierda.
    var showsBack = true
    /// Sesión libre: "Guardar como rutina" con el nombre elegido. Nil: no se ofrece.
    var onSaveAsRoutine: ((String) -> Void)? = nil
    /// El nombre de la rutina ya guardada desde esta sesión libre.
    var savedRoutineName: String? = nil
    /// El nombre que se propone al guardar como rutina.
    var suggestedRoutineName: String = ""
    /// "Se guarda en Salud" solo si de verdad se guarda (Salud conectada).
    var savesToHealth: Bool = HealthServices.savesEffort
    /// La primera sesión en Cénit (onboarding): el sol vuelve a su arco arriba de la portada y, si Apple Salud no se ha
    /// pedido, «Guardar en Apple Salud» con su interruptor.
    var firstSession: Bool = false
    /// Ofrecer «Guardar en Apple Salud» (primera sesión y Salud sin pedir).
    var offersHealth: Bool = false

    /// El ancho del resumen en tamaño regular (iPad, iPhone Duo abierto).
    static let regularWidth: CGFloat = CenitWidth.reading
    /// Un ejercicio que no se hizo se ve atenuado: 0.45.
    static let undoneOpacity: Double = 0.45
    /// La columna de la mejor serie ("100 × 6"), para que los puntos queden alineados.
    private static let bestColumn: CGFloat = 72

    /// El punto de la curva de pulso que tocaste (nil: el pico de la sesión).
    @State private var pulsePoint: Int?
    @State private var sharing = false
    @State private var namingRoutine = false
    @State private var routineName = ""
    /// Lo de abajo de la portada llega en orden (los récords uno por uno, las cifras rodando). Recién terminado y sin
    /// Reducir movimiento empieza en falso; en la Sesión pasada todo está puesto.
    @State private var arrived = false
    /// Un toque ligero por cada récord que entra.
    @State private var recordTicks = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Los récords entran después del zoom de la portada (500 ms), separados 60 ms.
    static let recordsStart: Double = 0.5
    static let recordsStagger: Double = 0.06
    /// Lo que suben al entrar.
    static let recordRise: CGFloat = 8

    /// Lo de abajo de la portada ya está (o no hace falta esperar).
    private var settled: Bool { arrived || mode == .past || reduceMotion }

    @Environment(\.horizontalSizeClass) private var sizeClass
    /// Acostado, la misma columna a todo el ancho; parado con el Duo abierto, el ancho de lectura.
    @Environment(\.cenitLandscape) private var landscape
    private var columnWidth: CGFloat { sizeClass == .regular && !landscape ? Self.regularWidth : .infinity }

    @ViewBuilder private var headColumn: some View {
        // (segunda pasada): la foto es una franja corta con el titular; debajo, una sola tarjeta con los récords (o la
        // frase) y las cifras, sobre fondo liso para que se lean.
        cover
        summaryCard
        if !trainingMax.isEmpty { records }
        if offersHealth && mode == .justFinished { FinHealthRow(metrics: summary.health) }
    }

    @ViewBuilder private var detailColumn: some View {
        // Las secciones como en Entrenar, con su raya, su ícono y 40 entre una y otra.
        VStack(alignment: .leading, spacing: CenitSpacing.block) {
            exercises
            effortSection
            if let onNote { FinNoteSection(note: note, onNote: onNote) }
            // Sin pulso de Salud (sin permiso o sin reloj) no hay sección de pulso.
            if summary.health?.peakHeartRate != nil { pulse }
        }
        if onSaveAsRoutine != nil { saveAsRoutineRow }
        // Recién terminada, "Guardar" va fijo abajo (como "Hecha" en la sesión); en la pasada, "Repetir" al final.
        if mode == .past { bottomButton }
        Color.clear.frame(height: 0).id("fondo")
    }
    @Environment(\.trainingType) private var type
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            summaryScroll
            if mode == .justFinished {
                // El resumen se desplaza hasta el pie. Los dos comparten el fondo de pantalla.
                bottomButton
                    .padding(.horizontal, CenitSpacing.screenMargin)
                    .padding(.bottom, CenitSpacing.item)
                    .frame(maxWidth: columnWidth)
                    .frame(maxWidth: .infinity)
            }
        }
        .cenitBalancedEdges()
        .cenitSessionBackground(.summary, onPage: mode == .past)
        .foregroundStyle(CenitColor.label)
        .sheet(isPresented: $sharing) {
            ShareSessionSheet(summary: summary, routineKey: routineKey,
                              comparison: comparison, previousVolume: previousVolume,
                              bodyweightIDs: bodyweightIDs, pairIDs: pairIDs)
                .trainingType(type)
        }
        .alert(Text("Guardar como rutina"), isPresented: $namingRoutine) {
            TextField(text: $routineName, prompt: Text("Nombre de la rutina")) { Text("Nombre de la rutina") }
            Button("Guardar la rutina") { onSaveAsRoutine?(routineName) }
            Button("Ahora no", role: .cancel) {}
        } message: {
            Text("Con los ejercicios y las series de hoy")
        }
        .onAppear {
            // `-cenitScreen compartir`: el Fin con la hoja de compartir abierta.
            if mode == .justFinished, DemoScreen.fromLaunchArguments() == .compartir { sharing = true }
            arrive()
        }
        // Éxito al llegar a la portada y un toque ligero por cada récord que entra.
        .sensoryFeedback(.success, trigger: arrived) { _, new in new && mode == .justFinished }
        .sensoryFeedback(.impact(weight: .light), trigger: recordTicks)
    }

    private var summaryScroll: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: CenitSpacing.stack) { headColumn; detailColumn }
                    .padding(.horizontal, CenitSpacing.screenMargin)
                    .frame(maxWidth: columnWidth)
                // Sin barra de arriba, la portada lleva el aire de la orilla también arriba.
                .padding(.top, mode == .justFinished ? CenitSpacing.screenMargin : 0)
                .padding(.bottom, CenitSpacing.screenBottom)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            // La fecha y Compartir quedan fijas bajo la hora: al desplazar, el resumen pasa por debajo con el borde suave
            // del sistema (nunca se mete bajo el reloj).
            .safeAreaBar(edge: .top, spacing: 0) {
                // Recién terminada, la fecha va dentro de la portada; la barra fija queda para la pasada, con Atrás y ···.
                if mode == .past { header
                    // Barra fija: crece hasta AX1 (con letra enorme se comía la pantalla).
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .padding(.horizontal, CenitSpacing.screenMargin)
                    // El aire de la orilla también arriba (barra fija de arriba).
                    .padding(.top, CenitSpacing.screenMargin)
                    .padding(.bottom, CenitSpacing.group)
                    .frame(maxWidth: columnWidth)
                    .frame(maxWidth: .infinity)
                }
            }
            .clipped()
            .modifier(CenitSheetFade(amount: mode == .justFinished ? 1 : 0, bottom: true))
            .task { if DemoClock.scrollTarget == "fondo" { proxy.scrollTo("fondo", anchor: .bottom) } }
        }
    }

    /// La portada ya llegó con el zoom; los récords entran uno por uno y las cifras ruedan hasta su valor.
    private func arrive() {
        guard mode == .justFinished, !arrived else { return }
        guard !reduceMotion else { arrived = true; return }
        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { arrived = true }
        let count = summary.highlights.count
        guard count > 0 else { return }
        Task {
            try? await Task.sleep(for: .seconds(Self.recordsStart))
            for _ in 0..<count {
                recordTicks += 1
                try? await Task.sleep(for: .seconds(Self.recordsStagger))
            }
        }
    }

    // MARK: Portada

    /// La portada (franja corta desde el 14 dic 2026): la imagen de la rutina con "Hecho" en menta, el nombre en grande y la
    /// fecha. Lo que se lee (récords, frase, cifras) va abajo, en `summaryCard`.
    private var cover: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            headlineText
                .cenitFont(.supporting, weight: .semibold)
                .accessibilityLabel(Text(headline))
            Text(summary.routineName)
                .cenitFont(.screenTitle)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            // La fecha corta en su renglón, en blanco tenue sobre la foto (en el renglón de "Hecho" se perdía).
            if mode == .justFinished {
                Text(FinText.shortDateLine(summary))
                    .cenitFont(.meta, numeric: true)
                    .foregroundStyle(CenitColor.onImageLabel.opacity(CenitAlpha.secondary))
            }
        }
        .foregroundStyle(CenitColor.onImageLabel)
        .padding(CenitSpacing.cardPadding)
        .frame(maxWidth: .infinity, minHeight: Self.coverHeight, alignment: .bottomLeading)
        .background {
            Image(RoutineArt.hero(type)).resizable().scaledToFill()
                .accessibilityHidden(true)
            LinearGradient(stops: [
                .init(color: CenitColor.Hero.scrim.color.opacity(0), location: 0),
                .init(color: CenitColor.Hero.scrim.color.opacity(CenitAlpha.scrimSoft), location: 0.5),
                .init(color: CenitColor.Hero.scrim.color, location: 1),
            ], startPoint: .top, endPoint: .bottom)
        }
        .cenitClip(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .environment(\.colorScheme, .dark)
    }

    /// La franja de la foto: el titular y el nombre en dos renglones, sin espacio de sobra.
    static let coverHeight: CGFloat = 136

    // MARK: Resumen

    /// Una sola tarjeta: los récords (con su momento dorado) o la frase del resumen, la comparación con la vez pasada y
    /// las cuatro cifras, separados por una raya fina.
    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.cardPadding) {
            if listsRecords {
                recordList
            } else if let insight, !insight.isEmpty {
                FinInsight(text: insight)
            }
            if listsRecords, let comparison = FinText.trimmedSentence(comparison) {
                HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.item) {
                    // La comparación con la vez pasada es progreso: lila, como «sube 2 kg».
                    Image(systemName: "chart.line.uptrend.xyaxis").cenitIcon(.chevron)
                        .foregroundStyle(CenitColor.Progress.strong.color)
                        .accessibilityHidden(true)
                    Text(SessionText.keepingUnits(comparison)).cenitText(.meta).fixedSize(horizontal: false, vertical: true)
                }
            }
            if listsRecords || !(insight ?? "").isEmpty { CenitSeparator() }
            figures
        }
        .padding(CenitSpacing.cardPadding)
        .cenitRaisedCard()
    }

    /// Los récords: una cabecera dorada que celebra (el trofeo en su círculo y "2 récords nuevos") y un renglón por récord
    /// con la figura, el nombre y la marca. Entran uno por uno.
    private var recordList: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            HStack(spacing: CenitSpacing.item) {
                Image(systemName: "trophy.fill").cenitIcon(.chevron)
                    .foregroundStyle(CenitColor.Topic.record)
                    .frame(width: FinRecordRow.figure, height: FinRecordRow.figure)
                    .background(CenitColor.Topic.record.opacity(Self.recordGlow), in: Circle())
                    .symbolEffect(.bounce, value: settled)
                    .accessibilityHidden(true)
                Text("\(summary.highlights.count) récords nuevos")
                    .cenitFont(.supporting, weight: .semibold, numeric: true)
                    .foregroundStyle(CenitColor.Topic.record)
            }
            // El grupo se adapta como unidad. Una marca larga nunca cambia solo su fila.
            if typeSize.isAccessibilitySize {
                recordRows(stacked: true)
            } else {
                ViewThatFits(in: .horizontal) {
                    recordRows(stacked: false)
                    recordRows(stacked: true)
                }
            }
        }
    }

    private func recordRows(stacked: Bool) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            ForEach(Array(summary.highlights.enumerated()), id: \.offset) { index, record in
                FinRecordRow(record: record, bodyweight: bodyweightIDs.contains(record.exerciseID), pair: pairIDs.contains(record.exerciseID), stacked: stacked)
                    .opacity(settled ? 1 : 0)
                    .offset(y: settled ? 0 : Self.recordRise)
                    .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)
                        .delay(Self.recordsStart + Self.recordsStagger * Double(index)), value: settled)
            }
        }
    }

    /// El tinte dorado del círculo del trofeo.
    static let recordGlow: Double = 0.18

    // MARK: Guardar como rutina

    /// Sesión libre: la misma fila de acción de las hojas (`ActionRow`), antes de "Guardar".
    @ViewBuilder
    private var saveAsRoutineRow: some View {
        if let savedRoutineName {
            ActionRowLabel(systemImage: "checkmark", title: Text("Guardada como rutina"), subtitle: Text(savedRoutineName))
                .accessibilityElement(children: .combine)
        } else {
            ActionRow(systemImage: "square.and.arrow.down", title: Text("Guardar como rutina"),
                      subtitle: Text("Para repetir lo que hiciste hoy")) {
                routineName = suggestedRoutineName
                namingRoutine = true
            }
        }
    }

    // MARK: Cabecera

    @ViewBuilder
    private var header: some View {
        switch mode {
        case .justFinished:
            // La fecha vive en la portada.
            EmptyView()
        case .past:
            HStack(spacing: CenitSpacing.item) {
                if showsBack {
                    RoundIconButton(Text("Atrás"), systemImage: "chevron.left", action: onBack)
                } else {
                    Color.clear.frame(width: CenitButtonHeight.round, height: CenitButtonHeight.round).accessibilityHidden(true)
                }
                // Sin lugar, el día y el mes cortos: «Mar 22 dic · 9:31 a 10:27» en vez de dejar la hora sola abajo.
                ViewThatFits(in: .horizontal) {
                    Text(FinText.dateLine(summary, full: true))
                    Text(FinText.dateLine(summary, full: true, short: true))
                }
                    .cenitText(.supporting, numeric: true)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                RoundIconButton(Text("Opciones de la sesión"), systemImage: "ellipsis", action: onMenu)
            }
        }
    }

    private var headline: String { FinText.headline(summary) }

    /// Con récords, van en lista (también terminada antes: la frase repetía "14 de 19", que ya dicen las cifras).
    private var listsRecords: Bool { !summary.highlights.isEmpty }

    /// "Hecho" en menta (los récords van en su lista, debajo). Terminada antes, el titular de siempre en blanco.
    private var headlineText: Text {
        guard !summary.endedEarly else { return Text(headline).foregroundStyle(CenitColor.label) }
        return Text("Hecho").foregroundStyle(CenitColor.Progress.week.color)
    }

    // MARK: Cifras

    /// Las cifras: las cuatro iguales en una cuadrícula de 2 × 2, cada una con su ícono gris, su nombre y su número en
    /// redondas; con letra de accesibilidad, una debajo de otra.
    private var figures: some View {
        let minutes = Int((summary.duration / 60).rounded())
        let cells: [(icon: String, label: String, value: String, unit: String?)] = [
            ("clock", String(localized: "Duración"), minutes.formatted(), String(localized: "min")),
            ("square.stack.3d.up", String(localized: "Series"), summary.workingSetsDone.formatted(),
             summary.endedEarly ? String(localized: "de \(summary.workingSetsPlanned)") : nil),
            ("flame", String(localized: "Activas", comment: "Fin: kilocalorías activas de Salud"),
             Self.figure(summary.health?.activeKilocalories, mode: mode), String(localized: "kcal")),
            ("heart", String(localized: "Pulso promedio"), Self.figure(summary.health?.averageHeartRate, mode: mode),
             String(localized: "lpm")),
        ]
        let columns = typeSize.isAccessibilitySize
            ? [GridItem(.flexible(), alignment: .leading)]
            : [GridItem(.flexible(), spacing: CenitSpacing.group, alignment: .leading),
               GridItem(.flexible(), alignment: .leading)]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: CenitSpacing.cardPadding) {
            ForEach(cells, id: \.icon) { cell in
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    // Sin ícono delante: el nombre y el número empiezan en la misma orilla.
                    Text(cell.label).cenitText(.meta).fixedSize(horizontal: false, vertical: true)
                    HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                        // La duración rueda hasta su valor al llegar al Fin (en la Sesión pasada, ya puesta).
                        if cell.icon == "clock", mode == .justFinished {
                            CenitCountUp(Double(minutes)) { Int($0.rounded()).formatted() }.cenitFont(.dataNumber)
                        } else {
                            Text(verbatim: cell.value).cenitFont(.dataNumber)
                        }
                        if let unit = cell.unit { Text(unit).cenitText(.meta) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(cell.label): \(cell.value) \(cell.unit ?? "")"))
            }
        }
    }


    /// Una cifra de Salud. Sin dato de Salud (sin permiso, sin reloj, todavía leyendo, o una sesión sembrada o importada)
    /// dice "–" en vez de 0.
    nonisolated static func figure(_ value: Double?, mode: Mode) -> String {
        guard let value else { return String(localized: "–", comment: "Sin dato de Salud") }
        return value.formatted(.number.precision(.fractionLength(0)))
    }

    // MARK: Récords

    private var records: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            ForEach(Array(trainingMax.enumerated()), id: \.offset) { index, row in
                TrainingMaxRow(title: Text("Sube tu Training Max"), detail: Text(SessionText.keepingUnits(FinText.trainingMaxDetail(row))),
                               change: Text(FinText.trainingMaxChange(row.update)))
                    .cenitListRow()
                    .padding(.horizontal, CenitSpacing.inline)
                    .overlay(alignment: .top) { if index > 0 { separator } }
            }
        }
    }

    // MARK: Lo que hiciste

    private var exercises: some View {
        CenitSection(Text("Lo que hiciste"), icon: "list.bullet") {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(summary.exercises.enumerated()), id: \.offset) { index, exercise in
                let working = exercise.sets.filter(\.kind.isWorking)
                let stacked = typeSize >= .xxLarge || working.count > 4
                let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.item))
                                     : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
                layout {
                    // El récord vive en su ejercicio, con una estrella y su marca en ámbar; sin tarjetas.
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        HStack(spacing: CenitSpacing.inline) {
                            Text(exercise.name).cenitFont(.bodyText).cenitExerciseName()
                            if exercise.hasRecord {
                                Image(systemName: "star.fill").cenitIcon(.chevron).foregroundStyle(CenitColor.Topic.record)
                            }
                        }
                        // Lo que anotaste hoy de este ejercicio, completo (lo que escribiste se lee entero).
                        if let note = exerciseNotes[exercise.slot], !note.isEmpty {
                            Text(note).cenitText(.meta).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    SessionDotRows(count: working.count) { index in
                        let set = working[index]
                        SetDot(set.status == .done ? .done : .pending, isRecord: set.isRecord, size: .small)
                    }
                    HStack(spacing: WatchCountedGlyph.spacing) {
                        if watchSlots.contains(exercise.slot) { WatchCountedGlyph() }
                        Text(SessionText.keepingUnits(FinText.best(exercise, bodyweight: bodyweightIDs.contains(exercise.exerciseID), pair: pairIDs.contains(exercise.exerciseID))))
                    }
                    // El color va antes del rol de letra para que gane el ámbar del récord.
                    .foregroundStyle(exercise.hasRecord ? AnyShapeStyle(CenitColor.Topic.record) : AnyShapeStyle(CenitColor.secondaryLabel))
                    .cenitText(.supporting, numeric: true)
                    .frame(minWidth: Self.bestColumn, alignment: stacked ? .leading : .trailing)
                }
                .cenitListRow()
                .padding(.horizontal, CenitSpacing.rowInset)
                .opacity(exercise.isUndone ? Self.undoneOpacity : 1)
                .overlay(alignment: .top) { if index > 0 { separator.padding(.horizontal, CenitSpacing.rowInset) } }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text(FinText.exerciseAccessibility(exercise, bodyweight: bodyweightIDs.contains(exercise.exerciseID),
                                                                       pair: pairIDs.contains(exercise.exerciseID),
                                                                       watch: watchSlots.contains(exercise.slot),
                                                                       note: exerciseNotes[exercise.slot])))
            }
          }
          .padding(.vertical, CenitSpacing.inline)
          .cenitRaisedCard()
        }
    }

    // MARK: Esfuerzo

    private var effortSection: some View {
        let levels = EffortLevel.allCases
        return CenitSection(Text("¿Qué tan dura fue?"), icon: "gauge.with.dots.needle.67percent") {
          VStack(alignment: .leading, spacing: CenitSpacing.group) {
            Text("Toda la sesión · Opcional").cenitText(.supporting)
            EffortBars(labels: levels.map { Text(SessionText.effortName($0)) },
                       accessibilityLabels: levels.map { Text(SessionText.effortName($0)) },
                       selection: effort.flatMap { levels.firstIndex(of: $0) }) { onEffort(levels[$0]) }
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            if savesToHealth {
                Label { Text("Se guarda en Salud con el entrenamiento") } icon: { Image(systemName: "heart.fill") }
                    .labelStyle(FinHeadlineLabelStyle(spacing: CenitSpacing.inline))
                    .cenitText(.meta)
            }
          }
          .padding(CenitSpacing.cardPadding)
          .cenitRaisedCard()
        } trailing: {
            if let watch = summary.health?.estimatedEffortScore {
                // Un número dice de qué es: el esfuerzo que estimó el reloj va sobre 10.
                Text("Reloj: \(watch) de 10").cenitText(.meta, numeric: true)
            }
        }
    }

    // MARK: Pulso

    private var pulse: some View {
        CenitSection(Text("Pulso"), icon: "heart") {
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                PulseTrace(values: trace, accessibilityLabel: Text("Un pico de pulso por serie"), selection: $pulsePoint)
                if let zones { ZoneBar(fractions: zones, accessibilityLabel: Text("Tiempo en cada zona de pulso, de la 1 a la 5")) }
            }
            .padding(CenitSpacing.cardPadding)
            .cenitRaisedCard()
        } trailing: {
            // Al tocar la curva, lo que dice ese punto en lugar del pico.
            if let point = pulsePoint, trace.indices.contains(point) {
                Text(verbatim: SessionText.keepingUnits(Self.pulseReadout(point, value: trace[point])))
                    .cenitText(.meta, numeric: true)
                    .contentTransition(.numericText(value: trace[point]))
            } else {
                TrainingSummaryText(String(localized: "pico \(Int(summary.health?.peakHeartRate ?? 0)) · \(MassText.volume(summary.tonnes * 1000)) levantadas"))
                    .cenitText(.meta, numeric: true)
            }
        }
    }

    /// La traza es el pulso al empezar y, por cada serie, su pico y el valle del descanso que sigue: "Serie 3 · 152 lpm",
    /// "Descanso tras la 3 · 108 lpm", "Al empezar · 96 lpm".
    static func pulseReadout(_ index: Int, value: Double) -> String {
        let bpm = Int(value.rounded())
        if index == 0 { return String(localized: "Al empezar · \(bpm) lpm", comment: "Pulso del resumen al tocar el primer punto") }
        let set = (index + 1) / 2
        return index.isMultiple(of: 2)
            ? String(localized: "Descanso tras la \(set) · \(bpm) lpm", comment: "Pulso del resumen al tocar un valle: Descanso tras la 3 · 108 lpm")
            : String(localized: "Serie \(set) · \(bpm) lpm", comment: "Pulso del resumen al tocar un pico: Serie 3 · 152 lpm")
    }

    // MARK: Botón

    @ViewBuilder
    private var bottomButton: some View {
        switch mode {
        case .justFinished:
            HStack(alignment: .top, spacing: CenitSpacing.item) {
                // «Seguir entrenando» va en la columna de «Guardar»: centrado con él, no con todo el renglón.
                VStack(spacing: CenitSpacing.item) {
                    CapsuleButton("Guardar", size: .primary, fullWidth: true, action: onSave)
                    // Si terminaste por error (o la última serie la marcó el reloj), un error no te cierra la sesión.
                    if let onContinue {
                        // Un texto callado, no otra cápsula ancha que compita con Guardar.
                        Button {
                            if extraSetExercise != nil { choosingContinuation = true }
                            else { onContinue() }
                        } label: {
                            Text("Seguir entrenando").cenitFont(.supporting, weight: .semibold)
                                .foregroundStyle(CenitColor.secondaryLabel)
                                .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.cenitPress)
                        .accessibilityHint(Text("Regresa a la sesión para corregir o agregar series"))
                        .confirmationDialog(Text("Seguir entrenando"), isPresented: $choosingContinuation,
                                            titleVisibility: .visible) {
                            if let name = extraSetExercise {
                                Button { onContinue() } label: { Text("Agregar serie a \(name)") }
                                Button(role: .destructive, action: onUndoFinalSet) { Text("Deshacer la última serie") }
                            }
                        }
                    }
                }
                Button { sharing = true } label: {
                    Label { Text("Compartir") } icon: { Image(systemName: "square.and.arrow.up") }
                }
                // Del mismo alto que Guardar (52), a su altura.
                .buttonStyle(.cenitRound(.large))
            }
            .padding(.top, CenitSpacing.item)
            // Barra fija: crece hasta AX1, como la de arriba.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        case .past:
            Text("Se repiten los ejercicios y pesos de esta sesión, aunque hayas cambiado la rutina.")
                .cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
            CapsuleButton(.primary, size: .primary, fullWidth: true, action: onRepeat) {
                Label("Repetir esta sesión", systemImage: "play.fill")
            }
            .padding(.top, CenitSpacing.item)
        }
    }

    // MARK: Piezas

    private var separator: some View {
        CenitSeparator()
    }
}

/// La frase del resumen bajo el título (Agregados v1): `.body` gris y siempre completa; si es larga, la portada crece. La
/// plantilla se pinta ya; el texto del modelo la reemplaza con un fundido.
struct FinInsight: View {
    let text: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(SessionText.keepingUnits(text))
            .cenitFont(.bodyText)
            .foregroundStyle(CenitColor.secondaryLabel)
            .fixedSize(horizontal: false, vertical: true)
            .contentTransition(.opacity)
            .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion), value: text)
    }
}

/// Un récord del Fin: la figura del ejercicio, su nombre y la marca en dorado («18 kg × 10»), un renglón por récord en vez
/// del párrafo corrido.
struct FinRecordRow: View {
    let record: RecordHighlight
    var bodyweight = false
    var pair = false
    var stacked = false
    @Environment(\.dynamicTypeSize) private var typeSize

    /// La figura del ejercicio, del alto de una fila compacta.
    static let figure: CGFloat = 32

    var body: some View {
        HStack(spacing: CenitSpacing.group) {
            ZStack {
                Circle().fill(CenitColor.fill)
                if let artwork = Figures.of(record.exerciseID) {
                    ExerciseArtworkSilhouette(artwork, framing: .open, color: CenitColor.secondaryLabel).padding(CenitSpacing.inline)
                } else {
                    Image(systemName: "trophy.fill").cenitIcon(.chevron).foregroundStyle(CenitColor.Topic.record)
                }
            }
            .frame(width: Self.figure, height: Self.figure)
            .accessibilityHidden(true)
            let fields = stacked || typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.line))
                : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
            fields {
                Text(record.name).cenitFont(.bodyText)
                    .fixedSize(horizontal: !stacked && !typeSize.isAccessibilitySize, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: SessionText.keepingUnits(Self.mark(record, bodyweight: bodyweight, pair: pair)))
                    .cenitFont(.bodyText, weight: .semibold, numeric: true)
                    .foregroundStyle(CenitColor.Topic.record)
                    .fixedSize(horizontal: !stacked && !typeSize.isAccessibilitySize, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(String(localized: "Récord")): \(record.name), \(Self.mark(record, bodyweight: bodyweight, pair: pair))"))
    }

    /// «18 kg · 10 reps», «2× 34 kg · 10 reps» (con lastre, «+10 kg · 8 reps»; solo reps con tu peso): como en la sesión.
    nonisolated static func mark(_ record: RecordHighlight, bodyweight: Bool, pair: Bool = false) -> String {
        SessionText.load(weight: record.performance.weight, reps: record.performance.reps, pair: pair, bodyweight: bodyweight)
    }
}

/// Icono y texto juntos, alineados al centro de la primera línea.
struct FinHeadlineLabelStyle: LabelStyle {
    var spacing: CGFloat = CenitSpacing.item

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: spacing) {
            configuration.icon.cenitFont(.meta, weight: .bold).accessibilityHidden(true)
            configuration.title
        }
    }
}

/// Un Training Max que subió al cerrar el ciclo en esta sesión, con el nombre del ejercicio.
struct FinTrainingMax: Hashable {
    var name: String
    var update: TrainingMaxUpdate

    /// Los que subieron (los que se quedaron no van en Récords: se ven en Programa), con el nombre de `names` o del
    /// catálogo.
    static func rows(_ updates: [TrainingMaxUpdate], names: (String) -> String?) -> [FinTrainingMax] {
        updates.filter { $0.change == .increase }.map { FinTrainingMax(name: names($0.exerciseKey) ?? $0.exerciseKey, update: $0) }
    }
}

/// Texto del Fin.
enum FinText {
    /// "Press banca · cerraste el ciclo con 9 reps en la AMRAP".
    static func trainingMaxDetail(_ row: FinTrainingMax) -> String {
        guard let amrap = row.update.amrap else { return row.name }
        return String(localized: "\(row.name) · cerraste el ciclo con \(amrap.reps) reps en la AMRAP",
                      comment: "Fin, Récords: el Training Max subió")
    }

    /// "140 → 145" (en la unidad que se muestra).
    static func trainingMaxChange(_ update: TrainingMaxUpdate) -> String {
        String(localized: "\(MassText.number(update.previous)) → \(MassText.number(update.trainingMax))",
               comment: "Training Max de antes y el nuevo")
    }

    /// "Jueves 22 · 9:41 a 10:37" o, en el modo pasada, "Jueves 22 de octubre · 9:41 a 10:37".
    static func dateLine(_ summary: WorkoutSummary, full: Bool, short: Bool = false) -> String {
        let dayStyle: Date.FormatStyle = short ? .dateTime.weekday(.abbreviated).day().month(.abbreviated) : full ? .dateTime.weekday(.wide).day().month(.wide) : .dateTime.weekday(.wide).day()
        let day = summary.startedAt.formatted(dayStyle).replacingOccurrences(of: ",", with: "").sentenceCased
        let time = Date.FormatStyle.dateTime.hour(.defaultDigits(amPM: .omitted)).minute()
        return String(localized: "\(day) · \(summary.startedAt.formatted(time)) a \(summary.endedAt.formatted(time))")
    }

    /// "Lunes 14 · 2:39" — el día y la hora de inicio; la duración ya está en las cifras.
    static func shortDateLine(_ summary: WorkoutSummary) -> String {
        let day = summary.startedAt.formatted(.dateTime.weekday(.wide).day()).replacingOccurrences(of: ",", with: "").sentenceCased
        let time = summary.startedAt.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
        return String(localized: "\(day) · \(time)", comment: "Fin: el día y la hora de inicio, Lunes 14 · 2:39")
    }

    /// Una frase suelta de la tarjeta sin su punto final, como los demás renglones; nil si viene vacía.
    static func trimmedSentence(_ text: String?) -> String? {
        guard var text = text?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    /// «100 kg · 6 reps», «2× 34 kg · 10 reps»: siempre con su unidad (regla «Peso y reps»).
    static func performance(_ p: SetPerformance, bodyweight: Bool, pair: Bool = false) -> String {
        SessionText.load(weight: p.weight, reps: p.reps, pair: pair, bodyweight: bodyweight)
    }

    /// La mejor serie del ejercicio, o "no hecho".
    static func best(_ exercise: ExerciseSummary, bodyweight: Bool, pair: Bool = false) -> String {
        if exercise.isUndone { return String(localized: "no hecho") }
        if let seconds = exercise.bestSeconds, exercise.best == nil { return SessionText.seconds(seconds) }
        guard let best = exercise.best else { return "" }
        // Unilateral (T4-B): "22 × 10 por lado".
        let matches = exercise.sets.filter { $0.status == .done && $0.kind.isWorking && $0.performance == best }
        if !matches.isEmpty, matches.allSatisfy({ $0.kind == .unilateral }) {
            // En empate, si ambas piernas alcanzaron la marca, no atribuirla solo a la primera.
            let sides = Set(matches.map { $0.side ?? .both })
            let side: SetSide = sides == [.left] ? .left : sides == [.right] ? .right : .both
            return SessionText.perSide(performance(best, bodyweight: bodyweight), side: side)
        }
        return performance(best, bodyweight: bodyweight, pair: pair && matches.first?.kind != .drop)
    }

    static func exerciseAccessibility(_ exercise: ExerciseSummary, bodyweight: Bool, pair: Bool = false, watch: Bool = false, note: String? = nil) -> String {
        var line = String(localized: "\(exercise.name): \(exercise.workingDone) de \(exercise.workingPlanned) series, \(best(exercise, bodyweight: bodyweight, pair: pair))")
        if watch { line = String(localized: "\(line), con series que contó tu reloj", comment: "VoiceOver de un ejercicio con series del reloj") }
        guard let note, !note.isEmpty else { return line }
        return String(localized: "\(line). Nota: \(note)", comment: "VoiceOver de un ejercicio con su nota de hoy")
    }

    @MainActor static func shareText(_ summary: WorkoutSummary, insight: String? = nil,
                          bodyweightIDs: Set<String> = [], pairIDs: Set<String> = []) -> String {
        WorkoutMessage(summary, comparison: insight, bodyweightIDs: bodyweightIDs, pairIDs: pairIDs).text
    }
}

// MARK: - Nota

/// "Nota": lo que la persona quiere recordar de esta sesión ("Me dolió el hombro en el press"). Se escribe en el Fin y se
/// corrige en la sesión pasada; se guarda al soltar el campo, al salir y si la app pasa a segundo plano.
struct FinNoteSection: View {
    let note: String
    let onNote: (String) -> Void

    @State private var text = ""
    @State private var loaded = false
    @FocusState private var focused: Bool
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        CenitSection(Text("Nota"), icon: "note.text") {
            TextField(text: $text, prompt: Text("Cómo te sentiste, qué cambiar la próxima vez"), axis: .vertical) {
                Text("Nota de la sesión")
            }
            .lineLimit(2...8)
            .cenitFont(.bodyText)
            .focused($focused)
            .padding(CenitSpacing.cardPadding)
            .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget, alignment: .topLeading)
            .cenitRaisedCard()
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
        } trailing: {
            if focused {
                Button("Listo") { focused = false }
                    .cenitFont(.meta, weight: .semibold)
                    .frame(minHeight: CenitButtonHeight.minTapTarget)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            text = note
        }
        .onChange(of: focused) { _, now in if !now { commit() } }
        .onChange(of: scenePhase) { _, phase in if phase != .active { commit() } }
        .onDisappear(perform: commit)
    }

    private func commit() {
        // Los que guardan no escriben si no cambió.
        guard loaded else { return }
        onNote(text)
    }
}
