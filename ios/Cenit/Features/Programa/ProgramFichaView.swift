import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// La ficha de un programa que se va a abrir.
struct ProgramTarget: Identifiable, Hashable {
    let program: Program
    /// Baja sola hasta los estudios.
    var atScience = false

    var id: String { program.id }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id && lhs.atScience == rhs.atScience }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// Un programa: el que sigues abre «Tu programa»; los demás, su ficha.
struct ProgramScreen: View {
    /// Nil: el que sigues.
    let programID: String?
    let onRoutine: (String) -> Void
    let onExplore: () -> Void
    let onStarted: () -> Void
    let onGyms: () -> Void

    @Query(filter: #Predicate<EnrolledProgram> { $0.endedAt == nil }) private var activePrograms: [EnrolledProgram]

    var body: some View {
        if let programID, activePrograms.first?.programID != programID, let program = ProgramCatalog.program(programID) {
            ProgramFichaView(program: program, onActive: {}, onStarted: onStarted)
        } else {
            ProgramView(programID: programID, onRoutine: onRoutine, onExplore: onExplore, onStarted: onStarted, onGyms: onGyms)
        }
    }
}

/// La ficha de un programa fuera del recorrido: la misma tarjeta abierta (`RecorridoSheetCard`), que entra de lado. Se llega desde
/// Biblioteca, «Cambiar», Rutinas y «Tu programa». Abajo se empieza; sus semanas y sus pesos, a un toque.
struct ProgramFichaView: View {
    let program: Program
    var atScience = false
    /// Ya lo sigues y quieres verlo.
    let onActive: () -> Void
    let onStarted: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cenitPageMargins) private var margins
    @ScaledMetric(relativeTo: .body) private var type: CGFloat = 1
    @Query(filter: #Predicate<EnrolledProgram> { $0.endedAt == nil }) private var activePrograms: [EnrolledProgram]
    @State private var photo = 1.0
    @State private var asksStart = false
    @State private var weeks: ProgramTarget?

    var body: some View {
        let isActive = activePrograms.first?.programID == program.id
        GeometryReader { proxy in
            let safe = proxy.safeAreaInsets
            let size = CGSize(width: proxy.size.width + safe.leading + safe.trailing, height: proxy.size.height + safe.top + safe.bottom)
            let frame = RecorridoFrame(size: size, safe: safe, margins: margins, type: type), slot = frame.slot(.program, sheet: true)
            ZStack(alignment: .topLeading) {
                RecorridoBackdrop(type: program.recorridoType).frame(width: size.width, height: size.height)
                ProgramPlate(program: program, height: slot.height,
                             photoHeight: RecorridoSheetCard.header(short: frame.isShort) * RecorridoStage.taller, photo: photo) {
                    RecorridoSheetCard(frame: frame, program: program, height: slot.height, atScience: atScience, photo: $photo,
                                       onClose: { dismiss() }, onPractice: { if isActive { onActive() } else { asksStart = true } },
                                       action: isActive ? "Ver tu programa" : activePrograms.isEmpty ? "Empezar este programa" : "Cambiar a este programa",
                                       isPushed: true, isYours: isActive,
                                       onWeeks: isActive ? nil : { weeks = ProgramTarget(program: program) })
                }
                .recorridoPlace(x: frame.x, y: slot.y, width: frame.width, height: slot.height)
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .ignoresSafeArea()
        }
        .dynamicTypeSize(...RecorridoRoot.largest)
        .background(CenitColor.page.ignoresSafeArea())
        .toolbar(.hidden, for: .tabBar)
        .ownHeader()
        .modifier(ProgramStartQuestion(program: program, isPresented: $asksStart, onStarted: onStarted))
        .navigationDestination(item: $weeks) { target in
            ProgramView(programID: target.id, onStarted: { weeks = nil; onStarted() })
        }
        #if DEBUG
        // `-cenitSemanas YES`: sus semanas, ya abiertas.
        .task {
            guard LaunchFlags.bool("cenitSemanas"), weeks == nil else { return }
            try? await Task.sleep(for: .seconds(2))
            weeks = ProgramTarget(program: program)
        }
        #endif
    }
}

/// La tarjeta de un programa con su tela detrás.
struct ProgramPlate<Content: View>: View {
    let program: Program
    let height: CGFloat
    let photoHeight: CGFloat
    /// Cuánto se ve la tela.
    var photo = 1.0
    @ViewBuilder let content: Content

    var body: some View {
        content
            .background(alignment: .top) {
                ZStack(alignment: .top) {
                    CenitColor.Hero.scrim.color
                    RecorridoTextile(type: program.recorridoType, programID: program.id, height: photoHeight)
                        .frame(height: photoHeight)
                        .opacity(photo)
                }
                .frame(height: height, alignment: .top)
            }
            .environment(\.colorScheme, .dark)
            .cenitClip(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
    }
}

/// «¿Empezar…?» o «¿Cambiar de programa?»: una sola pregunta desde la ficha y desde sus semanas. Dice qué días, qué pasa con el que
/// dejas y para quién no es.
struct ProgramStartQuestion: ViewModifier {
    let program: Program
    @Binding var isPresented: Bool
    let onStarted: () -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context

    func body(content: Content) -> some View {
        let current = isPresented ? ProgramStore.active(in: context) : nil, active = current?.program
        content
            .cenitConfirm(isPresented: $isPresented,
                          title: active == nil ? Text("¿Empezar \(program.recorridoName)?") : Text("¿Cambiar de programa?"),
                          message: Text(verbatim: isPresented ? Self.message(program, leaving: active, week: current.flatMap { week(of: $0) }, now: app.now, context: context) : ""),
                          confirm: active == nil ? Text("Empezar este programa") : Text("Cambiar a este programa"), cancel: active == nil ? Text("Ahora no") : Text("Seguir con el mío"),
                          role: .normal) {
                ProgramStore.start(ProgramCatalog.program(program.id) ?? program, context: context, now: app.now)
                onStarted()
            }
    }

    private func week(of enrolled: EnrolledProgram) -> Int? {
        guard let program = enrolled.program else { return nil }
        return ProgramStore.status(of: enrolled, program: program, workouts: (try? context.fetch(FetchDescriptor<Workout>())) ?? [], now: app.now).currentWeek
    }

    /// - Parameter week: en cuál vas del que dejas.
    static func message(_ program: Program, leaving active: Program?, week: Int?, now: Date, context: ModelContext) -> String {
        var parts: [String] = []
        if let active {
            let name = active.name.resolved(english: AppLanguage.isEnglish)
            parts.append(week.map { String(localized: "Dejas «\(name)» en la semana \($0) de \(active.weeksCount).", comment: "Cambiar de programa: lo que dejas") }
                         ?? String(localized: "Dejas «\(name)».", comment: "Cambiar de programa: lo que dejas"))
            parts.append(String(localized: "Sus rutinas se quedan guardadas, sin día. Tu historial y tus récords no cambian."))
        } else {
            let data = ProgramData(program: program, mode: .preview, now: now, routines: (try? context.fetch(FetchDescriptor<Routine>())) ?? [],
                                   workouts: (try? context.fetch(FetchDescriptor<Workout>())) ?? [],
                                   exercises: (try? context.fetch(FetchDescriptor<Exercise>())) ?? [])
            parts.append(ProgramView.startMessage(data))
        }
        parts.append(String(localized: "No es para: \(RecorridoPlain.notForWhom)."))
        return parts.joined(separator: " ")
    }
}
