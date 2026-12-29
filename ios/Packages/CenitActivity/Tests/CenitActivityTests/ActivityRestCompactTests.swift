import Testing
import Foundation
import SwiftUI
import CenitActivity
@testable import CenitActivityUI
import CenitDesign

/// En el descanso, la isla compacta no corta el reloj («0:…») y el circulito lleva la figura.
@Suite("Isla compacta en el descanso")
struct ActivityRestCompactTests {
    private func resting(_ state: CenitActivityAttributes.ContentState) -> ActivityPresentation {
        ActivityPresentation(attributes: .sample(now: .now), state: state)
    }

    @Test("En la isla compacta la serie conserva su número con ayuda, lastre o peso corporal")
    func compactSeriesUsesItsNumber() {
        var state = CenitActivityAttributes.ContentState.sampleWorking
        let expected = Text(state.set.formatted())
        state.isBodyweight = true
        for weight in [-22.5, 0, 2.5] {
            state.load.weight = weight
            #expect(resting(state).compactBig == expected)
        }
    }

    @Test("La placa de pulso conserva el pico y la isla pasa del mínimo al pulso y a listo")
    func pulseUsesReadingsWithoutTakingOverCompactIsland() throws {
        let now = Date.now
        var state = CenitActivityAttributes.ContentState.samplePulseRest(now: now)
        var p = resting(state)
        p.frozenAt = now
        let rest = try #require(state.rest)
        guard case .pulse(let readings, let goal, let peak, _, let minimum, _, let waitsBeforeMinimum) = p.plate.progress else {
            Issue.record("La placa debe dibujar el pulso reciente")
            return
        }
        #expect(readings.last == rest.heartRate)
        #expect(goal == rest.heartRateGoal)
        #expect(minimum != nil)
        #expect(!waitsBeforeMinimum)
        #expect(peak == rest.heartRatePeak)
        let end = rest.startedAt.addingTimeInterval(Double(try #require(rest.minimumSeconds)))
        #expect(p.compactRest == .timer(rest.startedAt...end))
        #expect(p.compactBig != p.big)
        p.frozenAt = end
        guard case .pulse(_, _, _, _, _, _, let waitsAfterMinimum) = p.plate.progress else {
            Issue.record("La placa debe mantener la curva mientras espera el pulso")
            return
        }
        #expect(waitsAfterMinimum)
        guard case .pulse(let fraction) = p.compactRest else {
            Issue.record("Al terminar el mínimo, el aro debe mostrar el pulso")
            return
        }
        #expect(fraction > 0 && fraction < 1)
        #expect(p.compactBig == p.big)

        p.state.rest?.heartRate = peak
        #expect(p.compactRest == .pulse(0))
        p.state.rest?.heartRate = goal
        #expect(p.compactRest == .pulse(1))
        p.frozenAt = now
        #expect(p.compactRest == .timer(rest.startedAt...end))
        p.state.rest?.kind = .time
        p.state.rest?.usesPulseFallback = true
        #expect(p.compactRest == rest.interval.map { .timer($0) })

        state.phase = .working
        state.restEnded = true
        p.state = state
        #expect(p.compactRest == .ready)
        p.state.restEnded = false
        #expect(p.compactRest == nil)
    }

    @MainActor
    @Test("La fila de acciones devuelve un tamaño finito en una propuesta sin límite")
    func actionRowFitsUnboundedWidth() throws {
        let render = ImageRenderer(content: UnboundedWidthProbe {
            ActivityPlateActions {
                Button("+30 s") {}.activityPlateButton(.secondary)
                Button("Saltar descanso") {}.activityPlateButton(.primary, weight: 2)
                Button("−30 s") {}.activityPlateButton(.secondary)
            }
        })
        let image = try #require(render.uiImage)
        #expect(image.size.width.isFinite && image.size.width > 0)
        #expect(image.size.height.isFinite && image.size.height > 0)
    }

    @MainActor
    @Test("Las lecturas compactas del Duo se dibujan antes del mínimo, esperando el pulso y sin lectura")
    func rendersNarrowPulseStates() throws {
        let now = Date.now
        var before = resting(.samplePulseRest(now: now))
        before.frozenAt = now
        var after = before
        after.frozenAt = now.addingTimeInterval(70)
        var fallback = resting(.sampleTimeRest(now: now))
        fallback.state.rest?.usesPulseFallback = true
        fallback.frozenAt = now
        let image = ImageRenderer(content: VStack(alignment: .leading, spacing: 16) {
            narrowExample("Para el mínimo", before)
            narrowExample("Esperando el pulso", after)
            narrowExample("Sin pulso · por tiempo", fallback)
        }
        .padding(14)
        .foregroundStyle(.white)
        .background(.black)
        .environment(\.colorScheme, .dark))
        image.scale = 3
        let png = try #require(image.uiImage?.pngData())
        if let folder = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
            try png.write(to: URL(fileURLWithPath: folder).appending(path: "duo-lecturas-compactas.png"))
        }
    }

    @MainActor
    private func narrowExample(_ label: String, _ presentation: ActivityPresentation) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) {
                CenitIslandCompactLeading(presentation)
                CenitIslandCompactTrailing(presentation).narrowReading
                    .frame(width: 36)
            }
            Text(verbatim: label).font(.footnote)
        }
    }

    @Test("El reloj del descanso reserva el ancho del valor más ancho, «00:00»")
    func reservesWidestTimer() throws {
        let p = resting(.sampleTimeRest(now: .now))
        let template = try #require(p.bigTemplate)
        #expect(template.count >= "00:00".count)
        #expect(template.allSatisfy { $0 == "0" || $0 == ":" })
    }

    @Test("La cuenta compacta reserva el ancho del intervalo y se cambia por el pulso al cumplir el mínimo")
    func compactClockUsesActualIntervalAndPulsePhase() throws {
        let now = Date.now
        var p = resting(.samplePulseRest(now: now))
        let template = try #require(p.compactTemplate)
        #expect(template == "0:00")
        p.state.rest?.minimumReached = true
        guard case .pulse = p.compactRest else {
            Issue.record("Al recibir el estado posterior al mínimo se debe dibujar el pulso")
            return
        }
        #expect(p.compactTemplate == nil)
        #expect(p.compactBig == p.big)
    }

    @Test("Hasta que llega el nuevo estado, la cuenta permanece visible")
    func keepsTheCountdownWhileWaitingForTheMinimumUpdate() throws {
        let now = Date.now
        var activity = resting(.samplePulseRest(now: now))
        let rest = try #require(activity.state.rest)
        let minimum = try #require(rest.minimumSeconds)
        let end = rest.startedAt.addingTimeInterval(Double(minimum))
        activity.frozenAt = end.addingTimeInterval(5)
        activity.state.rest?.minimumReached = false
        #expect(activity.compactRest == .timer(rest.startedAt...end))
        activity.state.rest?.minimumReached = true
        guard case .pulse = activity.compactRest else {
            Issue.record("Debe mostrar la lectura después de recibir la transición")
            return
        }
    }

    @MainActor
    @Test("La cuenta y el pulso reservan el mismo ancho en el Duo")
    func narrowReadingKeepsItsWidthWhenTheMinimumEnds() throws {
        let now = Date.now
        let before = resting(.samplePulseRest(now: now))
        var after = before
        after.state.rest?.minimumReached = true

        let readings = try [before, after].map { presentation in
            let view = CenitIslandCompactTrailing(presentation).narrowReading
            return try #require(ImageRenderer(content: view).uiImage).size
        }
        #expect(readings.allSatisfy { $0.width == ActivityPlateMetrics.narrowIslandReadingWidth && $0.height > 0 })
        #expect(readings[0].height == readings[1].height)
    }

    @Test("El aro estrecho cubre el intervalo del mínimo al máximo")
    func compactPulseLimitIsValid() throws {
        let now = Date.now
        var presentation = resting(.samplePulseRest(now: now))
        let rest = try #require(presentation.state.rest)
        let minimum = try #require(rest.minimumSeconds)
        let end = try #require(rest.endsAt)
        let start = rest.startedAt.addingTimeInterval(Double(minimum))
        #expect(presentation.compactPulseLimit == start...end)
        presentation.state.rest?.endsAt = start
        #expect(presentation.compactPulseLimit == nil)
    }

    @Test("En el descanso la figura del ejercicio sigue en el circulito")
    func restKeepsFigure() {
        let p = resting(.sampleTimeRest(now: .now))
        guard case .timer(let interval) = p.compactRest else {
            Issue.record("La isla debería tener un temporizador")
            return
        }
        #expect(p.artwork != nil)
        let ring = ActivityRestRing(interval: interval, diameter: ActivityPlateMetrics.compactRing, artwork: p.artwork)
        #expect(ring.artwork != nil)
    }
}

/// Reproduce la consulta de ancho sin límite que hace el host de la Actividad.
private struct UnboundedWidthProbe: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(ProposedViewSize(width: .infinity, height: nil)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
