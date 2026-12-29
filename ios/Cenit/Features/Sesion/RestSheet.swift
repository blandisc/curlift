import SwiftUI
import CenitCore
import CenitDesign

/// La hoja de descanso: tres maneras, cada una con su dibujo. Por tiempo (automático o fijo, con la regla en pasos de 15 s),
/// por pulso (bajar a un número, recuperación o zona de Salud) o manual; y el alcance: esta serie, este ejercicio o siempre.
/// Se aplica al cerrar.
struct RestSheet: View {
    let model: SessionModel
    let ref: SetRef

    @State private var setting: RestSetting
    @State private var scope: RestScope = .thisExercise
    @State private var changed = false
    /// El tiempo fijo que se recuerda aunque se pase por otra opción.
    @State private var fixedSeconds: Int
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cenitLandscape) private var landscape
    @Environment(\.cenitShort) private var short
    @Environment(\.dismiss) private var dismiss

    /// Acostado sobra ancho y falta alto: el dibujo y las etiquetas van a un lado para que todo quepa sin recorrer.
    private var isWide: Bool { landscape && !typeSize.isAccessibilitySize }

    /// Los dibujos de las opciones de pulso: donde no caben (letra muy grande, el Duo cerrado) mandan las palabras.
    private var showsRowGlyphs: Bool { !typeSize.isAccessibilitySize && !short }

    /// Los valores del diseño para el pulso.
    static let belowBPM = 110
    static let zone = 1

    init(model: SessionModel, ref: SetRef) {
        self.model = model
        self.ref = ref
        let current = model.restSetting(for: ref)
        _setting = State(initialValue: current)
        if case .fixed(let seconds) = current {
            _fixedSeconds = State(initialValue: seconds)
        } else {
            _fixedSeconds = State(initialValue: model.session.restDurations.automaticSeconds(.work))
        }
    }

    private enum Kind { case time, pulse, manual }

    private var kind: Kind {
        switch setting {
        case .automatic, .fixed: .time
        case .manual: .manual
        case .heartRateBelow, .heartRateRecovery, .heartRateZone: .pulse
        }
    }

    var body: some View {
        // "Listo" al pie, donde llega el pulgar (antes una X de 32 arriba a la derecha): no hace falta adivinar que se
        // cierra arrastrando el asa. Lo elegido se aplica al cerrar, con el botón o arrastrando.
        CenitSheetScreen(Text("Descanso"), subtitle: Text(model.session.exercise(ref.slot)?.name ?? ""),
                         background: CenitColor.background) {
            cards
            switch kind {
            case .time: timeOptions
            case .pulse: pulseOptions
            case .manual:
                caption(Text("El reloj cuenta hacia arriba y no te avisa. Tocas Listo cuando quieras."))
            }
            // El alcance dice de qué es: sin la etiqueta, "Todos" no dice todos qué.
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                let layout = isWide ? AnyLayout(HStackLayout(spacing: CenitSpacing.group))
                    : AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.item))
                layout {
                    Text("Aplicar a").cenitText(.meta)
                    SegmentedCapsule(selection: scopeBinding, options: [
                        .init(.thisSet, title: Text("Esta serie")),
                        .init(.thisExercise, title: Text("Este ejercicio")),
                        .init(.always, title: Text("Todos")),
                    ])
                }
                let current = String(localized: "El descanso en curso conserva su duración.")
                if isWide, model.isResting {
                    caption(Text(verbatim: "\(Self.scopeDescription(scope)) \(current)"))
                } else {
                    caption(Text(Self.scopeDescription(scope)))
                    if model.isResting { caption(Text(verbatim: current)) }
                }
            }
        } footer: {
            Button { dismiss() } label: { Text("Listo") }
                .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
        }
        .onDisappear {
            if changed { model.applyRest(setting, scope: scope, for: ref) }
        }
    }

    static func scopeDescription(_ scope: RestScope) -> String {
        switch scope {
        case .thisSet: String(localized: "Solo para esta serie de hoy.")
        case .thisExercise: String(localized: "Se guarda para este ejercicio en tus próximas sesiones.")
        case .always: String(localized: "Cambia todos tus ejercicios, también los que tenían su propio descanso.")
        }
    }

    // MARK: Las tres maneras

    @ViewBuilder
    private var cards: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CenitSpacing.group))
            : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
        layout {
            ChoiceCard(Text("Tiempo"), subtitle: Text("cuenta atrás"), isSelected: kind == .time, inline: isWide, showsGlyph: !short,
                       action: { pick(.automatic) }) { RestGlyph(.countdown) }
            ChoiceCard(Text("Pulso"), subtitle: Text("con tu reloj"), isSelected: kind == .pulse, inline: isWide, showsGlyph: !short,
                       action: { pick(.defaultRecovery) }) { RestGlyph(.pulse) }
            ChoiceCard(Text("Manual"), subtitle: Text("tú decides"), isSelected: kind == .manual, inline: isWide, showsGlyph: !short,
                       action: { pick(.manual) }) { RestGlyph(.manual) }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Por tiempo

    private var isFixed: Bool { if case .fixed = setting { true } else { false } }

    @ViewBuilder
    private var timeOptions: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            SegmentedCapsule(selection: Binding(get: { isFixed }, set: { pick($0 ? .fixed(seconds: fixedSeconds) : .automatic) }),
                             options: [.init(false, title: Text("Automático")), .init(true, title: Text("Fijo"))])
            if isFixed {
                WeightRuler(values: fixedValues, selected: Double(fixedSeconds), style: .session, format: .duration) { value in
                    fixedSeconds = Int(value)
                    pick(.fixed(seconds: Int(value)))
                }
                .sensoryFeedback(.selection, trigger: fixedSeconds)
            } else {
                automaticBars
            }
        }
    }

    /// 13 marcas de 15 s alrededor del tiempo elegido, entre 0:15 y 10:00.
    private var fixedValues: [Double] {
        let step = RestSetting.fixedStep
        let range = RestSetting.fixedRange
        let center = min(max(fixedSeconds, range.lowerBound + 6 * step), range.upperBound - 6 * step)
        return (-6...6).map { Double(center + $0 * step) }
    }

    /// Calentamiento 1:00, trabajo 2:00 (en el color del tipo), pesadas 3:00 y series largas 3:00.
    private var automaticBars: some View {
        let durations = model.session.restDurations
        let rows: [(Text, Int, Bool)] = [
            (Text("Calentamiento"), durations.automaticSeconds(.warmup), false),
            (Text("Trabajo"), durations.automaticSeconds(.work), true),
            (Text("Pesadas"), durations.automaticSeconds(.heavy), false),
            (Text("10 reps o más"), durations.automaticSeconds(.work, reps: RestDurations.longSetReps), false),
        ]
        let longest = Double(rows.map(\.1).max() ?? 1)
        return VStack(alignment: .leading, spacing: CenitSpacing.group) {
            Grid(alignment: .leading, horizontalSpacing: CenitSpacing.group, verticalSpacing: CenitSpacing.group) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        row.0.cenitFont(.bodyText).foregroundStyle(CenitColor.secondaryLabel)
                        Capsule()
                            .fill(CenitColor.fill)
                            .overlay(alignment: .leading) {
                                GeometryReader { proxy in
                                    Capsule()
                                        .fill(row.2 ? AnyShapeStyle(TypeColor()) : AnyShapeStyle(CenitColor.secondaryLabel))
                                        .frame(width: proxy.size.width * Double(row.1) / longest)
                                }
                            }
                            .frame(height: CenitSpacing.item)
                            .accessibilityHidden(true)
                        Text(SessionText.clock(Double(row.1)))
                            .cenitFont(.bodyText, weight: .semibold, numeric: true)
                            .gridColumnAlignment(.trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            caption(Text("Según el tipo de serie y tus reps. Si la serie fue al límite, se alarga solo."))
        }
    }

    // MARK: Por pulso

    /// Los dibujos van en gris: la marca de la derecha ya dice cuál está elegida (una cosa se marca una vez).
    private var pulseOptions: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            SeparatedRows {
                RadioRow(Text("Bajar a un número"), subtitle: Text("Listo bajo \(Self.belowBPM) lpm"),
                         isOn: isBelow, action: { pick(.heartRateBelow(bpm: Self.belowBPM)) }) {
                    if showsRowGlyphs { RestGlyph(.below) }
                }
                RadioRow(Text("Recuperación"),
                         subtitle: Text("Listo al bajar \(CenitFormat.percent(Self.recoveryDrop)) desde tu pico"),
                         isOn: isRecovery, action: { pick(.defaultRecovery) }) {
                    if showsRowGlyphs { RestGlyph(.recovery) }
                }
                RadioRow(Text("Zona de Salud"), subtitle: Text("Listo al volver a la zona \(Self.zone)"),
                         isOn: isZone, action: { pick(.heartRateZone(zone: Self.zone)) }) {
                    if showsRowGlyphs { RestGlyph(.zone) }
                }
            }
            if HealthServices.hasLivePulse {
                caption(Text("En series pesadas nunca baja de \(SessionText.clock(Double(model.session.restDurations.minimumSeconds(.heavy)))). Si el reloj pierde la señal, cambia a tiempo."))
            } else {
                caption(Text("Necesita tu Apple Watch. Sin pulso, el descanso cuenta el tiempo."))
            }
        }
    }

    private static var recoveryDrop: Double {
        if case .heartRateRecovery(let drop) = RestSetting.defaultRecovery { return drop }
        return 0.3
    }

    private var isBelow: Bool { if case .heartRateBelow = setting { true } else { false } }
    private var isRecovery: Bool { if case .heartRateRecovery = setting { true } else { false } }
    private var isZone: Bool { if case .heartRateZone = setting { true } else { false } }

    // MARK: Ayudas

    private var scopeBinding: Binding<RestScope> {
        Binding(get: { scope }, set: { scope = $0; changed = true })
    }

    private func pick(_ value: RestSetting) {
        setting = value
        changed = true
    }

    private func caption(_ text: Text) -> some View {
        text.cenitText(.supporting)
            .fixedSize(horizontal: false, vertical: true)
    }
}
