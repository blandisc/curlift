import Foundation

/// Fatigue by zone from recent training. A rule, not a model:
/// every working set counts 1 when it was just done and fades linearly to 0 at 72 h.
public enum FatigueRule {
    /// Hours after which a set no longer counts.
    public static let window: Double = 72
    /// Decayed load from which a zone is "working" and "tired".
    public static let workingThreshold: Double = 2
    public static let tiredThreshold: Double = 6

    public enum Level: Int, Sendable, Comparable, CaseIterable {
        case fresh, working, tired
        public static func < (lhs: Level, rhs: Level) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// Working sets that hit a zone at a moment. `weight` lets a set count partially (0.5 for a secondary zone).
    public struct Stimulus: Sendable, Equatable {
        public var date: Date
        public var sets: Double
        public init(date: Date, sets: Double) {
            self.date = date
            self.sets = sets
        }
    }

    public struct Result: Sendable, Equatable {
        public var level: Level
        /// Decayed load inside the window.
        public var load: Double
        /// Hours since the most recent stimulus, or nil when there is none.
        public var hoursSinceLast: Double?
    }

    public static func evaluate(_ stimuli: [Stimulus], now: Date) -> Result {
        var load = 0.0
        var last: Date?
        for stimulus in stimuli where stimulus.date <= now {
            let hours = now.timeIntervalSince(stimulus.date) / 3600
            if hours < window { load += stimulus.sets * (1 - hours / window) }
            if last.map({ stimulus.date > $0 }) ?? true { last = stimulus.date }
        }
        let level: Level = load >= tiredThreshold ? .tired : load >= workingThreshold ? .working : .fresh
        return Result(level: level, load: load, hoursSinceLast: last.map { now.timeIntervalSince($0) / 3600 })
    }
}
