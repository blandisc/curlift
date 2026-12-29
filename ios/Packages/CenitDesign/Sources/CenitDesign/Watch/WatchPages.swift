import SwiftUI

// Las páginas del reloj que no son de la serie: el inicio, Controles, «¿Terminar?», «Terminando…» y «Corregir». Viven en el
// paquete para que la prueba del riel las dibuje en cada reloj como las otras: antes estaban en la app y sus defectos (un
// botón cortado abajo, una fila de arriba encima del cristal) no los veía ninguna prueba. La app solo les pone los datos y
// las acciones.

/// Lo que se puede tocar sin entrenar: lo de arriba compite por el alto y lo de abajo queda fijo. Dentro de un `ScrollView`
/// en el reloj; quieta en la prueba del riel (`ImageRenderer` no dibuja lo que va dentro de un `ScrollView`).
struct WatchScrollPage<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.watchStaticList) private var staticList

    var body: some View {
        if staticList {
            content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            ScrollView { content }
        }
    }
}

// MARK: - El inicio

/// Fuera del entrenamiento: «Hoy» en el color del tipo, la rutina en grande, cuántos ejercicios y los primeros con su carga,
/// y «Empezar». Al terminar sin iPhone, «Terminaste» y «Cerrar».
public struct WatchStartContent {
    public var top: String
    /// «Hoy» en el color del tipo; sin rutina, en gris.
    public var topIsAccent: Bool
    /// La rutina («Empuje B») o, sin ella, lo que pasa («Abre Cénit en tu iPhone»).
    public var line: String
    public var lineIsTitle: Bool
    public var caption: String
    /// Todos los ejercicios con su carga («Press inclinado», «34 kg × 10»): se ven los que caben (dos, uno o ninguno) y
    /// «+N más».
    public var exercises: [(name: String, load: String)]
    /// «2 sesiones esperando» y su detalle, en lugar de los ejercicios.
    public var waiting: (title: String, detail: String)?
    /// «Empezar» (con la marca del doble toque) o «Cerrar». Nil: sin botón (sin rutina no hay qué empezar).
    public var action: String?
    public var actionMark: Bool
    /// Un enlace bajo el botón («Salir sin guardar»), con su aire (`linkTouchAbove`).
    public var link: String?
    /// El enlace en gris cuando no deshace nada («Entrenar libre»); en rojo, cuando sí.
    public var linkIsDestructive: Bool
    public var rail: WatchRailMode
    /// El ícono de lo que pasó («Guardado en Salud» con su palomita, «Salud no lo guardó» con el corazón tachado).
    public var symbol: String?
    /// Lo que se siente al llegar (bien o un aviso). Nil: nada.
    public var feedback: SensoryFeedback?
    /// Algo pasa («Conectando con tu iPhone»): los puntos que esperan, junto a lo que pasa.
    public var waits = false
    var showsDiscardOutcome = false

    public init(top: String, topIsAccent: Bool, line: String, lineIsTitle: Bool, caption: String,
                exercises: [(name: String, load: String)] = [], waiting: (title: String, detail: String)? = nil,
                action: String?, actionMark: Bool = true, link: String? = nil, linkIsDestructive: Bool = true,
                rail: WatchRailMode = .none) {
        self.top = top
        self.topIsAccent = topIsAccent
        self.line = line
        self.lineIsTitle = lineIsTitle
        self.caption = caption
        self.exercises = exercises
        self.waiting = waiting
        self.action = action
        self.actionMark = actionMark
        self.link = link
        self.linkIsDestructive = linkIsDestructive
        self.rail = rail
    }

    /// RETOMAR-A: el reloj cerró la app a media rutina; se pregunta en lugar de cerrarla callado.
    public static func leftHalfway(routine: String, done: Int, total: Int, minutesAgo: Int) -> Self {
        Self(top: WatchText.leftHalfway, topIsAccent: true, line: routine, lineIsTitle: true,
             caption: WatchText.glued("\(WatchText.setsOf(done, total)) · \(WatchText.minutesAgo(minutesAgo).replacingOccurrences(of: " ", with: "\u{00A0}"))"),
             action: WatchText.resume, actionMark: false, link: WatchText.finish, linkIsDestructive: false)
    }

    public static func connectingToPhone(phoneSilent: Bool = false) -> Self {
        var content = Self(top: "Curlift", topIsAccent: false,
                           line: phoneSilent ? WatchText.phoneUnreachable : WatchText.connecting,
                           lineIsTitle: false,
                           caption: phoneSilent ? "" : WatchText.loadingPhoneWorkout,
                           action: nil)
        content.waits = !phoneSilent
        return content
    }
}

/// Lo que pasó con el entrenamiento, después del final: se dice con «Listo» en la pantalla del inicio, en lugar de volver
/// callado (o de seguir pidiendo «Guardar en Salud» cuando ya se guardó o se descartó).
public enum WatchOutcome: String, Hashable, Sendable, CaseIterable {
    /// Con iPhone: el iPhone lo guardó y el reloj, en Salud.
    case savedToHealth
    /// En el reloj o en el iPhone.
    case discarded
    /// Sin iPhone: se guardó en Salud desde el reloj y llega a Cénit después.
    case savedOnWatch
    /// Salud no lo guardó; las series sí llegan a Cénit.
    case healthFailed
    /// Sin permiso de Salud; las series sí quedan en Cénit.
    case healthDenied
    /// Descartaste en el reloj y el iPhone aún no lo confirma.
    case discardPending
    /// El iPhone descartó mientras entrenabas en el reloj.
    case discardedOnPhone
    /// Sin series no se guarda nada.
    case noSets
    /// Saliste sin guardar con el iPhone sin contestar.
    case leftOnPhone
    /// Salud dejó de medir a media sesión (otra app la tomó); guardó solo una parte.
    case healthIncomplete

    public var title: String {
        switch self {
        case .savedToHealth: WatchText.savedToHealth
        case .discarded: WatchText.discarded
        case .savedOnWatch: WatchText.savedOnYourWatch
        case .healthFailed: WatchText.healthSaveFailed
        case .healthDenied: WatchText.noHealthPermission
        case .discardPending: WatchText.discardPending
        case .discardedOnPhone: WatchText.discardedOnPhone
        case .noSets: WatchText.notSaved
        case .leftOnPhone: WatchText.leftWithoutSaving
        case .healthIncomplete: WatchText.healthIncomplete
        }
    }

    /// Lo de abajo; guardado en Salud, lo que se hizo («42 min · 16 series»).
    public func detail(stats: String) -> String {
        switch self {
        case .savedToHealth: stats
        case .discarded: WatchText.notSavedAnywhere
        case .savedOnWatch: WatchText.arrivesLater
        case .healthFailed: WatchText.setsStayInCenit
        case .healthDenied: WatchText.setsStayInCenit
        case .discardPending: WatchText.discardWhenNear
        case .discardedOnPhone: WatchText.notSavedAnywhere
        case .noSets: WatchText.noSets
        case .leftOnPhone: WatchText.finishOnPhoneIfOpen
        case .healthIncomplete: WatchText.healthStoppedMidway
        }
    }

    /// El ícono de lo que pasó.
    public var symbol: String? {
        switch self {
        case .savedToHealth, .savedOnWatch: WatchMetrics.successSymbol
        case .healthFailed, .healthDenied, .healthIncomplete: WatchMetrics.healthOffSymbol
        case .discarded, .discardedOnPhone, .leftOnPhone: WatchMetrics.discardSymbol
        case .discardPending: WatchMetrics.phoneNoticeSymbol
        case .noSets: nil
        }
    }

    /// Lo que se siente: bien al guardar; un aviso si Salud no guardó.
    public var feedback: SensoryFeedback? {
        switch self {
        case .savedToHealth, .savedOnWatch: .success
        case .healthFailed, .healthDenied, .healthIncomplete: .warning
        default: nil
        }
    }

    /// Lo que vino a menos: en gris, no en el color del tipo.
    var isQuiet: Bool { [.discarded, .discardPending, .discardedOnPhone, .noSets, .leftOnPhone].contains(self) }
}

extension WatchStartContent {
    /// El inicio que dice cómo terminó: «Terminaste», lo que pasó, el detalle y «Listo». Lo que vino a menos (descartado,
    /// sin series) no dice «Terminaste»; va solo lo que pasó.
    public static func outcome(_ outcome: WatchOutcome, stats: String) -> WatchStartContent {
        var content = WatchStartContent(top: outcome.isQuiet ? "" : WatchText.finished, topIsAccent: !outcome.isQuiet,
                                        line: outcome.title, lineIsTitle: false, caption: outcome.detail(stats: stats),
                                        action: WatchText.close)
        content.symbol = outcome.symbol
        content.showsDiscardOutcome = outcome == .discarded || outcome == .discardedOnPhone
        content.feedback = outcome.feedback
        return content
    }
}

public struct WatchStartScreen: View {
    public var content: WatchStartContent
    public var onAction: () -> Void
    public var onLink: () -> Void

    @Environment(\.watchScreenSize) private var screenSize
    @Environment(\.trainingType) private var type
    @Environment(\.isLuminanceReduced) private var reduced
    @State private var shown = false

    public init(_ content: WatchStartContent, onAction: @escaping () -> Void = {}, onLink: @escaping () -> Void = {}) {
        self.content = content
        self.onAction = onAction
        self.onLink = onLink
    }

    private var leading: CGFloat { WatchMetrics.padding(for: screenSize, hasRail: content.rail != .none).leading }
    private var routineInset: CGFloat {
        guard content.topIsAccent, content.lineIsTitle, !content.top.isEmpty else { return 0 }
        return WatchMetrics.topInset(for: screenSize, leading: leading)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Solo lo de arriba compite por el alto; se ven los ejercicios que caben (dos o uno; al menos uno) y «+N
            // más», y el botón queda fijo abajo.
            Group {
                if content.showsDiscardOutcome {
                    WatchScrollPage { discardOutcome }
                } else {
                    ViewThatFits(in: .vertical) {
                        ForEach(Array(stride(from: min(content.exercises.count, WatchMetrics.idleExercises), through: 0, by: -1)),
                                id: \.self) { shown in
                            // RUTINA-A: un ejercicio aunque «+2 más» no quepa y, si ni ese cabe, tampoco «+2 más» solo: el
                            // renglón de arriba ya dice cuántos son.
                            if shown == 0, !content.exercises.isEmpty { top(showing: 1, counting: false) }
                            top(showing: shown, counting: shown > 0)
                        }
                        // Con el aviso de lo que espera en el iPhone, en el de 42 mm se va primero «5 ejercicios».
                        if content.waiting != nil { top(showing: 0, caption: false) }
                    }
                }
            }
            // `minHeight: 0`: lo de arriba nunca empuja el botón hacia el cristal (la prueba del riel ve si algo queda debajo).
            .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
            if content.action != nil || content.link != nil {
                WatchActionBar(leading: leading, hasLink: content.link != nil && content.action != nil) {
                    if let action = content.action {
                        WatchPrimaryButton(action, mark: content.actionMark ? nil : false, reduced: reduced, action: onAction)
                    } else if let link = content.link {
                        Button(link, action: onLink).buttonStyle(WatchLinkStyle(destructive: content.linkIsDestructive))
                    }
                } link: {
                    if let link = content.link {
                        // En rojo: deshace lo que empezó el iPhone; en gris, otra forma de empezar.
                        Button(link, action: onLink).buttonStyle(WatchLinkStyle(destructive: content.linkIsDestructive))
                    }
                }
                .layoutPriority(1)
            }
        }
        .watchPagePadding(WatchMetrics.padding(for: screenSize, hasRail: content.rail != .none))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            ZStack {
                WatchBackground()
                WatchRail(content.rail)
            }
        }
        // Lo que pasó también se siente: bien, o un aviso.
        .sensoryFeedback(trigger: shown) { _, now in now ? content.feedback : nil }
        .onAppear { shown = true }
    }

    private var discardOutcome: some View {
        WatchClockHeader(leading: leading) {
            EmptyView()
        } below: {
            HStack(alignment: .firstTextBaseline, spacing: WatchMetrics.gapS) {
                Image(systemName: WatchMetrics.discardSymbol)
                    .watchFont(.note)
                    .foregroundStyle(Color(watch: WatchMetrics.secondary))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: WatchMetrics.gapXS) {
                    Text(verbatim: content.line)
                        .watchFont(.reading)
                        .foregroundStyle(Color(watch: WatchMetrics.label))
                        .watchUncut(content.line, lines: 3)
                        .accessibilityAddTraits(.isHeader)
                    Text(verbatim: content.caption)
                        .watchFont(.note)
                        .foregroundStyle(Color(watch: WatchMetrics.secondary))
                        .watchUncut(content.caption, lines: 4)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, WatchMetrics.gapS)
        }
        .watchMeasured("texto")
    }

    private func top(showing shown: Int, caption showsCaption: Bool = true, counting: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if content.top.isEmpty {
                // Lo que vino a menos no dice «Terminaste»: lo que pasó va en la fila de la hora.
                lineTitle
            } else {
                WatchClockTitle(content.top, role: .reading,
                                color: content.topIsAccent ? type.plateColor : Color(watch: WatchMetrics.secondary),
                                leading: leading + routineInset)
                lineTitle.padding(.top, WatchMetrics.gapS)
            }
            if content.waits { WatchWaitingDots().padding(.top, WatchMetrics.gapS) }
            if showsCaption, !content.caption.isEmpty {
                // Hasta en tres renglones: lo que pasó al terminar es largo («Salud dejó de medir a media sesión»).
                captionText
                    .watchFont(.note)
                    .foregroundStyle(Color(watch: WatchMetrics.secondary))
                    // Con lo que pasó en la fila de la hora, el texto empieza donde ese título.
                    .padding(.leading, content.top.isEmpty ? WatchMetrics.topInset(for: screenSize, leading: leading) : 0)
                    .padding(.top, WatchMetrics.gapXS)
            }
            if let waiting = content.waiting {
                waitingNotice(waiting)
                    .padding(.top, WatchMetrics.gapM)
            } else if !content.exercises.isEmpty {
                exerciseList(shown, counting: counting)
                    .padding(.top, WatchMetrics.gapM)
            }
        }
        .padding(.leading, routineInset)
        .watchMeasured("texto")
    }

    /// TEXTOS-A: dos datos («2 de 6 series · hace 12 min») van en un renglón o en dos, sin el punto suelto al partirse.
    @ViewBuilder private var captionText: some View {
        let parts = content.caption.components(separatedBy: "\u{00A0}· ")
        if parts.count == 2 {
            ViewThatFits(in: .horizontal) {
                Text(verbatim: content.caption).fixedSize()
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(parts, id: \.self) { part in
                        Text(verbatim: part).watchUncut(part, lines: 2).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: content.caption))
        } else {
            Text(verbatim: content.caption)
                .watchUncut(content.caption, lines: 3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// La rutina en el título; lo que pasó, con su ícono.
    @ViewBuilder private var lineTitle: some View {
        let text = Group {
            if let symbol = content.symbol {
                Text("\(Image(systemName: symbol)) \(content.line)")
            } else {
                Text(verbatim: content.line)
            }
        }
        .watchFont(content.lineIsTitle ? .title : .reading)
        .foregroundStyle(Color(watch: WatchMetrics.label))
        if content.top.isEmpty {
            WatchClockHeader(leading: leading) {
                text.fixedSize()
            } below: {
                text.watchUncut(content.line, lines: 2, minimumScale: CenitShrink.slight)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityAddTraits(.isHeader)
        } else {
            text.watchUncut(content.line, lines: 2, minimumScale: CenitShrink.slight)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
    }

    /// Los primeros ejercicios con su carga («Press banca 80 kg × 8») y «+3 más», separados por líneas finas.
    private func exerciseList(_ shown: Int, counting: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(content.exercises.prefix(shown).enumerated()), id: \.offset) { _, exercise in
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: exercise.name).cenitExerciseName()
                        .foregroundStyle(Color(watch: WatchMetrics.label))
                    Spacer(minLength: WatchMetrics.gapM)
                    Text(verbatim: exercise.load)
                        .foregroundStyle(Color(watch: WatchMetrics.secondary))
                        .watchUncut(exercise.load)
                        .fixedSize()
                }
                .padding(.vertical, WatchMetrics.gapS)
                .overlay(alignment: .top) { WatchHairline() }
            }
            if counting, content.exercises.count > shown {
                let more = WatchText.more(content.exercises.count - shown)
                Text(verbatim: more)
                    .foregroundStyle(Color(watch: WatchMetrics.secondary))
                    .watchUncut(more)
                    .padding(.vertical, WatchMetrics.gapS)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .top) { WatchHairline() }
            }
        }
        .watchFont(.note)
    }

    /// «2 sesiones esperando · Abre Cénit en tu iPhone para verlas en tu historial».
    private func waitingNotice(_ waiting: (title: String, detail: String)) -> some View {
        VStack(alignment: .leading, spacing: WatchMetrics.gapXS) {
            Text(verbatim: waiting.title)
                .watchFont(.reading)
                .foregroundStyle(Color(watch: WatchMetrics.review))
                .watchUncut(waiting.title, minimumScale: CenitShrink.slight)
            Text(verbatim: waiting.detail)
                .watchFont(.note)
                .foregroundStyle(Color(watch: WatchMetrics.secondary))
                .watchUncut(waiting.detail, lines: 3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, WatchMetrics.gapM)
        .overlay(alignment: .top) { WatchHairline() }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Controles

/// Una tecla de Controles: ícono arriba en el color del tipo y la palabra abajo.
public struct WatchControlTile: Identifiable {
    public var id: String { title }
    public var symbol: String
    public var title: String
    /// «Pausar»: entera en el color del tipo, sobre su tono suave.
    public var tinted: Bool
    public var enabled: Bool
    public var action: () -> Void

    public init(symbol: String, title: String, tinted: Bool = false, enabled: Bool = true, action: @escaping () -> Void) {
        self.symbol = symbol
        self.title = title
        self.tinted = tinted
        self.enabled = enabled
        self.action = action
    }
}

/// Controles: el nombre de la rutina en la fila de la hora, cuatro teclas y abajo «Pausar» (un círculo en el color del tipo)
/// junto a «Terminar», en rojo, que pregunta antes. «Otro ejercicio» es una de las cuatro teclas y «Pausar» bajó a la barra,
/// para que «Terminar» se vea sin desplazar en todo reloj. Igual con y sin iPhone: sin iPhone, «Descartar» va dentro de
/// «¿Terminar?».
public struct WatchControlsScreen: View {
    public var title: String
    public var tiles: [WatchControlTile]
    public var finish: String
    public var onFinish: () -> Void
    /// «Pausar» o «Seguir», en un círculo a la izquierda de «Terminar».
    public var pause: WatchControlTile?

    @Environment(\.watchScreenSize) private var screenSize
    @Environment(\.trainingType) private var type
    @ScaledMetric(relativeTo: .footnote) private var labelScale: CGFloat = 100
    @ScaledMetric(relativeTo: .headline) private var tileScale: CGFloat = 100

    public init(title: String, tiles: [WatchControlTile], pause: WatchControlTile? = nil, finish: String,
                onFinish: @escaping () -> Void) {
        self.title = title
        self.tiles = tiles
        self.pause = pause
        self.finish = finish
        self.onFinish = onFinish
    }

    private var labelSize: CGFloat { WatchMetrics.tileLabel(for: screenSize) * labelScale / 100 }
    private var page: EdgeInsets { WatchMetrics.padding(for: screenSize, hasRail: false) }

    public var body: some View {
        WatchScrollPage {
            VStack(alignment: .leading, spacing: 0) {
                // En la fila de la hora, con la curva medida desde la orilla de esta página (16, no la del riel).
                WatchClockTitle(title, role: .note, color: Color(watch: WatchMetrics.secondary),
                                leading: WatchMetrics.actionsLeading)
                Grid(horizontalSpacing: WatchMetrics.tileSpacing(for: screenSize),
                     verticalSpacing: WatchMetrics.tileSpacing(for: screenSize)) {
                    ForEach(Array(stride(from: 0, to: tiles.count, by: 2)), id: \.self) { i in
                        GridRow {
                            ForEach(tiles[i..<min(i + 2, tiles.count)]) { tileView($0) }
                        }
                    }
                }
                // Lote 6: 2 bajo el nombre (con el aire de 8 de las teclas, el de 4 empujaba «Terminar» al ras).
                .padding(.top, WatchMetrics.gapXS)
                .watchMeasured("texto")
                // Lote 6: «Terminar» fijo abajo, a la distancia del borde que pide la curva, como en toda pantalla (en la
                // lista que se desplaza quedaba donde terminaban las teclas: al ras en el de 42 mm, 30 pt arriba en el Ultra).
                Spacer(minLength: 0)
                WatchActionBar(leading: WatchMetrics.actionsLeading) {
                    HStack(spacing: WatchMetrics.buttonSpacing) {
                        if let pause {
                            Button(action: pause.action) {
                                Image(systemName: pause.symbol).accessibilityLabel(Text(verbatim: pause.title))
                            }
                            .buttonStyle(WatchButtonStyle(.tinted(type.plateColor), shape: .circle))
                            .frame(width: WatchMetrics.buttonHeight)
                            .disabled(!pause.enabled)
                            .accessibilityIdentifier("controles-pausa")
                        }
                        Button(finish, action: onFinish)
                            .buttonStyle(WatchButtonStyle(.tinted(Color(watch: WatchMetrics.destructive))))
                            .accessibilityIdentifier("controles-terminar")
                    }
                }
            }
            .frame(minHeight: screenSize.height - page.top - page.bottom, alignment: .top)
            // Sin hueco arriba: el nombre va en la fila de la hora. Sin el lugar del riel: aquí no hay riel.
            .watchPagePadding(page)
        }
        // Sin el margen del sistema a los lados (dejaba todo 2 pt más adentro).
        .ignoresSafeArea(edges: [.top, .horizontal])
        .background { WatchBackground() }
    }

    /// Una tecla cuadrada. En el de 42 mm, más baja, con menos aire y la palabra a 12 (lote 3: «Siguiente ejercicio» iba en
    /// dos renglones y «Terminar» quedaba al ras). Todas guardan lugar para dos renglones: la fila queda pareja y nada se
    /// corta.
    private func tileView(_ tile: WatchControlTile) -> some View {
        Button(action: tile.action) {
            // Sin aire entre ícono y palabra: el `Spacer` ya los separa (lote 6).
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: tile.symbol)
                    .font(.watchTitle(WatchMetrics.tileIcon(for: screenSize)))
                    .foregroundStyle(type.plateColor)
                Spacer(minLength: 0)
                ZStack(alignment: .bottomLeading) {
                    Text(verbatim: "1\n2").font(.watchTitle(labelSize)).hidden().accessibilityHidden(true)
                    Text(verbatim: tile.title)
                        .font(.watchTitle(labelSize))
                        .watchUncut(tile.title, lines: 2, minimumScale: WatchMetrics.minimumText / labelSize)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: tile.title))
            }
            .padding(WatchMetrics.tilePadding(for: screenSize))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .buttonStyle(WatchTileStyle(fill: tile.tinted ? type.plateColor.opacity(WatchMetrics.tintFill) : nil,
                                    label: tile.tinted ? type.plateColor : Color(watch: WatchMetrics.label),
                                    minHeight: WatchMetrics.tileHeight(for: screenSize) * tileScale / 100))
        .disabled(!tile.enabled)
        .opacity(tile.enabled ? 1 : WatchMetrics.rowDoneOpacity)
    }
}

// MARK: - ¿Terminar?

/// "¿Terminar el entrenamiento?": arriba lo que llevas (tiempo y series); «Terminar» en rojo es el botón y seguir es el
/// enlace de abajo. Sin la X: una sola forma de volver. «¿Descartar?» dice lo mismo (lo que se pierde) y los botones quedan
/// fijos abajo, sin desplazar.
public struct WatchFinishConfirmation: View {
    /// «¿Terminar?» o, sin iPhone, «¿Descartar?» (corta, como «¿Terminar?», para que quepa junto a
    /// la hora: en dos renglones empujaba «42 min» y «6 series» debajo del botón).
    public var title: String
    public var detail: String?
    public var action: String
    public var progress: (done: Int, total: Int)?
    /// Cuándo empezó: «31 min» en grande.
    public var since: Date?
    /// El enlace de abajo: «Seguir entrenando» o, en el final, «Volver al resumen».
    public var keep: String
    public var finish: () -> Void
    public var keepTraining: () -> Void
    /// Sin iPhone, «Descartar» en rojo debajo de «Seguir entrenando»; lleva a «¿Descartar?». Nil: no va.
    public var discard: (() -> Void)?

    @Environment(\.watchScreenSize) private var screenSize
    @ScaledMetric(relativeTo: .largeTitle) private var heroScale: CGFloat = 100

    public init(title: String = WatchText.finishShort, detail: String? = nil, action: String = WatchText.finish,
                progress: (done: Int, total: Int)?, since: Date? = nil, keep: String = WatchText.keepTraining,
                finish: @escaping () -> Void, keepTraining: @escaping () -> Void, discard: (() -> Void)? = nil) {
        self.title = title
        self.discard = discard
        self.keep = keep
        self.detail = detail
        self.action = action
        self.progress = progress
        self.since = since
        self.finish = finish
        self.keepTraining = keepTraining
    }

    /// QUITAR-A: quitar una serie ya hecha pregunta antes, con la misma pregunta que «¿Terminar?».
    public static func removingSet(_ number: Int, load: String, remove: @escaping () -> Void,
                                   keep: @escaping () -> Void) -> Self {
        Self(title: WatchText.removeQuestion, detail: WatchText.glued("\(WatchText.setNumber(number)) · \(load)"),
             action: WatchText.remove, progress: nil, keep: WatchText.goBack, finish: remove, keepTraining: keep)
    }

    private var leading: CGFloat { WatchMetrics.padding(for: screenSize, hasRail: false).leading }

    private var inset: CGFloat { WatchMetrics.topInset(for: screenSize, leading: leading) }

    private var minutes: Int? { since.map { max(0, Int(Date.now.timeIntervalSince($0) / 60)) } }
    private var setsLine: String? { detail ?? progress.map { WatchText.setsOf($0.done, $0.total) } }

    /// Arriba lo que llevas: los minutos en grande y las series; `compact`, todo en la nota.
    private func summary(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: WatchMetrics.gapM) {
            // En la fila de la hora, como Controles: sin la X ya no hay barra arriba que guarde lugar.
            WatchClockTitle(title, leading: leading + inset)
            if compact {
                let parts = [minutes.map { "\($0.formatted()) \(WatchText.minutes)" }, setsLine].compactMap { $0 }
                note(WatchText.glued(parts.joined(separator: " · ")))
            } else {
                // Lote 6: las series pegadas a los minutos (4, no 8): con 8, en el de 46 mm sin iPhone la forma grande no
                // cabía por menos de 1 pt y caía a la compacta, con un hueco de 60 pt.
                VStack(alignment: .leading, spacing: WatchMetrics.gapS) {
                    if let minutes {
                        let size = WatchMetrics.secondNumber(for: screenSize) * heroScale / 100
                        HStack(alignment: .firstTextBaseline, spacing: WatchMetrics.gapS) {
                            Text(verbatim: minutes.formatted())
                                .font(.watchFigure(size))
                                .foregroundStyle(Color(watch: WatchMetrics.label))
                                .padding(.vertical, -WatchMetrics.figureTrim(size))
                            Text(verbatim: WatchText.minutes)
                                .watchFont(.reading)
                                .foregroundStyle(Color(watch: WatchMetrics.readingColor))
                        }
                        .lineLimit(1)
                        .accessibilityElement(children: .combine)
                    }
                    if let setsLine { note(setsLine) }
                }
            }
        }
        // La nota y los minutos empiezan en la orilla del título (la curva del cristal lo mete un poco).
        .padding(.leading, inset)
    }

    private func note(_ line: String) -> some View {
        Text(verbatim: line)
            .watchFont(.note)
            .foregroundStyle(Color(watch: WatchMetrics.secondary))
            .watchUncut(line, lines: 2)
            .fixedSize(horizontal: false, vertical: true)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Con «Descartar» abajo, en el reloj chico los minutos bajan a la nota junto a las series («5 min · 1 de 6
            // series») antes que quedar debajo de «Terminar».
            Group {
                if discard == nil {
                    summary(compact: false)
                } else {
                    ViewThatFits(in: .vertical) {
                        summary(compact: false)
                        summary(compact: true)
                    }
                }
            }
            .watchMeasured("texto")
            .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
            WatchActionBar(leading: leading, hasLink: true, links: discard == nil ? 1 : 2) {
                Button(action, action: finish)
                    .buttonStyle(WatchButtonStyle(.tinted(Color(watch: WatchMetrics.destructive))))
            } link: {
                VStack(spacing: WatchMetrics.linkTouchAbove) {
                    Button(keep, action: keepTraining).buttonStyle(WatchLinkStyle())
                    if let discard {
                        Button(WatchText.discard, action: discard).buttonStyle(WatchLinkStyle(destructive: true))
                    }
                }
            }
            .layoutPriority(1)
        }
        .watchPagePadding(WatchMetrics.padding(for: screenSize, hasRail: false))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Lote 4: va en una hoja, y la hoja deja un margen abajo; con él los botones subían dos veces (la franja ya sube
        // lo que pide el cristal) y «Descartar» tapaba «5 min» y «1 de 6 series».
        .ignoresSafeArea()
        .background { WatchBackground() }
        #if !os(macOS)
        .toolbar(.hidden, for: .navigationBar)
        #endif
    }
}

// MARK: - Terminando…

/// «Terminando…»: confirmaste «Terminar» y el iPhone todavía no contesta. Si a los 8 s sigue sin contestar, la salida:
/// terminar en el reloj (toda espera tiene salida). Los puntos que esperan dicen que algo pasa.
public struct WatchFinishingView: View {
    public var since: Date
    /// La hora quieta de una demo (nil: la del reloj).
    public var now: Date?
    public var finishOnWatch: () -> Void

    @Environment(\.watchScreenSize) private var screenSize

    /// Lo que se le da al iPhone antes de ofrecer la salida.
    public static var patience: TimeInterval { 8 }

    public init(since: Date, now: Date? = nil, finishOnWatch: @escaping () -> Void) {
        self.since = since
        self.now = now
        self.finishOnWatch = finishOnWatch
    }

    private var leading: CGFloat { WatchMetrics.padding(for: screenSize, hasRail: false).leading }

    public var body: some View {
        TimelineView(.periodic(from: since, by: 1)) { context in
            let waited = (now ?? context.date).timeIntervalSince(since) >= Self.patience
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: WatchMetrics.gapM) {
                    WatchClockTitle(WatchText.finishing, leading: leading)
                    if !waited { WatchWaitingDots().padding(.leading, WatchMetrics.gapXS) }
                    let note = waited ? WatchText.phoneNotAnswering : WatchText.tellingPhone
                    Text(verbatim: note)
                        .watchFont(.note)
                        .foregroundStyle(Color(watch: WatchMetrics.secondary))
                        .watchUncut(note, lines: 4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .watchMeasured("texto")
                .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
                if waited {
                    WatchActionBar(leading: leading) {
                        WatchPrimaryButton(WatchText.finishOnWatch, mark: false, action: finishOnWatch)
                    }
                    .layoutPriority(1)
                }
            }
            .watchPagePadding(WatchMetrics.padding(for: screenSize, hasRail: false))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            // Lote 4: hasta la orilla, como las demás (con el margen del sistema, «Terminar en el reloj» tapaba «Tu iPhone
            // no contesta.»).
            .ignoresSafeArea()
            .background { WatchBackground() }
        }
    }
}

// MARK: - Corregir

/// «Corregir serie 3» (lote 3): el peso y las reps de la serie que contó el reloj. Se toca uno y la corona lo mueve (la
/// corona la pone la app): el elegido va en grande y en el color del tipo, con la marca de la corona.
public struct WatchLoadEditorScreen: View {
    public enum Field: Hashable, Sendable { case weight, reps }

    public var title: String
    public var weight: String
    public var reps: String
    public var field: Field
    /// Una línea bajo los números que dice cómo se cambian (tocar el peso; cuánto salta la corona).
    public var hint: String?
    public var onSelect: (Field) -> Void
    public var onSave: () -> Void
    public var onDiscard: () -> Void

    @Environment(\.watchScreenSize) private var screenSize
    @Environment(\.trainingType) private var type
    @Environment(\.isLuminanceReduced) private var reduced
    @ScaledMetric(relativeTo: .largeTitle) private var heroScale: CGFloat = 100

    public init(title: String = WatchText.change, weight: String, reps: String, field: Field, hint: String? = nil,
                onSelect: @escaping (Field) -> Void = { _ in }, onSave: @escaping () -> Void = {},
                onDiscard: @escaping () -> Void = {}) {
        self.title = title
        self.weight = weight
        self.reps = reps
        self.field = field
        self.hint = hint
        self.onSelect = onSelect
        self.onSave = onSave
        self.onDiscard = onDiscard
    }

    private var leading: CGFloat { WatchMetrics.padding(for: screenSize, hasRail: false).leading }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: WatchMetrics.gapS) {
                WatchClockTitle(title, leading: leading)
                HStack(alignment: .bottom, spacing: WatchMetrics.buttonSpacing) {
                    column(WatchText.weight, value: weight, selected: field == .weight) { onSelect(.weight) }
                    column(WatchText.repsTitle, value: reps, selected: field == .reps) { onSelect(.reps) }
                }
                if let hint {
                    Text(verbatim: hint)
                        .watchFont(.note)
                        .foregroundStyle(Color(watch: WatchMetrics.secondary))
                        .watchUncut(hint, minimumScale: CenitShrink.standard)
                }
            }
            .watchMeasured("texto")
            .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
            WatchActionBar(leading: leading, hasLink: true) {
                WatchPrimaryButton(WatchText.save, mark: false, reduced: reduced, action: onSave)
            } link: {
                Button(WatchText.notASet, role: .destructive, action: onDiscard).buttonStyle(WatchLinkStyle(destructive: true))
            }
            .layoutPriority(1)
        }
        .watchPagePadding(WatchMetrics.padding(for: screenSize, hasRail: false))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Lote 4: va en una hoja; con sus márgenes no cabía y «Guardar» quedaba encima del título y de los campos.
        .ignoresSafeArea()
        .background {
            if !reduced { WatchCrownMark(color: type.plateColor) }
        }
        .background { WatchBackground() }
    }

    private func column(_ title: String, value: String, selected: Bool, select: @escaping () -> Void) -> some View {
        let baseSize = WatchMetrics.secondNumber(for: screenSize) * heroScale / 100
        let size = selected ? baseSize : WatchMetrics.secondaryFigure(for: baseSize)
        return Button(action: select) {
            VStack(spacing: WatchMetrics.gapXS) {
                Text(verbatim: title)
                    .watchFont(.note)
                    .foregroundStyle(Color(watch: WatchMetrics.secondary))
                    .watchUncut(title, minimumScale: CenitShrink.standard)
                Text(verbatim: value)
                    .font(.watchFigure(size))
                    .foregroundStyle(selected ? type.plateColor : Color(watch: WatchMetrics.label))
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(WatchMetrics.figureMinimumScale(for: size))
                    .animation(CenitMotion.tick, value: selected)
            }
            .padding(.vertical, WatchMetrics.gapM)
        }
        .buttonStyle(WatchTileStyle(fill: selected ? nil : .clear, minHeight: WatchMetrics.buttonHeight,
                                    radius: WatchMetrics.rowRadius, reduced: reduced))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityValue(Text(verbatim: value))
    }
}
