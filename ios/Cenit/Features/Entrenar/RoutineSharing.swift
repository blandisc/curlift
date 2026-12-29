import SwiftUI
import UniformTypeIdentifiers
import CenitCore
import CenitDesign
import CenitImport

/// CR: pasar una rutina a alguien más. Sale como archivo «Empuje.cenit», que en el otro iPhone se abre de un toque. La
/// terminación se quedó al cambiar el nombre a Curlift: así la abre también una versión de antes.
extension UTType {
    static let cenitRoutine = UTType(exportedAs: SharedRoutine.typeIdentifier)
}

extension SharedRoutine {
    @MainActor
    init(_ routine: Routine) {
        self.init(name: routine.localizedName, type: ImportedTrainingType(rawValue: routine.trainingType.rawValue) ?? .full,
                  items: routine.sortedItems.compactMap { item in
                      guard let exercise = item.exercise else { return nil }
                      var rest: Int?
                      if case .fixed(let seconds) = exercise.restSetting { rest = seconds }
                      return Item(key: exercise.isCustom ? nil : exercise.key, name: exercise.localizedName,
                                  sets: item.sortedSets.map {
                                      let spec = $0.spec
                                      return Set(kind: spec.kind, side: spec.side, reps: spec.reps, seconds: spec.seconds, rpe: spec.targetRPE)
                                  },
                                  minReps: item.repRange?.lowerBound, maxReps: item.repRange?.upperBound, rest: rest,
                                  superset: item.supersetGroup, progression: Self.declared(item.progression))
                  })
    }

    /// Las que dependen de tu fuerza (porcentaje, reserva) no viajan: quien la recibe elige la suya.
    private static func declared(_ rule: ProgressionRule?) -> DeclaredProgression? {
        switch rule {
        case .linear(let increment, _, _): DeclaredProgression(kind: .linear, incrementKg: increment)
        case .doubleProgression(_, _, let increment): DeclaredProgression(kind: .double, incrementKg: increment)
        default: nil
        }
    }

    /// Sin series no hay qué pasar.
    var canShare: Bool { !items.isEmpty && items.allSatisfy { !$0.sets.isEmpty } }

    var fileName: String {
        let safe = name.components(separatedBy: CharacterSet(charactersIn: "/\\:").union(.controlCharacters)).joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(safe.isEmpty ? "Curlift" : safe).\(Self.fileExtension)"
    }
}

/// Lo que recibe la hoja de compartir.
struct SharedRoutineFile: Transferable {
    let routine: SharedRoutine

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .cenitRoutine) { try $0.routine.data() }
            .suggestedFileName { $0.routine.fileName }
    }
}

/// Una rutina que llegó de fuera y espera revisión.
struct IncomingRoutine: Identifiable {
    let id = UUID()
    let plan: ImportedPlan

    /// Lee el archivo y borra la copia que deja el sistema en el buzón de la app.
    static func read(_ url: URL) throws(SharedRoutine.ReadError) -> IncomingRoutine {
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped { url.stopAccessingSecurityScopedResource() }
            if url.deletingLastPathComponent().lastPathComponent == "Inbox" { try? FileManager.default.removeItem(at: url) }
        }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
        guard size <= SharedRoutine.maxBytes, let data = try? Data(contentsOf: url) else { throw .unreadable }
        return IncomingRoutine(plan: try SharedRoutine.read(data).plan)
    }
}
