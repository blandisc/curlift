import Testing
import Foundation
import SwiftUI
import SwiftData
import UIKit
import os
import CenitCore
@testable import Cenit

/// Toda pantalla que puede llevar de regreso a la que la abrió abre en menos de un segundo y después se queda quieta. El
/// «Semanas y pesos» se congelaba: la ficha abría las semanas, las semanas podían abrir otra ficha, y SwiftUI rehacía las
/// dos sin parar. Aquí se toca de verdad, en una ventana.
@MainActor
@Suite("Las pantallas que entran de lado abren pronto", .serialized)
struct PushedScreensTests {
    /// Lo que se espera, en segundos.
    static let limit = 1.0

    @Test("Las semanas de cada programa, desde su ficha", arguments: ProgramNeed.allCases.flatMap(\.programs).map(\.id))
    func weeks(of id: String) async throws {
        let program = try #require(ProgramCatalog.program(id))
        try await walk(["programa.semanas"], follows: nil) { ProgramFichaView(program: program, onActive: {}, onStarted: {}) }
    }

    enum Path: String, CaseIterable, CustomTestStringConvertible {
        case library, change, yours, exercise, routine
        var testDescription: String {
            switch self {
            case .library: "Biblioteca, la ficha y sus semanas"
            case .change: "«Cambiar», la ficha y sus semanas"
            case .yours: "«Tu programa» y su ficha"
            case .exercise: "La ficha de un ejercicio, otra parecida y otra más"
            case .routine: "La hoja de una rutina, un ejercicio y otro parecido"
            }
        }
    }

    @Test("Cada recorrido que regresa a la misma pantalla", arguments: Path.allCases)
    func path(_ path: Path) async throws {
        switch path {
        case .library: try await walk(["biblioteca.programa.", "programa.semanas"], follows: "fuerza-3", stacks: false) { LibraryView() }
        case .change: try await walk(["recorrido.practicar", "programa.semanas"], follows: nil) { ProgramDeckView(onActive: {}, onStarted: {}, onImport: {}) }
        case .yours: try await walk(["programa.ciencia"], follows: "fuerza-3") { ProgramView() }
        case .exercise: try await walk(["ficha.alternativa.", "ficha.alternativa."], follows: nil) { FichaView(key: "bench-press", origin: .library(.chest)) }
        case .routine: try await walk(["rutina.ejercicio.", "ficha.alternativa."], follows: nil) { RoutineDetailView(routineKey: Seed.pushKey) }
        }
    }

    // MARK: Tocar y medir

    /// Abre la pantalla en una ventana, toca cada botón y mide cada entrada. Una Mac ocupada puede tardar una vez; tres seguidas, no.
    private func walk<V: View>(_ taps: [String], follows id: String?, stacks: Bool = true, @ViewBuilder _ screen: () -> V) async throws {
        let context = try makeContext()
        LibraryCatalog.ensure(in: context)
        for enrolled in try context.fetch(FetchDescriptor<EnrolledProgram>()) { enrolled.endedAt = canvasToday }
        if let id { ProgramStore.start(try #require(ProgramCatalog.program(id)), context: context, now: canvasToday) }
        let app = AppModel(clock: FixedClock(now: canvasToday)), view = screen()
        // Los ejercicios parecidos viven en «Técnica».
        UserDefaults.standard.set(FichaTab.technique.rawValue, forKey: "cenitFichaTab")
        try TestAccessibility.enable()
        defer { UserDefaults.standard.removeObject(forKey: "cenitFichaTab") }
        var said = ""
        for _ in 0..<3 {
            let slow = try await open(taps, in: Group { if stacks { NavigationStack { view } } else { view } }.environment(app).modelContainer(context.container))
            if slow.isEmpty { return }
            said = slow
        }
        Issue.record("\(said)")
    }

    private func open(_ taps: [String], in view: some View) async throws -> String {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let host = UIHostingController(rootView: view), window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true; window.rootViewController = nil }
        // Ceder el hilo principal deja que UIKit termine de presentar la ventana y publique
        // el contenido del ScrollView. Un RunLoop anidado puede mostrar solo los botones fijos.
        try await Task.sleep(for: .milliseconds(800))
        for id in taps {
            // Congelada, la pantalla nunca regresa: se avisa desde otro hilo en vez de esperar para siempre.
            let isBack = OSAllocatedUnfairLock(initialState: false)
            Thread.detachNewThread {
                Thread.sleep(forTimeInterval: 40)
                if !isBack.withLock({ $0 }) { fatalError("\(id) congeló la app: 40 s sin responder") }
            }
            defer { isBack.withLock { $0 = true } }
            var button: NSObject?
            for turn in 0..<20 where button == nil {
                button = find(id, in: window)
                if button == nil {
                    if turn > 3 { scroll(window) }
                    try await Task.sleep(for: .milliseconds(200))
                }
            }
            // Las primeras veces el simulador todavía no dice lo de adentro de la lista: se abre de nuevo. Si falta de verdad, falla las tres.
            guard let tapped = button else { return "No está \(id) en \(TestAccessibility.reachable(window).map(name)). \(Self.needsVoice)" }
            let before = depth(host), start = CACurrentMediaTime()
            #expect(tapped.accessibilityActivate(), "\(id) no se puede tocar")
            while depth(host) == before, CACurrentMediaTime() - start < 10 { run(0.01) }
            #expect(depth(host) == before + 1, "\(id) no abrió su pantalla")
            let opened = CACurrentMediaTime() - start
            if opened > Self.limit { return "\(id) tardó \(opened) s en abrir" }
            let settling = CACurrentMediaTime()
            run(0.6)
            let pause = CACurrentMediaTime() - settling - 0.6
            if pause > Self.limit { return "\(id) dejó la app \(pause) s sin responder" }
            // Ya abierta no debe seguir trabajando: el hilo de la pantalla descansa.
            let work = busy(), from = CACurrentMediaTime()
            run(0.4)
            let share = (busy() - work) / (CACurrentMediaTime() - from)
            if share > 0.8 { return "\(id) sigue rehaciéndose ya abierta (\(Int(share * 100)) % del procesador)" }
        }
        return ""
    }

    private func run(_ seconds: Double) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }

    /// Lo que el hilo principal ha trabajado, en segundos.
    private func busy() -> Double { Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)) / 1_000_000_000 }

    /// Cuántas pantallas hay, una sobre otra.
    private func depth(_ controller: UIViewController) -> Int {
        let pushed = (controller as? UINavigationController)?.viewControllers.count ?? 0
        let presented = controller.presentedViewController.map { $0.presentingViewController === controller ? depth($0) : 0 } ?? 0
        return pushed + presented + controller.children.map(depth).reduce(0, +)
    }

    /// Lo que se puede tocar con ese identificador, en la pantalla de enfrente.
    private func find(_ id: String, in window: UIWindow) -> NSObject? { TestAccessibility.reachable(window).first { name($0).hasPrefix(id) } }

    /// Los de SwiftUI lo responden sin decir que lo tienen.
    private func name(_ object: NSObject) -> String {
        object.responds(to: #selector(getter: UIAccessibilityIdentification.accessibilityIdentifier))
            ? object.value(forKey: "accessibilityIdentifier") as? String ?? "" : ""
    }

    /// Baja media pantalla todo lo que se desliza hacia abajo.
    private func scroll(_ view: UIView) {
        if let list = view as? UIScrollView, list.contentSize.height > list.bounds.height {
            let end = list.contentSize.height + list.adjustedContentInset.bottom - list.bounds.height
            list.setContentOffset(CGPoint(x: list.contentOffset.x, y: min(end, list.contentOffset.y + list.bounds.height / 2)), animated: false)
        }
        view.subviews.forEach(scroll)
    }

    /// Lo de adentro de una lista solo se alcanza si VoiceOver ya estaba prendido al abrir la app: por eso aquí no se apaga, y en un
    /// simulador recién vaciado hay que prenderlo antes.
    private static let needsVoice = "Si falta casi todo: xcrun simctl spawn <udid> defaults write com.apple.Accessibility ApplicationAccessibilityEnabled -bool true"
}

@MainActor
enum TestAccessibility {
    /// Todo lo que se puede tocar. Con vistas una sobre otra, primero lo de enfrente.
    static func reachable(_ object: Any) -> [NSObject] {
        guard let object = object as? NSObject, (object as? UIView)?.isHidden != true else { return [] }
        if object.isAccessibilityElement { return [object] }
        let count = object.accessibilityElementCount()
        let told = object.accessibilityElements ?? (count != NSNotFound && count > 0 ? (0..<count).compactMap { object.accessibilityElement(at: $0) } : [])
        // Lo de adentro de una lista que se desliza cuelga de su vista y no siempre de lo que dice la de afuera.
        return told.flatMap(reachable) + ((object as? UIView)?.subviews.reversed().flatMap(reachable) ?? [])
    }

    /// SwiftUI no arma lo que se puede tocar hasta que alguien lo pide, como VoiceOver.
    static func enable() throws {
        let library = try #require(dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW))
        let symbol = try #require(dlsym(library, "_AXSApplicationAccessibilitySetEnabled"))
        unsafeBitCast(symbol, to: (@convention(c) (Int32) -> Void).self)(1)
    }
}
