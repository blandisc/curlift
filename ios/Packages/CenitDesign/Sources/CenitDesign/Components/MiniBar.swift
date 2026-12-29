import SwiftUI

// MARK: - La sesión minimizada

/// «Seguir entrenando» (lienzo «Pulido de la sesión activa»): la ÚNICA barra de la sesión abierta, igual en el accesorio del
/// dock (iOS 26.1+), en la barra que flota antes de 26.1 y dentro de la rutina del día. El aro de 44 con la figura del
/// ejercicio adentro (se llena con el descanso o con las series), «Serie 2 de 3», el ejercicio, el tiempo y el ✓ que marca
/// la serie. Siempre completa: no se encoge al bajar.
///
/// Toda la cápsula abre la sesión; el ✓ marca la serie.
public struct MiniBar: View {
    /// Quién pone la cápsula: el accesorio del dock ya trae su vidrio (`.system`); suelta (antes de 26.1 y en la rutina
    /// del día) lleva el mismo vidrio propio (`.glass`).
    public enum Background: Sendable { case system, glass }

    /// El aro: la figura de 44 (la del compañero de superserie) con el avance encima.
    public static let ring: ExerciseImage.Size = .superset
    /// El ✓: 36 de cápsula, se toca en 44.
    public static let doneButton: CGFloat = CenitButtonHeight.filter

    public var artwork: ExerciseArtwork?
    public var exercise: String
    /// "Serie 2 de 3".
    public var setLine: Text
    /// Lo que falta del descanso o el tiempo de la sesión; nil para no mostrar nada.
    public var value: Text?
    /// Avance del descanso o de las series (0 a 1): llena el aro.
    public var progress: Double
    public var background: Background
    /// Lo que lee VoiceOver de la barra ("Volver a la sesión: Press inclinado, serie 2 de 3, descanso 0:48").
    public var openAccessibility: Text
    public var onOpen: () -> Void
    public var onDone: () -> Void

    public init(artwork: ExerciseArtwork? = nil, exercise: String, setLine: Text, value: Text? = nil, progress: Double,
                background: Background = .glass, openAccessibility: Text? = nil,
                onOpen: @escaping () -> Void = {}, onDone: @escaping () -> Void = {}) {
        self.artwork = artwork
        self.exercise = exercise
        self.setLine = setLine
        self.value = value
        self.progress = progress
        self.background = background
        self.openAccessibility = openAccessibility ?? Text(verbatim: exercise)
        self.onOpen = onOpen
        self.onDone = onDone
    }

    public var body: some View {
        HStack(spacing: CenitSpacing.group) {
            Button(action: onOpen) {
                HStack(spacing: CenitSpacing.group) {
                    MiniBarRing(progress: progress, artwork: artwork, exercise: exercise)
                    VStack(alignment: .leading, spacing: 0) {
                        setLine.cenitFont(.supporting, weight: .semibold, numeric: true).lineLimit(1)
                        Text(verbatim: exercise).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                            .cenitExerciseName(.shrinks)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let value {
                        value
                            .cenitFont(.sectionTitle, weight: .semibold, numeric: true, rounded: true)
                            .lineLimit(1)
                            .contentTransition(.numericText(countsDown: true))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(openAccessibility)
            .accessibilityHint(Text("Abre la sesión", bundle: .module))
            Button(action: onDone) {
                Image(systemName: "checkmark")
                    .cenitFont(.meta, weight: .bold)
                    .frame(width: Self.doneButton, height: Self.doneButton)
                    .background(CenitColor.fill, in: Circle())
                    .cenitTouchTarget(Self.doneButton)
            }
            .buttonStyle(.cenitPress)
            .accessibilityLabel(Text("Hecha", bundle: .module))
        }
        .padding(.leading, CenitSpacing.xxs)
        .padding(.trailing, CenitSpacing.item)
        .padding(.vertical, background == .glass ? CenitSpacing.xxs : 0)
        .foregroundStyle(CenitColor.label)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        // El vidrio conserva su borde, pero el contenido detrás de la barra no compite con la serie.
        .background(CenitColor.card, in: Capsule())
        .modifier(MiniBarGlass(isOn: background == .glass))
    }
}

/// El vidrio de la barra suelta: el mismo del accesorio del dock (con Reducir transparencia, el sistema lo vuelve sólido).
private struct MiniBarGlass: ViewModifier {
    var isOn: Bool
    func body(content: Content) -> some View {
        if isOn { content.glassEffect(.regular, in: Capsule()) } else { content }
    }
}

/// El aro de 44: la figura del ejercicio (la de `ExerciseImage`, encuadre cerrado) y el avance en el color del tipo
/// encima de su orilla.
struct MiniBarRing: View {
    var progress: Double
    var artwork: ExerciseArtwork?
    var exercise: String

    var body: some View {
        let stroke = CenitStroke.curve
        ZStack {
            ExerciseImage(size: MiniBar.ring, isElevated: false, artwork: artwork, exerciseName: exercise)
            Circle().inset(by: stroke / 2).stroke(CenitColor.separator, lineWidth: stroke)
            Circle().inset(by: stroke / 2)
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(TypeColor(), style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: MiniBar.ring.diameter, height: MiniBar.ring.diameter)
        .accessibilityHidden(true)
    }
}

extension MiniBar {
    /// Ejemplo de la mini barra en descanso por tiempo: serie 2 de 3, quedan 0:48.
    public static var sample: MiniBar {
        MiniBar(exercise: String(localized: "Press inclinado", bundle: .module),
                setLine: Text("Serie 2 de 3", bundle: .module), value: Text(CenitFormat.minutesSeconds(.seconds(48))),
                progress: 0.6)
    }
}

#Preview("Mini barra") {
    VStack(spacing: CenitSpacing.l) {
        MiniBar.sample.trainingType(.empuje)
        MiniBar.sample.trainingType(.pierna).preferredColorScheme(.dark)
    }
    .padding(CenitSpacing.screenMargin)
    .cenitScreenBackground()
}
