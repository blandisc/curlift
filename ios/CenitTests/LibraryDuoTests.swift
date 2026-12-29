import SwiftUI
import Testing
@testable import Cenit
import CenitDesign

/// En la columna angosta del Duo abierto caben 3 con aire; en el iPhone, 4.
@Suite("Biblioteca en el Duo")
struct LibraryDuoTests {
    @Test func mostDoneKeepsAir() {
        #expect(LibraryView.topColumns(width: 270) == 3)
        #expect(LibraryView.topColumns(width: 358) == 4)
        #expect(LibraryView.topColumns(width: 150) == 2)
    }
}

/// En el Duo abierto solo hay dos anchos de lectura, formularios y lectura.
@Suite("Dos anchos de lectura")
struct ReadableWidthTests {
    @Test func twoWidths() {
        #expect(CenitWidth.form == 560)
        #expect(CenitWidth.reading == 720)
        #expect(CenitTabScreen<EmptyView, EmptyView>.readableWidth == CenitWidth.reading)
    }
}

/// Regla: toda pantalla va en una sola columna, también con el Duo abierto, parado o acostado. Lo que se toca en una lista
/// se abre encima, no a un lado.
struct OneColumnTests {
    @Test func noScreenSplitsInTwo() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit")
        let files = try #require(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
        var read = 0
        for case let file as URL in files where file.pathExtension == "swift" {
            let source = try String(contentsOf: file, encoding: .utf8)
            read += 1
            for split in ["twoColumns", "foldColumn", "NavigationSplitView", "CenitColumn.list("] {
                #expect(!source.contains(split), "\(file.lastPathComponent): \(split)")
            }
        }
        #expect(read > 50)
    }
}

/// La ficha de un ejercicio entra de lado, nunca a pantalla completa; tapando todo, la app salía girada al abrir el Duo.
struct FichaEntersSidewaysTests {
    @Test(arguments: ["Cenit/Features/Hoy/HoyView.swift", "Cenit/Features/Biblioteca/LibraryView.swift"])
    func noFullScreenFicha(_ path: String) throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: root.appending(path: path), encoding: .utf8)
        let covers = source.components(separatedBy: ".fullScreenCover").dropFirst()
        #expect(!covers.contains { $0.prefix(200).contains("FichaView(") })
    }
}

/// Lee la implementación completa, incluidas las clausuras anidadas. Los comentarios y los saltos de
/// línea no alteran el contrato. Solo se usa en declaraciones sin llaves literales en sus cadenas.
private func uncommented(_ source: String) -> String {
    source.components(separatedBy: .newlines)
        .map { $0.components(separatedBy: "//")[0] }.joined(separator: "\n")
}

private func viewBlocks(in source: String, after marker: String) throws -> [String] {
    try uncommented(source).components(separatedBy: marker).dropFirst().map { tail in
        let start = try #require(tail.firstIndex(of: "{"))
        var depth = 0
        for index in tail[start...].indices {
            if tail[index] == "{" { depth += 1 }
            if tail[index] == "}" { depth -= 1 }
            if depth == 0 { return String(tail[start...index]) }
        }
        throw CocoaError(.fileReadCorruptFile)
    }
}

/// Duo abierto.
struct DuoOpenTests {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appending(path: path), encoding: .utf8)
    }

    /// La búsqueda no comparte el pie con las pestañas del teléfono o del Duo vertical.
    @Test func searchPlacementAvoidsBottomTabs() {
        let phone = EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)
        let closed = EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 64)
        let mirrored = EdgeInsets(top: 0, leading: 64, bottom: 0, trailing: 0)
        #expect(CenitColumn.searchAboveTabs(screen: CGSize(width: 402, height: 874), insets: phone))
        #expect(CenitColumn.searchAboveTabs(screen: CGSize(width: 669, height: 951), insets: phone))
        #expect(!CenitColumn.searchAboveTabs(screen: CGSize(width: 951, height: 669), insets: EdgeInsets()))
        #expect(!CenitColumn.searchAboveTabs(screen: CGSize(width: 466, height: 678), insets: closed))
        #expect(!CenitColumn.searchAboveTabs(screen: CGSize(width: 466, height: 678), insets: mirrored))
    }

    /// Todo buscador de una columna de lista pasa por `ColumnSearch` (ninguno se queda fijo abajo).
    @Test func columnSearchesAvoidTheDock() throws {
        let library = try source("Cenit/Features/Biblioteca/LibraryView.swift")
        #expect(library.components(separatedBy: ".modifier(ColumnSearch(").count == 3)
        let history = try source("Cenit/Features/Historial/HistorialView.swift")
        #expect(history.contains(".modifier(ColumnSearch("))
        #expect(!history.contains("DefaultToolbarItem(kind: .search, placement: .bottomBar)"))
    }

    /// Con el Duo abierto y parado, los avisos de abajo no la vuelven "horizontal" (no salta a dos columnas).
    @Test func sessionStaysOneColumnWithFooter() {
        // Duo abierto en vertical (≈ 760 × 1000) con 400 pt de botones y avisos abajo: queda 760 × 600 libre.
        let crowded = EdgeInsets(top: 24, leading: 0, bottom: 400, trailing: 0)
        #expect(!SessionView.isLandscape(CGSize(width: 760, height: 576), safeArea: crowded))
        #expect(SessionView.isLandscape(CGSize(width: 1000, height: 700), safeArea: EdgeInsets()))
    }

    /// La fila de la Biblioteca solo pinta fondo negro mientras se desliza (quieta, sin velo).
    @Test func libraryRowHasNoVeil() throws {
        let row = try source("Cenit/Features/Biblioteca/LibraryRow.swift")
        #expect(!row.contains(".background(CenitColor.background)\n"))
    }

    /// Toda barra fija de arriba deja el aire de la orilla también arriba.
    @Test(arguments: ["Cenit/Features/Sesion/SessionView.swift", "Cenit/Features/Fin/FinView.swift"])
    func topBarsHaveAir(_ path: String) throws {
        let text = try source(path)
        let bars = try viewBlocks(in: text, after: ".safeAreaBar(edge: .top")
        let header = try #require(viewBlocks(in: text, after: "var header: some View").first)
        #expect(!bars.isEmpty)
        for bar in bars {
            // El espacio puede pertenecer a la barra (Fin) o al encabezado compartido (Sesión).
            let effective = bar.split(whereSeparator: { !$0.isLetter }).contains("header") ? bar + header : bar
            let compact = effective.filter { !$0.isWhitespace }
            #expect(compact.contains(".padding(.top,CenitSpacing.screenMargin)"))
        }
    }
}

/// En una hoja, lo que guarda siempre se ve y el teclado se cierra al deslizar; y nunca dos barras de la sesión.
struct SheetFooterTests {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appending(path: path), encoding: .utf8)
    }

    @Test func footerIsPinnedAndKeyboardCloses() throws {
        let screens = try source("Packages/CenitDesign/Sources/CenitDesign/Recipes/Screens.swift")
        #expect(screens.contains(".safeAreaInset(edge: .bottom, spacing: 0) {\n            if hasFooter"))
        #expect(screens.contains(".scrollDismissesKeyboard(.interactively)"))
        // Editar una serie hecha: Guardar va al pie, no dentro del contenido.
        let edit = try source("Cenit/Features/Sesion/EditDoneSetSheet.swift")
        #expect(edit.contains("} footer: {"))
    }

    @Test func oneSessionBarOnRoutine() throws {
        let detail = try source("Cenit/Features/Entrenar/RoutineDetailView.swift")
        #expect(detail.contains("app.routineShowsSessionBar = true"))
        let root = try source("Cenit/App/RootView.swift")
        #expect(root.contains("!app.routineShowsSessionBar"))
    }
}

/// Deslizar la fila de reps mueve el número (a la izquierda sube), sin bajar de 1.
struct RepsDragTests {
    @Test func dragMovesReps() {
        #expect(RepsPicker.dragged(from: 10, by: 120, spacing: 40) == 13)
        #expect(RepsPicker.dragged(from: 10, by: -80, spacing: 40) == 8)
        #expect(RepsPicker.dragged(from: 2, by: -400, spacing: 40) == 1)
    }
}

/// El nombre y sus datos se ven sin desplazarse; los videos de apoyo no se meten entre el video y el nombre (antes lo
/// empujaban fuera de la pantalla del iPhone).
struct FichaLayoutTests {
    @Test func outerRailReplacesOnlyItsOwnPageMargin() {
        let margin = CenitSpacing.screenMargin
        let standard = EdgeInsets(top: 0, leading: margin, bottom: 0, trailing: margin)
        let right = EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 84)
        let left = EdgeInsets(top: 0, leading: 84, bottom: 0, trailing: 0)
        #expect(BalancedEdgesMath.pageMargins(rail: right, compactPortrait: true) ==
                EdgeInsets(top: 0, leading: margin, bottom: 0, trailing: 0))
        #expect(BalancedEdgesMath.pageMargins(rail: left, compactPortrait: true) ==
                EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: margin))
        #expect(BalancedEdgesMath.pageMargins(rail: right, compactPortrait: false) == standard)
        #expect(BalancedEdgesMath.pageMargins(rail: EdgeInsets(), compactPortrait: true) == standard)
    }

    @Test func supportVideosLiveInTechnique() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: root.appending(path: "Cenit/Features/Ficha/FichaView.swift"), encoding: .utf8)
        let headers = source.components(separatedBy: "FichaVideos(").dropFirst()
        #expect(!headers.isEmpty)
        #expect(headers.allSatisfy { $0.prefix(120).contains("showsExtras: false") })
        #expect(source.contains("CenitSection(Text(\"Videos\"))"))
    }

    /// Una sola orilla y sin cápsulas: la barra de pestañas no es una franja de otro tono, «Hoy en …» son renglones (no una
    /// tarjeta dentro de otra con cápsulas) y el texto respeta la columna del sistema del Duo cerrado.
    @Test func noBandsNoPillsOneEdge() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: root.appending(path: "Cenit/Features/Ficha/FichaView.swift"), encoding: .utf8)
        #expect(!source.contains(".background(.bar"))
        #expect(!source.contains("RoutineSetsBar("))
        // Se permite la cápsula del selector compacto de pestañas, nunca las de las filas.
        let selector = try #require(viewBlocks(in: source, after: "var capsules: some View").first)
        #expect(selector.contains("FichaTab.allCases"))
        let outside = uncommented(source).replacingOccurrences(of: selector, with: "")
        let compact = outside.filter { !$0.isWhitespace }
        #expect(!compact.contains("in:Capsule()"))
        #expect(!source.contains("SetDot("))
        #expect(source.contains(".fichaMargins(sides)"))
    }

    /// Lo que se ve de la portada: el nombre va encima del video solo si deja ver la mitad de arriba; un nombre de dos
    /// renglones en el Duo cerrado baja y el video se ve entero.
    @Test func nameOverVideoLeavesTheVideoVisible() {
        // Duo cerrado (466 de ancho → video de 262): un renglón cabe, dos renglones no.
        #expect(FichaHeroLayout.nameOverVideo(label: 84, video: 262))
        #expect(!FichaHeroLayout.nameOverVideo(label: 118, video: 262))
        // El Duo abierto, en su columna, con el video más alto: cabe.
        #expect(FichaHeroLayout.nameOverVideo(label: 118, video: 340))
        for label in stride(from: CGFloat(20), through: 200, by: 10) {
            for video in stride(from: CGFloat(200), through: 400, by: 25)
            where FichaHeroLayout.nameOverVideo(label: label, video: video) {
                #expect(label + FichaHeroLayout.fade <= video * FichaHeroLayout.maxCover)
            }
        }
    }
}
