import SwiftUI
import CenitCore
import CenitDesign
import CenitMotion

/// Fuera del entrenamiento: «Hoy» en el color del tipo, la rutina en grande, cuántos ejercicios y los primeros con su carga,
/// y «Empezar» (`WatchStartScreen`). Sin riel antes de empezar (no hay avance); al terminar, el resumen con el riel lleno.
/// Sin rutina, pide abrir el iPhone.
struct WatchIdleScreen: View {
    let manager: WorkoutManager
    let connector: WatchConnector
    @Environment(\.watchChooseRoutine) private var chooseRoutine
    @State private var acknowledged: UUID?

    var body: some View {
        let routine = connector.routine(chosen: manager.chosenRoutineKey)
        WatchStartScreen(content(routine)) {
            // El «Empezar» que aparece donde estaba «Listo» no empieza con el segundo toque.
            guard manager.acceptsPrimary() else { return }
            if manager.outcome != nil {
                manager.dismissOutcome()
            } else if manager.leftover != nil {
                Task { await manager.resumeLeftover() }
            } else if manager.canContinueOnWatch {
                manager.continueOnWatch()
            } else {
                Task { await manager.startFromWatch() }
            }
        } onLink: {
            if manager.leftover != nil {
                manager.guarded(manager.finishLeftover)
            } else if manager.canContinueOnWatch {
                Task { await manager.exitWithoutSaving() }
            } else if let chooseRoutine, !offersFree(routine) {
                chooseRoutine()
            } else {
                // Sin rutina, «Entrenar libre» (Libre trae los básicos).
                manager.choose(WatchSetDisplay.freeRoutineKey)
            }
        }
        .task(id: connector.savedFinishID) {
            guard let saved = connector.savedFinishID, connector.confirmedFinish(manager.offlineFinishID) else { return }
            do { try await Task.sleep(for: .seconds(8)) } catch { return }
            acknowledged = saved
        }
    }

    private func content(_ routine: WatchPlannedRoutine?) -> WatchStartContent {
        // Después del final, cómo terminó, con «Listo».
        if let outcome = manager.outcome {
            let done = manager.outcomeSummary
            let stats = done.map { WatchText.glued("\($0.minutes) \(WatchText.minutes) · \($0.summary.sets) \(WatchText.setsTitle.lowercased())") } ?? ""
            var result = WatchStartContent.outcome(outcome, stats: stats)
            if outcome == .savedOnWatch, connector.confirmedFinish(manager.offlineFinishID) {
                result.caption = WatchText.phoneSaved
            } else if outcome == .healthDenied {
                result.caption = WatchText.noHealthAction
            }
            return result
        }
        if let workout = manager.leftover.flatMap({ $0.offline ?? $0.replica }) {
            // RETOMAR-A: el reloj cerró la app a media rutina.
            let progress = workout.session.progress
            let last = workout.session.logs.map(\.completedAt).max() ?? workout.startedAt
            let now = WatchSessionScreen.now(.now)
            return .leftHalfway(routine: workout.routineName, done: progress.done, total: progress.total,
                                minutesAgo: max(1, Int(now.timeIntervalSince(last) / 60)))
        }
        if manager.canContinueOnWatch {
            // El iPhone empezó y no contesta: seguir en el reloj o salir sin guardar. Dice con qué sigue (la rutina que bajó
            // o Libre).
            return WatchStartContent(top: top(routine), topIsAccent: routine != nil, line: WatchText.phoneUnreachable,
                                     lineIsTitle: false, caption: WatchText.continuesWith(routine?.name ?? WatchText.free),
                                     action: WatchText.continueOnWatch, link: WatchText.exitWithoutSaving)
        }
        if manager.phase == .starting || (manager.phase == .running && manager.mode == .online) {
            return .connectingToPhone(phoneSilent: manager.phoneSilent)
        }
        let waiting = manager.phase == .idle ? connector.sessionsWaiting() : 0
        let shownLine = line(routine)
        return WatchStartContent(
            // Lote 6: «Libre» va como el nombre de una rutina, en el título (iba un paso más chico).
            top: top(routine), topIsAccent: routine != nil, line: shownLine,
            lineIsTitle: routine != nil || shownLine == WatchText.free,
            caption: caption(routine),
            exercises: routine.flatMap { manager.phase == .idle ? exercises($0) : nil } ?? [],
            // Lo hecho sin iPhone lleva más de un día sin llegar; va en lugar de los ejercicios (no cabe todo).
            waiting: waiting > 0 ? (WatchText.sessionsWaiting(waiting), WatchText.openPhoneForHistory) : nil,
            action: action(routine),
            // Sin rutina no hay «Empezar», pero sí «Entrenar libre» (con los básicos). RUTINA-A: con rutina, «Otra rutina»
            // lleva a la lista que está a la derecha; sin puntitos de página nada decía que existía.
            link: offersFree(routine) ? WatchText.trainFree : chooseRoutine != nil ? WatchText.anotherRoutine : nil,
            linkIsDestructive: false, rail: .none)
    }

    private func offersFree(_ routine: WatchPlannedRoutine?) -> Bool {
        routine == nil && manager.chosenRoutineKey != WatchSetDisplay.freeRoutineKey && manager.phase == .idle
    }

    /// «Empezar» con una rutina.
    private func action(_ routine: WatchPlannedRoutine?) -> String? {
        // Sin rutina no hay nada que empezar; el botón vuelve cuando baja la rutina.
        guard manager.phase == .idle || manager.phase == .finished,
              WatchIdle.offersStart(hasRoutine: routine != nil || manager.chosenRoutineKey == WatchSetDisplay.freeRoutineKey)
        else { return nil }
        return WatchText.start
    }

    /// Cada ejercicio con su carga, como en el descanso: «Press banca» · «80 kg × 8».
    private func exercises(_ routine: WatchPlannedRoutine) -> [(name: String, load: String)] {
        let unit = connector.plan?.unit ?? .kilograms
        return routine.session.exercises.map { exercise in
            let working = exercise.sets.filter { $0.kind.isWorking }
            let load = working.first.map { set in
                // Con ayuda de la máquina, «ayuda 25 kg × 8».
                Self.previewLoad(set, count: working.count, unit: unit)
            } ?? ""
            return (exercise.name, load)
        }
    }

    static func previewLoad(_ set: SetSpec, count: Int, unit: WeightUnit) -> String {
        let weight = WatchScreens.assisted(set.weight, unit) ?? "\(WatchScreens.weight(set.weight, unit)) \(WatchScreens.massUnit(unit).symbol)"
        if let seconds = set.seconds {
            let time = "\(seconds) \(WatchText.seconds)"
            return set.weight == 0 ? time : WatchText.glued("\(weight) · \(time)")
        }
        guard let reps = set.reps else { return set.weight == 0 ? WatchText.noReading : weight }
        return set.weight == 0 ? WatchText.setsByReps(count, reps) : WatchText.times(weight, reps)
    }

    private func top(_ routine: WatchPlannedRoutine?) -> String {
        if manager.chosenRoutineKey == WatchSetDisplay.freeRoutineKey { return WatchText.chosen }
        guard let routine else { return "Curlift" }
        // La que elegiste en «Tus rutinas».
        if manager.chosenRoutineKey != nil { return WatchText.chosen }
        // «Siguiente» tiene un solo sentido (lo que sigue en el descanso): aquí, «Hoy» o el día.
        if Calendar.current.isDateInToday(routine.day) { return WatchText.today }
        let weekday = routine.day.formatted(.dateTime.weekday(.wide))
        // El plan es viejo (no se abrió el iPhone en días): «Del martes», no «Martes» un jueves.
        return WatchRoutineList.isStale(routine, on: .now) ? WatchText.fromDay(weekday.lowercased())
            : weekday.localizedCapitalized
    }

    private func line(_ routine: WatchPlannedRoutine?) -> String {
        if manager.chosenRoutineKey == WatchSetDisplay.freeRoutineKey { return WatchText.free }
        return routine?.name ?? WatchText.openPhone
    }

    private func caption(_ routine: WatchPlannedRoutine?) -> String {
        if connector.confirmedFinish(manager.offlineFinishID), acknowledged != connector.savedFinishID {
            return WatchText.phoneSaved
        }
        if manager.chosenRoutineKey == WatchSetDisplay.freeRoutineKey { return WatchText.freeDetail }
        guard let routine else { return WatchText.toDownload }
        // Si esa rutina de otro día ya la hiciste en el reloj, se dice.
        if manager.chosenRoutineKey == nil, WatchRoutineList.isStale(routine, on: .now),
           WatchRoutineList.isDone(routine, done: connector.doneRoutines) {
            return WatchText.glued("\(WatchText.alreadyDone) · \(WatchText.exercises(routine.session.exercises.count))")
        }
        return WatchText.exercises(routine.session.exercises.count)
    }
}

/// "Corregir": el peso y las reps de la serie que contó el reloj (`WatchLoadEditorScreen`). Se toca uno y la corona lo mueve.
struct WatchLoadEditor: View {
    let prompt: RepsPrompt
    let unit: WeightUnit
    /// El salto del peso de este ejercicio en el iPhone (kilos); nil: 2.5 kg o 5 lb.
    var stepKilograms: Double? = nil
    let save: (Double, Int) -> Void
    /// "No fue una serie".
    let discard: () -> Void

    @State private var field: WatchLoadEditorScreen.Field = .reps
    @State private var weightValue: Double = 0
    /// La corona en el peso cuenta pasos desde el peso de la serie.
    @State private var weightNotches: Double = 0
    @State private var repsValue: Double = 0
    /// El peso como se mostró al abrir: si no se toca, se guarda el de la serie tal cual (en libras no cambia nada).
    @State private var shownWeight: Double = 0
    @FocusState private var focused: Bool
    /// QUITAR-A: «No fue una serie» pregunta antes, en la misma hoja.
    @State private var removing = WatchRootView.demoPage == "quitar-serie"

    /// El paso de la corona en el peso: el del iPhone en este ejercicio; sin él, 2.5 kg o 5 lb.
    private var step: Double { CrownWeight.step(kilograms: stepKilograms, pounds: unit == .pounds) }
    /// Lo que dice abajo: con las reps elegidas, que el peso se toca; con el peso, cuánto salta la corona.
    private var hint: String {
        field == .weight
            ? WatchText.crownStep("\(CenitFormat.weight(step, unit: WatchScreens.massUnit(unit))) \(WatchScreens.massUnit(unit).symbol)")
            : WatchText.tapWeightToChange
    }

    var body: some View {
        if removing {
            WatchFinishConfirmation.removingSet(prompt.setNumber, load: WatchScreens.load(prompt.weight, prompt.reps, unit),
                                                remove: discard, keep: { removing = false })
        } else {
            editor
        }
    }

    private var editor: some View {
        let mass = WatchScreens.massUnit(unit)
        return WatchLoadEditorScreen(
            title: WatchText.correctSet(prompt.setNumber), weight: CenitFormat.weight(mass == .pounds ? weightValue * CenitFormat.kilogramsPerPound : weightValue, unit: mass),
            reps: "\(Int(repsValue))", field: field, hint: hint, onSelect: { field = $0 },
            onSave: {
                let kilograms = weightValue == shownWeight ? prompt.weight
                    : unit == .pounds ? weightValue * CenitFormat.kilogramsPerPound : weightValue
                save(kilograms, Int(repsValue))
            }, onDiscard: { removing = true })
            .focusable()
            .focusEffectDisabled()
            .focused($focused)
            .digitalCrownRotation(field == .weight ? $weightNotches : $repsValue,
                                  from: field == .weight ? -(shownWeight / step).rounded(.down) : Double(RepsPrompt.repRange.lowerBound),
                                  through: field == .weight ? 1000 : Double(RepsPrompt.repRange.upperBound),
                                  by: 1, sensitivity: .medium, isContinuous: false, isHapticFeedbackEnabled: true)
            .scrollIndicators(.hidden)
            .digitalCrownAccessory(.hidden)
            .defaultFocus($focused, true)
            .task(id: field) {
                do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
                focused = true
            }
            .onChange(of: weightNotches) { _, notches in
                weightValue = CrownWeight.value(start: shownWeight, notches: notches, step: step)
            }
            .onAppear {
                // La corona trabaja en la unidad que se muestra.
                weightValue = unit == .pounds ? (prompt.weight / CenitFormat.kilogramsPerPound).rounded() : prompt.weight
                shownWeight = weightValue
                repsValue = Double(prompt.reps)
                focused = true
                #if DEBUG
                // `corregir-peso`: con el peso elegido.
                if WatchDemo.name == "corregir-peso" { field = .weight }
                #endif
            }
            // Con VoiceOver, deslizar arriba o abajo cambia lo elegido (peso o reps), como la corona.
            .accessibilityAdjustableAction { direction in
                let delta = direction == .increment ? 1.0 : direction == .decrement ? -1.0 : 0
                if field == .weight {
                    weightNotches += delta
                } else {
                    repsValue = min(max(Double(RepsPrompt.repRange.lowerBound), repsValue + delta), Double(RepsPrompt.repRange.upperBound))
                }
            }
    }
}

/// Controles (`WatchControlsScreen`): cuatro teclas con ícono y palabra; «Terminar» aparte, en rojo, que pregunta antes.
/// Tras «Deshacer», «Otra serie» o «Saltar ejercicio», vuelve sola a la serie (`back`).
struct WatchControlsPage: View {
    let manager: WorkoutManager
    let back: () -> Void
    /// «Otro ejercicio» lleva a la elección («Sigue» · «o hacer ahora»).
    var choose: () -> Void = {}
    /// CORREGIR-A: la última serie, abierta para corregirla.
    @State private var correcting: RepsPrompt?
    @State private var confirmingFinish = WatchRootView.launchArgument == "terminar"
        || ["terminar", "pausa-terminar", "terminar-sin-iphone", "descartar"].contains(WatchRootView.demoPage)

    var body: some View {
        let display = manager.currentState?.display
        let canChange = display?.phase != .finished && manager.currentSlot != nil
        WatchControlsScreen(
            title: manager.currentState?.routineName ?? WatchText.routine,
            tiles: [
                correctOrUndo,
                WatchControlTile(symbol: "plus", title: WatchText.anotherSet, enabled: canChange) {
                    manager.addSet()
                    back()
                },
                WatchControlTile(symbol: "forward.end", title: WatchText.skipExercise, enabled: canChange) {
                    manager.skipExercise()
                    back()
                },
                // «Otro ejercicio» es la cuarta tecla; con uno solo por hacer, no hace nada.
                WatchControlTile(symbol: "list.bullet", title: WatchText.anotherExercise,
                                 enabled: canChange && (display?.exercises?.filter { !$0.isComplete }.count ?? 0) > 1) {
                    choose()
                },
            ],
            // «Pausar» abajo, junto a «Terminar».
            pause: WatchControlTile(symbol: manager.isPaused ? "play" : "pause",
                                    title: manager.isPaused ? WatchText.resume : WatchText.pause,
                                    enabled: manager.canTogglePause) { manager.togglePause() },
            finish: WatchText.finish, onFinish: { confirmingFinish = true })
        // Las preguntas no se quedan abiertas si la sesión cambió de fase (el iPhone terminó, se guardó).
        .onChange(of: manager.phase) { _, _ in confirmingFinish = false; correcting = nil }
        #if DEBUG
        .task {
            guard WatchDemo.name == "corregir-serie" || WatchDemo.name == "quitar-serie" else { return }
            try? await Task.sleep(for: .milliseconds(600))
            correcting = manager.lastSet
        }
        #endif
        .sheet(item: $correcting) { last in
            WatchLoadEditor(prompt: last, unit: display?.unit ?? .kilograms,
                            stepKilograms: last.ref?.slot == display?.ref?.slot ? display?.weightStep : nil) { weight, reps in
                correcting = nil
                manager.correct(last, last.review(weight: weight, reps: reps))
                back()
            } discard: {
                correcting = nil
                manager.correct(last, last.notASet)
                back()
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: $confirmingFinish) {
            WatchFinishQuestion(manager: manager, discarding: WatchRootView.demoPage == "descartar") {
                confirmingFinish = false
            }
        }
    }
}

extension WatchControlsPage {
    /// CORREGIR-A: la primera tecla corrige el peso y las reps de la última serie (quitarla va adentro, «No fue una serie»).
    /// Recién saltado un ejercicio, o si esa serie no se corrige con peso y reps, sigue siendo «Deshacer».
    private var correctOrUndo: WatchControlTile {
        if let last = manager.lastSet {
            return WatchControlTile(symbol: "pencil", title: WatchText.correctLastSet) { correcting = last }
        }
        return WatchControlTile(symbol: CenitSymbol.undo, title: WatchText.undo, enabled: manager.canUndo) {
            manager.undoLast()
            back()
        }
    }
}

/// «¿Terminar?» y, sin iPhone, su enlace rojo «Descartar» debajo de «Seguir entrenando», que lleva a «¿Descartar?» en la
/// misma hoja (en Controles no cabía y quedaba cortado). Controles es igual con y sin iPhone. Se descarta si empezaste por
/// error; las dos preguntas dicen los minutos y las series.
struct WatchFinishQuestion: View {
    let manager: WorkoutManager
    let close: () -> Void
    @State private var discarding: Bool

    static func discardDetail(_ done: Int?) -> String {
        guard let done else { return WatchText.discardAll }
        return WatchText.glued("\(done) \(WatchText.setsTitle.lowercased()) · \(WatchText.discardAll)")
    }

    init(manager: WorkoutManager, discarding: Bool = false, close: @escaping () -> Void) {
        self.manager = manager
        self.close = close
        _discarding = State(initialValue: discarding)
    }

    var body: some View {
        let progress = manager.currentState?.display?.setsProgress
        let since = manager.workoutStart ?? manager.workoutID?.startedAt
        if discarding {
            WatchFinishConfirmation(title: WatchText.discardQuestion,
                                    detail: Self.discardDetail(progress?.done), action: WatchText.discard, progress: progress,
                                    since: since) {
                manager.guarded {
                    close()
                    Task { await manager.discardOffline() }
                }
            } keepTraining: {
                close()
            }
            .onAppear { manager.primaryChanged() }
        } else {
            WatchFinishConfirmation(progress: progress, since: since, finish: {
                // Cerrar primero dejaba ver la serie un instante antes de «Terminando…». Ahora se pasa a terminar y luego se
                // cierra.
                manager.guarded {
                    Task {
                        await manager.finishWorkout()
                        close()
                    }
                }
            }, keepTraining: close, discard: manager.canDiscard ? { discarding = true } : nil)
            // «Terminar» de la pregunta cae cerca del «Terminar» que la abrió: el segundo toque no termina.
            .onAppear { manager.primaryChanged() }
        }
    }
}

/// La rutina (`WatchRoutineScreen`): cada ejercicio con un punto por serie. Tocar uno sigue desde ahí.
struct WatchRoutinePage: View {
    let manager: WorkoutManager
    let back: () -> Void

    var body: some View {
        let exercises = manager.currentState?.display?.exercises ?? []
        // «Sigue» y «o hacer ahora». Elegir el que sigue solo vuelve; otro, empieza ahí (lo dejado a medias vuelve primero
        // al acabarlo: `WorkoutSession.current`).
        WatchRoutineScreen(rows: exercises.map {
            WatchRoutineRow(id: $0.slot, name: $0.name, done: $0.done, total: $0.total, isCurrent: $0.isCurrent)
        }, choosing: true) { row in
            if !row.isCurrent { manager.startExercise(row.id) }
            back()
        }
    }
}

/// «Tus rutinas», fuera del entrenamiento, en una lista vertical que recorre la corona: la de hoy primero con «Hoy», las
/// demás con el tinte de su tipo, y al final «Libre» (sin rutina: se elige cada ejercicio). Tocar una la elige y vuelve a la
/// pantalla de «Empezar», que es su vista previa. Sin rutinas, lo dice y ofrece «Entrenar libre».
struct WatchRoutinesPage: View {
    let manager: WorkoutManager
    let connector: WatchConnector
    let back: () -> Void

    var body: some View {
        let routines = connector.routineRows()
        let rows = routines.map { row in
            let detail = connector.routine(chosen: row.key).map { routine in
                let exercises = routine.session.exercises
                let count = WatchText.exercises(exercises.count)
                guard let first = exercises.first, routines.contains(where: {
                    $0.key != row.key && $0.name.localizedCaseInsensitiveCompare(row.name) == .orderedSame
                }) else { return count }
                return WatchText.glued("\(count) · \(first.name)")
            }
            return WatchPickRow(id: row.key, title: row.name,
                         detail: detail,
                         tag: row.isToday ? WatchText.today : nil, type: TrainingType(rawValue: row.trainingType) ?? .empuje)
        }
        let free = WatchPickRow(id: WatchSetDisplay.freeRoutineKey, title: WatchText.free, detail: WatchText.freeDetail)
        WatchPickList(title: WatchText.yourRoutines, rows: routines.isEmpty ? [] : rows + [free],
                      empty: (WatchText.noRoutines, WatchText.noRoutinesDetail, WatchText.trainFree),
                      onSelect: { row in
                          manager.choose(row.id)
                          back()
                      }, onEmptyAction: {
                          manager.choose(WatchSetDisplay.freeRoutineKey)
                          back()
                      }, footer: debugFooter)
    }

    /// En Debug, la vista de depuración sale de Controles y va al fondo de «Tus rutinas», fuera de la sesión.
    private var debugFooter: (title: String, action: () -> Void)? {
        #if DEBUG
        (WatchDebugToggle.title, { UserDefaults.standard.set(true, forKey: WatchDebugToggle.key) })
        #else
        nil
        #endif
    }
}

/// El final: récords por nombre y el esfuerzo con la corona. Se guarda solo; «Listo» cierra antes y «No guardar» pregunta.
struct WatchFinishView: View {
    let manager: WorkoutManager
    let done: WorkoutManager.FinishedSummary
    /// FINAL-A: vacío hasta girar la corona; «Listo» sin girarla guarda sin esfuerzo.
    @State private var crown = Double(WatchFinishScreen.noEffort)
    @FocusState private var focused: Bool
    /// «No guardar…» pregunta antes, con la misma pregunta que sin iPhone.
    @State private var confirmingDiscard = WatchRootView.demoPage == "final-no-guardar"

    private static let levels = EffortLevel.allCases
    private var level: EffortLevel? {
        let index = Int(crown.rounded())
        return Self.levels.indices.contains(index) ? Self.levels[index] : nil
    }

    var body: some View {
        let unit = manager.currentState?.display?.unit ?? WatchConnector.shared.plan?.unit ?? .kilograms
        let records = WatchScreens.records(done.summary, unit)
        // Sin iPhone ya se guardó en Salud (el botón solo liga el esfuerzo); sin permiso, el iPhone lo guarda en Cénit.
        // Con iPhone se puede descartar.
        let alone = manager.finishedOffline || manager.currentState == nil
        // Sin iPhone, «Terminaste» antes de cerrar Salud: se guarda aquí y se puede seguir con «Otra serie».
        let pending = manager.offlineDone
        // Sin permiso no se ofrece guardar en Salud (las series sí quedan en Cénit); si Salud dejó de medir, el iPhone
        // lo guarda en Cénit. Se guarda solo en Salud y en Cénit; el principal solo dice «Listo» (cierra antes y liga el
        // esfuerzo de la corona). Sin permiso, «Cerrar» (las series quedan en Cénit).
        let primary = manager.healthDenied && alone ? WatchText.close : WatchText.ready
        let content = WatchFinishContent(
            title: WatchText.finished,
            stats: WatchText.glued("\(done.minutes) \(WatchText.minutes) · \(done.summary.sets) \(WatchText.setsTitle.lowercased())"),
            records: records,
            effortNames: [WatchText.effortEasy, WatchText.effortGood, WatchText.effortHard, WatchText.effortVeryHard,
                          WatchText.effortMax],
            effort: Int(crown.rounded()), primary: primary,
            rail: .whole(records.isEmpty ? .accent : .record),
            minutes: "\(done.minutes)", minutesUnit: WatchText.minutes, sets: "\(done.summary.sets)",
            setsUnit: WatchText.setsTitle.lowercased(),
            link: pending ? WatchText.anotherSet : alone ? nil : WatchText.discard, linkIsDestructive: !pending)
        WatchFinishScreen(content, crown: $crown) {
            manager.guarded { manager.saveFinished(effort: level) }
        } onLink: {
            if pending { manager.keepTrainingAfterDone() } else { confirmingDiscard = true }
        }
            .sheet(isPresented: $confirmingDiscard) {
                // Dice qué se pierde, como «¿Terminar?»: los minutos y las series.
                WatchFinishConfirmation(title: WatchText.discardQuestion,
                                        detail: "\(done.summary.sets) \(WatchText.setsTitle.lowercased())",
                                        action: WatchText.discard, progress: nil,
                                        since: Date.now.addingTimeInterval(-Double(done.minutes) * 60),
                                        keep: WatchText.backToSummary) {
                    confirmingDiscard = false
                    manager.discardFinished()
                } keepTraining: {
                    confirmingDiscard = false
                }
            }
            .focused($focused)
            .onAppear { focused = true }
            .onChange(of: Int(crown.rounded())) { _, _ in
                Haptics.play(.click)
                // Si nadie toca «Listo», se guarda solo con este esfuerzo.
                manager.finishEffort = level
            }
    }
}
