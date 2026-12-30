import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

// MARK: - Un solo aviso

/// Lo que hoy tiene algo que decirte, del más urgente al menos. En Inicio se ve uno; su hoja trae los demás.
@MainActor
struct HoyNotices {
    var missed: (day: HoyData.Day, routine: Routine)?
    var nudge: HoyNudge?
    var program: HoyProgress.ProgramTile?

    /// "Tirón A, mañana"; en inglés el día conserva su mayúscula.
    static func next(_ name: String, when: String) -> String {
        "\(name), \(Locale.current.language.languageCode == .spanish ? when.inSentence : when)"
    }

    var hasSheet: Bool { missed != nil || nudge != nil }
    var isEmpty: Bool { !hasSheet && program == nil }

    var first: (icon: String, title: String, detail: String)? {
        if let missed {
            return ("calendar", missed.routine.localizedName,
                    String(localized: "Quedó pendiente el \(missed.day.date.formatted(.dateTime.weekday(.wide)))", comment: "Inicio: Quedó pendiente el sábado"))
        }
        switch nudge {
        case .light(let suggestion):
            return ("arrow.down.right", String(localized: "Semana ligera de \(suggestion.name.inSentence)"), suggestion.since(now: .now))
        case .lightActive(let active):
            return ("arrow.down.right", String(localized: "Semana ligera de \(active.name.inSentence)"),
                    String(localized: "En curso, hasta el \(active.lastDay.formatted(.dateTime.weekday(.wide).day()))"))
        case .week(let review):
            return ("calendar", String(localized: "Tu semana"), review.headline)
        case nil: break
        }
        return program.map { ("list.bullet.rectangle", $0.name, $0.detail) }
    }
}

/// Lo que quedó pendiente de otro día.
struct HoyResumeSheet: View {
    let day: HoyData.Day
    let routine: Routine
    let onResume: () -> Void
    let onSkip: () -> Void

    var body: some View {
        HoySheetScreen(title: Text(verbatim: routine.localizedName),
                         subtitle: Text("Quedó pendiente el \(day.date.formatted(.dateTime.weekday(.wide))). Hacerla hoy no cambia lo que sigue.")) {
            TrainingSummaryText(String(localized: "\(routine.sortedItems.count) ejercicios · \(routine.estimatedMinutes) min"))
                .cenitText(.supporting, numeric: true)
        } footer: {
            CapsuleButton(.primary, fullWidth: true, action: onResume) { Text("Empezar \(routine.localizedName)") }
            CapsuleButton("Dejarla pasar", role: .secondary, fullWidth: true, action: onSkip)
        }
    }
}

// MARK: - Cambiar lo de hoy

enum HoyChange {
    case routine(Routine), move, adapt, phoneOnly, rest, program
}

// MARK: - Rompiste un récord

struct HoyDoneRecord: Identifiable, Hashable {
    var id: String
    var name: String
    var value: String
    var before: String
}

/// Los récords de hoy: el ejercicio, la marca nueva y la de antes.
struct HoyDoneRecordRows: View {
    let records: [HoyDoneRecord]
    static let limit = 2
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            ForEach(records.prefix(Self.limit)) { record in
                // En una tarjeta angosta, el peso: ni el nombre ni la marca se parten en dos renglones por las repeticiones.
                ViewThatFits(in: .horizontal) {
                    if !typeSize.isAccessibilitySize {
                        row(record, value: record.value).lineLimit(1)
                        row(record, value: HoyReachableRecord.withoutReps(record.value)).lineLimit(1)
                    }
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        name(record)
                        TrainingSummaryText(record.value).cenitFont(.supporting, weight: .semibold, numeric: true)
                    }
                }
                .foregroundStyle(CenitColor.Topic.record)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Récord nuevo: \(record.name), \(record.value), antes \(record.before)"))
            }
            if records.count > Self.limit {
                Text("y \(records.count - Self.limit) más").cenitText(.supporting)
            }
        }
        .padding(.top, CenitSpacing.item)
    }

    private func row(_ record: HoyDoneRecord, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.item) {
            name(record)
            Spacer(minLength: CenitSpacing.item)
            Text(verbatim: value).cenitFont(.supporting, weight: .semibold, numeric: true)
        }
    }

    private func name(_ record: HoyDoneRecord) -> some View {
        Label { Text(verbatim: record.name).cenitFont(.supporting, weight: .semibold) } icon: { Image(systemName: "trophy.fill").cenitIcon(.chevron) }
    }
}

/// El marco del día en dorado. La primera vez que lo ves se dibuja y se siente; después se queda quieto.
struct HoyRecordFrame: View {
    let period: String
    /// Cuánto va abierta su tarjeta (`HoyCardFrame`).
    let open: CGFloat
    @State private var drawn: CGFloat = 1
    @State private var cheers = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Lo que tarda en dar la vuelta.
    static let lap = Animation.easeInOut(duration: 0.9) // diseño: libre — una vuelta completa a la tarjeta, una sola vez
    static let wait = Duration.milliseconds(500)

    var body: some View {
        HoyCardWindow(open: open, inset: CenitStroke.today / 2)
            .trim(from: 0, to: drawn)
            .stroke(CenitColor.Topic.record, style: StrokeStyle(lineWidth: CenitStroke.today, lineCap: .round))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .sensoryFeedback(.success, trigger: cheers)
            .task {
                guard !reduceMotion, first else { return }
                drawn = 0
                try? await Task.sleep(for: Self.wait)
                guard !Task.isCancelled else { drawn = 1; return }
                withAnimation(Self.lap) { drawn = 1 }
                cheers += 1
            }
    }

    private var first: Bool {
        #if DEBUG
        if LaunchFlags.bool("cenitFestejo") { return true }
        #endif
        return CenitOnce.first("record", period: period)
    }
}
