import SwiftUI

/// La letra de Cénit: una sola familia (SF Pro, y SF Pro Rounded para los números), en la escala de iOS. Todos los estilos
/// respetan Dynamic Type.
///
/// **Las pantallas piden un rol**, nunca un tamaño: `.cenitText(.meta)`, no `.cenitFont(.footnote)`. Cada rol trae su
/// tamaño, peso, espaciado, si sus dígitos son de ancho fijo o redondeados y su color por defecto. La tabla completa está
/// aquí, y la guardia (`DesignLintTests`) no deja usar los estilos crudos fuera de
/// `CenitDesign/Tokens`.
///
/// Los casos crudos (`largeTitle` … `caption`, `number`) quedan para el paquete y para lo que aún no se migra; cada uno
/// tiene su rol equivalente en la tabla de mapeo del documento.
public enum CenitTextStyle: String, CaseIterable, Sendable {
    // MARK: Roles de texto

    /// 34 negrita (Large Title). El título de cada pestaña y de una pantalla empujada (`CenitScreenHeader`,
    /// `CenitPushedHeader`).
    case screenTitle
    /// 28 seminegrita (Title 1). El título grande de una tarjeta héroe o de la placa: el ejercicio en curso, la rutina de
    /// hoy, el nombre de un programa en su portada. En seminegrita desde D2-B: la negrita es del título más grande de la
    /// pantalla.
    case displayTitle
    /// 22 seminegrita (Title 2). Título de sección (`CenitSectionHeader`) y título de hoja (`CenitSheetScreen`). En
    /// seminegrita desde D2-B.
    case sectionTitle
    /// 20 seminegrita (Title 3). El título de una tarjeta.
    case cardTitle
    /// 17 seminegrita (Headline). El título de una fila o tarjeta con dos líneas ("Pecho" sobre "14 ejercicios").
    case rowTitle
    /// 17 normal (Body). Texto de lectura, el título de una fila simple, el buscador.
    case bodyText
    /// 15 normal (Subheadline), gris. El subtítulo de un encabezado, la línea bajo un título, el destino de una sección y
    /// las frases que explican un número.
    case supporting
    /// 13 normal (Footnote), gris. La etiqueta sobre un dato ("Tu fuerza"), el segundo renglón de una fila, conteos.
    case meta
    /// 12 normal (Caption), gris. Las etiquetas de una gráfica (días, meses, valores sobre una barra).
    case chartLabel
    /// 12 normal (Caption), gris. La leyenda mínima: leyendas de gráfica, marcas sobre una imagen. Nada más chico que 12
    /// (era 11).
    case legend
    /// 17 seminegrita (Headline), dígitos de ancho fijo. El texto de un botón principal (`CapsuleButton` .primary y .session).
    case button
    /// 15 seminegrita (Subheadline), dígitos de ancho fijo. El texto de un filtro, chip, segmento o botón compacto.
    case chip

    // MARK: Roles de número (SF Pro Rounded, dígitos de ancho fijo)

    /// 48 negrita redondeada. El número protagonista de una pantalla empujada: tu peso en Cuerpo, la semana de tu programa
    /// (había tres tamaños para lo mismo). Uno por pantalla.
    case stageNumber
    /// 34 negrita redondeada. El número héroe de una tarjeta o una sección ("+19%", "211").
    case heroNumber
    /// 28 negrita redondeada. El número de un dato en una tarjeta chica ("8" semanas, "3" récords, las cifras de Tú).
    case dataNumber
    /// 17 seminegrita redondeada. El número dentro de una fila o junto a un nombre ("100 × 6", "56 min").
    case rowNumber
    /// 64 seminegrita. Peso y reps en la sesión (`SetNumber`). Escala con Large Title.
    case sessionNumber
    /// 96 seminegrita. El número del modo banca (peso y reps enormes). Escala con Large Title.
    case benchNumber

    // MARK: Estilos crudos (solo para el paquete y lo que falta migrar)

    /// 64: peso y reps en la sesión. Rol: `sessionNumber`.
    case number
    /// 34. Rol: `screenTitle` (o `heroNumber` si es un número).
    case largeTitle
    /// 28. Rol: `displayTitle` (o `dataNumber`).
    case title
    /// 22. Rol: `sectionTitle`.
    case title2
    /// 20. Rol: `cardTitle`.
    case title3
    /// 17 seminegrita. Rol: `rowTitle` (o `button`, o `rowNumber`).
    case headline
    /// 17. Rol: `bodyText`.
    case body
    /// 15. Rol: `supporting` (o `chip` en seminegrita).
    case subheadline
    /// 13. Rol: `meta`.
    case footnote
    /// 12. Rol: `chartLabel`.
    case caption

    // MARK: Listas

    /// Los roles, en orden, para la galería, el documento y las pruebas.
    public static let roles: [CenitTextStyle] = [
        .screenTitle, .displayTitle, .sectionTitle, .cardTitle, .rowTitle, .bodyText, .supporting, .meta, .chartLabel,
        .legend, .button, .chip, .stageNumber, .heroNumber, .dataNumber, .rowNumber, .sessionNumber, .benchNumber,
    ]

    /// Los estilos crudos: la guardia no los deja usar fuera de `CenitDesign/Tokens`.
    public static let rawStyles: [CenitTextStyle] = [
        .number, .largeTitle, .title, .title2, .title3, .headline, .body, .subheadline, .footnote, .caption,
    ]

    /// Es un rol (lo que piden las pantallas).
    public var isRole: Bool { Self.roles.contains(self) }

    // MARK: Medidas

    public var textStyle: Font.TextStyle {
        switch self {
        case .number, .benchNumber, .sessionNumber, .largeTitle, .screenTitle, .heroNumber, .stageNumber: .largeTitle
        case .title, .displayTitle, .dataNumber: .title
        case .title2, .sectionTitle: .title2
        case .title3, .cardTitle: .title3
        case .headline, .rowTitle, .button, .rowNumber: .headline
        case .body, .bodyText: .body
        case .subheadline, .supporting, .chip: .subheadline
        case .footnote, .meta: .footnote
        // Nada se escribe por debajo de 12; la leyenda escala como el Caption.
        case .caption, .chartLabel, .legend: .caption
        }
    }

    /// Tamaño con el Dynamic Type predeterminado (Large).
    public var size: CGFloat {
        switch self {
        case .number, .sessionNumber: 64
        case .benchNumber: 96
        case .stageNumber: 48
        case .largeTitle, .screenTitle, .heroNumber: 34
        case .title, .displayTitle, .dataNumber: 28
        case .title2, .sectionTitle: 22
        case .title3, .cardTitle: 20
        case .headline, .body, .rowTitle, .bodyText, .button, .rowNumber: 17
        case .subheadline, .supporting, .chip: 15
        case .footnote, .meta: 13
        case .caption, .chartLabel, .legend: 12
        }
    }

    public var weight: Font.Weight {
        switch self {
        // D2-B: la negrita es solo del título más grande de la pantalla (`screenTitle`) y de las cifras; los demás títulos
        // van en seminegrita.
        case .number, .benchNumber, .sessionNumber, .title, .title2, .title3, .headline, .displayTitle, .sectionTitle,
             .cardTitle, .rowTitle, .button, .chip, .rowNumber: .semibold
        case .largeTitle, .screenTitle, .heroNumber, .dataNumber, .stageNumber: .bold
        case .body, .subheadline, .footnote, .caption, .bodyText, .supporting, .meta, .chartLabel, .legend: .regular
        }
    }

    /// Espaciado entre letras en em (como `letter-spacing` del diseño).
    public var trackingEm: CGFloat {
        switch self {
        case .number, .benchNumber, .sessionNumber: -0.045
        case .largeTitle, .title, .title2, .screenTitle, .displayTitle, .sectionTitle, .heroNumber, .dataNumber, .stageNumber: -0.02
        case .title3, .cardTitle: -0.015
        case .headline, .body, .rowTitle, .bodyText, .button, .rowNumber: -0.01
        case .subheadline, .footnote, .caption, .supporting, .meta, .chartLabel, .legend, .chip: 0
        }
    }

    /// El alto de un renglón con la letra predeterminada, a la baja (el real es un poco más). Sirve para que un botón de
    /// solo texto se toque en 44 sin cambiar su alto a la vista (`cenitTouchTarget(text)`).
    public var lineHeight: CGFloat { (size * 1.3).rounded(.down) }

    /// SF Pro Rounded: la voz de los números (kilos, minutos, días).
    public var isRounded: Bool {
        switch self {
        case .stageNumber, .heroNumber, .dataNumber, .rowNumber: true
        default: false
        }
    }

    /// Dígitos de ancho fijo (`monospacedDigit`), para que un número que cambia no baile.
    public var isNumeric: Bool {
        switch self {
        case .number, .benchNumber, .sessionNumber, .stageNumber, .heroNumber, .dataNumber, .rowNumber, .button, .chip: true
        default: false
        }
    }

    /// Escala con `@ScaledMetric` desde su tamaño (los números de la sesión), en vez del estilo de iOS.
    var scalesFromSize: Bool {
        switch self {
        case .number, .benchNumber, .sessionNumber: true
        default: false
        }
    }

    /// El color con el que va el rol cuando se pide con `.cenitText(_:)`: gris para lo que apoya, etiqueta para lo demás.
    public var defaultColor: Color {
        switch self {
        case .supporting, .meta, .chartLabel, .legend: CenitColor.secondaryLabel
        default: CenitColor.label
        }
    }

    /// Lo usa en gris (`defaultColor` es la secundaria).
    public var isSecondary: Bool {
        switch self {
        case .supporting, .meta, .chartLabel, .legend: true
        default: false
        }
    }

    /// Para qué es el rol, en una línea (galería y documento).
    public var usage: String {
        switch self {
        case .screenTitle: "Título de pestaña y de pantalla empujada"
        case .displayTitle: "Título grande de una tarjeta héroe o de la placa"
        case .sectionTitle: "Título de sección y de hoja"
        case .cardTitle: "Título de tarjeta"
        case .rowTitle: "Título de fila o tarjeta con dos líneas"
        case .bodyText: "Texto de lectura y fila simple"
        case .supporting: "Subtítulo, línea de apoyo, destino, frase de un número"
        case .meta: "Etiqueta sobre un dato, segundo renglón, conteo"
        case .chartLabel: "Etiqueta de gráfica (días, meses, valores)"
        case .legend: "Leyenda mínima (12, nada más chico)"
        case .button: "Texto de botón principal"
        case .chip: "Filtro, chip, segmento, botón compacto"
        case .stageNumber: "Número protagonista de una pantalla empujada"
        case .heroNumber: "Número héroe de una sección o tarjeta"
        case .dataNumber: "Número de un dato en tarjeta chica"
        case .rowNumber: "Número en una fila"
        case .sessionNumber: "Peso y reps en la sesión"
        case .benchNumber: "El número del modo banca"
        default: "Estilo crudo: usa su rol"
        }
    }

    /// La fuente con Dynamic Type, para armar un `Text` con partes (`Text(a).font(CenitTextStyle.heroNumber.font) + …`).
    /// En una vista usa `.cenitText(_:)` o `.cenitFont(_:)`, que además ponen el espaciado entre letras.
    public var font: Font {
        let design: Font.Design? = isRounded ? .rounded : nil
        var font: Font = .system(textStyle, design: design, weight: weight)
        if isNumeric { font = font.monospacedDigit() }
        return font
    }
}

private struct CenitFontModifier: ViewModifier {
    let style: CenitTextStyle
    let weight: Font.Weight?
    let numeric: Bool
    let rounded: Bool
    @ScaledMetric private var size: CGFloat

    init(style: CenitTextStyle, weight: Font.Weight?, numeric: Bool, rounded: Bool) {
        self.style = style
        self.weight = weight
        self.numeric = numeric
        self.rounded = rounded
        _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.textStyle)
    }

    func body(content: Content) -> some View {
        let w = weight ?? style.weight
        let isRounded = rounded || style.isRounded
        let design: Font.Design? = isRounded ? .rounded : nil
        var font: Font = style.scalesFromSize ? .system(size: size, weight: w, design: design)
            : .system(style.textStyle, design: design, weight: w)
        if numeric || isRounded || style.isNumeric { font = font.monospacedDigit() }
        return content.font(font).tracking(style.trackingEm * size)
    }
}

extension View {
    /// La letra de un rol (tamaño, peso, espaciado y dígitos), con Dynamic Type. **No pone color**: úsala cuando el color
    /// lo decide otra cosa (un botón, el color del tipo, un rojo). Para el color del rol, `.cenitText(_:)`.
    /// - Parameters:
    ///   - weight: otro peso para resaltar (el día de hoy en negrita, la opción elegida en seminegrita). No cambia el rol.
    ///   - numeric: dígitos de ancho fijo en un rol de texto ("12 de 21"). Los roles de número ya los llevan.
    ///   - rounded: SF Pro Rounded en un rol de texto. Los roles de número ya la llevan; prefiere uno de ellos.
    public func cenitFont(_ style: CenitTextStyle, weight: Font.Weight? = nil, numeric: Bool = false,
                          rounded: Bool = false) -> some View {
        modifier(CenitFontModifier(style: style, weight: weight, numeric: numeric, rounded: rounded))
    }

    /// La letra de un rol **y su color**: `supporting`, `meta`, `chartLabel` y `legend` en gris (la secundaria), lo demás
    /// en la etiqueta. Es lo que se usa casi siempre:
    ///
    /// ```swift
    /// Text("Tu fuerza").cenitText(.meta)          // 13 gris
    /// Text("Pecho").cenitText(.rowTitle)          // 17 seminegrita, negro
    /// Text("+19%").cenitText(.heroNumber)         // 34 redondeado
    /// ```
    public func cenitText(_ style: CenitTextStyle, weight: Font.Weight? = nil, numeric: Bool = false) -> some View {
        cenitFont(style, weight: weight, numeric: numeric).foregroundStyle(style.defaultColor)
    }
}

// MARK: - Íconos

/// El tamaño de un SF Symbol por rol. Los símbolos escalan con la letra, así que cada rol es un estilo de letra y un peso.
public enum CenitIconSize: String, CaseIterable, Sendable {
    /// 13 seminegrita: el › de una fila o de un destino.
    case chevron
    /// 15 seminegrita: el ícono de una fila (en su círculo de 36, `ActionRow`), de un chip o un botón compacto.
    case inRow
    /// 17 seminegrita: el ícono de un botón redondo (`RoundIconButton`) o junto a un texto de 17.
    case inButton
    /// 34 normal: el ícono grande de un estado vacío (`CenitEmptyState`).
    case hero

    public var textStyle: CenitTextStyle {
        switch self {
        case .chevron: .footnote
        case .inRow: .subheadline
        case .inButton: .headline
        case .hero: .largeTitle
        }
    }

    public var weight: Font.Weight {
        switch self {
        case .chevron, .inRow, .inButton: .semibold
        case .hero: .regular
        }
    }
}

extension View {
    /// El tamaño de un ícono (SF Symbol) por rol: `Image(systemName: "chevron.right").cenitIcon(.chevron)`.
    public func cenitIcon(_ size: CenitIconSize) -> some View {
        cenitFont(size.textStyle, weight: size.weight)
    }
}

// MARK: - Nombres de ejercicio

/// Cómo cabe un nombre de ejercicio: nunca se corta con "…".
public enum CenitNameFit: Sendable {
    /// En dos renglones donde la pieza puede crecer (la lista de la sesión, una fila, una tarjeta).
    case wraps
    /// En uno donde el alto lo pone el sistema (el accesorio del dock, la isla): se encoge hasta el 75 % antes de cortarse.
    case shrinks

    /// Lo más que se encoge un nombre que no puede bajar de renglón.
    public static let minimumScale: CGFloat = 0.75
}

private struct CenitExerciseNameModifier: ViewModifier {
    let fit: CenitNameFit

    func body(content: Content) -> some View {
        switch fit {
        case .wraps:
            content.lineLimit(2).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        case .shrinks:
            content.lineLimit(1).minimumScaleFactor(CenitNameFit.minimumScale).allowsTightening(true)
        }
    }
}

extension View {
    /// Un nombre de ejercicio se lee entero: «Press inclinado con mancuernas» baja a un segundo renglón en vez de cortarse.
    /// Donde el alto es fijo, `.shrinks`. La guardia (`nombre-cortado`) no deja `.lineLimit(1)` en un nombre.
    public func cenitExerciseName(_ fit: CenitNameFit = .wraps) -> some View {
        modifier(CenitExerciseNameModifier(fit: fit))
    }
}
