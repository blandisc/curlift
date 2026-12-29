import SwiftUI

// el final (récords por nombre, esfuerzo con la corona, «Guardar en Salud») y elegir rutina (lista vertical con la corona,
// vista previa, «Libre» y su estado vacío). El mismo marco que las demás pantallas: el relleno de cada reloj y los botones
// dentro de la curva del cristal.

/// Un renglón de una lista del reloj: una rutina, «Libre» o un ejercicio.
public struct WatchPickRow: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var detail: String?
    /// Una etiqueta en el color del tipo («Hoy»).
    public var tag: String?
    /// El tipo del punto de color. Nil: sin punto («Libre», un ejercicio).
    public var type: TrainingType?

    public init(id: String, title: String, detail: String? = nil, tag: String? = nil, type: TrainingType? = nil) {
        self.id = id
        self.title = title
        self.detail = detail
        self.tag = tag
        self.type = type
    }
}

/// Una lista vertical que se recorre con la corona: rutinas o ejercicios (Libre). Vacía, dice por qué y ofrece
/// `emptyAction`.
public struct WatchPickList: View {
    public var title: String
    public var rows: [WatchPickRow]
    public var empty: (title: String, detail: String, action: String)?
    public var onSelect: (WatchPickRow) -> Void
    public var onEmptyAction: () -> Void
    /// Al fondo de la lista, tras un espacio grande, un enlace gris: «Terminar» en Libre (LIBRE-A) o, en Debug, «Depuración».
    public var footer: (title: String, action: () -> Void)?

    @Environment(\.watchScreenSize) private var screenSize
    /// La prueba del riel mide la primera pantalla de la lista (un `ScrollView` no se dibuja fuera de la pantalla real).
    @Environment(\.watchStaticList) private var staticList

    public init(title: String, rows: [WatchPickRow], empty: (title: String, detail: String, action: String)? = nil,
                onSelect: @escaping (WatchPickRow) -> Void = { _ in }, onEmptyAction: @escaping () -> Void = {},
                footer: (title: String, action: () -> Void)? = nil) {
        self.title = title
        self.rows = rows
        self.empty = empty
        self.onSelect = onSelect
        self.onEmptyAction = onEmptyAction
        self.footer = footer
    }

    private var leading: CGFloat { WatchMetrics.padding(for: screenSize, hasRail: false).leading }

    public var body: some View {
        let padding = WatchMetrics.padding(for: screenSize, hasRail: false)
        Group {
            if rows.isEmpty, let empty {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: WatchMetrics.gapS) {
                        header
                        Text(verbatim: empty.title)
                            .watchFont(.title)
                            .foregroundStyle(Color(watch: WatchMetrics.label))
                            .watchUncut(empty.title, lines: 2, minimumScale: CenitShrink.slight)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, WatchMetrics.gapS)
                        Text(verbatim: empty.detail)
                            .watchFont(.note)
                            .foregroundStyle(Color(watch: WatchMetrics.secondary))
                            .watchUncut(empty.detail, lines: 4)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .watchMeasured("texto")
                    .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
                    WatchActionBar(leading: leading) {
                        WatchPrimaryButton(empty.action, mark: false, action: onEmptyAction)
                    }
                    .layoutPriority(1)
                }
                .watchPagePadding(padding)
            } else if staticList {
                // Lo que se ve quieto, arriba: lo que pasa por la orilla al recorrer la lista es del sistema.
                // Con pie (LIBRE-A), lo último de la lista: la última fila y el pie.
                list(footer == nil ? rows.prefix(2) : rows.suffix(1)).watchPagePadding(padding)
            } else {
                ScrollView { list(rows[...]).watchPagePadding(padding) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { WatchBackground(glow: .none) }
    }

    private func list(_ rows: ArraySlice<WatchPickRow>) -> some View {
        // Si alguna fila lleva punto, las que no («Libre») le guardan su lugar: los nombres quedan alineados.
        let reservesDot = self.rows.contains { $0.type != nil }
        return VStack(alignment: .leading, spacing: WatchMetrics.listSpacing) {
            header.padding(.bottom, WatchMetrics.gapXS)
            ForEach(rows) { row in
                Button { onSelect(row) } label: {
                    WatchListRow(row.title, detail: row.detail, tag: row.tag, dot: row.type?.plateColor,
                                 reservesDot: reservesDot)
                }
                .buttonStyle(WatchTileStyle(minHeight: WatchMetrics.buttonHeight + WatchMetrics.gapL,
                                            radius: WatchMetrics.rowRadius))
            }
            if let footer {
                Button(action: footer.action) { Text(verbatim: footer.title) }
                    .buttonStyle(WatchLinkStyle())
                    .padding(.top, WatchMetrics.footerGap)
            }
        }
    }

    /// Como el título de la serie: en un renglón junto a la hora; si no cabe, debajo de ella, a todo lo ancho y hasta en dos
    /// renglones. Nunca se corta.
    private var header: some View {
        WatchClockTitle(title, role: .note, color: Color(watch: WatchMetrics.secondary), leading: leading)
    }
}

/// El final: lo hecho, los récords por nombre, el esfuerzo con la corona y «Guardar en Salud».
public struct WatchFinishContent {
    public var title: String
    public var stats: String
    /// «Press inclinado · 36 × 10».
    public var records: [(name: String, load: String)]
    /// Los cinco niveles de esfuerzo (de fácil a al límite) y el elegido (0 a 4).
    public var effortNames: [String]
    public var effort: Int
    public var primary: String
    /// Con iPhone, «No guardar…» bajo el botón (pregunta antes de descartar).
    public var link: String?
    /// El enlace en rojo solo si deshace; «Otra serie» (sin iPhone) sigue entrenando: en gris.
    public var linkIsDestructive: Bool
    public var rail: WatchRailMode
    /// El número héroe («42» y «min») y lo que va debajo en la pila («16» y «series»).
    public var minutes: String
    public var minutesUnit: String
    public var sets: String
    public var setsUnit: String
    /// VoiceOver del número: «42 minutos, 16 series».
    public var heroAccessibility: String?

    public init(title: String, stats: String, records: [(name: String, load: String)], effortNames: [String], effort: Int,
                primary: String, rail: WatchRailMode, minutes: String = "", minutesUnit: String = "", sets: String = "",
                setsUnit: String = "", heroAccessibility: String? = nil, link: String? = nil,
                linkIsDestructive: Bool = true) {
        self.title = title
        self.stats = stats
        self.records = records
        self.effortNames = effortNames
        self.effort = effort
        self.primary = primary
        self.rail = rail
        self.minutes = minutes
        self.minutesUnit = minutesUnit
        self.sets = sets
        self.setsUnit = setsUnit
        self.heroAccessibility = heroAccessibility
        self.link = link
        self.linkIsDestructive = linkIsDestructive
    }
}

/// El final, en la letra de entrenar: «Terminaste», los minutos en grande y, en la lectura, el récord y el esfuerzo con la
/// corona; «Guardar en Salud». El riel, lleno; en oro si hubo récord, con su brillo.
public struct WatchFinishScreen: View {
    public var content: WatchFinishContent
    @Binding public var crown: Double
    public var onSave: () -> Void
    public var onLink: () -> Void

    @Environment(\.watchScreenSize) private var screenSize
    @Environment(\.trainingType) private var type
    @Environment(\.isLuminanceReduced) private var reduced
    @ScaledMetric(relativeTo: .headline) private var readingScale: CGFloat = 100
    @ScaledMetric(relativeTo: .largeTitle) private var heroScale: CGFloat = 100

    public init(_ content: WatchFinishContent, crown: Binding<Double>, onSave: @escaping () -> Void = {},
                onLink: @escaping () -> Void = {}) {
        self.content = content
        _crown = crown
        self.onSave = onSave
        self.onLink = onLink
    }

    private var hasRecords: Bool { !content.records.isEmpty }
    /// El esfuerzo elegido (0 a 4). FINAL-A: `noEffort` (la corona sin girar) es nada: no se da por bueno un «Bien».
    private var level: Int { min(max(Int(crown.rounded()), Self.noEffort), content.effortNames.count - 1) }
    /// La corona antes de elegir.
    public static var noEffort: Int { -1 }
    private var readingSize: CGFloat { WatchMetrics.reading(for: screenSize) * readingScale / 100 }
    private var minScale: CGFloat { WatchMetrics.minimumScale(for: readingSize) }
    private var accent: Color { hasRecords ? Color(watch: WatchMetrics.record) : type.plateColor }
    private var recordColor: Color { Color(watch: WatchMetrics.record) }
    private var readingColor: Color { Color(watch: WatchMetrics.readingColor) }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Como en las pantallas de la sesión, solo lo de arriba compite por el alto; el botón queda fijo abajo.
            ViewThatFits(in: .vertical) {
                ForEach(WatchMetrics.heightSteps, id: \.self) { step in layout(scale: step, below: true) }
                // RECORD-A: en el reloj chico el récord se dice con lo que levantaste; el tiempo sube al título.
                if hasRecords { recordLayout }
                // Si no cabe, primero se va la palabra «Esfuerzo» (el récord se celebra diciendo cuál); si ni así (letra
                // grande en el de 42 mm), el récord. La letra no baja.
                layout(scale: WatchMetrics.heightSteps.last ?? 1, below: true, effortWord: false)
                layout(scale: WatchMetrics.heightSteps.last ?? 1, below: false)
                // Y al final, el número más chico y los aires más cortos (en el de 42 mm con el enlace abajo, el esfuerzo
                // quedaba bajo el botón).
                layout(scale: WatchMetrics.numberSteps.last ?? 1, below: false, effortWord: false, tight: true)
            }
            .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
            WatchActionBar(leading: WatchMetrics.padding(for: screenSize).leading, hasLink: content.link != nil && !reduced) {
                WatchPrimaryButton(content.primary, reduced: reduced, action: onSave)
            } link: {
                if let link = content.link {
                    // Descartar pregunta antes; en rojo, como lo que deshace.
                    Button(link, action: onLink).buttonStyle(WatchLinkStyle(destructive: content.linkIsDestructive))
                }
            }
            .layoutPriority(1)
        }
        .watchPagePadding(WatchMetrics.padding(for: screenSize))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .opacity(reduced ? WatchMetrics.reducedOpacity : 1)
        .background {
            if !reduced { WatchCrownMark(color: type.plateColor) }
        }
        .watchRail(content.rail, tone: hasRecords ? .record : .accent, glow: hasRecords ? .record : .accent)
        #if os(watchOS)
        .focusable()
        .digitalCrownRotation($crown, from: Double(Self.noEffort), through: Double(max(content.effortNames.count - 1, 0)), by: 1,
                              sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
        #endif
    }

    private func layout(scale: CGFloat, below showBelow: Bool, effortWord: Bool = true, tight: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            WatchClockTitle(content.title, role: .reading, color: accent, leading: WatchMetrics.padding(for: screenSize).leading,
                            lines: 1)
            hero(scale: scale)
                .padding(.top, tight ? WatchMetrics.gapS : WatchMetrics.gapM)
            if showBelow {
                below
                    .padding(.top, WatchMetrics.gapM)
            }
            effortRow(word: effortWord)
                .padding(.top, tight ? WatchMetrics.gapS : WatchMetrics.gapL)
        }
        .watchMeasured("texto")
    }

    /// RECORD-A: «42 min» en el título, el ejercicio del récord y «36 kg × 10 · +1 récord» (si no cabe, se va el «+1 récord», no la unidad); el esfuerzo abajo.
    private var recordLayout: some View {
        let more = content.records.count > 1 ? WatchText.moreRecords(content.records.count - 1) : nil
        return VStack(alignment: .leading, spacing: 0) {
            WatchClockTitle("\(content.minutes) \(content.minutesUnit)", role: .reading, color: Color(watch: WatchMetrics.label),
                            leading: WatchMetrics.padding(for: screenSize).leading, lines: 1)
                .accessibilityLabel(Text(verbatim: content.heroAccessibility ?? content.stats))
            ViewThatFits(in: .horizontal) {
                recordLine(content.records[0].name, load: nil).fixedSize()
                // Un nombre largo no se corta: «Récord», y abajo lo que levantaste.
                unnamedRecord(content.records[0], load: nil)
            }
            .padding(.top, WatchMetrics.gapM)
            ViewThatFits(in: .horizontal) {
                if let more { recordLoad(WatchText.glued("\(content.records[0].load) · \(more)")) }
                recordLoad(content.records[0].load)
            }
            .padding(.top, WatchMetrics.gapXS)
            effortRow(word: true)
                .padding(.top, WatchMetrics.gapL)
        }
        .watchMeasured("texto")
    }

    private func recordLoad(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.watchReading(readingSize))
            .monospacedDigit()
            .foregroundStyle(readingColor)
            .lineLimit(1)
            .fixedSize()
    }

    // MARK: Los minutos

    private func hero(scale: CGFloat) -> some View {
        ViewThatFits(in: .horizontal) {
            ForEach(WatchMetrics.numberSteps, id: \.self) { step in
                let size = WatchMetrics.hero(for: screenSize) * heroScale / 100 * scale * step
                HStack(alignment: .firstTextBaseline, spacing: WatchMetrics.gapS) {
                    Text(watchTight: content.minutes, WatchMetrics.numberTrackingEm, size: size)
                        .font(.watchFigure(size))
                        .foregroundStyle(Color(watch: WatchMetrics.label))
                        .padding(.vertical, -WatchMetrics.figureTrim(size))
                    Text(verbatim: content.minutesUnit)
                        .font(.watchReading(readingSize))
                        .foregroundStyle(readingColor)
                }
                .lineLimit(1)
                .fixedSize()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: content.heroAccessibility ?? content.stats))
    }

    // MARK: Debajo: el récord

    /// El récord en la lectura (si no cabe con su carga, solo el nombre; si ni el nombre cabe, «Récord 25 kg × 10»: un
    /// nombre largo nunca lo borra); sin récord, las series.
    private var below: some View {
        ViewThatFits(in: .horizontal) {
            if let record = content.records.first {
                // Con más de un récord, «+1 récord» al lado; lo que no cabe se va (primero la carga, luego el «+1»).
                let more = content.records.count > 1 ? WatchText.moreRecords(content.records.count - 1) : nil
                if let more {
                    recordLine(record.name, load: record.load, more: more).fixedSize()
                    recordLine(record.name, load: nil, more: more).fixedSize()
                }
                recordLine(record.name, load: record.load).fixedSize()
                recordLine(record.name, load: nil).fixedSize()
                unnamedRecord(record, load: record.load)
                unnamedRecord(record, load: nil)
            } else if !content.sets.isEmpty {
                Text(verbatim: "\(content.sets) \(content.setsUnit)")
                    .font(.watchReading(readingSize))
                    .foregroundStyle(readingColor)
                    .fixedSize()
            }
            Color.clear.frame(width: 0, height: 0)
        }
    }

    /// «Récord 25 kg × 10», con su copa: cuando el nombre no cabe. VoiceOver sí dice cuál fue.
    private func unnamedRecord(_ record: (name: String, load: String), load: String?) -> some View {
        recordLine(WatchText.record, load: load).fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(WatchText.record), \(record.name), \(record.load)"))
    }

    private func recordLine(_ name: String, load: String?, more: String? = nil) -> some View {
        HStack(spacing: WatchMetrics.gapS) {
            Image(systemName: WatchMetrics.recordSymbol).imageScale(.small)
                .accessibilityLabel(Text(verbatim: WatchText.record))
            Text(verbatim: name)
            if let load { Text(verbatim: load).monospacedDigit() }
            if let more { Text(verbatim: more).foregroundStyle(readingColor) }
        }
        .font(.watchReading(readingSize))
        .foregroundStyle(recordColor)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    // MARK: El esfuerzo

    private var effortBars: some View {
        HStack(spacing: WatchMetrics.gapS) {
            ForEach(content.effortNames.indices, id: \.self) { i in
                // Auditoría del reloj: lo que falta, en el blanco del riel (`railPending`), no en el color del tipo apagado:
                // al 30 % del naranja sobre negro quedaba café y no se contaba.
                Capsule().fill(i <= level ? type.plateColor : Color(watch: WatchMetrics.railPending))
                    .frame(height: WatchMetrics.zoneBarHeight)
            }
        }
    }

    /// «Esfuerzo Duro» arriba y cinco tramos abajo: la corona los recorre.
    private func effortRow(word: Bool) -> some View {
        let chosen = content.effortNames.indices.contains(level)
        let name = chosen ? content.effortNames[level] : WatchText.chooseEffort
        return VStack(alignment: .leading, spacing: WatchMetrics.gapS) {
            HStack(alignment: .firstTextBaseline, spacing: WatchMetrics.gapS) {
                // Sin elegir, el renglón ya dice «esfuerzo»: no se repite.
                if word, chosen {
                    Text(verbatim: WatchText.effort)
                        .foregroundStyle(readingColor)
                }
                Text(verbatim: name)
                    .foregroundStyle(chosen ? type.plateColor : Color(watch: WatchMetrics.label))
                    .contentTransition(.opacity)
            }
            .font(.watchReading(readingSize))
            .watchUncut(word && chosen ? WatchText.effort : name, minimumScale: minScale)
            effortBars
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(WatchText.effort), \(chosen ? name : WatchText.effortNotChosen)"))
        .accessibilityHint(Text(verbatim: WatchText.effortCrownHint))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: crown = Double(min(level + 1, content.effortNames.count - 1))
            case .decrement: crown = Double(max(level - 1, Self.noEffort))
            @unknown default: break
            }
        }
    }
}

extension WatchSamples {
    static var effortNames: [String] {
        [WatchText.effortEasy, WatchText.effortGood, WatchText.effortHard, WatchText.effortVeryHard, WatchText.effortMax]
    }

    public static var finish: WatchFinishContent {
        WatchFinishContent(title: WatchText.finished, stats: WatchText.glued("42 min · 16 ") + WatchText.setsTitle.lowercased(),
                           records: [("Press inclinado", WatchText.times("36 kg", 10)), ("Fondos", WatchText.times("+10 kg", 8))], effortNames: effortNames,
                           effort: 2, primary: WatchText.saveToHealth, rail: .whole(.record), minutes: "42",
                           minutesUnit: WatchText.minutes, sets: "16", setsUnit: WatchText.setsTitle.lowercased(),
                           link: WatchText.discard)
    }

    /// Una sesión muy corta: se pregunta antes de guardarla.
    public static var shortSession: WatchScreenContent {
        var content = WatchScreenContent(top: WatchText.finished, line: WatchText.saveShortQuestion, big: "0:40",
                                         unit: WatchText.minutes, primary: WatchText.save,
                                         secondary: WatchText.discard)
        content.unit = ""
        content.evenButtons = true
        content.secondaryIsDestructive = true
        content.rail = .none
        content.topTone = .accent
        return content
    }

    static var routineRows: [WatchPickRow] {
        [WatchPickRow(id: "empuje-a", title: "Empuje A", detail: WatchText.glued("5 ejercicios · 50 min"), tag: WatchText.today, type: .empuje),
         WatchPickRow(id: "tiron-b", title: "Tirón B", detail: WatchText.glued("6 ejercicios · 55 min"), type: .tiron),
         WatchPickRow(id: "pierna", title: "Pierna", detail: WatchText.glued("5 ejercicios · 60 min"), type: .pierna),
         WatchPickRow(id: "", title: WatchText.free, detail: WatchText.freeDetail)]
    }

    static var freeRows: [WatchPickRow] {
        [WatchPickRow(id: "bench", title: "Press banca", detail: "60 kg × 8"),
         WatchPickRow(id: "row", title: "Remo con barra", detail: "50 kg × 10"),
         WatchPickRow(id: "squat", title: "Sentadilla", detail: "80 kg × 6")]
    }

    /// Sin rutinas.
    static var emptyRoutines: (title: String, detail: String, action: String) {
        (WatchText.noRoutines, WatchText.noRoutinesDetail, WatchText.trainFree)
    }
}

// MARK: - La rutina en sesión

/// Un ejercicio de la rutina en sesión: cuántas series lleva de cuántas.
public struct WatchRoutineRow: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var done: Int
    public var total: Int
    public var isCurrent: Bool

    public init(id: String, name: String, done: Int, total: Int, isCurrent: Bool) {
        self.id = id
        self.name = name
        self.done = done
        self.total = total
        self.isCurrent = isCurrent
    }

    public var isComplete: Bool { total > 0 && done >= total }
}

/// La rutina (Lote 3: vivía en la app, con su propia fila y un botón a mano): cada ejercicio con un punto por serie; el de
/// ahora con un fondo suave, lo hecho en gris. Tocar uno sigue desde ahí.
public struct WatchRoutineScreen: View {
    public var title: String
    public var rows: [WatchRoutineRow]
    public var onSelect: (WatchRoutineRow) -> Void

    @Environment(\.watchScreenSize) private var screenSize
    @Environment(\.trainingType) private var type

    /// Elegir el ejercicio. Arriba «Sigue» con el que toca y abajo «o hacer ahora» con los demás pendientes, en la misma
    /// columna de cápsulas (la corona la recorre, un toque elige). Lo hecho no aparece.
    public var choosing = false

    public init(title: String = WatchText.routine, rows: [WatchRoutineRow], choosing: Bool = false,
                onSelect: @escaping (WatchRoutineRow) -> Void = { _ in }) {
        self.title = title
        self.rows = rows
        self.choosing = choosing
        self.onSelect = onSelect
    }

    /// En la elección: el que sigue primero y luego los pendientes, en el orden de la rutina.
    static func choice(_ rows: [WatchRoutineRow]) -> (next: WatchRoutineRow?, others: [WatchRoutineRow]) {
        let pending = rows.filter { !$0.isComplete }
        let next = pending.first(where: \.isCurrent) ?? pending.first
        return (next, pending.filter { $0.id != next?.id })
    }

    private var leading: CGFloat { WatchMetrics.padding(for: screenSize, hasRail: false).leading }

    public var body: some View {
        WatchScrollPage {
            VStack(alignment: .leading, spacing: WatchMetrics.listSpacing) {
                if choosing {
                    let choice = Self.choice(rows)
                    WatchClockTitle(WatchText.upNext, role: .note, color: Color(watch: WatchMetrics.secondary), leading: leading)
                        .padding(.bottom, WatchMetrics.gapXS)
                    if let next = choice.next { choiceRow(next) }
                    if !choice.others.isEmpty {
                        Text(verbatim: WatchText.orDoNow)
                            .watchFont(.note)
                            .foregroundStyle(Color(watch: WatchMetrics.secondary))
                            .padding(.top, WatchMetrics.gapS)
                        ForEach(choice.others) { choiceRow($0) }
                    }
                } else {
                WatchClockTitle(title, role: .note, color: Color(watch: WatchMetrics.secondary), leading: leading)
                    .padding(.bottom, WatchMetrics.gapXS)
                ForEach(rows) { row in
                    Button {
                        guard !row.isCurrent, !row.isComplete else { return }
                        onSelect(row)
                    } label: {
                        WatchListRow(row.name, dimmed: row.isComplete) { dots(row) }
                    }
                    .buttonStyle(WatchTileStyle(fill: row.isCurrent ? nil : .clear, minHeight: WatchMetrics.buttonHeight,
                                                radius: WatchMetrics.rowRadius))
                    .accessibilityValue(Text(verbatim: WatchText.doneOf(row.done, row.total)))
                    .accessibilityHint(row.isCurrent || row.isComplete ? Text(verbatim: "") : Text(verbatim: WatchText.goTo(row.name)))
                }
                }
            }
            .watchMeasured("texto")
            .watchPagePadding(WatchMetrics.padding(for: screenSize, hasRail: false))
        }
        .background { WatchBackground() }
    }

    /// Una cápsula de la elección: el que sigue con su fondo suave; tocar cualquiera lo elige.
    private func choiceRow(_ row: WatchRoutineRow) -> some View {
        Button { onSelect(row) } label: {
            WatchListRow(row.name, dimmed: false) { dots(row) }
        }
        .buttonStyle(WatchTileStyle(fill: row.isCurrent ? nil : .clear, minHeight: WatchMetrics.buttonHeight,
                                    radius: WatchMetrics.rowRadius))
        .accessibilityValue(Text(verbatim: WatchText.doneOf(row.done, row.total)))
        .accessibilityHint(row.isCurrent ? Text(verbatim: "") : Text(verbatim: WatchText.goTo(row.name)))
    }

    /// Un punto por serie: lleno las hechas, con borde de color la que sigue.
    private func dots(_ row: WatchRoutineRow) -> some View {
        HStack(spacing: WatchMetrics.rowDotSpacing) {
            ForEach(0..<min(row.total, WatchMetrics.rowDotsMax), id: \.self) { index in
                let done = index < row.done
                let next = row.isCurrent && index == row.done
                Circle()
                    .fill(done ? type.plateColor.opacity(row.isComplete ? WatchMetrics.rowDoneOpacity : 1) : .clear)
                    .overlay {
                        if !done {
                            Circle().strokeBorder(next ? type.plateColor : Color(watch: WatchMetrics.pendingDot),
                                                  lineWidth: WatchMetrics.rowDotStroke)
                        }
                    }
                    .frame(width: WatchMetrics.rowDot, height: WatchMetrics.rowDot)
            }
        }
        .accessibilityHidden(true)
    }
}

extension WatchSamples {
    /// La rutina en sesión, a media rutina.
    static var routineSession: [WatchRoutineRow] {
        [WatchRoutineRow(id: "1", name: "Press banca", done: 4, total: 4, isCurrent: false),
         WatchRoutineRow(id: "2", name: "Press inclinado", done: 2, total: 4, isCurrent: true),
         WatchRoutineRow(id: "3", name: "Fondos", done: 0, total: 3, isCurrent: false)]
    }
}

#Preview("Reloj · final y rutinas") {
    @Previewable @State var crown = 2.0
    ScrollView(.horizontal) {
        HStack(spacing: CenitSpacing.l) {
            WatchFrame { WatchFinishScreen(WatchSamples.finish, crown: $crown) }
            WatchFrame { WatchPickList(title: WatchText.yourRoutines, rows: WatchSamples.routineRows) }
            WatchFrame { WatchPickList(title: WatchText.yourRoutines, rows: [], empty: WatchSamples.emptyRoutines) }
        }
        .padding()
    }
}
