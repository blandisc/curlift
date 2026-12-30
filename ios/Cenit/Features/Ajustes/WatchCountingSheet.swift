import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// Lo que se ve en «Qué cuenta tu reloj»: una figura por familia, en el grupo que diga `WatchCounting`. Si mañana el reloj
/// cuenta otra, cambia de grupo sola.
struct WatchCountingFamily: Identifiable, Hashable {
    let key: String
    let name: String
    let group: LibraryGroup
    var id: String { key }

    @MainActor static var all: [WatchCountingFamily] {
        [.init(key: "hammer-curl", name: String(localized: "Curl", comment: "Familia de ejercicios"), group: .arms),
         .init(key: "barbell-row", name: String(localized: "Remo", comment: "Familia de ejercicios"), group: .back),
         .init(key: "lat-pulldown", name: String(localized: "Jalón", comment: "Familia de ejercicios"), group: .back),
         .init(key: "lateral-raise", name: String(localized: "Elevación lateral", comment: "Familia de ejercicios"), group: .shoulders),
         .init(key: "squat", name: String(localized: "Sentadilla"), group: .legs),
         .init(key: "bench-press", name: String(localized: "Banca"), group: .chest),
         .init(key: "deadlift", name: String(localized: "Peso muerto"), group: .back),
         .init(key: "db-shoulder-press", name: String(localized: "Hombro con mancuernas", comment: "Familia de ejercicios"), group: .shoulders),
         .init(key: "skull-crusher", name: String(localized: "Tríceps"), group: .arms),
         .init(key: "overhead-press", name: String(localized: "Press militar", comment: "Familia de ejercicios"), group: .shoulders),
         .init(key: "pull-up", name: String(localized: "Dominadas"), group: .back),
         .init(key: "dips", name: String(localized: "Fondos", comment: "Familia de ejercicios"), group: .chest),
         .init(key: "band-lat-pulldown", name: String(localized: "Jalón con banda", comment: "Familia de ejercicios"), group: .back),
         .init(key: "leg-extension", name: String(localized: "Extensión de pierna", comment: "Familia de ejercicios"), group: .legs),
         .init(key: "leg-curl", name: String(localized: "Curl femoral", comment: "Familia de ejercicios"), group: .legs),
         .init(key: "leg-press", name: String(localized: "Prensa", comment: "Familia de ejercicios"), group: .legs),
         .init(key: "db-row", name: String(localized: "Remo a un brazo", comment: "Familia de ejercicios"), group: .back)]
    }
}

/// Los tres grupos del dibujo.
enum WatchCountingGroup: CaseIterable, Hashable {
    case counts, notYet, cannot

    init(_ counting: WatchCounting) {
        switch counting {
        case .counts: self = .counts
        case .untested, .unreliable: self = .notYet
        case .stillWrist, .otherArm: self = .cannot
        }
    }

    var title: Text {
        switch self {
        case .counts: Text("Los cuenta")
        case .notYet: Text("Todavía no")
        case .cannot: Text("No se puede con el reloj")
        }
    }

    var reason: Text {
        switch self {
        case .counts: Text("Con los dos brazos a la vez")
        case .notYet: Text("Falla mucho, o falta probarlo")
        case .cannot: Text("Muñeca quieta, o un brazo a la vez")
        }
    }

    @MainActor static func families(of exercises: [Exercise]) -> [WatchCountingGroup: [WatchCountingFamily]] {
        let found = Dictionary(exercises.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        return Dictionary(grouping: WatchCountingFamily.all.filter { found[$0.key].flatMap(WatchCounting.init) != nil }) {
            found[$0.key].flatMap(WatchCounting.init).map(WatchCountingGroup.init) ?? .notYet
        }
    }
}

/// «Qué cuenta y qué no». Tocar una figura lleva a su ficha.
struct WatchCountingSheet: View {
    @Query private var exercises: [Exercise]
    @State private var ficha: FichaTarget?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let groups = WatchCountingGroup.families(of: exercises)
        NavigationStack {
            SettingsDetailSheet(Text("Qué cuenta tu reloj"), large: true) {
                ForEach(WatchCountingGroup.allCases, id: \.self) { group in
                    if let families = groups[group], !families.isEmpty { section(group, families) }
                }
                (groups.isEmpty ? Text("No hay ejercicios para mostrar.") : Text("Toca un ejercicio para abrir su ficha."))
                    .cenitText(.meta)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .ownHeader()
            .navigationDestination(item: $ficha) { target in
                FichaView(key: target.key, origin: .library(target.group), reading: target.reading, onBack: { ficha = nil })
            }
        }
        .presentationDetents([.large]) // diseño: libre — la ficha que se abre adentro conserva la forma de la hoja
        .presentationDragIndicator(.visible) // diseño: libre — la ficha que se abre adentro conserva la forma de la hoja
        .presentationCornerRadius(CenitRadius.sheet) // diseño: libre — la ficha que se abre adentro conserva la forma de la hoja
        .presentationBackground(CenitColor.background) // diseño: libre — la ficha que se abre adentro conserva la forma de la hoja
    }

    private func section(_ group: WatchCountingGroup, _ families: [WatchCountingFamily]) -> some View {
        // Con letra muy grande, una columna: la figura a la izquierda y el nombre a su lado, sin cortarse.
        let large = typeSize.isAccessibilitySize
        let label = large ? AnyLayout(HStackLayout(spacing: CenitSpacing.group)) : AnyLayout(VStackLayout(spacing: CenitSpacing.item))
        return VStack(alignment: .leading, spacing: CenitSpacing.group) {
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                group.title.cenitFont(.cardTitle).accessibilityAddTraits(.isHeader)
                group.reason.cenitText(.meta)
            }
            .fixedSize(horizontal: false, vertical: true)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CenitSpacing.group, alignment: .top),
                                     count: large ? 1 : 3), spacing: CenitSpacing.group) {
                ForEach(families) { family in
                    Button { ficha = FichaTarget(key: family.key, group: family.group) } label: {
                        label {
                            ExerciseThumb(size: .top, key: family.key, name: family.name)
                                .opacity(group == .cannot ? CenitOpacity.upcoming.rawValue : 1)
                            Text(family.name).cenitFont(.meta, weight: .semibold)
                                .foregroundStyle(group == .cannot ? CenitColor.secondaryLabel : CenitColor.label)
                                .multilineTextAlignment(large ? .leading : .center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: large ? .leading : .center)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.cenitPress)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(Text("Abre su ficha"))
                    .accessibilityIdentifier("reloj.cuenta.\(family.key)")
                }
            }
        }
    }
}
