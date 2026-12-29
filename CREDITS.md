# Credits and sources · Créditos y procedencia

Licenses were checked at their source on December 28 and 29, 2026. · Las licencias se comprobaron en su origen el 28 y 29 de diciembre de 2026.

## Code · Código

The app itself has no third-party code. These packages are downloaded by Swift Package Manager and used only by the tests.
La app no lleva código de terceros. Estos paquetes los baja Swift Package Manager y solo los usan las pruebas.

| Package · Paquete | License · Licencia |
| --- | --- |
| [swift-snapshot-testing](https://github.com/pointfreeco/swift-snapshot-testing), Point-Free | MIT |
| [swift-custom-dump](https://github.com/pointfreeco/swift-custom-dump), Point-Free | MIT |
| [swift-issue-reporting](https://github.com/pointfreeco/swift-issue-reporting), Point-Free | MIT |
| [swift-syntax](https://github.com/swiftlang/swift-syntax), Swift project | Apache 2.0 |

[XcodeGen](https://github.com/yonaskolb/XcodeGen) (MIT) is an optional tool to regenerate the project. · XcodeGen (MIT) es una
herramienta opcional para volver a generar el proyecto.

## Data · Datos

| Source · Origen | License · Licencia | Use · Uso |
| --- | --- | --- |
| [RecoFit, Exercise Recognition from Wearable Sensors](https://github.com/microsoft/Exercise-Recognition-from-Wearable-Sensors), Microsoft | [CDLA-Permissive-2.0](https://cdla.dev/permissive-2-0/) | Fits the set detector and the rep counter (`set-model.json`, `rep-counter.json`). The recordings are not included. · Con él se ajustaron el detector de series y el contador. Las grabaciones no están incluidas. |
| [Gym Workout IMU](https://www.kaggle.com/datasets/shakthisairam123/gym-workout-imu-dataset), Kaggle | MIT | Evaluation only, not included. · Solo para medir; no está incluido. |
| [Free Exercise DB](https://github.com/yuhonas/free-exercise-db) | [The Unlicense](https://unlicense.org/) | Source for part of the exercise list. Its photos are not used. · De ahí sale parte de la lista de ejercicios. No se usan sus fotos. |
| [wger](https://github.com/wger-project/wger) | — | Only to check which common exercises were missing. No text or images were copied. · Solo para ver qué ejercicios comunes faltaban. No se copiaron textos ni imágenes. |

The recordings and backups under `Tests` are made up. · Las grabaciones y los respaldos que están en `Tests` son inventados.

## Images · Imágenes

| Image · Imagen | Origin · Origen |
| --- | --- |
| Exercise figures · Figuras de los ejercicios | Rendered by code with SceneKit; the generator is in `ios/Tools/CenitFiguras`. · Dibujadas por código con SceneKit; el generador está en `ios/Tools/CenitFiguras`. |
| Mannequin clips and poses · Videos y posturas del muñeco | Rendered by the author with Blender from a [MPFB2 / MakeHuman](https://static.makehumancommunity.org/about/license.html) body (core assets are CC0). The render scripts are not included. · Dibujados por el autor con Blender a partir de un cuerpo de MPFB2 / MakeHuman (sus piezas base son CC0). Los guiones de dibujo no están incluidos. |
| Cover images · Portadas | Concept and direction by Fernando Iracheta Garcés; generated with ChatGPT image generation (gpt-image). AI-generated images. · Concepto y dirección de Fernando Iracheta Garcés; generadas con el generador de imágenes de ChatGPT (gpt-image). Son imágenes hechas con inteligencia artificial. |
| Screenshots in `docs/screens` · Capturas | Taken in the iOS Simulator, with example data. · Tomadas en el simulador, con datos de ejemplo. |
| App icon · Ícono | Drawn by code: `ios/scripts/icono/dibujar-icono.swift`. · Dibujado por código. |
| Film grain (`grano`) · Grano del fondo | Plain white noise made by code. · Ruido blanco hecho por código. |
| Symbols and typeface · Símbolos y letra | SF Symbols and the system font, by Apple; requested from the system, not included. · De Apple; se piden al sistema, no están incluidos. |

## Videos

Technique videos belong to OPEX Fitness, StrengthLog and PureGym. The app stores only their YouTube ids and titles, and plays them in
YouTube's embedded player. None of their videos or thumbnails is included here, and those channels do not sponsor or endorse this project.

Los videos de técnica son de OPEX Fitness, StrengthLog y PureGym. La app solo guarda su identificador y título de YouTube y los
reproduce en el reproductor de YouTube. Aquí no hay videos ni miniaturas de ellos, y esos canales no patrocinan ni respaldan el proyecto.

## Studies · Estudios

The studies behind the training programs are listed in [docs/STUDIES.md](docs/STUDIES.md); those behind the weight suggestions, in
[docs/motor/banco.md](docs/motor/banco.md). · Los estudios de los programas están en docs/STUDIES.md; los de las sugerencias de
peso, en docs/motor/banco.md.

Product, app and program names mentioned in the code belong to their owners and are used only to identify them. · Los nombres de
productos, apps y programas que menciona el código son de sus dueños y solo se usan para identificarlos.
