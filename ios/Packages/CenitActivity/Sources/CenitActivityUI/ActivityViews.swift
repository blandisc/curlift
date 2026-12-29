import AppIntents
import CenitActivity
import CenitDesign
import SwiftUI
#if os(iOS)
import WidgetKit
#endif

// Las vistas de la Live Activity y de la isla expandida, lienzo «Pulido de la sesión activa». Las dos usan las mismas piezas
// de `ActivityPlate` (CenitDesign); la extensión `CenitWidgets` solo las acomoda en `ActivityConfiguration`; aquí se prueban
// con snapshots.

/// La fila de botones con App Intents (el blanco es el del ejercicio de ahora; en la isla va solo): en descanso "+30 s" ·
/// "Saltar descanso" · "−30 s"; en serie "Saltar serie" y "Hecha · 34 × 10". VoiceOver lee la acción completa ("Marcar la
/// serie 2 hecha: 34 kilos por 10", "Quitar 30 segundos al descanso").
public struct CenitActivityButtons: View {
    var presentation: ActivityPresentation
    /// En la isla expandida: solo el botón principal, a lo ancho (`ActivityPresentation.islandActions`).
    var isIsland: Bool

    public init(_ presentation: ActivityPresentation, isIsland: Bool = false) {
        self.presentation = presentation
        self.isIsland = isIsland
    }

    public var body: some View {
        ActivityPlateActions {
            ForEach(isIsland ? presentation.islandActions : presentation.actions, id: \.self) { action in
                button(action)
                    .activityPlateButton(action == presentation.primaryAction ? .primary : .secondary,
                                         weight: isIsland ? 1 : weight(action))
                    .disabled(action == .shortenRest && presentation.state.rest?.canShorten == false)
                    .opacity(action == .shortenRest && presentation.state.rest?.canShorten == false ? CenitAlpha.disabled : 1)
            }
        }
    }

    @ViewBuilder
    private func button(_ action: CenitActivityAction) -> some View {
        // El peso va también en el texto: dentro de la Live Activity el sistema no respeta el del estilo.
        if action == .completeSet, presentation.state.opensWeightKeypad {
            // Sin peso todavía: "Hecha" no marcaría nada; este abre la app en la serie con el teclado.
            Button(intent: CenitChooseWeightIntent()) { presentation.label(action).fontWeight(.semibold) }
                .accessibilityLabel(presentation.chooseWeightAccessibility)
        } else {
            Button(intent: CenitActivityActionIntent(action)) { presentation.label(action).fontWeight(.semibold) }
                .accessibilityLabel(presentation.accessibility(action))
        }
    }

    private func weight(_ action: CenitActivityAction) -> CGFloat {
        switch action {
        case .completeSet: ActivityPlateMetrics.primaryWeight
        case .skipRest: ActivityPlateMetrics.restSkipWeight
        case .skipSet, .extendRest, .shortenRest: 1
        }
    }
}

/// Pantalla bloqueada: la fila del ejercicio con su figura y el número, la barra y los botones, en 160 de alto.
public struct CenitLockScreenView: View {
    var presentation: ActivityPresentation
    var style: ActivityPlateStyle

    /// - Parameter style: `.liveActivity` dentro de la Live Activity (el sistema pone la forma);
    ///   `.lockScreen` para dibujarla suelta, con su forma y su sombra (snapshots y vistas previas).
    public init(_ presentation: ActivityPresentation, style: ActivityPlateStyle = .liveActivity) {
        self.presentation = presentation
        self.style = style
    }

    public var body: some View {
        ActivityPlate(presentation.plate, style: style) { CenitActivityButtons(presentation) }
            .trainingType(presentation.attributes.trainingType)
    }
}

// MARK: - Dynamic Island

/// Isla expandida, a la izquierda de la cámara: el punto y "Serie 2 de 3" o "Descanso".
public struct CenitIslandExpandedLeading: View {
    var presentation: ActivityPresentation
    public init(_ presentation: ActivityPresentation) { self.presentation = presentation }

    public var body: some View {
        ActivityIslandSetLabel(presentation.plate)
            .trainingType(presentation.attributes.trainingType)
            .accessibilityElement(children: .combine)
    }
}

/// Isla expandida, a la derecha de la cámara: el tiempo de la sesión, que corre solo desde `startedAt`.
public struct CenitIslandExpandedTrailing: View {
    var presentation: ActivityPresentation
    public init(_ presentation: ActivityPresentation) { self.presentation = presentation }

    public var body: some View {
        ActivityIslandClock(presentation.plate)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Tiempo de la sesión: \(presentation.sessionClock)", bundle: .module))
    }
}

/// Isla expandida, abajo: la misma fila del ejercicio y los mismos botones que la pantalla bloqueada.
public struct CenitIslandExpandedBottom: View {
    var presentation: ActivityPresentation
    public init(_ presentation: ActivityPresentation) { self.presentation = presentation }

    public var body: some View {
        ActivityIslandBottom(presentation.plate) { CenitActivityButtons(presentation, isIsland: true) }
            .trainingType(presentation.attributes.trainingType)
            .environment(\.colorScheme, .dark)
    }
}

/// La isla expandida entera, como la acomoda el sistema (snapshots y comparación con el diseño).
public struct CenitIslandExpandedView: View {
    var presentation: ActivityPresentation
    public init(_ presentation: ActivityPresentation) { self.presentation = presentation }

    public var body: some View {
        ActivityIslandPlate(presentation.plate) { CenitActivityButtons(presentation, isIsland: true) }
            .trainingType(presentation.attributes.trainingType)
    }
}

/// Isla compacta, izquierda: la serie en el anillo, con la figura del ejercicio adentro.
public struct CenitIslandCompactLeading: View {
    var presentation: ActivityPresentation
    public init(_ presentation: ActivityPresentation) { self.presentation = presentation }

    public var body: some View {
        CenitIslandRing(presentation: presentation, diameter: ActivityPlateMetrics.compactRing)
    }
}

/// Isla compacta, derecha: la serie que toca, el tiempo que queda o la lectura del pulso.
public struct CenitIslandCompactTrailing: View {
    #if os(iOS)
    @Environment(\.self) private var environment
    #endif

    var presentation: ActivityPresentation
    public init(_ presentation: ActivityPresentation) { self.presentation = presentation }

    public var body: some View {
        #if os(iOS)
        if #available(iOS 27, *), environment.isDynamicIslandLimitedInWidth {
            narrowReading
        } else {
            reading
        }
        #else
        reading
        #endif
    }

    @ViewBuilder
    var narrowReading: some View {
        let isTimer: Bool = if case .timer = presentation.compactRest { true } else { false }
        Group {
            if presentation.timedRest?.usesPulseFallback == true {
                Image(systemName: "heart.slash")
                    .cenitFont(.meta, weight: .semibold)
                    .foregroundStyle(CenitColor.restOnPlate)
            } else {
                ActivityCompactTrailing(glyph: presentation.compactGlyph, value: presentation.compactBig,
                                        isAccent: presentation.state.phase == .resting, isRest: isTimer,
                                        template: presentation.compactTemplate, isNarrow: true)
                    .trainingType(presentation.attributes.trainingType)
            }
        }
        .frame(width: ActivityPlateMetrics.narrowIslandReadingWidth)
        .accessibilityHidden(true)
    }

    private var reading: some View {
        let isTimer: Bool = if case .timer = presentation.compactRest { true } else { false }
        return ActivityCompactTrailing(glyph: presentation.compactGlyph, value: presentation.compactBig,
                                       isAccent: presentation.state.phase == .resting, isRest: isTimer,
                                       template: presentation.compactTemplate)
            .trainingType(presentation.attributes.trainingType)
            .accessibilityHidden(true)
    }
}

/// Isla mínima: la serie en el anillo, con la figura del ejercicio adentro.
public struct CenitIslandMinimal: View {
    var presentation: ActivityPresentation
    public init(_ presentation: ActivityPresentation) { self.presentation = presentation }

    public var body: some View {
        CenitIslandRing(presentation: presentation, diameter: ActivityPlateMetrics.minimalRing)
    }
}

private struct CenitIslandRing: View {
    let presentation: ActivityPresentation
    let diameter: CGFloat
    #if os(iOS)
    @Environment(\.self) private var environment
    #endif

    private var isNarrow: Bool {
        #if os(iOS)
        if #available(iOS 27, *) { return environment.isDynamicIslandLimitedInWidth }
        #endif
        return false
    }

    private var narrowTimer: (interval: ClosedRange<Date>, tint: Color)? {
        guard isNarrow, presentation.compactTimerIsLive else { return nil }
        switch presentation.compactRest {
        case .timer(let interval): return (interval, CenitColor.restOnPlate)
        case .pulse: return presentation.compactPulseLimit.map { ($0, presentation.accent) }
        default: return nil
        }
    }

    var body: some View {
        Group {
            if let timer = narrowTimer {
                ActivityRestRing(interval: timer.interval, diameter: diameter, artwork: presentation.artwork,
                                 tint: timer.tint)
            } else {
                standardRing
            }
        }
        .trainingType(presentation.attributes.trainingType)
        .accessibilityElement()
        .accessibilityLabel(presentation.compactAccessibility)
    }

    @ViewBuilder
    private var standardRing: some View {
        switch presentation.compactRest {
        case .timer(let interval) where presentation.compactTimerIsLive:
            ActivityRestRing(interval: interval, diameter: diameter, artwork: presentation.artwork)
        case .timer(let interval):
            let now = presentation.frozenAt ?? presentation.state.clockPausedAt ?? .now
            let total = interval.upperBound.timeIntervalSince(interval.lowerBound)
            let fraction = total > 0 ? interval.upperBound.timeIntervalSince(now) / total : 0
            ring(fraction, tint: CenitColor.restOnPlate)
        case .pulse(let fraction):
            ring(fraction)
        case .ready:
            ring(1, tint: CenitColor.Progress.week.color)
        case nil:
            ring(presentation.exerciseProgress, segments: presentation.state.setCount)
        }
    }

    private func ring(_ progress: Double, segments: Int? = nil, tint: Color? = nil) -> some View {
        ActivityPlateRing(progress: progress, diameter: diameter, artwork: presentation.artwork,
                          segments: segments, tint: tint)
    }
}

// MARK: - Vistas previas

#Preview("Pantalla bloqueada · tres estados") {
    let now = Date.now
    let attributes = CenitActivityAttributes.sample(now: now)
    ScrollView {
        VStack(spacing: CenitSpacing.l) {
            CenitLockScreenView(ActivityPresentation(attributes: attributes, state: .sampleWorking), style: .lockScreen)
            CenitLockScreenView(ActivityPresentation(attributes: attributes, state: .sampleTimeRest(now: now)), style: .lockScreen)
            CenitLockScreenView(ActivityPresentation(attributes: attributes, state: .samplePulseRest(now: now)), style: .lockScreen)
        }
        .padding(12)
    }
}

#Preview("Isla") {
    let now = Date.now
    let p = ActivityPresentation(attributes: .sample(now: now), state: .sampleTimeRest(now: now))
    VStack(spacing: CenitSpacing.l) {
        HStack {
            CenitIslandCompactLeading(p)
            Spacer()
            CenitIslandCompactTrailing(p)
        }
        .padding(.horizontal, 10)
        .frame(width: 250, height: 37)
        .background(.black, in: Capsule())
        CenitIslandMinimal(p).frame(width: 37, height: 37).background(.black, in: Circle())
        CenitIslandExpandedView(p)
    }
    .padding()
}
