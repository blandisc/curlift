import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

// Las piezas del Inicio: espacios, atajos, perfil y el cambio de palabras.

// MARK: - Los espacios

/// Los tres espacios de Inicio. Ninguno más.
enum HoyRhythm {
    /// Juntos: partes de una misma cosa (las fichas de Cómo vas, la fecha y su semana).
    static let together = CenitSpacing.item
    /// Vecinos: una pieza y la que sigue (la tarjeta del día y su aviso, un título y lo suyo).
    static let neighbor = CenitSpacing.group
    /// Sección: arriba y abajo de la raya que separa una parte de otra.
    static let section = CenitSpacing.rowInset
}

/// Las curvas de lo que va dentro de una hoja: un bloque (una serie, una semana) y una pieza (una foto, una tecla).
enum HoyShape {
    static let block: CGFloat = 4
    static let inner: CGFloat = 16
}

/// `-cenitHuecos YES` (capturas): pinta cada hueco de Inicio con lo que mide y lo escribe en Documents/huecos.txt.
struct HoyGapMark {
    var name: String
    var column: Int
    var bounds: Anchor<CGRect>
}

struct HoyGapKey: PreferenceKey {
    static var defaultValue: [HoyGapMark] { [] }
    static func reduce(value: inout [HoyGapMark], nextValue: () -> [HoyGapMark]) { value += nextValue() }
}

extension View {
    /// Una pieza que se mide.
    func hoyPiece(_ name: String, column: Int = 0) -> some View {
        transformAnchorPreference(key: HoyGapKey.self, value: .bounds) { value, bounds in
            if HoyGaps.isOn { value.append(HoyGapMark(name: name, column: column, bounds: bounds)) }
        }
    }

    func hoyGaps() -> some View { modifier(HoyGaps()) }
}

struct HoyGaps: ViewModifier {
    static let isOn: Bool = {
        #if DEBUG
        LaunchFlags.bool("cenitHuecos")
        #else
        false
        #endif
    }()

    /// Más de una sección ya sobra (con un punto de redondeo).
    static let tooMuch: CGFloat = 17

    private struct Gap: Identifiable {
        var id: String { "\(above)|\(below)|\(Int(rect.minX))|\(Int(rect.minY))" }
        var above: String
        var below: String
        var rect: CGRect
    }

    func body(content: Content) -> some View {
        content.overlayPreferenceValue(HoyGapKey.self) { marks in
            if Self.isOn {
                GeometryReader { proxy in
                    let gaps = Self.gaps(marks, proxy)
                    ForEach(gaps) { gap in
                        let high = gap.rect.height > Self.tooMuch
                        Rectangle().fill((high ? CenitColor.destructive : CenitColor.Topic.history.color).opacity(CenitAlpha.half))
                            .overlay {
                                Text(verbatim: "\(Int(gap.rect.height.rounded()))").cenitFont(.meta, weight: .semibold, numeric: true)
                                    .fixedSize()
                                    .padding(.horizontal, CenitSpacing.inline)
                                    .background(CenitColor.background, in: Capsule())
                                    .foregroundStyle(high ? CenitColor.destructive : CenitColor.Topic.history.color)
                            }
                            .frame(width: gap.rect.width, height: gap.rect.height)
                            .position(x: gap.rect.midX, y: gap.rect.midY)
                    }
                    .task(id: Self.text(gaps)) {
                        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                        try? Self.text(gaps).write(to: folder.appending(path: "huecos.txt"), atomically: true, encoding: .utf8)
                    }
                }
                .allowsHitTesting(false)
            }
        }
    }

    private static func text(_ gaps: [Gap]) -> String {
        gaps.map { "\($0.above) → \($0.below): \(($0.rect.height * 10).rounded() / 10)" }.joined(separator: "\n")
    }

    private static func gaps(_ marks: [HoyGapMark], _ proxy: GeometryProxy) -> [Gap] {
        Dictionary(grouping: marks, by: \.column).sorted { $0.key < $1.key }.flatMap { _, column in
            let pieces = column.map { ($0.name, proxy[$0.bounds]) }.filter { $0.1.height > 0 }.sorted { $0.1.minY < $1.1.minY }
            return zip(pieces, pieces.dropFirst()).compactMap { above, below -> Gap? in
                let height = below.1.minY - above.1.maxY
                guard height > 0.5 else { return nil }
                return Gap(above: above.0, below: below.0,
                           rect: CGRect(x: min(above.1.minX, below.1.minX), y: above.1.maxY,
                                        width: max(above.1.width, below.1.width), height: height))
            }
        }
    }
}

// MARK: - Las hojas de Inicio, centradas

/// En el Duo cerrado, la hora y la cámara viven en una columna a la derecha y las hojas se cargaban a la izquierda. Aquí la
/// hoja usa todo su ancho y solo el título, que queda junto a la cámara, le deja su lugar.
struct HoySheetScreen<Trailing: View, Content: View, Footer: View>: View {
    let title: Text
    var subtitle: Text?
    var isLarge = false
    /// Al cambiar lo de adentro, la hoja no se achica (Cuerpo).
    var keepsHeight = false
    /// Si lo de adentro es tan alto que la hoja llega a la cámara, el encabezado le deja su lugar (las hojas de Cómo vas).
    var clearsCamera = false
    /// La hoja se queda debajo de la cámara y lo que no quepa se desplaza adentro: el título no se mueve al cambiar lo de adentro
    /// (la hoja de un día, que cambia de alto con cada día).
    var staysBelowCamera = false
    /// Un pie que solo a veces va (Cuerpo sin lecturas).
    var showsFooter = true
    /// Un control junto al título.
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer
    @State private var side: CGFloat = 0
    @State private var contentHeight: CGFloat = 0
    /// Algo de la hoja ya pasó por debajo de la hora: solo entonces lleva la sombra del sistema, como en Inicio.
    @State private var scrolledUnder = false
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// Alto del encabezado en una hoja que llega arriba: lo que sigue empieza debajo de la cámara, la hora y la señal.
    private static var belowCamera: CGFloat { 96 }
    /// Lo más alto que puede ser lo de adentro sin que la hoja llegue a la cámara del Duo cerrado.
    private static var roomBelowCamera: CGFloat { 390 }
    /// Eso mismo, contando el aire de arriba y el título.
    private static var tallestBelowCamera: CGFloat {
        CenitSpacing.sheetTop + CenitButtonHeight.minTapTarget + CenitSpacing.sheetGap + roomBelowCamera // diseño: libre — suma lo que ya mide la hoja
    }

    private var beside: Bool { sizeClass == .compact && side > 0 }
    private var reachesCamera: Bool { isLarge || (clearsCamera && contentHeight > Self.roomBelowCamera) }

    var body: some View {
        CenitSheetScreen(title, subtitle: subtitle, fit: isLarge ? .large : keepsHeight ? .contentKeepingHeight : .content,
                         showsFooter: showsFooter, tallest: staysBelowCamera && beside ? Self.tallestBelowCamera : .infinity) {
            HStack(spacing: 0) {
                trailing
                Color.clear.frame(width: beside ? side : 0, height: beside && reachesCamera ? Self.belowCamera : CenitStroke.outline)
            }
        } content: {
            VStack(alignment: .leading, spacing: CenitSpacing.sheetGap) { content }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        } footer: { footer }
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 1 } action: { _, under in scrolledUnder = under }
            .scrollEdgeEffectHidden(!scrolledUnder, for: .all)
            .ignoresSafeArea(.container, edges: sizeClass == .compact && side > 0 ? .horizontal : [])
            .background {
                Color.clear.onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.trailing } action: { side = $0 }
            }
    }
}

extension HoySheetScreen where Trailing == EmptyView {
    init(title: Text, subtitle: Text? = nil, isLarge: Bool = false, @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.init(title: title, subtitle: subtitle, isLarge: isLarge, trailing: { EmptyView() }, content: content, footer: footer)
    }
}

// MARK: - Perfil

/// Tu foto o tu inicial con aro, y encima lo que vive ahí: tu reloj o, si no tienes, los ajustes. Si al reloj le falta algo,
/// la insignia cambia de color.
struct HoyProfileButton: View {
    @Environment(AppModel.self) private var app
    @Query private var profiles: [UserProfile]
    private let watch = WatchStatus.current

    static let badge: CGFloat = 20
    /// Lo que la insignia se asoma del círculo.
    static let badgeOut: CGFloat = 2

    var body: some View {
        let profile = profiles.first
        Button { app.openTu() } label: {
            face(profile)
                .frame(width: CenitButtonHeight.compact, height: CenitButtonHeight.compact)
                .background(CenitColor.fill, in: Circle())
                .cenitClip(Circle())
                .overlay { Circle().strokeBorder(CenitColor.secondaryLabel, lineWidth: CenitStroke.hairline) }
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: watch == .none ? "gearshape.fill" : "applewatch")
                        .cenitFont(.chartLabel, weight: .semibold)
                        .foregroundStyle(CenitColor.background)
                        .frame(width: Self.badge, height: Self.badge)
                        .background(watch == .appMissing ? CenitColor.caution : CenitColor.label, in: Circle())
                        .overlay { Circle().stroke(CenitColor.background, lineWidth: CenitStroke.now) }
                        .offset(x: Self.badgeOut, y: Self.badgeOut)
                }
                .contentShape(Circle())
                // Es un dibujo dentro de un círculo fijo: con letra grande no se desborda.
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .buttonStyle(.cenitPress)
        .accessibilityLabel(Text("Tú, reloj y ajustes"))
        .accessibilityValue(Text(verbatim: watch.value))
    }

    @ViewBuilder
    private func face(_ profile: UserProfile?) -> some View {
        if let image = ProfilePhoto.image(profile?.photoData) {
            image.resizable().scaledToFill()
        } else if let initial = initial(profile), !initial.isEmpty {
            Text(verbatim: initial).cenitFont(.rowTitle).foregroundStyle(CenitColor.label)
        } else {
            Image(systemName: "person.fill").cenitIcon(.inButton).foregroundStyle(CenitColor.label)
        }
    }

    private func initial(_ profile: UserProfile?) -> String? {
        #if DEBUG
        if let demo = LaunchFlags.string("cenitInicial") { return demo }
        #endif
        return UserProfile.initial(of: profile)
    }
}

/// Lo primero al abrir tu perfil: tu reloj y Ajustes, lo que la insignia prometía.
struct TuShortcuts: View {
    let onWatch: () -> Void
    let onSettings: () -> Void

    var body: some View {
        HStack(spacing: HoyRhythm.together) {
            tile("applewatch", Text("Apple Watch"), Text(verbatim: WatchStatus.current.value), onWatch)
            tile("gearshape", Text("Ajustes"), Text("Unidades, descanso y avisos"), onSettings)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func tile(_ icon: String, _ title: Text, _ detail: Text, _ action: @escaping () -> Void) -> some View {
        CenitTile(title, hint: detail, action: action) {
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                CenitIconTile(icon)
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    title.cenitFont(.supporting, weight: .semibold)
                    detail.cenitText(.meta).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

// MARK: - Semana ligera

/// Lo que se dibuja de una semana ligera: sus siete días, cuáles traen ese ejercicio y el día en que regresas a lo de siempre.
struct HoyLightPlan {
    struct Day: Identifiable {
        var id: Date { date }
        var date: Date
        var trains: Bool
        var state: State
        enum State { case past, today, ahead }
    }

    var name: String
    var sets: Int
    var fewer: Int
    /// "80 kg" y "72.5 kg"; nil si solo bajan las series.
    var from: String?
    var to: String?
    var days: [Day]
    var back: Date?

    /// - Parameter weeks: las semanas de Inicio, con los días movidos: de ahí sale qué días toca.
    @MainActor
    init(name: String, key: String, sets: Int, from: String? = nil, to: String? = nil, start: Date, now: Date, weeks: [HoyData]) {
        let calendar = WeekPlan.calendar
        let today = calendar.startOfDay(for: now)
        let trains = Set(weeks.flatMap { week in
            week.days.filter { day in
                day.kind != .rest && day.kind != .missed
                    && week.routine(day.routineKey)?.sortedItems.contains { $0.exercise?.key == key } == true
            }.map { calendar.startOfDay(for: $0.date) }
        })
        self.name = name
        self.sets = max(1, sets)
        fewer = max(1, sets - 1)
        self.from = from
        self.to = to
        let first = calendar.startOfDay(for: start)
        days = (0..<LightWeek.days).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }.map { date in
            Day(date: date, trains: trains.contains(date), state: date < today ? .past : date == today ? .today : .ahead)
        }
        let end = calendar.date(byAdding: .day, value: LightWeek.days, to: first) ?? first
        back = trains.filter { $0 >= end }.min()
    }

    var left: Int { days.count { $0.state != .past } }
}

// MARK: - Cambiar

/// Las palabras de la tarjeta al cambiar de día o de rutina: las de antes se quitan y las nuevas aparecen en su lugar. Nada
/// se encima, nada sube y «Empezar» se queda quieto y blanco.
struct HoyTurn: ViewModifier {
    let id: String
    /// Un panel o una hoja no traen foto que sostenga el cambio: lo de antes se va fundiendo (`HoyDayTurn.leaves`) y no quedan
    /// en blanco.
    var leaves: AnyTransition = .identity
    /// Al abrir la app ya están ahí; solo aparecen cuando cambian.
    @State private var started = false

    func body(content: Content) -> some View {
        ZStack(alignment: .topLeading) {
            content.modifier(HoyFadeIn(isActive: started)).id(id).transition(leaves)
        }
            .onAppear { started = true }
    }
}

/// Lo del día que cambia entero, sin foto que lo sostenga (la hoja de un día, un botón, lo de abajo de la tarjeta): lo de
/// antes se va enseguida, para que no se lea junto con lo nuevo, y lo nuevo entra desde el primer cuadro, para que su lugar
/// nunca se quede vacío.
enum HoyDayTurn {
    /// Cómo se va lo de antes: en 0.1 s. Lo que entra trae lo suyo.
    static func leaves(reduceMotion: Bool) -> AnyTransition {
        .asymmetric(insertion: .identity, removal: .opacity.animation(CenitMotion.animation(CenitMotion.press, reduceMotion: reduceMotion)))
    }

    static func piece(reduceMotion: Bool) -> AnyTransition {
        .asymmetric(insertion: .opacity.animation(CenitMotion.animation(HoyFadeIn.enter, reduceMotion: reduceMotion)),
                    removal: leaves(reduceMotion: reduceMotion))
    }
}

/// Una fecha toma el lugar de otra: la que se va se apaga en la primera mitad y la que llega aparece en la segunda. Nunca se leen
/// encimadas.
struct HoyTakesPlace: ViewModifier, Animatable {
    /// 0: no está. 1: está.
    var share: CGFloat

    nonisolated var animatableData: CGFloat { get { share } set { share = newValue } }
    nonisolated static func words(_ share: CGFloat) -> CGFloat { HoyEase.soft(HoyEase.span(share, 0.55, 1)) }

    func body(content: Content) -> some View { content.opacity(Self.words(share)) }

    static var turn: AnyTransition { .modifier(active: HoyTakesPlace(share: 0), identity: HoyTakesPlace(share: 1)) }
}

struct HoyFadeIn: ViewModifier {
    let isActive: Bool
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    static let enter = Animation.easeOut(duration: 0.2) // diseño: libre — entra lo nuevo

    func body(content: Content) -> some View {
        content.opacity(shown || !isActive ? 1 : 0)
            .onAppear {
                guard isActive else { shown = true; return }
                withAnimation(CenitMotion.animation(Self.enter, reduceMotion: reduceMotion)) { shown = true }
            }
    }
}

// MARK: - Menos tiempo o equipo

/// Un ejercicio y sus series. Lo que hoy no haces se queda en su lugar, apagado: ves qué soltaste.
struct HoyTrimRow: View {
    let original: SessionExercise
    let kept: SessionExercise?
    /// Por qué hoy no va, si no va.
    let reason: Text
    let color: Color

    static let block = CGSize(width: 10, height: 20)
    static let dash: [CGFloat] = [3, 3]

    var body: some View {
        let shown = kept ?? original
        HStack(spacing: CenitSpacing.group) {
            ExerciseThumb(size: .row, key: shown.exerciseID, name: shown.name).opacity(kept == nil ? CenitAlpha.disabled : 1)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: shown.name).cenitFont(.bodyText).lineLimit(1).minimumScaleFactor(CenitShrink.standard)
                    .strikethrough(kept == nil)
                if kept?.replacedExerciseID != nil {
                    Text("en lugar de \(original.name.inSentence)").cenitText(.meta).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(kept == nil ? CenitAlpha.disabled : 1)
            if kept == nil { reason.cenitText(.meta).fixedSize() } else { HStack(spacing: CenitSpacing.inline) {
                ForEach(0..<original.workingSetCount, id: \.self) { index in
                    let isOn = index < (kept?.workingSetCount ?? 0)
                    let shape = RoundedRectangle(cornerRadius: HoyShape.block, style: .continuous)
                    shape.fill(isOn ? color : .clear)
                        .overlay {
                            if !isOn { shape.strokeBorder(CenitColor.secondaryLabel, style: StrokeStyle(lineWidth: CenitStroke.outline, dash: Self.dash)) }
                        }
                        .frame(width: Self.block.width, height: Self.block.height)
                        .scaleEffect(isOn ? 1 : CenitShrink.standard)
                }
            } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: shown.name))
        .accessibilityValue(kept.map { Text("\($0.workingSetCount) de \(original.workingSetCount) series") } ?? reason)
    }
}

/// El tiempo que tienes, en una barra que se arrastra: cada paso son cinco minutos y se siente.
struct HoyTimeBar: View {
    @Binding var stop: Int
    let stops: [Int]
    let last: Int
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let height: CGFloat = CenitButtonHeight.compact
    static let handle = CGSize(width: 6, height: 24)

    var body: some View {
        VStack(spacing: CenitSpacing.item) {
            GeometryReader { proxy in
                let reach = proxy.size.width - Self.height
                let x = Self.height + reach * CGFloat(stop) / CGFloat(max(stops.count - 1, 1))
                ZStack(alignment: .leading) {
                    Capsule().fill(CenitColor.fill)
                    ForEach(stops.indices, id: \.self) { index in
                        Circle().fill(CenitColor.tertiaryLabel).frame(width: CenitSpacing.inline, height: CenitSpacing.inline)
                            .position(x: Self.height / 2 + reach * CGFloat(index) / CGFloat(max(stops.count - 1, 1)), y: Self.height / 2)
                    }
                    Capsule().fill(color).frame(width: x)
                        .overlay(alignment: .trailing) {
                            Capsule().fill(CenitColor.background).frame(width: Self.handle.width, height: Self.handle.height)
                                .padding(.trailing, (Self.height - Self.handle.width) / 2)
                        }
                }
                .contentShape(Capsule())
                .gesture(
                    DragGesture(minimumDistance: 0).onChanged { value in
                        let share = (value.location.x - Self.height / 2) / max(reach, 1)
                        let next = min(last, max(0, Int((share * CGFloat(stops.count - 1)).rounded())))
                        guard next != stop else { return }
                        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { stop = next }
                    }
                )
            }
            .frame(height: Self.height)
            HStack {
                Text("\(stops[0]) min")
                Spacer(minLength: 0)
                Text("completa", comment: "La barra de tiempo: la rutina entera")
            }
            .cenitText(.meta)
        }
        .sensoryFeedback(.selection, trigger: stop)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Tiempo disponible"))
        .accessibilityValue(Text("\(stops[stop]) min"))
        .accessibilityAdjustableAction { direction in
            stop = min(last, max(0, stop + (direction == .increment ? 1 : -1)))
        }
        .accessibilityIdentifier("inicio.tiempo")
    }
}
