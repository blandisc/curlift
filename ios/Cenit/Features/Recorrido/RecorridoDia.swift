import SwiftUI
import CenitCore
import CenitDesign

// Tu primer día: el hilo sale del nombre, ensarta tu semana y se vuelve la orilla de la tarjeta. Quien no escogió programa ve lo
// mismo, sin foto y con lo que sigue.

/// El nombre, el hilo y tus días. Tocar uno lo prende o lo apaga.
struct RecorridoWeek: View {
    struct Day: Equatable {
        /// El color del día que toca.
        let color: Color
        let isOn: Bool
        /// Lo diste, pero este programa no lo usa.
        let isSpare: Bool
    }

    let frame: RecorridoFrame
    let color: Color
    /// De lunes a domingo.
    let days: [Day]
    /// Sin programa, los días no se tocan.
    let isEnabled: Bool
    /// El día donde cuelga la tarjeta, de 0 a 6.
    let first: Int
    /// Ya se tejió: no se vuelve a tejer.
    let isDrawn: Bool
    let onDrawn: () -> Void
    let onToggle: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: CGFloat = 0

    static let mark: CGFloat = 36, touch = CenitButtonHeight.minTapTarget
    private static let gap: CGFloat = 2

    private var route: HoyThreadRoute {
        let height = RecorridoBrand.height, tail = HoyBrand.current.place(HoyBrand.current.tail, height: height)
        return HoyThreadRoute(start: CGPoint(x: frame.brand.x + tail.x, y: frame.brand.y + tail.y), gap: Self.gap, turn: frame.x + frame.width - Self.gap,
                              row: frame.days, first: frame.day(1), step: frame.day(2) - frame.day(1), ring: Self.mark, edge: frame.week, card: frame.width,
                              count: days.count)
    }

    var body: some View {
        // El domingo queda pegado a la orilla: el hilo llega al círculo y la tarjeta ya empieza debajo.
        let route = route, length = route.length(at: CGFloat(first)), thread = length.thread / (length.thread + length.drop)
        let selected = days.filter(\.isOn).count
        let hangs = first < days.count - 1
        ZStack(alignment: .topLeading) {
            RecorridoThread(route: route, color: color, at: CGFloat(first), shown: hangs ? shown : min(shown, thread))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                Button { onToggle(index + 1) } label: { circle(index, day) }
                    .buttonStyle(CenitPressStyle())
                    .disabled(!isEnabled || (day.isOn ? selected == 1 : selected == 6))
                    .accessibilityLabel(Text(verbatim: ProgramData.weekdayName(index + 1)))
                    .accessibilityAddTraits(day.isOn ? .isSelected : [])
                    .accessibilityIdentifier("recorrido.dia.\(index + 1)")
                    .offset(x: frame.day(index + 1) - Self.touch / 2, y: frame.days - Self.touch / 2)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge) // siete círculos en un renglón no crecen: VoiceOver dice el día completo
        .task {
            guard !isDrawn, !reduceMotion else { shown = 1; return onDrawn() }
            // Primero corre por los días y, al llegar, baja a la tarjeta.
            withAnimation(CenitMotion.animation(CenitMotion.draw(0.62, after: 0.28), reduceMotion: reduceMotion)) { shown = thread }
            try? await Task.sleep(for: .milliseconds(860))
            guard !Task.isCancelled else { return }
            withAnimation(CenitMotion.animation(CenitMotion.arrive(0.22), reduceMotion: reduceMotion)) { shown = 1 }
            onDrawn()
        }
    }

    private func circle(_ index: Int, _ day: Day) -> some View {
        Text(verbatim: Self.initial(index + 1)).cenitFont(.chartLabel, weight: .semibold)
            .foregroundStyle(day.isOn && !day.isSpare ? CenitColor.onPrimaryAction : day.isOn ? CenitColor.label : CenitColor.secondaryLabel)
            .frame(width: Self.mark, height: Self.mark)
            .background {
                if day.isOn { Circle().fill(day.color.opacity(day.isSpare ? CenitAlpha.disabled : 1)) } else {
                    Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.outline)
                }
            }
            .frame(width: Self.touch, height: Self.touch)
            .contentShape(Rectangle())
    }

    /// L, Ma, Mi, J, V, S, D: martes y miércoles no se confunden.
    static func initial(_ weekday: Int) -> String {
        switch weekday {
        case 2: String(localized: "Ma", comment: "Martes, abreviado")
        case 3: String(localized: "Mi", comment: "Miércoles, abreviado")
        default: WeekPlan.initial(weekday)
        }
    }
}

/// Las tres hebras, del nombre a la tarjeta. Pasa por detrás de los círculos.
private struct RecorridoThread: View, Animatable {
    let route: HoyThreadRoute
    let color: Color
    var at: CGFloat
    var shown: CGFloat

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(at, shown) }
        set { at = newValue.first; shown = newValue.second }
    }

    var body: some View {
        Canvas { context, _ in
            guard shown > 0.001 else { return }
            for strand in HoyThreadRoute.strands {
                context.stroke(route.path(strand, at: at, line: RecorridoWeaveFrame.line, shown: shown), with: .color(color),
                               style: StrokeStyle(lineWidth: route.strand, lineJoin: .round))
            }
            context.blendMode = .destinationOut
            for index in 0..<route.count {
                let radius = route.ring / 2 + HoyThreadRoute.air
                context.fill(Path(ellipseIn: CGRect(x: route.circle(CGFloat(index)) - radius, y: route.row - radius, width: 2 * radius, height: 2 * radius)),
                             with: .color(CenitColor.label))
            }
        }
    }
}

/// La tarjeta de tu primer día, sobre la foto de tu programa.
struct RecorridoDayCard: View {
    let frame: RecorridoFrame
    let height: CGFloat
    let program: Program
    /// «Hoy no, déjalo listo»: ya quedó.
    let isReady: Bool
    /// Con letra grande lo de tu programa va adentro, para que todo se deslice junto.
    let note: RecorridoProgramNote?
    /// Al salir al Inicio la figura se despide primero: allá la tarjeta lleva solo su foto.
    var showsFigure = true
    /// Su botón viaja aparte, sin apagarse.
    var showsButton = true
    let onStart: () -> Void
    let onLater: () -> Void
    /// Solo para quien volvió a verlo: es la única salida.
    let onClose: (() -> Void)?

    /// La tarjeta llega creciendo: cada botón aparece cuando ya cabe, no cortado por la orilla.
    private static let fits: (start: Double, later: Double) = (0.18, 0.32)
    /// Desde qué alto la figura va al centro y completa.
    private static let roomy: CGFloat = 360
    private static let air = CenitSpacing.cardPadding
    private static let half: CGFloat = 0.5
    /// Lo que ocupan el texto y los botones.
    private static let words: (tall: CGFloat, short: CGFloat, half: CGFloat) = (266, 204, 240)

    var body: some View {
        let day = program.days.first
        RecorridoPane(height: height) {
            ZStack(alignment: .bottomLeading) {
                if !frame.isLargeType, let key = day?.exercises.first?.exerciseKey { figure(key).opacity(showsFigure ? 1 : 0) }
                VStack(alignment: .leading, spacing: 0) {
                    Text(isReady ? "Listo para cuando quieras" : "Tu primer día de fuerza").cenitFont(.supporting)
                        .foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.label))
                    Text(verbatim: Self.name(day)).cenitFont(frame.isShort ? .displayTitle : .screenTitle, weight: .bold)
                        .foregroundStyle(CenitColor.label)
                        .accessibilityAddTraits(.isHeader)
                    TrainingSummaryText(String(localized: "\(day?.estimatedMinutes ?? 0) min · \(day?.exercises.count ?? 0) ejercicios")).cenitFont(.supporting)
                        .foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.label))
                    // Antes de empezar: siempre a la vista, junto a los botones.
                    Text("No es consejo médico. Ante dolor, lesión o una condición de salud, consulta a un médico.").cenitText(.meta)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("recorrido.aviso")
                        .padding(.top, CenitSpacing.item)
                    if let onClose {
                        RecorridoClose(onClose: onClose).recorridoRise(0.28, after: Self.fits.later, distance: 0).padding(.top, CenitSpacing.group)
                    } else {
                        CapsuleButton(isReady ? "Empezar" : "Empezar ahora", fullWidth: true, action: onStart)
                            .accessibilityIdentifier("recorrido.ahora")
                            .opacity(showsButton ? 1 : 0)
                            .recorridoRise(0.28, after: Self.fits.start, distance: 0, isOn: !isReady)
                            .padding(.top, CenitSpacing.group)
                    }
                    if !isReady, onClose == nil {
                        RecorridoTextButton(text: Text("Hoy no, déjalo listo"), action: onLater).accessibilityIdentifier("recorrido.luego")
                            .recorridoRise(0.28, after: Self.fits.later, distance: 0)
                    }
                    if let note { note.padding(.top, CenitSpacing.group) }
                }
                .padding(.horizontal, CenitSpacing.cardPadding)
                .padding(.top, frame.isLargeType ? CenitSpacing.stack : 0)
                .padding(.bottom, isReady ? CenitSpacing.cardPadding : CenitSpacing.item)
            }
        }
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private func figure(_ key: String) -> some View {
        let whole = height >= Self.roomy, words = whole ? Self.words.tall : frame.isShort ? Self.words.short : Self.words.half
        Maniqui(key: key, side: whole ? 0.5 : 0.7)
            .frame(width: whole ? frame.width - 2 * Self.air : frame.width * Self.half - Self.air,
                   height: max(0, height - words - (isReady ? 0 : CenitSpacing.inline)))
            .padding(.top, CenitSpacing.cardPadding)
            .padding(.trailing, CenitSpacing.cardPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
    }

    /// «Cuerpo completo A» se presenta como «Cuerpo completo»: todavía no hay un B que distinguir.
    static func name(_ day: ProgramDay?) -> String {
        let name = day?.name.resolved(english: AppLanguage.isEnglish) ?? ""
        guard let last = name.last, ("A"..."F").contains(last), name.dropLast().last == " " else { return name }
        return String(name.dropLast(2))
    }
}

/// La salida de quien volvió a verlo desde Ajustes: un solo botón y la calma de que nada cambió.
struct RecorridoClose: View {
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            CapsuleButton("Volver a Curlift", fullWidth: true, action: onClose).accessibilityIdentifier("recorrido.volver")
            Text("Tu programa y tu historial siguen igual").cenitText(.supporting)
                .multilineTextAlignment(.center)
                // Con letra grande la figura cede su lugar, no el texto.
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.compact)
        }
    }
}

/// Un botón de solo texto, de 44 de alto.
struct RecorridoTextButton: View {
    let text: Text
    var style: CenitTextStyle = .button
    var quiet = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            text.cenitFont(style)
                .foregroundStyle(quiet ? CenitColor.secondaryLabel : CenitColor.label)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.compact)
                .contentShape(Rectangle())
        }
        .buttonStyle(CenitPressStyle())
    }
}

/// Lo que ve quien no escogió programa.
struct RecorridoEmptyCard: View {
    let frame: RecorridoFrame
    let height: CGFloat
    let kind: RecorridoEmpty
    let onAction: () -> Void
    let onChoose: () -> Void
    /// Solo para quien volvió a verlo: en vez de hacer lo que dice la tarjeta, regresa a la app.
    let onClose: (() -> Void)?

    private static let share: CGFloat = 0.68, least: CGFloat = 120

    var body: some View {
        RecorridoPane(height: height) {
            VStack(alignment: .leading, spacing: 0) {
                // Con letra grande sale solo si le queda lugar.
                GeometryReader { place in
                    if !frame.isLargeType || place.size.height >= Self.least { Maniqui(key: kind.figure, side: 0.8) }
                }
                .frame(width: frame.width * Self.share)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .padding(.bottom, frame.isLargeType ? 0 : CenitSpacing.group)
                Text(onClose == nil ? kind.title : kind.replayTitle).cenitFont(frame.isShort ? .sectionTitle : .displayTitle, weight: .bold)
                    .foregroundStyle(CenitColor.label)
                    .accessibilityAddTraits(.isHeader)
                Text(kind.line).cenitText(.supporting).padding(.top, CenitSpacing.inline)
                if let onClose { RecorridoClose(onClose: onClose).padding(.top, CenitSpacing.cardPadding) } else {
                    CapsuleButton(fullWidth: true, action: onAction) { Text(kind.button) }
                        .accessibilityIdentifier("recorrido.sigue")
                        .padding(.top, CenitSpacing.cardPadding)
                }
                if kind != .nothing {
                    RecorridoTextButton(text: Text("Elegir mi programa"), action: onChoose).accessibilityIdentifier("recorrido.elegir")
                }
            }
            .padding(.horizontal, CenitSpacing.cardPadding)
            .padding(.top, CenitSpacing.cardPadding)
            .padding(.bottom, kind == .nothing ? CenitSpacing.cardPadding : CenitSpacing.item)
        }
    }
}

/// Debajo de tu primer día: qué programa es y cómo se cambia.
struct RecorridoProgramNote: View {
    let program: Program
    /// Cuántos días diste, cuántos usa y con cuántos se puede.
    let given: Int
    let used: Int
    let least: Int
    /// Solo quien busca fuerza puede decir que aún no usa barra.
    let usesBarbell: Bool?
    /// Sin su fondo: camino al Inicio, el fondo viaja aparte.
    var isBare = false
    let onChange: () -> Void
    let onBarbell: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CenitSpacing.group) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Tu programa").cenitText(.meta)
                    Text(verbatim: program.recorridoName).cenitText(.rowTitle)
                    message.cenitText(.meta)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                Button(action: onChange) {
                    Text("Cambiar").cenitFont(.chip).foregroundStyle(CenitColor.label).cenitTouchTarget(text: .subheadline)
                }
                .buttonStyle(CenitPressStyle())
                .accessibilityIdentifier("recorrido.cambiar")
            }
            if let usesBarbell {
                RecorridoTextButton(text: Text(usesBarbell ? "Aún no uso barra" : "Ya uso barra"), style: .chip, quiet: true, action: onBarbell)
                    .accessibilityIdentifier("recorrido.barra")
            }
        }
        .padding(.horizontal, CenitSpacing.cardPadding)
        .padding(.top, CenitSpacing.group)
        .padding(.bottom, usesBarbell == nil ? CenitSpacing.group : 0)
        .background(isBare ? .clear : CenitColor.card, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
    }

    private var message: Text {
        if given < least { Text("Pide \(least) días por semana") } else if used < given { Text("Usas \(used) de tus \(given) días") } else {
            Text("Toca un día para cambiarlo")
        }
    }
}

/// Dónde va a vivir tu progreso.
struct RecorridoProgressNote: View {
    var body: some View {
        RecorridoTwoLines(title: Text("Cómo vas"), line: Text("Se guarda en tu iPhone"))
            .accessibilityElement(children: .combine)
    }
}

/// Lo que sigue después de tu primera serie.
struct RecorridoUpNext: View {
    let items: [(name: String, plan: String)]
    /// Cuántos caben enteros.
    let room: Int
    let height: CGFloat

    static let row: (tall: CGFloat, short: CGFloat) = (58, 52)
    /// Lo que ocupa «y 2 más».
    static let more: CGFloat = 22
    private static let number = CenitButtonHeight.roundInRow, gap = CenitSpacing.group
    private static let indent = number + gap

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.prefix(room).enumerated()), id: \.offset) { index, item in
                HStack(spacing: CenitSpacing.group) {
                    Text(verbatim: "\(index + 2)").cenitFont(.chip, rounded: true).foregroundStyle(CenitColor.label)
                        .frame(width: Self.number, height: Self.number)
                        .background(CenitColor.fill, in: Circle())
                    RecorridoTwoLines(title: Text(verbatim: item.name), line: Text(verbatim: item.plan))
                }
                .frame(minHeight: height)
                .accessibilityElement(children: .combine)
            }
            if items.count > room {
                Text("y \(items.count - room) más").cenitText(.supporting).padding(.leading, Self.indent)
            }
        }
        .padding(.horizontal, CenitSpacing.inline)
    }
}
