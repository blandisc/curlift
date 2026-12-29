import SwiftUI

/// Un Apple Watch dibujado con la pantalla de descanso de Curlift: enseña que la cuenta también corre ahí. Es un dibujo, no
/// letra que se lea para entrenar: mide siempre lo mismo y VoiceOver se lo salta (lo que dice está a un lado).
public struct CenitWatchDrawing: View {
    public struct Screen: Equatable {
        public var title: String
        public var exercise: String
        public var number: String
        public var note: String
        public var button: String
        /// Cuántas series son, la que ya hiciste y cuánto lleva el descanso.
        public var sets: Int
        public var share: Double

        public init(title: String, exercise: String, number: String, note: String, button: String, sets: Int, share: Double) {
            self.title = title
            self.exercise = exercise
            self.number = number
            self.note = note
            self.button = button
            self.sets = sets
            self.share = share
        }
    }

    private let screen: Screen
    private let color: Color
    private let scale: CGFloat

    /// El reloj completo a escala 1, con su corona y un pedazo de correa.
    public static let size = CGSize(width: 148, height: 214)

    public init(_ screen: Screen, color: Color, scale: CGFloat = 1) {
        self.screen = screen
        self.color = color
        self.scale = scale
    }

    private static let body = CGSize(width: 148, height: 178)
    private static let bezel: CGFloat = 7
    /// La pantalla de verdad mide 201 × 245; aquí se ve a dos tercios.
    private static let shrink: CGFloat = 0.667 // diseño: libre — la escala del dibujo, no una letra que se encoge

    public var body: some View {
        ZStack {
            strap(.top)
            strap(.bottom)
            crown
            RoundedRectangle(cornerRadius: 46, style: .continuous) // diseño: libre — la caja dibujada de un reloj
                .fill(LinearGradient(colors: CenitColor.WatchDrawing.steel.map(Color.init(darkPlate:)), startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: Self.body.width, height: Self.body.height)
            RoundedRectangle(cornerRadius: 40, style: .continuous) // diseño: libre — la caja dibujada de un reloj
                .fill(Color(darkPlate: CenitColor.DarkPlate.island))
                .frame(width: Self.body.width - 2 * Self.bezel, height: Self.body.height - 2 * Self.bezel)
                .overlay(alignment: .topLeading) { display.scaleEffect(Self.shrink, anchor: .topLeading) }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .scaleEffect(scale)
        .frame(width: Self.size.width * scale, height: Self.size.height * scale)
        .environment(\.layoutDirection, .leftToRight)
        .dynamicTypeSize(.large)
        .accessibilityHidden(true)
    }

    private func strap(_ edge: VerticalEdge) -> some View {
        UnevenRoundedRectangle(topLeadingRadius: edge == .top ? CenitRadius.row : 0, bottomLeadingRadius: edge == .top ? 0 : CenitRadius.row,
                               bottomTrailingRadius: edge == .top ? 0 : CenitRadius.row, topTrailingRadius: edge == .top ? CenitRadius.row : 0)
            .fill(LinearGradient(colors: [Color(darkPlate: CenitColor.WatchDrawing.strap).opacity(0), Color(darkPlate: CenitColor.WatchDrawing.strap)],
                                 startPoint: edge == .top ? .top : .bottom, endPoint: edge == .top ? .bottom : .top))
            .frame(width: 100, height: 40) // diseño: libre — la correa dibujada de un reloj
            .frame(maxHeight: .infinity, alignment: edge == .top ? .top : .bottom)
    }

    private var crown: some View {
        Capsule()
            .fill(LinearGradient(colors: CenitColor.WatchDrawing.steel.suffix(2).map(Color.init(darkPlate:)), startPoint: .leading, endPoint: .trailing))
            .frame(width: 8, height: 30) // diseño: libre — la corona dibujada de un reloj
            .offset(x: Self.body.width / 2 + 1, y: -24)
    }

    private var display: some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: CenitSpacing.inline) {
                ForEach(0..<max(1, screen.sets), id: \.self) { index in
                    let filled = index == 0 ? 1 : index == 1 ? screen.share : 0
                    Capsule().fill(Color(darkPlate: CenitColor.WatchDrawing.off))
                        .overlay { Rectangle().fill(color).scaleEffect(y: filled, anchor: .top) }
                        .clipShape(Capsule())
                }
            }
            .frame(width: 7, height: 142) // diseño: libre — la pantalla dibujada de un reloj
            .offset(x: 9, y: 34)
            line(screen.title, .watchNote(17), Color(darkPlate: CenitColor.WatchDrawing.gray), y: 15)
            line(screen.exercise, .watchReading(17), Color(darkPlate: CenitColor.DarkPlate.label), y: 40)
            Text(verbatim: screen.number).font(.watchFigure(62)).foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.label)).lineLimit(1).fixedSize()
                .offset(x: 28, y: 66)
            line(screen.note, .watchNote(16), Color(darkPlate: CenitColor.WatchDrawing.gray), y: 148)
            HStack(spacing: CenitSpacing.inline) {
                round("−30")
                Text(verbatim: screen.button).font(.watchReading(16)).foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.buttonLabel))
                    .lineLimit(1).minimumScaleFactor(CenitShrink.tight)
                    .frame(width: 86, height: 40) // diseño: libre — la pantalla dibujada de un reloj
                    .background(color, in: Capsule())
                round("+30")
            }
            .offset(x: 14, y: 188)
        }
        .frame(width: 201, height: 245, alignment: .topLeading) // diseño: libre — la pantalla dibujada de un reloj
    }

    private func line(_ text: String, _ font: Font, _ color: Color, y: CGFloat) -> some View {
        Text(verbatim: text).font(font).foregroundStyle(color).lineLimit(1)
            .frame(width: 164, alignment: .leading) // diseño: libre — la pantalla dibujada de un reloj
            .offset(x: 25, y: y)
    }

    private func round(_ text: String) -> some View {
        Text(verbatim: text).font(.watchTrio(14)).foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.label))
            .frame(width: CenitButtonHeight.round, height: CenitButtonHeight.round)
            .background(Color(darkPlate: CenitColor.WatchDrawing.key), in: Circle())
    }
}
