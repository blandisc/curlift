import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// Gimnasios y discos: elegir el gimnasio activo o crear otro, los discos a escala (lleno: los hay; tocar uno lo quita o lo
/// pone; mantenerlo presionado dice cuántos pares hay), y lo demás: mancuernas, barras, poleas y máquinas, y lastre. Cénit
/// redondea cada peso de la sesión, la progresión y el programa a lo que hay en el gimnasio activo (`ActiveGym`). Se abre
/// desde Tú y desde "Gimnasio y discos" de Programa.
struct GymView: View {
    var onBack: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Query(sort: \Gym.createdAt) private var gyms: [Gym]

    @State private var naming: GymNaming?
    @State private var name = ""
    @State private var sheet: GymSheet?
    @State private var confirmsDelete = false

    private var active: Gym? { gyms.first(where: \.isActive) ?? gyms.first }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CenitSpacing.block) {
                ScreenHeader(title: Text("Gimnasios y discos"), subtitle: Text("Curlift redondea cada peso a lo que hay aquí."),
                             onBack: onBack)
                picker
                if let active {
                    let example = active.setup.equipment(for: .machine).rounded(23)
                    let input = MassText.native(active.unit.value(23), unit: active.unit)
                    let output = MassText.native(active.unit.value(example), unit: active.unit)
                    Text("En \(active.name), la máquina ajusta \(input) a \(output).")
                        .cenitText(.meta).fixedSize(horizontal: false, vertical: true)
                    plates(active)
                    others(active)
                }
            }
            .padding(.horizontal, CenitSpacing.screenMargin)
            .padding(.horizontal, CenitSpacing.inline)
            .padding(.bottom, CenitSpacing.screenBottom)
            .frame(maxWidth: sizeClass == .regular ? TuView.regularWidth : .infinity, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        // `-cenitScroll fondo` (capturas): abre al final.
        .defaultScrollAnchor(DemoClock.scrollTarget == "fondo" ? .bottom : .top)
        .cenitBalancedEdges()
        .cenitPushedPage()
        .foregroundStyle(CenitColor.label)
        .ownHeader()
        .task {
            // Sin gimnasios todavía: el primero con lo estándar ("Mi gimnasio"), para tener qué editar.
            if gyms.isEmpty { GymStore.create(name: String(localized: "Mi gimnasio"), context: context) }
        }
        .onChange(of: active?.setup) { GymStore.publish(context: context) }
        .alert(naming?.title ?? Text(verbatim: ""), isPresented: Binding { naming != nil } set: { if !$0 { naming = nil } }) {
            TextField(String(localized: "Nombre"), text: $name)
            Button("Ahora no", role: .cancel) {}
            Button("Guardar el nombre") { saveName() }
        }
        .cenitConfirm(isPresented: $confirmsDelete, title: Text("¿Borrar \(active?.name ?? "")?"),
                      message: Text("Tu historial se queda. Curlift redondeará con el otro gimnasio."),
                      confirm: Text("Borrar gimnasio"), cancel: Text("Conservar el gimnasio")) {
            if let active { GymStore.delete(active, context: context) }
        }
        .sheet(item: $sheet) { sheet in
            if let active { GymDetailSheet(sheet: sheet, gym: active) }
        }
    }

    // MARK: Gimnasio activo

    private enum Choice: Hashable { case gym(String), new }

    private var picker: some View {
        SegmentedCapsule(selection: Binding<Choice> {
            active.map { .gym($0.id) } ?? .new
        } set: { choice in
            switch choice {
            case .gym(let id): if let gym = gyms.first(where: { $0.id == id }) { GymStore.activate(gym, context: context) }
            case .new:
                name = ""
                naming = .new
            }
        }, options: gyms.map { .init(Choice.gym($0.id), title: Text($0.name)) } + [.init(.new, title: Text("+ Nuevo"))])
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityLabel(Text("Gimnasio activo"))
        .contextMenu { gymMenu }
        .accessibilityActions { gymMenu }
    }

    @ViewBuilder
    private var gymMenu: some View {
        if let active {
            Button("Cambiar nombre") {
                name = active.name
                naming = .rename
            }
            if gyms.count > 1 {
                Button("Borrar gimnasio", role: .destructive) { confirmsDelete = true }
            }
        }
    }

    private func saveName() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        switch naming {
        case .new: GymStore.create(name: trimmed, context: context)
        case .rename:
            active?.name = trimmed
            context.saveOrReport()
        case nil: break
        }
    }

    // MARK: Discos

    private func plates(_ gym: Gym) -> some View {
        // La sección de Entrenar, con su raya y su ícono.
        CenitSection(Text("Discos"), icon: "circle.circle") {
            PlateRack(gym.plates.map { plate in
                // Los discos están en la unidad del gimnasio: 45 lb es 45, no 20.4 kg.
                PlateRack.Item(weight: plate.weight, label: MassText.nativeNumber(plate.weight), isOn: plate.isAvailable,
                               accessibilityLabel: Text(GymText.plateAccessibility(plate, unit: gym.unit)))
            }) { weight in
                toggle(weight, in: gym)
            }
            .contextMenu { pairsMenu(gym) }
        } trailing: {
            Text("Lleno: los hay").cenitText(.meta)
        }
    }

    private func toggle(_ weight: Double, in gym: Gym) {
        var plates = gym.plates
        guard let index = plates.firstIndex(where: { $0.weight == weight }) else { return }
        plates[index].isAvailable.toggle()
        gym.plates = plates
        context.saveOrReport()
    }

    /// Cuántos pares de cada disco: sin límite o de 1 a 6.
    @ViewBuilder
    private func pairsMenu(_ gym: Gym) -> some View {
        ForEach(gym.plates.filter(\.isAvailable)) { plate in
            Menu(MassText.native(plate.weight, unit: gym.unit)) {
                Button { setPairs(nil, plate.weight, gym) } label: {
                    if plate.pairs == nil { Label("Alcanzan", systemImage: "checkmark") } else { Text("Alcanzan") }
                }
                ForEach(1...6, id: \.self) { count in
                    Button { setPairs(count, plate.weight, gym) } label: {
                        if plate.pairs == count { Label(GymText.pairs(count), systemImage: "checkmark") } else { Text(GymText.pairs(count)) }
                    }
                }
            }
        }
    }

    private func setPairs(_ pairs: Int?, _ weight: Double, _ gym: Gym) {
        var plates = gym.plates
        guard let index = plates.firstIndex(where: { $0.weight == weight }) else { return }
        plates[index].pairs = pairs
        gym.plates = plates
        context.saveOrReport()
    }

    // MARK: Lo demás

    private func others(_ gym: Gym) -> some View {
        RowGroup(Text("Lo demás"), icon: "dumbbell") {
            DisclosureRow(Text("Mancuernas"), value: Text(GymText.dumbbells(gym))) { sheet = .dumbbells }
            DisclosureRow(Text("Barras"), value: Text(GymText.bars(gym))) { sheet = .bars }
            DisclosureRow(Text("Máquinas"), value: Text(GymText.machines(gym))) { sheet = .machines }
            DisclosureRow(Text("Peso corporal"), value: Text(GymText.bodyweight(gym))) { sheet = .bodyweight }
            DisclosureRow(Text("Discos en"), value: Text(GymText.unitName(gym.unit))) { sheet = .unit }
        }
    }
}

private enum GymNaming: Identifiable {
    case new, rename
    var id: Int { self == .new ? 0 : 1 }
    var title: Text { self == .new ? Text("Gimnasio nuevo") : Text("Cambiar nombre") }
}

/// Las hojas de "Lo demás".
enum GymSheet: String, Identifiable {
    case dumbbells, bars, machines, bodyweight, unit
    var id: String { rawValue }
}

/// El texto de Gimnasios y discos. Los números de un gimnasio ya están en su unidad (`Gym.unit`): se muestran tal cual.
enum GymText {
    /// "2 a 40 kg, de 2 en 2" o "5 a 100 lb, de 5 en 5".
    static func dumbbells(_ gym: Gym) -> String {
        guard !gym.dumbbells.isEmpty else { return String(localized: "No hay") }
        let low = MassText.nativeNumber(gym.dumbbellMinimum)
        let high = MassText.native(gym.dumbbellMaximum, unit: gym.unit)
        let step = MassText.nativeNumber(gym.dumbbellStep)
        return String(localized: "\(low) a \(high), de \(step) en \(step)", comment: "Mancuernas: de cuánto a cuánto y el salto")
    }

    /// "Olímpica 20 kg · Z 10 kg".
    static func bars(_ gym: Gym) -> String {
        gym.bars.map { "\($0.localizedName) \(MassText.native($0.weight, unit: gym.unit))" }.joined(separator: " · ")
    }

    /// "De 2.5 en 2.5 kg".
    static func machines(_ gym: Gym) -> String {
        let step = MassText.nativeNumber(gym.machineStep)
        return String(localized: "De \(step) en \(step) \(MassText.symbol(gym.unit))", comment: "Incremento de poleas y máquinas")
    }

    /// "Kilos" o "Libras".
    static func unitName(_ unit: MassUnit) -> String {
        unit == .pounds ? String(localized: "Libras") : String(localized: "Kilos")
    }

    static func bodyweight(_ gym: Gym) -> String {
        gym.hasWeightBelt ? String(localized: "Con lastre") : String(localized: "Sin lastre")
    }

    static func pairs(_ count: Int) -> String { String(localized: "\(count) pares", comment: "Pares de un disco") }

    static func plateAccessibility(_ plate: GymPlate, unit: MassUnit) -> String {
        let weight = MassText.native(plate.weight, unit: unit)
        guard plate.isAvailable else { return String(localized: "Disco de \(weight), no lo hay") }
        guard let pairs = plate.pairs else { return String(localized: "Disco de \(weight), lo hay") }
        return String(localized: "Disco de \(weight), \(pairs) pares")
    }
}

/// Las hojas de Mancuernas, Barras, Máquinas y Peso corporal. Cambian el gimnasio activo al momento.
struct GymDetailSheet: View {
    let sheet: GymSheet
    @Bindable var gym: Gym
    private var unit: MassUnit { gym.unit }
    private var pounds: Bool { gym.unit == .pounds }

    @Environment(\.modelContext) private var context

    var body: some View {
        CenitSheetScreen {
            switch sheet {
            case .dumbbells: dumbbells
            case .bars: bars
            case .machines: machines
            case .bodyweight: bodyweight
            case .unit: unitChoice
            }
        }
        .onChange(of: gym.setup) {
            context.saveOrReport()
            GymStore.publish(context: context)
        }
    }

    private func row<V: Strideable & Sendable>(_ title: Text, value: Binding<V>, in range: ClosedRange<V>, step: V.Stride,
                                               format: @escaping (V) -> String) -> some View where V.Stride: Sendable {
        CenitAdaptiveRow {
            title.cenitFont(.bodyText).frame(maxWidth: .infinity, alignment: .leading)
            CenitStepper(title, value: value, in: range, step: step, format: format).fixedSize()
        }
    }

    private var dumbbells: some View {
        Group {
            SheetHeader(Text("Mancuernas"), subtitle: Text(GymText.dumbbells(gym)))
            // En libras las mancuernas van de 2.5 en 2.5 hasta 200; en kilos, de 0.5 en 0.5 hasta 100.
            let fine = pounds ? 2.5 : 0.5
            row(Text("Desde"), value: $gym.dumbbellMinimum, in: fine...gym.dumbbellMaximum, step: fine) { MassText.native($0, unit: unit) }
            row(Text("Hasta"), value: $gym.dumbbellMaximum, in: gym.dumbbellMinimum...(pounds ? 200 : 100), step: fine) { MassText.native($0, unit: unit) }
            row(Text("De cuánto en cuánto"), value: $gym.dumbbellStep, in: fine...(pounds ? 20 : 10), step: fine) { MassText.native($0, unit: unit) }
        }
    }

    private var bars: some View {
        Group {
            SheetHeader(Text("Barras"), subtitle: Text("La primera es la de los ejercicios con barra."))
            ForEach(Array(gym.bars.enumerated()), id: \.element.id) { index, bar in
                CenitAdaptiveRow {
                    Text(bar.localizedName).cenitFont(.bodyText).frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: CenitSpacing.group) {
                        CenitStepper(Text(bar.localizedName), value: Binding(get: { gym.bars[index].weight }, set: { value in
                            var bars = gym.bars
                            bars[index].weight = value
                            gym.bars = bars
                        }), in: pounds ? 5...70 : 2.5...30, step: pounds ? 5 : 2.5) { MassText.native($0, unit: unit) }
                            .fixedSize()
                        if gym.bars.count > 1 {
                            Button {
                                var bars = gym.bars
                                bars.remove(at: index)
                                gym.bars = bars
                            } label: {
                                Image(systemName: "minus.circle.fill").foregroundStyle(CenitColor.destructive)
                                    .cenitTouchTarget(text: .bodyText)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("Quitar \(bar.localizedName)"))
                        }
                    }
                }
            }
            let missing = GymBar.Kind.allCases.filter { kind in kind != .custom && !gym.bars.contains { $0.kind == kind } }
            if !missing.isEmpty {
                Menu {
                    ForEach(missing, id: \.self) { kind in
                        Button(GymBar(kind: kind, weight: GymBar.standardWeight(kind, unit: unit)).localizedName) {
                            gym.bars = gym.bars + [GymBar(kind: kind, weight: GymBar.standardWeight(kind, unit: unit))]
                        }
                    }
                } label: {
                    Text("Agregar barra")
                }
                .buttonStyle(.cenitCapsule(.secondary, size: .compact))
            }
        }
    }

    private var machines: some View {
        Group {
            SheetHeader(Text("Poleas y máquinas"), subtitle: Text("De cuánto en cuánto suben las placas."))
            SeparatedRows {
                ForEach(pounds ? [2.5, 5, 10, 15] : [1.0, 2.5, 5, 10], id: \.self) { step in
                    RadioRow(Text(MassText.native(step, unit: unit)), isOn: gym.machineStep == step) { gym.machineStep = step }
                }
            }
        }
    }

    /// En qué unidad están los discos de este gimnasio. Cambiarla pone lo estándar de esa unidad (los discos de libras no
    /// son los de kilos convertidos: 45 lb no es un disco de 20.4 kg).
    private var unitChoice: some View {
        Group {
            SheetHeader(Text("Discos en"), subtitle: Text("Cambiarla pone los discos, las barras y las mancuernas de siempre en esa unidad."))
            SeparatedRows {
                ForEach(MassUnit.allCases, id: \.self) { choice in
                    RadioRow(Text(GymText.unitName(choice)), isOn: gym.unit == choice) {
                        guard gym.unit != choice else { return }
                        gym.apply(.standard(for: choice))
                    }
                }
            }
        }
    }

    private var bodyweight: some View {
        Group {
            SheetHeader(Text("Peso corporal"))
            MonoToggle(Text("Lastre"), subtitle: Text("Cinturón o chaleco para dominadas y fondos. Sin lastre, Curlift no les sube peso."),
                       isOn: $gym.hasWeightBelt)
        }
    }
}
