import SwiftUI
import Testing
@testable import CenitDesign

@MainActor
struct PulseDescentTests {
    @Test(arguments: [100, 144, 180, 306])
    func haloIsInsideThePlot(width: Int) throws {
        let size = CGSize(width: CGFloat(width), height: PulseDescent.plotHeight)
        let plot = PulseDescentGeometry(top: 160, goal: 112, size: size, window: 60)
        let values: [Double] = [160, 162, 155, 124, 112, 96, 110]
        let readings = values.enumerated().map { PulseReading(time: Double($0.offset * 10), bpm: $0.element) }
        let radius = PulseDescent.haloRadius
        let safe = CGRect(origin: .zero, size: size).insetBy(dx: radius, dy: radius)
        for frame in 0...600 {
            let trace = try #require(plot.trace(readings, upTo: Double(frame) / 10))
            #expect(trace.head.x >= safe.minX && trace.head.x <= safe.maxX)
            #expect(trace.head.y >= safe.minY && trace.head.y <= safe.maxY)
        }
        #expect(plot.point(readings[0]).x == radius)
        #expect(plot.point(readings[4]).y == plot.goalY)
        #expect(plot.point(readings[5]).y > plot.goalY)
    }
}
