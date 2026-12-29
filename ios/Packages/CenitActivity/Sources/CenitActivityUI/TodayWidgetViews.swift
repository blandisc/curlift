import AppIntents
import CenitActivity
import CenitDesign
import SwiftUI

/// WG: el widget de hoy. Tu semana es el recorrido del sol: sale el lunes, llega a lo más alto (el cénit) a media semana y
/// se pone el domingo. Los días hechos van llenos en el color de su rutina; hoy es el aro.
public struct TodayWidgetView: View {
    public enum Size: Sendable { case small, medium, rectangular, circular, inline }

    let content: TodayGlance.Content
    let size: Size

    public init(_ content: TodayGlance.Content, size: Size) {
        self.content = content
        self.size = size
    }

    public var body: some View {
        switch size {
        case .small: small
        case .medium: medium
        case .rectangular: rectangular
        case .circular: circular
        case .inline: Text(verbatim: inlineText)
        }
    }

    // MARK: Pantalla de inicio

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !content.week.isEmpty { WeekArc(content: content).frame(height: Self.smallArc) }
            Spacer(minLength: CenitSpacing.xxs)
            words(name: .cardTitle)
            Spacer(minLength: CenitSpacing.xxs)
            HStack(alignment: .center, spacing: CenitSpacing.xs) {
                detail.lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                if canStart { startButton(compact: true) }
            }
            .frame(minHeight: canStart ? Self.play : 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private var medium: some View {
        HStack(alignment: .center, spacing: CenitSpacing.l) {
            VStack(alignment: .leading, spacing: 0) {
                if !canStart { Spacer(minLength: 0) }
                words(name: .sectionTitle)
                detail.lineLimit(content.week.isEmpty ? 2 : 1).minimumScaleFactor(0.8).padding(.top, CenitSpacing.xxs)
                Spacer(minLength: CenitSpacing.xs)
                if canStart { startButton(compact: false) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            if !content.week.isEmpty {
                VStack(spacing: CenitSpacing.s) {
                    WeekArc(content: content, showsInitials: true)
                    weekCount.cenitText(.meta, numeric: true).lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private static let smallArc: CGFloat = 34
    private static let play: CGFloat = 36

    private func words(name: CenitTextStyle) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: eyebrow).cenitText(.meta).lineLimit(1)
            Text(verbatim: title).cenitText(name).lineLimit(size == .small ? 1 : 2).minimumScaleFactor(0.75)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var detail: some View {
        switch (content.moment, size) {
        case (.today(let routine), .small):
            // En dos renglones, junto al botón.
            VStack(alignment: .leading, spacing: 0) {
                Text("\(routine.exercises) ejercicios", bundle: .module)
                Text("\(routine.minutes) min", bundle: .module)
            }
            .cenitText(.meta, numeric: true)
        case (.today(let routine), _), (.training(let routine), .medium), (.done(let routine), .medium):
            Text(verbatim: summary(routine)).cenitText(.supporting, numeric: true)
        case (.done, _), (.training, _): weekCount.cenitText(.meta, numeric: true)
        case (.rest, .small), (.empty, .small): Text(verbatim: secondary).cenitText(.meta)
        case (.rest, _), (.empty, _): Text(verbatim: secondary).cenitText(.supporting)
        }
    }

    private var weekCount: Text { Text(verbatim: weekText) }

    private var canStart: Bool {
        switch content.moment {
        case .today, .training: true
        default: false
        }
    }

    private var isTraining: Bool { if case .training = content.moment { true } else { false } }

    private func startButton(compact: Bool) -> some View {
        Button(intent: CenitStartTodayIntent()) {
            HStack(spacing: CenitSpacing.xs) {
                Image(systemName: "play.fill").cenitIcon(.chevron)
                if !compact { Text(verbatim: startText).cenitFont(.chip) }
            }
            .foregroundStyle(CenitColor.background)
            .padding(.horizontal, compact ? 0 : CenitSpacing.m)
            .frame(minWidth: Self.play, minHeight: Self.play)
            .background(CenitColor.label, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: startText))
    }

    // MARK: Pantalla bloqueada

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: eyebrow).font(.caption2).foregroundStyle(.secondary)
            Text(verbatim: title).font(.headline).widgetAccentable()
            Text(verbatim: rectangularDetail).font(.caption).monospacedDigit()
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var rectangularDetail: String {
        switch content.moment {
        case .today(let routine): summary(routine)
        case .training, .done, .rest: weekText
        case .empty: secondary
        }
    }

    private var circular: some View {
        Gauge(value: Double(min(content.done, content.goal)), in: 0...Double(max(1, content.goal))) {
            Text(verbatim: weekText)
        } currentValueLabel: {
            Text(verbatim: "\(content.done)/\(content.goal)").monospacedDigit()
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
        .accessibilityLabel(Text(verbatim: weekText))
    }

    // MARK: Textos

    var eyebrow: String {
        switch content.moment {
        case .training: String(localized: "En curso", bundle: .module)
        case .today: String(localized: "Hoy toca", bundle: .module)
        case .done: String(localized: "Hecho hoy", bundle: .module)
        case .rest: String(localized: "Hoy", bundle: .module)
        case .empty: "Curlift"
        }
    }

    var title: String {
        switch content.moment {
        case .training(let routine), .today(let routine), .done(let routine): routine.name
        case .rest: String(localized: "Descanso", bundle: .module)
        case .empty: String(localized: "Arma tu semana", bundle: .module)
        }
    }

    var secondary: String {
        switch content.moment {
        case .rest(let next?, 1): String(localized: "Mañana, \(next.name)", bundle: .module)
        case .rest(let next?, let days): String(localized: "\(next.name) en \(days) días", bundle: .module)
        case .empty: String(localized: "Abre Curlift para ver qué toca.", bundle: .module)
        case .done(let routine): summary(routine)
        default: weekText
        }
    }

    private func summary(_ routine: TodayGlance.Routine) -> String {
        String(localized: "\(routine.exercises) ejercicios", bundle: .module) + " · " + String(localized: "\(routine.minutes) min", bundle: .module)
    }

    var weekText: String { String(localized: "\(content.done) de \(content.goal) esta semana", bundle: .module) }
    private var startText: String {
        isTraining ? String(localized: "Seguir", bundle: .module) : String(localized: "Empezar", bundle: .module)
    }
    private var inlineText: String {
        if case .empty = content.moment { title } else { "\(eyebrow): \(title)" }
    }
}

/// La semana en el recorrido del sol.
struct WeekArc: View {
    let content: TodayGlance.Content
    var showsInitials = false
    @Environment(\.locale) private var locale

    private static let today: CGFloat = 14
    private static let done: CGFloat = 10
    private static let planned: CGFloat = 8
    private static let rest: CGFloat = 4
    private static let line: CGFloat = 1
    private static let ring: CGFloat = 2.5
    private static let initials: CGFloat = 18

    var body: some View {
        GeometryReader { proxy in
            let height = proxy.size.height - (showsInitials ? Self.initials : 0)
            ZStack {
                Self.path(to: 1, width: proxy.size.width, height: height).stroke(CenitColor.fill, lineWidth: Self.track)
                // Lo que va de la semana, hasta hoy.
                Self.path(to: Double(content.todayIndex) / 6, width: proxy.size.width, height: height)
                    .stroke(CenitColor.tertiaryLabel, style: StrokeStyle(lineWidth: Self.track, lineCap: .round))
                ForEach(Array(content.week.enumerated()), id: \.offset) { index, day in
                    let point = Self.point(Double(index) / 6, width: proxy.size.width, height: height)
                    dot(day, isToday: index == content.todayIndex).position(point)
                    if showsInitials {
                        Text(verbatim: initial(index))
                            .cenitText(.chartLabel, weight: index == content.todayIndex ? .bold : nil)
                            .fixedSize()
                            .position(x: point.x, y: proxy.size.height - Self.initials / 2)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private static let steps = 48
    private static let track: CGFloat = 2

    private static func path(to end: Double, width: CGFloat, height: CGFloat) -> Path {
        Path { path in
            for step in 0...steps {
                let point = point(end * Double(step) / Double(steps), width: width, height: height)
                if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
    }

    /// Media vuelta suave: las orillas abajo, el centro arriba.
    private static func point(_ t: Double, width: CGFloat, height: CGFloat) -> CGPoint {
        let inset = today / 2
        let rise = 1 - pow(2 * t - 1, 2)
        return CGPoint(x: inset + (width - today) * t, y: height - inset - (height - today) * rise)
    }

    @ViewBuilder
    private func dot(_ day: TodayGlance.Day, isToday: Bool) -> some View {
        if let type = day.routine?.type {
            if day.isDone {
                Circle().fill(type.color).frame(width: isToday ? Self.today : Self.done, height: isToday ? Self.today : Self.done)
                    .widgetAccentable()
            } else if isToday {
                Circle().fill(CenitColor.card).overlay(Circle().strokeBorder(type.color, lineWidth: Self.ring))
                    .frame(width: Self.today, height: Self.today)
                    .widgetAccentable()
            } else {
                Circle().fill(CenitColor.card).overlay(Circle().strokeBorder(type.color.opacity(CenitAlpha.guide), lineWidth: Self.line))
                    .frame(width: Self.planned, height: Self.planned)
            }
        } else if isToday {
            Circle().fill(CenitColor.card).overlay(Circle().strokeBorder(CenitColor.label, lineWidth: Self.ring))
                .frame(width: Self.today, height: Self.today)
        } else {
            Circle().fill(CenitColor.tertiaryLabel).frame(width: Self.rest, height: Self.rest)
        }
    }

    private func initial(_ index: Int) -> String {
        let english = locale.language.languageCode?.identifier == "en"
        return (english ? ["M", "T", "W", "T", "F", "S", "S"] : ["L", "M", "X", "J", "V", "S", "D"])[index]
    }
}

/// El fondo: la tarjeta de siempre, sin brillos.
public struct TodayWidgetBackground: View {
    public init() {}
    public var body: some View { CenitColor.card }
}
