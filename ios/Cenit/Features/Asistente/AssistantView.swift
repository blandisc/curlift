import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitConnect

/// Tu asistente v1: "Por revisar" (una tarjeta por cambio propuesto, con Descartar y Aplicar), "Cambios recientes" (quién y
/// cuándo, con Deshacer o Rehacer) y "Modelos" (el del iPhone y un modelo externo). Se abre desde Tú → Tu asistente.
struct AssistantView: View {
    var onBack: () -> Void
    /// Abrir la hoja del modelo externo al llegar (`-cenitScreen asistente-conectar`).
    var opensConnector = false
    /// "Pregúntale": abre el Chat con tu asistente.
    var onAsk: (() -> Void)?

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model: AssistantModel?
    @State private var connecting = false

    var body: some View {
        Group {
            if let model {
                content(model)
            } else {
                Color.clear.onAppear {
                    model = AssistantModel(context: context, now: app.now)
                    if opensConnector, ConnectorServices.externalEnabled { connecting = true }
                    #if DEBUG
                    if opensConnector, DemoScreen.fromLaunchArguments() == .asistenteConectar,
                       AssistantDemo.isOffline(ConnectorServices.settings) {
                        connecting = true
                    }
                    #endif
                }
            }
        }
        .cenitBalancedEdges()
        .cenitScreenBackground(ground: true)
        .foregroundStyle(CenitColor.label)
        .ownHeader()
        .sheet(isPresented: $connecting, onDismiss: { model?.reload() }) {
            if let model { ExternalModelSheet(settings: model.connector) }
        }
    }

    private func content(_ model: AssistantModel) -> some View {
        @Bindable var model = model
        return ScrollView {
            VStack(alignment: .leading, spacing: CenitSpacing.block) {
                ScreenHeader(title: Text("Tu asistente"),
                             subtitle: AssistantServices.link.isAvailable ? Text("Lo que cambió Siri y lo que proponen Claude y ChatGPT.")
                                : Text("Lo que Siri o un modelo cambió en tus rutinas. Lo grande espera tu sí."), onBack: onBack)
                if let onAsk {
                    DisclosureRow(Text("Pregúntale"), subtitle: Text("Pregunta o pide un cambio; lo grande espera tu sí"), action: onAsk)
                }
                if let problem = model.problem {
                    Text(problem)
                        .cenitFont(.supporting)
                        .foregroundStyle(CenitColor.destructive)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.updatesFrequently)
                }
                if !model.pending.isEmpty { pending(model) }
                recent(model)
                models(model)
            }
            .padding(.horizontal, CenitSpacing.screenMargin)
            .padding(.horizontal, CenitSpacing.inline)
            .padding(.bottom, CenitSpacing.screenBottom)
            .frame(maxWidth: sizeClass == .regular ? TuView.regularWidth : .infinity, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .defaultScrollAnchor(DemoClock.scrollTarget == "fondo" ? .bottom : .top)
    }

    private var motion: Animation { CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion) }

    // MARK: Por revisar

    private func pending(_ model: AssistantModel) -> some View {
        CenitSection(Text("Por revisar"), icon: "tray") {
            ForEach(model.pending) { row in
                VStack(alignment: .leading, spacing: CenitSpacing.group) {
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        Text(row.byline).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                        Text(row.title).cenitFont(.rowTitle)
                        if let detail = row.detail {
                            Text(detail).cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                    if let compare = row.compare { ProposalCompare(compare: compare) }
                    let buttons = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(spacing: CenitSpacing.item))
                        : AnyLayout(HStackLayout(spacing: CenitSpacing.item))
                    buttons {
                        // Lo que mide: con dos mitades iguales, en el Duo cerrado «Aplicar el cambio» se encogía.
                        Button { withAnimation(motion) { model.discard(row.id) } } label: {
                            Text("Descartar").frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil)
                        }
                        .buttonStyle(.cenitCapsule(.secondary, size: .compact, fullWidth: typeSize.isAccessibilitySize))
                        .accessibilityHint(Text("No se cambia nada"))
                        Button { withAnimation(motion) { model.apply(row.id) } } label: {
                            Text("Aplicar el cambio").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.cenitCapsule(.primary, size: .compact, fullWidth: true, wraps: true))
                        .accessibilityHint(Text("Aplica el cambio en tus rutinas"))
                    }
                }
                .padding(CenitSpacing.cardPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CenitColor.card, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            }
        }
    }

    // MARK: Cambios recientes

    private func recent(_ model: AssistantModel) -> some View {
        // Las secciones de Entrenar, con su raya y su ícono.
        CenitSection(Text("Cambios recientes"), icon: "clock.arrow.circlepath") {
          VStack(alignment: .leading, spacing: 0) {
            if model.recent.isEmpty {
                Text("Cuando Siri o un modelo cambie algo, aparece aquí y lo puedes deshacer.")
                    .cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CenitSpacing.inline)
                    .cenitListRow()
            }
            ForEach(Array(model.recent.enumerated()), id: \.element.id) { index, row in
                recentRow(row, model: model)
                    .overlay(alignment: .top) {
                        if index > 0 { CenitSeparator() }
                    }
            }
          }
        }
    }

    private func recentRow(_ row: AssistantChangeRow, model: AssistantModel) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.item))
            : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
        return layout {
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                Text(row.title).cenitFont(.bodyText)
                Text(row.byline).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            switch row.action {
            case .undo:
                Button("Deshacer") { withAnimation(motion) { model.undo(row.id) } }
                    .buttonStyle(.cenitCapsule(.secondary, size: .filter))
                    .accessibilityLabel(Text("Deshacer: \(row.title)"))
            case .redo:
                Button("Rehacer") { withAnimation(motion) { model.redo(row.id) } }
                    .buttonStyle(.cenitCapsule(.secondary, size: .filter))
                    .accessibilityLabel(Text("Rehacer: \(row.title)"))
            case .none:
                EmptyView()
            }
        }
        .cenitListRow()
        .padding(.horizontal, CenitSpacing.inline)
    }

    // MARK: Modelos

    private func models(_ model: AssistantModel) -> some View {
        @Bindable var model = model
        return CenitSection(Text("Modelos"), icon: "cpu") {
          VStack(alignment: .leading, spacing: 0) {
            MonoToggle(Text("El del iPhone"), subtitle: Text("Explica subidas, resume y lee planes. Nada sale del teléfono."),
                       isOn: $model.usesOnDeviceModel)
                .cenitListRow()
                .padding(.horizontal, CenitSpacing.inline)
            if ConnectorServices.externalEnabled {
                DisclosureRow(Text("Un modelo externo"), subtitle: Text("Con tu clave, del iPhone al proveedor"),
                              value: Text(model.externalValue)) { connecting = true }
                    .overlay(alignment: .top) { CenitSeparator() }
            }
          }
        }
    }
}

// MARK: - Un modelo externo

/// La hoja "Un modelo externo": el proveedor, tu clave con Probar ("se guarda en el Llavero de este iPhone"), qué puede ver
/// (rutinas y planes, tu historial y datos de salud, aparte y apagado por omisión) y "Quitar la conexión". Todo sobre
/// `ConnectorSettings`.
struct ExternalModelSheet: View {
    let settings: ConnectorSettings

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var kind: ConnectorProvider.Kind = .deepseek
    @State private var keyText = ""
    @State private var editingKey = false
    @State private var customURL = ""
    @State private var customModel = ""
    @State private var urlError = false
    @State private var askingHealth = false
    @State private var healthRecipient: ConnectorProvider?
    @State private var permissionFailed = false
    @State private var confirmingRemoval = false
    @State private var saveError = false

    var body: some View {
        CenitSheetScreen(fit: .large) {
            header
            SegmentedCapsule(selection: kindBinding, options: [
                .init(ConnectorProvider.Kind.deepseek, title: Text(verbatim: "DeepSeek")),
                .init(.openai, title: Text(verbatim: "OpenAI")),
                .init(.custom, title: Text("Otro", comment: "Un modelo externo: otro proveedor")),
            ])
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .accessibilityLabel(Text("Proveedor"))
            if kind == .custom { customFields }
            keyField
            permissions
            if permissionFailed {
                Text("No se pudo cambiar el permiso. Revisa el proveedor y vuelve a intentarlo.")
                    .cenitFont(.meta).foregroundStyle(CenitColor.destructive)
            }
            explains
            if settings.status != .off {
                Button(role: .destructive) { confirmingRemoval = true } label: {
                    Text("Quitar la conexión").cenitFont(.bodyText).foregroundStyle(CenitColor.destructive)
                        .cenitTouchTarget(text: .bodyText)
                }
                .buttonStyle(.plain)
                .padding(.vertical, CenitSpacing.inline)
            }
        }
        .disabled(settings.testState == .testing)
        .onAppear(perform: load)
        .cenitConfirm(isPresented: $confirmingRemoval, title: Text("¿Quitar la conexión?"),
                      message: Text("Se borra tu clave del Llavero y Curlift deja de mandar datos a este proveedor."),
                      confirm: Text("Quitar la conexión"), cancel: Text("Mantener la conexión")) {
            settings.disconnect()
            connectionChanged()
            keyText = ""
            editingKey = false
        }
        .cenitConfirm(isPresented: $askingHealth, title: Text("Datos de salud"),
                      message: Text(settings.healthStatement.text(english: AppLanguage.isEnglish)),
                      confirm: Text("Permitir datos de salud"), cancel: Text("Ahora no"), role: .normal) {
            guard let healthRecipient, settings.provider == healthRecipient else {
                permissionFailed = true
                return
            }
            settings.allowHealth()
            permissionFailed = !settings.isAllowed(.health)
            connectionChanged()
        }
        // Qué pasó, qué sigue igual y el arreglo ("Reintentar"), nunca un "OK" mudo.
        .alert(Text("No se pudo guardar la clave"), isPresented: $saveError) {
            Button("Reintentar") { commitKeyIfTyped() }
            Button("Ahora no", role: .cancel) {}
        } message: {
            Text("El Llavero del iPhone no la aceptó. Tu clave sigue escrita: vuelve a intentarlo.")
        }
    }

    private var header: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.group))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CenitSpacing.group))
        return layout {
            SheetHeader(Text("Un modelo externo"), subtitle: Text("Va del iPhone al proveedor, sin pasar por Curlift"))
            Button("Listo") {
                if kind == .custom, customDirty, keyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    saveCustom()
                } else {
                    commitKeyIfTyped()
                }
                guard !saveError, !urlError else { return }
                dismiss.closingKeyboard()
            }
            .buttonStyle(.cenitCapsule(.primary, size: .filter))
            .fixedSize()
        }
    }

    private func connectionChanged() {
        ChatStore.reset()
        InsightServices.reconfigure()
    }

    private var kindBinding: Binding<ConnectorProvider.Kind> {
        Binding(get: { kind }) { newValue in
            permissionFailed = false
            urlError = false
            kind = newValue
            keyText = ""
            editingKey = false
            if newValue != .custom || settings.provider(.custom) != nil {
                settings.select(newValue)
                connectionChanged()
            }
        }
    }

    private func load() {
        kind = settings.selectedKind ?? .deepseek
        customURL = settings.config.customBaseURL.replacingOccurrences(of: "https://", with: "")
        customModel = settings.config.customModel
    }

    // MARK: Otro

    private var customFields: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            Text("Dirección y modelo").cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
            field(TextField(String(localized: "api.ejemplo.com/v1"), text: $customURL)
                .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                .onSubmit(saveCustom))
            field(TextField(String(localized: "Modelo"), text: $customModel)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .onSubmit(saveCustom))
            if urlError {
                Text("La dirección tiene que empezar con https://.").cenitFont(.meta).foregroundStyle(CenitColor.destructive)
            }
        }
    }

    private var customDirty: Bool {
        kind == .custom && ((ProviderURL.parse(customURL)?.absoluteString ?? customURL) != settings.config.customBaseURL ||
            customModel.trimmingCharacters(in: .whitespacesAndNewlines) != settings.config.customModel)
    }

    private func saveCustom() {
        do throws(ConnectorSettings.SettingsError) {
            try settings.setCustomURL(customURL)
            settings.setModel(customModel, for: .custom)
            settings.select(.custom)
            connectionChanged()
            urlError = false
        } catch {
            urlError = true
        }
    }

    private func field(_ content: some View) -> some View {
        content
            .cenitFont(.bodyText)
            .padding(.horizontal, CenitSpacing.screenMargin)
            .frame(minHeight: CenitButtonHeight.primary)
            .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
    }

    // MARK: Tu clave

    private var hasKey: Bool { settings.provider(kind) != nil && settings.hasKey(kind) }

    private var keyField: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            Text("Tu clave").cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
            HStack(spacing: CenitSpacing.item) {
                if hasKey, !editingKey {
                    Button { editingKey = true } label: {
                        Text(verbatim: settings.maskedKey(kind) ?? "")
                            .cenitFont(.bodyText)
                            .monospaced()
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .cenitTouchTarget(text: .bodyText)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Tu clave, guardada"))
                    .accessibilityHint(Text("Toca para cambiarla"))
                    Button("Probar") { Task { await settings.test() } }
                        .buttonStyle(.cenitCapsule(.outline, size: .filter))
                        .background(CenitColor.sheet, in: Capsule())
                        .disabled(settings.testState == .testing || customDirty)
                } else {
                    SecureField(String(localized: "Pega tu clave"), text: $keyText)
                        .textContentType(.password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit(commitKeyIfTyped)
                        .frame(maxWidth: .infinity)
                    Button("Guardar") { commitKeyIfTyped() }
                        .buttonStyle(.cenitCapsule(.outline, size: .filter))
                        .background(CenitColor.sheet, in: Capsule())
                        .disabled(keyText.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .cenitFont(.bodyText)
            .padding(.leading, CenitSpacing.screenMargin)
            .padding(.trailing, CenitSpacing.item)
            .frame(minHeight: CenitButtonHeight.primary)
            .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
            Text(keyFootnote)
                .cenitFont(.meta)
                .foregroundStyle(isFailure ? CenitColor.destructive : CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    private var isFailure: Bool { if case .failed = settings.testState { true } else { false } }

    private var keyFootnote: String {
        let stored = String(localized: "Se guarda en el Llavero de este iPhone.")
        switch settings.testState {
        case .idle: return stored
        case .testing: return stored + " " + String(localized: "Probando…")
        case .succeeded(_, let seconds):
            let time = seconds.formatted(.number.precision(.fractionLength(1)).locale(AppLanguage.locale))
            return stored + " " + String(localized: "Funciona: respondió en \(time) s.")
        case .failed(let error):
            return error.message(english: AppLanguage.isEnglish)
        }
    }

    private func commitKeyIfTyped() {
        let trimmed = keyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if kind == .custom {
            saveCustom()
            guard !urlError else { return }
        } else { settings.select(kind) }
        do throws(ConnectorSettings.SettingsError) {
            try settings.saveKey(trimmed, for: kind)
            keyText = ""
            editingKey = false
            connectionChanged()
        } catch {
            saveError = true
        }
    }

    // MARK: Qué puede ver

    private var permissions: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Qué puede ver").cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                .padding(.bottom, CenitSpacing.inline)
            permission(.routines, Text("Rutinas y planes"), Text("Para crear y ajustar rutinas"), first: true)
            permission(.history, Text("Tu historial"), Text("Sesiones, pesos y récords"))
            permission(.health, Text("Datos de salud"), Text("Pulso, peso y esfuerzo. Aparte, porque son sensibles"))
        }
        .disabled(settings.provider(kind) == nil || customDirty)
    }

    /// "Usarlo también para explicar": por qué sube, el resumen del Fin y el estancamiento con el modelo externo
    /// (`useForInsights`). Lee tu historial: sin ese permiso no se enciende.
    private var explains: some View {
        let binding = Binding<Bool>(get: { settings.usesForInsights }) { on in
            if settings.selectedKind != kind { settings.select(kind) }
            settings.useForInsights = on && settings.canUseForInsights
            connectionChanged()
        }
        return MonoToggle(Text("Usarlo también para explicar"),
                          subtitle: Text("Por qué sube, el resumen y el estancamiento. Necesita tu historial."), isOn: binding)
            .disabled(!settings.canUseForInsights || settings.selectedKind != kind || customDirty)
    }

    private func permission(_ category: DataCategory, _ title: Text, _ subtitle: Text, first: Bool = false) -> some View {
        let binding = Binding<Bool>(get: { settings.selectedKind == kind && settings.isAllowed(category) }) { on in
            if settings.selectedKind != kind { settings.select(kind) }
            if category == .health, on {
                healthRecipient = settings.provider
                askingHealth = true
            } else {
                do {
                    try settings.setAllowed(category, on)
                    permissionFailed = settings.isAllowed(category) != on
                } catch {
                    permissionFailed = true
                }
            }
            connectionChanged()
        }
        return MonoToggle(title, subtitle: subtitle, isOn: binding)
            .cenitListRow()
            .overlay(alignment: .top) {
                if !first { CenitSeparator() }
            }
    }
}
