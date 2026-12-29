import SwiftUI

// La galería del sistema de diseño solo existe en Debug.
#if DEBUG
/// La galería del sistema de diseño v3: todos los tokens y componentes, en el orden del tablero `Sistema3`.
///
/// En la app se abre con `-cenitScreen galeria`.
public struct CenitDesignGallery: View {
    private let scrollable: Bool

    /// - Parameter scrollable: `false` para dibujarla entera (capturas y pruebas de snapshot).
    public init(scrollable: Bool = true) {
        self.scrollable = scrollable
    }

    public var body: some View {
        if scrollable {
            ScrollView { GalleryContent() }
                .cenitScreenBackground()
        } else {
            GalleryContent().cenitScreenBackground()
        }
    }
}

struct GalleryContent: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.block) {
            GalleryHeader()
            GalleryTypes()
            GalleryNeutrals()
            GalleryTypeScale()
            GalleryTypeRoles()
            GalleryDots()
            GalleryModePanel()
            GalleryShape()
            GallerySpacing()
            GallerySpacingRoles()
            GalleryHeaders()
            GalleryRecipes()
            GalleryButtons()
            GalleryCharts()
            GallerySurfaces()
            GalleryControls()
            GallerySessionPieces()
            GallerySheetPieces()
            GalleryScreenPieces()
            GalleryOutside()
            GalleryAgregados()
        }
        .padding(.horizontal, CenitSpacing.screenMargin)
        .padding(.vertical, CenitSpacing.block)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(CenitColor.label)
        .trainingType(.empuje)
    }
}

// MARK: - Piezas comunes

private struct SectionTitle: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey?
    init(_ title: LocalizedStringKey, _ subtitle: LocalizedStringKey? = nil) {
        self.title = title
        self.subtitle = subtitle
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.xxs) {
            Text(title, bundle: .module).cenitFont(.sectionTitle).accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle, bundle: .module).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct Caption: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }
    var body: some View {
        Text(text, bundle: .module)
            .cenitFont(.chartLabel)
            .foregroundStyle(CenitColor.secondaryLabel)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct Mono: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(verbatim: text)
            .cenitFont(.chartLabel).monospaced()
            .foregroundStyle(CenitColor.secondaryLabel)
    }
}

private func hexString(_ c: HexColor) -> String {
    let hex = String(format: "#%06X", c.hex)
    return c.opacity < 1 ? "\(hex) \(Int((c.opacity * 100).rounded())) %" : hex
}

// MARK: - Encabezado y reglas

private struct GalleryHeader: View {
    private let rules: [(LocalizedStringKey, LocalizedStringKey)] = [
        ("El color es el tipo", "Solo el tipo de entrenamiento lleva color. Lo demás es blanco, negro y grises del sistema."),
        ("Un punto es una serie", "Y también un día. Lleno: hecho. Aro: pendiente. Su forma dice el tipo de serie."),
        ("Tarjeta solo para objetos", "La portada del día y las rutinas. Datos, listas y secciones van sobre el fondo, separados por espacio."),
        ("Lo de ahora, elevado", "El ejercicio en curso es una placa con sombra suave y el tinte de su color arriba. El día elegido en la semana lleva la franja suave."),
        ("Lleno, contorno, gris", "Toda gráfica habla igual: lleno es hecho, contorno es lo que toca, gris es lo que falta; la raya es la meta. Una letra (SF Pro), una escala."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.l) {
            VStack(alignment: .leading, spacing: CenitSpacing.xxs) {
                Text("Lenguaje de diseño · v3", bundle: .module).cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                Text(verbatim: "Curlift").cenitFont(.sessionNumber, weight: .bold)
            }
            VStack(alignment: .leading, spacing: CenitSpacing.m) {
                ForEach(Array(rules.enumerated()), id: \.offset) { _, rule in
                    VStack(alignment: .leading, spacing: CenitSpacing.xxs) {
                        Text(rule.0, bundle: .module).cenitFont(.supporting, weight: .bold)
                        Text(rule.1, bundle: .module).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, CenitSpacing.s)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .top) { Rectangle().fill(CenitColor.separator).frame(height: CenitStroke.outline) }
                }
            }
        }
    }
}

// MARK: - Color = tipo

private struct GalleryTypes: View {
    /// Muestra de 44 con el punto oscuro de 30 adentro.
    private let swatch: CGFloat = 44
    private let innerSwatch: CGFloat = 30

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.s) {
            SectionTitle("Color = tipo")
            ForEach(TrainingType.allCases) { type in
                HStack(spacing: CenitSpacing.s) {
                    Circle().fill(Color(type.hex.light)).frame(width: swatch, height: swatch)
                    Circle().fill(Color(CenitColor.Hex.background.dark)).frame(width: swatch, height: swatch)
                        .overlay(Circle().fill(Color(type.hex.dark)).frame(width: innerSwatch, height: innerSwatch))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(type.name).cenitFont(.supporting, weight: .semibold)
                        Mono("\(hexString(type.hex.light)) · \(hexString(type.hex.dark))")
                            .lineLimit(1)
                            .minimumScaleFactor(CenitShrink.tight)
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: CenitSpacing.xxs) {
                        ForEach(Array(CenitTint.allLevels.enumerated()), id: \.offset) { _, level in
                            RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous)
                                .fill(type.tint(level.tint))
                                .frame(width: CenitSpacing.xs, height: swatch)
                        }
                    }
                    .accessibilityHidden(true)
                }
                .accessibilityElement(children: .combine)
            }
            Caption("Nunca en botones. Fondos solo como tinte (6 a 22 %): la franja y la placa usan el color al 10–16 %, y en la sesión la pantalla se tiñe arriba.")
        }
    }
}

private struct GalleryNeutrals: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.s) {
            SectionTitle("Neutros", "Fondo, tarjeta y relleno; etiquetas y separador del sistema; rojo solo para borrar.")
            ForEach(Array(CenitColor.all.enumerated()), id: \.offset) { _, item in
                HStack(spacing: CenitSpacing.s) {
                    RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous)
                        .fill(item.token.color)
                        .frame(width: CenitButtonHeight.round, height: CenitButtonHeight.filter)
                        .overlay(RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous).strokeBorder(CenitColor.separator, lineWidth: 1))
                    Text(verbatim: item.name).cenitFont(.supporting)
                    Spacer(minLength: CenitSpacing.xs)
                    Mono(hexString(item.token.value(for: scheme)))
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

// MARK: - Letra

private struct GalleryTypeScale: View {
    private let samples: [(CenitTextStyle, String, LocalizedStringKey)] = [
        (.number, "34 × 10", "número 64 · peso y reps en la sesión"),
        (.largeTitle, "Entrenar", "Large Title 34 · título de toda pantalla"),
        (.title, "Press inclinado", "Title 1 28 · ejercicio en curso"),
        (.title2, "Tus rutinas", "Title 2 22 · sección y nombre de la sesión"),
        (.title3, "Elevaciones laterales", "Title 3 20 · ejercicio en la lista, dato de tarjeta"),
        (.body, "Elevaciones laterales", "Headline / Body 17"),
        (.subheadline, "La vez pasada 32 × 10 · sube 2 kg", "Subhead 15 · Footnote 13"),
        (.legend, "34×10   ahora   cal.", "Leyenda 12 (mínimo)"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.s) {
            SectionTitle("Una sola letra: SF Pro")
            ForEach(Array(samples.enumerated()), id: \.offset) { _, s in
                VStack(alignment: .leading, spacing: CenitSpacing.xxs) {
                    Text(s.2, bundle: .module).cenitFont(.chartLabel).monospaced().foregroundStyle(CenitColor.secondaryLabel)
                    Text(verbatim: s.1).cenitFont(s.0, numeric: true).lineLimit(1).minimumScaleFactor(CenitShrink.last)
                }
                .padding(.bottom, CenitSpacing.xs)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { Rectangle().fill(CenitColor.separator).frame(height: CenitStroke.outline) }
            }
        }
    }
}

// MARK: - Puntos

private struct GalleryDots: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.s) {
            SectionTitle("Un punto es una serie")
            SetDotLegend()
            HStack(spacing: CenitSpacing.l) {
                ForEach(SetDot.Status.allCases, id: \.self) { status in
                    SetDot(status, size: .small)
                }
                SetDot(.done, kind: .warmup, size: .small)
                SetDot(.done, isRecord: true, size: .small)
                SetDot(.pending, kind: .drop, size: .small)
                SetDot(.now, kind: .perSide, size: .small)
                SetDot(.done, kind: .failure, size: .small)
            }
            Caption("El mismo punto vale para un día en la semana y en la constancia: lleno es hecho, aro es planeado, puntito es descanso.")
        }
    }
}

// MARK: - Panel por modo (semana, lista, placa, tarjeta y botones)

private struct GalleryModePanel: View {
    @Environment(\.colorScheme) private var scheme
    @State private var reps = 10

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.l) {
            Text(scheme == .dark ? "Oscuro" : "Claro", bundle: .module)
                .cenitFont(.meta, weight: .semibold)
                .foregroundStyle(CenitColor.secondaryLabel)
            VStack(alignment: .leading, spacing: CenitSpacing.xs) {
                Caption("Semana · el día elegido lleva la franja")
                GalleryWeek()
            }
            VStack(alignment: .leading, spacing: CenitSpacing.xs) {
                Caption("Lista de la sesión · fila plegada y placa del ejercicio en curso")
                GalleryFoldedRow()
                Plate {
                    HStack(spacing: CenitSpacing.s) {
                        ExerciseImage(size: .list, isElevated: true)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Press inclinado", bundle: .module).cenitFont(.displayTitle, weight: .semibold)
                            Text("Mancuernas · banco a 30°", bundle: .module).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                        }
                    }
                    HStack(spacing: CenitSpacing.l) {
                        PlateDot(status: .done, label: "32\u{202F}×\u{202F}10")
                        PlateDot(status: .now, label: String(localized: "ahora", bundle: .module))
                        PlateDot(status: .pending, label: "34×10")
                    }
                    SetNumber(weight: 34, reps: 10, underlineWeight: true)
                    WeightRuler(values: stride(from: 22.0, through: 46, by: 2).map { $0 }, selected: 34)
                }
            }
            // En el tablero van lado a lado; a 390 pt, uno sobre otro.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: CenitSpacing.m) { GalleryRoutineCard(); objects }
                VStack(alignment: .leading, spacing: CenitSpacing.m) { GalleryRoutineCard(); objects }
            }
        }
        .padding(.top, CenitSpacing.l)
        .overlay(alignment: .top) { Rectangle().fill(CenitColor.separator).frame(height: CenitStroke.outline) }
    }

    private var objects: some View {
                VStack(alignment: .leading, spacing: CenitSpacing.s) {
                    Caption("Tarjeta solo para objetos · botones de 52, el de la sesión de 60 · imágenes de ejercicio redondas")
                    HStack(spacing: CenitSpacing.xs) {
                        CapsuleButton(verbatim: "Hecha · 34 × 10", size: .primary) {}
                        RoundIconButton(Text("Más", bundle: .module), systemImage: "ellipsis", size: .large) {}
                    }
                    HStack(spacing: CenitSpacing.xs) {
                        CapsuleButton("Ver rutina", role: .secondary, size: .compact) {}
                    }
                    GalleryRepPicker(selection: $reps)
                    GalleryHeat()
                }
    }
}

private struct PlateDot: View {
    let status: SetDot.Status
    let label: String
    var body: some View {
        VStack(spacing: CenitSpacing.xs) {
            SetDot(status)
            Text(verbatim: label)
                .cenitFont(.legend, weight: status == .now ? .semibold : .regular, numeric: true)
                .foregroundStyle(status == .now ? AnyShapeStyle(TypeColor()) : AnyShapeStyle(CenitColor.secondaryLabel))
        }
    }
}

private struct GalleryWeek: View {
    private enum Kind { case done, today, rest, plan }
    private let days: [(String, Int, Kind, TrainingType?)] = [
        ("L", 19, .done, .pierna), ("M", 20, .done, .tiron), ("X", 21, .done, .full), ("J", 22, .today, .empuje),
        ("V", 23, .rest, nil), ("S", 24, .plan, .tiron), ("D", 25, .rest, nil),
    ]
    /// La celda del día mide 76 de alto; el punto, 8.
    private let cellHeight: CGFloat = 76
    private let dot: CGFloat = 8

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, d in
                VStack(spacing: CenitSpacing.xxs) {
                    Text(verbatim: d.0).cenitFont(.legend).foregroundStyle(CenitColor.secondaryLabel)
                    Text(d.1.formatted())
                        .cenitFont(.cardTitle, weight: d.2 == .today ? .bold : .medium, numeric: true)
                        .foregroundStyle(d.2 == .rest ? CenitColor.tertiaryLabel : d.2 == .done ? CenitColor.secondaryLabel : CenitColor.label)
                    Group {
                        switch d.2 {
                        case .done: Circle().fill(d.3?.color ?? CenitColor.tertiaryLabel)
                        case .today, .plan: Circle().strokeBorder(d.3?.color ?? CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
                        case .rest: Color.clear
                        }
                    }
                    .frame(width: dot, height: dot)
                }
                .frame(maxWidth: .infinity, minHeight: cellHeight)
                .cenitBand(d.2 == .today)
                .trainingType(d.3 ?? .empuje)
            }
        }
    }
}

private struct GalleryFoldedRow: View {
    /// La fila doblada se ve atenuada: 0.55.
    static let dimmed: Double = 0.55
    var body: some View {
        HStack(spacing: CenitSpacing.s) {
            ExerciseImage(size: .row)
            VStack(alignment: .leading, spacing: 0) {
                Text("Press banca", bundle: .module).cenitFont(.bodyText)
                Text("4 × 100 kg · récord", bundle: .module).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
            }
            Spacer(minLength: CenitSpacing.xs)
            HStack(spacing: CenitSpacing.xxs) {
                SetDot(.done, kind: .warmup, size: .small)
                SetDot(.done, kind: .warmup, size: .small)
                SetDot(.done, isRecord: true, size: .small)
                SetDot(.done, size: .small)
                SetDot(.done, size: .small)
                SetDot(.done, size: .small)
            }
        }
        .padding(.vertical, CenitSpacing.xs)
        .opacity(Self.dimmed)
    }
}

private struct GalleryRoutineCard: View {
    /// La tarjeta del tablero mide 150 de ancho y su imagen 100 de alto.
    private let width: CGFloat = 150
    private let imageHeight: CGFloat = 100
    private let dot: CGFloat = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous)
                .fill(CenitColor.fill)
                .frame(height: imageHeight)
            VStack(alignment: .leading, spacing: CenitSpacing.xxs) {
                Text("Tirón A", bundle: .module).cenitFont(.rowTitle)
                HStack(spacing: CenitSpacing.xxs) {
                    ForEach(0..<5, id: \.self) { _ in
                        Circle().strokeBorder(TrainingType.tiron.color, lineWidth: CenitStroke.hairline).frame(width: dot, height: dot)
                    }
                }
            }
            .padding(CenitSpacing.xs)
        }
        .padding(CenitSpacing.xxs)
        .frame(width: width)
        .cenitSurface(.card)
    }
}

private struct GalleryRepPicker: View {
    @Binding var selection: Int
    var body: some View {
        HStack(spacing: CenitSpacing.xxs) {
            ForEach(8...12, id: \.self) { n in
                let on = n == selection
                Button { selection = n } label: {
                    Text(n.formatted())
                        .cenitFont(.supporting, weight: .semibold, numeric: true)
                        .foregroundStyle(on ? CenitColor.onPrimaryAction : CenitColor.label)
                        .frame(width: CenitButtonHeight.filter, height: CenitButtonHeight.filter)
                        .background { if on { Circle().fill(CenitColor.primaryAction) } }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

private struct GalleryHeat: View {
    private let days: [TrainingType?] = [.pierna, .tiron, nil, .full, .empuje, nil, .tiron, .pierna, .tiron, nil, .full, .empuje, nil]
    /// Punto de un día (12) y de descanso (5), en celdas de 14.
    private let cell: CGFloat = 14
    private let dayDot: CGFloat = 12
    private let restDot: CGFloat = 5

    var body: some View {
        HStack(spacing: CenitSpacing.xxxs) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, d in
                Group {
                    if let d {
                        Circle().fill(d.color).frame(width: dayDot, height: dayDot)
                    } else {
                        Circle().fill(CenitColor.tertiaryLabel).frame(width: restDot, height: restDot)
                    }
                }
                .frame(width: cell, height: cell)
            }
            Circle().strokeBorder(TrainingType.empuje.color, lineWidth: CenitStroke.hairline)
                .frame(width: dayDot, height: dayDot).frame(width: cell, height: cell)
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Constancia: diez entrenamientos en dos semanas y hoy pendiente", bundle: .module))
    }
}

// MARK: - Forma y espacio

private struct GalleryShape: View {
    private let tile: CGFloat = 56
    private let uses: [LocalizedStringKey] = ["tramo, barra, marca", "fila, miniatura, filtro", "tarjeta de objeto", "placa de lo de ahora", "hoja"]

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.s) {
            SectionTitle("Forma", "Cinco radios y la cápsula. Nada más.")
            ForEach(Array(CenitRadius.all.enumerated()), id: \.offset) { i, r in
                HStack(spacing: CenitSpacing.m) {
                    UnevenRoundedRectangle(topLeadingRadius: r.value, bottomLeadingRadius: r.value,
                                           bottomTrailingRadius: CenitSpacing.xxs, topTrailingRadius: r.value, style: .continuous)
                        .fill(CenitColor.card)
                        .overlay(UnevenRoundedRectangle(topLeadingRadius: r.value, bottomLeadingRadius: r.value,
                                                        bottomTrailingRadius: CenitSpacing.xxs, topTrailingRadius: r.value, style: .continuous)
                            .strokeBorder(CenitColor.separator, lineWidth: 1))
                        .frame(width: tile, height: tile)
                    VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                        Text(Int(r.value).formatted()).cenitFont(.rowTitle, numeric: true)
                        Text(uses[i], bundle: .module).cenitFont(.chartLabel).monospaced().foregroundStyle(CenitColor.secondaryLabel)
                    }
                }
            }
            HStack(spacing: CenitSpacing.m) {
                Capsule().fill(CenitColor.card)
                    .overlay(Capsule().strokeBorder(CenitColor.separator, lineWidth: 1))
                    .frame(width: tile, height: tile / 2)
                VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                    Text("Cápsula", bundle: .module).cenitFont(.rowTitle)
                    Text("todo botón", bundle: .module).cenitFont(.chartLabel).monospaced().foregroundStyle(CenitColor.secondaryLabel)
                }
            }
        }
    }
}

private struct GallerySpacing: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.xs) {
            Text("Espacio", bundle: .module).cenitFont(.supporting, weight: .semibold)
            HStack(alignment: .bottom, spacing: CenitSpacing.s) {
                ForEach(Array(CenitSpacing.all.enumerated()), id: \.offset) { _, s in
                    VStack(spacing: CenitSpacing.xxs) {
                        RoundedRectangle(cornerRadius: CenitRadius.tick).fill(TypeColor(tint: .strong))
                            .frame(width: s.value, height: s.value)
                        Mono(Int(s.value).formatted())
                    }
                }
            }
            Caption("La escala. Las pantallas usan los roles de abajo.")
        }
    }
}

// MARK: - Letra y espacios por rol

/// Cada rol de letra con su tamaño, peso y uso, en una línea de ejemplo.
private struct GalleryTypeRoles: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            SectionTitle("Letra por rol", "Las pantallas piden el rol, no el tamaño.")
            ForEach(CenitTextStyle.roles, id: \.self) { role in
                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                    Mono("\(role.rawValue) · \(Int(role.size)) · \(Self.weightName(role.weight))\(role.isRounded ? " · rounded" : "")")
                    Text(verbatim: Self.sample(role)).cenitText(role).lineLimit(1).minimumScaleFactor(CenitShrink.last)
                    Text(verbatim: role.usage).cenitText(.chartLabel)
                }
                .padding(.bottom, CenitSpacing.item)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { Rectangle().fill(CenitColor.separator).frame(height: CenitStroke.outline) }
            }
        }
    }

    private static func sample(_ role: CenitTextStyle) -> String {
        switch role {
        case .screenTitle: "Biblioteca"
        case .displayTitle: "Press inclinado"
        case .sectionTitle: "Los que más haces"
        case .cardTitle: "Empuje B"
        case .rowTitle: "Pecho"
        case .bodyText: "Historial"
        case .supporting: "50 ejercicios · 21 tuyos"
        case .meta: "Tu fuerza · 3 meses"
        case .chartLabel: "L  M  X  J  V  S  D"
        case .legend: "Hecho · Planeado"
        case .button: "Empezar"
        case .chip: "Minutos"
        case .heroNumber: "+19%"
        case .dataNumber: "8"
        case .rowNumber: "100 × 6"
        case .sessionNumber, .benchNumber: "34 × 10"
        default: role.rawValue
        }
    }

    private static func weightName(_ weight: Font.Weight) -> String {
        switch weight {
        case .bold: "bold"
        case .semibold: "semibold"
        default: "regular"
        }
    }
}

/// Cada rol de espacio con su barra y su valor.
private struct GallerySpacingRoles: View {
    /// La columna del nombre del rol ("controlPadding" cabe).
    private static let nameColumn: CGFloat = 110

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            SectionTitle("Espacios por rol", "No se suma ni se resta a un token: si hace falta otro valor, es otro token.")
            ForEach(Array(CenitSpacing.roles.enumerated()), id: \.offset) { _, role in
                HStack(spacing: CenitSpacing.group) {
                    Mono(role.name).frame(width: Self.nameColumn, alignment: .leading)
                    RoundedRectangle(cornerRadius: CenitRadius.tick).fill(TypeColor(tint: .strong))
                        .frame(width: role.value * 4, height: CenitSpacing.group)
                    Mono(Int(role.value).formatted())
                }
            }
        }
    }
}

/// El encabezado de pestaña en sus dos formas y el de sección con y sin destino, sobre la página de las pestañas.
private struct GalleryHeaders: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            SectionTitle("Encabezados", "El de pestaña (logotipo o título) y el de sección, con y sin destino.")
            VStack(alignment: .leading, spacing: CenitSpacing.headerGap) {
                CenitScreenHeader(brandWeekday: 4, animates: false) { CenitAvatarButton(initial: "F") {} }
                CenitScreenHeader(Text(verbatim: "Biblioteca"), subtitle: Text(verbatim: "50 ejercicios · 21 tuyos")) {
                    RoundIconButton(Text("Agregar", bundle: .module), systemImage: "plus") {}
                    CenitAvatarButton(initial: "F") {}
                }
                CenitSectionHeader(Text(verbatim: "Los que más haces"))
                CenitSectionHeader(Text(verbatim: "Récords recientes"), destination: Text(verbatim: "Todos"))
                CenitSectionHeader(Text(verbatim: "Series por semana"), subtitle: Text(verbatim: "Las últimas 12 semanas"))
            }
            .padding(.bottom, CenitSpacing.headerGap)
            .padding(.horizontal, CenitSpacing.screenMargin)
            .cenitTabPage()
            .clipShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        }
    }
}

// MARK: - Recetas

/// Las recetas de armado (`Recipes/`): pantalla empujada, sección, tarjeta, dato, gráfica en tarjeta, filas, estado vacío
/// y confirmación. Con ellas una pantalla nueva no decide medidas.
private struct GalleryRecipes: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                Text(verbatim: "Recetas").cenitText(.sectionTitle).accessibilityAddTraits(.isHeader)
                Text(verbatim: "Una pantalla se arma con recetas: no decide medidas.").cenitText(.meta)
            }
            VStack(alignment: .leading, spacing: CenitSpacing.headerGap) {
                CenitPushedHeader(Text(verbatim: "Historial"), subtitle: Text(verbatim: "214 sesiones · 186 horas"),
                                  backLabel: Text(verbatim: "Atrás"), onBack: {}) {
                    RoundIconButton(Text(verbatim: "Buscar"), systemImage: "magnifyingglass") {}
                }
                CenitBlocksSample()
                CenitListRowFormsSample()
                CenitConfirmSheet(title: Text(verbatim: "¿Descartar la sesión?"),
                                  message: Text(verbatim: "Se borran las 12 series de hoy. No se puede deshacer."),
                                  confirm: Text(verbatim: "Descartar"), cancel: Text(verbatim: "Seguir entrenando")) {}
                    .frame(height: CenitConfirmSheet.galleryHeight)
                    .background(CenitColor.sheet, in: RoundedRectangle(cornerRadius: CenitRadius.sheet, style: .continuous))
            }
            .padding(.bottom, CenitSpacing.headerGap)
            .padding(.horizontal, CenitSpacing.screenMargin)
            .cenitTabPage()
            .clipShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        }
    }
}

// MARK: - Botones

private struct GalleryButtons: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.m) {
            SectionTitle("Botones", "Cinco tamaños, todos cápsula.")
            labeled("60 · Principal de la sesión") { CapsuleButton(verbatim: "Hecha · 34 × 10", size: .session) {} }
            labeled("52 · Principal") { CapsuleButton("Empezar") {} }
            labeled("44 · Compacto") { CapsuleButton("Ver rutina", role: .secondary, size: .compact) {} }
            labeled("36 · Filtro y métrica") { CapsuleButton("Minutos", role: .secondary, size: .filter) {} }
            labeled("40 · Redondo con icono (32 dentro de una fila)") {
                HStack(spacing: CenitSpacing.xs) {
                    RoundIconButton(Text("Agregar", bundle: .module), systemImage: "plus") {}
                    RoundIconButton(Text("Más", bundle: .module), systemImage: "ellipsis", size: .inRow) {}
                }
            }
            labeled("Peligro · solo para quitar o borrar") { CapsuleButton("Borrar sesión", role: .destructive, size: .compact) {} }
            Caption("Negro (o blanco en oscuro) para la acción principal; gris del sistema para lo demás. Nunca de color. Rojo solo para quitar o descartar.")
        }
    }

    private func labeled<V: View>(_ title: LocalizedStringKey, @ViewBuilder _ content: () -> V) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.xxs) {
            Text(title, bundle: .module).cenitFont(.chartLabel).monospaced().foregroundStyle(CenitColor.secondaryLabel)
            content()
        }
    }
}

// MARK: - Gráficas

private struct GalleryCharts: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.s) {
            SectionTitle("Gráficas", "Cuatro formas para todo dato.")
            chartCard("Barra de tramos", "Un tramo por entrenamiento. Semana en Entrenar, avance en la sesión.") {
                SegmentBar.sample
                SegmentBar.sessionProgress(done: 6, total: 21, type: .empuje)
                SegmentBar.sampleWeek
            }
            chartCard("Filas de puntos", "Un punto por serie. La raya es el mínimo útil.") {
                ForEach(Array(DotRow.samples().enumerated()), id: \.offset) { $0.element }
                MuscleDotChart.sample
                HStack(spacing: CenitSpacing.xs) {
                    ForEach(Array([SetDot.Kind.warmup, .normal, .normal, .failure, .drop].enumerated()), id: \.offset) { PlannedSetDot($0.element, size: .editor) }
                }
            }
            chartCard("Constancia", "Un punto por día. Grande y del color del tipo si entrenaste; el aro es hoy.") {
                ConsistencyGrid.sample(selection: .constant(16))
            }
            chartCard("Programa", "Una barrita por semana; las tenues son descarga.") {
                ProgramBars(values: [0.6, 0.75, 0.9, 0.4, 0.64, 0.79, 0.94, 0.42, 0.68, 0.83, 0.98, 0.44], deloads: [3, 7, 11])
            }
            chartCard("Camino del programa", "Una columna por semana y un punto por sesión; la franja es la semana actual.") {
                ProgramPath.sample
            }
            chartCard("Cómo sube", "Tus últimas sesiones y, en contorno, la que sigue.") {
                HStack(spacing: CenitSpacing.l) {
                    ProgressionTrend(history: [92.5, 95, 95, 97.5, 100], next: 102.5).trainingType(.empuje)
                    ProgressionTrend(history: [5, 7.5, 7.5, 10, 10], next: 12.5).trainingType(.tiron)
                }
            }
            chartCard("Escalera", "El peso semana a semana; la descarga es un escalón abajo.") {
                StairChart(weights: [100, 102.5, 102.5, 105, 105, 107.5, 107.5, 100, 110, 112.5, 112.5, 115],
                           accessibilityLabel: Text(verbatim: "Press banca, de 100 a 115 kg"))
                    .trainingType(.empuje)
            }
            chartCard("Marcas de descanso", "24 marcas = 2:00, una cada 5 s. Se encienden al pasar el tiempo.") {
                RestTicks(elapsed: .seconds(72), style: .compact)
            }
            chartCard("Curva de pulso", "Baja hacia la meta punteada. Descanso por pulso.") {
                PulseCurve(values: PulseCurve.sampleValues, goal: 112)
            }
            chartCard("Regla de la ficha", "Tu máximo respecto a tu 1RM estimado.") {
                StrengthRuler(maxWeight: 34, oneRepMax: 42)
            }
            Caption("Gramática de toda gráfica: lleno es hecho · contorno es lo que toca · gris es lo que falta · raya o punteada es la meta. Arriba, un número grande y una frase útil. Sin ejes.")
        }
    }

    private func chartCard<V: View>(_ title: LocalizedStringKey, _ text: LocalizedStringKey, @ViewBuilder _ content: () -> V) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.s) {
            VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                Text(title, bundle: .module).cenitFont(.supporting, weight: .semibold)
                Text(text, bundle: .module).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
            content()
        }
        .padding(CenitSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CenitColor.card, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
    }
}

// MARK: - Superficies

private struct GallerySurfaces: View {
    private let tileHeight: CGFloat = 110
    private let columns = [GridItem(.flexible(), spacing: CenitSpacing.m, alignment: .top), GridItem(.flexible(), spacing: CenitSpacing.m, alignment: .top)]

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.s) {
            SectionTitle("Superficies", "Cinco planos, del fondo a fuera de la app.")
            LazyVGrid(columns: columns, alignment: .leading, spacing: CenitSpacing.l) {
                tile(.background, "Fondo", "#F2F2F7 · #000")
                tile(.card, "Tarjeta", "solo objetos que se tocan")
                tile(.plate, "Placa", "lo de ahora: tinte arriba, sombra")
                tile(.sheet, "Hoja", "blanco o negro profundo, radio 38")
                tile(.darkPlate, "Placa oscura", "fuera de la app: mini barra, Live Activity, isla")
            }
        }
    }

    private func tile(_ surface: CenitSurface, _ title: LocalizedStringKey, _ note: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.xs) {
            Color.clear
                .frame(height: tileHeight)
                .frame(maxWidth: .infinity)
                .cenitSurface(surface, cornerRadius: CenitRadius.card)
                .overlay {
                    if surface == .background {
                        RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous).strokeBorder(CenitColor.separator, lineWidth: 1)
                    }
                }
            Text(title, bundle: .module).cenitFont(.supporting, weight: .semibold)
            Text(note, bundle: .module).cenitFont(.chartLabel).monospaced().foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Controles

private struct GalleryControls: View {
    @State private var scope = 1
    @State private var goal = 4
    @State private var bench = true
    @State private var warmup = false
    @State private var type = TrainingType.empuje

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.m) {
            SectionTitle("Controles")
            SegmentedCapsule(selection: $scope, options: [
                .init(0, title: Text("Esta serie", bundle: .module)),
                .init(1, title: Text("Este ejercicio", bundle: .module)),
                .init(2, title: Text("Siempre", bundle: .module)),
            ])
            HStack {
                VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                    Text("Sesiones por semana", bundle: .module).cenitFont(.rowTitle)
                    Text("Tu promedio: 3.6", bundle: .module).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                }
                Spacer(minLength: CenitSpacing.xs)
                CenitStepper(Text("Sesiones por semana", bundle: .module), value: $goal, in: 1...7, step: 1) { $0.formatted() }
            }
            MonoToggle(Text("Modo banca", bundle: .module), subtitle: Text("Números enormes y contraste máximo", bundle: .module), isOn: $bench)
            MonoToggle(Text("Calentamiento sugerido", bundle: .module), isOn: $warmup)
            VStack(alignment: .leading, spacing: CenitSpacing.xs) {
                Text("Tipo de entrenamiento", bundle: .module).cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                TypeSelector(selection: $type)
            }
            HStack(spacing: CenitSpacing.l) {
                ExerciseImage(size: .row)
                ExerciseImage(size: .list, isRecord: true)
                ExerciseImage(size: .current)
            }
            Caption("Imágenes de ejercicio redondas; el halo marca un récord. El pictograma es provisional.")
        }
    }
}

// MARK: - Fuera de la app

private struct GallerySessionPieces: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.m) {
            SectionTitle("Piezas de la sesión", "Puntos con su valor, cápsulas, esfuerzo, reps, teclado, aviso de deshacer y el pulso del Fin.")
            SessionControlsPreview()
        }
    }
}

private struct GallerySheetPieces: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.m) {
            SectionTitle("Hojas de la sesión", "Encabezado, elegir, radio, acciones, avance del plan, buscar, la regla y el modo banca.")
            SheetPiecesPreview()
        }
    }
}

/// Las piezas de cada pantalla, en el orden de la app: Programa, Progreso, Biblioteca, Tú y el primer día.
private struct GalleryScreenPieces: View {
    /// El alto de la tarjeta vacía de muestra.
    private static let cardSample: CGFloat = 64

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.block) {
            VStack(alignment: .leading, spacing: CenitSpacing.m) {
                SectionTitle("Encabezado y semana", "El encabezado de cada pestaña con el avatar, la semana en pistas y la tarjeta con profundidad.")
                CenitScreenHeader(Text("Entrenar", bundle: .module)) { CenitAvatarButton(initial: "F") {} }
                CenitWeekStrip.sample()
                Color.clear.frame(height: Self.cardSample).cenitRaisedCard()
            }
            VStack(alignment: .leading, spacing: CenitSpacing.m) {
                SectionTitle("Inicio rápido", "Bajo Empezar: A, el arte de la rutina en chico; B, los glifos de Curlift en su tecla; C, las fichas con lo útil. El reloj emparejado va junto al avatar.")
                QuickStartPiecesPreview()
            }
            VStack(alignment: .leading, spacing: CenitSpacing.m) {
                SectionTitle("Programa", "El camino del programa, la tendencia y la escalera de Explorar.")
                ProgramPiecesPreview()
            }
            VStack(alignment: .leading, spacing: CenitSpacing.m) {
                SectionTitle("Progreso", "Tu fuerza y las series por músculo contra el mínimo útil.")
                StrengthCurve.sample
                GoalBars.sample
            }
            VStack(alignment: .leading, spacing: CenitSpacing.m) {
                SectionTitle("Tu progreso", "La meta de la semana, tu fuerza, los días y las semanas, qué la movió, por músculo, la racha, la constancia y las filas en tarjeta. Negro y gris: el color de la rutina no codifica datos.")
                GalleryProgressCharts()
            }
            VStack(alignment: .leading, spacing: CenitSpacing.m) {
                SectionTitle("Biblioteca", "Imágenes en pila, la figura en dos fases, el mapa de músculos y la evolución.")
                LibraryPiecesPreview()
            }
            VStack(alignment: .leading, spacing: CenitSpacing.m) {
                SectionTitle("Tú", "Filas, avatar, cifras, metas por segmentos y los discos del gimnasio.")
                TuPiecesPreview()
            }
            VStack(alignment: .leading, spacing: CenitSpacing.m) {
                SectionTitle("Primer día", "Pasos, la cumbre, opciones, permisos, enlaces y la curva fantasma.")
                FirstRunPiecesPreview()
            }
        }
    }
}

/// Las gráficas de Tu progreso y Cómo vas (`ProgressCharts`).
private struct GalleryProgressCharts: View {
    @State private var day: Int?
    @State private var week: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.l) {
            GoalMeter.sample
            StrengthLine.sampleCompact.padding(CenitSpacing.m).cenitRaisedCard()
            StrengthLine.sampleFull
            DayColumns(days: DayColumns.sampleDays, scale: 60, selection: $day)
            ChartLegend([(.filled, Text("Hecho", bundle: .module)), (.dashed, Text("Planeado", bundle: .module))])
            WeekColumns.sample(selection: $week)
            ChangeBars.sample.padding(CenitSpacing.m).cenitRaisedCard()
            TargetBars.sample
            StreakBars.sample
            ActivityHeatmap.sample
            CenitRowGroupSample()
        }
    }
}

private struct GalleryOutside: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.m) {
            SectionTitle("Fuera de la app", "Mini barra, Live Activity e isla.")
            MiniBar.sample
            // Live Activity v6 (opción B): pantalla bloqueada e isla expandida, 160 de alto.
            ActivityPlate(.samplePulse)
            ActivityIslandPlate(.sampleWorking)
            Sheet {
                Text("Descanso", bundle: .module).cenitFont(.sectionTitle)
                Text("Press inclinado", bundle: .module).cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                SegmentedCapsule(selection: .constant(1), options: [
                    .init(0, title: Text("Esta serie", bundle: .module)),
                    .init(1, title: Text("Este ejercicio", bundle: .module)),
                    .init(2, title: Text("Siempre", bundle: .module)),
                ])
            }
        }
    }
}

#Preview("Galería · claro") {
    CenitDesignGallery()
}

#Preview("Galería · oscuro") {
    CenitDesignGallery().preferredColorScheme(.dark)
}
#endif
