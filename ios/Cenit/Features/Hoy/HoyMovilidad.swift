import SwiftUI
import CenitCore
import CenitDesign

/// "Movilidad 10 min" en un descanso: cinco movimientos de dos minutos con un temporizador que avanza solo y vibra al
/// cambiar. Sin equipo y sin guardar nada: no cuenta como entrenamiento ni llena la semana.
struct MobilitySheet: View {
    struct Step: Identifiable {
        var id: Int
        var name: String
        var cue: String
    }

    static let stepSeconds = 120
    /// El alto de la barrita de cada paso.
    static let stepBar: CGFloat = 6
    static var steps: [Step] {
        [
            Step(id: 0, name: String(localized: "Gato y vaca"),
                 cue: String(localized: "En cuatro apoyos, redondea y arquea la espalda despacio, con la respiración.")),
            Step(id: 1, name: String(localized: "Rotación de espalda"),
                 cue: String(localized: "En cuatro apoyos, una mano en la nuca: abre el codo hacia el techo. Un minuto por lado.")),
            Step(id: 2, name: String(localized: "Zancada baja"),
                 cue: String(localized: "Rodilla atrás en el piso y cadera adelante hasta sentir el frente de la cadera. Un minuto por lado.")),
            Step(id: 3, name: String(localized: "Sentadilla profunda"),
                 cue: String(localized: "Baja lo más que puedas con los talones en el piso y quédate. Sube y baja si se cansa.")),
            Step(id: 4, name: String(localized: "Círculos de hombros"),
                 cue: String(localized: "Brazos estirados: círculos grandes hacia atrás y hacia adelante, sin prisa.")),
        ]
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Segundos acumulados antes de la última vez que se tocó Empezar o Seguir.
    @State private var banked: TimeInterval = 0
    /// Cuándo se tocó Empezar o Seguir. Nil: en pausa (o sin empezar).
    @State private var runningSince: Date?

    private var total: TimeInterval { TimeInterval(Self.stepSeconds * Self.steps.count) }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let elapsed = min(total, banked + (runningSince.map { context.date.timeIntervalSince($0) } ?? 0))
            let index = min(Self.steps.count - 1, Int(elapsed) / Self.stepSeconds)
            let finished = elapsed >= total
            content(elapsed: elapsed, index: index, finished: finished)
                .sensoryFeedback(.impact(weight: .medium), trigger: index)
                .sensoryFeedback(.success, trigger: finished) { _, new in new }
                .onChange(of: finished) { _, done in if done { runningSince = nil; banked = total } }
        }
    }

    private func content(elapsed: TimeInterval, index: Int, finished: Bool) -> some View {
        let step = Self.steps[index]
        let left = finished ? 0 : Self.stepSeconds - Int(elapsed) % Self.stepSeconds
        return HoySheetScreen(title: Text("Movilidad"),
                              subtitle: Text("Cinco movimientos de dos minutos. Sin equipo; no cuenta como entrenamiento.")) {
            let timer = Text(verbatim: SessionText.clock(TimeInterval(left)))
                .cenitFont(.sessionNumber, rounded: true)
                .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                .accessibilityLabel(Text("Quedan \(SessionText.clock(TimeInterval(left))) de este paso"))
            let heading = VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                Text(finished ? String(localized: "Listo") : String(localized: "Paso \(index + 1) de \(Self.steps.count)"))
                    .cenitText(.meta, weight: .semibold)
                Text(finished ? String(localized: "Diez minutos de movilidad hechos.") : step.name)
                    .cenitFont(.displayTitle)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: CenitSpacing.group) {
                        heading.fixedSize()
                        Spacer(minLength: 0)
                        timer.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: CenitSpacing.item) {
                        heading
                        timer
                    }
                }
                if !finished {
                    Text(step.cue).cenitFont(.bodyText).foregroundStyle(CenitColor.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            // Los cinco pasos: lleno lo hecho, el actual a la mitad de su avance.
            HStack(spacing: CenitSpacing.inline) {
                ForEach(Self.steps) { item in
                    GeometryReader { proxy in
                        let fraction = min(1, max(0, (elapsed - Double(item.id * Self.stepSeconds)) / Double(Self.stepSeconds)))
                        ZStack(alignment: .leading) {
                            Capsule().fill(CenitColor.fill)
                            Capsule().fill(CenitColor.label).frame(width: proxy.size.width * fraction)
                        }
                    }
                    .frame(height: Self.stepBar)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                ForEach(Self.steps) { item in
                    HStack(spacing: CenitSpacing.group) {
                        Image(systemName: item.id < index || finished ? "checkmark.circle.fill" : item.id == index ? "circle.inset.filled" : "circle")
                            .foregroundStyle(item.id <= index || finished ? CenitColor.label : CenitColor.tertiaryLabel)
                            .accessibilityHidden(true)
                        Text(item.name).cenitFont(.supporting)
                            .foregroundStyle(item.id == index && !finished ? CenitColor.label : CenitColor.secondaryLabel)
                    }
                }
            }
        } footer: {
            if finished {
                CapsuleButton("Cerrar", fullWidth: true) { dismiss() }
            } else if runningSince == nil {
                CapsuleButton(elapsed > 0 ? LocalizedStringKey("Seguir") : LocalizedStringKey("Empezar"), fullWidth: true) { runningSince = .now }
            } else {
                CapsuleButton("Pausar", role: .secondary, fullWidth: true) {
                    banked = elapsed
                    runningSince = nil
                }
            }
        }
    }
}
