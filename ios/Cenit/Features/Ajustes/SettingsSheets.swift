import SwiftUI
import SwiftData
import UIKit
import HealthKit
import HealthKitUI
import CenitCore
import CenitDesign
import CenitMotion

/// Conserva las alturas y el gesto del sistema. La columna usa los márgenes del mosaico de Ajustes.
struct SettingsDetailSheet<Content: View, Footer: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: Text
    let content: Content
    let footer: Footer
    let showsFooter: Bool
    let closeDisabled: Bool
    let large: Bool

    init(_ title: Text, showsFooter: Bool = true, closeDisabled: Bool = false, large: Bool = false,
         @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer = { EmptyView() }) {
        self.title = title
        self.showsFooter = showsFooter
        self.closeDisabled = closeDisabled
        self.large = large
        self.content = content()
        self.footer = footer()
    }

    var body: some View {
        CenitSheetScreen(title, fit: large ? .large : .content, background: CenitColor.background, showsFooter: showsFooter,
                         topInset: HoyStageLayer.handleRoom, horizontalMargin: CenitSpacing.screenMargin,
                         pinned: true, gap: MosaicMetrics.gap) {
            HoySheetClose { dismiss() }
                .disabled(closeDisabled)
                .offset(x: CenitButtonHeight.touchInset(CenitButtonHeight.roundInRow))
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .accessibilityIdentifier("ajustes.hoja.cerrar")
        } content: {
            VStack(alignment: .leading, spacing: MosaicMetrics.gap) { content }
        } footer: { footer }
        .interactiveDismissDisabled(closeDisabled)
    }
}

extension View {
    /// Lo que se lee antes de un botón, o de otro tema dentro de la misma tarjeta, respira el doble que dos renglones seguidos.
    func settingsDetailBreak() -> some View { padding(.top, CenitSpacing.item) }
}

struct SettingsDetailCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) { content }
            .mosaicCard()
    }
}

/// Apple Salud (desde Tú y desde Ajustes): su estado real, pedir permiso otra vez y abrir Salud.
struct HealthSheet: View {
    @Environment(\.healthAuthorizer) private var authorizer
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    @Environment(\.modelContext) private var context
    @State private var status = HealthStatus.current
    /// Los entrenamientos que faltan en Salud. Se cuentan aquí y no en su renglón, que empieza vacío.
    @State private var recovery: HealthRecoveryModel?
    @State private var showsRecovery = false
    /// "Pedir permiso" no abrió la hoja del sistema (o se negó): se dice qué hacer en lugar de no hacer nada.
    @State private var requestFailed = false
    /// Pide el permiso desde esta hoja (`healthDataAccessRequest`): con `requestAuthorization` iOS lo presenta desde la
    /// pantalla de abajo, que ya tiene esta hoja encima, y no aparece.
    @State private var healthRequest = false
    private static let store = HKHealthStore()

    init(recovery: HealthRecoveryModel? = nil, showsRecovery: Bool = false) {
        _recovery = State(initialValue: recovery)
        _showsRecovery = State(initialValue: showsRecovery)
    }

    var body: some View {
        SettingsDetailSheet(Text("Apple Salud")) {
            SettingsDetailCard {
                Text(status.value).cenitText(.rowTitle)
                Text(status.detail).cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
                if requestFailed && status.canRequestAccess {
                    Label {
                        Text("No se pudo pedir el permiso desde Curlift. Ábrelo en Salud: tu perfil, Apps, Curlift.")
                    } icon: {
                        Image(systemName: "exclamationmark.circle").accessibilityHidden(true)
                    }
                    .cenitFont(.meta)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
                }
                if status != .unavailable, let recovery { HealthRecoveryRow(model: recovery) { showsRecovery = true } }
            }
            if status != .unavailable {
                // Lo que se lee y lo que se guarda, dicho igual que en la bienvenida.
                HealthPermissionList()
                SettingsDetailCard {
                    // Negado: iOS ya no vuelve a mostrar la hoja; solo Salud lo cambia.
                    if status.canRequestAccess {
                        Button {
                            if HealthServices.mode == .healthKit {
                                healthRequest.toggle()
                            } else {
                                Task {
                                    let completed = await authorizer.requestAuthorization()
                                    status = HealthStatus.current
                                    requestFailed = !completed || status == .denied
                                }
                            }
                        } label: {
                            status == .partial ? Text("Dar lo que falta") : Text("Conectar Apple Salud")
                        }
                        .buttonStyle(.cenitCapsule(.primary, size: .compact, fullWidth: true, wraps: true))
                    }
                    Button("Abrir Salud") { openURL(HealthStatus.healthAppURL) }
                        .buttonStyle(.cenitCapsule(status == .denied ? .primary : .secondary, size: .compact, fullWidth: true, wraps: true))
                }
            }
        }
        .sheet(isPresented: $showsRecovery, onDismiss: { recovery?.forgetResult() }) {
            if let recovery { HealthRecoverySheet(model: recovery) }
        }
        .onAppear { status = HealthStatus.current }
        .task(id: status) {
            if recovery == nil, HealthServices.store != nil { recovery = HealthRecoveryModel(context: context) }
            await recovery?.load()
        }
        // Al volver de Salud o de Configuración, lo que se cambió allá.
        .onChange(of: phase) {
            guard phase == .active else { return }
            status = HealthStatus.current
            requestFailed = false
            Task { await recovery?.load() }
        }
        .healthDataAccessRequest(store: Self.store, shareTypes: HealthKitAuthorizer.shareTypes,
                                 readTypes: HealthKitAuthorizer.readTypes, trigger: healthRequest) { result in
            let failed = if case .failure = result { true } else { false }
            Task { @MainActor in
                status = HealthStatus.current
                requestFailed = failed || status == .denied
            }
        }
    }
}

/// Una hoja que solo informa: el estado y qué pasa.
struct InfoSheet: View {
    let title: Text
    let status: Text
    let detail: Text

    var body: some View {
        SettingsDetailSheet(title) {
            SettingsDetailCard {
                status.cenitText(.rowTitle)
                detail.cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Apple Watch: cómo está y lo que hace el reloj. Los dos interruptores vivían en los controles de la sesión del reloj;
/// ahora se eligen aquí y bajan al reloj con la rutina.
struct WatchSheet: View {
    private let recordings: MotionRecordingArchive
    @State private var options: WatchOptions
    @State private var showsCounting = false

    init(recordings: MotionRecordingArchive = WatchLink.recordings) {
        self.recordings = recordings
        _options = State(initialValue: WatchOptions.stored())
    }

    var body: some View {
        SettingsDetailSheet(Text("Apple Watch")) {
            SettingsDetailCard {
                Text(WatchStatus.current.value).cenitText(.rowTitle)
                Text(WatchStatus.current.detail).cenitText(.supporting)
                    .fixedSize(horizontal: false, vertical: true)
            }
            SettingsDetailCard {
                option(Text("Contar reps"), Text("Primero compara tus reps. Cuando acierta, muestra el conteo al tocar «Hecha»."), \.countsReps)
                if WatchStatus.current != .none {
                    CenitSeparator().settingsDetailBreak()
                    DisclosureRow(Text("Qué cuenta y qué no")) { showsCounting = true }
                        .accessibilityIdentifier("ajustes.reloj.cuenta")
                }
            }
            SettingsDetailCard {
                option(Text("Marcar las series solo"), Text("El reloj marca la serie al soltar la pesa. Puede equivocarse."), \.marksAlone)
            }
            SettingsDetailCard {
                option(Text("Grabar el movimiento"), Text("Guarda el movimiento de tu muñeca y tus reps para revisar el conteo."), \.recordsMotion)
                ShareRecordingsRows(archive: recordings)
            }
            SettingsDetailCard {
                Text("El contador y la detección de series se entrenaron con RecoFit, datos abiertos de Microsoft (licencia CDLA-Permissive-2.0).")
                    .cenitText(.meta).foregroundStyle(CenitColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .sheet(isPresented: $showsCounting) { WatchCountingSheet() }
    }

    @ViewBuilder
    private func option(_ title: Text, _ detail: Text, _ key: WritableKeyPath<WatchOptions, Bool>) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Toggle(isOn: binding(key)) {
                title.cenitText(.rowTitle).fixedSize(horizontal: false, vertical: true)
            }
            .toggleStyle(.switch)
            .tint(Color.accentColor)
            .frame(minHeight: CenitButtonHeight.minTapTarget)
            detail.cenitText(.meta).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func binding(_ key: WritableKeyPath<WatchOptions, Bool>) -> Binding<Bool> {
        Binding(get: { options[keyPath: key] }, set: { on in
            options[keyPath: key] = on
            options.store()
            WatchLink.shared.sendPlan()
        })
    }
}

/// Exportar: el CSV de todas tus series, para compartir.
struct ExportSheet: View {
    @Environment(AppModel.self) private var app
    @Query(filter: #Predicate<Workout> { $0.endedAt != nil }) private var workouts: [Workout]
    @State private var file: URL?
    @State private var exportFailed = false

    var body: some View {
        SettingsDetailSheet(Text("Exportar")) {
            SettingsDetailCard {
                Text("\(workouts.count) sesiones en CSV").cenitText(.rowTitle)
                Text("Abre el CSV en una hoja de cálculo o vuelve a leerlo en Importar plan con el formato de Strong. Usa tu unidad de peso. Para conservar también tus ajustes, crea un respaldo.")
                    .cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
                if workouts.isEmpty {
                    Text("Aún no hay sesiones terminadas. El CSV solo incluye los encabezados.").cenitText(.supporting)
                }
                if let file {
                    ShareLink(item: file) { Text("Compartir CSV").frame(maxWidth: .infinity) }
                        .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
                        .settingsDetailBreak()
                } else if exportFailed {
                    Text("No se pudo crear el CSV. Tus sesiones siguen guardadas.").cenitText(.meta)
                    Button("Reintentar") { export() }
                        .buttonStyle(.cenitCapsule(.secondary, size: .compact, wraps: true))
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }
            }
        }
        .task { export() }
    }

    private func export() {
        do {
            file = try DataExport.file(workouts, now: app.now)
            exportFailed = false
        } catch {
            exportFailed = true
        }
    }
}

/// Ejercicios ocultos de la Biblioteca: los que ocultaste, con "Mostrar" para devolverlos.
struct HiddenExercisesView: View {
    var onBack: () -> Void

    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Exercise> { $0.isHidden }, sort: \Exercise.name) private var hidden: [Exercise]

    var body: some View {
        CenitDetailScreen(Text("Ejercicios ocultos"),
                          subtitle: Text("No salen en la Biblioteca ni al buscar. Su historial se queda."),
                          backLabel: Text("Atrás"), onBack: onBack) {
            if hidden.isEmpty {
                Text("No tienes ejercicios ocultos.")
                    .cenitFont(.bodyText).foregroundStyle(CenitColor.secondaryLabel)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(hidden) { exercise in
                        CenitAdaptiveRow(spacing: CenitSpacing.group) {
                            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                                Text(exercise.localizedName).cenitFont(.bodyText)
                                Text(exercise.muscle.localizedName).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Button("Mostrar") { LibraryActions.setHidden(false, key: exercise.key, context: context) }
                                .buttonStyle(.cenitCapsule(.secondary, size: .filter, wraps: true))
                                .accessibilityLabel(Text("Mostrar \(exercise.localizedName)"))
                        }
                        .cenitListRow()
                    }
                }
            }
        }
        .ownHeader()
    }
}
