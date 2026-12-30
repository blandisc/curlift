import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// El recorrido completo: una sola tarjeta que cambia de lugar, de alto y de contenido entre un paso y otro. Se regresa con el
/// botón o deslizando: la pantalla sigue al dedo y la anterior se asoma debajo.
struct RecorridoStage: View {
    let model: RecorridoModel
    let app: AppModel
    let frame: RecorridoFrame
    /// La sesión de tu primera serie, la de verdad.
    let session: SessionModel?
    let onStart: () -> Void
    let onLater: () -> Void
    let onEmpty: () -> Void
    let onFirstSet: () -> Void
    /// Salir de quien solo volvió a verlo (`RecorridoModel.isReplay`).
    let onClose: () -> Void
    @Binding var sheet: RecorridoSheet?
    /// Camino al Inicio: la pantalla de tu primer día, y cada pieza se va a su lugar.
    var landing: RecorridoLanding?

    /// Una pantalla del recorrido: el paso y si la tarjeta del programa está abierta.
    struct Scene: Equatable {
        var step: RecorridoModel.Step
        var isOpen = false
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rest = RecorridoRest()
    /// La portada se está guardando.
    @State private var coverLeaves = false
    /// Se llegó deslizando: nada vuelve a entrar.
    @State private var settled = false
    /// La primera tela se teje; las que siguen, no.
    @State private var woven: CGFloat = 0
    /// Cuánto se ve la foto de la tarjeta abierta.
    @State private var photo: Double = 1
    /// «Anotada».
    @State private var logged = false
    @State private var drag: CGFloat = 0
    @State private var beneath: Scene?
    /// Lo que mide «Tu programa», para llevarlo a su renglón.
    @State private var noteHeight: CGFloat = 0

    private var scene: Scene { Scene(step: model.step, isOpen: model.isSheetOpen) }

    var body: some View {
        if let landing { landed(landing) } else { walkthrough }
    }

    private var walkthrough: some View {
        ZStack(alignment: .topLeading) {
            if let beneath {
                let share = frame.size.width > 0 ? drag / frame.size.width : 0
                screen(beneath, isLive: false)
                    .offset(x: -Self.parallax * frame.size.width * (1 - share))
                    .opacity(CenitAlpha.soft + (1 - CenitAlpha.soft) * share)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            screen(scene, isLive: true).offset(x: drag)
        }
        .frame(width: frame.size.width, height: frame.size.height, alignment: .topLeading)
        .background(CenitColor.page)
        .cenitClipped()
        .gesture(HorizontalPan(onChange: pull, onEnd: release))
        .onChange(of: model.step, initial: true) { _, step in
            if step == .rest, let example { rest.start(example, byPulse: model.restsByPulse) } else { rest.stop() }
        }
        // Quien retoma ya con su programa encuentra la tela completa.
        .onAppear { if model.step != .cover, model.step != .needs { woven = 1 } }
        .onChange(of: model.restsByPulse) { _, byPulse in if model.step == .rest, let example { rest.start(example, byPulse: byPulse) } }
        .onDisappear { rest.stop() }
        .sensoryFeedback(.success, trigger: rest.isDone) { _, done in done }
        .sensoryFeedback(.selection, trigger: model.need?.id)
        .sensoryFeedback(.selection, trigger: model.weekdays)
        .sensoryFeedback(.impact, trigger: model.step) { _, step in step == .rest }
        .accessibilityAction(.escape) { if back != nil { goBack() } else if model.isReplay { onClose() } }
    }

    // MARK: Al Inicio

    private static let leastWords: CGFloat = 240

    /// Lo que dice la tarjeta va con ella hasta donde lo dice la de hoy. Su «Empezar» es el mismo botón en las dos pantallas:
    /// llega a su lugar sin apagarse, y así la tarjeta nunca va vacía.
    @ViewBuilder
    private func dayWords(_ program: Program, landing: RecorridoLanding, card: CGRect) -> some View {
        let goal = landing.goal?.card ?? card, inset = CenitSpacing.cardPadding, height = CenitButtonHeight.primary
        let from = CGRect(x: card.minX + inset, y: card.maxY - inset - height, width: card.width - 2 * inset, height: height)
        let to = landing.goal.flatMap { $0.ahead == 0 && $0.button.width > 0 ? $0.button : nil }
        let shift = to.map { CGSize(width: $0.minX - goal.minX - inset, height: $0.maxY - goal.maxY + inset) } ?? .zero
        let carriesButton = to != nil && !frame.isLargeType, p = landing.isStill ? 0 : landing.p
        RecorridoCarried(p: p, from: card, to: goal, fades: to == nil ? RecorridoLanding.Beat.words : RecorridoLanding.Beat.talk) { size in
            RecorridoDayCard(frame: frame, height: size.height, program: program, isReady: true, note: frame.isLargeType ? self.note(program) : nil,
                             showsFigure: false, showsButton: !carriesButton, onStart: {}, onLater: {}, onClose: nil)
                // Si va a la que se asoma, las palabras no se parten letra por letra: las corta la orilla.
                .frame(width: max(size.width, Self.leastWords), height: size.height, alignment: .topLeading)
                .modifier(RecorridoShifts(p: p, by: carriesButton ? shift : .zero))
                .frame(width: size.width, alignment: .leading)
                .cenitClip(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        }
        .modifier(RecorridoFadesOut(p: landing.isStill && carriesButton ? landing.p : 0, beat: RecorridoLanding.Beat.stillWords))
        if carriesButton, let to {
            RecorridoCarried(p: p, from: from, to: to, fades: RecorridoLanding.Beat.button) { _ in CapsuleButton("Empezar", fullWidth: true) {} }
                .environment(\.colorScheme, .dark)
        }
    }

    /// Tu primer día, igual a como quedó. Con `p` en 0 no se distingue de la pantalla que se acaba de quitar.
    private func landed(_ landing: RecorridoLanding) -> some View {
        let scene = Scene(step: .day), type = type(scene), slot = slot(scene), inset = Self.edge
        // Sin viaje, cada pieza se queda en su sitio y solo se funden.
        let p = landing.isStill ? 0 : landing.p, wordsBeat = landing.isStill ? RecorridoLanding.Beat.stillWords : RecorridoLanding.Beat.words
        let card = CGRect(x: frame.x, y: slot.y, width: frame.width, height: slot.height), below = slot.y + slot.height
        let brand = CGRect(origin: frame.brand, size: CGSize(width: HoyBrand.current.width(RecorridoBrand.height), height: RecorridoBrand.height))
        return ZStack(alignment: .topLeading) {
            RecorridoBackdrop(type: type).frame(width: frame.size.width, height: frame.size.height)
                .modifier(RecorridoFadesOut(p: p, beat: RecorridoLanding.Beat.page))
            if let program = model.program {
                if !frame.isLargeType {
                    let note = CGRect(x: frame.x, y: below + RecorridoFrame.under, width: frame.width, height: noteHeight)
                    RecorridoCarried(p: p, from: note, to: landing.goal?.row ?? note) { _ in
                        RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous).fill(CenitColor.card)
                    }
                    // Las palabras van dentro de su pieza: al encoger, nada se sale de ella.
                    RecorridoCarried(p: p, from: note, to: landing.goal?.row ?? note) { size in
                        self.note(program, isBare: true)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { if landing.p == 0 { noteHeight = $0 } }
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(width: size.width, height: noteHeight > 0 ? size.height : nil, alignment: .topLeading)
                            .cenitClip(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
                    }
                    .modifier(RecorridoFadesOut(p: landing.p, beat: wordsBeat))
                    if frame.fitsProgress(at: below + Self.programNote) {
                        RecorridoProgressNote().padding(.horizontal, CenitSpacing.inline)
                            .recorridoPlace(x: note.minX, y: note.maxY + RecorridoFrame.apart, width: note.width)
                            .modifier(RecorridoFadesOut(p: landing.p, beat: wordsBeat))
                    }
                }
                week(scene, isLive: false).modifier(RecorridoFadesOut(p: landing.p, beat: wordsBeat))
                RecorridoCarried(p: p, from: card, to: landing.goal?.card ?? card) { size in
                    ZStack(alignment: .topLeading) {
                        CenitColor.card
                        CenitColor.Hero.scrim.color
                        RecorridoTextile(type: type, programID: program.id, height: size.height)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: RecorridoWeaveFrame.corner - inset, style: .continuous).inset(by: inset))
                    .overlay { RecorridoWeaveFrame(color: type.color) }
                    .cenitClip(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
                }
                dayWords(program, landing: landing, card: card)
            }
            RecorridoCarried(p: p, from: brand, to: CGRect(origin: landing.goal?.brand ?? brand.origin, size: brand.size)) { _ in RecorridoBrand(color: type.color) }
        }
        .frame(width: frame.size.width, height: frame.size.height, alignment: .topLeading)
        .modifier(RecorridoFadesOut(p: landing.isStill ? landing.p : 0, beat: RecorridoLanding.Beat.still))
    }

    // MARK: Ir y regresar

    /// El título se alinea con la vista, no con la caja de sus letras.
    private static let nudge = CenitSpacing.line
    /// Cuánto se asoma corrida la pantalla de abajo.
    private static let parallax: CGFloat = 0.28
    /// Desde dónde, o con qué velocidad, soltar ya es regresar.
    private static let commits: (share: CGFloat, speed: CGFloat) = (0.36, 520)

    /// A dónde regresa lo que se ve.
    private var back: Scene? { model.isSheetOpen ? Scene(step: .program) : model.back.map { Scene(step: $0) } }

    /// Un cambio de pantalla con el mismo resorte para todo: la tarjeta, su contenido y el color.
    private func travel(_ change: () -> Void) {
        guard beneath == nil else { return }
        settled = false
        withAnimation(CenitMotion.animation(CenitMotion.travel, reduceMotion: reduceMotion)) { change() }
    }

    private func goBack() { travel { moveBack() } }

    private func moveBack() {
        if model.isSheetOpen { model.isSheetOpen = false } else if let step = model.back { model.go(step) }
    }

    private func pull(_ distance: CGFloat) {
        guard let back else { return }
        if beneath == nil {
            guard distance > 0 else { return }
            beneath = back
        }
        drag = min(max(0, distance), frame.size.width)
    }

    private func release(_ distance: CGFloat, _ speed: CGFloat) {
        guard beneath != nil else { return }
        let commits = drag > frame.size.width * Self.commits.share || speed > Self.commits.speed
        withAnimation(CenitMotion.animation(commits ? CenitMotion.arrive(0.3) : CenitMotion.settle, reduceMotion: reduceMotion)) {
            drag = commits ? frame.size.width : 0
        } completion: {
            // Lo de abajo ya se ve completo: se vuelve la pantalla sin que se note.
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                if commits { settled = true; photo = 1; moveBack() }
                drag = 0
                beneath = nil
            }
        }
    }

    private func leaveCover() {
        coverLeaves = true
        settled = false
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { model.go(.needs) }
        Task {
            try? await Task.sleep(for: .milliseconds(480))
            coverLeaves = false
        }
    }

    // MARK: Una pantalla

    private var example: RecorridoExample? { model.example }
    private var isRested: Bool { rest.isDone }

    private func type(_ scene: Scene) -> TrainingType {
        switch scene.step {
        case .cover, .needs, .ownWay, .empty: .empuje
        default: model.program?.recorridoType ?? .empuje
        }
    }

    private func slot(_ scene: Scene) -> RecorridoFrame.Slot {
        frame.slot(scene.step, sheet: scene.isOpen, ready: model.isReady, extraRow: model.need?.id == RecorridoNeed.strength)
    }

    private func screen(_ scene: Scene, isLive: Bool) -> some View {
        let type = type(scene), slot = slot(scene), hasCard = scene.step != .cover && scene.step != .needs
        return ZStack(alignment: .topLeading) {
            RecorridoBackdrop(type: type, bright: scene.step == .rest)
                .frame(width: frame.size.width, height: frame.size.height)
            if scene.step == .needs {
                RecorridoNeeds(frame: frame, rises: isLive && coverLeaves,
                               onOpen: { door in travel { model.open(door); weave() } },
                               onOwnWay: { travel { model.go(.ownWay) } },
                               onHistory: { if model.isReplay { travel { model.finish(without: .history) } } else { sheet = .history } })
                    .transition(CenitMotion.swap(waits: 0))
            }
            if hasCard {
                card(scene, slot: slot, type: type, isLive: isLive)
                    .transition(grows(to: slot))
            }
            if let title = title(scene) { heading(title) }
            extras(scene, slot: slot, isLive: isLive)
            // Van sobre la página, no sobre una tarjeta: su relleno se distingue también en claro.
            Group {
                chrome(scene, type: type)
                buttons(scene)
            }
            .environment(\.cenitOnPage, true)
            if scene.step == .cover || (isLive && coverLeaves) {
                RecorridoCover(frame: frame, isLeaving: scene.step != .cover, onStart: leaveCover)
            }
            brand(scene, type: type)
            // Encima de la portada: también de ahí se sale.
            if model.isReplay, scene.step == .cover || offersExit(scene) { exit(on: scene) }
        }
        .frame(width: frame.size.width, height: frame.size.height, alignment: .topLeading)
        // Con Reducir movimiento la tarjeta ya está en su lugar y en su alto; solo se funde lo que cambia.
        .transaction(value: slot) { if reduceMotion { $0.animation = nil } }
    }

    /// El renglón de donde salió la tarjeta.
    private var row: RecorridoFrame.Slot { frame.row(model.step == .ownWay || (model.need == nil && model.door == nil) ? nil : model.door) }

    private func grows(to slot: RecorridoFrame.Slot) -> AnyTransition {
        guard !reduceMotion else { return CenitMotion.swap() }
        let grow = AnyTransition.modifier(active: RecorridoGrow(frame: frame, row: row, target: slot, share: 0),
                                          identity: RecorridoGrow(frame: frame, row: row, target: slot, share: 1))
        let fade = AnyTransition.opacity.animation(CenitMotion.animation(CenitMotion.arrive(0.18, after: 0.17), reduceMotion: reduceMotion))
        return .asymmetric(insertion: grow, removal: grow.combined(with: fade))
    }

    private func weave() {
        guard woven == 0 else { return }
        withAnimation(CenitMotion.animation(CenitMotion.draw(1.05), reduceMotion: reduceMotion)) { woven = 1 }
    }

    // MARK: La tarjeta

    private static let dayWaits = 0.07, stepWaits = 0.11
    private static let edge = RecorridoWeaveFrame.line + CenitStroke.outline

    private func card(_ scene: Scene, slot: RecorridoFrame.Slot, type: TrainingType, isLive: Bool) -> some View {
        let isFramed = scene.step == .day || scene.step == .empty, inset = isFramed ? Self.edge : 0
        return ZStack(alignment: .topLeading) {
            backing(scene, type: type, isLive: isLive)
                .frame(width: frame.width, height: slot.height, alignment: .topLeading)
                .clipShape(RoundedRectangle(cornerRadius: RecorridoWeaveFrame.corner - inset, style: .continuous).inset(by: inset))
            ZStack(alignment: .topLeading) {
                content(scene, height: slot.height, isLive: isLive)
                    .frame(width: frame.width, height: slot.height, alignment: .topLeading)
                    .id(key(scene))
                    // Lo de tu primer día se lee en otra parte de la tarjeta: puede llegar antes y así nunca se ve vacía. Entre los
                    // pasos de la práctica los textos caen en el mismo lugar, y ahí uno espera al otro.
                    .transition(CenitMotion.swap(waits: scene.step == .day ? Self.dayWaits : Self.stepWaits))
            }
            if isFramed {
                RecorridoWeaveFrame(color: type.color).frame(width: frame.width, height: slot.height).allowsHitTesting(false).transition(.opacity)
            }
        }
        .frame(width: frame.width, height: slot.height, alignment: .topLeading)
        .cenitClip(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        // Con márgenes y no corrida: así lo que la hace crecer mide desde la orilla de la pantalla.
        .padding(EdgeInsets(top: slot.y, leading: frame.x, bottom: 0, trailing: 0))
    }

    /// El fondo: la foto de tu programa o el tono de las tarjetas.
    @ViewBuilder
    private func backing(_ scene: Scene, type: TrainingType, isLive: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            CenitColor.card
            if let program = model.program, scene.step == .program || scene.step == .day {
                let height = scene.isOpen ? RecorridoSheetCard.header(short: frame.isShort) * Self.taller : slot(scene).height
                ZStack(alignment: .top) {
                    CenitColor.Hero.scrim.color
                    // Quien llega a tu primer día sin pasar por aquí la encuentra completa.
                    RecorridoTextile(type: type, programID: program.id, height: height,
                                     woven: isLive && !reduceMotion && (scene.step == .program || woven > 0) ? woven : 1)
                        .frame(height: height)
                        .opacity(scene.isOpen ? photo : 1)
                }
                // Del programa a tu primer día es la misma foto: cambia de tamaño y no se va.
                .id("\(program.id)-\(scene.isOpen)")
                .transition(.opacity)
            }
        }
    }

    /// La foto de la tarjeta abierta baja un poco más que el encabezado.
    static let taller: CGFloat = 1.3

    /// Lo que distingue un contenido de otro: al cambiar, uno se va y el otro llega.
    private func key(_ scene: Scene) -> String {
        switch scene.step {
        case .program, .day: "\(scene.step.rawValue)-\(scene.isOpen)-\(model.program?.id ?? "")-\(model.isReady)"
        case .empty: "\(scene.step.rawValue)-\(model.empty.rawValue)"
        default: scene.step.rawValue
        }
    }

    @ViewBuilder
    private func content(_ scene: Scene, height: CGFloat, isLive: Bool) -> some View {
        let isSettled = !isLive || settled
        switch scene.step {
        case .cover, .needs: Color.clear
        case .ownWay:
            RecorridoOwnWayCard(frame: frame, height: height) { way in
                if way == .plan, !model.isReplay { return sheet = .plan }
                travel { model.finish(without: way == .free ? .free : way == .plan ? .plan : .routine) }
            }
        case .program:
            if let program = model.program {
                if scene.isOpen {
                    RecorridoSheetCard(frame: frame, program: program, height: height, atScience: model.opensAtScience, photo: isLive ? $photo : .constant(1),
                                       onClose: goBack, onPractice: { travel { model.go(.set) } })
                } else {
                    RecorridoProgramCard(frame: frame, program: program, height: height, onOpen: { open(atScience: false) },
                                         onScience: { open(atScience: true) }, onPractice: { travel { model.go(.set) } })
                }
            }
        case .set:
            if let example {
                RecorridoSetCard(frame: frame, height: height, key: example.key, name: model.name(example.key), sets: example.sets,
                                 weight: example.isWeightless ? nil : example.number(model.weight), unit: example.symbol, reps: model.reps,
                                 note: example.reserve.map { String(localized: "Termina cuando aún te salgan \($0) más") },
                                 onWeight: { step in count { model.nudgeWeight(step) } }, onReps: { step in count { model.nudgeReps(step) } },
                                 onHow: { sheet = .how(example.key) })
            }
        case .rest:
            if let example {
                RecorridoRestCard(frame: frame, height: height, example: example, type: type(scene), rest: rest,
                                  last: example.note(weight: model.weight, reps: model.reps), name: model.name,
                                  byPulse: Binding { model.restsByPulse } set: { byPulse in travel { model.restsByPulse = byPulse } })
            }
        case .raise:
            if let example {
                RecorridoRaiseCard(frame: frame, height: height, example: example, name: model.name(example.key), weight: model.weight, reps: model.reps,
                                   settled: isSettled, onWhy: { sheet = example.isWeightless ? .studies : .raise })
            }
        case .record:
            if let example {
                RecorridoRecordCard(frame: frame, height: height, example: example, name: model.name(example.key), weight: model.weight, reps: model.reps,
                                    settled: isSettled)
            }
        case .ai: RecorridoAICard(height: height)
        case .day:
            if let program = model.program {
                RecorridoDayCard(frame: frame, height: height, program: program, isReady: model.isReady, note: frame.isLargeType ? note(program) : nil, showsFigure: !model.isLeaving,
                                 onStart: onStart, onLater: onLater, onClose: model.isReplay ? onClose : nil)
            }
        case .empty:
            RecorridoEmptyCard(frame: frame, height: height, kind: model.empty, onAction: onEmpty, onChoose: { travel { model.change() } },
                               onClose: model.isReplay ? onClose : nil)
        case .first: first(height: height)
        }
    }

    private func open(atScience: Bool) {
        photo = 1
        travel { model.openSheet(atScience: atScience) }
    }

    private func count(_ change: () -> Void) {
        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { change() }
    }

    // MARK: Tu primera serie

    @ViewBuilder
    private func first(height: CGFloat) -> some View {
        if let session, let exercise = session.currentExercise, let spec = session.currentSpec {
            let weightless = session.info(for: exercise)?.isBodyweight == true
            RecorridoSetCard(frame: frame, height: height, key: exercise.exerciseID, name: model.name(exercise.exerciseID),
                             sets: exercise.sets.filter { $0.kind.isWorking }.count,
                             weight: weightless ? nil : session.needsWeight ? "–" : MassText.number(session.draftWeight), unit: WeightDisplay.unit.unit.symbol,
                             reps: session.draftReps, note: firstNote(weightless: weightless, reserve: spec.targetRPE.map { Int(Self.allOut - $0) }), strongNote: true,
                             onWeight: { step in count { nudge(session, step) } }, onReps: { step in count { session.stepReps(by: step) } },
                             onHow: { sheet = .how(exercise.exerciseID) })
                .disabled(logged)
        }
    }

    /// Un esfuerzo de 10 es que ya no salga ni una más.
    private static let allOut: Double = 10

    /// Del vacío se sale con un peso para empezar: el del ejemplo si es el mismo ejercicio.
    private func nudge(_ session: SessionModel, _ steps: Int) {
        if session.needsWeight, let example, let base = example.base, example.key == session.currentExercise?.exerciseID {
            session.setWeight(example.unit.kilograms(base))
        } else {
            session.nudgeWeightControl(by: Double(steps) * session.weightControlKind.step)
        }
    }

    private func firstNote(weightless: Bool, reserve: Int?) -> String {
        if weightless { return String(localized: "Termina cuando aún te salgan una o dos más") }
        guard let reserve, reserve > 0 else { return String(localized: "Empieza con un peso fácil") }
        return String(localized: "Cómodo: al acabar aún te salen \(reserve) más")
    }

    // MARK: Lo que va alrededor de la tarjeta

    private func title(_ scene: Scene) -> LocalizedStringResource? {
        guard !scene.isOpen else { return nil }
        let weightless = example?.isWeightless == true
        switch scene.step {
        case .cover, .needs, .day, .empty: return nil
        case .program: return model.door?.title
        case .ownWay: return "Empezar a tu modo"
        case .set: return "Anota la serie en un toque"
        case .rest: return model.restsByPulse ? "Avisa al bajar tu pulso" : isRested ? "Listo, sigue tu serie" : "Tu descanso arranca solo"
        case .raise: return weightless ? "Cuándo avanzar" : "Cuándo subir el peso"
        case .record: return "Tus récords se guardan solos"
        case .ai: return "La IA es 100 % opcional"
        case .first: return "Ahora sí, tu primera serie"
        }
    }

    private func heading(_ title: LocalizedStringResource) -> some View {
        Text(title).cenitFont(frame.isShort ? .sectionTitle : .displayTitle, weight: .bold)
            .foregroundStyle(CenitColor.label)
            .lineLimit(frame.isLargeType ? 2 : 1)
            .minimumScaleFactor(CenitShrink.tight)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("recorrido.titulo")
            .id(String(localized: title))
            .transition(CenitMotion.swap())
            .recorridoPlace(x: frame.x + Self.nudge, y: frame.title, width: frame.width, height: frame.card - frame.title)
    }

    @ViewBuilder
    private func brand(_ scene: Scene, type: TrainingType) -> some View {
        switch scene.step {
        case .cover, .needs, .day, .empty:
            RecorridoBrand(color: scene.step == .cover ? Color(darkPlate: CenitColor.Cover.ink) : type.color, sews: scene.step == .cover)
                .offset(x: frame.brand.x, y: frame.brand.y)
                .transition(.opacity)
                .allowsHitTesting(false)
        default: EmptyView()
        }
    }

    /// Regresar, qué es lo que ves y «Saltar intro».
    @ViewBuilder
    private func chrome(_ scene: Scene, type: TrainingType) -> some View {
        let hasBack = hasBack(scene)
        if hasBack {
            HStack(spacing: CenitSpacing.group) {
                RoundIconButton(Text("Regresar"), systemImage: "chevron.left", action: goBack).accessibilityIdentifier("recorrido.atras")
                // Uno se va antes de que llegue el otro: nunca se leen encimados.
                ZStack(alignment: .leading) {
                    if scene.step == .set { RecorridoTag(text: "Práctica").transition(CenitMotion.swap(waits: Self.tagWaits)) }
                    if scene.step == .rest { RecorridoTag(text: "Ejemplo acelerado").transition(CenitMotion.swap(waits: Self.tagWaits)) }
                }
            }
            .environment(\.cenitOnTint, true)
            .offset(x: frame.x, y: frame.top)
            .transition(.opacity)
        }
        if offersExit(scene), !model.isReplay { exit(on: scene) }
    }

    private func hasBack(_ scene: Scene) -> Bool {
        [.program, .ownWay, .set, .rest, .raise, .record, .ai].contains(scene.step) && !scene.isOpen
    }

    private func offersExit(_ scene: Scene) -> Bool { hasBack(scene) || scene.step == .needs }

    /// «Saltar intro», o «Cerrar» si solo volviste a verlo.
    private func exit(on scene: Scene) -> some View {
        let inRail = frame.skipsInRail
        // Sobre el campo de color de la portada el gris no se lee.
        let quiet = scene.step == .cover ? Color(darkPlate: CenitColor.Cover.ink) : CenitColor.secondaryLabel
        let button = Button { if model.isReplay { onClose() } else { travel { model.skip() } } } label: {
            Text(model.isReplay ? "Cerrar" : "Saltar intro").cenitFont(inRail ? .chip : .button).multilineTextAlignment(.center)
                .foregroundStyle(inRail ? CenitColor.label : quiet)
                .frame(width: inRail ? RecorridoFrame.tall : nil)
                .frame(minWidth: CenitButtonHeight.compact, minHeight: inRail ? RecorridoFrame.tall : CenitButtonHeight.compact)
                .background { if inRail { RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous).fill(CenitFill()) } }
                .contentShape(Rectangle())
        }
        .buttonStyle(CenitPressStyle())
        .accessibilityIdentifier(model.isReplay ? "recorrido.cerrar" : "recorrido.saltar")
        .environment(\.cenitOnPage, true)
        return Group {
            if inRail {
                // En el Duo cerrado los controles van en la franja del sistema, abajo.
                button.recorridoPlace(x: frame.skipX, y: frame.size.height - frame.bottom - RecorridoFrame.tall, width: RecorridoFrame.tall,
                                      height: RecorridoFrame.tall)
            } else {
                button.recorridoPlace(x: frame.x, y: frame.top, width: frame.width, height: CenitButtonHeight.compact, alignment: .topTrailing)
            }
        }
        .transition(.opacity)
    }

    /// Lo que va debajo o arriba de la tarjeta: las alternativas, tu semana, lo que sigue.
    @ViewBuilder
    private func extras(_ scene: Scene, slot: RecorridoFrame.Slot, isLive: Bool) -> some View {
        let below = slot.y + slot.height
        switch scene.step {
        case .program where !scene.isOpen:
            if let door = model.door {
                RecorridoOptions(frame: frame, door: door, selected: model.need?.id, top: below + RecorridoFrame.under, rises: isLive && !settled) { need in
                    travel { model.choose(need) }
                }
                .id(door)
                .transition(CenitMotion.swap(waits: 0))
            }
        case .day, .empty:
            week(scene, isLive: isLive)
            if scene.step == .day, let program = model.program, !frame.isLargeType {
                VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                    note(program)
                    if frame.fitsProgress(at: below + Self.programNote) {
                        // Al dejarlo listo la tarjeta se encoge y hace lugar: espera a que «Tu programa» haya subido.
                        RecorridoProgressNote().padding(.horizontal, CenitSpacing.inline)
                            .transition(CenitMotion.swap(waits: Self.noteWaits))
                    }
                }
                .recorridoPlace(x: frame.x, y: below + RecorridoFrame.under, width: frame.width)
                .transition(CenitMotion.swap())
            } else if scene.step == .empty, frame.fitsProgress(at: below + RecorridoFrame.apart) {
                RecorridoProgressNote().padding(.horizontal, CenitSpacing.inline)
                    .recorridoPlace(x: frame.x, y: below + RecorridoFrame.apart, width: frame.width)
                    .transition(CenitMotion.swap())
            }
        case .first:
            let row = (frame.isShort ? RecorridoUpNext.row.short : RecorridoUpNext.row.tall), items = upNext
            let free = frame.button - below - 2 * RecorridoFrame.under - RecorridoUpNext.more
            if !frame.isLargeType {
                RecorridoUpNext(items: items, room: min(items.count, max(0, Int(free / row))), height: row)
                    .recorridoPlace(x: frame.x, y: below + RecorridoFrame.under, width: frame.width)
                    .transition(CenitMotion.swap())
            }
        default: EmptyView()
        }
    }

    /// De la tarjeta a «Cómo vas», con «Tu programa» en medio.
    private static let programNote: CGFloat = 112
    private static let noteWaits = 0.36
    /// Lo que tarda en irse la etiqueta anterior.
    private static let tagWaits = 0.16

    private func note(_ program: Program, isBare: Bool = false) -> RecorridoProgramNote {
        RecorridoProgramNote(program: program, given: model.weekdays.count, used: model.usedWeekdays.count, least: model.daysRange.lowerBound,
                             usesBarbell: model.need?.id == RecorridoNeed.strength ? model.usesBarbell : nil, isBare: isBare,
                             onChange: { travel { model.change() } }, onBarbell: { travel { model.toggleBarbell() } })
    }

    private func week(_ scene: Scene, isLive: Bool) -> some View {
        let program = scene.step == .day ? model.program : nil, used = program == nil ? [] : model.usedWeekdays, color = type(scene).color
        let days = (1...7).map { weekday -> RecorridoWeek.Day in
            guard let program, model.weekdays.contains(weekday) else { return .init(color: color, isOn: false, isSpare: false) }
            guard let index = used.firstIndex(of: weekday), !program.days.isEmpty else { return .init(color: color, isOn: true, isSpare: true) }
            return .init(color: (TrainingType(rawValue: program.days[index % program.days.count].trainingType) ?? .full).color, isOn: true, isSpare: false)
        }
        return RecorridoWeek(frame: frame, color: color, days: days, isEnabled: program != nil, first: (used.first ?? 1) - 1,
                             isDrawn: !isLive || model.threadDrawn, onDrawn: { model.threadDrawn = true }) { weekday in
            withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { model.toggle(weekday) }
        }
        .transition(CenitMotion.swap())
    }

    /// Los demás ejercicios de hoy.
    private var upNext: [(name: String, plan: String)] {
        guard let exercises = model.program?.days.first?.exercises else { return [] }
        return exercises.dropFirst().map { exercise in
            let high = exercise.maxReps ?? exercise.reps
            let reps = high > exercise.reps ? String(localized: "\(exercise.reps) a \(high)") : exercise.reps.formatted()
            return (model.name(exercise.exerciseKey), "\(exercise.sets) × \(reps)")
        }
    }

    // MARK: Los botones de abajo

    @ViewBuilder
    private func buttons(_ scene: Scene) -> some View {
        Group {
            switch scene.step {
            case .set:
                if let example {
                    CapsuleButton(verbatim: done(example.isWeightless ? nil : example.mass(model.weight), model.reps), fullWidth: true) {
                        travel { model.restsByPulse = false; model.go(.rest) }
                    }
                    .accessibilityIdentifier("recorrido.hecha")
                }
            case .rest where !isRested:
                HStack(spacing: CenitSpacing.item) {
                    seconds(-30)
                    CapsuleButton(.secondary, fullWidth: true, action: { travel { goNext() } }) {
                        if frame.isLargeType { Text("Saltar descanso").minimumScaleFactor(CenitShrink.tight) } else {
                            Label { Text("Saltar descanso") } icon: { Image(systemName: "forward.end.fill") }
                        }
                    }
                    .accessibilityIdentifier("recorrido.saltarDescanso")
                    seconds(30)
                }
            case .rest, .raise, .record:
                CapsuleButton(nextTitle(scene.step), fullWidth: true) { travel { goNext() } }
                    .accessibilityIdentifier("recorrido.sigue")
            case .first: firstButton
            default: EmptyView()
            }
        }
        .id("\(scene.step.rawValue)-\(scene.step == .rest && isRested)")
        .transition(CenitMotion.swap())
        .recorridoPlace(x: frame.x, y: frame.button, width: frame.width)
    }

    private func goNext() { if let next = model.next { model.go(next) } }

    private func nextTitle(_ step: RecorridoModel.Step) -> LocalizedStringKey {
        switch step {
        case .rest: example?.isWeightless == true ? "Ver cuándo avanzar" : "Ver cuándo subir el peso"
        case .raise: "Ver los récords"
        default: "Ver mi primer día"
        }
    }

    /// «Hecha · 80 kg · 10 reps».
    private func done(_ mass: String?, _ reps: Int) -> String {
        [String(localized: "Hecha"), mass, String(localized: "\(reps) reps")].compactMap(\.self).joined(separator: " · ")
    }

    private func seconds(_ amount: Int) -> some View {
        Button { rest.add(Double(amount)) } label: {
            Text(verbatim: amount < 0 ? "−30" : "+30").cenitFont(.chip, numeric: true).foregroundStyle(CenitColor.label)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge) // el círculo no crece
                .frame(width: CenitButtonHeight.primary, height: CenitButtonHeight.primary)
                .background(CenitFill(), in: Circle())
        }
        .buttonStyle(CenitPressStyle())
        .accessibilityLabel(amount < 0 ? Text("Quitar 30 segundos") : Text("Agregar 30 segundos"))
    }

    @ViewBuilder
    private var firstButton: some View {
        if let session {
            if logged {
                CapsuleButton(fullWidth: true, action: {}) { Label { Text("Anotada") } icon: { Image(systemName: "checkmark") } }
                    .allowsHitTesting(false)
                    .accessibilityRemoveTraits(.isButton)
            } else if session.needsWeight {
                CapsuleButton("Elige el peso", fullWidth: true, action: {}).disabled(true).accessibilityIdentifier("recorrido.eligePeso")
            } else {
                let weightless = session.currentExercise.flatMap { session.info(for: $0) }?.isBodyweight == true
                CapsuleButton(verbatim: done(weightless ? nil : MassText.string(session.draftWeight), session.draftReps), fullWidth: true) {
                    guard !logged else { return }
                    logged = true
                    onFirstSet()
                }
                .accessibilityIdentifier("recorrido.hecha")
            }
        }
    }
}

/// La tarjeta sale del renglón que tocaste y crece hasta su lugar; al regresar, vuelve a él.
private struct RecorridoGrow: ViewModifier, Animatable {
    let frame: RecorridoFrame
    let row: RecorridoFrame.Slot
    var target: RecorridoFrame.Slot
    var share: CGFloat

    /// También a dónde llega: si tocas otra cosa mientras crece, cambia de rumbo sin brincar.
    nonisolated var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(share, .init(target.y, target.height)) }
        set { share = newValue.first; target.y = newValue.second.first; target.height = newValue.second.second }
    }

    func body(content: Content) -> some View {
        content
            .clipShape(Window(rect: share < 1 ? CGRect(x: frame.x, y: target.y, width: frame.width, height: row.height + (target.height - row.height) * share) : nil))
            .offset(y: (row.y - target.y) * (1 - share))
    }

    /// Nil, no recorta nada: ya en su lugar, la tarjeta sigue cambiando de alto sin que esto se entere.
    private struct Window: Shape {
        let rect: CGRect?
        func path(in bounds: CGRect) -> Path {
            guard let rect else { return Path(bounds.insetBy(dx: -bounds.width, dy: -bounds.height)) }
            return Path(roundedRect: rect, cornerRadius: CenitRadius.card, style: .continuous)
        }
    }
}
