#if DEBUG
import SwiftUI
import CenitMotion
import CenitDesign

// PROVISIONAL: sin diseño. Vista de depuración del motor de movimiento: solo existe en Debug (en Release no se compila).
// Texto y controles nativos de watchOS, sin estilo propio. La app del reloj se diseña en la fase siguiente.
struct MotionDebugView: View {
    let manager: WorkoutManager
    @State private var recording = MotionRecorder.isEnabled
    @State private var corrections: [UUID: Int] = [:]

    var body: some View {
        List {
            WatchDebugToggle()
            Section("Entrenamiento") {
                Text(verbatim: "Fase: \(manager.phase.rawValue) · series: \(manager.detected.count)")
                if let last = manager.detected.first {
                    Text(verbatim: "Última: \(last.report.estimatedReps.map(String.init) ?? "—") reps")
                }
                Text(verbatim: "Espejo iPhone: \(manager.isMirrored ? "sí" : "no")")
                Text(verbatim: "Sensor: \(manager.sensorName)")
                if let bpm = manager.heartRate { Text(verbatim: "Pulso: \(Int(bpm))") }
                if let state = manager.phoneState {
                    Text(verbatim: "\(state.exerciseName ?? "—") · serie \((state.current?.index ?? -1) + 1)")
                    Text(verbatim: "Muñeca: \(state.mobility?.rawValue ?? "—")\(state.isResting ? " · descanso" : "")")
                }
                if let error = manager.lastError { Text(verbatim: error).foregroundStyle(CenitColor.destructive) }
                if manager.phase == .idle || manager.phase == .finished {
                    Button("Empezar (sensores)") { Task { await start(nil) } }
                    Button("Empezar (simulado ×1)") { Task { await start(SimulatedMotionFeed.synthetic(seed: 1, speed: 1)) } }
                    Button("Empezar (simulado ×10)") { Task { await start(SimulatedMotionFeed.synthetic(seed: 1, speed: 10)) } }
                } else {
                    Button("Terminar y guardar") { Task { await manager.end(save: true) } }
                    Button("Descartar", role: .destructive) { Task { await manager.end(save: false) } }
                }
                Toggle("Grabar movimiento", isOn: $recording)
                    .onChange(of: recording) { MotionRecorder.isEnabled = recording }
                if manager.isRecording { Text(verbatim: "Grabando: \(manager.recordedSamples) muestras") }
            }
            if let snapshot = manager.snapshot {
                Section("Motor") {
                    Text(verbatim: String(format: "Energía %.2f · lenta %.0f %%", snapshot.score, snapshot.slowFraction * 100))
                    Text(verbatim: snapshot.isInSet ? "En serie" : "Quieto")
                    if let rejection = manager.lastRejection { Text(verbatim: "Rechazo: \(rejection)") }
                }
            }
            Section("Series del reloj") {
                ForEach(manager.detected) { item in
                    VStack(alignment: .leading) {
                        let reps = item.report.estimatedReps.map(String.init) ?? "—"
                        Text(verbatim: "\(reps) reps · \(Int(item.report.end.timeIntervalSince(item.report.start))) s")
                        Text(verbatim: String(format: "confianza %.2f · reps %.2f", item.report.confidence, item.report.repConfidence ?? 0))
                            .cenitFont(.meta)
                        if let review = item.review {
                            Text(verbatim: "\(review)").cenitFont(.meta)
                        } else {
                            Button("Confirmar") { manager.review(item.id, review: .confirmed) }
                            Stepper(value: binding(for: item), in: 0...50) {
                                Text(verbatim: "Corregir: \(corrections[item.id] ?? item.report.estimatedReps ?? 0)")
                            }
                            Button("Guardar corrección") {
                                manager.review(item.id, review: .corrected(reps: corrections[item.id] ?? item.report.estimatedReps ?? 0))
                            }
                        }
                    }
                }
            }
        }
        .task {
            // `-cenitRelojSimulado 10`: empieza solo con movimiento simulado a esa velocidad, sin pedir Salud (el simulador
            // no deja aceptar el permiso sin tocar la pantalla). Sin Salud no hay entrenamiento ni espejo: solo el motor.
            let arguments = ProcessInfo.processInfo.arguments
            if let i = arguments.firstIndex(of: "-cenitRelojSimulado"), manager.phase == .idle {
                let speed = arguments.indices.contains(i + 1) ? Double(arguments[i + 1]) ?? 1 : 1
                await start(SimulatedMotionFeed.synthetic(seed: 1, speed: speed))
                return
            }
            await manager.requestAuthorization()
        }
    }

    private func start(_ feed: (any MotionFeed)?) async {
        await manager.start(fromPhone: false, simulated: feed)
    }

    private func binding(for item: WorkoutManager.Detected) -> Binding<Int> {
        Binding(get: { corrections[item.id] ?? item.report.estimatedReps ?? 0 }, set: { corrections[item.id] = $0 })
    }
}
#endif
