import SwiftUI
import SwiftData
import HealthKit
import HealthKitUI
import Charts
import CenitCore
import CenitDesign

// MARK: - La ficha Cuerpo del bento

/// Lo que dibuja la ficha Cuerpo: la tendencia antes que el ruido y una escala honesta.
struct BodyTrend: Equatable {
    /// Los pesajes, de viejo a nuevo.
    let readings: [BodyMassReading]
    /// Tu promedio de 7 días en cada pesaje: la línea suave.
    let smooth: [Double]
    /// Lo más bajo y lo más alto que cubre la gráfica (con la meta adentro, y al menos `minSpan`).
    let low: Double
    let high: Double
    let goal: Double?

    /// La gráfica cubre al menos ±2 kg: 1.2 kg se ve como lo que es.
    static let minSpan = 4.0
    static let window: TimeInterval = 7 * 24 * 3600
    /// Más días que esto sin pesarte: la curva se apaga.
    static let staleDays = 14

    /// Un hueco largo entre dos lecturas: más de un mes sin pesarte.
    static let gap: TimeInterval = 30 * 24 * 3600
    /// Pocas lecturas: los puntos reales se marcan más.
    static let sparseCount = 8

    /// `gaps[i]`: entre la lectura `i - 1` y la `i` pasó más de `gap`. (crítica UX): con pocas lecturas casi todo era hueco
    /// y la curva entera salía punteada, como si fuera inventada. Entre dos pesajes reales la línea va firme (los puntos
    /// dicen dónde hubo dato); solo lo que va de tu último pesaje a hoy queda punteado (`isStale`).
    var gaps: [Bool] { readings.map { _ in false } }
    var isSparse: Bool { readings.count <= Self.sparseCount }
    /// La última lectura es de hace más de un mes: de ahí a hoy no hay datos.
    func isStale(now: Date) -> Bool { readings.last.map { now.timeIntervalSince($0.date) > Self.gap } ?? false }

    init(readings: [BodyMassReading], goal: Double?) {
        let sorted = readings.sorted { $0.date < $1.date }
        self.readings = sorted
        self.goal = goal
        smooth = sorted.map { reading in
            let near = sorted.filter { $0.date <= reading.date && reading.date.timeIntervalSince($0.date) < Self.window }
            return near.map(\.kilograms).reduce(0, +) / Double(max(1, near.count))
        }
        var values = sorted.map(\.kilograms)
        if let goal { values.append(goal) }
        let lo = values.min() ?? 0, hi = values.max() ?? 0
        let pad = max(0, Self.minSpan - (hi - lo)) / 2
        low = lo - pad
        high = hi + pad
    }

    /// De 0 (abajo) a 1 (arriba).
    func level(_ kilograms: Double) -> Double { high > low ? (kilograms - low) / (high - low) : 0.5 }

    /// Lo que falta para la meta (positivo: bajar; negativo: subir). Nil sin meta o sin peso.
    var toGoal: Double? {
        guard let goal, let last = readings.last?.kilograms else { return nil }
        return last - goal
    }

    /// Días desde el último pesaje.
    func daysSinceLast(now: Date) -> Int? {
        readings.last.map { WeekPlan.calendar.dateComponents([.day], from: WeekPlan.calendar.startOfDay(for: $0.date),
                                                              to: WeekPlan.calendar.startOfDay(for: now)).day ?? 0 }
    }
}

/// La ficha Cuerpo: arriba "Cuerpo" y cuándo te pesaste; tu peso en grande; el cambio con su flecha en rosa; la grasa (o tu
/// meta y cuánto falta) en una cápsula; y la mitad de abajo, la curva suave de orilla a orilla con tus pesajes como
/// puntitos tenues, tu peso de inicio y el de hoy en las puntas y, si hay meta, su raya. Sin verde ni rojo: bajar o subir
/// depende de tu meta.
struct BodyTile: View {
    let summary: BodyWeightSummary?
    let goal: Double?
    let now: Date
    /// Ya se leyó Salud y lo anotado: mientras no, la ficha no dice "sin datos" ni dibuja nada que luego cambie.
    var loaded = true
    /// La lectura que tocas al arrastrar sobre la curva; al soltar vuelve a la última. Tocar sin arrastrar abre la hoja.
    @State private var scrub: Int?

    static let lineWidth: CGFloat = 2
    static let dotSize: CGFloat = 4
    static let endDot: CGFloat = 7
    static let veil: Double = 0.26
    static let faint: Double = 0.7
    /// Lo que hay que mover el dedo para que cuente como arrastre (y no como toque que abre la hoja).
    static let dragStart: CGFloat = 6
    static let stale: Double = 0.4
    /// Lo que sube el peso de inicio sobre su punta de la curva.
    static let labelLift: CGFloat = 24
    /// La curva por llenar, sin datos.
    static let ghostHeight: CGFloat = 96

    var body: some View {
        let trend = BodyTrend(readings: summary?.readings ?? [], goal: goal)
        let days = trend.daysSinceLast(now: now)
        let stale = (days ?? 0) > BodyTrend.staleDays
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                CenitCardHeader(Text("Cuerpo"), size: .tile) {
                    // Cuándo te pesaste solo si ya pasó tiempo.
                    if stale, let last = trend.readings.last {
                        Text(verbatim: HistoryRow.when(last.date, now: now)).cenitText(.meta)
                    }
                }
                if let latest = summary?.latest {
                    let picked = scrub.flatMap { trend.readings.indices.contains($0) ? trend.readings[$0] : nil }
                    HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.line) {
                        Group {
                            if let picked {
                                Text(MassText.number(picked.kilograms))
                                    .contentTransition(.numericText(value: picked.kilograms))
                            } else {
                                // La primera vez del día cuenta desde cero.
                                CenitDailyCountUp(latest, key: "cuerpo", now: now) { MassText.number($0) }
                            }
                        }
                        .cenitFont(.heroNumber, numeric: true, rounded: true)
                        Text(verbatim: MassText.symbol()).cenitText(.supporting)
                    }
                    if let picked {
                        Text(verbatim: HistoryRow.when(picked.date, now: now)).cenitText(.meta)
                    } else if let change = summary?.change {
                        changeLine(change, latest: latest, span: Text("· 3 meses"))
                    } else if trend.readings.count >= 2, let first = trend.readings.first, let last = trend.readings.last {
                        // (crítica UX): con pocas lecturas no había cambio y el número quedaba solo; Tu fuerza sí dice
                        // cuánto cambió. Aquí, desde tu primer pesaje de la curva.
                        changeLine(last.kilograms - first.kilograms, latest: latest,
                                   span: Text("· desde \(first.date.formatted(.dateTime.month(.abbreviated)))"))
                    }
                    pill(trend)
                }
            }
            .padding([.horizontal, .top], CenitSpacing.group)
            if loaded, summary?.latest == nil, trend.readings.isEmpty {
                // Vacía: al centro, qué hacer y el botón; abajo, la curva por llenar, punteada. Ni un número falso ni una
                // curva inventada: lo punteado es lo que todavía no pasa.
                Spacer(minLength: CenitSpacing.item)
                VStack(spacing: CenitSpacing.group) {
                    Text("Anota tu peso o conecta Salud y aquí verás cómo cambia.")
                        .cenitText(.meta)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    // La ficha entera ya se toca: la etiqueta tiene el aspecto del botón del sistema sin ser otro botón.
                    Text("Anota tu peso").cenitCapsuleLook(.primary, size: .filter)
                }
                .padding(.horizontal, CenitSpacing.group)
                .frame(maxWidth: .infinity)
                Spacer(minLength: CenitSpacing.item)
                BodyCurveToFill().frame(height: HoyHowYouDo.bentoChart * 2)
                    .padding(.bottom, CenitSpacing.group)
            } else {
                Spacer(minLength: CenitSpacing.item)
            }
            if trend.readings.count >= 2 {
                chart(trend)
                    .opacity(stale ? Self.stale : 1)
                    .cenitReveal(delay: HoyHowYouDo.revealDelay)
            } else if summary?.latest != nil {
                // Con una sola lectura, la curva punteada que espera la siguiente, en lugar de un hueco.
                BodyCurveToFill().frame(height: HoyHowYouDo.bentoChart * 2)
                    .padding(.bottom, CenitSpacing.group)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func changeLine(_ change: Double, latest: Double, span: Text) -> some View {
        HStack(spacing: CenitSpacing.line) {
            Text(verbatim: "\(change < 0 ? "↓" : change > 0 ? "↑" : "=") \(MassText.string(abs(change)))")
                .cenitFont(.supporting, weight: .semibold, numeric: true, rounded: true)
                .foregroundStyle(Self.changeColor(change: change, latest: latest, goal: goal))
            span.cenitText(.meta)
        }
    }

    /// El color del cambio: bajar no es malo ni bueno por sí solo. Sin meta, gris; con meta, verde si vas hacia ella y gris
    /// si te alejas. Nunca el rosa del tema, que se leía como alarma.
    static func changeColor(change: Double, latest: Double, goal: Double?) -> Color {
        towardGoal(change: change, latest: latest, goal: goal) ? CenitColor.Progress.week.color : CenitColor.secondaryLabel
    }

    /// Si el cambio te acerca a tu meta de peso (sin meta, nunca).
    static func towardGoal(change: Double, latest: Double, goal: Double?) -> Bool {
        guard let goal, change != 0 else { return false }
        return abs(latest - goal) < abs(latest - change - goal)
    }

    /// La grasa; con meta, la meta y cuánto falta.
    @ViewBuilder
    private func pill(_ trend: BodyTrend) -> some View {
        let text: String? = {
            if let goal, let left = trend.toGoal {
                if abs(left) < 0.25 { return String(localized: "Meta \(MassText.string(goal)) · lograda", comment: "Cuerpo: meta lograda") }
                return String(localized: "Meta \(MassText.string(goal)) · faltan \(MassText.string(abs(left)))",
                              comment: "Cuerpo: Meta 76 kg · faltan 2.4 kg")
            }
            return summary?.bodyFat.map { String(localized: "\(BodyMetric.bodyFat.text($0)) grasa", comment: "La fila Cuerpo: 18.4 % grasa") }
        }()
        if let text {
            CenitPill(Text(verbatim: text))
                .padding(.top, CenitSpacing.inline)
        }
    }

    /// La curva de orilla a orilla, con su inicio, su fin y la raya de la meta.
    private func chart(_ trend: BodyTrend) -> some View {
        let start = trend.readings.first?.date ?? now
        let span = max(1, now.timeIntervalSince(start))
        let color = CenitColor.Topic.body.color
        return VStack(spacing: CenitSpacing.line) {
            GeometryReader { proxy in
                let size = proxy.size
                let point: (Date, Double) -> CGPoint = { date, kilograms in
                    // Con pocas lecturas el primer punto se ve entero (antes quedaba cortado en la orilla).
                    CGPoint(x: Self.curveX(date.timeIntervalSince(start) / span, width: size.width,
                                           inset: trend.isSparse ? CenitCurve.halo / 2 : 0),
                            y: size.height * CGFloat(1 - trend.level(kilograms)))
                }
                // La línea pasa por cada pesaje real, con su punto.
                let line = trend.readings.map { point($0.date, $0.kilograms) }
                ZStack(alignment: .topLeading) {
                    Canvas { context, _ in
                        guard !line.isEmpty else { return }
                        CenitCurve.fill(line, color: color, height: size.height, edge: size.width, gaps: trend.gaps, in: &context)
                        CenitCurve.start(line, width: size.width, in: &context)
                        CenitCurve.dots(line, color: color, sparse: trend.isSparse, in: &context)
                        if let goal = trend.goal {
                            let y = size.height * CGFloat(1 - trend.level(goal))
                            var rule = Path()
                            rule.move(to: CGPoint(x: 0, y: y))
                            rule.addLine(to: CGPoint(x: size.width, y: y))
                            context.stroke(rule, with: .color(CenitColor.secondaryLabel), style: CenitCurve.goalRule)
                        }
                        if let index = scrub, line.indices.contains(index) {
                            var rule = Path()
                            rule.move(to: CGPoint(x: line[index].x, y: 0))
                            rule.addLine(to: CGPoint(x: line[index].x, y: size.height))
                            context.stroke(rule, with: .color(CenitColor.secondaryLabel), style: CenitCurve.scrubRule)
                        }
                        // Curva suave por las lecturas, punteada en los huecos largos y hasta hoy si la última es vieja: lo
                        // punteado es donde no hubo datos.
                        CenitCurve.line(line, gaps: trend.gaps, color: color, width: Self.lineWidth, in: &context)
                        if trend.isStale(now: now), let last = line.last {
                            var tail = Path()
                            tail.move(to: last)
                            tail.addLine(to: CGPoint(x: size.width, y: last.y))
                            context.stroke(tail, with: .color(color.opacity(CenitCurve.gapOpacity)),
                                           style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round, dash: CenitCurve.gapDash))
                        }
                        // El punto de hoy es una vista aparte (aparece con rebote); el tocado se dibuja aquí.
                        if let index = scrub, line.indices.contains(index) { CenitCurve.end(line[index], color: color, in: &context) }
                    }
                    .contentShape(Rectangle())
                    // Arrastrar de lado recorre los pesajes; un toque sin arrastre sigue abriendo la hoja.
                    .simultaneousGesture(
                        DragGesture(minimumDistance: Self.dragStart)
                            .onChanged { value in
                                let nearest = line.indices.min { abs(line[$0].x - value.location.x) < abs(line[$1].x - value.location.x) }
                                if nearest != scrub { scrub = nearest }
                            }
                            .onEnded { _ in withAnimation(CenitMotion.tick) { scrub = nil } }
                    )
                    .sensoryFeedback(.selection, trigger: scrub)
                    if let last = line.last {
                        CenitCurveEnd(color: color, delay: CenitCurveEnd.delay(afterReveal: HoyHowYouDo.revealDelay))
                            .opacity(scrub == nil ? 1 : 0)
                            .position(last)
                            .allowsHitTesting(false)
                    }
                    if let first = trend.readings.first {
                        Text(MassText.number(first.kilograms)).cenitText(.meta, numeric: true)
                            .padding(.leading, CenitSpacing.group)
                            .offset(y: Self.labelY(line.first?.y ?? 0))
                    }
                }
            }
            HStack {
                Text(verbatim: start.formatted(.dateTime.month(.abbreviated)).replacingOccurrences(of: ".", with: ""))
                Spacer(minLength: CenitSpacing.item)
                Text("hoy")
            }
            .cenitText(.meta)
            .padding(.horizontal, CenitSpacing.group)
            .padding(.bottom, CenitSpacing.item)
        }
        .padding(.top, CenitSpacing.group)
        .frame(minHeight: HoyHowYouDo.bentoChart * 3)
        .accessibilityHidden(true)
    }

    /// La x de la curva de la ficha: sale desde la orilla izquierda (la curva sangra) y termina a medio halo de la derecha,
    /// para que el punto de hoy no se corte.
    static func curveX(_ fraction: Double, width: CGFloat, inset: CGFloat = 0) -> CGFloat {
        inset + (width - inset - CenitCurve.halo / 2) * CGFloat(min(1, max(0, fraction)))
    }

    /// El peso de inicio va arriba de su punta; si no cabe (la curva pega arriba), debajo.
    static func labelY(_ lineY: CGFloat) -> CGFloat {
        lineY >= labelLift ? lineY - labelLift : lineY + labelGap
    }

    static let labelGap: CGFloat = 6
}

/// Tu peso meta, en la hoja de Cuerpo: ponerla, cambiarla o quitarla. La corona de pasos es de medio kilo (o una libra).
struct BodyGoalEditor: View {
    let current: Double?
    let goal: Double?
    let save: (Double?) -> Void

    @State private var value: Double = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        CenitSheetScreen(Text("Tu peso meta"), pinned: true) {
            HoySheetClose { dismiss.closingKeyboard() }
        } content: {
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                Text(MassText.number(value)).cenitFont(.heroNumber, numeric: true, rounded: true)
                    .contentTransition(.numericText(value: value))
                Text(verbatim: MassText.symbol()).cenitText(.supporting)
            }
            .frame(maxWidth: .infinity)
            HStack(spacing: CenitSpacing.group) {
                CapsuleButton("−", role: .secondary, fullWidth: true) {
                    withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { value = max(30, value - step) }
                }
                .accessibilityLabel(Text("Menos peso"))
                .disabled(value <= 30)
                CapsuleButton("+", role: .secondary, fullWidth: true) {
                    withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { value += step }
                }
                .accessibilityLabel(Text("Más peso"))
            }
            if let current {
                let left = current - value
                Text(abs(left) < 0.25 ? String(localized: "Es tu peso de hoy")
                     : String(localized: "\(left > 0 ? String(localized: "Bajar") : String(localized: "Subir")) \(MassText.string(abs(left))) desde hoy",
                              comment: "Meta de peso: Bajar 2.4 kg desde hoy"))
                    .cenitText(.supporting)
                    .frame(maxWidth: .infinity)
            }
        } footer: {
            CapsuleButton("Guardar", fullWidth: true) { save(value); dismiss.closingKeyboard() }
            // Una salida sin cambiar nada.
            CapsuleButton(goal == nil ? "Seguir sin meta" : "Conservar la meta", role: .secondary, fullWidth: true) { dismiss.closingKeyboard() }
            if goal != nil {
                CapsuleButton("Quitar la meta", role: .secondary, fullWidth: true) { save(nil); dismiss.closingKeyboard() }
            }
        }
        .onAppear { value = goal ?? (current.map { ($0 * 2).rounded() / 2 } ?? 75) }
    }

    /// Medio kilo, o una libra.
    private var step: Double { WeightDisplay.unit == .pounds ? 0.45359237 : 0.5 }
}

/// Anotar o corregir tu peso: el número en grande se escribe (teclado numérico) o se mueve de una décima con − y +, en la
/// unidad que eliges (kilos o libras); se guarda en kilos. También va a Apple Salud. Si Cénit todavía no tiene ese permiso,
/// se pide aquí al guardar (en contexto, `healthDataAccessRequest`: desde una hoja, `requestAuthorization` no se ve); si se
/// negó, se guarda solo en Cénit y la hoja lo dice con "Dar permiso en Salud".
struct BodyWeightEditor: View {
    let title: Text
    let subtitle: Text
    /// Con qué empieza (tu última lectura); nil deja el campo vacío.
    let kilograms: Double?
    let save: (Double) -> Bool
    /// Quitar la anotación (nil si todavía no hay).
    var delete: (() -> Bool)?

    @State private var failed = false
    @State private var shown: Double?
    @State private var initialWeight: Double?
    @State private var confirmingDiscard = false
    @State private var confirmingDelete = false
    /// Qué pasa en Salud al guardar.
    @State private var permission: BodyWeightHealth.Permission = .saves
    /// Pide el permiso de guardar el peso, en contexto.
    @State private var healthRequest = false
    /// Lo que se guarda cuando termina de pedir el permiso.
    @State private var pendingSave: Double?
    @FocusState private var typing: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    private static let store = HKHealthStore()

    /// Una décima en la unidad que se ve.
    static let step = 0.1
    static func initial(today: BodyWeightEntry?, latest: Double?, in context: ModelContext) -> Double? {
        today?.kilograms ?? latest ?? (try? context.fetch(FetchDescriptor<UserProfile>()).first?.bodyMassKilograms)
    }
    /// El ancho de la raya bajo el número.
    static let underline: CGFloat = 120

    /// Lo que se ve (en la unidad elegida, a una décima) de unos kilos.
    static func shown(_ kilograms: Double, unit: MassUnit = WeightDisplay.unit) -> Double {
        (unit.value(kilograms) * 10).rounded() / 10
    }

    /// Lo que se guarda (kilos) de lo que se ve; nil fuera de lo que pesa una persona.
    static func kilograms(_ shown: Double, original: Double? = nil, unit: MassUnit = WeightDisplay.unit) -> Double? {
        // Guardar sin cambios en libras conserva los kilos exactos del perfil.
        let kilograms = original.flatMap { Self.shown($0, unit: unit) == shown ? $0 : nil } ?? unit.kilograms(shown)
        return BodyWeightLog.range.contains(kilograms) ? kilograms : nil
    }

    var body: some View {
        let value = shown.flatMap { Self.kilograms($0, original: kilograms) }
        let valid = value != nil
        let changed = shown != initialWeight
        CenitSheetScreen(title, subtitle: subtitle, pinned: true) {
            HoySheetClose {
                if changed { typing = false; confirmingDiscard = true } else { dismiss.closingKeyboard() }
            }
            .disabled(pendingSave != nil)
        } content: {
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                // El campo mide lo que su número (un texto igual, oculto): la unidad queda junto a él.
                Text(verbatim: shown?.formatted(.number.precision(.fractionLength(0...1))) ?? "000")
                    .cenitFont(.heroNumber, numeric: true, rounded: true)
                    .hidden()
                    .overlay {
                        TextField(value: $shown, format: FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1)),
                                  prompt: Text(verbatim: "—")) {
                            title
                        }
                        .keyboardType(.decimalPad)
                        .focused($typing)
                        .multilineTextAlignment(.center)
                        .cenitFont(.heroNumber, numeric: true, rounded: true)
                    }
                Text(verbatim: MassText.symbol()).cenitText(.supporting)
            }
            .frame(maxWidth: .infinity)
            // Que se note que el número se escribe: una raya bajo él (como el peso en la sesión) y la pista de tocarlo.
            .overlay(alignment: .bottom) {
                Capsule().fill(typing ? CenitColor.Topic.body.color : CenitColor.separator)
                    .frame(width: Self.underline, height: CenitStroke.hairline)
                    .offset(y: CenitSpacing.inline)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .onTapGesture { typing = true }
            .accessibilityHint(Text("Toca el número para escribirlo"))
            Text("Toca el número para escribirlo").cenitText(.meta).frame(maxWidth: .infinity)
            .toolbar {
                if typing {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Listo") { typing = false }.fontWeight(.semibold)
                    }
                }
            }
            HStack(spacing: CenitSpacing.group) {
                CapsuleButton("−", role: .secondary, fullWidth: true) { nudge(-Self.step) }
                    .accessibilityLabel(Text("Una décima menos"))
                CapsuleButton("+", role: .secondary, fullWidth: true) { nudge(Self.step) }
                    .accessibilityLabel(Text("Una décima más"))
            }
            .disabled(shown == nil)
            if failed {
                Text("No se pudo guardar").cenitFont(.supporting)
                    .foregroundStyle(CenitColor.destructive)
                    .frame(maxWidth: .infinity)
            } else {
                Text(valid ? Self.healthLine(permission)
                     : String(localized: "Escribe un peso entre \(MassText.string(BodyWeightLog.range.lowerBound)) y \(MassText.string(BodyWeightLog.range.upperBound))",
                              comment: "Tu peso: Escribe un peso entre 20 kg y 350 kg"))
                    .cenitText(.supporting)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if valid, !failed, permission == .denied {
                // Negado: iOS ya no vuelve a mostrar su hoja; el permiso se da en Salud.
                CapsuleButton("Dar permiso en Salud", role: .secondary, size: .compact) { openURL(HealthStatus.healthAppURL) }
                    .frame(maxWidth: .infinity)
            }
        } footer: {
            CapsuleButton("Guardar", fullWidth: true) {
                guard let kilograms = value else { return }
                if permission == .asks, HealthServices.mode == .healthKit {
                    // El permiso nuevo se pide aquí, al guardar; lo anotado se guarda conteste lo que conteste.
                    pendingSave = kilograms
                    healthRequest.toggle()
                    return
                }
                finish(save(kilograms))
            }
            .disabled(!valid || pendingSave != nil)
            // Guardar manda; Cancelar sobra (la hoja se cierra deslizando) y quitar va como acción de texto en rojo, como
            // "Borrar esta serie".
            if delete != nil {
                Button { confirmingDelete = true } label: {
                    Text("Quitar esta anotación")
                        .cenitFont(.rowTitle)
                        .foregroundStyle(CenitColor.destructive)
                        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.compact)
                        .contentShape(Capsule())
                }
                .buttonStyle(.cenitPress)
                .disabled(pendingSave != nil)
            }
        }
        .onChange(of: shown) { failed = false }
        .interactiveDismissDisabled(changed || pendingSave != nil)
        .cenitConfirm(isPresented: $confirmingDiscard, title: Text("¿Descartar los cambios?"),
                      confirm: Text("Descartar"), cancel: Text("Seguir editando")) { dismiss.closingKeyboard() }
        .cenitConfirm(isPresented: $confirmingDelete, title: Text("¿Quitar esta anotación?"),
                      message: permission == .saves
                        ? Text("Se borra de Curlift y de Apple Salud. Las lecturas de tu báscula o de otras apps no cambian.")
                        : Text("Se borra de Curlift. Tus lecturas de Apple Salud no cambian."),
                      confirm: Text("Quitar la anotación"), cancel: Text("Conservarla")) {
            if let delete { finish(delete()) }
        }
        .healthDataAccessRequest(store: Self.store, shareTypes: HealthKitAuthorizer.weightShareTypes,
                                 readTypes: HealthKitAuthorizer.weightReadTypes, trigger: healthRequest) { _ in
            Task { @MainActor in
                permission = HealthServices.bodyMassPermission
                guard let kilograms = pendingSave else { return }
                pendingSave = nil
                finish(save(kilograms))
            }
        }
        .onAppear {
            if initialWeight == nil, let kilograms {
                initialWeight = Self.shown(kilograms)
                shown = initialWeight
            }
            permission = HealthServices.bodyMassPermission
        }
    }

    private func finish(_ saved: Bool) {
        failed = !saved
        if saved { dismiss.closingKeyboard() }
    }

    /// Lo que dice la hoja de dónde queda tu peso.
    static func healthLine(_ permission: BodyWeightHealth.Permission) -> String {
        switch permission {
        case .saves: String(localized: "Se guarda en Curlift y en Apple Salud.")
        case .asks: String(localized: "Se guarda en Curlift. Al guardar, Curlift te pide permiso para ponerlo también en Apple Salud.")
        case .denied: String(localized: "Se guarda solo en Curlift: Apple Salud no tiene permiso para tu peso.")
        case .unavailable: String(localized: "Se guarda solo en Curlift: este equipo no tiene Apple Salud.")
        }
    }

    private func nudge(_ delta: Double) {
        typing = false
        guard let base = shown else { return }
        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { shown = ((base + delta) * 10).rounded() / 10 }
    }
}

/// La curva de Cuerpo por llenar: punteada y tenue en rosa, donde irá tu peso cuando conectes Apple Salud.
struct BodyCurveToFill: View {
    static let dash: [CGFloat] = [4, 5]
    static let opacity = 0.45

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            var path = Path()
            path.move(to: CGPoint(x: 0, y: h * 0.25))
            path.addCurve(to: CGPoint(x: w * 0.42, y: h * 0.48), control1: CGPoint(x: w * 0.15, y: h * 0.2),
                          control2: CGPoint(x: w * 0.25, y: h * 0.46))
            path.addCurve(to: CGPoint(x: w, y: h * 0.78), control1: CGPoint(x: w * 0.62, y: h * 0.5),
                          control2: CGPoint(x: w * 0.82, y: h * 0.7))
            context.stroke(path, with: .color(CenitColor.Topic.body.color.opacity(Self.opacity)),
                           style: StrokeStyle(lineWidth: BodyTile.lineWidth, lineCap: .round, dash: Self.dash))
        }
        .accessibilityHidden(true)
    }
}
