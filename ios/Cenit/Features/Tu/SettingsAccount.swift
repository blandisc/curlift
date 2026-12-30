import SwiftUI
import CenitCore
import CenitDesign

@MainActor
struct SettingsAccount {
    let profile: UserProfile?
    let goals: WeeklyGoals?
    let days: OnboardingState?
    let gyms: [Gym]
    let program: EnrolledProgram?
    let pending: Int
    let push: (TuRoute) -> Void
    let present: (TuSheet) -> Void
    let support: () -> Void

    var suggestsDays: Bool {
        guard let days else { return false }
        return days.daysPerWeek > 0 && days.plannedWeekdays.isEmpty
    }

    func selectedDays(_ now: Date) -> Set<Int> {
        guard let days, days.daysPerWeek > 0 else { return [] }
        return suggestsDays ? FirstRun.proposedWeekdays(count: days.daysPerWeek, from: now) : days.plannedWeekdays
    }

    var gymName: String { (gyms.first(where: \.isActive) ?? gyms.first)?.name ?? TuData.gymsValue(gyms) }

    var profileRow: some View {
        let size = CenitButtonHeight.roundInRow
        let name = (profile?.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return Button { present(.profile) } label: {
            HStack(spacing: CenitSpacing.item) {
                InitialsAvatar(initials: InitialsAvatar.initials(of: name), image: ProfilePhoto.image(profile?.photoData))
                    .scaleEffect(size / InitialsAvatar.diameter)
                    .frame(width: size, height: size)
                Text(name.isEmpty ? String(localized: "Pon tu nombre") : name)
                    .cenitFont(.supporting).fixedSize(horizontal: false, vertical: true)
                Image(systemName: "pencil").cenitIcon(.inButton).accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityHint(Text("Abre tu perfil"))
        .accessibilityIdentifier("ajustes.perfil")
    }

    func gymCard(_ unit: MassUnit) -> some View {
        let gym = gyms.first(where: \.isActive) ?? gyms.first
        let setup = gym?.setup ?? .standard(for: unit)
        let weights = setup.plates.map(\.weight).sorted(by: >)
        let pounds = setup.unit == .pounds
        let value = gymName + " · " + (weights.isEmpty ? String(localized: "Sin discos") : MassText.symbol(setup.unit))
        return Button { push(.gyms) } label: {
            VStack(alignment: .leading, spacing: MosaicMetrics.wideGap) {
                MosaicHeading(title: Text("Gimnasios y discos"), value: Text(verbatim: value), style: MosaicMetrics.primaryTitle)
                ZStack {
                    HStack(spacing: CenitButtonHeight.session) {
                        ForEach(0..<2, id: \.self) { _ in
                            Capsule().fill(CenitColor.Chart.track.color)
                                .frame(width: CenitSpacing.item, height: CenitButtonHeight.session)
                        }
                    }
                    ViewThatFits(in: .horizontal) {
                        fullBar(weights, pounds: pounds).fixedSize()
                        BarbellPlates(perSide: weights, pounds: pounds).fixedSize()
                        BarbellPlates(perSide: Array(weights.prefix(4)), pounds: pounds).fixedSize()
                    }
                }
                .frame(maxWidth: .infinity)
                .wideDrawing()
                .accessibilityHidden(true)
            }
            .mosaicCard()
        }
        .buttonStyle(.cenitPress)
    }

    private func fullBar(_ weights: [Double], pounds: Bool) -> BarbellPlates {
        var bar = BarbellPlates(perSide: weights, pounds: pounds)
        bar.bothSides = true
        return bar
    }
}
