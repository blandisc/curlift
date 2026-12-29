#if canImport(UIKit)
import CenitActivity
@testable import CenitActivityUI
import CenitDesign
import Foundation
import SwiftUI
import Testing
import UIKit

@MainActor
@Suite("Presentaciones de la Actividad en Vivo en el Duo")
struct DuoPresentationsTests {
    private typealias State = CenitActivityAttributes.ContentState

    @Test func rendersWorkingAndTimedStates() throws {
        var missingWeight = State.sampleWorking
        missingWeight.needsWeight = true
        var manual = State.sampleTimeRest(now: snapshotNow)
        manual.rest?.endsAt = nil
        var paused = State.sampleTimeRest(now: snapshotNow)
        paused.clockPausedAt = snapshotNow
        var ready = State.sampleWorking
        ready.restEnded = true

        try capture([
            ("Serie en curso", presentation(.activo)),
            ("Peso por elegir", review(missingWeight)),
            ("Descanso por tiempo", presentation(.tiempo)),
            ("Descanso manual", review(manual)),
            ("Descanso en pausa", review(paused)),
            ("Descanso terminado", review(ready)),
        ], name: "01-serie-y-descanso")
    }

    @Test func rendersPulseStates() throws {
        let minimum = State.samplePulseRest(now: snapshotNow)
        var waiting = minimum
        waiting.rest?.minimumReached = true
        var nearGoal = waiting
        if let goal = nearGoal.rest?.heartRateGoal { nearGoal.rest?.heartRate = goal + 1 }
        var fallback = State.sampleTimeRest(now: snapshotNow)
        fallback.rest?.usesPulseFallback = true
        var reached = State.sampleWorking
        reached.restEnded = true

        try capture([
            ("Cuenta hasta el mínimo", review(minimum)),
            ("Pulso por encima de la meta", review(waiting, at: snapshotNow.addingTimeInterval(70))),
            ("Pulso cerca de la meta", review(nearGoal, at: snapshotNow.addingTimeInterval(80))),
            ("Sin lectura · descanso por tiempo", review(fallback)),
            ("Meta alcanzada · descanso terminado", review(reached)),
        ], name: "02-descanso-por-pulso")
    }

    @Test func largePresentationsKeepTheStatusVisible() {
        var ended = State.sampleWorking
        ended.restEnded = true
        var fallback = State.sampleTimeRest(now: snapshotNow)
        fallback.rest?.usesPulseFallback = true
        var paused = State.sampleTimeRest(now: snapshotNow)
        paused.clockPausedAt = snapshotNow
        for state in [ended, fallback, paused] {
            let activity = review(state)
            #expect(activity.plate.line == activity.plate.islandLine)
            #expect(activity.plate.islandShortLine == nil)
        }
        let activity = ActivityPresentation(attributes: .sample(now: snapshotNow), state: paused)
        guard case .fraction(let elapsed) = activity.plate.progress else {
            Issue.record("El progreso en pausa debe quedarse fijo")
            return
        }
        #expect(elapsed == 0.6)
    }

    private func review(_ state: State, at date: Date = snapshotNow) -> ActivityPresentation {
        ActivityPresentation(attributes: .sample(now: snapshotNow), state: state, frozenAt: date)
    }

    private func capture(_ rows: [(String, ActivityPresentation)], name: String) throws {
        let sheet = VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                heading("Pantalla bloqueada", width: 350)
                heading("Isla expandida", width: 350)
                heading("Compacta", width: 68)
                heading("Solo aro", width: 68)
            }
            ForEach(rows.indices, id: \.self) { index in
                let (title, activity) = rows[index]
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: title).font(.headline)
                    row(activity)
                }
            }
        }
        .padding(20)
        .background(Color(red: 0.08, green: 0.09, blue: 0.11))
        .environment(\.colorScheme, .dark)
        .environment(\.locale, Locale(identifier: "es_MX"))

        let renderer = ImageRenderer(content: sheet)
        renderer.scale = 2
        let image = try #require(renderer.uiImage)
        #expect(image.size.width > 850 && image.size.height > CGFloat(rows.count * 160))
        if let folder = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
            let data = try #require(image.pngData())
            try data.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
        }
    }

    private func heading(_ title: String, width: CGFloat) -> some View {
        Text(verbatim: title)
            .font(.caption.weight(.semibold))
            .frame(width: width, alignment: width > 100 ? .leading : .center)
    }

    private func row(_ activity: ActivityPresentation) -> some View {
        HStack(spacing: 12) {
            CenitLockScreenView(activity)
                .frame(width: 350, height: 160)
                .background(.black, in: RoundedRectangle(cornerRadius: 24))
            CenitIslandExpandedView(activity)
                .frame(width: 350, height: 160)
            VStack(spacing: 8) {
                CenitIslandCompactLeading(activity)
                CenitIslandCompactTrailing(activity).narrowReading
                    .frame(width: 34)
            }
            .frame(width: 42, height: 88)
            .background(.black, in: Capsule())
            .frame(width: 68)
            CenitIslandMinimal(activity)
                .frame(width: 38, height: 38)
                .background(.black, in: Circle())
                .frame(width: 68)
        }
    }
}
#endif
