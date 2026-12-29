import SceneKit
import simd

typealias V3 = SIMD3<Float>

@inline(__always) func rad(_ grados: Float) -> Float { grados * .pi / 180 }

/// Rotaciones sobre los ejes del cuerpo. Convención del mundo: Y arriba, la figura mira hacia +X
/// y su lado derecho queda en +Z.
func rotZ(_ grados: Float) -> simd_quatf { simd_quatf(angle: rad(grados), axis: [0, 0, 1]) }
func rotX(_ grados: Float) -> simd_quatf { simd_quatf(angle: rad(grados), axis: [1, 0, 0]) }
func rotY(_ grados: Float) -> simd_quatf { simd_quatf(angle: rad(grados), axis: [0, 1, 0]) }

/// Un punto del perfil de un sólido de revolución: radio a cierta altura.
struct PuntoPerfil {
    var r: Float
    var y: Float
}

/// Sólido de revolución alrededor del eje Y ("torno"). El corte puede ser elíptico con
/// `escalaX` (profundidad) y `escalaZ` (ancho). Las normales se calculan del perfil, así el
/// sombreado queda suave sin texturas.
func torno(_ perfil: [PuntoPerfil], segmentos: Int = 40, escalaX: Float = 1, escalaZ: Float = 1) -> SCNGeometry {
    var posiciones: [SCNVector3] = []
    var normales: [SCNVector3] = []
    var indices: [UInt32] = []
    let n = perfil.count
    // Normal 2D del perfil (hacia afuera) por diferencias centradas.
    var normales2D: [(Float, Float)] = []
    for i in 0..<n {
        let a = perfil[max(i - 1, 0)]
        let b = perfil[min(i + 1, n - 1)]
        let dr = b.r - a.r
        let dy = b.y - a.y
        // Tangente (dr, dy); normal hacia afuera = (dy, -dr) si el perfil sube.
        var nr = dy
        var ny = -dr
        let l = max(sqrt(nr * nr + ny * ny), 1e-6)
        nr /= l; ny /= l
        normales2D.append((nr, ny))
    }
    for i in 0..<n {
        let p = perfil[i]
        let (nr, ny) = normales2D[i]
        for j in 0...segmentos {
            let t = Float(j) / Float(segmentos) * 2 * .pi
            let c = cos(t), s = sin(t)
            posiciones.append(SCNVector3(CGFloat(p.r * c * escalaX), CGFloat(p.y), CGFloat(p.r * s * escalaZ)))
            var nn = V3(nr * c / escalaX, ny, nr * s / escalaZ)
            nn = simd_normalize(nn)
            normales.append(SCNVector3(CGFloat(nn.x), CGFloat(nn.y), CGFloat(nn.z)))
        }
    }
    let fila = UInt32(segmentos + 1)
    for i in 0..<(n - 1) {
        for j in 0..<segmentos {
            let a = UInt32(i) * fila + UInt32(j)
            let b = a + fila
            indices += [a, b, a + 1, a + 1, b, b + 1]
        }
    }
    let geo = SCNGeometry(
        sources: [SCNGeometrySource(vertices: posiciones), SCNGeometrySource(normals: normales)],
        elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)]
    )
    return geo
}

/// Perfil a partir de una función de radio normalizada en t ∈ [0, 1] entre `y0` y `y1`.
/// Los extremos se cierran en radio cero para que el sólido quede sellado.
func perfil(desde y0: Float, hasta y1: Float, pasos: Int = 48, radio: (Float) -> Float) -> [PuntoPerfil] {
    (0...pasos).map { i in
        let t = Float(i) / Float(pasos)
        // Distribución más densa en los extremos para que las tapas queden redondas.
        let u = 0.5 - 0.5 * cos(t * .pi)
        return PuntoPerfil(r: max(radio(u), 0), y: y0 + (y1 - y0) * u)
    }
}

/// Redondeo de un extremo tipo superelipse: 1 en el centro, 0 en los bordes.
func tapa(_ t: Float, _ exponente: Float) -> Float {
    let x = abs(2 * t - 1)
    return pow(max(1 - pow(x, exponente), 0), 1 / exponente)
}

/// Cono de puntas redondas: dos esferas (r1 abajo en y=0, r2 arriba en y=largo) unidas por su
/// tangente común. Es la forma de los segmentos de un maniquí de madera.
func conoRedondeado(r1: Float, r2: Float, largo: Float, pasos: Int = 18) -> [PuntoPerfil] {
    let beta = asin(max(min((r1 - r2) / largo, 0.99), -0.99))
    var puntos: [PuntoPerfil] = []
    for i in 0...pasos {
        let a = -Float.pi / 2 + (beta + Float.pi / 2) * Float(i) / Float(pasos)
        puntos.append(PuntoPerfil(r: r1 * cos(a), y: r1 * sin(a)))
    }
    for i in 0...pasos {
        let a = beta + (Float.pi / 2 - beta) * Float(i) / Float(pasos)
        puntos.append(PuntoPerfil(r: r2 * cos(a), y: largo + r2 * sin(a)))
    }
    return puntos
}

/// Pasa un perfil que crece hacia +Y a uno que crece hacia −Y (los huesos de las extremidades
/// cuelgan de su articulación).
func haciaAbajo(_ p: [PuntoPerfil]) -> [PuntoPerfil] {
    p.map { PuntoPerfil(r: $0.r, y: -$0.y) }.reversed()
}

extension SCNNode {
    convenience init(geometria: SCNGeometry, material: SCNMaterial) {
        geometria.materials = [material]
        self.init(geometry: geometria)
    }
}

func v(_ p: V3) -> SCNVector3 { SCNVector3(CGFloat(p.x), CGFloat(p.y), CGFloat(p.z)) }
