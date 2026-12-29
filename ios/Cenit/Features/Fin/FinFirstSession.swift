import SwiftUI
import SwiftData
import CenitDesign
import CenitCore

/// El Fin de la primera sesión (onboarding): el sol vuelve a su arco y sube a lo más alto, tu primer cénit, y cierra lo que
/// abrió la bienvenida. Debajo, «Tu primera sesión en Cénit.» y la promesa que sigue.
struct FinFirstCenit: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @State private var start: Date?

    /// El alto del arco y cuánto tarda el sol en subir.
    static let height: CGFloat = 44 // diseño: libre — el arco del sol del Fin
    static let travel: Double = 1.15
    static let delay: Double = 0.15
    /// El arco del sol, tenue: 0.32.
    static let arcOpacity: Double = 0.32
    /// El halo del sol en claro (en oscuro, a la mitad): 0.25.
    static let glowLight: Double = 0.25

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            TimelineView(.animation(minimumInterval: nil, paused: start == nil || reduceMotion)) { timeline in
                let t = reduceMotion ? 1 : start.map { min(1, max(0, (timeline.date.timeIntervalSince($0) - Self.delay) / Self.travel)) } ?? 0
                Canvas { context, size in draw(in: &context, size: size, progress: WelcomeMark.easeOut(t)) }
            }
            .frame(height: Self.height)
            .accessibilityHidden(true)
            Text("Tu primera sesión en Curlift.")
                .cenitFont(.screenTitle)
                .accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
            Text("La próxima vez, en cada ejercicio, Curlift te dice cuánto subir.")
                .cenitFont(.bodyText)
                .foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CenitSpacing.inline)
        .onAppear { if start == nil { start = .now } }
    }

    /// Medio arco punteado de lado a lado; el sol lo recorre desde la izquierda y se queda arriba, al centro, con su luz.
    private func draw(in context: inout GraphicsContext, size: CGSize, progress: Double) {
        let sun = scheme == .light ? CenitColor.sunDeep(for: 1) : CenitColor.sun(for: 1)
        let r = WelcomeMark.sunRadius * WelcomeMark.size
        let center = CGPoint(x: size.width / 2, y: size.height - r)
        let rx = size.width / 2 - r * 2, ry = size.height - r * 3
        func point(_ p: Double) -> CGPoint {
            let a = Double.pi * (1 - p / 2)
            return CGPoint(x: center.x + cos(a) * rx, y: center.y - sin(a) * ry)
        }
        var arc = Path()
        arc.move(to: point(0))
        for i in 1...80 { arc.addLine(to: point(Double(i) / 40)) }
        context.stroke(arc, with: .color(sun.opacity(Self.arcOpacity)),
                       style: StrokeStyle(lineWidth: CenitStroke.outline, lineCap: .round, dash: [1.5, 4]))
        let here = point(progress)
        func circle(_ c: CGPoint, _ radius: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2))
        }
        context.drawLayer { glow in
            glow.addFilter(.blur(radius: WelcomeMark.glowRadius * WelcomeMark.size))
            glow.fill(circle(here, r * 1.8), with: .color(sun.opacity(scheme == .light ? Self.glowLight : CenitAlpha.half)))
        }
        context.fill(circle(here, r), with: .color(sun))
    }
}

/// «Guardar en Apple Salud» en el Fin de la primera sesión: un interruptor; al encenderlo sale la hoja de Salud. Si no se
/// puede, lo dice. Con Salud conectada, «Guardar» escribe esta sesión con sus calorías.
struct FinHealthRow: View {
    let metrics: WorkoutHealth?

    static func subtitle(_ metrics: WorkoutHealth?) -> String {
        let calories = metrics?.activeKilocalories != nil
        let pulse = metrics?.averageHeartRate != nil || metrics?.peakHeartRate != nil
        switch (calories, pulse) {
        case (true, true): return String(localized: "Con sus calorías y tu pulso.")
        case (true, false): return String(localized: "Con calorías, sin datos de pulso.")
        case (false, true): return String(localized: "Con pulso, sin datos de calorías.")
        case (false, false): return String(localized: "Sin datos de calorías ni pulso.")
        }
    }

    @Environment(\.modelContext) private var context
    @Environment(\.healthAuthorizer) private var health
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var permissions: FirstSessionPermissions?
    @State private var connected = false

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            HStack(spacing: CenitSpacing.group) {
                Image(systemName: "heart.fill")
                    .cenitIcon(.inRow)
                    .foregroundStyle(CenitColor.Intensity.pulse)
                    .frame(width: CenitButtonHeight.roundInRow, height: CenitButtonHeight.roundInRow)
                    .background(CenitColor.Intensity.pulse.opacity(CenitAlpha.tint), in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(connected ? "Se guarda en Apple Salud" : "Guardar en Apple Salud").cenitFont(.rowTitle)
                    Text(Self.subtitle(metrics)).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                Toggle(isOn: Binding(get: { connected }, set: { if $0 { connect() } })) { Text("Guardar en Apple Salud") }
                    .labelsHidden()
                    .tint(CenitColor.Progress.week.color)
                    .disabled(connected || permissions?.isRequesting == true)
            }
            .padding(.horizontal, CenitSpacing.rowInset)
            .cenitListRow()
            .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            .accessibilityElement(children: .combine)
            if let problem = permissions?.healthProblem {
                Group {
                    switch problem {
                    case .failed: Text("No pudimos abrir el permiso de Apple Salud. Conéctala después en Tú › Ajustes › Apple Salud.")
                    case .unavailable: Text("Este equipo no tiene Apple Salud. Curlift funciona igual.")
                    }
                }
                .cenitFont(.meta)
                .foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CenitSpacing.inline)
            }
        }
        .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion), value: connected)
    }

    private func connect() {
        let permissions = permissions ?? FirstSessionPermissions(context: context)
        self.permissions = permissions
        Task { connected = await permissions.connectHealth(health) }
    }
}
