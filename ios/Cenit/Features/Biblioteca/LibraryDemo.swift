import Foundation
import SwiftData
import CenitCore
import CenitDesign

// Solo en compilaciones de demostración (Debug, o "Cénit muestra" con MUESTRA/VACIA); fuera de la app real.
#if DEBUG || MUESTRA || VACIA
/// `-cenitScreen biblioteca | biblioteca-musculo | biblioteca-buscar | biblioteca-deslizar | ficha-sesion |
/// ficha-biblioteca | ficha-menu-sesion | ficha-menu-biblioteca | nuevo-ejercicio`, con `-cenitToday 2026-10-22`.
///
/// Los datos del diseño: hoy, Empuje B con el press banca hecho y el press inclinado a la mitad (34 × 10, 10): "Récord hoy ·
/// 34 × 10" y el 1RM estimado de 42 kg, suavizado con las cinco semanas sembradas. En la sesión la ficha se abre sobre ella;
/// en la Biblioteca la sesión ya se terminó y guardó.
@MainActor
enum LibraryDemo {
    static let incline = "incline-db-press"

    static func prepare(_ demo: DemoScreen, app: AppModel, context: ModelContext, today: Date) {
        LibraryCatalog.ensure(in: context)
        let now = today.addingTimeInterval(demo.minutesIn * 60)
        let clock = FixedClock(now: now)
        app.setClock(clock)
        let key = Seed.pushKey
        guard let routine = try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first else { return }
        let model = DemoScreen.push(routine: routine, context: context, start: today, clock: clock, rest: .defaultRecovery)
        model.simulate(count: demo.stepsDone, from: today, spacing: 150) // diseño: libre — segundos entre series, no un espacio
        switch demo {
        case .fichaSesion, .fichaMenuSesion:
            model.destination = .exerciseInfo(slot: incline)
            app.adopt(model, presented: true)
        default:
            model.finish()
            model.save()
            app.tab = .biblioteca
        }
    }
}
#endif
