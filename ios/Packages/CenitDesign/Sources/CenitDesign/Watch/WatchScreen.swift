import SwiftUI

extension View {
    /// Topa el tamaño de la letra (Dynamic Type) a lo que cabe en la pantalla de este reloj. Va en la raíz, por FUERA de
    /// las pantallas: un `@ScaledMetric` lee la letra de afuera de su vista, así que un tope dentro de su `body` no lo
    /// alcanza (así estaba: el tope no topaba y en el de 42 mm el descanso llegaba al cristal; la prueba del halo lo midió).
    public func watchTextCap() -> some View { modifier(WatchTextCap()) }

    /// Los botones de abajo de una pantalla del reloj: sus esquinas redondas quedan a `glassMargin` + `actionsGlassAir` del
    /// cristal de esta pantalla (regla «nada a menos de 6 pt del cristal»). La pantalla ya lleva `WatchMetrics.padding`;
    /// esto sube lo que pide la curva de ese reloj (el Ultra, más). Toda pantalla del reloj con botones abajo lo usa.
    ///
    /// `link`: abajo de los botones va un enlace («Terminar», «No fue una serie»). Los botones y el enlace suben juntos:
    /// el enlace (angosto, al centro) va al fondo y los botones arriba de él, con sus esquinas dentro del cristal; así el
    /// aire entre botón y enlace es el mismo en todos los relojes (en el Ultra eran 9 pt de más).
    public func watchActionsInsideGlass(height: CGFloat = WatchMetrics.buttonHeight, link: Bool = false) -> some View {
        modifier(WatchActionsInsideGlass(height: height, links: link ? 1 : 0))
    }

    /// Con varios enlaces debajo: cada uno ya sube su alto y su aire.
    public func watchActionsInsideGlass(height: CGFloat = WatchMetrics.buttonHeight, links: Int) -> some View {
        modifier(WatchActionsInsideGlass(height: height, links: links))
    }
}

private struct WatchActionsInsideGlass: ViewModifier {
    let height: CGFloat
    let links: Int
    @Environment(\.watchScreenSize) private var screenSize
    @Environment(\.watchGeometryLog) private var log

    func body(content: Content) -> some View {
        // Para la prueba del riel: con qué alto y cuántos enlaces sube la franja (la orilla de abajo de los botones).
        let _ = log?.note("alto-franja", height)
        let _ = log?.note("enlaces-franja", CGFloat(links))
        return content.padding(.bottom, WatchMetrics.actionsLift(for: screenSize, height: height, links: links))
    }
}

extension WatchMetrics {
    /// Lo que suben los botones de abajo sobre el relleno de la pantalla (con un enlace abajo de ellos, el enlace ya sube
    /// lo suyo: su alto y su aire).
    public static func actionsLift(for size: CGSize, height: CGFloat, link: Bool = false) -> CGFloat {
        actionsLift(for: size, height: height, links: link ? 1 : 0)
    }

    /// Con `links` enlaces uno debajo de otro.
    public static func actionsLift(for size: CGSize, height: CGFloat, links: Int) -> CGFloat {
        let below = CGFloat(links) * (linkHeight + linkTouchAbove)
        return max(actionsBottom(for: size, height: height) - padding.bottom - below, 0)
    }
}

extension EnvironmentValues {
    /// El tamaño de la pantalla del reloj: la app del reloj pone el de verdad (`WKInterfaceDevice`); en la galería y las
    /// pruebas, `WatchFrame`.
    @Entry public var watchScreenSize: CGSize = WatchMetrics.screen46
    /// Sin el riel ni el brillo (la prueba del riel los separa del contenido para medir cada uno).
    @Entry var watchDecorHidden = false
    /// Las listas sin `ScrollView` (la prueba del riel: `ImageRenderer` no dibuja lo que va dentro de uno).
    @Entry var watchStaticList = false
}

// Las pantallas del Apple Watch (pulidas).
//
//   Serie 3 de 4                                ← la etiqueta en el color del tipo; el total en gris
//   Press inclinado                             ← el ejercicio, o la pregunta
//   34 ᵏᵍ × 10                                  ← el número de 74 en seminegrita, «kg» al hombro, las reps de 36
//   Antes 32 × 10  (+2 kg)                      ← la vez pasada y lo que sube, en etiqueta
//   [        Hecha  ◉        ]                  ← una acción en el color del tipo, con la marca del doble toque
//
// A la izquierda, el riel (`WatchRail`): un tramo por serie, o uno solo que se vacía en las esperas. El descanso va
// centrado, con lo que sigue debajo de una línea fina. Fondo negro puro. Todo texto llega ya localizado. En la serie, los
// descansos y la pausa la letra es la de entrenar (el héroe, el segundo número, el título y la lectura; nunca más de tres
// papeles, nada cortado con «…»).

/// Lo que muestra una pantalla del reloj.
public struct WatchScreenContent: Equatable {
    /// Arriba a la derecha.
    public enum Corner: Equatable {
        /// El tiempo de la sesión o del descanso ("31:05", "0:04").
        case time(String)
        /// El pulso, con su corazón ("♥ 118").
        case heartRate(Int)
        case none
    }

    /// Debajo del número.
    public enum Accessory: Equatable {
        case none
        /// La zona de pulso (1 a 5) en la escala de intensidad.
        case zone(Int)
    }

    /// El color del número.
    public enum Tone: Hashable, Sendable {
        /// Blanco.
        case label
        /// El color del tipo (la corona moviendo el peso).
        case accent
        /// Apagado: calentamiento, pausa.
        case muted
        /// El color de una zona de pulso (1 a 5). El descanso por pulso ya no lo usa (el número va en blanco).
        case zone(Int)
    }

    /// El color de la fila de abajo del número, y de la etiqueta de arriba.
    public enum CaptionTone: Equatable, Sendable {
        case secondary
        /// Oro: récord.
        case record
        /// Un aviso: en blanco, con su ícono (sin ámbar).
        case review
        /// El color del tipo.
        case accent
    }

    /// Cómo se acomoda la pantalla.
    public enum Layout: Equatable, Sendable {
        /// A la izquierda, con un botón: la serie, el ajuste, la duda.
        case set
        /// Centrado, con lo que sigue debajo de una línea: el descanso.
        case centered
    }

    public var top: String
    /// La cola de la etiqueta en gris («de 4» en «Serie 3 de 4»).
    public var topDetail: String?
    public var topTone: CaptionTone = .accent
    public var corner: Corner
    public var line: String
    public var big: String
    /// El número va en el color del tipo o en blanco.
    public var bigIsAccent: Bool
    /// La unidad tal cual (VoiceOver y pantallas sin reps): «kg × 10», «de 2:00», «reps».
    public var unit: String
    /// Con reps: la unidad va al hombro («kg») y las reps al lado («× 10»).
    public var shoulder: String?
    /// PULSO-A: corre el mínimo del descanso por pulso; lo grande es lo que falta y el pulso va en su renglón.
    public var showsPulseMinimumClock = false
    public var reps: String?
    public var caption: String?
    /// Lo que sube, en etiqueta del color del tipo («+2 kg»).
    public var tag: String?
    public var accessory: Accessory
    public var primary: String
    public var secondary: String?
    /// Lo que lee VoiceOver del número con su unidad. Nil: el número y la unidad tal cual.
    public var bigAccessibility: String?
    /// Lo que lee VoiceOver de la esquina. Nil: lo que dice.
    public var cornerAccessibility: String?
    /// Lo que lee VoiceOver del avance («5 de 16 series hechas»).
    public var accessoryAccessibility: String?
    /// La pista de VoiceOver del número (por ejemplo, "Gira la Digital Crown para corregir").
    public var bigHint: String?
    /// La pista de VoiceOver del botón principal.
    public var primaryHint: String?
    /// El color del número (si no, `bigIsAccent` decide entre el tipo y blanco).
    public var tone: Tone?
    public var captionTone: CaptionTone = .secondary
    /// La zona del pulso: la dice VoiceOver junto al pulso; se ve en la barra de zonas.
    public var heartZone: Int?
    /// El botón principal se llena: "✓ Serie 3".
    public var primaryMarked = false
    /// Un enlace en rojo bajo los botones («Terminar» en la pausa): lo que deshace.
    public var destructive: String?
    /// Si el secundario baja a enlace (no cabe junto al principal), va en rojo: deshace («No guardar», «Deshacer»). Si no,
    /// en gris.
    public var secondaryIsDestructive = false
    /// El número es una cuenta (el 3-2-1): baja con su transición y cada número se siente en la muñeca.
    public var ticks = false


    public var layout: Layout = .set
    /// El riel de la izquierda.
    public var rail: WatchRailMode = .none
    public var railTone: WatchRailTone = .accent
    /// Lo que dice el riel, para VoiceOver («Serie 3 de 4»): se lee con el ejercicio, porque en la pantalla ya no se escribe.
    public var railAccessibility: String?

    /// Una de las pantallas donde entrenas: la letra de entrenar.
    public enum Focus: Equatable, Sendable {
        case set, rest, pulseRest, pause
    }
    /// Nil: la letra de siempre (ajustar reps, la duda, el cambio de ejercicio, el 3-2-1).
    public var focus: Focus?
    /// Un aviso en la serie (sin conexión, aquí no cuenta, el lado, el drop): toma el lugar del título, en blanco; los del
    /// iPhone llevan `iphone.slash`. VoiceOver lo lee con el ejercicio.
    public var notice: String?
    public var noticeIcon: String?
    /// El símbolo de un aviso (sin iPhone, sin Salud, récord posible…). Mientras el aviso se lee completo va antes de su
    /// texto; después (`settled`) queda solo él junto a «2 de 3» y vuelve el nombre del ejercicio. Nil: lo que toma el
    /// título no es un aviso (el tipo de serie, el drop, el lado, «Elige el peso con la corona») y no se va.
    public var noticeBadge: String?
    /// El aviso por tramos («34 → 26 → 18», un drop) con el de ahora en el color del tipo.
    public var noticeParts: [String]?
    public var noticeCurrent: Int?
    /// «2 de 3» en gris junto al título de la serie o del descanso; es lo primero que se quita si no cabe.
    public var titleDetail: String?
    /// La corona mueve algo: su marca en el borde derecho.
    public var crownActive = false
    /// El número se corrige con la corona: va subrayado en el color del tipo, la pregunta arriba en letra de lectura y la
    /// unidad baja a la nota («reps · con 34 kg»).
    public var bigEditable = false
    /// El aviso del récord en el descanso: «Récord» chico arriba, el nombre completo del ejercicio (hasta en dos renglones,
    /// sin su aro) y lo levantado («36 kg × 8»).
    public var recordLoad: String?
    public var isRecordNotice = false
    /// La escala de la corona: los números de alrededor del de ahora (de mayor a menor).
    public var dial: [Int]?
    /// Dos opciones grandes; la primera es la probable. Sustituyen al número y a los botones.
    public var choices: [String]?
    public var choiceHint: String?
    public var secondChoiceHint: String?
    /// En el descanso: lo que sigue, bajo una línea («Sigue · serie 4 de 4», «34 kg × 10»).
    public var nextLabel: String?
    public var nextValue: String?
    /// En el descanso, otro peso para la serie que sigue («Usar 75 kg»). Botón en el lugar de «Sigue 80 kg × 8».
    public var offer: String?
    /// Por qué se propone («Salió pesada»).
    public var offerReason: String?
    /// Al cambiar de ejercicio, lo grande es el nombre que sigue y la cuenta baja a segundo plano.
    public var lineIsTitle = false
    /// Los botones van en grafito (el descanso: ninguno compite con la cuenta).
    public var quietButtons = false
    /// La cuenta atrás con el texto de cuenta del sistema (sigue con la muñeca abajo).
    public var countdown: ClosedRange<Date>?
    /// La cuenta del sistema va hacia arriba (el descanso abierto: «1:12» que sube), no hacia abajo.
    public var countsUp = false
    /// El brillo de arriba del fondo: solo en el récord (oro) y al final; la serie queda en negro limpio.
    public var glow: WatchGlow = .none
    /// El pulso chico junto a «Serie 3 de 4» («♥ 128»). Se esconde si no cabe (42 mm con letra grande); la etiqueta nunca.
    public var headerPulse: Int?
    /// Esta pantalla lleva el pulso arriba; si se pierde (`headerPulse` nil y `pulseLost`), se ve «♥ –».
    public var showsPulse = false
    /// Lo que va en el lugar del pulso: el número, «–» si se perdió (`lost`), o nada.
    public func pulseSlot(lost: Bool) -> Int?? {
        if let headerPulse { return .some(headerPulse) }
        return showsPulse && lost ? .some(nil) : nil
    }
    /// Bajo la unidad del descanso: «van 1:34 de 2:00».
    public var detail: String?
    public var detailAccessibility: String?
    /// Un tercer botón a la derecha («+30»); el secundario va a la izquierda («−30») y el principal en medio.
    public var tertiary: String?
    /// Lo que lee VoiceOver de cada botón (si no dice lo que hace con su texto: «−30»).
    public var primaryAccessibility: String?
    public var secondaryAccessibility: String?
    public var tertiaryAccessibility: String?
    /// El secundario no hace nada ahora («−30» cuando ya no quita nada).
    public var secondaryDisabled = false
    /// Los dos botones del mismo ancho (una pregunta: «No guardar» · «Guardar»).
    public var evenButtons = false

    /// Pasados `WatchMetrics.noticeFullSeconds`, el aviso deja el título al ejercicio y queda como su símbolo junto a «2 de
    /// 3». El récord posible sigue en oro en el número (`caption` y `captionTone` se quedan).
    public func settled() -> WatchScreenContent {
        guard noticeBadge != nil, notice != nil else { return self }
        var content = self
        content.notice = nil
        content.noticeIcon = nil
        return content
    }

    public init(top: String, corner: Corner = .none, line: String, big: String, bigIsAccent: Bool = false, unit: String,
                caption: String? = nil, accessory: Accessory = .none, primary: String, secondary: String? = nil,
                bigAccessibility: String? = nil, cornerAccessibility: String? = nil,
                accessoryAccessibility: String? = nil, bigHint: String? = nil, primaryHint: String? = nil) {
        self.top = top
        self.corner = corner
        self.line = line
        self.big = big
        self.bigIsAccent = bigIsAccent
        self.unit = unit
        self.caption = caption
        self.accessory = accessory
        self.primary = primary
        self.secondary = secondary
        self.bigAccessibility = bigAccessibility
        self.cornerAccessibility = cornerAccessibility
        self.accessoryAccessibility = accessoryAccessibility
        self.bigHint = bigHint
        self.primaryHint = primaryHint
    }
}

/// Una pantalla del reloj. El tipo sale del entorno (`.trainingType(_:)`).
public struct WatchScreen: View, @MainActor Equatable {
    /// Dónde va la fila de arriba.
    public enum HeaderPlacement: Sendable {
        /// Dentro de la pantalla, con su esquina (la galería y los snapshots).
        case inline
        /// En el reloj de verdad: watchOS siempre muestra la hora arriba a la derecha. La fila de arriba le deja su lugar;
        /// el pulso del descanso baja junto a «de 2:00».
        case systemClock
    }

    public var content: WatchScreenContent
    public var header: HeaderPlacement
    public var primaryAction: () -> Void
    public var secondaryAction: () -> Void
    public var destructiveAction: () -> Void
    public var exerciseAction: (() -> Void)?
    public var tertiaryAction: () -> Void
    public var offerAction: () -> Void

    @Environment(\.trainingType) private var type
    @Environment(\.isLuminanceReduced) private var reduced
    @ScaledMetric(relativeTo: .footnote) private var dialSize = WatchMetrics.dialSize
    @ScaledMetric(relativeTo: .headline) private var buttonHeight = WatchMetrics.buttonHeight
    /// La letra: el título, la lectura y la nota, y el héroe, en proporción a su estilo (cien es el tamaño base).
    @ScaledMetric(relativeTo: .headline) private var readingScale: CGFloat = 100
    @ScaledMetric(relativeTo: .largeTitle) private var heroScale: CGFloat = 100
    @Environment(\.watchScreenSize) private var screenSize

    public init(_ content: WatchScreenContent, header: HeaderPlacement = .inline, primaryAction: @escaping () -> Void = {},
                secondaryAction: @escaping () -> Void = {}, destructiveAction: @escaping () -> Void = {},
                tertiaryAction: @escaping () -> Void = {}, offerAction: @escaping () -> Void = {},
                exerciseAction: (() -> Void)? = nil) {
        self.content = content
        self.header = header
        self.primaryAction = primaryAction
        self.secondaryAction = secondaryAction
        self.destructiveAction = destructiveAction
        self.exerciseAction = exerciseAction
        self.tertiaryAction = tertiaryAction
        self.offerAction = offerAction
    }

    /// La app redibuja la pantalla cada segundo (el reloj del descanso). Si lo que se ve no cambió, SwiftUI se salta el
    /// `body`. Las acciones no cuentan: hacen lo mismo de un segundo a otro.
    public static func == (lhs: WatchScreen, rhs: WatchScreen) -> Bool {
        lhs.header == rhs.header && lhs.drawn == rhs.drawn && (lhs.exerciseAction == nil) == (rhs.exerciseAction == nil)
    }

    /// Lo que de verdad se dibuja: con la hora del sistema arriba, la esquina no se pinta (solo su pulso, en el título).
    var drawn: WatchScreenContent {
        guard header == .systemClock, case .time = content.corner else { return content }
        var content = content
        content.corner = .none
        content.cornerAccessibility = nil
        return content
    }

    private var secondaryColor: Color { Color(watch: WatchMetrics.secondary) }
    private var pageLeading: CGFloat { WatchMetrics.padding(for: screenSize, hasRail: content.rail != .none).leading }

    /// El color del número.
    private var bigColor: Color {
        switch content.tone ?? (content.bigIsAccent ? .accent : .label) {
        case .label: Color(watch: WatchMetrics.label)
        case .accent: type.plateColor
        case .muted: Color(watch: WatchMetrics.secondary)
        case .zone(let zone): Color(watch: WatchMetrics.intensity[min(max(zone, 1), 5) - 1])
        }
    }

    private func color(_ tone: WatchScreenContent.CaptionTone) -> Color {
        switch tone {
        case .secondary: secondaryColor
        case .record: Color(watch: WatchMetrics.record)
        case .review: Color(watch: WatchMetrics.review)
        case .accent: type.plateColor
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Solo lo de arriba compite por el alto (con el título en dos renglones «Hecha» bajaba hasta el cristal): los
            // botones y el enlace quedan fijos abajo, dentro de la curva. Si con la letra grande no cabe, el número grande
            // baja un paso, luego la lectura se va y al final «× 10» sube junto al peso (lote 3: en el de 42 mm y en el
            // Ultra 4, con la letra más grande, «Hecha» tapaba «× 10»). La letra no baja.
            ViewThatFits(in: .vertical) {
                ForEach(WatchMetrics.heightSteps, id: \.self) { step in
                    if let focus { focusLayout(focus, scale: step, reading: true) } else {
                        switch content.layout {
                        case .set: setLayout(scale: step)
                        case .centered: centeredLayout(scale: step)
                        }
                    }
                }
                // Lote 6: como en la serie, si ni así cabe, la nota de abajo («a 34 kg») se va antes que algo quede bajo los
                // botones (con la fila de arriba en la lectura, «Serie 3 hecha» ya no cabe junto a la hora en español).
                if focus == nil, content.layout == .set, content.choices == nil, content.caption != nil || content.tag != nil {
                    setLayout(scale: WatchMetrics.heightSteps.last ?? 1, caption: false)
                }
                if let focus {
                    // SIGUE-A: «Sigue 34 kg × 10» no se va: antes baja el número y, en el descanso por pulso, sale el nombre.
                    if focus == .rest || focus == .pulseRest {
                        ForEach(WatchMetrics.numberSteps, id: \.self) { step in
                            focusLayout(focus, scale: (WatchMetrics.heightSteps.last ?? 1) * step, reading: true)
                        }
                    }
                    if focus == .pulseRest || content.offer != nil {
                        focusLayout(focus, scale: WatchMetrics.heightSteps.last ?? 1, reading: true, showsExercise: false)
                    }
                    focusLayout(focus, scale: WatchMetrics.heightSteps.last ?? 1, reading: false)
                    if focus == .set, content.reps != nil {
                        ForEach(WatchMetrics.heightSteps, id: \.self) { step in
                            focusLayout(focus, scale: step, reading: false, repsBeside: true)
                        }
                    }
                }
            }
            // `minHeight: 0`: si ni la última forma cabe, lo de arriba se pasa hacia abajo (sobre el aire de los botones)
            // en vez de empujar los botones hacia el cristal. La prueba del riel lo ve: ningún texto bajo un botón.
            .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity,
                   alignment: focus == nil && content.layout == .centered ? .top : .topLeading)
            // Siempre un aire entre lo de arriba y los botones; si no cabe, la forma más chica entra antes que el texto
            // toque un botón.
            .padding(.bottom, WatchMetrics.gapM)
            // Lo de abajo toma su alto primero: lo de arriba nunca lo empuja hacia el cristal.
            bottomBar.layoutPriority(1)
        }
        // Sin riel (la muy corta), a 16 de los dos lados (lote 6).
        .watchPagePadding(WatchMetrics.padding(for: screenSize, hasRail: content.rail != .none))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .topTrailing) { if !reduced { dial } }
        // Muñeca abajo: todo baja la voz; el brillo se apaga y el riel queda al 50 %.
        .opacity(reduced ? WatchMetrics.reducedOpacity : 1)
        .background {
            if content.crownActive, !reduced { WatchCrownMark(color: type.plateColor) }
        }
        // El 3-2-1 se siente en la muñeca, un toque por número.
        .sensoryFeedback(.impact(weight: .light), trigger: content.ticks ? content.big : "")
        // El fondo y el riel, que termina arriba de los botones.
        .watchRail(content.rail, tone: content.railTone, glow: content.glow)
    }

    // MARK: Serie, ajuste y duda

    private func setLayout(scale: CGFloat, caption showCaption: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            headerRow
            exerciseButton {
                Text(verbatim: content.line)
                    .watchFont(content.bigEditable ? .reading : .title)
                    .foregroundStyle(content.choices == nil && !content.bigEditable ? Color(watch: WatchMetrics.label) : secondaryColor)
                    // Si no cabe, baja hasta la letra mínima del reloj; nunca se corta. Hasta en dos renglones (la pregunta
                    // de la duda es larga).
                    .watchUncut(content.line, lines: 2, minimumScale: WatchMetrics.minimumScale(for: titleSize))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.trailing, dialReserve)
                    .padding(.top, WatchMetrics.gapXS)
                    .accessibilityAddTraits(.isHeader)
            }
            if let choices = content.choices, choices.count >= 2 {
                choiceTiles(choices, scale: scale)
                    .padding(.top, WatchMetrics.gapM)
            } else {
                number(scale: scale)
                    .padding(.trailing, dialReserve)
                    .padding(.top, WatchMetrics.gapS)
                // Sin nota ni etiqueta no aparta su renglón (lote 3: en «¿Cuántas reps?» del de 42 mm ese renglón vacío
                // quedaba bajo «Listo»).
                if showCaption, content.caption != nil || content.tag != nil {
                    captionRow
                        .padding(.trailing, dialReserve)
                        .padding(.top, WatchMetrics.gapS)
                }
            }
        }
        .watchMeasured("texto")
    }

    /// Lo de abajo, fijo y dentro de la curva del cristal: los botones y el enlace, o la pista de la duda.
    @ViewBuilder private var bottomBar: some View {
        if let choices = content.choices, choices.count >= 2 {
            if let hint = content.caption {
                Text(verbatim: hint)
                    .watchFont(.note)
                    .foregroundStyle(secondaryColor)
                    .watchUncut(hint, lines: 2, minimumScale: CenitShrink.standard)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, WatchMetrics.gapS)
                    // Abajo, la curva del cristal: la pista entra como los botones.
                    .watchMeasured("pista")
                    .watchActionsInsideGlass(height: noteSize * WatchMetrics.textLineHeight)
            }
        } else {
            WatchActionBar(leading: pageLeading, height: buttonHeight, hasLink: hasLink) {
                buttonRow
            } link: {
                if let link = content.destructive {
                    Button(action: destructiveAction) { Text(verbatim: link) }
                        .buttonStyle(WatchLinkStyle(destructive: true))
                }
            }
        }
    }

    /// El reloj dice que el pulso se atoró o no hay Salud (`watchPulseLost`).
    @Environment(\.watchPulseLost) private var pulseLost

    private var hasLink: Bool { content.destructive != nil && !reduced }

    /// La fila de arriba: en un renglón junto a la hora (si no cabe el pulso, primero se va «de 3» y luego el pulso); si ni
    /// así, debajo de la hora, a todo lo ancho y hasta en dos renglones. Nunca se corta.
    private var headerRow: some View {
        WatchClockHeader(leading: pageLeading, corner: header == .inline ? AnyView(corner) : nil) {
            // El pulso nunca se va. Desde que el título dice qué levantar y el ejercicio, era lo primero que se caía y el
            // número desaparecía callado en la serie. Primero se va «de 3», luego la letra baja a la nota y, al final, el
            // título baja a su renglón con el pulso a su lado.
            headerLine(pulse: true, detail: true)
            headerLine(pulse: true, detail: false)
            // Lote 6: si en la lectura no cabe junto a la hora («Serie 3 hecha» en el de 42 mm), antes de bajar a su propio
            // renglón (que empujaba el número debajo del botón) pasa a la nota, como era antes.
            if topRole != .note {
                headerLine(pulse: true, detail: true, role: .note)
                headerLine(pulse: true, detail: false, role: .note)
            }
        } below: {
            let text = [content.top, content.topDetail].compactMap { $0 }.joined(separator: " ")
            (Text(verbatim: content.top).foregroundStyle(color(content.topTone))
                + Text(verbatim: content.topDetail.map { " " + $0 } ?? "").foregroundStyle(secondaryColor))
                .watchFont(topRole)
                .watchUncut(text, lines: 2, minimumScale: WatchMetrics.minimumScale(for: topSize))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// Lote 6: la fila de arriba en color («Terminaste», «Serie 3 hecha», «Con duda») va en la lectura, como en el final y
    /// el inicio; en gris, en la nota. Así «Terminaste» se ve igual en todas las pantallas donde aparece.
    private var topRole: WatchTextRole { content.topTone == .accent ? .reading : .note }
    private var topSize: CGFloat { WatchMetrics.size(topRole, for: screenSize) * readingScale / 100 }

    /// Junto a la hora la etiqueta va entera (`fixedSize`: si no cabe, pasa a la forma de abajo).
    private func headerLine(pulse: Bool, detail showDetail: Bool, role: WatchTextRole? = nil) -> some View {
        HStack(spacing: WatchMetrics.gapS) {
            Text(verbatim: content.top).foregroundStyle(color(content.topTone))
            if showDetail, let detail = content.topDetail {
                Text(verbatim: detail).foregroundStyle(secondaryColor)
            }
            if pulse, let bpm = content.pulseSlot(lost: pulseLost) {
                WatchPulse(bpm, size: topSize).padding(.leading, WatchMetrics.gapXS)
            }
        }
        .watchFont(role ?? topRole)
        .lineLimit(1)
        .fixedSize()
    }

    @ViewBuilder private var corner: some View {
        switch content.corner {
        case .time(let time):
            Text(verbatim: time)
                .accessibilityLabel(Text(verbatim: content.cornerAccessibility ?? time))
        case .heartRate(let bpm):
            WatchPulse(bpm, size: WatchMetrics.trainingMinimumText * readingScale / 100,
                       accessibility: content.cornerAccessibility
                           ?? [WatchText.heartRate(bpm), content.heartZone.map(WatchText.zone)].compactMap { $0 }
                               .joined(separator: ", "))
        case .none:
            EmptyView()
        }
    }

    private var titleSize: CGFloat { WatchMetrics.title(for: screenSize) * readingScale / 100 }
    private var noteSize: CGFloat { WatchMetrics.note(for: screenSize) * readingScale / 100 }

    /// «34 kg × 10», o «10 reps»: el número en la letra del héroe y la unidad en su línea base. Si no cabe, baja de tamaño
    /// entero (nunca se corta); en el último paso la unidad puede encogerse hasta la letra mínima.
    private func number(scale: CGFloat) -> some View {
        ViewThatFits(in: .horizontal) {
            ForEach(WatchMetrics.numberSteps, id: \.self) { step in
                numberRow(scale: step * scale, last: step == WatchMetrics.numberSteps.last)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: content.bigAccessibility ?? "\(content.big) \(content.unit)"))
        .accessibilityHint(content.bigHint.map { Text(verbatim: $0) } ?? Text(verbatim: ""))
    }

    private func numberRow(scale: CGFloat, last: Bool = false) -> some View {
        let size = heroSize(scale: scale)
        return HStack(alignment: .firstTextBaseline, spacing: last ? WatchMetrics.gapXS : WatchMetrics.gapS) {
            Text(watchTight: content.big, WatchMetrics.numberTrackingEm, size: size)
                .font(.watchFigure(size))
                .foregroundStyle(bigColor)
                .contentTransition(.numericText(countsDown: content.ticks))
                .animation(.snappy, value: content.big)
                .padding(.vertical, -WatchMetrics.figureTrim(size))
                .overlay(alignment: .bottom) {
                    if content.bigEditable {
                        // El subrayado dice «esto se mueve»; va bajo la línea base, en el color del tipo.
                        Capsule().fill(type.plateColor)
                            .frame(height: WatchMetrics.editableUnderline)
                            .offset(y: WatchMetrics.editableUnderline + WatchMetrics.gapXS)
                            .accessibilityHidden(true)
                    }
                }
            if !content.bigEditable {
            // Con la escala de la corona al lado, «planeadas» se encoge hasta la letra mínima antes que empujar la página
            // (lote 3: en el de 42 mm, en español, la página se corría 5 pt y el riel tocaba la curva).
            Text(verbatim: content.shoulder ?? content.unit)
                .font(.watchReading(readingSize))
                .foregroundStyle(readingColor)
                .watchUncut(content.shoulder ?? content.unit, minimumScale: WatchMetrics.minimumScale(for: readingSize))
            }
            if let reps = content.reps {
                let second = WatchMetrics.secondaryFigure(for: size)
                HStack(alignment: .firstTextBaseline, spacing: WatchMetrics.gapS) {
                    Text(verbatim: "×").foregroundStyle(readingColor)
                    Text(verbatim: reps).foregroundStyle(Color(watch: WatchMetrics.label))
                }
                .font(.watchFigure(second))
            }
        }
        .lineLimit(1)
        .fixedSize(horizontal: !last, vertical: true)
    }

    private var captionRow: some View {
        HStack(spacing: WatchMetrics.gapS) {
            if let caption = content.caption {
                Text(verbatim: caption).foregroundStyle(color(content.captionTone))
                    .watchUncut(caption, minimumScale: CenitShrink.standard)
            }
            if let tag = content.tag { WatchTag(tag) }
        }
        .watchFont(.note)
        .frame(minHeight: noteSize * WatchMetrics.textLineHeight, alignment: .leading)
    }

    /// La escala de la corona: las reps de alrededor, la de ahora en blanco.
    /// Con la escala de la corona a la derecha, el número y su renglón no llegan hasta allá.
    private var dialReserve: CGFloat { content.dial == nil ? 0 : WatchMetrics.dialReserve(for: screenSize) }

    @ViewBuilder private var dial: some View {
        if let dial = content.dial, let current = Int(content.big) {
            VStack(alignment: .trailing, spacing: WatchMetrics.dialSpacing) {
                ForEach(dial, id: \.self) { value in
                    let distance = abs(value - current)
                    Text(verbatim: "\(value)")
                        .font(.watchFigure(distance == 0 ? dialSize * WatchMetrics.dialCurrent / WatchMetrics.dialSize : dialSize))
                        .foregroundStyle(distance == 0 ? Color(watch: WatchMetrics.label)
                                         : Color(watch: distance == 1 ? WatchMetrics.dialNear : WatchMetrics.dialFar))
                }
            }
            .padding(.top, WatchMetrics.dialTop)
            .padding(.trailing, WatchMetrics.dialTrailing(for: screenSize))
            .animation(.snappy, value: current)
            .accessibilityHidden(true)
        }
    }

    /// Las dos opciones, la probable en el color del tipo. Crecen si su pista va en dos renglones y bajan un paso si con la
    /// letra grande no caben arriba de la ayuda (42 mm en inglés: la ayuda quedaba sobre las teclas).
    private func choiceTiles(_ choices: [String], scale: CGFloat) -> some View {
        let height = max(WatchMetrics.choiceHeight * scale, WatchMetrics.buttonHeight)
        return HStack(alignment: .top, spacing: WatchMetrics.buttonSpacing) {
            Button(action: primaryAction) { choiceLabel(choices[0], hint: content.choiceHint, scale: scale) }
                .buttonStyle(WatchTileStyle(fill: type.plateColor, label: Color(watch: WatchMetrics.primaryButtonLabel),
                                            minHeight: height, radius: WatchMetrics.choiceRadius,
                                            reduced: reduced))
                #if os(watchOS)
                .handGestureShortcut(.primaryAction)
                #endif
                .watchMeasured("tecla")
            Button(action: secondaryAction) { choiceLabel(choices[1], hint: content.secondChoiceHint, scale: scale) }
                .buttonStyle(WatchTileStyle(minHeight: height, radius: WatchMetrics.choiceRadius,
                                            reduced: reduced))
                .watchMeasured("tecla")
        }
        // Las dos teclas miden lo mismo aunque solo una lleve pista: la más alta manda.
        .fixedSize(horizontal: false, vertical: true)
    }

    private func choiceLabel(_ value: String, hint: String?, scale: CGFloat) -> some View {
        let size = WatchMetrics.secondNumber(for: screenSize) * heroScale / 100 * scale
        return VStack(spacing: WatchMetrics.gapXS) {
            Text(watchTight: value, WatchMetrics.numberTrackingEm, size: size)
                .font(.watchFigure(size))
                .lineLimit(1)
                .minimumScaleFactor(WatchMetrics.figureMinimumScale(for: size))
            if let hint {
                Text(verbatim: hint)
                    .watchFont(.note)
                    .multilineTextAlignment(.center)
                    .watchUncut(hint, lines: 2, minimumScale: CenitShrink.standard)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        // Lote 6: el aire de toda forma redonda (`choiceAir`): con 4, «probable» entraba en la curva de su tecla.
        .padding(.vertical, WatchMetrics.gapM)
        .padding(.horizontal, WatchMetrics.choiceAir)
        .frame(maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        // Con su pista: «10 repeticiones, plan». Sin ella las dos teclas sonaban igual y no se sabía cuál contó el reloj.
        .accessibilityLabel(Text(verbatim: [WatchText.repsAccessibility(Int(value) ?? 0), hint].compactMap { $0 }
            .joined(separator: ", ")))
    }

    // MARK: Descanso

    private func centeredLayout(scale: CGFloat) -> some View {
        VStack(spacing: 0) {
            headerRow
            if content.lineIsTitle {
                exerciseButton {
                    Text(verbatim: content.line)
                        .watchFont(.title)
                        .foregroundStyle(Color(watch: WatchMetrics.label))
                        .multilineTextAlignment(.center)
                        .watchUncut(content.line, lines: 2, minimumScale: CenitShrink.slight)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, WatchMetrics.gapM)
                        .accessibilityAddTraits(.isHeader)
                }
                if let next = content.nextValue {
                    Text(verbatim: next)
                        .watchFont(.reading)
                        .foregroundStyle(readingColor)
                        .watchUncut(next, minimumScale: CenitShrink.standard)
                        .padding(.top, WatchMetrics.gapS)
                }
                // La cuenta en blanco y un paso más grande (en gris se perdía).
                restNumber(size: WatchMetrics.secondaryFigure(for: heroSize(scale: scale)), color: Color(watch: WatchMetrics.label))
                    .padding(.top, WatchMetrics.gapM)
            } else {
                restNumber(size: heroSize(scale: scale), color: bigColor)
                    .padding(.top, WatchMetrics.gapS)
                restUnit
                if let detail = content.detail {
                    Text(verbatim: detail)
                        .watchFont(.note)
                        .foregroundStyle(secondaryColor)
                        .watchUncut(detail, minimumScale: CenitShrink.standard)
                        .padding(.top, WatchMetrics.gapXS)
                }
                if let label = content.nextLabel, let value = content.nextValue {
                    VStack(spacing: WatchMetrics.gapXS) {
                        Text(verbatim: label)
                            .watchFont(.note)
                            .foregroundStyle(secondaryColor)
                            .watchUncut(label, minimumScale: CenitShrink.standard)
                        Text(verbatim: value)
                            .watchFont(.reading)
                            .foregroundStyle(content.crownActive ? type.plateColor : Color(watch: WatchMetrics.label))
                            .contentTransition(.numericText())
                            .watchUncut(value, minimumScale: CenitShrink.standard)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, WatchMetrics.gapM)
                    .overlay(alignment: .top) { WatchHairline() }
                    .padding(.top, WatchMetrics.gapM)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .watchMeasured("texto")
    }

    @ViewBuilder private func restNumber(size: CGFloat, color: Color) -> some View {
        Group {
            if reduced, let countdown = content.countdown {
                // Con la muñeca abajo la pantalla se redibuja cada minuto: la cuenta la lleva el sistema.
                Text(timerInterval: countdown, countsDown: !content.countsUp)
            } else {
                Text(watchTight: content.big, WatchMetrics.numberTrackingEm, size: size)
                    .contentTransition(.numericText(countsDown: !content.countsUp))
            }
        }
        .font(.watchFigure(size))
        .foregroundStyle(color)
        .lineLimit(1)
        .minimumScaleFactor(WatchMetrics.figureMinimumScale(for: size))
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: content.bigAccessibility ?? content.big))
    }

    private var restUnit: some View {
        HStack(spacing: WatchMetrics.gapS) {
            Text(verbatim: content.unit)
            if header == .systemClock, case .heartRate = content.corner { corner }
            if case .zone(let zone) = content.accessory, !reduced { WatchZoneBar(zone: zone) }
        }
        .watchFont(.note)
        .foregroundStyle(content.caption == nil ? secondaryColor : color(content.captionTone))
        .lineLimit(1)
        .minimumScaleFactor(CenitShrink.standard)
    }

    // MARK: Botones

    /// El botón principal. `mark`: con la marca del doble toque (true), sin ella (false) o la que quepa (nil). `size`: la
    /// letra fija de la fila (nil: la de los botones).
    private func primaryButton(mark: Bool? = nil, size: CGFloat? = nil, height: CGFloat? = nil) -> some View {
        WatchPrimaryButton(content.primary, mark: mark, size: size, height: height, reduced: reduced,
                           marked: content.primaryMarked, quiet: content.quietButtons, action: primaryAction)
            .accessibilityLabel(Text(verbatim: content.primaryAccessibility ?? content.primary))
            .accessibilityHint(content.primaryHint.map { Text(verbatim: $0) } ?? Text(verbatim: ""))
    }

    private func secondaryButton(_ title: String, size: CGFloat?) -> some View {
        Button(action: secondaryAction) {
            if size != nil { Text(verbatim: title).fixedSize() } else { Text(verbatim: title) }
        }
        // «Descartar» deshace: en rojo suave, como «Terminar» (en el enlace ya iba en rojo).
        .buttonStyle(WatchButtonStyle(content.secondaryIsDestructive ? .tinted(Color(watch: WatchMetrics.destructive)) : .secondary,
                                      size: size, reduced: reduced, minimumScale: size == nil ? nil : 1,
                                      checksFit: size == nil))
        .disabled(content.secondaryDisabled)
    }

    /// Los dos botones de una fila con la misma letra, la más grande con la que caben los dos enteros (la marca del doble
    /// toque se va antes que la letra baje). Si con el reparto de siempre la palabra larga no cabe ni a 15 («Deshacer», «No
    /// guardar»), cada botón toma lo que mide su palabra y el resto se reparte (`natural`), sin que el principal quede más
    /// chico que el otro.
    private func pairRow(_ secondary: String, size: CGFloat?, mark: Bool, natural: Bool = false) -> some View {
        // El principal no más angosto que el otro; solo la última fila (a la medida de cada texto) lo deja pasar, antes que
        // apilarlos: apilados, en el de 42 mm en español, «con 34 kg» quedaba bajo «Listo».
        ProportionalHStack(spacing: WatchMetrics.buttonSpacing, fitsByWeight: size != nil, byIdeal: natural,
                           lastAtLeastOthers: !natural) {
            secondaryButton(secondary, size: size)
                .layoutWeight(1)
            primaryButton(mark: mark, size: size)
                .layoutWeight(content.quietButtons || content.evenButtons ? 1 : WatchMetrics.primaryButtonWeight)
        }
    }

    private struct NaturalPair: Hashable { let size: CGFloat }

    /// Si ni así caben a 15, el principal se queda solo y el otro baja a enlace (gris, o rojo si deshace).
    private func stackedPair(_ secondary: String) -> some View {
        VStack(spacing: 0) {
            primaryButton(mark: false)
                .frame(height: buttonHeight)
            Button(action: secondaryAction) { Text(verbatim: secondary) }
                .buttonStyle(WatchLinkStyle(destructive: content.secondaryIsDestructive))
                .disabled(content.secondaryDisabled)
                .padding(.top, WatchMetrics.linkTouchAbove)
        }
    }

    /// Los tamaños que prueba la fila de dos: de la lectura hacia abajo, de punto en punto, hasta 15.
    private var pairSizes: [CGFloat] {
        stride(from: readingSize, through: WatchMetrics.trainingMinimumText, by: -1).map { $0 }
    }

    @ViewBuilder private var buttonRow: some View {
        if let secondary = content.secondary, let tertiary = content.tertiary {
            // «−30» · «Seguir» · «+30»; los de los lados, círculos (nunca óvalos parados), y el de en medio, el resto.
            let side = WatchMetrics.trioSide(for: screenSize)
            HStack(spacing: WatchMetrics.trioSpacing(for: screenSize)) {
                Button(action: secondaryAction) { Text(verbatim: secondary) }
                    .buttonStyle(WatchButtonStyle.trioSide(height: side, reduced: reduced))
                    .frame(width: side)
                    .disabled(content.secondaryDisabled)
                    .opacity(content.secondaryDisabled ? WatchMetrics.disabledOpacity : 1)
                    .accessibilityLabel(Text(verbatim: content.secondaryAccessibility ?? secondary))
                    .watchMeasured("trio-izquierda")
                primaryButton(height: side)
                    .frame(maxWidth: .infinity)
                Button(action: tertiaryAction) { Text(verbatim: tertiary) }
                    .buttonStyle(WatchButtonStyle.trioSide(height: side, reduced: reduced))
                    .frame(width: side)
                    .accessibilityLabel(Text(verbatim: content.tertiaryAccessibility ?? tertiary))
                    .watchMeasured("trio-derecha")
            }
            .frame(maxWidth: .infinity)
            .frame(height: side)
        } else if let secondary = content.secondary {
            ViewThatFits(in: .horizontal) {
                Group {
                    if let first = pairSizes.first { pairRow(secondary, size: first, mark: true) }
                    ForEach(pairSizes, id: \.self) { size in pairRow(secondary, size: size, mark: false) }
                    // Otra identidad que la de arriba: `ViewThatFits` no admite dos hijas con el mismo id.
                    ForEach(pairSizes.map(NaturalPair.init), id: \.self) { pair in
                        pairRow(secondary, size: pair.size, mark: false, natural: true)
                    }
                }
                .frame(height: buttonHeight)
                stackedPair(secondary)
            }
        } else {
            primaryButton()
        }
    }
}

// MARK: - La letra de entrenar (afinada)

extension WatchScreen {
    /// La letra de entrenar aplica en la serie, los descansos y la pausa; no en el cambio de ejercicio ni en la duda.
    private var focus: WatchScreenContent.Focus? {
        content.lineIsTitle || content.choices != nil ? nil : content.focus
    }

    private var focusTitleSize: CGFloat { WatchMetrics.title(for: screenSize) * readingScale / 100 }
    private var readingSize: CGFloat { WatchMetrics.reading(for: screenSize) * readingScale / 100 }
    private var labelColor: Color { Color(watch: WatchMetrics.label) }
    private var readingColor: Color { Color(watch: WatchMetrics.readingColor) }

    /// Arriba el título, al centro el héroe (y, en la serie, el segundo número debajo), y en las esperas una lectura. Todo a
    /// la orilla izquierda, junto al riel; los botones abajo, de ancho completo. `repsBeside`: la última forma, «× 10» junto
    /// al peso en vez de debajo.
    @ViewBuilder
    private func focusLayout(_ focus: WatchScreenContent.Focus, scale: CGFloat, reading: Bool,
                             repsBeside: Bool = false, showsExercise: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            exerciseButton(enabled: titleIsExercise(focus)) { focusHeader(focus) }
            // El número grande queda en el mismo lugar en la serie y en el descanso (el paso de una a otra no salta).
            // SIGUE-A: el ejercicio también, en el título; bajo el número va lo que sigue.
            if focus == .set, let name = exerciseName(focus) {
                exerciseLine(name, compact: true)
                    .padding(.top, WatchMetrics.gapS)
            }
            hero(focus, scale: scale, repsBeside: repsBeside)
                .padding(.top, WatchMetrics.gapM)
            if focus == .rest, content.isRecordNotice {
                exerciseButton { recordLines }
                    .padding(.top, WatchMetrics.gapS)
            } else if focus != .set, showsExercise, content.offer == nil, let name = exerciseName(focus) {
                exerciseLine(name, compact: false)
                    .padding(.top, WatchMetrics.gapS)
            }
            if focus == .set, !repsBeside, let reps = content.reps {
                secondNumber(reps, scale: scale)
                    .padding(.top, WatchMetrics.gapS)
            }
            if reading, focus == .pulseRest, let detail = content.detail {
                pulseLine(detail)
                    .padding(.top, WatchMetrics.gapS)
            }
            if let offer = content.offer, focus == .rest || focus == .pulseRest {
                offerRows(offer, reason: reading && showsExercise)
            } else if reading, focus != .set {
                fittedReading(focus)
                    .padding(.top, focus == .pulseRest ? WatchMetrics.gapXS : WatchMetrics.gapM)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .watchMeasured("texto")
    }

    // MARK: El ejercicio

    /// El nombre del ejercicio se ve en la serie y en el descanso. Si el título ya lo dice (la serie sin aviso), no se
    /// repite.
    func exerciseName(_ focus: WatchScreenContent.Focus) -> String? {
        let name = content.line.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, focusTitle(focus) != name else { return nil }
        switch focus {
        // En el descanso el aviso toma el renglón del nombre los segundos que dura: con los dos, el tiempo se encogía.
        case .rest where showsNotice(focus): return nil
        case .set, .rest, .pulseRest: return name
        case .pause: return nil
        }
    }

    /// El ejercicio del récord entero (sin aro: el nombre ya dice cuál) y lo levantado debajo.
    private var recordLines: some View {
        VStack(alignment: .leading, spacing: WatchMetrics.gapXS) {
            Text(verbatim: content.line)
                .font(.watchReading(readingSize))
                .foregroundStyle(labelColor)
                .watchUncut(content.line, lines: 2, minimumScale: CenitShrink.tight)
                .fixedSize(horizontal: false, vertical: true)
            if let load = content.recordLoad {
                Text(verbatim: load)
                    .font(.watchReading(readingSize))
                    .foregroundStyle(Color(watch: WatchMetrics.record))
                    .watchUncut(load, minimumScale: CenitShrink.standard)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .watchMeasured("ejercicio")
    }

    /// El riel ya cuenta las series. El nombre abre la ficha sin modificar la sesión.
    @ViewBuilder
    private func exerciseButton<Label: View>(enabled: Bool = true, @ViewBuilder label: () -> Label) -> some View {
        if enabled, let exerciseAction {
            Button(action: exerciseAction) {
                label().contentShape(Rectangle()).watchTouch(visible: WatchMetrics.exerciseLine)
            }
            .buttonStyle(WatchExerciseTitleStyle())
            .accessibilityHint(Text(verbatim: WatchText.exerciseHint))
            .accessibilityIdentifier("watch.exercise")
        } else {
            label()
        }
    }

    private func exerciseLine(_ name: String, compact: Bool) -> some View {
        exerciseButton {
            Text(verbatim: name)
                .font(.watchReading(compact ? readingSize : focusTitleSize))
                .foregroundStyle(labelColor)
                .lineLimit(compact ? 1 : 2)
                .minimumScaleFactor(CenitShrink.tight)
                .watchUncut(name, lines: compact ? 1 : 2, minimumScale: CenitShrink.tight)
                .fixedSize(horizontal: false, vertical: !compact)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(Text(verbatim: name))
                .watchMeasured("ejercicio")
        }
    }

    // MARK: El título

    /// «Press banca» en la serie y en el descanso (SIGUE-A), «Récord nuevo», «Mínimo» o «Descanso» en el de pulso, «En pausa».
    /// Un aviso toma su lugar en la serie y en el descanso por pulso.
    /// La serie que va la dice el riel (y VoiceOver, aquí).
    private func focusTitle(_ focus: WatchScreenContent.Focus) -> String {
        switch focus {
        case .set: content.notice ?? content.line
        case .rest: titleIsExercise(focus) ? content.line : content.isRecordNotice ? content.top : content.notice ?? content.top
        case .pause: content.top
        case .pulseRest: content.captionTone == .review ? content.caption ?? content.top : content.top
        }
    }

    /// El título es el ejercicio (y al tocarlo abre su ficha).
    private func titleIsExercise(_ focus: WatchScreenContent.Focus) -> Bool {
        switch focus {
        case .set: content.notice == nil
        case .rest: !content.isRecordNotice && content.notice == nil && !content.line.isEmpty
        case .pulseRest, .pause: false
        }
    }

    private func titleColor(_ focus: WatchScreenContent.Focus) -> Color {
        switch focus {
        case .set:
            switch content.notice == nil ? nil : content.captionTone {
            case .accent: type.plateColor
            case .record: Color(watch: WatchMetrics.record)
            default: labelColor
            }
        case .pulseRest: labelColor
        case .rest where titleIsExercise(focus) || (content.notice != nil && !content.isRecordNotice): labelColor
        case .rest, .pause: color(content.topTone)
        }
    }

    /// El pulso junto al título: el de la serie o, en el reloj de verdad, el del descanso (la esquina es la hora).
    /// `.some(nil)` es «♥ –» (el pulso se perdió); nil, la pantalla no lleva pulso.
    private var titlePulse: Int?? {
        if header == .systemClock, content.headerPulse == nil, case .heartRate(let bpm) = content.corner { return .some(bpm) }
        return content.pulseSlot(lost: pulseLost)
    }

    /// En un renglón a su tamaño junto a la hora (con el pulso, si cabe); si no, debajo de la hora, a todo lo ancho y hasta
    /// en dos renglones, con «2 de 3» y el pulso junto a la hora (ya no se pierden); y solo entonces baja de 2 en 2 hasta
    /// 15. Nunca se corta.
    private func focusHeader(_ focus: WatchScreenContent.Focus) -> some View {
        WatchClockHeader(leading: pageLeading, corner: header == .inline ? AnyView(corner) : nil) {
            // «Récord» va chico; lo que se lee es el ejercicio de abajo.
            let size = content.isRecordNotice ? readingSize : focusTitleSize
            // El pulso nunca se va. Si el título con el pulso no cabe junto a la hora, el título baja a su renglón y el
            // pulso se queda junto a la hora (abajo, en `aside`).
            titleLine(focus, size: size, pulse: true, detail: true)
            titleLine(focus, size: size, pulse: true)
        } below: {
            // TEXTOS-A: si cabe en un renglón, no se parte («En / pausa» con el pulso al lado).
            titleLine(focus, size: focusTitleSize, pulse: false)
            titleLine(focus, size: focusTitleSize, pulse: false, lines: 2)
            // El último paso, hasta en tres renglones («Elige el peso con la corona» en el de 42 mm, en inglés).
            ForEach(titleSteps, id: \.self) { size in
                titleLine(focus, size: size, pulse: false, lines: size == titleSteps.last ? 3 : 2)
            }
        } aside: {
            // Si no cabe todo junto a la hora, primero se va «2 de 3» (el riel ya lo dice); el pulso se queda.
            asideRow(focus, count: true)
            asideRow(focus, count: false)
        }
    }

    private func asideRow(_ focus: WatchScreenContent.Focus, count showsCount: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: WatchMetrics.gapM) {
            if showsCount, let count = content.titleDetail {
                Text(verbatim: count).font(.watchReading(WatchMetrics.trainingMinimumText * readingScale / 100))
                    .foregroundStyle(readingColor)
            }
            if let badge = settledBadge(focus) { badgeView(badge, size: WatchMetrics.trainingMinimumText * readingScale / 100) }
            if let bpm = titlePulse { WatchPulse(bpm, size: WatchMetrics.trainingMinimumText * readingScale / 100) }
        }
        .fixedSize()
    }

    /// Del título hacia abajo, de 2 en 2, hasta 15.
    private var titleSteps: [CGFloat] {
        stride(from: focusTitleSize - WatchMetrics.titleStep, through: WatchMetrics.trainingMinimumText, by: -WatchMetrics.titleStep)
            .map { $0 }
    }

    @ViewBuilder
    private func titleLine(_ focus: WatchScreenContent.Focus, size: CGFloat, pulse: Bool, detail: Bool = false,
                           lines: Int = 1) -> some View {
        let title = focusTitle(focus)
        let bpm: Int?? = pulse ? titlePulse : nil
        let icon = showsNotice(focus) ? content.noticeIcon : nil
        let text = Group {
            if let parts = noticeParts(focus) { parts }
            else if let icon { Text("\(Image(systemName: icon)) \(title)") } else { Text(verbatim: title) }
        }
        .font(.watchReading(size))
        .foregroundStyle(titleColor(focus))
        Group {
            if lines == 1 {
                HStack(alignment: .firstTextBaseline, spacing: WatchMetrics.gapM) {
                    text.watchUncut(title).fixedSize()
                    if detail, let count = content.titleDetail {
                        Text(verbatim: "· \(count)")
                            .font(.watchReading(readingSize))
                            .foregroundStyle(readingColor)
                            .fixedSize()
                            .padding(.leading, -WatchMetrics.gapS)
                    }
                    // Con el título en su renglón, el símbolo ya va junto a la hora (`asideRow`): una sola vez.
                    if pulse, let badge = settledBadge(focus) { badgeView(badge, size: detail ? readingSize : size) }
                    if let bpm { WatchPulse(bpm, size: size) }
                }
            } else {
                // Lo ancho para elegir esta forma es la mitad más larga del título partido entre palabras: si cabe, el
                // título va en dos renglones sin partir ninguna.
                let (first, second) = noticeHalves(focus) ?? halves(title, icon: icon)
                ZStack(alignment: .topLeading) {
                    // Lote 6: en tres renglones (el último paso) las mitades no miden nada: con su `fixedSize`, en el de
                    // 42 mm «Elevaciones laterales» a 15 pt medía 150 de 147 y toda la pantalla se salía 2.5 pt por lado.
                    if lines <= 2 {
                        Group {
                            if let icon { Text("\(Image(systemName: icon)) \(first)") } else { Text(verbatim: first) }
                            Text(verbatim: second)
                        }
                        .font(.watchReading(size)).fixedSize().hidden()
                    }
                    Group {
                        if noticeHalves(focus) != nil {
                            let broken = "\(first)\n\(second)"
                            Group {
                                if let icon { Text("\(Image(systemName: icon)) \(broken)") } else { Text(verbatim: broken) }
                            }
                            .font(.watchReading(size))
                            .foregroundStyle(titleColor(focus))
                            .watchUncut(broken, lines: lines)
                        } else {
                            text.watchUncut(title, lines: lines)
                        }
                    }
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
                }
                // En dos renglones, el título toma el ancho de su mitad más larga (ahí cabe en dos, por construcción), no
                // el que le ofrecen: `ViewThatFits` también acomoda las formas que no elige, y a lo ancho de la pantalla una
                // forma que no cabe se apuntaba como cortada (lote 3: «Choose the weight with the crown» en el de 42 mm).
                .fixedSize(horizontal: lines == 2, vertical: false)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: [focus == .set || showsNotice(focus) ? content.line : title,
                                            content.notice ?? (settledBadge(focus) != nil ? content.caption : nil),
                                            focus == .set ? content.railAccessibility : content.titleDetail]
            .compactMap { $0 }.removingAdjacentDuplicates().joined(separator: ", ")))
        .accessibilityAddTraits(.isHeader)
    }

    /// El aviso ya se leyó y volvió el ejercicio: queda su símbolo junto a «2 de 3».
    private func settledBadge(_ focus: WatchScreenContent.Focus) -> String? {
        (focus == .set || focus == .rest && !content.isRecordNotice) && content.notice == nil ? content.noticeBadge : nil
    }

    private func showsNotice(_ focus: WatchScreenContent.Focus) -> Bool {
        content.notice != nil && (focus == .set || focus == .rest && !content.isRecordNotice)
    }

    /// El símbolo de un aviso que ya se leyó: en blanco y, el récord posible, en oro.
    private func badgeView(_ symbol: String, size: CGFloat) -> some View {
        Image(systemName: symbol)
            .font(.watchReading(size))
            .foregroundStyle(content.captionTone == .record ? Color(watch: WatchMetrics.record) : labelColor)
            .fixedSize()
            .accessibilityHidden(true)
    }

    /// «34 → 26 → 18» con el tramo de ahora en el color del tipo.
    private func noticeParts(_ focus: WatchScreenContent.Focus) -> Text? {
        guard focus == .set, content.notice != nil, let parts = content.noticeParts, let current = content.noticeCurrent
        else { return nil }
        return parts.enumerated().reduce(Text(verbatim: "")) { text, part in
            let piece = Text(verbatim: part.element)
                .foregroundStyle(part.offset == current ? type.plateColor : labelColor)
            return part.offset == 0 ? text + piece : text + Text(verbatim: "\u{00A0}→ ").foregroundStyle(readingColor) + piece
        }
    }

    /// TEXTOS-A: un aviso con «·» («Calentamiento · 2 de 3») se parte ahí, y el punto se va: solo separa en un renglón.
    private func noticeHalves(_ focus: WatchScreenContent.Focus) -> (String, String)? {
        guard focus == .set, content.noticeParts == nil, let notice = content.notice else { return nil }
        let parts = notice.components(separatedBy: "\u{00A0}· ")
        return parts.count == 2 ? (parts[0], parts[1]) : nil
    }

    /// El título partido entre palabras en las dos mitades más parejas (el ícono cuenta como dos letras).
    private func halves(_ text: String, icon: String?) -> (String, String) {
        let words: [String] = text.split(separator: Character(" ")).map(String.init)
        guard words.count > 1 else { return (text, "") }
        let extra = icon == nil ? 0 : 2
        let splits = (1..<words.count).map { i in
            (words[..<i].joined(separator: " "), words[i...].joined(separator: " "))
        }
        return splits.min(by: { max($0.0.count + extra, $0.1.count) < max($1.0.count + extra, $1.1.count) }) ?? (text, "")
    }

    // MARK: El héroe y el segundo número

    private func heroSize(scale: CGFloat) -> CGFloat { WatchMetrics.hero(for: screenSize) * heroScale / 100 * scale }

    /// El color del héroe: blanco (el pulso también: la zona pinta solo el riel y el corazón); oro con un récord posible;
    /// gris en la pausa y el calentamiento.
    private var heroColor: Color {
        if focus == .set, content.captionTone == .record, content.caption != nil {
            return Color(watch: WatchMetrics.record)
        }
        switch content.tone {
        case .muted: return secondaryColor
        case .accent: return type.plateColor
        default: return labelColor
        }
    }

    /// «34 kg»: el número y, en su línea base, la unidad en gris a tamaño de lectura. En el pulso, el corazón en el color
    /// de su zona. Si no cabe, todo baja un paso entero.
    private func hero(_ focus: WatchScreenContent.Focus, scale: CGFloat, repsBeside: Bool) -> some View {
        ViewThatFits(in: .horizontal) {
            ForEach(WatchMetrics.numberSteps, id: \.self) { step in
                let size = heroSize(scale: scale) * step
                // El corazón del tamaño del título y al centro del número, latiendo suave; con la muñeca abajo,
                // quieto.
                HStack(alignment: focus == .pulseRest ? .center : .firstTextBaseline, spacing: WatchMetrics.gapS) {
                    if focus == .pulseRest, content.showsPulseMinimumClock {
                        Image(systemName: "timer")
                            .font(.watchFigure(focusTitleSize))
                            .foregroundStyle(readingColor)
                    } else if focus == .pulseRest, let zone = content.heartZone {
                        Image(systemName: "heart.fill")
                            .font(.watchFigure(focusTitleSize))
                            .foregroundStyle(Color(watch: WatchMetrics.intensity[min(max(zone, 1), 5) - 1]))
                            .symbolEffect(.pulse, options: .repeating, isActive: !reduced)
                    }
                    heroNumber(size: size)
                    if focus == .set || focus == .pulseRest, let unit = content.shoulder {
                        Text(verbatim: unit)
                            .font(.watchReading(readingSize))
                            .foregroundStyle(readingColor)
                    }
                    if repsBeside, let reps = content.reps { repsLabel(reps, size: WatchMetrics.secondaryFigure(for: size)) }
                }
                .lineLimit(1)
                .fixedSize()
            }
        }
        .watchMeasured("heroe")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [content.bigAccessibility ?? "\(content.big) \(content.unit)",
                                            focus == .set && content.captionTone == .record ? content.caption : nil]
            .compactMap { $0 }.joined(separator: ", ")))
        .accessibilityHint(content.bigHint.map { Text(verbatim: $0) } ?? Text(verbatim: ""))
    }

    @ViewBuilder private func heroNumber(size: CGFloat) -> some View {
        Group {
            if reduced, let countdown = content.countdown {
                // Con la muñeca abajo la pantalla se redibuja cada minuto: la cuenta la lleva el sistema.
                Text(timerInterval: countdown, countsDown: !content.countsUp)
            } else {
                Text(watchTight: content.big, WatchMetrics.numberTrackingEm, size: size)
                    .contentTransition(.numericText(countsDown: content.layout == .centered && !content.countsUp))
            }
        }
        .font(.watchFigure(size))
        .foregroundStyle(heroColor)
        .animation(.snappy, value: content.big)
        .padding(.vertical, -WatchMetrics.figureTrim(size))
        // En la pausa el número respira (la cuenta está quieta, no congelada).
        .watchBreathes(focus == .pause)
    }

    private func repsLabel(_ reps: String, size: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: WatchMetrics.gapS) {
            Text(verbatim: "×").foregroundStyle(readingColor)
            Text(verbatim: reps).foregroundStyle(labelColor)
        }
        .font(.watchFigure(size))
        .padding(.vertical, -WatchMetrics.figureTrim(size))
        .lineLimit(1)
        .fixedSize()
    }

    /// «× 10» debajo del peso, en su misma orilla, a 0.6 del héroe; el «×» del mismo peso que las reps.
    private func secondNumber(_ reps: String, scale: CGFloat) -> some View {
        ViewThatFits(in: .horizontal) {
            ForEach(WatchMetrics.numberSteps, id: \.self) { step in
                repsLabel(reps, size: WatchMetrics.secondaryFigure(for: heroSize(scale: scale) * step))
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: La lectura

    /// Las formas de la lectura, de la más completa a la más corta. Lo que no cabe no va (nunca se corta).
    private func readingOptions(_ focus: WatchScreenContent.Focus) -> [String] {
        switch focus {
        case .set: []
        case .rest, .pulseRest: content.nextValue.map { [WatchText.nextLoad($0), $0] } ?? []
        case .pause: [content.unit]
        }
    }

    /// PULSO-A: «♥ 128 → 110», tu pulso y la meta; ya cumplido el mínimo el pulso es el número grande y aquí queda la meta.
    private func pulseLine(_ detail: String) -> some View {
        HStack(spacing: WatchMetrics.gapXS) {
            if content.showsPulseMinimumClock {
                Image(systemName: content.heartZone == nil ? "heart.slash" : "heart.fill")
                    .foregroundStyle(content.heartZone.map { Color(watch: WatchMetrics.intensity[min(max($0, 1), 5) - 1]) } ?? readingColor)
                    .accessibilityHidden(true)
            }
            Text(verbatim: detail)
                .monospacedDigit()
                .foregroundStyle(readingColor)
                .lineLimit(1)
                .minimumScaleFactor(CenitShrink.standard)
                .accessibilityLabel(Text(verbatim: content.detailAccessibility ?? detail))
        }
        .font(.watchReading(readingSize))
    }

    /// «Usar 75 kg» toma el renglón de «Sigue»; el ejercicio se queda en el título y el motivo va encima del
    /// botón (es lo primero que se va si no cabe).
    private func offerRows(_ offer: String, reason: Bool) -> some View {
        VStack(alignment: .leading, spacing: WatchMetrics.gapS) {
            if reason, let why = content.offerReason {
                Text(verbatim: why)
                    .font(.watchReading(readingSize))
                    .foregroundStyle(readingColor)
                    .watchUncut(why)
                    .fixedSize()
            }
            offerButton(offer)
        }
        .padding(.top, WatchMetrics.gapS)
    }

    private func offerButton(_ offer: String) -> some View {
        Button(action: offerAction) { Text(verbatim: offer) }
            .buttonStyle(WatchButtonStyle(.tinted(type.plateColor), height: WatchMetrics.offerHeight, reduced: reduced))
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityIdentifier("watch.offer")
    }

    private func fittedReading(_ focus: WatchScreenContent.Focus) -> some View {
        ViewThatFits(in: .horizontal) {
            ForEach(Array(readingOptions(focus).enumerated()), id: \.offset) { _, text in
                Text(verbatim: text)
                    .font(.watchReading(readingSize))
                    .foregroundStyle(content.crownActive ? type.plateColor : readingColor)
                    .contentTransition(.numericText())
                    .watchUncut(text)
                    .fixedSize()
                    .watchMeasured("sigue")
            }
            // Si ni la más corta cabe en un renglón, la primera en dos, partida entre palabras; si ni así, no va.
            if let first = readingOptions(focus).first {
                let (a, second) = halves(first, icon: nil)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach([a, second].filter { !$0.isEmpty }, id: \.self) { half in
                        Text(verbatim: half).watchUncut(half).fixedSize()
                    }
                }
                .font(.watchReading(readingSize))
                .foregroundStyle(readingColor)
            }
            Color.clear.frame(width: 0, height: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

extension Array where Element == String {
    /// Sin repetir el mismo texto seguido (el aviso y el título).
    func removingAdjacentDuplicates() -> [String] {
        reduce(into: []) { result, next in if result.last != next { result.append(next) } }
    }
}

/// La orilla de luz arriba del riel: se desvanece hacia abajo. Los botones ya no la llevan.
struct WatchGlassEdge<S: InsettableShape>: View {
    var shape: S

    var body: some View {
        shape.strokeBorder(LinearGradient(colors: [Color(watch: WatchMetrics.glassEdge), .clear], startPoint: .top,
                                          endPoint: .center),
                           lineWidth: WatchMetrics.glassEdgeWidth)
    }
}

/// La zona del pulso: cinco tramos en la escala de intensidad; el de ahora entero, los demás tenues.
public struct WatchZoneBar: View {
    public var zone: Int

    public init(zone: Int) { self.zone = min(max(zone, 1), 5) }

    public var body: some View {
        HStack(spacing: WatchMetrics.zoneBarSpacing) {
            ForEach(1...5, id: \.self) { i in
                Capsule()
                    .fill(Color(watch: WatchMetrics.intensity[i - 1]))
                    .opacity(i == zone ? 1 : WatchMetrics.zoneOffOpacity)
                    .frame(maxWidth: .infinity)
                    .frame(height: WatchMetrics.zoneBarHeight)
            }
        }
        .frame(width: WatchMetrics.zoneBarWidth)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: WatchText.zone(zone)))
    }
}

/// El brillo de arriba del fondo: el color del momento.
public enum WatchGlow: Hashable, Sendable {
    case none
    /// El color del tipo de entrenamiento (la serie).
    case accent
    /// El color de la zona de pulso (1 a 5): el descanso por pulso.
    case zone(Int)
    /// Oro: el final con récord.
    case record
}

/// El fondo del reloj: negro puro, con un brillo suave arriba en el color del momento. Con la muñeca abajo el brillo se
/// apaga.
public struct WatchBackground: View {
    public var glow: WatchGlow

    @Environment(\.trainingType) private var type
    @Environment(\.isLuminanceReduced) private var reduced
    @Environment(\.watchDecorHidden) private var hidden

    public init(glow: WatchGlow = .none) { self.glow = glow }

    private var color: Color? {
        switch glow {
        case .none: nil
        case .accent: type.plateColor
        case .zone(let zone): Color(watch: WatchMetrics.intensity[min(max(zone, 1), 5) - 1])
        case .record: Color(watch: WatchMetrics.record)
        }
    }

    public var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color(watch: WatchMetrics.background)
                if let color, !reduced, !hidden {
                    EllipticalGradient(colors: [color.opacity(WatchMetrics.glowOpacity), color.opacity(0)],
                                       center: .top, startRadiusFraction: 0, endRadiusFraction: 0.5)
                        .frame(width: proxy.size.width * 1.4, height: proxy.size.height * WatchMetrics.glowReach * 2)
                        .position(x: proxy.size.width / 2, y: 0)
                        .transition(.opacity)
                }
            }
            .animation(WatchMetrics.glowChange, value: glow)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// El tope de la letra según el tamaño de la pantalla (`WatchMetrics.maxDynamicType(for:)`).
struct WatchTextCap: ViewModifier {
    @Environment(\.watchScreenSize) private var screenSize
    func body(content: Content) -> some View {
        content.dynamicTypeSize(...WatchMetrics.maxDynamicType(for: screenSize))
    }
}

extension EnvironmentValues {
    /// El pulso se perdió (callado o sin Salud): las pantallas con pulso arriba dicen «♥ –».
    @Entry public var watchPulseLost = false
}


/// El nombre conserva la tipografía del título y el espacio de la hora. Al tocarlo responde como el resto del reloj.
private struct WatchExerciseTitleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.watchPressed(configuration.isPressed)
    }
}
