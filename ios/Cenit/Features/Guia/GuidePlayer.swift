import Observation
import SwiftUI
import CenitDesign

// Las piezas de la app se mueven solas para enseñar cada paso, y tú también las puedes tocar. Nada de lo que pasa aquí se guarda:
// cada pieza es un dibujo con sus propios datos de ejemplo.

/// Lo que se toca de una pieza: «kg:1» es el + del peso.
struct GuideKey: Hashable, Sendable {
    let raw: String
    let name: String
    let arg: String

    init(_ raw: String) {
        self.raw = raw
        let parts = raw.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        name = parts[0]
        arg = parts.count > 1 ? parts[1] : ""
    }

    var number: Int { Int(arg) ?? 0 }
    var value: Double { Double(arg) ?? 0 }
}

/// Lo que una pieza le pide al reproductor al tocarla.
struct GuideRun {
    /// El tiempo corre (un descanso, un cronómetro) o se detiene.
    var clock: Bool?
    /// Otro toque que llega solo un momento después.
    var later: [(milliseconds: Int, key: String)] = []
    /// Se está saltando a un paso: sin esperas.
    var isFast = false
}

/// Una parte de la app dibujada con sus piezas de verdad: su estado, lo que se toca y cómo se ve.
@MainActor
protocol GuidePiece {
    associatedtype MainBody: View
    associatedtype SheetBody: View
    /// Falso si esa tecla no existe en la pieza.
    @discardableResult mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool
    /// Cómo queda después de arrastrar esa cantidad, contada desde donde se puso el dedo.
    func dragged(_ key: GuideKey, by distance: CGSize, width: CGFloat) -> Self?
    mutating func drop(_ key: GuideKey)
    mutating func tick(_ seconds: Double, _ run: inout GuideRun)
    var showsSheet: Bool { get }
    /// Cuál hoja se ve y en qué momento: al cambiar, sale una antes de que entre la otra.
    var sheetScene: String { get }
    @ViewBuilder func main(_ stage: GuideStage) -> MainBody
    @ViewBuilder func sheet(_ stage: GuideStage) -> SheetBody
}

extension GuidePiece {
    func dragged(_ key: GuideKey, by distance: CGSize, width: CGFloat) -> Self? { nil }
    mutating func drop(_ key: GuideKey) {}
    mutating func tick(_ seconds: Double, _ run: inout GuideRun) {}
    var showsSheet: Bool { false }
    var sheetScene: String { "" }
    func sheet(_ stage: GuideStage) -> some View { EmptyView() }
}

/// Un momento de la demostración: espera, toca y dice qué paso va.
struct GuideBeat: Equatable, Sendable {
    enum Touch: Equatable, Sendable {
        case none
        case tap(String)
        case hold(String)
        case drag(String, CGFloat, CGFloat)
    }

    let wait: Int
    let touch: Touch
    /// El paso que se enciende al llegar aquí.
    let step: Int?

    init(_ wait: Int, _ touch: Touch = .none, step: Int? = nil) {
        self.wait = wait
        self.touch = touch
        self.step = step
    }

    init(_ wait: Int, _ key: String, step: Int? = nil) { self.init(wait, .tap(key), step: step) }
}

/// Qué enseña un tema: la pieza como empieza, su color y sus toques.
struct GuideScript {
    var tone: GuideTone
    var piece: any GuidePiece
    var beats: [GuideBeat]
}

enum GuideTone: Equatable, Sendable {
    case type(TrainingType)
    /// El dorado de los récords.
    case record

    var type: TrainingType { if case .type(let type) = self { type } else { .rapido } }
    var color: Color { if case .type(let type) = self { type.color } else { CenitColor.Topic.record } }
}

/// Lo que cada parte de una pieza necesita para tocarse.
@MainActor
struct GuideStage {
    let player: GuidePlayer?
    var tone: GuideTone
    /// Quieta y sin tocarse: un dibujo de la portada o un ensayo para medir.
    var isStill = false

    func tap(_ key: String) {
        guard !isStill else { return }
        player?.touched(key)
    }
}

/// Mueve la pieza paso a paso, con un dedo que se ve. Se detiene en cuanto la tocas.
@MainActor
@Observable
final class GuidePlayer {
    enum Mode { case guide, free, still }

    /// Los tiempos del dedo, en milisegundos.
    enum Pace {
        static let arrive = 480, press = 130, hold = 620, lift = 240
        static let dragFrames = 26, dragFrame = 20
        static let betweenRounds = 2600
        static let rounds = 3
        /// El reloj avanza así de seguido; solo, pasa más rápido para no hacerte esperar un descanso completo.
        static let tick = 0.25, speed = 12.0
    }

    struct Finger: Equatable {
        var key: String
        var isDown = false
        var offset = CGSize.zero
        var isShown = false
    }

    private(set) var script: GuideScript
    private(set) var piece: any GuidePiece
    private(set) var step = 0
    private(set) var finger = Finger(key: "")
    private(set) var isAuto = false
    /// La persona ya metió mano: nadie la mueve por ella.
    private(set) var isTouched = false
    /// Cambia al terminar cada vuelta.
    private(set) var rounds = 0
    var reduceMotion = false
    /// El ancho donde se dibuja la pieza.
    var width: CGFloat = 0
    let mode: Mode
    let maxRounds: Int

    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var playing: Task<Void, Never>?
    @ObservationIgnored private var clock: Task<Void, Never>?
    @ObservationIgnored private var pending: [Task<Void, Never>] = []
    @ObservationIgnored private var dragStart: (any GuidePiece)?

    init(_ script: GuideScript, mode: Mode = .guide, rounds: Int = Pace.rounds) {
        self.script = script
        self.mode = mode
        maxRounds = rounds
        piece = script.piece
    }

    /// Empieza a enseñar. Con Reducir movimiento no se mueve sola: se ve cómo queda al final.
    func start() {
        guard mode == .guide, playing == nil else { return }
        if reduceMotion {
            jump(to: script.beats.compactMap(\.step).max() ?? 0, plays: false)
            step = 0
            return
        }
        // Al volver (de «Pruébalo», de otra app) se enseña desde el principio, no desde donde quedó a medias.
        if hasStarted { reset() }
        hasStarted = true
        playing = Task { [weak self] in
            for round in 0..<(self?.maxRounds ?? 0) {
                guard let self, !Task.isCancelled else { return }
                if round > 0 {
                    try? await Task.sleep(for: .milliseconds(Pace.betweenRounds))
                    guard !Task.isCancelled else { return }
                    reset()
                }
                isAuto = true
                await play(from: 0)
                guard !Task.isCancelled else { return }
                rounds += 1
            }
            self?.isAuto = false
        }
    }

    func stop() {
        playing?.cancel()
        playing = nil
        isAuto = false
        finger.isShown = false
        setClock(false)
        pending.forEach { $0.cancel() }
        pending = []
    }

    /// De nuevo como al principio.
    func restart() {
        stop()
        reset()
        start()
    }

    private func reset() {
        setClock(false)
        pending.forEach { $0.cancel() }
        pending = []
        animate { piece = script.piece }
        step = 0
    }

    /// Toca un paso: llega ahí de un salto y sigue enseñando desde ese punto.
    func jump(to wanted: Int, plays: Bool = true) {
        stop()
        let index = script.beats.firstIndex { $0.step == wanted } ?? 0
        var next = script.piece
        for beat in script.beats[..<(plays ? index : script.beats.count)] { next = Self.applied(beat.touch, to: next, width: width) }
        animate { piece = next }
        step = wanted
        guard plays, !reduceMotion else {
            if plays { animate { piece = Self.finished(script, step: wanted, width: width) } }
            return
        }
        playing = Task { [weak self] in
            self?.isAuto = true
            await self?.play(from: index)
            guard !Task.isCancelled else { return }
            self?.isAuto = false
            self?.rounds += 1
        }
    }

    // MARK: La persona

    func touched(_ key: String) {
        isTouched = true
        if isAuto { stop() }
        apply(GuideKey(key))
    }

    func dragged(_ key: String, by distance: CGSize) {
        isTouched = true
        if isAuto { stop() }
        let start = dragStart ?? piece
        dragStart = start
        if let next = start.dragged(GuideKey(key), by: distance, width: width) { piece = next }
    }

    func dropped(_ key: String) {
        dragStart = nil
        animate { piece.drop(GuideKey(key)) }
    }

    // MARK: Sola

    private func play(from index: Int) async {
        for beat in script.beats[index...] {
            if let step = beat.step, step != self.step { animate { self.step = step } }
            guard await wait(beat.wait) else { return }
            switch beat.touch {
            case .none: break
            case .tap(let key): guard await press(key, for: Pace.press) else { return }
            case .hold(let key): guard await press(key, for: Pace.hold) else { return }
            case .drag(let key, let x, let y): guard await drag(key, x: x, y: y) else { return }
            }
        }
        // Lo último se queda a la vista.
        _ = await wait(Pace.arrive)
    }

    private func press(_ key: String, for milliseconds: Int) async -> Bool {
        guard await point(at: key) else { return false }
        animate(CenitMotion.press) { finger.isDown = true }
        guard await wait(milliseconds) else { return false }
        apply(GuideKey(key))
        return await lift()
    }

    private func drag(_ key: String, x: CGFloat, y: CGFloat) async -> Bool {
        guard await point(at: key) else { return false }
        animate(CenitMotion.press) { finger.isDown = true }
        guard await wait(Pace.press) else { return false }
        let start = piece
        for frame in 1...Pace.dragFrames {
            let share = Double(frame) / Double(Pace.dragFrames)
            let eased = share * share * (3 - 2 * share)
            let distance = CGSize(width: x * eased, height: y * eased)
            finger.offset = distance
            if let next = start.dragged(GuideKey(key), by: distance, width: width) { piece = next }
            guard await wait(Pace.dragFrame) else { return false }
        }
        animate { piece.drop(GuideKey(key)) }
        return await lift()
    }

    private func point(at key: String) async -> Bool {
        animate(CenitMotion.travel) { finger = Finger(key: key, isShown: true) }
        return await wait(Pace.arrive)
    }

    private func lift() async -> Bool {
        animate(CenitMotion.press) { finger.isDown = false }
        guard await wait(Pace.lift) else { return false }
        animate { finger.isShown = false }
        return true
    }

    private func wait(_ milliseconds: Int) async -> Bool {
        (try? await Task.sleep(for: .milliseconds(milliseconds))) != nil
    }

    private func apply(_ key: GuideKey) {
        var run = GuideRun()
        var next = piece
        next.tap(key, &run)
        animate { piece = next }
        settle(run)
    }

    private func settle(_ run: GuideRun) {
        if let clock = run.clock { setClock(clock) }
        for later in run.later {
            pending.append(Task { [weak self] in
                guard await self?.wait(later.milliseconds) == true else { return }
                self?.apply(GuideKey(later.key))
            })
        }
    }

    private func setClock(_ runs: Bool) {
        clock?.cancel()
        clock = nil
        guard runs else { return }
        clock = Task { [weak self] in
            while await self?.wait(Int(Pace.tick * 1000)) == true { self?.beat() }
        }
    }

    private func beat() {
        var run = GuideRun()
        var next = piece
        next.tick(Pace.tick * (isAuto ? Pace.speed : 1), &run)
        animate { piece = next }
        settle(run)
    }

    private func animate(_ animation: Animation = CenitMotion.settle, _ change: () -> Void) {
        withAnimation(CenitMotion.animation(animation, reduceMotion: reduceMotion), change)
    }

    // MARK: Sin esperas

    /// Un toque aplicado al momento, con lo que habría llegado después.
    static func applied(_ touch: GuideBeat.Touch, to piece: any GuidePiece, width: CGFloat) -> any GuidePiece {
        var next = piece
        switch touch {
        case .none: break
        case .tap(let key), .hold(let key):
            var run = GuideRun(isFast: true)
            next.tap(GuideKey(key), &run)
            for later in run.later {
                var rest = GuideRun(isFast: true)
                next.tap(GuideKey(later.key), &rest)
            }
        case .drag(let key, let x, let y):
            next = Self.drag(next, key: GuideKey(key), x: x, y: y, width: width)
        }
        return next
    }

    private static func drag<Piece: GuidePiece>(_ piece: Piece, key: GuideKey, x: CGFloat, y: CGFloat, width: CGFloat) -> any GuidePiece {
        var next = piece.dragged(key, by: CGSize(width: x, height: y), width: width) ?? piece
        next.drop(key)
        return next
    }

    /// Cómo queda la pieza al acabar un paso.
    static func finished(_ script: GuideScript, step: Int, width: CGFloat) -> any GuidePiece {
        let start = script.beats.firstIndex { $0.step == step } ?? 0
        let end = script.beats[start...].dropFirst().firstIndex { $0.step != nil } ?? script.beats.count
        return script.beats[..<end].reduce(script.piece) { applied($1.touch, to: $0, width: width) }
    }

    /// Todo lo que se va a ver, para reservar su alto desde el principio.
    static func rehearsal(_ script: GuideScript, width: CGFloat) -> [any GuidePiece] {
        var states: [any GuidePiece] = [script.piece]
        for beat in script.beats where beat.touch != .none { states.append(applied(beat.touch, to: states[states.count - 1], width: width)) }
        return states
    }
}
