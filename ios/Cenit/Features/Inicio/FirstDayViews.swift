import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitImport

// Primer día v1. Regla del lenguaje: sin datos todavía, todo lo que viene va en contorno (lo que toca); nada se inventa.

/// Lo que las tres pantallas comparten: el plan, empezar, ver la rutina y las tres formas de tener la tuya.
@MainActor
struct FirstDayActions {
    let app: AppModel
    let context: ModelContext

    /// "Empezar": la guardada o la sugerida (que se guarda ahora). Con una sesión abierta, la abre.
    func start(_ plan: FirstDayPlan) {
        if app.session != nil { app.presentSession(); return }
        guard let routine = plan.routineToOpen(context: context) else { return }
        app.start(routine, context: context)
    }

    /// "Ver rutina": el detalle, en la pila de Entrenar (la sugerida se guarda ahora con sus días).
    func open(_ plan: FirstDayPlan) {
        guard let routine = plan.routineToOpen(context: context) else { return }
        app.tab = .entrenar
        app.entrenarRoute = .routine(routine.key)
    }

    /// "Elige un programa": Explorar programas, en Entrenar.
    func explore() {
        app.tab = .entrenar
        app.entrenarRoute = .explore
    }
}

/// Las tres formas de tener tu primera rutina (Hoy: "O empieza a tu manera"; Entrenar: "Ten tu primera rutina").
struct FirstDayWays: View {
    let title: Text
    var onProgram: () -> Void
    var onImport: () -> Void
    /// Sin él, no se ofrece «Arma tu rutina» (Hoy ya la ofrece en su portada).
    var onCreate: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            // Con la raya y el ícono de las secciones de Entrenar.
            EntrenarSectionHeader(icon: "plus") {
                CenitSectionHeader(title)
            }
            VStack(spacing: CenitSpacing.item) {
                LinkCard(systemImage: "chart.bar.xaxis", title: Text("Elige un programa"),
                         subtitle: Text("Planes listos para empezar"), action: onProgram)
                LinkCard(systemImage: "arrow.down.to.line", title: Text("Trae tu plan o tu historial"),
                         subtitle: Text("De tu IA, Strong o Hevy"), action: onImport)
                if let onCreate {
                    LinkCard(systemImage: "plus", title: Text("Arma tu rutina"),
                             subtitle: Text("Elige ejercicios de la biblioteca"), action: onCreate)
                }
            }
        }
    }
}

/// Sin rutinas, la portada de hoy invita a crear tu primer entrenamiento. La misma portada que los demás días (foto a todo
/// lo alto, velo, botón blanco), con el tejido de Tensión en grafito.
struct FirstWorkoutInvite: View {
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @State private var creating = false
    static let photo = "primer-entrenamiento"
    /// Lo mismo que las demás tarjetas del Inicio: al crear tu rutina no cambia de tamaño.
    static let coverHeight = HoyCardFrame<EmptyView>.height
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            Spacer(minLength: CenitSpacing.block)
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                Text("Tu primer entrenamiento")
                    .cenitFont(.displayTitle)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("Elige tus ejercicios y los días que vas a entrenar.")
                    .cenitFont(.supporting)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            CapsuleButton(fullWidth: true) { creating = true } label: {
                ViewThatFits(in: .horizontal) {
                    Text("Armar mi rutina").fixedSize()
                    Text("Nueva rutina").fixedSize()
                    Text("Empezar")
                }
            }
            .accessibilityLabel(Text("Armar mi rutina"))
            .accessibilityIdentifier("hoy.primeraRutina")
            // Lo mismo que en la tarjeta de los demás días: entrenar sin rutina, discreto, debajo del botón.
            HoyQuietButton("Empezar sin rutina") { app.startFree(context: context) }
                .padding(.top, -CenitSpacing.rowInset) // diseño: libre — resta el aire de su zona de toque
                .padding(.bottom, -CenitSpacing.group) // diseño: libre — resta el aire de su zona de toque
        }
        .padding(HoyCardFrame<EmptyView>.inset)
        .frame(maxWidth: .infinity, minHeight: Self.coverHeight, alignment: .bottomLeading)
        .background {
            ZStack {
                CenitColor.Hero.scrim.color
                    .overlay(alignment: .top) {
                        Image(Self.photo).resizable().scaledToFill()
                    }
                    .cenitClipped()
                    .accessibilityHidden(true)
                LinearGradient(stops: [
                    .init(color: CenitColor.Hero.scrim.color.opacity(0), location: 0.10),
                    .init(color: CenitColor.Hero.scrim.color.opacity(CenitAlpha.half), location: 0.25),
                    .init(color: CenitColor.Hero.scrim.color.opacity(CenitAlpha.scrim), location: 0.75),
                    .init(color: CenitColor.Hero.scrim.color, location: 1),
                ], startPoint: .top, endPoint: .bottom)
            }
        }
        .cenitClip(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .cenitRaisedCard(cornerRadius: CenitRadius.card)
        .environment(\.colorScheme, .dark)
        .fullScreenCover(isPresented: $creating) { RoutineEditorView(target: .new) }
    }
}

/// La semana del Primer día: lo que toca en aro (hoy con la franja y aro de 2), el descanso con un punto chico.
struct FirstWeekStrip: View {
    let days: [FirstDayPlan.Day]
    let now: Date
    let routineName: String

    /// Canvas: 76 de alto, aro de 10 y punto de descanso de 5.
    private static let height: CGFloat = 76
    private static let ring: CGFloat = 10
    private static let restDot: CGFloat = 5

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                VStack(spacing: CenitSpacing.inline) {
                    Text(HoyData.dayInitial(day.date))
                        .cenitFont(.legend)
                        .foregroundStyle(CenitColor.secondaryLabel)
                    Text(day.date.formatted(.dateTime.day()))
                        .cenitFont(.bodyText, weight: isToday(day) ? .bold : .medium, numeric: true)
                        .foregroundStyle(day.kind == .rest ? CenitColor.tertiaryLabel : CenitColor.label)
                    dot(day)
                }
                .frame(maxWidth: .infinity, minHeight: Self.height)
                .background {
                    if isToday(day) {
                        RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous)
                            .fill(day.kind == .today ? AnyShapeStyle(TypeColor(tint: .band)) : AnyShapeStyle(CenitColor.fill))
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(accessibility(day)))
            }
        }
    }

    private func isToday(_ day: FirstDayPlan.Day) -> Bool { day.kind == .today || day.kind == .todayRest }

    @ViewBuilder
    private func dot(_ day: FirstDayPlan.Day) -> some View {
        switch day.kind {
        case .today:
            Circle().strokeBorder(TypeColor(), lineWidth: CenitStroke.now).frame(width: Self.ring, height: Self.ring)
        case .planned:
            Circle().strokeBorder(TypeColor(), lineWidth: CenitStroke.hairline).frame(width: Self.ring, height: Self.ring)
        case .rest, .todayRest:
            Circle().fill(CenitColor.tertiaryLabel).frame(width: Self.restDot, height: Self.restDot)
                .frame(width: Self.ring, height: Self.ring)
        }
    }

    private func accessibility(_ day: FirstDayPlan.Day) -> String {
        let name = WeekPlan.calendar.isDate(day.date, inSameDayAs: now) ? String(localized: "Hoy") : HoyData.dayName(day.date)
        switch day.kind {
        case .today, .planned: return String(localized: "\(name): \(routineName)")
        case .rest, .todayRest: return String(localized: "\(name): descanso")
        }
    }
}
