// Usa AppKit: corre solo en la Mac (en el simulador del iPhone tumbaba todo el paquete de pruebas).
#if os(macOS)
import Testing
import Foundation
import SwiftUI
import AppKit
import CoreGraphics
import ImageIO
@testable import CenitDesign

/// La garantía del riel: cada pantalla del reloj se dibuja en la forma real de la pantalla de cada modelo (42, 46, Ultra 2 y
/// Ultra 4), con letra normal y grande, y se miden los pixeles: ni el riel ni ningún texto o botón queda a menos de 6 pt del
/// cristal, ni roza la curva de arriba, y nada se encima con el riel (2 pt de aire). Y ningún texto se corta con «…»: los
/// que no caben quedan apuntados en `WatchTruncationLog`.
///
/// Se dibuja como la app (con el lugar de la hora del sistema, `.systemClock`), también en el 42 mm de verdad (187 × 223),
/// en inglés y en español, y entran el inicio, Controles, «¿Terminar?», «Terminando…» y «Corregir».
///
/// Lote 4: la galería las dibujaba en la pantalla entera, sin los márgenes que watchOS pone a una hoja y a la raíz. Ahora
/// las que la app presenta así (`WatchSamples.presentedAlone`) se dibujan también con esos márgenes
/// (`lasHojasLleganALaOrilla`).
@MainActor
@Suite("El riel del reloj", .serialized)
struct WatchRailTests {
    nonisolated static let sizes = [WatchMetrics.screen42, WatchMetrics.screen42Series10, WatchMetrics.screen46,
                                    WatchMetrics.screenUltra, WatchMetrics.screenUltra4]
    static let glassMargin: CGFloat = 6
    static let railAir: CGFloat = 2
    static let scale: CGFloat = 2
    /// Los márgenes del sistema medidos en las capturas del 42 mm: en la hoja de «¿Descartar?» el enlace quedaba 31 pt más
    /// arriba de lo que pedía la curva; arriba, la fila de la hora.
    static let systemInsets = EdgeInsets(top: 31, leading: 0, bottom: 31, trailing: 0)

    nonisolated static let names = ["serie", "conto", "descanso", "zona", "duda", "sin-contar", "record-posible",
                                    "calentamiento", "marcada", "cambio", "sin-iphone", "serie-pulso", "descanso-pulso",
                                    "descanso-minimo", "descanso-largo", "descanso-corona",
                                    "descanso-otro-peso", "descanso-pulso-otro-peso",
                                    "descanso-piso", "descanso-abierto", "cuenta-321", "ultimos-3", "pausa", "drop", "un-lado",
                                    "superserie", "muy-corta", "serie-larga", "final", "final-sin-elegir", "rutinas", "rutinas-vacio",
                                    "libre-elegir", "rutina-sesion", "inicio", "inicio-largo", "controles", "terminar",
                                    "terminando", "terminando-espera", "corregir", "serie-sin-permiso", "final-reloj", "descartar", "final-no-guardar",
                                    "inicio-sin-rutina", "inicio-libre", "conectando", "sin-conexion-inicio",
                                    "sesiones-esperando", "inicio-otro-dia", "inicio-a-medias", "libre-terminar", "quitar-serie", "final-pendiente", "muy-corta-cenit",
                                    "serie-elegir-peso", "descanso-sin-pulso", "serie-salud-detenida", "sin-iphone-despues",
                                    "record-posible-despues", "serie-sin-permiso-despues", "sin-iphone-pulso-despues", "descanso-sin-iphone", "descanso-sin-iphone-despues", "terminar-sin-iphone", "guardado",
                                    "descartado", "guardado-reloj", "no-se-pudo-guardar", "sin-permiso", "por-descartar",
                                    "descartado-iphone", "sin-series", "salir-sin-guardar", "salud-incompleta"]
    nonisolated static let languages = ["en", "es"]

    @Test func seMidenTodas() {
        #expect(WatchSamples.screens.map(\.name) == Self.names, "Cada pantalla de la galería entra a la prueba del riel")
        #expect(WatchText.catalog("es") != nil && WatchText.catalog("en") != nil, "Los dos catálogos del reloj")
        #expect(WatchText.$language.withValue(WatchText.catalog("es")) { WatchText.start } == "Empezar")
        #expect(WatchText.$language.withValue(WatchText.catalog("en")) { WatchText.start } == "Start")
    }

    /// El 42 mm de verdad (187 × 223) es el reloj chico: su letra y su tope de letra.
    @Test func elCuarentaYDosDeVerdadEsElChico() {
        #expect(WatchMetrics.model(WatchMetrics.screen42Series10) == .small)
        #expect(WatchMetrics.maxDynamicType(for: WatchMetrics.screen42Series10) == WatchMetrics.maxDynamicTypeSmall)
    }

    /// El enlace de abajo («Terminar», «No fue una serie») se toca en 44 sin encimarse con el botón: crece hacia arriba lo
    /// mismo que lo separa del botón, y botón y enlace suben juntos dentro del cristal.
    @Test(arguments: sizes)
    func elEnlaceNoSeEncimaConElBoton(size: CGSize) {
        #expect(WatchMetrics.linkTouchAbove + WatchMetrics.linkHeight + WatchMetrics.linkTouchBelow == WatchMetrics.buttonHeight)
        // Lo que se ve más bajo también se toca en 44: «Usar 75 kg», el trío del reloj chico y el nombre del ejercicio.
        let low = [WatchMetrics.offerHeight, WatchMetrics.exerciseLine, WatchMetrics.trioSide(for: WatchMetrics.screen42Series10)]
        for height in low + [WatchMetrics.buttonHeight] {
            #expect(height + 2 * WatchMetrics.touchAir(for: height) >= WatchMetrics.buttonHeight)
        }
        let lift = WatchMetrics.actionsLift(for: size, height: WatchMetrics.buttonHeight, link: true)
        let buttonBottom = WatchMetrics.padding.bottom + lift + WatchMetrics.linkHeight + WatchMetrics.linkTouchAbove
        #expect(buttonBottom >= WatchMetrics.actionsBottom(for: size, height: WatchMetrics.buttonHeight) - 0.01,
                "El botón sobre el enlace queda dentro del cristal")
    }

    @Test(arguments: names, [DynamicTypeSize.large, .xxLarge])
    func nadaTocaElCristalNiElRiel(_ name: String, dynamicType: DynamicTypeSize) throws {
        for language in Self.languages {
            try WatchText.$language.withValue(WatchText.catalog(language)) {
                try check(name, dynamicType: dynamicType, language: language)
            }
        }
    }

    private func check(_ name: String, dynamicType: DynamicTypeSize, language: String) throws {
        // RAIL_ONLY=serie,pausa mide solo esas (para iterar rápido; sin ella, todas).
        if let only = ProcessInfo.processInfo.environment["RAIL_ONLY"], !only.split(separator: ",").contains(Substring(name)) { return }
        let sample = try #require(WatchSamples.screens.first { $0.name == name }?.view)
        for size in Self.sizes {
            let log = WatchTruncationLog()
            let geometry = WatchGeometryLog()
            let full = try #require(Self.render(sample, size: size, dynamicType: dynamicType, decor: true, log: log,
                                                geometry: geometry))
            let bare = try #require(Self.render(sample, size: size, dynamicType: dynamicType, decor: false))
            let report = Self.measure(full: full, bare: bare, size: size)
            let where_ = "\(name) · \(Int(size.width))×\(Int(size.height)) · \(dynamicType) · \(language)"
            // El toque del enlace (crece `linkTouchAbove` hacia arriba) no se encima con el botón de arriba.
            if let link = geometry.frames("enlace").last, let buttons = geometry.frames("botones").last {
                #expect(link.minY - buttons.maxY >= WatchMetrics.linkTouchAbove - 0.5,
                        "Entre el botón y el enlace hay \(link.minY - buttons.maxY) pt (\(where_))")
            }
            // Lote 3 (en el de 42 mm y en el Ultra 4, con la letra más grande, «Hecha» tapaba «× 10» y ninguna prueba lo
            // vio): ningún texto de arriba queda debajo de un botón o del enlace.
            // (Lo último que se apuntó es lo que quedó: antes, `ViewThatFits` mide formas que no se ven.)
            if let text = geometry.frames("texto").last {
                for action in [geometry.frames("botones").last, geometry.frames("enlace").last, geometry.frames("pista").last].compactMap({ $0 }) {
                    #expect(!text.insetBy(dx: 0, dy: 0.5).intersects(action),
                            "Lo de arriba (\(text)) se encima con un botón o con la ayuda (\(action)) (\(where_))")
                }
            }
            // Lote 6 (en Controles del de 42 mm «Terminar» quedaba a 3.5 pt del borde, y cortado con letra grande): la
            // orilla de abajo de los botones queda donde la pone la curva (`actionsBottom`), o arriba de sus enlaces.
            if let buttons = geometry.frames("botones").last, let height = geometry.values("alto-franja").last {
                let links = geometry.values("enlaces-franja").last ?? 0
                let expected = max(WatchMetrics.actionsBottom(for: size, height: height),
                                   WatchMetrics.padding.bottom + links * (WatchMetrics.linkHeight + WatchMetrics.linkTouchAbove))
                #expect(abs(size.height - buttons.maxY - expected) < 0.5,
                        "Los botones terminan a \(size.height - buttons.maxY) pt del borde, no a \(expected) (\(where_))")
            }
            // Lote 6 (serie-larga en el de 42 mm se salía 2.5 pt por lado; las listas y «Corregir» iban a 24 y 16): el
            // relleno de la página es 24 a la izquierda con riel y 16 sin él, 16 a la derecha, y nada se sale de él.
            if let page = geometry.frames("relleno").last {
                let leading = report.railPixels > 0 ? WatchMetrics.railContentLeading : WatchMetrics.actionsLeading
                #expect(abs(page.minX - leading) < 0.5 && abs(size.width - page.maxX - WatchMetrics.padding.trailing) < 0.5,
                        "El relleno va de \(page.minX) a \(size.width - page.maxX), no \(leading) y 16 (\(where_))")
            }
            #expect(report.inkMinX >= WatchMetrics.actionsLeading - 0.5
                        && size.width - report.inkMaxX >= WatchMetrics.padding.trailing - 0.5,
                    "Algo se sale del relleno: de \(report.inkMinX) a \(size.width - report.inkMaxX) pt de la orilla (\(where_))")
            #expect(report.railGlass >= Self.glassMargin - 0.5, "El riel a \(report.railGlass) pt del cristal en \(report.railGlassAt) (\(where_))")
            #expect(report.contentGlass >= Self.glassMargin - 0.5,
                    "Algo a \(report.contentGlass) pt del cristal en \(report.contentGlassAt) (\(where_))")
            #expect(report.contentOnRail == nil, "Algo se encima con el riel en \(report.contentOnRail.map { "\($0)" } ?? "") (\(where_))")
            #expect(log.cut.isEmpty, "No cabe (se corta con «…» o un botón queda más alto que ancho): \(log.cut) (\(where_))")
            #expect(report.railPixels > 0 || !Self.hasRail.contains(name), "No se ve el riel (\(where_))")
            if let dir = ProcessInfo.processInfo.environment["RAIL_DUMP"] {
                Self.dump(full, to: dir, name: "\(name)-\(Int(size.width))x\(Int(size.height))-\(dynamicType)-\(language)")
            }
        }
    }

    /// Lote 4 (en el reloj «Descartar» tapaba «5 min», «Guardar» tapaba «Corregir serie 3» y «Terminar en el reloj» tapaba
    /// «Tu iPhone no contesta.», y la prueba de arriba pasaba): las hojas y «Terminando…» no van en una página del TabView
    /// sin márgenes, y watchOS les pone los suyos. Con esos márgenes (`systemInsets`) los botones quedan donde mismo (la
    /// página llega a la orilla: su franja ya sube lo que pide el cristal) y ningún texto queda debajo de ellos.
    @Test(arguments: WatchSamples.presentedAlone.sorted(), [DynamicTypeSize.large, .xxLarge])
    func lasHojasLleganALaOrilla(_ name: String, dynamicType: DynamicTypeSize) throws {
        let sample = try #require(WatchSamples.screens.first { $0.name == name }?.view)
        for language in Self.languages {
            try WatchText.$language.withValue(WatchText.catalog(language)) {
                for size in Self.sizes {
                    let free = WatchGeometryLog(), framed = WatchGeometryLog()
                    _ = try #require(Self.render(sample, size: size, dynamicType: dynamicType, decor: true, geometry: free))
                    let image = try #require(Self.render(sample, size: size, dynamicType: dynamicType, decor: true,
                                                         insets: Self.systemInsets, geometry: framed))
                    let where_ = "\(name) · \(Int(size.width))×\(Int(size.height)) · \(dynamicType) · \(language)"
                    if let dir = ProcessInfo.processInfo.environment["RAIL_DUMP"] {
                        Self.dump(image, to: dir, name: "orilla-\(name)-\(Int(size.width))x\(Int(size.height))-\(dynamicType)-\(language)")
                    }
                    // «Terminando…» los primeros 8 s no lleva botón (con y sin márgenes).
                    let buttons = framed.frames("botones").last
                    let expected = free.frames("botones").last
                    #expect((buttons == nil) == (expected == nil), "Los botones aparecen o se van con los márgenes (\(where_))")
                    if let buttons, let expected {
                        #expect(abs(buttons.maxY - expected.maxY) < 0.5,
                                "Con los márgenes del sistema los botones suben de \(expected.maxY) a \(buttons.maxY) (\(where_))")
                    }
                    if let text = framed.frames("texto").last {
                        for action in [buttons, framed.frames("enlace").last].compactMap({ $0 }) {
                            #expect(!text.insetBy(dx: 0, dy: 0.5).intersects(action),
                                    "Un texto (\(text)) queda debajo de un botón (\(action)) (\(where_))")
                        }
                    }
                }
            }
        }
    }

    /// El riel se acomoda a cada reloj: va a la izquierda, entra 8 pt, y sus puntas redondas paran antes de la curva del
    /// cristal con `glassMargin` de aire; el texto empieza después de él.
    @Test(arguments: sizes)
    func elRielCabeEnCadaReloj(size: CGSize) {
        let frame = WatchMetrics.railFrame(for: size)
        #expect(frame.minX == WatchMetrics.railInset && frame.width == WatchMetrics.railWidth)
        #expect(frame.height > size.height * 0.5, "El riel ocupa la mayor parte del alto")
        let cap = WatchMetrics.railWidth / 2
        for y in [frame.minY + cap, frame.maxY - cap] {
            let d = Self.glassDistance(CGPoint(x: frame.midX, y: y), size: size) - cap
            #expect(d >= Self.glassMargin, "La punta del riel a \(d) pt del cristal")
        }
        #expect(WatchMetrics.padding(for: size).leading >= frame.maxX + WatchMetrics.railContentGap)
        // Los números de la corona no tocan su marca (a la derecha, a la misma distancia del cristal que el riel).
        #expect(WatchMetrics.dialTrailing(for: size) >= WatchMetrics.crownMarkEdge(for: size) + WatchMetrics.crownMarkWidth / 2)
    }

    /// Los botones de abajo, de ancho completo y también con letra grande, quedan a 6 pt del cristal en sus dos esquinas; el
    /// riel termina 8 pt arriba de ellos.
    @Test(arguments: sizes)
    func losBotonesQuedanDentroDelCristal(size: CGSize) {
        for height in [WatchMetrics.buttonHeight, WatchMetrics.buttonHeight * 1.3] {
            let bottom = WatchMetrics.actionsBottom(for: size, height: height)
            let insets = WatchMetrics.padding(for: size)
            let cap = height / 2
            let top = size.height - bottom - height
            let railEnd = WatchMetrics.railFrame(for: size, actionsTop: top).maxY
            #expect(abs(railEnd - (top - WatchMetrics.railActionsGap)) < 0.01, "El riel termina en \(railEnd), no 8 pt arriba de \(top)")
            for x in [WatchMetrics.actionsLeading + cap, size.width - insets.trailing - cap] {
                let d = Self.glassDistance(CGPoint(x: x, y: size.height - bottom - cap), size: size) - cap
                #expect(d >= Self.glassMargin, "Un botón de \(height) a \(d) pt del cristal")
            }
        }
    }

    /// «−30» · «Seguir» · «+30»: los lados son círculos y el de en medio no queda parado; «Seguir» y «Next» caben enteros a
    /// 15 pt. Medidos con la letra de la Mac y un 6 % de más, porque la del reloj sale más ancha.
    @Test(arguments: sizes)
    func elTrioTieneAire(size: CGSize) {
        let row = size.width - WatchMetrics.actionsLeading - WatchMetrics.padding(for: size).trailing
        let side = WatchMetrics.trioSide(for: size)
        let middle = row - 2 * side - 2 * WatchMetrics.trioSpacing(for: size)
        #expect(middle >= side, "El de en medio queda parado: \(middle) de ancho")
        let reading = WatchMetrics.reading(for: size)
        let font = NSFont.systemFont(ofSize: reading * WatchMetrics.minimumScale(for: reading), weight: .semibold)
        func needs(_ word: String, air: CGFloat = WatchMetrics.pillAir(for: size)) -> CGFloat {
            (word as NSString).size(withAttributes: [.font: font]).width * 1.06 + 2 * air
        }
        for word in ["Seguir", "Next"] {
            #expect(middle >= needs(word, air: WatchMetrics.trioAir(for: size)), "«\(word)» pide \(needs(word, air: WatchMetrics.trioAir(for: size))) y hay \(middle) (\(Int(size.width)) pt)")
        }
        for word in ["−30", "+30"] {
            let number = NSFont.monospacedDigitSystemFont(ofSize: WatchMetrics.trioNumber(for: size), weight: .medium)
            let need = (word as NSString).size(withAttributes: [.font: number]).width * 1.06 + 2 * 3
            #expect(side >= need, "«\(word)» pide \(need) y el círculo es de \(side) (\(Int(size.width)) pt)")
        }
    }

    /// Mientras entrenas nada baja de 15 pt: el título, la lectura, «× 10» a 0.6 y el número más chico; y el héroe crece con
    /// el reloj (64 · 76 · 80).
    @Test(arguments: sizes)
    func nadaBajaDeQuincePuntos(size: CGSize) {
        let floor = WatchMetrics.trainingMinimumText
        for text in [WatchMetrics.title(for: size), WatchMetrics.reading(for: size)] {
            #expect(text >= 16 && text * WatchMetrics.minimumScale(for: text) >= floor - 0.001)
        }
        let smallest = (WatchMetrics.numberSteps.last ?? 1) * (WatchMetrics.heightSteps.last ?? 1)
        let hero = WatchMetrics.hero(for: size)
        #expect(floor == 15)
        #expect(WatchMetrics.secondaryFigure(for: hero * smallest) >= 15, "«× 10» baja de 15")
        #expect(WatchMetrics.secondaryFigure(for: hero) == hero * 0.6)
        #expect(WatchMetrics.secondaryFigure(for: 20) == 15)
        for value in [hero * smallest, WatchMetrics.secondNumber(for: size), hero * 0.5] {
            let secondary = WatchMetrics.secondaryFigure(for: value)
            #expect(secondary * WatchMetrics.figureMinimumScale(for: secondary) >= 15 - 0.001)
        }
        #expect(WatchMetrics.note(for: size) < floor + 1, "La nota es solo fuera del entrenamiento")
    }

    /// El riel crece de abajo hacia arriba y sus tramos dicen lo que pasó.
    @Test func losTramosDelRiel() {
        #expect(WatchRail.pieces(.sets([.done, .record, .filling(0.4)])) == [.done, .record, .filling(0.4)])
        #expect(WatchRail.pieces(.whole(.record)) == [.record])
        #expect(WatchRail.pieces(.remaining(1.4)) == [.filling(1)])
        // Los 8 s de «¿Fueron 10 reps?» se vacían solos, fluidos, sin que la pantalla se redibuje.
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let drain = WatchRailMode.draining(start...start.addingTimeInterval(8))
        #expect(WatchRail.pieces(drain, at: start) == [.filling(1)])
        #expect(WatchRail.pieces(drain, at: start.addingTimeInterval(2)) == [.filling(0.75)])
        #expect(WatchRail.pieces(drain, at: start.addingTimeInterval(20)) == [.filling(0)])
        #expect(WatchSamples.resting.rail == .sets([.done, .done, .done, .filling(0.3)]), "En el descanso las hechas se quedan")
        #expect(WatchSamples.restingZone.glow == .record && WatchSamples.working.glow == .none, "El brillo solo en el récord")
    }

    @Test(arguments: sizes)
    func elTrioDelDescansoQuedaCentrado(size: CGSize) throws {
        for dynamicType in [DynamicTypeSize.large, .xxLarge] {
            let geometry = WatchGeometryLog()
            let view = AnyView(WatchScreen(WatchSamples.resting, header: .systemClock).trainingType(.empuje))
            _ = try #require(Self.render(view, size: size, dynamicType: dynamicType, decor: true, geometry: geometry))
            let left = try #require(geometry.frames("trio-izquierda").last)
            let right = try #require(geometry.frames("trio-derecha").last)
            #expect(abs(left.minX - (size.width - right.maxX)) < 0.5,
                    "«−30» a \(left.minX) pt de su orilla y «+30» a \(size.width - right.maxX) (\(Int(size.width))×\(Int(size.height)), \(dynamicType))")
            #expect(abs(left.width - right.width) < 0.5, "Los dos círculos del mismo tamaño")
        }
    }

    /// SIGUE-A y PULSO-A: el descanso siempre dice qué peso sigue, y más mientras la corona lo mueve: con pulso, con un
    /// nombre de dos renglones y en los dos idiomas.
    @Test(arguments: sizes)
    func elDescansoDiceQueSigue(size: CGSize) throws {
        for language in Self.languages {
            try WatchText.$language.withValue(WatchText.catalog(language)) {
                for (name, content) in [("descanso", WatchSamples.resting), ("largo", WatchSamples.longTitleRest),
                                        ("corona", WatchSamples.restingCrown), ("pulso", WatchSamples.pulseRest),
                                        ("mínimo", WatchSamples.pulseMinimum)] {
                    let geometry = WatchGeometryLog()
                    let view = AnyView(WatchScreen(content, header: .systemClock).trainingType(.empuje))
                    _ = try #require(Self.render(view, size: size, dynamicType: .large, decor: true, geometry: geometry))
                    #expect(!geometry.frames("sigue").isEmpty, "\(name) (\(Int(size.width))×\(Int(size.height)), \(language))")
                }
            }
        }
    }

    /// Con «Sin conexión al iPhone» en dos renglones, el tiempo del descanso quedaba del tamaño de un texto. Un aviso puede
    /// bajar el número, no quitarle que sea lo más grande: al menos vez y media el título.
    @Test(arguments: sizes)
    func elAvisoNoEncogeElTiempo(size: CGSize) throws {
        for language in Self.languages {
            try WatchText.$language.withValue(WatchText.catalog(language)) {
                @MainActor func hero(_ content: WatchScreenContent) throws -> CGFloat {
                    let geometry = WatchGeometryLog()
                    let view = AnyView(WatchScreen(content, header: .systemClock).trainingType(.empuje))
                    _ = try #require(Self.render(view, size: size, dynamicType: .large, decor: true, geometry: geometry))
                    return try #require(geometry.frames("heroe").last).height
                }
                var notice = WatchSamples.restingOffline
                notice.notice = WatchText.phoneUnreachable
                let height = try hero(notice), title = WatchMetrics.title(for: size)
                #expect(height >= title * 1.5, "\(height), título \(title) (\(Int(size.width))×\(Int(size.height)), \(language))")
            }
        }
    }

    /// El nombre del ejercicio se ve en un renglón en el descanso por pulso y en la serie aunque un aviso tome el título
    /// (récord posible, calentamiento); sin aviso, y en el descanso (SIGUE-A), el título ya lo dice y no se repite.
    @Test(arguments: sizes)
    func elEjercicioSeVe(size: CGSize) throws {
        for (content, shows) in [(WatchSamples.resting, false), (WatchSamples.recordPossible, true), (WatchSamples.warmup, true),
                                 (WatchSamples.working, false)] {
            let geometry = WatchGeometryLog()
            let log = WatchTruncationLog()
            let view = AnyView(WatchScreen(content, header: .systemClock).trainingType(.empuje))
            _ = try #require(Self.render(view, size: size, dynamicType: .xxLarge, decor: true, log: log, geometry: geometry))
            #expect(geometry.frames("ejercicio").isEmpty == !shows, "«\(content.line)» (\(Int(size.width))×\(Int(size.height)))")
            #expect(log.cut.isEmpty, "Se corta: \(log.cut)")
        }
    }

    /// Con la letra grande, en el de 42 mm y en inglés, «Turn if it was different» quedaba sobre las dos teclas de la duda.
    /// Con la hora arriba y una ayuda de dos renglones, las teclas bajan de alto antes de tocarla.
    @Test(arguments: sizes)
    func laAyudaDeLaDudaNoTocaLasTeclas(size: CGSize) throws {
        var content = WatchSamples.unsure
        content.top = "Set 12 · not sure"
        content.line = "How many repetitions did you do?"
        content.caption = "Turn the crown if it was a different number"
        let geometry = WatchGeometryLog()
        let view = AnyView(WatchScreen(content, header: .systemClock).trainingType(.empuje))
        _ = try #require(Self.render(view, size: size, dynamicType: .xxLarge, decor: true, geometry: geometry))
        let tiles = try #require(geometry.frames("texto").last), hint = try #require(geometry.frames("pista").last)
        #expect(tiles.maxY <= hint.minY + 0.5, "Las teclas terminan en \(tiles.maxY) y la ayuda empieza en \(hint.minY) (\(Int(size.width))×\(Int(size.height)))")
    }

    /// Con solo una pista («10 probable» y «9»), las dos teclas de la duda miden lo mismo.
    @Test(arguments: sizes)
    func lasTeclasDeLaDudaMidenLoMismo(size: CGSize) throws {
        for letter in [DynamicTypeSize.large, .xxLarge] {
            let geometry = WatchGeometryLog()
            let view = AnyView(WatchScreen(WatchSamples.unsure, header: .systemClock).trainingType(.empuje))
            _ = try #require(Self.render(view, size: size, dynamicType: letter, decor: true, geometry: geometry))
            let keys = geometry.frames("tecla").suffix(2).map(\.height)
            #expect(keys.count == 2 && abs(keys[0] - keys[1]) < 0.5, "\(keys) (\(Int(size.width))×\(Int(size.height)), \(letter))")
        }
    }

    // MARK: Medir

    struct Bitmap {
        var width: Int, height: Int
        var pixels: [UInt8]
        func lit(_ x: Int, _ y: Int) -> Bool {
            let i = (y * width + x) * 4
            return pixels[i + 3] > 128 && max(pixels[i], pixels[i + 1], pixels[i + 2]) > 34
        }
        func value(_ x: Int, _ y: Int) -> Int {
            let i = (y * width + x) * 4
            return Int(pixels[i]) + Int(pixels[i + 1]) + Int(pixels[i + 2])
        }
    }

    /// Las pantallas con riel (la prueba falla si no se ve: así no pasa en blanco).
    nonisolated static let hasRail: Set<String> = ["serie", "conto", "descanso", "zona", "duda", "calentamiento", "marcada",
                                                   "cambio", "sin-iphone", "serie-pulso", "descanso-pulso", "descanso-piso",
                                                   "descanso-abierto", "cuenta-321", "ultimos-3", "pausa", "final"]

    struct Report {
        var railPixels = 0
        var railGlass: CGFloat = .infinity
        var railGlassAt = CGPoint.zero
        var contentGlass: CGFloat = .infinity
        var contentGlassAt = CGPoint.zero
        var contentOnRail: CGPoint?
        /// Lo más a la izquierda y lo más a la derecha que se prende sin la decoración (sin el riel ni el brillo).
        var inkMinX: CGFloat = .infinity
        var inkMaxX: CGFloat = 0
    }

    static func render(_ view: AnyView, size: CGSize, dynamicType: DynamicTypeSize, decor: Bool, insets: EdgeInsets? = nil,
                       log: WatchTruncationLog? = nil, geometry: WatchGeometryLog? = nil) -> Bitmap? {
        // Lote 4: con `insets`, los márgenes que pone watchOS (la hora arriba; abajo, en una hoja y en la raíz).
        let root = WatchFrame(size: size) { if let insets { view.safeAreaPadding(insets) } else { view } }
            .environment(\.watchTruncationLog, log)
            .environment(\.watchGeometryLog, geometry)
            .environment(\.watchDecorHidden, !decor)
            .environment(\.watchStaticList, true)
            .environment(\.dynamicTypeSize, dynamicType)
            .transaction { $0.animation = nil }
        let renderer = ImageRenderer(content: root)
        renderer.scale = scale
        guard let image = renderer.cgImage else { return nil }
        let w = image.width, h = image.height
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let context = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return Bitmap(width: w, height: h, pixels: pixels)
    }

    /// La distancia (en pt) de un punto al borde del cristal: un rectángulo redondo con el radio de ese reloj.
    static func glassDistance(_ p: CGPoint, size: CGSize) -> CGFloat {
        let r = WatchMetrics.screenRadius(for: size)
        let qx = abs(p.x - size.width / 2) - (size.width / 2 - r)
        let qy = abs(p.y - size.height / 2) - (size.height / 2 - r)
        let outside = (max(qx, 0) * max(qx, 0) + max(qy, 0) * max(qy, 0)).squareRoot()
        return r - (outside + min(max(qx, qy), 0))
    }

    static func measure(full: Bitmap, bare: Bitmap, size: CGSize) -> Report {
        var report = Report()
        let w = full.width, h = full.height
        // El riel: lo que se prende solo con él, en su franja de la izquierda (el brillo del fondo también se va sin la
        // decoración, pero no es el riel).
        var rail = [Bool](repeating: false, count: w * h)
        let railEdge = Int(((WatchMetrics.railInset + WatchMetrics.railWidth + 1) * scale).rounded(.up))
        for y in 0..<h { for x in 0..<min(w, railEdge) where full.lit(x, y) && !bare.lit(x, y) && abs(full.value(x, y) - bare.value(x, y)) > 60 {
            rail[y * w + x] = true
            report.railPixels += 1
            let d = glassDistance(CGPoint(x: (CGFloat(x) + 0.5) / scale, y: (CGFloat(y) + 0.5) / scale), size: size)
            if d < report.railGlass { report.railGlass = d; report.railGlassAt = CGPoint(x: CGFloat(x) / scale, y: CGFloat(y) / scale) }
        } }
        let air = Int((railAir * scale).rounded(.up))
        for y in 0..<h { for x in 0..<w where bare.lit(x, y) {
            let p = CGPoint(x: (CGFloat(x) + 0.5) / scale, y: (CGFloat(y) + 0.5) / scale)
            report.inkMinX = min(report.inkMinX, CGFloat(x) / scale)
            report.inkMaxX = max(report.inkMaxX, CGFloat(x + 1) / scale)
            let d = glassDistance(p, size: size)
            if d < report.contentGlass { report.contentGlass = d; report.contentGlassAt = p }
            if report.contentOnRail == nil {
                search: for dy in -air...air { for dx in -air...air {
                    let xx = x + dx, yy = y + dy
                    guard xx >= 0, yy >= 0, xx < w, yy < h, dx * dx + dy * dy <= air * air else { continue }
                    if rail[yy * w + xx] { report.contentOnRail = p; break search }
                } }
            }
        } }
        return report
    }

    static func dump(_ bitmap: Bitmap, to directory: String, name: String) {
        var pixels = bitmap.pixels
        guard let provider = CGDataProvider(data: Data(bytes: &pixels, count: pixels.count) as CFData),
              let image = CGImage(width: bitmap.width, height: bitmap.height, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: bitmap.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return }
        let dir = URL(filePath: directory)
        let url = dir.appending(path: "\(name).png") as CFURL
        guard let dest = CGImageDestinationCreateWithURL(url, "public.png" as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(dest, image, nil)
        CGImageDestinationFinalize(dest)
    }
}
#endif
