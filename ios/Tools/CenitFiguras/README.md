# CenitFiguras

Las figuras de los ejercicios de Curlift: un maniquí de artista en 3D, hecho con primitivas de SceneKit, posado por
código y renderizado sin pantalla. La consistencia sale del sistema: mismas proporciones, misma cámara, misma luz y
mismo material en todos los ejercicios. La salida va directo al catálogo de la app (`CenitFigures`).

## Regenerar todo (un comando)

```sh
cd ios/Tools/CenitFiguras
swift run -c release CenitFiguras \
  --catalogo ../../Packages/CenitDesign/Sources/CenitFigures/Figuras.xcassets \
  --swift ../../Packages/CenitDesign/Sources/CenitFigures/FigureCatalog.swift \
  --salida /tmp/figuras
```

Solo macOS (Metal), sin dependencias. Genera los 533 ejercicios con figura. Escribe:

- **Los assets** (`--catalogo`): por ejercicio, 2 fases × 2 encuadres × (sombreado + máscara del equipo) = 8 PNG en
  gris con alfa: `figura-<clave>-<inicio|final>-<abierto|cerrado>[-equipo]`. El abierto mide 660 px (la Ficha en @3x, nítida); el
  cerrado, 144 px (48 pt @3x). Ya vienen recortados al círculo.
- **La lista** (`--swift`): `FigureCatalog.swift` con las claves que tienen figura y las excepciones (con su motivo).
  No se edita a mano.
- **Las hojas de revisión** (`--salida`): `catalogo-<grupo>.png` (pecho, hombro, brazos, espalda, pierna, core,
  cardio): cada ejercicio en claro y oscuro, inicio y final a 120 pt, y el cerrado a 48 y 40 pt, teñidos como en la app.

El render no sale idéntico byte a byte entre corridas: regenerar todo reescribe los PNG de las figuras que no cambiaste.
Si solo agregaste ejercicios, después de regenerar devuelve los de antes con un checkout de `Figuras.xcassets` (los
nuevos quedan sin seguimiento y se agregan). Así el commit solo lleva lo nuevo.

Opciones: `--grupo <grupo>` o `--solo <clave>[,<clave>…]` para trabajar uno o varios (sin `--catalogo` no toca la app),
`--ampliados` (solo los de la biblioteca ampliada), `--equipo` (la hoja
`equipo.png` con cada pieza sola) y `--completo <carpeta>` (la alternativa sin teñido en vivo, solo para medir).

Si cambias la lista de excepciones, cambia también `FigureCatalogTests.exceptionsAreTheKnownOnes` en la app.

## Cómo se ve en la app

Cada imagen trae dos capas en gris: el **sombreado** (luz y sombras de todo) y la **máscara del equipo** (dónde se ve el
equipo; donde el cuerpo lo tapa, nada). `ExerciseArtworkView` (CenitDesign) las compone en un `Canvas`

- el cuerpo = sombreado × `ExerciseArtwork.bodyInk` (grafito en claro, casi blanco en oscuro; los mismos valores que
  `Tinta` aquí);
- el equipo = sombreado × **el color del tipo de entrenamiento** del entorno, dentro de la máscara. Nunca el del músculo.

Por eso una sola imagen sirve para claro, oscuro y los cinco tipos. `ExerciseImage` usa el encuadre cerrado debajo de
56 pt.

### Por qué en gris y con el teñido en vivo (peso)

La salida pedida al principio era 2 fases × 2 modos × (figura + máscara) × (abierto + cerrado) en color: **20.7 MB** de
PNG para 49 ejercicios. Con una sola imagen en gris para los dos modos y el cuerpo teñido en vivo: **7.6 MB** de PNG,
**4.9 MB** compilado (`Assets.car` del bundle `CenitDesign_CenitFigures`). Solo la app lo carga: el reloj y los widgets
no enlazan `CenitFigures`.

### Peso de los PNG

Los 4264 PNG pesan 49.8 MB (sin perder nada visible ni bajar el tamaño: el abierto sigue en 660 px para que la Ficha se vea nítida en @3x), la máscara
del equipo guarda el gris en 255 (la app solo usa su alfa) y los PNG se escriben con `PNGLigero` (filtro por fila,
zlib 9, ceros donde no hay figura). Regenerar ya sale así. Para recomprimir un catálogo existente sin regenerar poses:
`CenitFiguras --aligerar <Figuras.xcassets> [--lado 660]`.

## Agregar un ejercicio nuevo (10 a 20 minutos)

1. Elige el archivo de su grupo (`EjerciciosPecho.swift`, `EjerciciosHombroBrazos.swift`, `EjerciciosEspalda.swift`,
   `EjerciciosPierna.swift`, `EjerciciosResto.swift` para core y cardio) y agrega una fila a la lista con la **clave de
   la app** (`Exercise.key`), el nombre, el grupo y, si hace falta, el `foco` del encuadre cerrado. Si es de la
   biblioteca ampliada (`LibraryCatalog.more`), va en el archivo de tanda de su grupo (`EjerciciosAmpliados.swift` a
   `EjerciciosAmpliados17.swift`) y su clave se suma a `FigureCatalogTests.withFigure` (la prueba pide que ninguno de
   la biblioteca ampliada se quede sin figura). Primero mira si ya hay una postura que sirva con otro equipo o agarre (`pressBarra` con
   `smith` o `agarre`, la bisagra del remo, la sentadilla con `sobreElPie`): sale en minutos.
2. Escribe la postura: una función con un `Bool` para la fase. Parte de una postura base y pon las manos en la carga:

```swift static func remoInvertido(arriba: Bool) -> Fase { var m = Maniqui // Postura base: acostado bajo la barra, con
los talones en el piso. m.acostado(sobre: 0, x: 0.1, pies: [1.0, Proporciones.tobillo, 0.15]) let h =
m.punto(en.hombroD) let barra: V3 = arriba ? m.punto(en.torax, [0.15, 0.10, 0]): [h.x, h.y + 0.58, 0]
m.brazos(.objetivo(barra + [0, 0, 0.30], polo: [1, 0, 1])) // codos hacia los pies y afuera return Fase(maniqui: m,
equipo: [.rack(x: h.x, gancho: 1.0).barra(centro: barra)]) } ```

3. Corre `--solo <clave> --salida /tmp/figuras` y revisa `catalogo-<grupo>.png`: postura creíble, la cabeza a la vista
   (si un disco la tapa, `giro: 180`; si los brazos se pierden de frente, `giro: -40`), el cerrado legible a 40 pt.
4. Regenera todo con el comando de arriba (y devuelve los PNG que no cambiaste, ver arriba) y corre `FigureCatalogTests` (app) y `FigureSnapshotTests` (CenitDesign).

Si no queda bien, no lo dibujes: agrégalo a `Ejercicios.sinFigura` con el motivo y se queda con el pictograma.

## Cómo está armado

| Archivo | Qué hace |
|---|---|
| `Esqueleto.swift` | 17 articulaciones en jerarquía, proporciones fijas (`Proporciones`), los hombros que suben en los encogimientos (`encogidos`), cinemática directa e inversa de dos huesos con polo (hacia dónde apunta el codo o la rodilla). Ajustes opcionales que no cambian nada si no se llaman: `girarPalma` (prona o supina la mano), `torcer` (gira el tronco) e `inclinarDeLado`. |
| `Posturas.swift` | Posturas base: `dePie`, `bisagra` (de cadera), `acostado`, `bocaAbajo`, `sentado`, `colgado`, `cuatroApoyos`, `deRodillas` y `plancha` (alta, baja o en antebrazos). Colocan cadera, tronco y piernas. |
| `Ejercicios*.swift` | Los 50 del catálogo sembrado, por grupo; en `EjerciciosAmpliados.swift` a `EjerciciosAmpliados17.swift` (tandas 1 a 17), los de la biblioteca ampliada (`LibraryCatalog.more`). Una variante que se vería igual a otra busca su diferencia visible (la palma girada con `girarPalma`, el pie que se queda o cruza, el equipo). `Ejercicios.sinFigura`: los que se quedan con el pictograma. |
| `Cuerpo.swift` | Piezas del maniquí: conos redondeados, esferas en las articulaciones, torso, pelvis y cabeza como sólidos de revolución. |
| `Equipo.swift` | La carga (barra olímpica o corta, mancuerna, kettlebell, agarres de polea: cuerda, barra recta y estribo; banda o cuerda), la barra Z y el disco suelto (`barraZ`, `disco`), la rueda abdominal (`ruedaAbdominal`), la barra hexagonal (`barraHex`), la estructura (bancos plano, inclinado y declinado, barra de dominadas, rack, Smith, torre de polea, cable, paralelas) y piezas sueltas (`caja`, `tubo`, `rodillo`, `volante`). `Maquinas`: polea completa, asiento con respaldo, palanca, columna, prensa a 45°, remo ergómetro, bici, caminadora, elíptica, escaladora, bici de aire, bicicleta de ruta y trineo de empuje. |
| `Escena.swift` | Material, luces, cámara, render sin pantalla, encuadre abierto y cerrado. |
| `Imagen.swift`, `Hoja.swift`, `Catalogo.swift` | Píxeles (máscara, contraste del equipo, gris, composición), las hojas y la escritura de assets y de la lista. |

Convención del mundo: Y arriba, la figura mira hacia +X, su lado derecho queda en +Z, el piso es y = 0, todo en metros
y grados.

## Decisiones

- **Cámara:** ortográfica, 3/4 (36° desde el perfil hacia el frente, 14° por encima). Los acostados con barra giran la
  escena 180° para que el disco cercano no tape la cabeza; los pájaros giran −40° para que se vean los brazos abiertos.
- **Encuadre abierto:** se mide la silueta real de las dos fases y se ajusta un círculo común, así el fundido entre
  inicio y final no salta. Hay una escala mínima común: las figuras de pie salen del mismo tamaño.
- **Encuadre cerrado** (48 pt o menos): solo las partes del `foco` (por omisión tronco, brazos y la carga; en pierna,
  tronco, muslos y la carga; en máquinas de pierna, las piernas), común a las dos fases. La carga cuenta solo cerca del
  cuerpo (14 cm): los discos de una barra de 2 m se recortan en vez de alejar la cámara. Las esquinas del cuadro se
  recortan con el círculo.
- **Material:** un solo tono mate. El equipo recibe menos luz ambiente y, en su pase, una curva de contraste
  (`Imagen.contrastarEquipo`): el teñido multiplica, y un gris plano daría un color plano.
- Se probaron tres acabados en el prototipo (grafito, yeso y madera); quedó **grafito**.
