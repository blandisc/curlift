<p align="center">
  <img src="ios/Cenit/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="112" alt="Curlift app icon">
</p>

<h1 align="center">Curlift</h1>

<p align="center">English · <a href="README.es.md">Español</a></p>

Curlift is a strength training app for iPhone with an Apple Watch companion, written in SwiftUI. You pick a routine, log weight and
reps set by set, rest by time or by heart rate, and get a suggested weight for the next set with the reason behind it.

It is in active development and not on the App Store yet. The interface is in Spanish and English; code comments and the documents in
`docs` are in Spanish.

<p align="center">
  <img src="docs/screens/en-log-set.jpg" height="360" alt="Logging a set: leg press, 175 pounds by 10, with a mannequin showing the movement">
  <img src="docs/screens/en-rest.jpg" height="360" alt="Rest timer with 19 seconds left, also shown on an Apple Watch">
  <img src="docs/screens/en-add-weight.jpg" height="360" alt="When to add weight: from 175 to 185 pounds after reaching 12 reps">
  <img src="docs/screens/en-records.jpg" height="360" alt="A new record of 195 pounds marked on a chart">
</p>
<p align="center"><sub>Simulator screenshots of the introduction, with example numbers.</sub></p>

<p align="center">
  <img src="ios/Packages/CenitActivity/Tests/CenitActivityTests/__Snapshots__/ActivitySnapshotTests/english-_.pulso-en.png" height="220" alt="Live Activity while resting by heart rate: 118 bpm, goal 112">
</p>
<p align="center"><sub>Live Activity on the lock screen and in the Dynamic Island, a reference image from this repository's snapshot tests, with sample data.</sub></p>

## What it does

- **Starts you off**: a short introduction with a mannequin, then 35 programs grouped by what you need, or your own routines. Each program
  says who it is for and links the [studies](docs/STUDIES.md) behind its choices. The programs themselves have not been tested in a study.
- **Shows how to do it**: written instructions and a drawn figure for 534 exercises, mannequin clips for some of them, and YouTube
  technique videos.
- **Suggests the next weight** from your history. The rules are plain code, not a chatbot, and they are [measured against simulated
  lifters](docs/motor/banco.md). That shows the rules behave well; it does not prove that a real person gets stronger.
- **Times your rest** by the clock or until your heart rate drops.
- **Handles real sessions**: warm-ups, supersets, drop sets, timed and one-side sets, in any order, with undo.
- **Shows progress**: records, strength trend, weekly sets and training by muscle.
- **Imports plans** from text and CSV files, and shares a routine as a file.
- **Takes notes** on routines and exercises, and explains itself in «How to use Curlift» and «What's New».
- **Runs on the watch**, including a routine it already downloaded when the iPhone is away. In some exercises the watch also counts reps: it
  compares its count with yours in silence, and only after matching enough times does it propose a number for you to confirm.

Curlift is a training log. It does not give medical advice.

## Your data

Training data is stored on the device. With your permission, the app reads from and writes to Apple Health. In this version, iCloud sync
and the connector to external AI models (your own API key) are switched off. The app goes online for the technique videos, which YouTube serves.

The app also has the screens and code to connect Claude or ChatGPT, so you can ask about your training or receive suggested changes that
wait for your approval. It needs an online service whose code and address are **not** in this repository, so when you build this copy the
option does not appear. Where it is enabled it is opt-in: you pick the permissions, an encrypted copy of what you allow is kept online
and the company behind the assistant receives what it looks up. The copy may include workout times and durations from Health. It excludes
heart rate, calories, body weight, effort, notes and photos.

## Build it

You need a Mac with Xcode 27 and its iOS and watchOS simulators. The app runs on iOS 26 and watchOS 26 or later.

1. Open `ios/Cenit.xcodeproj` and let Xcode download the test packages.
2. Pick the **Cenit** scheme and an iPhone simulator, and run. No Apple developer account is needed for the simulator.

From the command line:

```sh
xcodebuild -project ios/Cenit.xcodeproj -scheme Cenit -destination 'generic/platform=iOS Simulator' build
```

To run it on your own iPhone, choose your team on each target and change the `com.cenit.app` identifiers to yours, including the
watch's companion identifier, the keychain groups and `cenitWatchBundle` in `HealthStore.swift`. `ios/project.yml` is the source of the project;
if you edit it, regenerate with [XcodeGen](https://github.com/yonaskolb/XcodeGen): `cd ios && xcodegen generate`.

## Run the tests

The fastest ones need no simulator:

```sh
cd ios/Packages/CenitCore && swift test     # also CenitMotion, CenitImport, CenitTools, CenitInsights and CenitConnect
```

The app tests, in a simulator (use the name of one you have; `xcrun simctl list devices available` lists them):

```sh
ios/scripts/compilar-pruebas.sh Cenit /tmp/curlift-build
xcodebuild test-without-building -project ios/Cenit.xcodeproj -scheme Cenit -derivedDataPath /tmp/curlift-build \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -parallel-testing-enabled NO
```

Build with the script or from Xcode: the tests need local signing, and `CODE_SIGNING_ALLOWED=NO` makes the Keychain and Health tests fail.
The snapshot images were recorded on an iPhone 17 Pro with iOS 27; other versions draw slightly different pixels. The three images of the full gallery
(`GallerySnapshotTests`) are not included: the first run records them and fails, and the next one compares against them. `python3
ios/scripts/design-lint.py` checks the design rules.

The design system has its own tests, which need a simulator:

```sh
cd ios/Packages/CenitDesign && xcodebuild test -scheme CenitDesign -testLanguage es -testRegion MX \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

"Help and feedback" writes to `support@example.com`, a placeholder: set `CenitSupportEmail` in `ios/project.yml` and
`ios/Cenit/Info.plist` before using it.

## Find your way around

| Folder | What is inside |
| --- | --- |
| `ios/Cenit` | iPhone app: `Features` (screens), `Data` (SwiftData), `Domain` (Health, watch link) |
| `ios/CenitWatch`, `ios/CenitWatchWidgets` | Apple Watch app and its complications |
| `ios/CenitWidgets` | Widgets and Live Activity |
| `ios/Packages/CenitCore` | Sessions, rest, progression and records, with no interface code |
| `ios/Packages/CenitMotion` | Set detection and rep counting from wrist motion |
| `ios/Packages/CenitDesign`, `CenitActivity` | Design system, exercise figures, Live Activity views |
| `ios/Packages/CenitImport`, `CenitTools`, `CenitInsights`, `CenitConnect` | Plan import, structured actions for assistants, on-device text, connections with outside AI |
| `ios/Tools` | Generator of the exercise figures and scripts for the motion data |

The app used to be called Cénit, so folders, targets and identifiers (`CenitCore`, `com.cenit.app`, `cenit://`) still say `Cenit`. Some comments and tools mention design notes and
scripts that are not published here.

This repository is a copy made for each version. The work happens elsewhere, so pull requests cannot be merged here.

## License and credits

Copyright © 2026 Fernando Iracheta Garcés. The code is available for noncommercial use under the [PolyForm Noncommercial License
1.0.0](LICENSE.md). The name, the icon and the cover images are not included; see [NOTICE.md](NOTICE.md).

Data sets, images, videos and packages: [CREDITS.md](CREDITS.md). Studies: [docs/STUDIES.md](docs/STUDIES.md).
