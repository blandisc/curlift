import SwiftUI
import CenitCore
import CenitDesign

// Escoger: las cinco puertas, «Empezar a tu modo» y la tarjeta del programa, cerrada y abierta.

/// «¿Qué necesitas?»: cinco puertas iguales, tu modo y tu historial.
struct RecorridoNeeds: View {
    let frame: RecorridoFrame
    /// Llegan de abajo solo la primera vez, detrás de la portada.
    let rises: Bool
    let onOpen: (RecorridoDoor) -> Void
    let onOwnWay: () -> Void
    let onHistory: () -> Void

    private static let first = 0.13, each = 0.042

    var body: some View {
        // Con letra grande no caben las cinco: todo se desliza junto.
        RecorridoPane(height: frame.size.height - frame.title) {
            VStack(alignment: .leading, spacing: 0) {
                Text("¿Qué necesitas?")
                    .cenitFont(frame.isShort ? .displayTitle : .screenTitle, weight: .bold)
                    .padding(.leading, CenitSpacing.line)
                    .frame(minHeight: frame.doorsTop - frame.title, alignment: .topLeading)
                    .accessibilityAddTraits(.isHeader)
                    .recorridoRise(0.42, after: Self.first, distance: 22, isOn: rises)
                VStack(spacing: CenitSpacing.item) {
                    ForEach(Array(RecorridoDoor.allCases.enumerated()), id: \.element) { index, door in
                        Button { onOpen(door) } label: { row(door) }
                            .buttonStyle(CenitPressStyle())
                            .accessibilityIdentifier("recorrido.puerta.\(door.rawValue)")
                            .recorridoRise(0.42, after: Self.first + Double(index + 1) * Self.each, distance: 22, isOn: rises)
                    }
                }
                Button(action: onOwnWay) { ownWay }
                    .buttonStyle(CenitPressStyle())
                    .accessibilityIdentifier("recorrido.modo")
                    .padding(.top, frame.ownWayGap)
                    .recorridoRise(0.42, after: Self.first + 6 * Self.each, distance: 22, isOn: rises)
                Button(action: onHistory) {
                    Text("Vengo de otra app").cenitFont(.button)
                        .foregroundStyle(CenitColor.secondaryLabel)
                        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.compact)
                        .contentShape(Rectangle())
                }
                .buttonStyle(CenitPressStyle())
                .accessibilityIdentifier("recorrido.historial")
                .padding(.top, CenitSpacing.inline)
                .recorridoRise(0.42, after: Self.first + 7 * Self.each, distance: 22, isOn: rises)
                Spacer(minLength: 0)
            }
        }
        .recorridoPlace(x: frame.x, y: frame.title, width: frame.width, height: frame.size.height - frame.title)
    }

    private static let widest: CGFloat = 132
    private static let share: CGFloat = 0.36

    private func row(_ door: RecorridoDoor) -> some View {
        HStack(spacing: CenitSpacing.item) {
            RecorridoTwoLines(title: Text(door.title), line: Text(door.line), style: frame.isShort ? .rowTitle : .cardTitle, small: frame.isShort)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !frame.isLargeType {
                Maniqui(key: door.figure, moves: false, crop: .bust)
                    .frame(width: min(Self.widest, frame.width * Self.share), height: frame.door - RecorridoFrame.gap)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            RecorridoChevron()
        }
        .padding(.leading, CenitSpacing.cardPadding)
        .padding(.trailing, CenitSpacing.group)
        .padding(.vertical, frame.isLargeType ? CenitSpacing.group : 0)
        .frame(height: frame.isLargeType ? nil : frame.door)
        .frame(minHeight: frame.door)
        .background(CenitColor.card, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .cenitClip(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var ownWay: some View {
        HStack(spacing: CenitSpacing.item) {
            RecorridoTwoLines(title: Text("Empezar a tu modo"), line: Text("Sin programa o con tu propio plan"), style: .rowTitle, small: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            RecorridoChevron()
        }
        .padding(.leading, CenitSpacing.cardPadding)
        .padding(.trailing, CenitSpacing.group)
        .frame(minHeight: frame.ownWayHeight)
        .background { RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous).strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.outline) }
        .contentShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Un nombre y su línea de apoyo.
struct RecorridoTwoLines: View {
    let title: Text
    let line: Text
    var style: CenitTextStyle = .rowTitle
    var small = false

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            title.cenitFont(style, weight: .bold).foregroundStyle(CenitColor.label)
            // Dos renglones parejos, sin una palabra sola abajo.
            RecorridoBalance { line.cenitText(small ? .meta : .supporting) }
        }
        .multilineTextAlignment(.leading)
    }
}

/// «Empezar a tu modo»: tres caminos en una sola tarjeta.
struct RecorridoOwnWayCard: View {
    let frame: RecorridoFrame
    let height: CGFloat
    let onPick: (RecorridoOwnWay) -> Void

    private static let share: CGFloat = 0.44
    private static let air: CGFloat = 14

    var body: some View {
        let row = height / CGFloat(RecorridoOwnWay.allCases.count)
        RecorridoPane(height: height) {
            VStack(spacing: 0) {
                ForEach(RecorridoOwnWay.allCases) { way in
                    if way != RecorridoOwnWay.allCases.first { Divider().overlay(CenitColor.separator) }
                    Button { onPick(way) } label: {
                        HStack(spacing: CenitSpacing.item) {
                            RecorridoTwoLines(title: Text(way.title), line: Text(way.line), style: frame.isShort ? .cardTitle : .sectionTitle)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if !frame.isLargeType {
                                Maniqui(key: way.figure, moves: RecorridoOwnWay.moves)
                                    .frame(width: frame.width * Self.share, height: max(0, row - Self.air))
                                    .frame(maxHeight: .infinity, alignment: .bottom)
                            }
                            RecorridoChevron()
                        }
                        .padding(.leading, CenitSpacing.cardPadding)
                        .padding(.trailing, CenitSpacing.group)
                        .frame(minHeight: row - CenitStroke.outline)
                        .contentShape(Rectangle())
                        .accessibilityElement(children: .combine)
                    }
                    .buttonStyle(CenitPressStyle())
                    .accessibilityIdentifier("recorrido.modo.\(way.rawValue)")
                }
            }
        }
    }
}

// MARK: - El programa

extension Program {
    /// «40 a 45 min por sesión», o «3 días por semana» y sus minutos si el nombre no dice los días.
    var recorridoRhythm: String {
        let minutes = days.compactMap(\.estimatedMinutes), low = minutes.min() ?? 0, high = minutes.max() ?? 0
        let range = low == high ? String(localized: "\(low) min") : String(localized: "\(low) a \(high) min")
        if recorridoName.contains(where: \.isNumber), recorridoName.contains(AppLanguage.isEnglish ? "day" : "día") {
            return String(localized: "\(range) por sesión")
        }
        return "\(recorridoWeek)\n\(range)"
    }

    /// «3 días por semana», o «2 o 3».
    var recorridoWeek: String {
        let counts = ProgramGuide.guide(id)?.daysPerWeek ?? [days.count], few = counts.min() ?? days.count, many = counts.max() ?? days.count
        return few == many ? String(localized: "\(many) días por semana") : String(localized: "\(few) o \(many) días por semana")
    }

    var recorridoName: String { name.resolved(english: AppLanguage.isEnglish) }
    var recorridoType: TrainingType { days.first.flatMap { TrainingType(rawValue: $0.trainingType) } ?? .full }
}

/// La tarjeta del programa que sale de lo que escogiste. Va sobre la foto: siempre en oscuro.
struct RecorridoProgramCard: View {
    let frame: RecorridoFrame
    let program: Program
    let height: CGFloat
    let onOpen: () -> Void
    let onScience: () -> Void
    let onPractice: () -> Void
    /// Lo que hace el botón: practicar en el recorrido; al escoger programa, abrirlo.
    var action: LocalizedStringKey = "Practicar una serie"
    /// Entre varias tarjetas, solo se mueve la del frente.
    var moves = true

    var body: some View {
        let room = RecorridoTitleRoom.card(program, frame: frame, height: height)
        RecorridoPane(height: height) {
            VStack(spacing: CenitSpacing.item) {
                ZStack(alignment: .topLeading) {
                    if let cover = RecorridoShowcase.of(program.id)?.cover, !frame.isLargeType, room.hasFigure {
                        Maniqui(key: cover, moves: moves, side: RecorridoTitleRoom.side)
                            .padding(.leading, room.figure)
                            .padding(.trailing, CenitSpacing.inline)
                            .padding(.top, CenitSpacing.item)
                    }
                    Button(action: onOpen) {
                        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                            Text(verbatim: program.recorridoName).cenitFont(frame.isShort ? .sectionTitle : .displayTitle, weight: .bold)
                                .foregroundStyle(CenitColor.label)
                            // Sobre la foto, el gris de siempre no se lee.
                            Text(verbatim: program.recorridoRhythm).cenitFont(.supporting).foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.label))
                        }
                        .multilineTextAlignment(.leading)
                        .frame(width: frame.isLargeType ? nil : room.text, alignment: .leading)
                        .padding(.top, CenitSpacing.inline)
                        .padding(.leading, CenitSpacing.inline)
                        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget, maxHeight: .infinity, alignment: .topLeading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(CenitPressStyle())
                    .accessibilityHint(Text("Abre todo lo del programa"))
                    .accessibilityIdentifier("recorrido.programa")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                Button(action: onScience) {
                    RecorridoScience(type: program.recorridoType, isLargeType: frame.isLargeType)
                        .background(Color(darkPlate: CenitColor.DarkPlate.ghostButton), in: RoundedRectangle(cornerRadius: RecorridoFrame.inner, style: .continuous))
                }
                .buttonStyle(CenitPressStyle())
                .accessibilityIdentifier("recorrido.ciencia")
                CapsuleButton(action, fullWidth: true, action: onPractice).accessibilityIdentifier("recorrido.practicar")
            }
            .padding(CenitSpacing.group)
        }
        .environment(\.colorScheme, .dark)
    }
}

/// «Basado en ciencia · Por qué funciona»: el renglón que lleva a los estudios de un programa. Su fondo lo pone quien lo usa.
struct RecorridoScience: View {
    let type: TrainingType
    /// Con letra grande el texto pasa del alto del botón: sin aire toca las orillas.
    var isLargeType = false

    var body: some View {
        HStack(spacing: CenitSpacing.group) {
            RecorridoPapers(color: type.color)
            RecorridoTwoLines(title: Text("Basado en ciencia"), line: Text("Por qué funciona"), small: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.label).accessibilityHidden(true)
        }
        .padding(.horizontal, CenitSpacing.group)
        .padding(.vertical, isLargeType ? CenitSpacing.item : 0)
        .frame(minHeight: CenitButtonHeight.primary)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Dos hojas de un estudio, una sobre otra.
private struct RecorridoPapers: View {
    let color: Color
    private static let sheet = CGSize(width: 23, height: 29), box = CGSize(width: 30, height: 34)
    private static let line: CGFloat = 2, gap: CGFloat = 3, inset: CGFloat = 5, radius: CGFloat = 4
    private static let behind = Angle.degrees(-9), front = Angle.degrees(4)

    var body: some View {
        ZStack {
            paper.opacity(CenitAlpha.half).rotationEffect(Self.behind).offset(x: -Self.line)
            paper.overlay(alignment: .top) {
                VStack(alignment: .leading, spacing: Self.gap) {
                    ForEach(0..<3, id: \.self) { index in
                        Capsule().frame(width: index == 2 ? Self.sheet.width / 3 : nil, height: Self.line)
                    }
                }
                .foregroundStyle(CenitColor.Hero.scrim.color.opacity(CenitAlpha.guide))
                .padding(Self.inset)
            }
            .rotationEffect(Self.front)
            .offset(x: Self.line)
        }
        .frame(width: Self.box.width, height: Self.box.height)
        .accessibilityHidden(true)
    }

    private var paper: some View {
        RoundedRectangle(cornerRadius: Self.radius, style: .continuous).fill(color).frame(width: Self.sheet.width, height: Self.sheet.height)
    }
}

/// Las otras necesidades de la misma puerta: al tocar una, arriba cambia el programa.
struct RecorridoOptions: View {
    let frame: RecorridoFrame
    let door: RecorridoDoor
    let selected: String?
    let top: CGFloat
    /// Llegan una tras otra al abrir la puerta, no al regresar.
    let rises: Bool
    let onPick: (RecorridoNeed) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let fade: CGFloat = 30, below: CGFloat = 34

    var body: some View {
        let height = frame.size.height - (frame.isShort ? 0 : CenitSpacing.item) - top
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: CenitSpacing.item) {
                    ForEach(Array(door.needs.enumerated()), id: \.element.id) { index, need in
                        Button {
                            onPick(need)
                            withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { proxy.scrollTo(need.id) }
                        } label: {
                            RecorridoProgramRow(programID: need.programID, title: Text(need.name), gear: String(localized: need.gear),
                                                isOn: need.id == selected, isLargeType: frame.isLargeType)
                        }
                            .buttonStyle(CenitPressStyle())
                            .id(need.id)
                            .accessibilityIdentifier("recorrido.necesidad.\(need.id)")
                            .accessibilityAddTraits(need.id == selected ? .isSelected : [])
                            .recorridoRise(0.36, after: 0.15 + Double(index) * 0.032, isOn: rises)
                    }
                }
                .padding(.top, CenitSpacing.line)
                .padding(.bottom, Self.below)
            }
            .scrollIndicators(.hidden)
            .mask {
                VStack(spacing: 0) {
                    Rectangle()
                    LinearGradient(colors: [CenitColor.label, .clear], startPoint: .top, endPoint: .bottom).frame(height: Self.fade)
                }
            }
        }
        .recorridoPlace(x: frame.x, y: top, width: frame.width, height: height)
    }
}

/// Un programa en una lista: su figura, su nombre, qué hace falta y cuánto dura. El escogido, con su palomita.
struct RecorridoProgramRow: View {
    let programID: String
    let title: Text
    let gear: String
    let isOn: Bool
    let isLargeType: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let row: CGFloat = 68
    private static let figure = CGSize(width: 66, height: 62)

    var body: some View {
        let program = ProgramCatalog.program(programID), type = program?.recorridoType ?? .full
        HStack(spacing: CenitSpacing.group) {
            if let cover = RecorridoShowcase.of(programID)?.cover, !isLargeType {
                Maniqui(key: cover, moves: false, crop: .bust).frame(width: Self.figure.width, height: Self.figure.height)
                    // Se corta en la orilla del renglón, no antes.
                    .padding(.top, Self.row - Self.figure.height)
            }
            RecorridoTwoLines(title: title, line: Text(verbatim: line(program)), small: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "checkmark").cenitIcon(.inRow).foregroundStyle(type.color)
                .opacity(isOn ? 1 : 0)
                .accessibilityHidden(true)
        }
        // Sin figura (letra grande), el texto guarda la misma orilla que en las demás tarjetas.
        .padding(.leading, isLargeType ? CenitSpacing.cardPadding : CenitSpacing.item)
        .padding(.trailing, CenitSpacing.group)
        .padding(.vertical, isLargeType ? CenitSpacing.group : 0)
        .frame(minHeight: Self.row)
        .background(CenitColor.card, in: shape)
        .cenitClip(shape)
        .overlay { shape.strokeBorder(type.color, lineWidth: CenitStroke.now).opacity(isOn ? 1 : 0) }
        .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion), value: isOn)
        .accessibilityElement(children: .combine)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous) }

    /// «Poleas y máquinas · 55 min».
    private func line(_ program: Program?) -> String {
        let minutes = program?.days.compactMap(\.estimatedMinutes).max() ?? 0
        return "\(gear) · \(String(localized: "\(minutes) min"))"
    }
}

// MARK: - La tarjeta abierta

/// Todo lo del programa: para quién es, por qué funciona, tus días y quién lo armó.
struct RecorridoSheetCard: View {
    let frame: RecorridoFrame
    let program: Program
    let height: CGFloat
    /// Baja sola hasta los estudios.
    let atScience: Bool
    /// Cuánto se ve la foto de arriba: se apaga al bajar.
    @Binding var photo: Double
    let onClose: () -> Void
    let onPractice: () -> Void
    /// Lo que hace el botón: practicar en el recorrido; fuera de él, empezar el programa.
    var action: LocalizedStringKey = "Practicar una serie"
    /// Entró de lado, como las demás pantallas: se regresa con la flecha de la izquierda y no con una ✕.
    var isPushed = false
    /// Todavía no lo sigues: dice «En este programa» y no «En tu programa».
    var isYours = true
    /// Las semanas y los pesos del programa. En el recorrido no salen.
    var onWeeks: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let science = "ciencia"
    /// Desde dónde y en cuánto se apaga la foto al bajar.
    private static let fades: (from: CGFloat, over: CGFloat) = (40, 160)
    private static let foot: CGFloat = 44
    private static let veil: CGFloat = 76

    var body: some View {
        let english = AppLanguage.isEnglish, guide = ProgramGuide.guide(program.id)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    if let guide {
                        VStack(alignment: .leading, spacing: CenitSpacing.item) {
                            Text(verbatim: guide.audience.resolved(english: english)).cenitText(.bodyText)
                            Text(verbatim: guide.equipment.resolved(english: english)).cenitText(.supporting)
                        }
                        .padding(.top, CenitSpacing.cardPadding)
                        .recorridoRise(0.42, after: 0.11, distance: 26, fades: !isPushed)
                    }
                    title("Por qué funciona").id(Self.science).recorridoRise(0.42, after: 0.144, distance: 26, fades: !isPushed)
                    RecorridoReasons(reasons: RecorridoReason.reasons(of: program.id), type: program.recorridoType, isYours: isYours)
                        .recorridoRise(0.42, after: 0.178, fades: !isPushed)
                    title("Tus días").recorridoRise(0.42, after: 0.212, fades: !isPushed)
                    days(guide, english: english).recorridoRise(0.42, after: 0.246, fades: !isPushed)
                    if let onWeeks { weeks(onWeeks).padding(.top, CenitSpacing.group) }
                    if let notFor = guide?.notFor {
                        note {
                            Text("Escoge otro si").cenitText(.rowTitle)
                            Text(verbatim: notFor.resolved(english: english)).cenitText(.supporting)
                        }
                    }
                    note {
                        Text("Lo armó Curlift con estudios publicados. Ningún profesional lo ha revisado.").cenitText(.supporting)
                        Text("No es para: \(RecorridoPlain.notForWhom).").cenitText(.supporting)
                        Text("Los enlaces abren PubMed, el buscador público de estudios médicos.").cenitText(.supporting)
                    }
                }
                .padding(.horizontal, CenitSpacing.cardPadding)
                .padding(.bottom, CenitSpacing.stack)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom, spacing: 0) { practice }
            .onScrollGeometryChange(for: Double.self) { geometry in
                Double(min(max(1 - (geometry.contentOffset.y + geometry.contentInsets.top - Self.fades.from) / Self.fades.over, 0), 1))
            } action: { photo = $1 }
            .task {
                guard atScience else { return }
                if !reduceMotion { try? await Task.sleep(for: .milliseconds(260)) }
                guard !Task.isCancelled else { return }
                withAnimation(CenitMotion.animation(CenitMotion.travel, reduceMotion: reduceMotion)) { proxy.scrollTo(Self.science, anchor: scienceAnchor) }
            }
        }
        .frame(height: height)
        .mask { veil }
        .overlay(alignment: isPushed ? .topLeading : .topTrailing) {
            RoundIconButton(isPushed ? Text("Atrás") : Text("Cerrar"), systemImage: isPushed ? "chevron.left" : CenitSymbol.close, action: onClose)
                .accessibilityIdentifier("recorrido.cerrarFicha")
                .padding(CenitSpacing.group)
        }
        .environment(\.colorScheme, .dark)
        .accessibilityAction(.escape, onClose)
    }

    private var header: some View {
        let room = RecorridoTitleRoom.sheet(program, frame: frame, header: Self.header(short: frame.isShort))
        return ZStack(alignment: .bottomLeading) {
            if let cover = RecorridoShowcase.of(program.id)?.cover, !frame.isLargeType, room.hasFigure {
                Maniqui(key: cover, side: RecorridoTitleRoom.side)
                    .padding(.leading, room.figure)
                    // Lejos del botón de cerrar.
                    .padding(.trailing, CenitSpacing.block)
                    .padding(.top, CenitSpacing.block)
            }
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                Text(verbatim: program.recorridoName).cenitFont(frame.isShort ? .displayTitle : .screenTitle, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: program.recorridoRhythm).cenitFont(.supporting).foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.label))
            }
            .frame(width: frame.isLargeType ? nil : room.text, alignment: .leading)
        }
        .frame(maxWidth: .infinity, minHeight: Self.header(short: frame.isShort), alignment: .bottomLeading)
        .frame(height: frame.isLargeType ? nil : Self.header(short: frame.isShort))
        .padding(.top, frame.isLargeType ? CenitSpacing.block + (isPushed ? CenitSpacing.group : 0) : 0) // diseño: libre — el nombre empieza debajo de la flecha
    }

    /// Con la flecha a la izquierda, lo que sube se apaga antes de pasarle por debajo.
    private var veil: some View {
        let seen = isPushed ? photo : 1
        return VStack(spacing: 0) {
            LinearGradient(stops: [.init(color: .black.opacity(seen), location: 0), .init(color: .black.opacity(seen), location: 0.85), .init(color: .black, location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: Self.veil)
            Color.black // diseño: libre — máscara, no se pinta
        }
    }

    /// Los estudios quedan arriba y, si hay flecha, debajo de ella.
    private var scienceAnchor: UnitPoint { isPushed ? UnitPoint(x: 0, y: Self.veil / max(height, 1)) : .top }

    static func header(short: Bool) -> CGFloat { short ? 190 : 256 }

    private func title(_ key: LocalizedStringKey) -> some View {
        Text(key).cenitFont(.sectionTitle, weight: .bold).foregroundStyle(CenitColor.label).padding(.top, CenitSpacing.stack).padding(.bottom, CenitSpacing.group).accessibilityAddTraits(.isHeader)
    }

    private func days(_ guide: ProgramGuide?, english: Bool) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(program.days.enumerated()), id: \.offset) { index, day in
                if index > 0 { Divider().overlay(CenitColor.separator) }
                HStack(spacing: CenitSpacing.group) {
                    Text(verbatim: "\(index + 1)").cenitFont(.chip, rounded: true)
                        .foregroundStyle(CenitColor.Hero.scrim.color)
                        .frame(width: CenitButtonHeight.roundInRow, height: CenitButtonHeight.roundInRow)
                        .background((TrainingType(rawValue: day.trainingType) ?? .full).color, in: Circle())
                    Text(verbatim: guide?.about(day, in: program)?.resolved(english: english) ?? day.name.resolved(english: english))
                        .cenitText(.rowTitle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let minutes = day.estimatedMinutes { Text("\(minutes) min").cenitText(.meta) }
                }
                .cenitListRow()
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func weeks(_ open: @escaping () -> Void) -> some View {
        Button(action: open) {
            HStack(spacing: CenitSpacing.item) {
                RecorridoTwoLines(title: Text("Semanas y pesos"), line: Text("Cómo sube cada ejercicio"), small: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                RecorridoChevron()
            }
            .padding(.horizontal, CenitSpacing.cardPadding)
            .padding(.vertical, CenitSpacing.group)
            .background(Color(darkPlate: CenitColor.DarkPlate.thumb), in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(CenitPressStyle())
        .accessibilityIdentifier("programa.semanas")
    }

    private func note(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            Divider().overlay(CenitColor.separator).padding(.bottom, CenitSpacing.item)
            content()
        }
        .padding(.top, CenitSpacing.cardPadding)
    }

    private var practice: some View {
        CapsuleButton(action, fullWidth: true, action: onPractice)
            .accessibilityIdentifier("recorrido.practicar")
            .padding(.horizontal, CenitSpacing.cardPadding)
            .padding(.bottom, CenitSpacing.cardPadding)
            // El texto se acaba de desvanecer antes de llegar al botón.
            .padding(.top, CenitSpacing.group)
            .padding(.top, Self.foot)
            .background {
                let scrim = CenitColor.card
                VStack(spacing: 0) {
                    LinearGradient(colors: [scrim.opacity(0), scrim], startPoint: .top, endPoint: .bottom).frame(height: Self.foot)
                    scrim
                }
                .allowsHitTesting(false)
            }
    }
}

/// «Por qué funciona»: una idea, lo que hace tu programa con ella y, si lo pides, el estudio.
struct RecorridoReasons: View {
    let reasons: [RecorridoReason]
    let type: TrainingType
    /// Algo más que decir dentro del estudio.
    var extra: Text?
    /// El programa ya es tuyo, o lo estás armando.
    var isYours = true

    var body: some View {
        // La sigla se explica una sola vez, donde sale primero.
        let first = reasons.first { $0.exact.contains(Self.college) }?.id
        VStack(spacing: CenitSpacing.group) {
            ForEach(reasons) { RecorridoReasonCard(reason: $0, type: type, explainsCollege: $0.id == first, extra: extra, isYours: isYours) }
        }
    }

    private static let college = "ACSM"
}

private struct RecorridoReasonCard: View {
    let reason: RecorridoReason
    let type: TrainingType
    let explainsCollege: Bool
    let extra: Text?
    let isYours: Bool
    @State private var isOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let bar: CGFloat = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !reason.plain.isEmpty {
                RecorridoBalance { Text(verbatim: reason.plain).cenitFont(.sectionTitle, weight: .bold).foregroundStyle(CenitColor.label).accessibilityAddTraits(.isHeader) }
            }
            HStack(spacing: CenitSpacing.group) {
                Capsule().fill(type.color).frame(width: Self.bar).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(isYours ? "En tu programa" : "En este programa").cenitFont(.meta, weight: .semibold).foregroundStyle(type.color)
                    Text(verbatim: reason.here).cenitText(.bodyText)
                }
            }
            .fixedSize(horizontal: false, vertical: true) // la raya mide lo que su texto
            .padding(.top, reason.plain.isEmpty ? 0 : CenitSpacing.group)
            Button {
                withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { isOpen.toggle() }
            } label: {
                HStack(spacing: CenitSpacing.inline) {
                    Text(isOpen ? "Ver menos" : reason.studies.count > 1 ? "Ver los estudios" : "Ver el estudio").cenitFont(.chip)
                    Image(systemName: "chevron.down").cenitIcon(.chevron).rotationEffect(.degrees(isOpen ? 180 : 0)).accessibilityHidden(true)
                }
                .foregroundStyle(CenitColor.secondaryLabel)
                .frame(minHeight: CenitButtonHeight.compact)
                .contentShape(Rectangle())
            }
            .buttonStyle(CenitPressStyle())
            .accessibilityIdentifier("recorrido.estudio")
            if isOpen { study.padding(.bottom, CenitSpacing.group).transition(.opacity) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CenitSpacing.cardPadding)
        .padding(.top, CenitSpacing.cardPadding)
        .padding(.bottom, CenitSpacing.inline)
        .background(Color(darkPlate: CenitColor.DarkPlate.thumb), in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .cenitClip(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .environment(\.colorScheme, .dark)
        .sensoryFeedback(.selection, trigger: isOpen)
    }

    private var study: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            if !reason.exact.isEmpty { Text(verbatim: reason.exact).cenitFont(.supporting).foregroundStyle(CenitColor.label) }
            if explainsCollege { Text("ACSM: el colegio de medicina del deporte de Estados Unidos").cenitText(.meta) }
            if !who.isEmpty { Text("Se estudió a: \(who)").cenitText(.meta) }
            if let extra { extra.cenitText(.supporting) }
            ForEach(reason.studies, id: \.id) { study in
                if let url = study.url {
                    Link(destination: url) {
                        HStack(spacing: CenitSpacing.inline) {
                            Text(verbatim: study.citation.resolved(english: AppLanguage.isEnglish)).cenitFont(.chip)
                            Image(systemName: CenitSymbol.external).cenitIcon(.chevron).accessibilityHidden(true)
                        }
                        .foregroundStyle(CenitColor.label)
                        .frame(minHeight: CenitButtonHeight.compact)
                        .contentShape(Rectangle())
                    }
                }
            }
        }
    }

    /// A media frase, en minúscula.
    private var who: String { reason.who.prefix(1).lowercased() + reason.who.dropFirst() }
}
