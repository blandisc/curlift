import Testing
import Foundation
import HealthKit
import UIKit
import SwiftUI
import CenitCore
import CenitDesign
@testable import Cenit

/// Reglas que dejó (la pantalla de inicio por unslop e Impeccable): sin versales, los días y "hoy" escritos de una sola
/// manera, un color con un solo significado y nombres completos.
@MainActor @Suite("Lienzo 32: una sola forma de decir cada cosa")
struct Lienzo32Tests {
    /// La fecha bajo el logo va con mayúscula solo al inicio ("Jue 22 de oct"), nunca en versales.
    @Test func dateIsNotUppercase() {
        let text = HoyView.horizonDate(canvasToday)
        #expect(text.dropFirst() == text.dropFirst().lowercased(), "\(text)")
        #expect(text.first?.isUppercase == true, "\(text)")
        #expect(!text.contains(","), "\(text)")
    }

    /// La inicial de cada día es la misma en Esta semana, el mapa y Series: L M X J V S D (en español).
    @Test func weekdayInitialsAreOneLetter() {
        let initials = HoyHowYouDo.weekdayInitials
        #expect(initials.count == 7)
        #expect(initials.allSatisfy { $0.count == 1 }, "\(initials)")
        #expect(Set(initials).count == 7, "dos días con la misma inicial: \(initials)")
    }

    /// El final del eje de una curva dice "hoy", en minúscula como los meses.
    @Test func curveAxisEndsLowercaseToday() {
        let data = ProgresoData(now: canvasToday, period: .threeMonths, workouts: [], goal: 10)
        if let last = data.curveLabels.last { #expect(last == String(localized: "hoy")) }
    }

    /// El cambio de peso no va en el color del tema (que se leía como alarma). Sin meta, gris; con meta, verde si te
    /// acercas.
    @Test func weightChangeColorFollowsGoal() {
        #expect(BodyTile.changeColor(change: -1.2, latest: 78.4, goal: nil) == CenitColor.secondaryLabel)
        #expect(BodyTile.changeColor(change: 1.2, latest: 78.4, goal: nil) == CenitColor.secondaryLabel)
        #expect(BodyTile.towardGoal(change: -1.2, latest: 78.4, goal: 76))
        #expect(!BodyTile.towardGoal(change: 1.2, latest: 78.4, goal: 76))
        #expect(BodyTile.changeColor(change: 1.2, latest: 78.4, goal: 76) == CenitColor.secondaryLabel)
    }

    /// En Por músculo, lo que va atrás no usa el ámbar (que ya es racha y récord).
    @Test func shortMuscleIsNotAmber() {
        #expect(BalanceBars.color(.short) == CenitColor.secondaryLabel)
    }

    /// Los básicos de Tu fuerza van con su nombre completo, sin abreviar con punto.
    @Test func liftNamesAreNotAbbreviated() {
        for lift in ["bench-press", "squat", "deadlift", "pull-up"] {
            let name = HoyHowYouDo.tileName(lift) ?? ""
            #expect(!name.isEmpty && !name.contains("."), "\(lift): \(name)")
        }
    }

    /// Un momento pasa una vez por periodo.
    @Test func onceIsOncePerPeriod() {
        let defaults = UserDefaults(suiteName: "Lienzo32Tests")!
        defaults.removePersistentDomain(forName: "Lienzo32Tests")
        #expect(CenitOnce.first("prueba", period: "2026-11-21", defaults: defaults))
        #expect(!CenitOnce.first("prueba", period: "2026-11-21", defaults: defaults))
        #expect(CenitOnce.first("prueba", period: "2026-11-22", defaults: defaults))
        #expect(CenitOnce.week(canvasToday, calendar: WeekPlan.calendar) != CenitOnce.week(canvasToday.addingTimeInterval(7 * 86_400), calendar: WeekPlan.calendar))
    }
}

/// Reglas que dejó el pedido tras: la leyenda del mapa, el relleno de la ficha que llega a la orilla, la rutina que sigue y
/// una sola cabecera para tarjetas y hojas.
@MainActor @Suite("Lienzo 33: leyenda, orillas y cabecera")
struct Lienzo33Tests {
    /// Lo que sigue es el primer día planeado después de hoy; mañana se dice "Mañana".
    @Test func nextUpIsAfterToday() {
        let week = HoyData(now: canvasToday, routines: [], workouts: [])
        #expect(HoyData.nextUp(now: canvasToday, week: week) { week } == nil)
    }

    /// `InicioNuevoUITests.testSinDatos` lo ve en pantalla.
    @Test func everyTileHasAnEmptyState() {
        let data = HoyData(now: canvasToday, routines: [], workouts: [])
        let panorama = HoyPanorama(now: canvasToday, routines: [], workouts: [], progress: HoyProgress(now: canvasToday, routines: [], workouts: [], goal: 3),
                                   week: TrainingWeekData(now: canvasToday, routines: [], workouts: [], goals: .init()), days: data.days, reachable: nil)
        #expect(panorama.isEmpty && panorama.marks.isEmpty && panorama.weeks.count == 1)
        let week = panorama.weekSaid(inSession: false), titles = [HoyZoneTitle.marks(panorama), HoyZoneTitle.series(HoySeries(goal: 3, rows: [], done: 0, ahead: 0)), HoyZoneTitle.history(panorama)]
        #expect(week.detail == "Tu meta: 3 por semana")
        for said in titles.map(\.spoken) + [week.number, week.detail, panorama.recordsDetail, HoyEmpty.marks, HoyEmpty.marksLong, HoyEmpty.weight, HoyEmpty.series, HoyEmpty.history, HoyEmpty.days] {
            #expect(!said.isEmpty && !said.contains("0"), "\(said)")
        }
        #expect(titles.allSatisfy { !$0.line.isEmpty })
    }

    /// Entrenar lleva la marca, nunca el logo viejo. Desde el 28 dic 2026 es el nombre tejido de la entrada.
    @Test func headersUseTheMarkWithItsSun() throws {
        let features = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Cenit/Features")
        for file in ["Hoy/InicioEntrada.swift"] {
            let source = try String(contentsOf: features.appending(path: file), encoding: .utf8)
            #expect(source.contains("HoyBrandShape("), "\(file)")
            #expect(!source.contains("CenitLogo("), "\(file)")
        }
    }

    @Test func brandAndLibraryTitleShareTheTop() throws {
        #expect(CenitScreenHeader<EmptyView>.rootTop(.compact) == CenitSpacing.brandTop)
        #expect(CenitScreenHeader<EmptyView>.rootTop(.regular) == CenitScreenHeader<EmptyView>.topInset)
        let hoy = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Cenit/Features/Hoy/HoyView.swift"), encoding: .utf8)
        #expect(hoy.contains("CenitScreenHeader<EmptyView>.rootTop(sizeClass)"))
    }
}

@MainActor @Suite("Lo tocable: Tu fuerza, Historial y pulso")
struct TocableTests {
    /// Un día de esta semana es la semana 0; uno de hace 14 días, la -2.
    @Test func dayOpensItsWeek() {
        #expect(HoyDaySheet.weekOffset(of: canvasToday, now: canvasToday) == 0)
        let past = canvasToday.addingTimeInterval(-14 * 86_400)
        #expect(HoyDaySheet.weekOffset(of: past, now: canvasToday) == -2)
    }

    /// Un día sin sesión lo dice; hoy sin sesión, distinto.
    @Test func restDayHasItsLine() {
        #expect(HoyDaySheet.restLine(canvasToday, now: canvasToday) != HoyDaySheet.restLine(canvasToday.addingTimeInterval(-86_400), now: canvasToday))
        #expect(HoyHowYouDo.dayLabel(canvasToday, workouts: [], routines: []).contains(String(localized: "descanso")))
    }

    /// La traza: el pulso al empezar y, por serie, su pico y el valle que sigue.
    @Test func pulseReadoutNamesTheSet() {
        #expect(FinView.pulseReadout(1, value: 152).contains("1"))
        #expect(FinView.pulseReadout(5, value: 152).contains("3"))
        #expect(FinView.pulseReadout(6, value: 108).contains("3"))
        #expect(FinView.pulseReadout(6, value: 108) != FinView.pulseReadout(5, value: 108))
    }

    /// Las gráficas que se recorren con el dedo (Tu fuerza, Series, pulso) lo dicen en el código.
    @Test func chartsAreTouchable() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let strength = try String(contentsOf: root.appending(path: "Cenit/Features/Hoy/HoyStrength.swift"), encoding: .utf8)
        let fin = try String(contentsOf: root.appending(path: "Cenit/Features/Fin/FinView.swift"), encoding: .utf8)
        #expect(strength.contains("if nearest != selection { selection = nearest }"))
        #expect(fin.contains("selection: $pulsePoint"))
    }
}

/// Por músculo sin la franja ni sus dos orillas verdes, que cruzaban los renglones como reja; cada renglón lleva su rayita
/// en el mínimo.
@Suite("Lienzo 39: Por músculo con su mínimo")
struct Lienzo39Tests {
    @Test func musclesHaveATickNotABand() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        // Las barras viven en ProgressBars.swift; se leen los dos archivos.
        let charts = try ["ProgressCharts.swift", "ProgressBars.swift"].map {
            try String(contentsOf: root.appending(path: "Packages/CenitDesign/Sources/CenitDesign/Components/\($0)"), encoding: .utf8)
        }.joined()
        #expect(!charts.contains("zoneOpacity"))
        #expect(charts.contains("Self.tickColor"))
    }
}

/// Perfil y Tu asistente: una hoja a la medida no se estira (no deja espacio muerto), Perfil trae tu fecha de nacimiento de
/// Salud y el modelo externo está apagado.
@MainActor @Suite("Hojas a la medida, Perfil de Salud y modelo externo apagado")
struct PerfilYModelosTests {
    /// Regla del sistema: `CenitSheetScreen` a la medida solo tiene su altura; nunca `.large` junto a `.height`.
    @Test func fittedSheetsDoNotStretch() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let screens = try String(contentsOf: root.appending(path: "Packages/CenitDesign/Sources/CenitDesign/Recipes/Screens.swift"),
                                 encoding: .utf8)
        #expect(!screens.contains("[.height(height), .large]"))
        #expect(screens.contains("[.height(min(height, tallest))]"))
    }

    /// La fecha de nacimiento de Salud entra si no la escribiste tú, y no pisa la tuya.
    @Test func birthDateComesFromHealth() throws {
        let suite = "PerfilYModelosTests"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let profile = UserProfile()
        let birth = Date(timeIntervalSince1970: 631_152_000)
        HealthProfileSync.apply(BodyMeasurements(birthDate: birth), to: profile, defaults: defaults)
        #expect(profile.birthDate == birth)
        let mine = Date(timeIntervalSince1970: 600_000_000)
        profile.birthDate = mine
        HealthProfileSync.apply(BodyMeasurements(birthDate: birth), to: profile, defaults: defaults)
        #expect(profile.birthDate == mine)
        #expect(HealthKitAuthorizer.readTypes.contains(HKCharacteristicType(.dateOfBirth)))
    }

    @Test func externalModelIsOff() {
        #expect(!ConnectorServices.externalEnabled)
    }
}

/// La tarjeta del día que toca entrenar lleva un marco firme de 4 del color de su rutina; no va en otros días ni cuando ya
/// entrenaste. También a medias.
@MainActor @Suite("Lienzo 41: el marco del día que toca")
struct Lienzo41Tests {
    @Test func frameOnlyOnTodayBeforeStarting() {
        #expect(HoyTop.showsTodayFrame(kind: .today, hasRoutine: true))
        for kind in [HoyData.Day.Kind.planned, .done, .missed] { #expect(!HoyTop.showsTodayFrame(kind: kind, hasRoutine: true)) }
        #expect(!HoyTop.showsTodayFrame(kind: .rest, hasRoutine: false))
        #expect(CenitStroke.today == 4)
    }
}

/// Sin datos no hay otra pantalla; la semana va escondida bajo la fecha en las dos, y sin rutinas, Tus rutinas trae las tres
/// formas de tener la tuya.
@MainActor @Suite("Lienzo 42: sin datos, la misma pantalla")
struct Lienzo42Tests {
    @Test func emptyScreenIsTheSameScreen() throws {
        let hoy = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Cenit/Features")
        let view = try String(contentsOf: hoy.appending(path: "Hoy/HoyView.swift"), encoding: .utf8)
        #expect(!view.contains("HoyFirstDayView("))
        #expect(view.contains("@State private var weekShown = false"))
        #expect(view.contains("FirstDayWays(title: Text(\"Tus rutinas\")"))
        #expect(HoyView.isFirstDay([]))
    }
}

/// el descanso tiene foto, una de tres que rota por día, y tu primer entrenamiento usa la portada de los demás días.
@MainActor @Suite("Lienzo 43: descanso con foto y primer entrenamiento en portada")
struct Lienzo43Tests {
    @Test func restPhotoRotatesByDay() {
        let days = (0..<3).map { HoyRest.image(for: canvasToday.addingTimeInterval(Double($0) * 86_400)) }
        #expect(Set(days).count == 3)
        #expect(HoyRest.image(for: canvasToday) == HoyRest.image(for: canvasToday.addingTimeInterval(3600)))
        #expect(days.allSatisfy { UIImage(named: $0) != nil })
    }

    /// Sin rutinas, la portada invita a crear la tuya, con su foto y la altura de las demás portadas.
    @Test func firstDayInvitesToCreate() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let views = try String(contentsOf: root.appending(path: "Cenit/Features/Inicio/FirstDayViews.swift"), encoding: .utf8)
        let hoy = try String(contentsOf: root.appending(path: "Cenit/Features/Hoy/HoyView.swift"), encoding: .utf8)
        let cover = try #require(views.components(separatedBy: "struct FirstWorkoutInvite: View").last)
        #expect(cover.contains("opacity(0), location: 0.10"))
        #expect(cover.contains("opacity(CenitAlpha.half), location: 0.25"))
        #expect(views.contains("minHeight: Self.coverHeight"))
        #expect(!views.contains("struct FirstWorkoutPlate"))
        #expect(hoy.contains("FirstWorkoutInvite()"))
        #expect(hoy.contains("onCreate: nil"), "Tus rutinas no repite «Arma tu rutina»")
        #expect(UIImage(named: FirstWorkoutInvite.photo) != nil)
    }
}

@Suite("Una acción, un botón; la sesión sale de su tarjeta")
struct UnBotonTests {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appending(path: path), encoding: .utf8)
    }

    @Test func routineDetailHasOneEditButton() throws {
        #expect(!(try source("Cenit/Features/Entrenar/RoutineDetailView.swift")).contains("Button(\"Cambiar series\")"))
    }

    @Test func cardsThatStartTheSessionAreItsZoomSource() throws {
        #expect(try source("Cenit/Features/Hoy/InicioMazo.swift").contains(".sessionZoomSource("))
    }
}

/// Los filtros de ejercicios son una sola pieza, `ExerciseFilterBar`, en Agregar ejercicio y en la Biblioteca (inicio,
/// buscar y dentro de un músculo); el selector de equipo suelto de antes no vuelve.
@MainActor
struct FiltrosTests {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appending(path: path), encoding: .utf8)
    }

    @Test func sameFiltersInAddExerciseAndLibrary() throws {
        #expect(try source("Cenit/Features/Sesion/PlanSheet.swift").contains("ExerciseFilterBar(filter: $filter)"))
        let library = try source("Cenit/Features/Biblioteca/LibraryView.swift")
        #expect(library.components(separatedBy: "ExerciseFilterBar(filter:").count - 1 == 2, "Inicio y buscar comparten la barra; un músculo tiene la suya")
        #expect(!library.contains("LibraryEquipmentFilter.allCases"))
    }

    @Test func filterMatchesZoneEquipmentAndYours() {
        let filter = ExerciseFilter(zone: .chest, equipment: .machine, onlyMine: true)
        #expect(filter.matches(muscle: .chest, load: .machine, mine: true))
        #expect(!filter.matches(muscle: .chest, load: .cable, mine: true))
        #expect(!filter.matches(muscle: .back, load: .machine, mine: true))
        #expect(!filter.matches(muscle: .chest, load: .machine, mine: false))
        #expect(ExerciseFilter(zone: .arms).matches(muscle: .biceps, load: .dumbbells, mine: false))
        #expect(ExerciseFilter().isEmpty && filter.count == 3)
    }
}

/// Una pantalla o una hoja con campo de texto se cierra con `dismiss.closingKeyboard`: primero baja el teclado, después
/// ella.
struct TecladoTests {
    @Test func screensWithTextFieldsCloseTheKeyboardFirst() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Cenit")
        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" } ?? []
        #expect(files.count > 50)
        let fields = ["TextField(", "SearchField(", "LibrarySearchField(", ".focused("]
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            guard fields.contains(where: text.contains) else { continue }
            let bare = text.components(separatedBy: "\n").filter {
                $0.range(of: #"(^|[^.\w])dismiss\(\)"#, options: .regularExpression) != nil
            }
            #expect(bare.isEmpty, "\(file.lastPathComponent): \(bare.first ?? "")")
        }
    }
}

/// En el Pro Max, la foto de la portada (vertical, estirada para llenar) se salía 56 puntos por arriba de su tarjeta y su
/// parte invisible se quedaba con el toque de la fecha. Toda foto que llena recorta también lo que se toca (`cenitClip` /
/// `cenitClipped`).
struct FotoQueLlenaTests {
    @Test func everyFillingPhotoClipsItsTouches() throws {
        let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let roots = [tests.appending(path: "Cenit"), tests.appending(path: "Packages/CenitDesign/Sources")]
        var checked = 0
        for root in roots {
            let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?
                .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" } ?? []
            for file in files {
                let text = try String(contentsOf: file, encoding: .utf8)
                let fills = text.components(separatedBy: "scaledToFill()").count - 1
                guard fills > 0 else { continue }
                checked += fills
                let clips = text.components(separatedBy: ".cenitClip").count - 1
                #expect(clips >= fills, "\(file.lastPathComponent): \(fills) fotos que llenan y \(clips) cenitClip")
            }
        }
        #expect(checked >= 10)
    }
}

/// El logo y la fecha van encima de lo que sigue (semana, portada), para que nada que se salga de su caja les gane el toque.
struct FechaEncimaTests {
    @Test func dateRowIsAboveTheCards() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let text = try String(contentsOf: root.appending(path: "Cenit/Features/Hoy/HoyView.swift"), encoding: .utf8)
        let horizon = try #require(text.range(of: "entry(data, selected: selected, deck: deck"))
        let after = text[horizon.upperBound...].prefix(1200)
        #expect(after.contains(".zIndex(1)"), "La entrada va sobre la semana y la tarjeta: el hilo llega a su orilla y al bajar se queda arriba")
    }
}
