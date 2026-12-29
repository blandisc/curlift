import SwiftUI
import UniformTypeIdentifiers
import CenitCore
import CenitDesign

// Compartir como imagen. En el Fin y en la Sesión pasada, Compartir ofrece "Como texto" (el resumen de siempre) y "Como
// imagen" (la tarjeta 4:5 sobre la placa oscura, a 1080 × 1350).

/// La imagen que se manda, como PNG.
struct WorkoutShareImage: Transferable {
    let png: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.png }
            .suggestedFileName("Curlift.png")
    }
}

extension FinText {
    static func shareRecords(_ summary: WorkoutSummary, bodyweightIDs: Set<String>, pairIDs: Set<String>) -> [WorkoutShareCard.Record] {
        summary.highlights.map {
            WorkoutShareCard.Record(name: $0.name, value: FinRecordRow.mark($0, bodyweight: bodyweightIDs.contains($0.exerciseID), pair: pairIDs.contains($0.exerciseID)))
        }
    }

    /// "Hecho · 2 récords" o "Terminaste antes · lo hecho cuenta".
    static func headline(_ summary: WorkoutSummary) -> String {
        if summary.endedEarly { return String(localized: "Terminaste antes · lo hecho cuenta") }
        let count = summary.highlights.count
        return count == 0 ? String(localized: "Hecho") : String(localized: "Hecho · \(count) récords")
    }

    /// Lo que dice la tarjeta de compartir, en el idioma de la app: la fecha, la rutina, el titular, cuatro cifras
    /// (duración, lo levantado, series y pulso promedio) y los récords.
    static func shareCard(_ summary: WorkoutSummary, bodyweightIDs: Set<String> = [], pairIDs: Set<String> = []) -> WorkoutShareCard.Content {
        let date = summary.startedAt.formatted(.dateTime.weekday(.wide).day().month(.wide))
            .replacingOccurrences(of: ",", with: "").sentenceCased
        let minutes = Int((summary.duration / 60).rounded())
        // Menos de una tonelada va en kilos ("375 kg", no "0.4 t" ni "0.0 t").
        let lifted: WorkoutShareCard.Figure = WeightDisplay.unit == .pounds || summary.volume < 1000
            ? .init(value: MassText.wholeNumber(summary.volume), unit: MassText.symbol(), label: String(localized: "levantadas"))
            : .init(value: summary.tonnes.formatted(.number.precision(.fractionLength(1))), unit: String(localized: "t", comment: "Toneladas"),
                    label: String(localized: "levantadas"))
        var figures: [WorkoutShareCard.Figure] = [
            .init(value: minutes.formatted(), unit: String(localized: "min"), label: String(localized: "duración")),
            lifted,
            .init(value: summary.workingSetsDone.formatted(), label: String(localized: "series")),
        ]
        if let heartRate = summary.health?.averageHeartRate {
            figures.append(.init(value: FinView.figure(heartRate, mode: .justFinished), unit: String(localized: "lpm"),
                                 label: String(localized: "pulso promedio")))
        }
        let records = shareRecords(summary, bodyweightIDs: bodyweightIDs, pairIDs: pairIDs)
        // La imagen puede incluir el pulso. La vista previa hablada debe anunciar todo lo que se exporta.
        let metrics = figures.map { [$0.label, $0.value, $0.unit].compactMap { $0 }.joined(separator: " ") }
        let marks = records.prefix(WorkoutShareCard.maxRecords).map { "\($0.name) \($0.value)" }
        let title: String
        if records.count > WorkoutShareCard.maxRecords {
            title = summary.endedEarly
                ? String(localized: "Terminaste antes · \(WorkoutShareCard.maxRecords) de \(records.count) récords")
                : String(localized: "Hecho · \(WorkoutShareCard.maxRecords) de \(records.count) récords")
        } else {
            title = headline(summary)
        }
        let spoken = [date, summary.routineName, title] + metrics + marks
        return WorkoutShareCard.Content(
            date: date, brand: "Curlift", title: summary.routineName, headline: title, figures: figures, records: records,
            accessibilityLabel: spoken.joined(separator: ". "))
    }
}

/// La vista previa y el texto que sale de Cénit se componen con los mismos datos públicos.
struct WorkoutMessage {
    let name: String
    let date: String
    let duration: String
    let sets: String
    let volume: String
    let heading: String
    let metrics: String
    let records: [WorkoutShareCard.Record]
    let comparison: String?
    let recordsTitle = String(localized: "Récords")
    let signature = String(localized: "Hecho con Curlift")

    init(_ summary: WorkoutSummary, comparison: String? = nil,
         bodyweightIDs: Set<String> = [], pairIDs: Set<String> = []) {
        let day = summary.startedAt.formatted(.dateTime.weekday(.wide).day().month(.wide))
            .replacingOccurrences(of: ",", with: "")
        name = summary.routineName
        date = day.sentenceCased
        heading = String(localized: "\(summary.routineName) · \(day)", comment: "Compartir: rutina y fecha")
        let minutes = Int((summary.duration / 60).rounded())
        let lifted = summary.volume < 1000 ? MassText.whole(summary.volume) : MassText.volume(summary.volume)
        duration = String(localized: "\(minutes) min")
        sets = summary.workingSetsDone.formatted()
        volume = lifted
        metrics = String(localized: "\(minutes) min · \(summary.workingSetsDone) series · \(lifted)", comment: "Compartir: minutos, series y toneladas")
        records = FinText.shareRecords(summary, bodyweightIDs: bodyweightIDs, pairIDs: pairIDs)
        self.comparison = comparison.flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Sin referencia, la frase de Finalizar solo repite el volumen que ya muestran las cifras.
    static func comparison(_ phrase: String?, previous: Double?, current: Double) -> String? {
        guard let previous, previous > 0, current > 0 else { return nil }
        return phrase
    }

    var text: String {
        var blocks = [heading + "\n" + metrics]
        if !records.isEmpty {
            blocks.append(([recordsTitle] + records.map { "\($0.name) \($0.value)" }).joined(separator: "\n"))
        }
        if let comparison { blocks.append(comparison) }
        blocks.append(signature)
        return blocks.joined(separator: "\n\n")
    }
}

/// La hoja enseña solo el formato elegido. La acción del pie comparte esa misma vista previa.
struct ShareSessionSheet: View {
    let summary: WorkoutSummary
    var routineKey: String = ""
    var comparison: String? = nil
    var previousVolume: Double? = nil
    var bodyweightIDs: Set<String> = []
    var pairIDs: Set<String> = []

    @Environment(\.trainingType) private var type
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    private enum Format { case image, text }
    @State private var format = Format.image
    private struct ExportKey: Equatable {
        let content: WorkoutShareCard.Content
        let type: TrainingType
        let cover: String
    }
    @State private var failed: ExportKey?
    @State private var rendered: (key: ExportKey, image: UIImage, png: Data)?

    static func cover(name: String, type: TrainingType, key: String) -> String {
        RoutineArt.hero(theme: RoutineArt.theme(name: name, type: type), key: key)
    }

    var body: some View {
        let phrase = WorkoutMessage.comparison(comparison, previous: previousVolume, current: summary.volume)
        let payload = WorkoutMessage(summary, comparison: phrase, bodyweightIDs: bodyweightIDs, pairIDs: pairIDs)
        let content = FinText.shareCard(summary, bodyweightIDs: bodyweightIDs, pairIDs: pairIDs)
        let cover = Self.cover(name: summary.routineName, type: type, key: routineKey)
        let export = ExportKey(content: content, type: type, cover: cover)
        let artwork = Image(cover)
        CenitSheetScreen(Text("Compartir"), fit: .content, background: CenitColor.background) {
            VStack(spacing: CenitSpacing.group) {
                if typeSize.isAccessibilitySize {
                    ViewThatFits(in: .horizontal) {
                        formats(stacked: false)
                        formats(stacked: true)
                    }
                } else {
                    ReadableOptions(selection: $format, options: [
                        .init(.image, title: Text("Imagen")),
                        .init(.text, title: Text("Texto"))
                    ])
                }
                switch format {
                case .image:
                    if let rendered, rendered.key == export {
                        Image(uiImage: rendered.image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : WorkoutShareCard.size.width)
                            .clipShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
                            .cenitShadow(.activity)
                            .accessibilityLabel(Text(verbatim: content.accessibilityLabel))
                            .accessibilityIdentifier("compartir.tarjeta")
                    } else if failed == export {
                        Text("No se pudo preparar la imagen.").cenitText(.supporting)
                    } else {
                        ProgressView()
                            .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : WorkoutShareCard.size.width)
                            .aspectRatio(WorkoutShareCard.size.width / WorkoutShareCard.size.height, contentMode: .fit)
                    }
                case .text:
                    MessagePreview(payload: payload, artwork: artwork)
                }
            }
            .frame(maxWidth: .infinity)
        } footer: {
            Group {
                switch format {
                case .image:
                    if let rendered, rendered.key == export {
                        ShareLink(item: WorkoutShareImage(png: rendered.png),
                                  preview: SharePreview(Text(summary.routineName), image: Image(uiImage: rendered.image))) {
                            actionLabel(Text("Compartir imagen"))
                        }
                    } else if failed == export {
                        Button("Reintentar") { render(export, artwork: artwork) }
                    } else {
                        Button {} label: { actionLabel(Text("Compartir imagen")) }
                            .disabled(true)
                    }
                case .text:
                    ShareLink(item: payload.text) { actionLabel(Text("Compartir texto")) }
                }
            }
            .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
        }
        // Cada formato mide su propio contenido al volver. El PNG vive fuera de esa medición.
        .id(format)
        .task(id: export) {
            if rendered?.key != export { render(export, artwork: artwork) }
        }
    }

    private func formats(stacked: Bool) -> some View {
        let layout = stacked ? AnyLayout(VStackLayout(spacing: CenitSpacing.item))
                             : AnyLayout(HStackLayout(spacing: CenitSpacing.item))
        return layout {
            formatButton(.image, Text("Imagen"), stacked: stacked)
            formatButton(.text, Text("Texto"), stacked: stacked)
        }
    }

    private func formatButton(_ choice: Format, _ title: Text, stacked: Bool) -> some View {
        Button { format = choice } label: {
            title.fixedSize(horizontal: !stacked, vertical: true)
        }
        .buttonStyle(.cenitCapsule(choice == format ? .primary : .secondary, size: .compact, fullWidth: true))
        .accessibilityAddTraits(choice == format ? .isSelected : [])
    }

    private func actionLabel(_ title: Text) -> some View {
        ViewThatFits(in: .horizontal) {
            Label { title } icon: { Image(systemName: "square.and.arrow.up") }.fixedSize()
            title.fixedSize()
            Text("Compartir")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }

    private func render(_ export: ExportKey, artwork: Image) {
        guard let image = WorkoutShareCard.renderImage(export.content, type: export.type, artwork: artwork),
              let data = image.pngData() else {
            failed = export
            return
        }
        failed = nil
        rendered = (export, image, data)
    }

}

/// La portada y las marcas usan la misma jerarquía que Finalizar.
struct MessagePreview: View {
    let payload: WorkoutMessage
    let artwork: Image

    var body: some View {
        CenitCard(padding: false) {
            VStack(alignment: .leading, spacing: 0) {
                header
                VStack(alignment: .leading, spacing: CenitSpacing.group) {
                    ViewThatFits(in: .horizontal) {
                        statistics(stacked: false)
                        statistics(stacked: true)
                    }
                    if !payload.records.isEmpty {
                        CenitSeparator()
                        HStack(spacing: CenitSpacing.item) {
                            Image(systemName: "trophy.fill").cenitIcon(.inRow)
                            Text(verbatim: payload.recordsTitle).cenitFont(.supporting, weight: .semibold)
                        }
                        .foregroundStyle(CenitColor.Topic.record)
                        ViewThatFits(in: .horizontal) {
                            records(stacked: false)
                            records(stacked: true)
                        }
                    }
                    if let comparison = payload.comparison {
                        Text(verbatim: comparison).cenitText(.supporting)
                    }
                    CenitSeparator()
                    Text(verbatim: payload.signature).cenitText(.meta)
                }
                .padding(CenitSpacing.cardPadding)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .clipShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: payload.text))
        .accessibilityIdentifier("compartir.mensaje")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            Text(verbatim: payload.date).cenitFont(.meta, weight: .medium)
            Text(verbatim: payload.name).cenitFont(.sectionTitle)
        }
        .foregroundStyle(CenitColor.label)
        .padding(CenitSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            let base = CenitColor.Hero.scrim.color
            Color.clear
                .overlay { artwork.resizable().scaledToFill() }
                .cenitClipped()
                .overlay {
                    LinearGradient(colors: [base.opacity(CenitAlpha.scrim), base.opacity(CenitAlpha.soft)],
                                   startPoint: .leading, endPoint: .trailing)
                }
                .allowsHitTesting(false)
        }
        .environment(\.colorScheme, .dark)
    }

    private func statistics(stacked: Bool) -> some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.group))
                             : AnyLayout(HStackLayout(alignment: .top, spacing: CenitSpacing.group))
        return layout {
            metric(Text("Duración"), payload.duration, stacked: stacked)
            if !stacked { Spacer(minLength: 0) }
            metric(Text("Series"), payload.sets, stacked: stacked)
            if !stacked { Spacer(minLength: 0) }
            metric(Text("Volumen"), payload.volume, stacked: stacked)
        }
    }

    @ViewBuilder
    private func metric(_ label: Text, _ value: String, stacked: Bool) -> some View {
        let name = label.cenitText(.meta)
        let number = Text(verbatim: value).cenitFont(.cardTitle, weight: .semibold, numeric: true)
        if stacked {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    name.fixedSize()
                    Spacer(minLength: CenitSpacing.item)
                    number.fixedSize()
                }
                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                    name
                    number
                }
            }
        } else {
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                name
                number
            }.fixedSize()
        }
    }

    private func records(stacked: Bool) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            ForEach(Array(payload.records.enumerated()), id: \.offset) { _, record in
                let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.line))
                                     : AnyLayout(HStackLayout(spacing: CenitSpacing.item))
                layout {
                    Text(verbatim: record.name).fixedSize(horizontal: !stacked, vertical: true)
                    if !stacked { Spacer(minLength: 0) }
                    Text(verbatim: record.value).fontWeight(.semibold).monospacedDigit()
                        .fixedSize(horizontal: !stacked, vertical: true)
                }
                .cenitFont(.supporting)
            }
        }
    }
}
