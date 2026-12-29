import AppKit
import Foundation

// Uso:
//   swift run -c release CenitFiguras [--salida <carpeta>] [--grupo <grupo>] [--solo <id>[,<id>…]] [--ampliados]
//        [--catalogo <Figuras.xcassets>] [--swift <FigureCatalog.swift>] [--equipo] [--completo <carpeta>]
//
// Siempre escribe las hojas de revisión por grupo en <salida>/catalogo-<grupo>.png.
// Con --catalogo escribe los assets de la app; con --swift, la lista de claves que tienen figura.

let args = CommandLine.arguments
func opcion(_ nombre: String) -> String? {
    guard let i = args.firstIndex(of: nombre), i + 1 < args.count else { return nil }
    return args[i + 1]
}

// `--aligerar <Figuras.xcassets> [--lado 660]`: recomprime los PNG que ya existen (sin regenerar poses) y termina.
if let ruta = opcion("--aligerar") {
    PNGLigero.aligerar(catalogo: URL(fileURLWithPath: ruta, isDirectory: true), abierto: Int(opcion("--lado") ?? "") ?? 660)
    exit(0)
}

let salida = URL(fileURLWithPath: opcion("--salida") ?? "salida", isDirectory: true)
let estudio = Estudio()
// `--solo` acepta una clave o varias separadas por comas; `--ampliados` deja solo los de la biblioteca ampliada.
let solo = opcion("--solo").map { Set($0.split(separator: ",").map(String.init)) }
let soloAmpliados = args.contains("--ampliados") ? Set(Ejercicios.ampliados.map(\.id)) : nil
let grupo = opcion("--grupo").flatMap(Grupo.init(rawValue:))
let catalogo = opcion("--catalogo").map { URL(fileURLWithPath: $0, isDirectory: true) }
let completo = opcion("--completo").map { URL(fileURLWithPath: $0, isDirectory: true) }
let excluidos = Set(Ejercicios.sinFigura.map(\.id))
let ejercicios = Ejercicios.todos.filter {
    (solo == nil || solo!.contains($0.id)) && (soloAmpliados == nil || soloAmpliados!.contains($0.id)) && (grupo == nil || $0.grupo == grupo) && !excluidos.contains($0.id)
}

/// Lado de cada encuadre en píxeles: el abierto (660 px) alcanza para la ficha en @3x sin verse borroso y el cerrado para 48 pt @3x.
enum Lados {
    static let abierto = 660
    static let cerrado = 144
}

/// Escala mínima común: la media altura visible de una figura de pie. Los ejercicios que caben
/// así comparten tamaño; solo los que no caben (acostado, colgado, máquinas largas) se alejan.
let escalaComun: Float = 1.06

struct Capa { let sombreado: CGImage; let mascara: CGImage }

@MainActor func renderFase(_ f: Fase, _ e: Encuadre, lado: Int) -> Capa {
    let masc = Imagen.circulo(Imagen.mascara(estudio.render(estudio.escena(f, .mascara), e, lado: lado)))
    let base = Imagen.circulo(estudio.render(estudio.escena(f, .sombreado), e, lado: lado))
    return Capa(sombreado: Imagen.contrastarEquipo(base, mascara: masc), mascara: masc)
}

let inicioReloj = Date()
var porGrupo: [Grupo: [Hoja.Fila]] = [:]
var escritos = 0

for ej in ejercicios {
    let abierto = estudio.encuadre([ej.inicio, ej.final], escalaMinima: escalaComun)
    let cerrado = estudio.encuadreCerrado([ej.inicio, ej.final], foco: ej.foco)
    print("\(ej.id): abierto \(String(format: "%.2f", abierto.escala)) · cerrado \(String(format: "%.2f", cerrado.escala))")
    var capas: [String: Capa] = [:]
    for (fase, f) in [("inicio", ej.inicio), ("final", ej.final)] {
        for (encuadre, e, lado) in [("abierto", abierto, Lados.abierto), ("cerrado", cerrado, Lados.cerrado)] {
            let c = renderFase(f, e, lado: lado)
            capas["\(fase)-\(encuadre)"] = c
            let nombre = "figura-\(ej.id)-\(fase)-\(encuadre)"
            if let catalogo {
                Catalogo.escribir(c.sombreado, nombre: nombre, lado: lado, mascara: false, en: catalogo)
                Catalogo.escribir(c.mascara, nombre: "\(nombre)-equipo", lado: lado, mascara: true, en: catalogo)
                escritos += 2
            }
            if let completo {
                // La alternativa sin teñido en vivo del cuerpo: una figura por modo, en color, más su máscara.
                for modo in Modo.allCases {
                    let figura = Imagen.componer(c.sombreado, mascara: c.mascara, cuerpo: Tinta.cuerpo(modo), tinte: 0xD8D8DA)
                    Imagen.guardar(figura, completo.appendingPathComponent("\(modo.rawValue)/\(nombre).png"))
                    Imagen.guardar(c.mascara, completo.appendingPathComponent("\(modo.rawValue)/\(nombre)-equipo.png"))
                }
            }
        }
    }
    porGrupo[ej.grupo, default: []].append(Hoja.Fila(ejercicio: ej, capas: capas))
}

for g in Grupo.allCases {
    guard let filas = porGrupo[g], !filas.isEmpty else { continue }
    let url = salida.appendingPathComponent("catalogo-\(g.rawValue).png")
    Imagen.guardar(Hoja.catalogo(g, filas), url)
    print("Hoja: \(url.path)")
}

if let catalogo {
    Catalogo.raiz(catalogo)
    print("Assets: \(escritos) imágenes en \(catalogo.path)")
}

if let ruta = opcion("--swift") {
    let claves = Ejercicios.todos.map(\.id).filter { !excluidos.contains($0) }
    Catalogo.lista(claves: claves, sinFigura: Ejercicios.sinFigura, en: URL(fileURLWithPath: ruta))
    print("Lista: \(ruta) (\(claves.count) con figura)")
}

// Catálogo del equipo solo, para revisar la geometría de cada pieza.
if args.contains("--equipo") {
    let piezas: [[Equipo]] = [
        [.barra(centro: [0, Equipo.radioDisco, 0])], [.mancuerna(centro: [0, 0.07, 0])],
        [.kettlebell(centro: [0, 0.10, 0])], [.rack(x: 0, gancho: 1.4)], [.smith(x: 0), .barra(centro: [0, 1.2, 0])],
        Maquinas.polea([0, 1.9, 0], enganche: [0.45, 1.1, 0], agarre: .cuerda(nudo: [0.45, 1.1, 0]),
                       manos: [[0.55, 1.0, 0.1], [0.55, 1.0, -0.1]], haciaX: -1),
        Maquinas.polea([0, 1.9, 0], enganche: [0.45, 1.1, 0], agarre: .barra(largo: 0.45),
                       manos: [[0.45, 1.1, 0.12], [0.45, 1.1, -0.12]], haciaX: -1),
        Maquinas.polea([0, 0.3, 0], enganche: [0.45, 1.0, 0], agarre: .estribo(eje: [0, 1, 0]),
                       manos: [[0.45, 1.0, 0]], haciaX: -1),
        Maquinas.prensa(asiento: [0, 0.45, 0], plataforma: [0.9, 1.0, 0]),
        Maquinas.ergometro(x0: -1.0, asiento: -0.4, mano: [0.5, 0.6, 0]),
        [.banda(puntos: [[0, 0.1, 0.3], [0.1, 0.6, 0.25], [0.15, 1.0, 0], [0.1, 0.6, -0.25], [0, 0.1, -0.3]])],
        [.paralelas(altura: 1.2)],
        Maquinas.bici(asiento: [-0.25, 0.92, 0], manubrio: [0.35, 1.05, 0], eje: [0.02, 0.33, 0], angulo: 30),
        Maquinas.caminadora(x: 0),
    ]
    let l = 300, cols = 7
    let filas = (piezas.count + cols - 1) / cols
    let ctx = Imagen.contexto(cols * l, filas * l)
    ctx.setFillColor(Hoja.color(Hoja.circuloClaro)); ctx.fill(CGRect(x: 0, y: 0, width: cols * l, height: filas * l))
    for (i, p) in piezas.enumerated() {
        let f = Fase(maniqui: Maniqui(), equipo: p, cuerpo: false)
        let e = estudio.encuadre([f], escalaMinima: 0.3)
        let c = renderFase(f, e, lado: l)
        ctx.draw(Imagen.componer(c.sombreado, mascara: c.mascara, cuerpo: Tinta.claro, tinte: 0x4A6696),
                 in: CGRect(x: (i % cols) * l, y: (filas - 1 - i / cols) * l, width: l, height: l))
    }
    Imagen.guardar(ctx.makeImage()!, salida.appendingPathComponent("equipo.png"))
    print("Equipo: \(salida.appendingPathComponent("equipo.png").path)")
}

print(String(format: "Listo en %.0f s", Date().timeIntervalSince(inicioReloj)))
