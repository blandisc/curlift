import SwiftUI
import CenitDesign

/// El aviso de "No se pudo guardar": la cápsula de aviso de la app (`UndoToast` con su botón aparte) arriba de la pantalla.
/// Permanece hasta que se guarda o se reconoce un error sin reintento.
struct SaveProblemNoticeModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showingDetail = false
    @State private var showingBackup = false

    func body(content: Content) -> some View {
        let problems = SaveProblems.current
        content.safeAreaInset(edge: .top, spacing: 0) {
            if let notice = problems.notice {
                UndoToast(Text("No se pudo guardar tu último cambio."),
                          actionTitle: Text("Revisar"), prominentAction: true) {
                    showingDetail = true
                }
                .padding(.horizontal, CenitSpacing.screenMargin)
                .padding(.top, CenitSpacing.item)
                .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                .task(id: notice.id) {
                    AccessibilityNotification.Announcement(String(localized: "No se pudo guardar tu último cambio.")).post()
                }
                .sheet(isPresented: $showingDetail) {
                    CenitSheetScreen {
                        SheetHeader(Text("No se pudo guardar tu último cambio."))
                        Text("Evita cerrar Curlift. Puedes crear una copia de los datos que se puedan leer antes de volver a intentarlo.")
                            .cenitText(.supporting)
                        DisclosureGroup("Detalle técnico") {
                            Text(verbatim: problems.diagnostic).cenitText(.meta)
                        }
                        Button("Crear respaldo") { showingBackup = true }
                            .buttonStyle(.cenitCapsule(.secondary, size: .compact))
                        if problems.canRetry {
                            CapsuleButton(.primary, fullWidth: true) {
                                if problems.retry() { showingDetail = false }
                            } label: { Text("Reintentar") }
                            if notice.failures > 1 {
                                Text("El cambio sigue pendiente.").cenitText(.meta)
                            }
                        } else {
                            Button("Entendido") {
                                showingDetail = false
                                problems.dismiss()
                            }
                            .buttonStyle(.cenitCapsule(.secondary, size: .compact))
                        }
                    }
                    .sheet(isPresented: $showingBackup) { BackupSheet(allowRestore: false) }
                }
            }
        }
        .animation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion), value: problems.notice?.id)
        #if DEBUG
        .task {
            guard LaunchFlags.string("cenitGuardado") == "falla", problems.notice == nil else { return }
            try? await Task.sleep(for: .milliseconds(600))
            problems.showDemoNotice()
        }
        #endif
    }
}

extension View {
    /// El aviso de guardado fallido sobre esta pantalla (la raíz, la sesión y Tú: cada una se presenta aparte).
    func saveProblemNotice() -> some View { modifier(SaveProblemNoticeModifier()) }
}
