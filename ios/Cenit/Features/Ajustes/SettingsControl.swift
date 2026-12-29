import SwiftUI
import CenitCore
import CenitDesign

// El control de la parte elegida («Señálalo»): una tarjeta debajo de tu próxima serie.

/// Lo que suena, vibra o llega al terminar el descanso.
struct RestEndAlerts: Hashable {
    var sound: Bool
    var vibration: Bool
    var locked: Bool
    var permission: AlertPermission
    /// Con Manual no hay fin: nada avisa.
    var isManual: Bool

    var arrivesLocked: Bool { locked && permission != .denied && permission != .notAsked }

    /// «Suena y vibra», «Avisa bloqueado», «No te avisa».
    var short: String {
        if isManual { return String(localized: "No te avisa", comment: "Ajustes: al terminar el descanso") }
        return switch (sound, vibration) {
        case (true, true): String(localized: "Suena y vibra", comment: "Ajustes: al terminar el descanso")
        case (true, false): String(localized: "Suena", comment: "Ajustes: al terminar el descanso")
        case (false, true): String(localized: "Vibra", comment: "Ajustes: al terminar el descanso")
        case (false, false): arrivesLocked ? String(localized: "Avisa bloqueado", comment: "Ajustes: solo con el iPhone bloqueado")
            : String(localized: "No te avisa", comment: "Ajustes: al terminar el descanso")
        }
    }

    /// Lo mismo, completo.
    var summary: String {
        switch (sound, vibration, arrivesLocked) {
        case (true, true, true): String(localized: "Suena y vibra, también con el iPhone bloqueado o en otra app.")
        case (true, false, true): String(localized: "Suena, también con el iPhone bloqueado o en otra app.")
        case (false, true, true): String(localized: "Vibra, también con el iPhone bloqueado o en otra app.")
        case (true, true, false): String(localized: "Suena y vibra con Curlift abierto.")
        case (true, false, false): String(localized: "Suena con Curlift abierto.")
        case (false, true, false): String(localized: "Vibra con Curlift abierto.")
        case (false, false, true): String(localized: "Solo te llega un aviso con el iPhone bloqueado o en otra app.")
        case (false, false, false): String(localized: "Nada te avisa al terminar.")
        }
    }

    /// Lo que pide permiso: quiere avisar con el iPhone bloqueado y iOS todavía no deja.
    var needsPermission: Bool { !isManual && locked && (permission == .denied || permission == .notAsked) }
}

/// Lo que se explica de cada manera de descansar. Los números salen de `RestDurations`.
enum RestHelp {
    static func text(_ setting: RestSetting, hasPulse: Bool) -> String {
        let times = RestDurations.standard
        let clock = SettingsText.clock
        switch RestMode(setting) {
        case .automatic:
            return String(localized: "Más pesada o más larga, más descanso. De \(RestDurations.longSetReps.formatted()) reps o más: \(clock(RestDurations.longSetSeconds)), o \(clock(RestDurations.longHeavySetSeconds)) si además fue pesada.")
        case .fixed:
            return String(localized: "El mismo tiempo para todas tus series.")
        case .pulse where !hasPulse:
            return String(localized: "Necesita Apple Watch. Mientras, cuenta \(clock(times.automaticSeconds(.warmup))), \(clock(times.automaticSeconds(.work))) o \(clock(times.automaticSeconds(.heavy))) según tu serie.")
        case .pulse:
            return String(localized: "Espera a tu pulso, mínimo \(clock(times.minimumSeconds(.work))) en todas tus series (\(clock(times.minimumSeconds(.warmup))) en calentamiento). Si no baja, sigue a los \(clock(times.maximumSeconds(.work))), o \(clock(times.maximumSeconds(.heavy))) si fue pesada.")
        case .manual:
            return String(localized: "Cuenta hacia arriba. Tú decides cuándo seguir.")
        }
    }
}

/// La tarjeta del control. Lo de adentro cambia con la parte; la tarjeta es una sola y se ajusta a lo que trae.
struct SettingsControlCard<Content: View>: View {
    let part: SettingsPart
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.cardGap) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cenitSwap(part, reduceMotion: reduceMotion)
            .padding(CenitSpacing.cardPadding)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .clipShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            .cenitRaisedCard()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ajustes.control")
    }
}

/// El título de un control, con su botón a la derecha.
struct SettingsControlTitle<Trailing: View>: View {
    let title: Text
    @ViewBuilder let trailing: Trailing

    var body: some View {
        CenitAdaptiveRow(spacing: CenitSpacing.item, stackedSpacing: CenitSpacing.item) {
            title.cenitFont(.rowTitle).frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            trailing
        }
        .frame(minHeight: CenitButtonHeight.filter)
    }
}

extension SettingsControlTitle where Trailing == EmptyView {
    init(_ title: Text) { self.init(title: title) { EmptyView() } }
}

extension View {
    /// Un texto o un control que cambia por otro en el mismo lugar: el de antes se va al instante y el nuevo entra con un
    /// fundido corto que no arranca de cero: nunca se ven dos encimados ni un cuadro vacío.
    func cenitSwap(_ value: some Hashable, reduceMotion: Bool) -> some View {
        // Dentro de su propio contenedor: sin él, SwiftUI cambiaba también la tarjeta que lo envuelve y se veía el hueco.
        ZStack(alignment: .topLeading) {
            id(value).transition(.asymmetric(
                insertion: .modifier(active: SwapOpacity(value: CenitAlpha.half), identity: SwapOpacity(value: 1)).animation(CenitMotion.animation(CenitMotion.reduced, reduceMotion: reduceMotion)), removal: .identity))
        }
    }
}

private struct SwapOpacity: ViewModifier {
    let value: Double
    func body(content: Content) -> some View { content.opacity(value) }
}

// MARK: - Descanso

struct RestControl: View {
    let example: RestExample
    let hasPulse: Bool
    let choose: (RestSetting) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    /// El tiempo fijo que tenía, para volver a él.
    @State private var fixedSeconds = 120

    var body: some View {
        SettingsControlTitle(title: Text("Descanso")) {
            // Sin movimiento no hay nada que repetir: el dibujo ya lo dice todo quieto.
            if !reduceMotion {
                RoundIconButton(Text("Ver el ejemplo acelerado"), systemImage: "arrow.clockwise", size: .inRow) { example.play() }
            }
        }
        detail.cenitSwap(example.mode, reduceMotion: reduceMotion)
        ReadableOptions(selection: Binding(get: { example.mode }, set: { pick($0) }), options: [
            .init(.automatic, title: Text(LocalizedStringResource("Automático (opción)", defaultValue: "Auto",
                                                                  comment: "Ajustes: una de cuatro opciones en un renglón; que sea corta"))),
            .init(.fixed, title: Text("Fijo")),
            .init(.pulse, title: Text(LocalizedStringResource("Por pulso (opción)", defaultValue: "Por pulso",
                                                              comment: "Ajustes: una de cuatro opciones en un renglón; que sea corta"))),
            .init(.manual, title: Text("Manual")),
        ], isTight: true)
        .accessibilityLabel(Text("Descanso"))
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            Text(RestHelp.text(example.setting, hasPulse: hasPulse)).cenitText(.supporting)
            Text("Si elegiste 90 s para una serie, conserva esos 90 s. Las demás usan este ajuste.").cenitText(.meta)
        }
        .fixedSize(horizontal: false, vertical: true)
        .cenitSwap(example.mode, reduceMotion: reduceMotion)
        .onAppear { remember() }
        .onChange(of: example.setting) { remember() }
    }

    private func remember() { if case .fixed(let seconds) = example.setting { fixedSeconds = seconds } }

    private func pick(_ mode: RestMode) {
        guard mode != example.mode else { return }
        switch mode {
        case .automatic: choose(.automatic)
        case .fixed: choose(.fixed(rounding: fixedSeconds))
        case .pulse: choose(.defaultRecovery)
        case .manual: choose(.manual)
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch example.mode {
        case .automatic: RestChoices(example: example)
        case .fixed:
            CenitAdaptiveRow(spacing: CenitSpacing.item, stackedSpacing: CenitSpacing.item) {
                Text("De \(RestSetting.fixedStep.formatted()) en \(RestSetting.fixedStep.formatted()) segundos").cenitText(.supporting)
                    .frame(maxWidth: .infinity, alignment: .leading)
                CenitStepper(Text("Tiempo"), value: Binding(get: { fixedSeconds }, set: { fixedSeconds = $0; choose(.fixed(seconds: $0)) }),
                             in: RestSetting.fixedRange, step: RestSetting.fixedStep) { SettingsText.clock($0) }
                    .fixedSize()
            }
            .frame(minHeight: CenitButtonHeight.minTapTarget)
        case .pulse: RestConditions(example: example)
        case .manual:
            Text("Sin sonido, sin vibración y sin aviso").cenitText(.supporting)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: CenitButtonHeight.minTapTarget)
        }
    }
}

/// Las tres series de Automático: tocar una la enseña en el dibujo.
private struct RestChoices: View {
    let example: RestExample
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CenitSpacing.item))
            : AnyLayout(EqualRow(spacing: CenitSpacing.item))
        layout {
            ForEach(RestSample.choices, id: \.self) { choice in
                let on = example.sample.matches(choice)
                Button { example.show(choice, reduceMotion: reduceMotion) } label: {
                    VStack(spacing: 0) {
                        Text(SettingsText.clock(choice.seconds)).cenitFont(.chip).foregroundStyle(CenitColor.label)
                        Text(choice.choiceName).cenitFont(.legend).foregroundStyle(CenitColor.secondaryOnFill)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget, maxHeight: .infinity)
                    .padding(.vertical, CenitSpacing.inline)
                    .background(CenitFill(), in: shape)
                    .overlay {
                        shape.strokeBorder(CenitColor.Rest.line.color, lineWidth: CenitStroke.hairline).opacity(on ? 1 : 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.cenitPress)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: SettingsNextSetCard.zoneRadius, style: .continuous) }
}

/// Lo que tiene que pasar en «Por pulso»: las dos cosas, y se ve cuál falta.
private struct RestConditions: View {
    let example: RestExample

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .subheadline) private var ring: CGFloat = 20
    private static let stroke: CGFloat = 3

    var body: some View {
        let now = example.conditions
        CenitAdaptiveRow(spacing: CenitSpacing.stack, stackedSpacing: CenitSpacing.item) {
            condition(goal, now.pulse)
            condition(Text("Descansa \(SettingsText.clock(RestReading.minimum))"), now.time)
        }
        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget,
               alignment: typeSize.isAccessibilitySize ? .leading : .center)
    }

    private var goal: Text {
        if case .heartRateZone(let zone) = example.setting { return Text("Baja a la zona \(zone)") }
        return Text("Baja a \(RestReading.goal(of: example.setting))", comment: "Ajustes, descanso por pulso: la meta en lpm")
    }

    private func condition(_ text: Text, _ progress: Double) -> some View {
        HStack(spacing: CenitSpacing.item) {
            ZStack {
                Circle().stroke(CenitColor.Chart.track.color, lineWidth: Self.stroke)
                Circle().trim(from: 0, to: progress)
                    .stroke(progress >= 1 ? CenitColor.Progress.week.color : CenitColor.label,
                            style: StrokeStyle(lineWidth: Self.stroke, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: ring, height: ring)
            .accessibilityHidden(true)
            text.cenitFont(.chip).foregroundStyle(CenitColor.label)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Al terminar

struct AlertControl: View {
    let alerts: RestEndAlerts
    /// Cuántas veces avisó cada cosa al probar: su ícono brinca.
    let rung: RestEndRung
    @Binding var sound: Bool
    @Binding var vibration: Bool
    @Binding var locked: Bool
    let allow: () -> Void
    let test: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if alerts.isManual {
            SettingsControlTitle(Text("Al terminar", comment: "Ajustes: qué te avisa al terminar el descanso"))
            Text("Tu descanso es Manual: cuenta hacia arriba y no te avisa.").cenitText(.supporting)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            SettingsControlTitle(title: Text("Al terminar", comment: "Ajustes: qué te avisa al terminar el descanso")) {
                Button("Probar", action: test)
                    .buttonStyle(.cenitCapsule(.secondary, size: .filter))
                    .disabled(!sound && !vibration && !alerts.arrivesLocked)
                    .accessibilityHint(Text("Termina el descanso del ejemplo con tus avisos"))
            }
            if alerts.needsPermission {
                PermissionNote(text: alerts.permission == .denied ? Text("Tu iPhone no deja que Curlift te avise.")
                                   : Text("Con el iPhone bloqueado, falta tu permiso para avisarte."), allow: allow)
            }
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CenitSpacing.item))
                : AnyLayout(EqualRow(spacing: CenitSpacing.item))
            layout {
                Toggle(isOn: $sound) { PillLabel(title: Text("Sonido"), systemImage: "speaker.wave.2", rung: rung.sound) }
                Toggle(isOn: $vibration) { PillLabel(title: Text("Vibración"), systemImage: "iphone.radiowaves.left.and.right", rung: rung.vibration) }
                Toggle(isOn: $locked) { PillLabel(title: Text("Bloqueado"), systemImage: "lock.iphone", rung: rung.locked) }
                    .toggleStyle(PillToggleStyle(isWaiting: alerts.needsPermission))
                    .accessibilityLabel(Text("Aviso con el iPhone bloqueado"))
            }
            .toggleStyle(PillToggleStyle())
            Text(alerts.summary).cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
                .cenitSwap(alerts, reduceMotion: reduceMotion)
        }
    }
}

/// Una pastilla que se enciende: llena con el color de la etiqueta.
struct PillToggleStyle: ToggleStyle {
    /// Está elegida, pero todavía no puede avisar (falta el permiso): se ve apagada.
    var isWaiting = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: SettingsNextSetCard.zoneRadius, style: .continuous)
        let isLit = configuration.isOn && !isWaiting
        Button {
            withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { configuration.isOn.toggle() }
        } label: {
            configuration.label
                .foregroundStyle(isLit ? CenitColor.onPrimaryAction : CenitColor.secondaryOnFill)
                .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget, maxHeight: .infinity)
                .padding(.vertical, CenitSpacing.inline)
                .background(isLit ? AnyShapeStyle(CenitColor.primaryAction) : AnyShapeStyle(CenitFill()), in: shape)
                .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

/// Cuántas veces ha avisado cada cosa con «Probar».
struct RestEndRung: Equatable {
    var sound = 0, vibration = 0, locked = 0
}

private struct PillLabel: View {
    let title: Text
    let systemImage: String
    let rung: Int

    var body: some View {
        VStack(spacing: CenitSpacing.line) {
            Image(systemName: systemImage).cenitIcon(.inRow).symbolEffect(.bounce, value: rung).accessibilityHidden(true)
            title.cenitFont(.meta, weight: .semibold).multilineTextAlignment(.center)
        }
        .padding(.horizontal, CenitSpacing.inline)
    }
}

/// Lo que falta permitir, en ámbar, con su arreglo al lado.
struct PermissionNote: View {
    let text: Text
    let allow: () -> Void

    var body: some View {
        CenitAdaptiveRow(spacing: CenitSpacing.group, stackedSpacing: CenitSpacing.item) {
            text.cenitFont(.meta).foregroundStyle(CenitColor.label)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            Button("Permitir", action: allow).buttonStyle(AttentionButtonStyle())
        }
        .padding(CenitSpacing.group)
        .background(CenitColor.caution.opacity(CenitAlpha.tint),
                    in: RoundedRectangle(cornerRadius: SettingsNextSetCard.zoneRadius, style: .continuous))
    }
}

/// El botón de lo que falta atender: ámbar lleno.
struct AttentionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .cenitFont(.chip)
            .foregroundStyle(CenitColor.Progress.onAdvance.color)
            .padding(.horizontal, CenitSpacing.controlPadding)
            .padding(.vertical, CenitSpacing.inline)
            .frame(minHeight: CenitButtonHeight.filter)
            .background(CenitColor.caution, in: Capsule())
            .cenitTouchTarget(height: CenitButtonHeight.filter)
            .opacity(configuration.isPressed ? CenitAlpha.pressed : 1)
    }
}

/// Cómo llega el aviso con el iPhone bloqueado: baja de arriba al probar, se quita solo o subiéndolo con el dedo.
struct RestAlertSample: View {
    let next: NextSet
    let isShown: Bool
    let close: () -> Void

    @State private var lift: CGFloat = 0
    /// Se pone arriba, fuera de la vista, y baja; al irse sube y hasta entonces se quita. Así otra animación de la pantalla
    /// no le corta la salida, y ya escondido no lo encuentra VoiceOver.
    @State private var isMounted = false
    @State private var isDown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Cuánto hay que subirlo para que se vaya.
    private static let enough: CGFloat = 24

    var body: some View {
        ZStack {
            if isMounted { card.onAppear { move(down: true) } }
        }
        .onChange(of: isShown) {
            guard isShown else { return move(down: false) }
            lift = 0
            // Si todavía iba de salida, regresa desde donde está.
            if isMounted { move(down: true) } else { isMounted = true }
        }
        .onAppear { isMounted = isShown }
    }

    private func move(down: Bool) {
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { isDown = down } completion: {
            if !isDown { isMounted = false }
        }
    }

    private var card: some View {
        HStack(spacing: CenitSpacing.group) {
            AppIconImage.inNotice
            VStack(alignment: .leading, spacing: 0) {
                Text("Descanso terminado").cenitFont(.chip).foregroundStyle(CenitColor.label)
                Text("Serie \(min(next.number + 1, next.total)) de \(next.exercise) · así llega con el iPhone bloqueado",
                     comment: "Ajustes, Probar: ejemplo del aviso")
                    .cenitFont(.meta).foregroundStyle(CenitColor.secondaryOnFill)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(CenitSpacing.cardPadding)
        // Flota sobre las tarjetas: un tono más claro que ellas y con sombra, para que no parezca otro renglón.
        .background {
            RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous).fill(CenitColor.card)
                .strokeBorder(CenitColor.cardFrame, lineWidth: CenitStroke.separator)
                .cenitShadow(.activity)
        }
        .padding(.top, CenitSpacing.group)
        .offset(y: lift)
        .visualEffect { [isDown, reduceMotion] card, proxy in
            // Fuera de la vista: su alto y lo que alcanza su sombra. Con Reducir movimiento solo aparece.
            card.offset(y: isDown || reduceMotion ? 0 : -(proxy.size.height + CenitShadow.activity.y + CenitShadow.activity.radius * 2))
                .opacity(isDown || !reduceMotion ? 1 : 0)
        }
        .gesture(DragGesture(minimumDistance: 4).onChanged { lift = min($0.translation.height, 0) }.onEnded { drag in
            if min(drag.translation.height, drag.predictedEndTranslation.height) < -Self.enough { return close() }
            withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { lift = 0 }
        })
        .accessibilityElement(children: .combine)
        .accessibilityAction(.escape, close)
    }
}

// MARK: - Los de un interruptor y las unidades

/// Un interruptor con lo que pasa ahora escrito al lado.
struct SwitchControl: View {
    let title: Text
    let detail: Text
    @Binding var isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            MonoToggle(title.fontWeight(.semibold), isOn: $isOn)
                .frame(minHeight: CenitButtonHeight.minTapTarget)
            detail.cenitText(.supporting)
                .fixedSize(horizontal: false, vertical: true)
                .cenitSwap(isOn, reduceMotion: reduceMotion)
        }
    }
}

struct UnitsControl: View {
    @Binding var unit: MassUnit

    var body: some View {
        SettingsControlTitle(Text("Unidades"))
        SegmentedCapsule(selection: $unit, options: [.init(MassUnit.kilograms, title: Text("Kilos")), .init(MassUnit.pounds, title: Text("Libras"))])
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityLabel(Text("Unidades"))
        Text("10 kg equivalen a unas 22 lb. Cambia cómo ves los pesos. Tu historial y el equipo de tu gimnasio se conservan.")
            .cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
    }
}
