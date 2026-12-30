<p align="center">
  <img src="ios/Cenit/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="112" alt="Ícono de Curlift">
</p>

<h1 align="center">Curlift</h1>

<p align="center"><a href="README.md">English</a> · Español</p>

Curlift es una app de fuerza para iPhone y Apple Watch, escrita en SwiftUI. Eliges una rutina, anotas peso y repeticiones serie por
serie, descansas por tiempo o por pulso, y te sugiere el peso de la siguiente serie con su razón.

Está en desarrollo y todavía no está en el App Store. La interfaz está en español y en inglés; los comentarios del código y los
documentos de `docs`, en español.

<p align="center">
  <img src="docs/screens/es-anotar.jpg" height="360" alt="Anotar una serie: prensa, 80 kg por 10, con un muñeco que enseña el movimiento">
  <img src="docs/screens/es-programas.jpg" height="360" alt="Biblioteca con 35 programas agrupados por lo que necesitas">
  <img src="docs/screens/es-programa.jpg" height="360" alt="Ficha de un programa de fuerza de tres días, con por qué funciona">
</p>
<p align="center"><sub>Capturas del simulador, sin datos de nadie.</sub></p>

<p align="center">
  <img src="ios/Packages/CenitDesign/Tests/CenitDesignTests/__Snapshots__/WatchSnapshotTests/reloj46-_.enSerie.png" height="220" alt="Apple Watch durante una serie: press inclinado, 34 kg por 10, y el botón Hecha">
  <img src="ios/Packages/CenitDesign/Tests/CenitDesignTests/__Snapshots__/WatchSnapshotTests/reloj46-_.descanso.png" height="220" alt="Apple Watch entre series: quedan 1:24 de descanso, pulso 118 y la serie que sigue">
  <img src="ios/Packages/CenitActivity/Tests/CenitActivityTests/__Snapshots__/TodayGlanceTests/seVe-_.mediano-toca-oscuro.png" height="150" alt="Widget: hoy toca Empuje B, 5 ejercicios, 52 minutos">
</p>
<p align="center"><sub>Imágenes de referencia de las pruebas de este repositorio, con datos de ejemplo.</sub></p>

## Qué hace

- **Te ayuda a empezar**: una introducción corta con un muñeco y después 35 programas ordenados por lo que necesitas, o tus propias
  rutinas. Cada programa dice para quién es y enlaza los [estudios](docs/STUDIES.md) en que se apoya. Los programas en sí no se han
  probado en un estudio.
- **Enseña cómo se hace**: instrucciones escritas y una figura dibujada para 534 ejercicios, videos del muñeco en algunos y videos de
  técnica de YouTube.
- **Sugiere el siguiente peso** a partir de tu historial. Son reglas escritas en código, no un chatbot, y están [medidas con personas
  simuladas](docs/motor/banco.md). Eso muestra que las reglas se comportan bien; no prueba que una persona real gane más fuerza.
- **Mide tu descanso** con el reloj o hasta que baje tu pulso.
- **Aguanta una sesión de verdad**: calentamiento, superseries, drop sets, series por tiempo y por lado, en cualquier orden y con deshacer.
- **Enseña tu progreso**: récords, tendencia de fuerza, series por semana y entrenamiento por músculo.
- **Importa planes** de texto y de archivos CSV, y comparte una rutina como archivo.
- **Guarda notas** en rutinas y ejercicios, y se explica sola en «Cómo usar Curlift» y «Novedades».
- **Funciona en el reloj**, también sin el iPhone cerca con una rutina que ya bajó. En algunos ejercicios además cuenta repeticiones:
  primero compara su cuenta con la tuya sin decir nada, y solo cuando ya acertó lo suficiente te propone un número para que lo confirmes.

Curlift es un registro de entrenamiento. No da consejo médico.

## Tus datos

El entrenamiento se guarda en el aparato. Con tu permiso, la app lee y escribe en Apple Salud. En esta versión, la sincronización con
iCloud y el conector a modelos de IA externos (con tu propia clave) están apagados. La app usa internet para los videos de técnica, que
sirve YouTube.

La app trae además las pantallas y el código para conectar Claude o ChatGPT, para preguntarles por tu entrenamiento o recibir cambios
que esperan tu sí. Necesita un servicio en línea cuyo código y dirección **no** están en este repositorio, así que al compilar esta copia
esa opción no aparece. Donde está prendida es opcional: eliges los permisos, se guarda en línea una copia cifrada de lo que permites y la
empresa del asistente recibe lo que consulta. La copia puede incluir horarios y duraciones de entrenamientos tomados de Salud. No incluye
pulso, calorías, peso corporal, esfuerzo, notas ni fotos.

## Compilarla

Necesitas una Mac con Xcode 27 y sus simuladores de iOS y watchOS. La app corre en iOS 26 y watchOS 26 o posterior.

1. Abre `ios/Cenit.xcodeproj` y deja que Xcode baje los paquetes de las pruebas.
2. Elige el esquema **Cenit** y un simulador de iPhone, y córrela. Para el simulador no hace falta cuenta de desarrollador de Apple.

Desde la terminal:

```sh
xcodebuild -project ios/Cenit.xcodeproj -scheme Cenit -destination 'generic/platform=iOS Simulator' build
```

Para usarla en tu iPhone, pon tu equipo en cada parte del proyecto y cambia los identificadores `com.cenit.app` por los tuyos, también
el del iPhone dentro del reloj, los grupos del llavero y `cenitWatchBundle` en `HealthStore.swift`. El proyecto sale de `ios/project.yml`; si lo cambias,
genéralo otra vez con [XcodeGen](https://github.com/yonaskolb/XcodeGen): `cd ios && xcodegen generate`.

## Correr las pruebas

Las más rápidas no necesitan simulador:

```sh
cd ios/Packages/CenitCore && swift test     # también CenitMotion, CenitImport, CenitTools, CenitInsights y CenitConnect
```

Las de la app, en un simulador (usa el nombre de uno que tengas; `xcrun simctl list devices available` los enseña):

```sh
ios/scripts/compilar-pruebas.sh Cenit /tmp/curlift-build
xcodebuild test-without-building -project ios/Cenit.xcodeproj -scheme Cenit -derivedDataPath /tmp/curlift-build \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -parallel-testing-enabled NO
```

Compila con el guion o desde Xcode: las pruebas necesitan firma local, y con `CODE_SIGNING_ALLOWED=NO` fallan las del llavero y Salud. Las
imágenes de referencia se tomaron en un iPhone 17 Pro con iOS 27; otras versiones dibujan pixeles un poco distintos. Las tres imágenes de la galería completa
(`GallerySnapshotTests`) no vienen: la primera corrida las graba y falla, y la siguiente ya compara contra ellas. `python3
ios/scripts/design-lint.py` revisa las reglas de diseño.

El sistema de diseño tiene sus propias pruebas, que piden simulador:

```sh
cd ios/Packages/CenitDesign && xcodebuild test -scheme CenitDesign -testLanguage es -testRegion MX \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

«Ayuda y comentarios» escribe a `support@example.com`, que es de ejemplo: cambia `CenitSupportEmail` en `ios/project.yml` y
`ios/Cenit/Info.plist` antes de usarlo.

## Dónde está cada cosa

| Carpeta | Qué hay |
| --- | --- |
| `ios/Cenit` | App del iPhone: `Features` (pantallas), `Data` (SwiftData), `Domain` (Salud y enlace con el reloj) |
| `ios/CenitWatch`, `ios/CenitWatchWidgets` | App del Apple Watch y sus complicaciones |
| `ios/CenitWidgets` | Widgets y Live Activity |
| `ios/Packages/CenitCore` | Sesiones, descanso, progresión y récords, sin nada de interfaz |
| `ios/Packages/CenitMotion` | Detección de series y conteo con el movimiento de la muñeca |
| `ios/Packages/CenitDesign`, `CenitActivity` | Sistema de diseño, figuras de los ejercicios y vistas de la Live Activity |
| `ios/Packages/CenitImport`, `CenitTools`, `CenitInsights`, `CenitConnect` | Importar planes, acciones para asistentes, textos del modelo del iPhone y conexiones con IA de fuera |
| `ios/Tools` | El generador de las figuras y los guiones para los datos de movimiento |

La app se llamaba Cénit, por eso las carpetas y los identificadores (`CenitCore`, `com.cenit.app`, `cenit://`) dicen `Cenit`. Algunos comentarios y herramientas mencionan notas de
diseño y guiones que no se publican aquí.

Este repositorio es una copia que se hace con cada versión. El trabajo ocurre en otro lado, así que aquí no se pueden juntar pull
requests.

## Licencia y créditos

Copyright © 2026 Fernando Iracheta Garcés. El código se puede usar sin fines comerciales con la licencia [PolyForm Noncommercial
1.0.0](LICENSE.md). El nombre, el ícono y las portadas no están incluidos; ver [NOTICE.md](NOTICE.md).

Datos, imágenes, videos y paquetes: [CREDITS.md](CREDITS.md). Estudios: [docs/STUDIES.md](docs/STUDIES.md).
