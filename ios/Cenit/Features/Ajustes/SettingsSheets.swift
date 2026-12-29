import SwiftUI
import SwiftData
import UIKit
import HealthKit
import HealthKitUI
import CenitCore
import CenitDesign
import CenitMotion

// Las hojas de Ajustes. El diseño solo dibuja las filas: las hojas usan las piezas de hoja del sistema (cabecera, filas de
// opción, interruptores blanco y negro y el − y +), blanco o negro profundo y radio 38.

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
        CenitSheetScreen {
            SheetHeader(Text("Apple Salud"), subtitle: Text(status.value))
            Text(status.detail).cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
            if requestFailed {
                Label {
                    Text("No se pudo pedir el permiso desde Curlift. Ábrelo en Salud: tu perfil, Apps, Curlift.")
                } icon: {
                    Image(systemName: "exclamationmark.circle").accessibilityHidden(true)
                }
                .cenitFont(.meta)
                .foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
            }
            if status != .unavailable {
                // Lo que se lee y lo que se guarda, dicho igual que en la bienvenida.
                if let recovery { HealthRecoveryRow(model: recovery) { showsRecovery = true } }
                HealthPermissionList()
                HStack(spacing: CenitSpacing.item) {
                    // Negado: iOS ya no vuelve a mostrar la hoja; solo Salud lo cambia.
                    if status == .notConnected || status == .partial {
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
                        .buttonStyle(.cenitCapsule(.primary, size: .compact))
                    }
                    Button("Abrir Salud") { openURL(HealthStatus.healthAppURL) }
                        .buttonStyle(.cenitCapsule(status == .denied ? .primary : .secondary, size: .compact))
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
        CenitSheetScreen {
            SheetHeader(title, subtitle: status)
            detail.cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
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
        CenitSheetScreen {
            SheetHeader(Text("Apple Watch"), subtitle: Text(WatchStatus.current.value))
            Text(WatchStatus.current.detail).cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 0) {
                MonoToggle(Text("Contar reps"),
                           subtitle: Text("Primero compara callado; cuando acierta, te dice cuántas contó al marcar «Hecha»."),
                           isOn: binding(\.countsReps))
                if WatchStatus.current != .none {
                    DisclosureRow(Text("Qué cuenta y qué no")) { showsCounting = true }
                        .accessibilityIdentifier("ajustes.reloj.cuenta")
                }
            }
            MonoToggle(Text("Marcar las series solo"),
                       subtitle: Text("Tu reloj marca la serie al soltar la pesa. Puede equivocarse: lo más seguro es marcarlas tú con «Hecha»."),
                       isOn: binding(\.marksAlone))
            MonoToggle(Text("Grabar el movimiento"),
                       subtitle: Text("Guarda cómo se mueve tu muñeca en cada serie, con las reps que anotas. Sirve para revisar el conteo si la compartes."),
                       isOn: binding(\.recordsMotion))
            ShareRecordingsRows(archive: recordings)
            Text("El contador y la detección de series se entrenaron con RecoFit, datos abiertos de Microsoft (licencia CDLA-Permissive-2.0).")
                .cenitText(.meta).foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
        .sheet(isPresented: $showsCounting) { WatchCountingSheet() }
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
        CenitSheetScreen {
            SheetHeader(Text("Exportar"), subtitle: Text("\(workouts.count) sesiones en CSV"))
            Text("Abre el CSV en una hoja de cálculo o vuelve a leerlo en Importar plan con el formato de Strong. Usa tu unidad de peso. Para conservar también tus ajustes, crea un respaldo.")
                .cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
            if let file {
                ShareLink(item: file) { Text("Compartir CSV").frame(maxWidth: .infinity) }
                    .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
            } else if exportFailed {
                Text("No se pudo crear el CSV. Tus sesiones siguen guardadas.").cenitText(.meta)
                Button("Reintentar") { export() }
                    .buttonStyle(.cenitCapsule(.secondary, size: .compact))
            } else {
                ProgressView().frame(maxWidth: .infinity)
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
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Query(filter: #Predicate<Exercise> { $0.isHidden }, sort: \Exercise.name) private var hidden: [Exercise]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CenitSpacing.block) {
                ScreenHeader(title: Text("Ejercicios ocultos"),
                             subtitle: Text("No salen en la Biblioteca ni al buscar. Su historial se queda."), onBack: onBack)
                if hidden.isEmpty {
                    Text("No tienes ejercicios ocultos.")
                        .cenitFont(.bodyText).foregroundStyle(CenitColor.secondaryLabel)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(hidden) { exercise in
                            HStack(spacing: CenitSpacing.group) {
                                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                                    Text(exercise.localizedName).cenitFont(.bodyText)
                                    Text(exercise.muscle.localizedName).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Button("Mostrar") { LibraryActions.setHidden(false, key: exercise.key, context: context) }
                                    .buttonStyle(.cenitCapsule(.secondary, size: .filter))
                                    .accessibilityLabel(Text("Mostrar \(exercise.localizedName)"))
                            }
                            .cenitListRow()
                        }
                    }
                }
            }
            .padding(.horizontal, CenitSpacing.screenMargin)
            .padding(.horizontal, CenitSpacing.inline)
            .padding(.bottom, CenitSpacing.screenBottom)
            .frame(maxWidth: sizeClass == .regular ? TuView.regularWidth : .infinity, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .cenitScreenBackground()
        .foregroundStyle(CenitColor.label)
        .ownHeader()
    }
}
