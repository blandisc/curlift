import SwiftUI

// Hoy v11 y Sistema v5: el encabezado de las pestañas y el avatar que abre Tú.

/// El encabezado de la raíz de cada pestaña (Entrenar, Biblioteca, Progreso y Tú): el título de 34 (`.screenTitle`, o el
/// logotipo vivo en Entrenar) a la izquierda y lo de la derecha (botones y el avatar), en una fila de 44 que empieza 12 pt
/// debajo del área segura. El título queda exactamente en el mismo lugar en las cuatro pestañas. Una línea secundaria
/// opcional (`.supporting`) va 2 pt debajo del título. Lo que sigue va a `CenitSpacing.headerGap` (24); `CenitTabScreen`
/// ya lo pone.
///
/// Anatomía: área segura → 12 → fila de 44 (título y botones) → 2 → subtítulo → 24 → primera sección. Título y
/// subtítulo llevan la sangría de 4 (`CenitSpacing.inline`), así quedan a 20 de la orilla, igual que los títulos de sección.
public struct CenitScreenHeader<Trailing: View>: View {
    private enum Title {
        case text(Text)
        case brand(weekday: Int, animates: Bool)
    }

    private let title: Title
    private let subtitle: Text?
    private let trailing: Trailing
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// Separación desde el área segura: 12.
    public static var topInset: CGFloat { CenitSpacing.s }
    /// Alto de la fila del título: 44.
    public static var rowHeight: CGFloat { CenitButtonHeight.compact }
    /// La separación de arriba de la raíz de una pestaña: en pantalla compacta (iPhone, Duo cerrado) `brandTop` (24),
    /// abierto `topInset` (12). Entrenar y Biblioteca usan esta misma, así la marca y el título quedan a la misma altura.
    public static func rootTop(_ sizeClass: UserInterfaceSizeClass?) -> CGFloat {
        sizeClass == .regular ? topInset : CenitSpacing.brandTop
    }
    /// Separación entre el encabezado y lo que sigue: `CenitSpacing.headerGap` (24).
    public static var gap: CGFloat { CenitSpacing.headerGap }
    /// El logotipo de la marca en el encabezado de Hoy.
    public static var brandSize: CGFloat { 34 }

    /// Un título de pantalla ("Entrenar", "Biblioteca", "Progreso").
    public init(_ title: Text, subtitle: Text? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = .text(title)
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    /// La marca: el logotipo vivo en lugar del título (Hoy).
    public init(brandWeekday weekday: Int, animates: Bool = true, subtitle: Text? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = .brand(weekday: weekday, animates: animates)
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            HStack(alignment: .center, spacing: CenitSpacing.item) {
                titleView
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: CenitSpacing.item) { trailing }
            }
            .frame(minHeight: Self.rowHeight)
            if let subtitle {
                subtitle
                    .cenitFont(.supporting, numeric: true)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, CenitSpacing.inline)
        .padding(.top, Self.rootTop(sizeClass))
    }

    @ViewBuilder
    private var titleView: some View {
        switch title {
        case .text(let text):
            text.cenitFont(.screenTitle).lineLimit(1).minimumScaleFactor(CenitShrink.tight)
        case .brand(let weekday, let animates):
            CenitLogo(weekday: weekday, animates: animates, size: Self.brandSize)
        }
    }
}

/// El encabezado de una pantalla empujada (Tu progreso, Historial, un músculo): el botón atrás redondo de 40 arriba (con lo
/// de la derecha opcional: buscar, editar, ···) y, debajo, el título de 34 (`.screenTitle`) con su subtítulo, igual que el
/// de una pestaña. El botón queda en la orilla (16); el título y el subtítulo llevan la sangría de 4, como en las raíces.
/// `CenitDetailScreen` lo pone arriba.
///
/// Anatomía: área segura → 12 → atrás de 40 (y lo de la derecha, a 8 entre sí) → 8 → título → 2 → subtítulo → 24 →
/// primera sección.
public struct CenitPushedHeader<Trailing: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    private let title: Text
    private let subtitle: Text?
    private let backLabel: Text
    private let onBack: () -> Void
    private let trailing: Trailing

    /// - Parameters:
    ///   - backLabel: lo que dice VoiceOver del botón ("Volver a Entrenar").
    ///   - trailing: los botones redondos de la derecha (`RoundIconButton`).
    public init(_ title: Text, subtitle: Text? = nil, backLabel: Text, onBack: @escaping () -> Void,
                @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.backLabel = backLabel
        self.onBack = onBack
        self.trailing = trailing()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            HStack(spacing: CenitSpacing.item) {
                RoundIconButton(backLabel, systemImage: "chevron.left", action: onBack)
                Spacer(minLength: 0)
                trailing
            }
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                title.cenitFont(.screenTitle).lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    .minimumScaleFactor(CenitShrink.tight).accessibilityAddTraits(.isHeader)
                if let subtitle {
                    subtitle
                        .cenitText(.supporting, numeric: true)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, CenitSpacing.inline)
        }
        .padding(.top, CenitScreenHeader<EmptyView>.topInset)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension CenitPushedHeader where Trailing == EmptyView {
    /// Solo el atrás, el título y el subtítulo.
    public init(_ title: Text, subtitle: Text? = nil, backLabel: Text, onBack: @escaping () -> Void) {
        self.init(title, subtitle: subtitle, backLabel: backLabel, onBack: onBack) { EmptyView() }
    }
}

/// El avatar: un círculo de 40 con la inicial, arriba a la derecha de cada pestaña. Abre Tú en una hoja.
public struct CenitAvatarButton: View {
    private let initial: String?
    private let image: Image?
    private let onStage: Bool
    private let action: () -> Void

    /// - Parameters:
    ///   - initial: la inicial del nombre del perfil. Nil o vacía: el icono de persona.
    ///   - image: la foto del perfil, si hay (manda sobre la inicial).
    ///   - onStage: sobre el escenario de Hoy, el relleno translúcido del escenario (blanco al 8 % en oscuro).
    public init(initial: String?, image: Image? = nil, onStage: Bool = false, action: @escaping () -> Void) {
        self.initial = initial
        self.image = image
        self.onStage = onStage
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Group {
                if let image {
                    image.resizable().scaledToFill()
                } else if let initial, !initial.isEmpty {
                    Text(verbatim: initial)
                        .cenitFont(.chip)
                        .foregroundStyle(CenitColor.label)
                } else {
                    Image(systemName: "person.fill")
                        .cenitIcon(.inButton)
                        .foregroundStyle(CenitColor.secondaryLabel)
                }
            }
            .frame(width: CenitButtonHeight.round, height: CenitButtonHeight.round)
            .background(onStage ? AnyShapeStyle(CenitColor.Stage.chip.color) : AnyShapeStyle(CenitFill()), in: Circle())
            .cenitClip(Circle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityLabel(Text("Tú", bundle: .module))
        .accessibilityHint(Text("Abre tu perfil, metas y ajustes", bundle: .module))
    }
}

/// La cabecera de una sección: el título de 22 (`.sectionTitle`) a la izquierda y, a la derecha, su destino en gris con ›
/// ("Progreso ›", "Todos ›") o un control (`trailing`). Debajo, una línea de apoyo opcional (`.supporting`, gris) a 2 pt.
/// Lleva la sangría de 4 (`CenitSpacing.inline`): el título queda a 20 de la orilla, alineado con el título de la pestaña.
/// Lo de la sección va a `CenitSpacing.group` (12). Con letra de accesibilidad lo de la derecha baja debajo del título.
///
/// Todo título de sección de una raíz usa esta cabecera; no se arma a mano con `Text(...).cenitFont(.title2)`.
public struct CenitSectionHeader<Trailing: View>: View {
    private let title: Text
    private let subtitle: Text?
    private let trailing: Trailing

    @Environment(\.dynamicTypeSize) private var typeSize

    /// Con un control a la derecha que no es un destino.
    public init(_ title: Text, subtitle: Text? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    public var body: some View {
        let large = typeSize.isAccessibilitySize
        let layout = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.inline))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            layout {
                title.cenitFont(.sectionTitle).accessibilityAddTraits(.isHeader)
                if Trailing.self != EmptyView.self {
                    if !large { Spacer(minLength: CenitSpacing.item) }
                    trailing
                }
            }
            if let subtitle {
                subtitle
                    .cenitText(.supporting)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        // Solo a la izquierda: lo que va a la derecha termina en la misma orilla que el contenido de abajo.
        .padding(.leading, CenitSpacing.inline)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension CenitSectionHeader where Trailing == EmptyView {
    /// Solo el título (y su línea de apoyo).
    public init(_ title: Text, subtitle: Text? = nil) {
        self.init(title, subtitle: subtitle) { EmptyView() }
    }
}

extension CenitSectionHeader where Trailing == CenitSectionDestination {
    /// Con su destino a la derecha ("Ver todas ›").
    /// - Parameter accessibilityLabel: lo que dice VoiceOver si el destino solo no se entiende ("Todos los récords").
    public init(_ title: Text, subtitle: Text? = nil, destination: Text, accessibilityLabel: Text? = nil,
                action: @escaping () -> Void = {}) {
        self.init(title, subtitle: subtitle) {
            CenitSectionDestination(destination, accessibilityLabel: accessibilityLabel, action: action)
        }
    }
}

/// El destino de una sección: 15 gris (`.supporting`) con ›, que se toca en 44 de alto sin empujar la cabecera.
public struct CenitSectionDestination: View {
    private let text: Text
    private let accessibilityLabel: Text?
    private let action: () -> Void

    public init(_ text: Text, accessibilityLabel: Text? = nil, action: @escaping () -> Void) {
        self.text = text
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View {
        let button = Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                text
                Image(systemName: "chevron.right")
                    .cenitIcon(.chevron)
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
            .cenitFont(.supporting)
            .foregroundStyle(CenitColor.secondaryLabel)
            // Se toca en 44 de alto sin empujar la cabecera.
            .padding(.vertical, CenitSpacing.s)
            .contentShape(Rectangle())
            .padding(.vertical, -CenitSpacing.s) // diseño: libre — agranda el toque a 44 sin mover la cabecera
        }
        .buttonStyle(.cenitPress)
        if let accessibilityLabel {
            button.accessibilityLabel(accessibilityLabel)
        } else {
            button
        }
    }
}

#Preview("Encabezados") {
    VStack(alignment: .leading, spacing: 0) {
        CenitScreenHeader(brandWeekday: 4) { CenitAvatarButton(initial: "F") {} }
        CenitScreenHeader(Text(verbatim: "Entrenar"), subtitle: Text(verbatim: "Semana del 26 de octubre al 1 de noviembre")) {
            RoundIconButton(Text(verbatim: "Nueva rutina"), systemImage: "plus") {}
            CenitAvatarButton(initial: "F") {}
        }
        CenitSectionHeader(Text(verbatim: "Récords recientes"), destination: Text(verbatim: "Todos"))
        CenitSectionHeader(Text(verbatim: "Series por semana"), subtitle: Text(verbatim: "Las últimas 12 semanas"))
    }
    .padding(.horizontal, CenitSpacing.screenMargin)
    .cenitTabPage()
}
