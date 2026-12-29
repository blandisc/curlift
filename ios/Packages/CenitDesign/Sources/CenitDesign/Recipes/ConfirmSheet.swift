import SwiftUI

// La confirmación propia de Cénit (para reemplazar `confirmationDialog` y `alert` de descarte, que no llevan la letra ni el
// lenguaje de la app). Todavía no reemplaza los de la app: la migración lo hace pantalla por pantalla.

/// Una confirmación en hoja: el título ("¿Descartar la sesión?"), la frase que dice qué se pierde y dos botones a lo ancho:
/// el que confirma (en rojo si borra o descarta) y el que deja todo como estaba. Es un `CenitSheetScreen`, así que mide lo
/// que su contenido.
///
/// ```swift
/// .cenitConfirm(isPresented: $discarding, title: Text("¿Descartar la sesión?"),
///               message: Text("Se borran las 12 series de hoy. No se puede deshacer."),
///               confirm: Text("Descartar"), cancel: Text("Seguir entrenando")) { model.discard() }
/// ```
public struct CenitConfirmSheet: View {
    public enum Role: Sendable {
        /// Borra o descarta: el botón que confirma va en rojo sobre gris (`CapsuleButtonRole.destructive`).
        case destructive
        /// Una decisión que no borra nada: el que confirma es el principal (negro en claro).
        case normal
    }

    private let title: Text
    private let message: Text?
    private let confirm: Text
    private let cancel: Text
    private let role: Role
    private let onConfirm: () -> Void
    private let onCancel: (() -> Void)?
    private let inPlace: Bool

    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// La columna de la hora (Duo cerrado): la hoja es baja y no la toca, así que los botones van centrados.
    @State private var side: CGFloat = 0

    /// El alto con el que la galería la muestra fuera de una hoja.
    static let galleryHeight: CGFloat = 300

    /// - Parameters:
    ///   - cancel: lo que deja todo igual, dicho como acción ("Seguir entrenando", no solo "Cancelar").
    ///   - onCancel: además de cerrar la hoja. Sin él, solo se cierra.
    ///   - inPlace: la confirmación ocupa el lugar de otra hoja (Salir de la sesión → ¿Descartar?): los botones no la
    ///     cierran; `onConfirm` y `onCancel` deciden (cancelar vuelve a lo de antes).
    public init(title: Text, message: Text? = nil, confirm: Text, cancel: Text, role: Role = .destructive, inPlace: Bool = false,
                onConfirm: @escaping () -> Void, onCancel: (() -> Void)? = nil) {
        self.title = title
        self.message = message
        self.confirm = confirm
        self.cancel = cancel
        self.role = role
        self.onConfirm = onConfirm
        self.onCancel = onCancel
        self.inPlace = inPlace
    }

    public var body: some View {
        CenitSheetScreen(title, subtitle: message) {
            EmptyView()
        } footer: {
            CapsuleButton(role == .destructive ? .destructive : .primary, fullWidth: true) {
                if !inPlace { dismiss() }
                onConfirm()
            } label: { confirm }
            CapsuleButton(.secondary, fullWidth: true) {
                if !inPlace { dismiss() }
                onCancel?()
            } label: { cancel }
        }
        .ignoresSafeArea(.container, edges: sizeClass == .compact && side > 0 ? .horizontal : [])
        .background {
            Color.clear.onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.trailing } action: { side = $0 }
        }
    }
}

extension View {
    /// Presenta una `CenitConfirmSheet` en lugar de `confirmationDialog` o `alert`.
    public func cenitConfirm(isPresented: Binding<Bool>, title: Text, message: Text? = nil, confirm: Text, cancel: Text,
                             role: CenitConfirmSheet.Role = .destructive, onConfirm: @escaping () -> Void) -> some View {
        sheet(isPresented: isPresented) {
            CenitConfirmSheet(title: title, message: message, confirm: confirm, cancel: cancel, role: role,
                              onConfirm: onConfirm)
        }
    }
}

#Preview("Confirmación") {
    Color.clear.sheet(isPresented: .constant(true)) {
        CenitConfirmSheet(title: Text(verbatim: "¿Descartar la sesión?"),
                          message: Text(verbatim: "Se borran las 12 series de hoy. No se puede deshacer."),
                          confirm: Text(verbatim: "Descartar"), cancel: Text(verbatim: "Seguir entrenando")) {}
    }
}
