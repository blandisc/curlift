import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitConnect

/// Única raíz de Ajustes, presentada como hoja desde la foto del Inicio.
struct SettingsView: View {
    let onBack: () -> Void
    let account: SettingsAccount
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showsPrivacy = false
    @State private var panel: MosaicPanel?

    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @Environment(AppModel.self) private var app
    @Query private var settingsList: [AppSettings]
    @Query private var preferencesList: [Preferences]
    @Query(filter: #Predicate<Exercise> { $0.isHidden }) private var hidden: [Exercise]
    @AppStorage(RestAlerts.enabledKey) private var restAlert = true
    @AppStorage(PlanBackup.failureKey) private var planBackupFailed = false

    /// Se prepara al abrir Descanso o al probar el aviso en pantalla bloqueada.
    @State private var next: NextSet?
    @State private var nextCache = NextSet.Cache()

    private var exampleKey: NextSet.Key? {
        guard sheet == nil, panel == .rest || showsSample else { return nil }
        return .init(day: WeekPlan.calendar.startOfDay(for: app.now), revision: ModelSaves.revision)
    }

    @State private var example = RestExample()
    @State private var workoutsRecovery: HealthRecoveryModel?
    @State private var permission = AlertPermission.unknown
    @State private var reminderFailed = false
    @State private var health = HealthStatus.current
    @State private var watch = WatchStatus.current
    /// Cuándo fue el último respaldo y qué se ha entrenado desde entonces.
    @State private var backup = BackupState()
    @State private var sheet: SettingsSheet?
    @State private var rung = RestEndRung()
    @State private var showsSample = false
    @State private var sampleTask: Task<Void, Never>?
    private static let sampleTime = Duration.seconds(2.6)
    @State private var confirmsErase = false
    @State private var replays = false
    @State private var eraseError: String?
    /// `-cenitAjustes falla` (capturas).
    @State private var demoFails = false
    /// `-cenitRecordatorio YES`: el recordatorio encendido, sin guardarlo ni programarlo.
    @State private var demoReminder = false

    private var settings: AppSettings? { settingsList.first }
    private var preferences: Preferences? { preferencesList.first }
    private var unit: MassUnit { settings?.massUnit ?? .regional() }
    private var setting: RestSetting { preferences?.restSetting ?? .defaultRecovery }
    private static let bottomID = "fondo", controlID = "control", connectionsID = "conexiones"

    private var linear: Bool { voiceOver || typeSize >= .xxxLarge }
    private var column: CGFloat { sizeClass == .regular ? TuView.regularWidth : .infinity }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: CenitSpacing.group) {
                Text("Ajustes").cenitFont(.screenTitle)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                HoySheetClose(inSheet: false, action: onBack)
                    .offset(x: CenitButtonHeight.touchInset(CenitButtonHeight.roundInRow))
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    .accessibilityIdentifier("ajustes.cerrar")
            }
            .padding(.top, CenitSpacing.group)
            .padding(.horizontal, CenitSpacing.screenMargin)
            .frame(maxWidth: column)
            .layoutPriority(1)
            GeometryReader { area in
                list(bottomInset: area.safeAreaInsets.bottom)
                    .ignoresSafeArea(.container, edges: .bottom)
            }
        }
        .cenitBalancedEdges()
        .cenitScreenBackground(ground: true)
        .foregroundStyle(CenitColor.label)
        .ownHeader()
        .sensoryFeedback(.selection, trigger: panel)
        .sensoryFeedback(.success, trigger: example.shakes)
        .onAppear { example.adopt(setting, natural: next?.sample ?? .work) }
        .task(id: exampleKey) {
            guard let key = exampleKey else { return }
            await HoyFrame.next()
            guard !Task.isCancelled, key == exampleKey else { return }
            #if DEBUG
            if LaunchFlags.string("cenitSerie") == "larga" { return }
            #endif
            let loaded = NextSet.live(app.session) ?? nextCache.value(for: key) {
                NextSet.load(in: context, now: app.now)
            }
            if let loaded {
                example.adopt(setting, natural: loaded.sample)
                next = loaded
            }
        }
        .onDisappear { example.stop(); sampleTask?.cancel(); showsSample = false }
        .onChange(of: setting) { if setting != example.setting { example.adopt(setting, natural: next?.sample ?? .work) } }
        .onChange(of: phase) {
            guard phase == .active else { return example.stop() }
            withAnimation(settle) { readState() }
            Task { await readPermission(); await workoutsRecovery?.load() }
        }
        .recorridoReplay(isPresented: $replays, app: app)
        .sheet(item: $sheet, onDismiss: {
            workoutsRecovery?.forgetResult()
            withAnimation(settle) { readState() }
            Task { await workoutsRecovery?.load() }
        }) { SettingsSheetView(sheet: $0, recovery: workoutsRecovery) }
        .cenitConfirm(isPresented: $confirmsErase, title: Text("¿Borrar todos tus datos?"),
                      message: eraseMessage, confirm: Text("Borrar todo"), cancel: Text("Conservar mis datos")) { erase() }
        .alert(Text("No se pudieron borrar tus datos"),
               isPresented: Binding(get: { eraseError != nil }, set: { if !$0 { eraseError = nil } })) {
            Button("Reintentar", role: .destructive) { erase() }
            Button("Cerrar", role: .cancel) {}
        } message: {
            Text("Se conservaron el historial y la sesión en curso. Revisa las grabaciones e inténtalo de nuevo.")
        }
        .task {
            await HoyFrame.next()
            guard !Task.isCancelled else { return }
            readState()
            await readPermission()
            if workoutsRecovery == nil, HealthServices.store != nil {
                workoutsRecovery = HealthRecoveryModel(context: context)
            }
            await workoutsRecovery?.load()
            #if DEBUG
            await openDemo()
            #endif
        }
        .animation(next == nil ? nil : settle, value: attention)
    }

    private func list(bottomInset: CGFloat) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: MosaicMetrics.gap) {
                    VStack(spacing: MosaicMetrics.gap) {
                        account.profileRow
                        restTile
                        account.gymCard(unit)
                        pair(expanded: panel == .alerts) {
                            unitTile
                            alertTile
                        }
                        pair {
                            screenTile
                            warmTile
                        }
                    }
                    week
                    connections.id(Self.connectionsID)
                    introduction
                    VStack(alignment: .leading, spacing: MosaicMetrics.gap) {
                        erasing
                        Text("No es consejo médico.").cenitText(.meta).id(Self.bottomID)
                    }
                }
                .padding(.top, CenitSpacing.item)
                .padding(.horizontal, CenitSpacing.screenMargin)
                .padding(.bottom, CenitSpacing.screenBottom)
                .padding(.bottom, bottomInset)
                .frame(maxWidth: column, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .primary], startPoint: .top, endPoint: .bottom)
                        .frame(height: CenitSpacing.item)
                    Rectangle()
                }
            }
            .onChange(of: panel) { closed, opened in
                // También al cerrar: la ficha vuelve junto a su vecina, más arriba, y sin esto quedaba detrás del título.
                guard let target = opened ?? closed, !voiceOver else { return }
                withAnimation(motion) { proxy.scrollTo(target, anchor: .top) }
            }
            .task {
                guard let target = DemoClock.scrollTarget, [Self.bottomID, Self.controlID, Self.connectionsID].contains(target) else { return }
                try? await Task.sleep(for: .milliseconds(400))
                if target == Self.controlID { proxy.scrollTo(MosaicPanel.rest, anchor: .top) }
                else { proxy.scrollTo(target, anchor: target == Self.bottomID ? .bottom : .top) }
            }
        }
        .overlay(alignment: .top) {
            if let next {
                RestAlertSample(next: next, isShown: showsSample, close: hideSample)
                    .padding(.horizontal, CenitSpacing.screenMargin)
                    .frame(maxWidth: column, maxHeight: .infinity, alignment: .top)
                    .clipped()
            }
        }
        .sheet(isPresented: $showsPrivacy) {
            SettingsDetailSheet(Text("Salud y privacidad")) {
                SettingsDetailCard { notice }
            }
        }
    }

    private var restSummary: String {
        switch setting {
        case .automatic, .manual: SettingsText.rest(setting)
        case .fixed(let seconds): SettingsText.clock(seconds)
        case .heartRateRecovery, .heartRateBelow, .heartRateZone: String(localized: "Por pulso")
        }
    }

    private var reminderSummary: String {
        if reminderFailed { return String(localized: "Revisar") }
        guard demoReminder || settings?.reminderEnabled == true else { return String(localized: "Apagado") }
        if permission == .denied || permission == .notAsked { return String(localized: "Sin permiso") }
        return SettingsText.time(settings?.reminderMinutes ?? 420)
    }
    private var settle: Animation { CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion) }

    private var alerts: RestEndAlerts {
        RestEndAlerts(sound: settings?.restEndSound ?? true, vibration: settings?.restEndVibration ?? true, locked: restAlert,
                      permission: permission, isManual: setting == .manual)
    }

    private func setRest(_ setting: RestSetting) {
        let preferences = Preferences.current(in: context)
        example.choose(setting, reduceMotion: reduceMotion) { preferences.restSetting = setting }
        context.saveOrReport()
    }

    private func setUnit(_ unit: MassUnit) {
        // Lo guardado sigue en kilos: solo cambia lo que se muestra, lo que se escribe y el redondeo.
        withAnimation(settle) { AppSettings.current(in: context).massUnit = unit }
        context.saveOrReport()
        WeightDisplay.publish(unit)
        GymStore.publish(context: context)
        // El reloj cambia de unidad en ese momento, también a media rutina.
        WatchLink.shared.sendPlan()
        app.session?.publishActivity()
    }

    private func saved(_ key: ReferenceWritableKeyPath<AppSettings, Bool>) -> Binding<Bool> {
        Binding(get: { settings?[keyPath: key] ?? true }) { on in
            withAnimation(settle) { AppSettings.current(in: context)[keyPath: key] = on }
            context.saveOrReport()
        }
    }

    private var lockedAlert: Binding<Bool> {
        Binding(get: { restAlert }) { on in
            withAnimation(settle) { restAlert = on }
            app.session?.syncRestAlert()
            if on, permission == .notAsked { allow() }
        }
    }

    /// «Probar»: el descanso del ejemplo se termina y llega lo que tienes encendido.
    private func test() {
        let alerts = alerts
        example.finish(shakes: alerts.vibration, reduceMotion: reduceMotion) {
            if alerts.sound { RestEndSound.play() }
            if !reduceMotion {
                rung.sound += alerts.sound ? 1 : 0
                rung.vibration += alerts.vibration ? 1 : 0
                rung.locked += alerts.arrivesLocked ? 1 : 0
            }
            if alerts.arrivesLocked { showSample() }
        }
    }

    /// El aviso de ejemplo, unos segundos. Probar otra vez vuelve a contar.
    private func showSample() {
        withAnimation(settle) { showsSample = true }
        sampleTask?.cancel()
        sampleTask = Task {
            guard (try? await Task.sleep(for: Self.sampleTime)) != nil else { return }
            hideSample()
        }
    }

    private func hideSample() {
        sampleTask?.cancel()
        withAnimation(settle) { showsSample = false }
    }

    // MARK: Lo que falta

    private var attention: [SettingsAttention] {
        SettingsAttention.list(health: health, recovery: workoutsRecovery?.entry ?? .none, recoveryPhase: workoutsRecovery?.phase ?? .loading,
                               workouts: backup.workouts, lastBackup: backup.last, sinceBackup: backup.pending,
                               planBackupFailed: planBackupFailed || demoFails, syncs: CloudSync.isEnabled,
                               assistantStillReads: assistants.isAvailable && assistants.canStillRead, now: app.now)
    }

    private func act(on item: SettingsAttention) {
        switch item {
        case .missingWorkouts, .healthBlind: sheet = .healthRecovery
        case .healthUnreadable: Task { await workoutsRecovery?.load() }
        case .healthPermissions, .healthDenied, .connectHealth: sheet = .health
        case .oldBackup, .noBackup: sheet = .backup
        case .assistantStillReads: sheet = .assistants
        case .planBackupFailed:
            Task {
                await PlanBackup.automatic(context: context, now: app.now)
                // Si tampoco pudo, el arreglo es la carpeta: su hoja la vuelve a elegir.
                if planBackupFailed { sheet = .planArchive }
            }
        }
    }

    // MARK: Conexiones, recordatorio y datos

    private var reminder: some View {
        SettingsReminderCard(permission: permission, failed: reminderFailed,
                             isOn: Binding(get: { demoReminder || settings?.reminderEnabled ?? false }) { on in
                                 withAnimation(settle) { AppSettings.current(in: context).reminderEnabled = on }
                                 context.saveOrReport()
                                 schedule()
                             },
                             time: Binding(get: { SettingsText.reminderDate(settings?.reminderMinutes ?? 420) }) { date in
                                 let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                                 AppSettings.current(in: context).reminderMinutes = (parts.hour ?? 7) * 60 + (parts.minute ?? 0)
                                 context.saveOrReport()
                                 schedule()
                             }, allow: allow, retry: schedule)
    }

    /// Cómo se usa, lo que ha llegado y lo que viste el primer día: nada de esto guarda ni mueve algo.
    private var introduction: some View {
        SettingsRows {
            SettingsRow(icon: "envelope", title: Text("Ayuda y comentarios"), action: account.support) { SettingsChevron() }
            SettingsRow(icon: "questionmark.circle", title: Text("Cómo usar Curlift"), action: { account.push(.guide) }) { SettingsChevron() }
                .accessibilityIdentifier("ajustes.guia")
            SettingsRow(icon: "megaphone", title: Text("Novedades"), action: { account.push(.news) }) { SettingsChevron() }
                .accessibilityIdentifier("ajustes.novedades")
            SettingsRow(icon: "play.rectangle", title: Text("Volver a ver la introducción")) { replays = true } trailing: { SettingsChevron() }
                .accessibilityIdentifier("ajustes.introduccion")
            SettingsRow(icon: "hand.raised", title: Text("Salud y privacidad")) { showsPrivacy = true } trailing: { SettingsChevron() }
        }
    }

    private var erasing: some View {
        SettingsRows {
            SettingsRow(icon: "trash", title: Text("Borrar todos mis datos"), isDestructive: true) { confirmsErase = true } trailing: { EmptyView() }
        }
    }

    private var assistants: AssistantLink { AssistantServices.link }

    private var eraseMessage: Text {
        let mine = CloudSync.isEnabled ? Text("Se borran tus datos de Curlift. Con iCloud, el borrado puede llegar a otros dispositivos. Se conservan los registros de Apple Salud y los archivos exportados. No se puede deshacer.")
            : Text("Se borran los datos de Curlift y se desactivan las copias automáticas. Se conservan los archivos guardados y los registros de Apple Salud. No se puede deshacer.")
        // La copia de Claude y ChatGPT vive fuera del iPhone: sin internet, todavía la pueden leer.
        let summary = Text("\(mine) También se borran las grabaciones de movimiento de este iPhone.")
        guard assistants.isAvailable, assistants.mayHaveCopy else { return summary }
        return Text("\(summary)\n\nClaude y ChatGPT dejan de leer tu copia cuando haya internet y abras Curlift.")
    }

    // MARK: Estado real

    /// Lo que se lee al momento: Salud, el reloj y el respaldo.
    private func readState() {
        health = .current
        watch = .current
        backup = .load(in: context, now: app.now)
    }

    /// Si iOS deja avisar: también cambia fuera de la app, en Configuración.
    private func readPermission() async {
        let current = await AlertPermission.current()
        guard current != permission else { return }
        withAnimation(settle) { permission = current }
    }

    /// «Permitir»: el diálogo del sistema si nunca se preguntó; si ya se negó, solo Configuración lo cambia.
    private func allow() {
        if permission == .denied {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            return
        }
        Task {
            _ = await RestAlertPermission.request()
            await readPermission()
            app.session?.syncRestAlert()
            if settings?.reminderEnabled == true { schedule() }
        }
    }

    private func schedule() {
        let settings = AppSettings.current(in: context)
        withAnimation(settle) { reminderFailed = false }
        guard settings.reminderEnabled else { return Reminder.cancel() }
        Task {
            guard settings.reminderEnabled else { return }
            do {
                let entries = try Reminder.plannedEntries(in: context, minutes: settings.reminderMinutes, now: app.now)
                _ = try await Reminder.schedule(entries)
            } catch is CancellationError {
                return
            } catch {
                withAnimation(settle) { reminderFailed = true }
            }
            await readPermission()
        }
    }

    /// Aviso completo en Salud y privacidad.
    private var notice: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            Text("Curlift te ayuda a registrar y organizar tus entrenamientos. No es consejo médico. Consulta a un médico antes de empezar, si tienes una lesión o una condición de salud, o antes de decidir algo sobre tu salud. Si sientes dolor, mareo o falta de aire fuera de lo normal, detente.")
                .cenitText(.meta).fixedSize(horizontal: false, vertical: true)
            Text("Los videos son de YouTube y Curlift usa los servicios de la API de YouTube. Solo si aceptas los términos, tu iPhone pide la portada a Google al abrir un ejercicio con internet. Al reproducirlo, carga el reproductor de YouTube. Google recibe datos técnicos como tu dirección de internet (IP), tu aparato y lo que ves, y el reproductor puede guardar cookies o datos parecidos en tu iPhone. No le mandamos tus entrenamientos ni tus datos de Salud. Aplican la [Política de privacidad de Google](http://www.google.com/policies/privacy) y, al usar los videos, aceptas los [Términos de YouTube](https://www.youtube.com/t/terms).")
                .cenitText(.meta).tint(CenitColor.label).fixedSize(horizontal: false, vertical: true)
            if let url = PrivacyPage.url {
                Button("Privacidad") { openURL(url) }
                    .buttonStyle(.plain)
                    .cenitFont(.meta, weight: .semibold)
                    .cenitTouchTarget(text: .meta)
                    .accessibilityAddTraits(.isLink)
            }
        }
    }

    /// Cierra la sesión abierta (con su Live Activity y su aviso), borra todo y la app vuelve a la bienvenida. Si el
    /// borrado falla, lo dice.
    private func erase() {
        do {
            try app.eraseAllData(context: context, recordings: WatchLink.recordings)
            onBack()
        } catch {
            eraseError = String(describing: error)
        }
    }

    #if DEBUG
    /// Capturas: `-cenitAjustes respaldo | restaurar | restaurar-confirma | salud | reloj` abre esa hoja;
    /// `-cenitAjustes falla` enseña lo que se ve cuando el recordatorio y la copia de rutinas fallan.
    private func openDemo() async {
        demoReminder = LaunchFlags.bool("cenitRecordatorio")
        if LaunchFlags.string("cenitSerie") == "larga" { // el nombre más largo y peso de cuatro cifras
            let exercise = String(localized: "Press banca con mancuernas y agarre neutro en banco inclinado")
            next = NextSet(exercise: exercise, number: 10, total: 12,
                           weight: 1_102.5, reps: 100, sample: .work, routine: "Empuje")
        }
        // `-cenitScreen claude-ajustes`: la hoja de Claude y ChatGPT; con `-cenitClaude renglon`, solo su renglón.
        if DemoScreen.fromLaunchArguments() == .claudeAjustes, LaunchFlags.string("cenitClaude") != "renglon" {
            try? await Task.sleep(for: .milliseconds(500))
            sheet = .assistants
        }
        guard let state = LaunchFlags.string("cenitAjustes") else { return }
        if state == "falla" { demoFails = true; reminderFailed = true; return }
        if state == "ejemplo" { return await playAll() }
        try? await Task.sleep(for: .milliseconds(500))
        if state.hasPrefix("respaldo") || state.hasPrefix("restaurar") { sheet = .backup }
        if state == "salud" { sheet = .health }
        if state == "reloj" { sheet = .watch }
        if state == "aviso" { withAnimation(settle) { showsSample = true } }
    }

    /// `-cenitAjustes ejemplo`: recorre todo solo, dos veces, para medir los cuadros sin una prueba encima (sus consultas
    /// detienen la app y parecen tirones). Deja la medida en `Documents/cuadros.txt` y el ajuste como estaba.
    private func playAll() async {
        let original = setting, meter = FrameMeter()
        func step(_ name: String, _ seconds: Double, _ action: () -> Void) async {
            meter.begin(name)
            action()
            try? await Task.sleep(for: .seconds(seconds))
        }
        await step("quieta", 3) {}
        // La primera vez, por partes: lo que no salga aquí es de dibujar.
        let first = ContinuousClock()
        await step("primera", 7) {
            var kept: Preferences?
            let read = first.measure { kept = Preferences.current(in: context) }
            let chosen = first.measure { example.choose(.automatic, reduceMotion: reduceMotion) { kept?.restSetting = .automatic } }
            let saved = first.measure { context.saveOrReport() }
            meter.note("primera\tleer \(read)\telegir \(chosen)\tguardar \(saved)")
        }
        for round in 1...2 {
            for setting in [RestSetting.automatic, .fixed(seconds: 90), .manual, .defaultRecovery] {
                await step("descanso-\(round)", 7) { setRest(setting) }
            }
            // Encima de lo que corre, a medio cambio.
            for setting in [RestSetting.fixed(seconds: 90), .automatic, .manual, .defaultRecovery, .automatic, .defaultRecovery] {
                await step("descanso-encima-\(round)", 0.25) { setRest(setting) }
            }
            // La flecha de repetir, dos veces a media vuelta.
            for _ in 1...2 { await step("repetir-\(round)", 1.2) { example.play() } }
            await step("quieta", 6) {}
            for target in [MosaicPanel.alerts, .rest, .reminder, .alerts] {
                await step("parte-\(round)", 1) { togglePanel(target) }
            }
            await step("probar-\(round)", 3) { test() }
        }
        setRest(original)
        let clock = ContinuousClock()
        for setting in [RestSetting.automatic, .manual, original] {
            let preferences = Preferences.current(in: context)
            let times = [clock.measure { example.choose(setting, reduceMotion: reduceMotion) { preferences.restSetting = setting } },
                         clock.measure { context.saveOrReport() }]
            meter.note("elegir\t\(times)")
            try? await Task.sleep(for: .seconds(1))
        }
        for _ in 1...3 {
            let times = [clock.measure { _ = NextSet.load(in: context, now: app.now) }, clock.measure { readState() }]
            meter.note("abrir\t\(times)")
        }
        meter.finish()
    }
    #endif
}

/// El último respaldo y lo entrenado desde entonces.
struct BackupState: Equatable {
    var last: Date?
    var workouts = 0
    /// Los entrenamientos terminados que no están en ese respaldo.
    var pending = 0

    @MainActor
    static func load(in context: ModelContext, now: Date) -> BackupState {
        var last = BackupLog.last()
        #if DEBUG
        // `-cenitRespaldo viejo | hoy` (capturas).
        switch LaunchFlags.string("cenitRespaldo") {
        case "viejo": last = Calendar.current.date(byAdding: .day, value: -47, to: now)
        case "hoy": last = now
        default: break
        }
        #endif
        let since = last ?? .distantPast
        let all = (try? context.fetchCount(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil }))) ?? 0
        let pending = (try? context.fetchCount(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil && $0.startedAt > since }))) ?? 0
        return BackupState(last: last, workouts: all, pending: pending)
    }
}

/// La página de privacidad. Su dirección va en el Info.plist (`CenitPrivacyURL`); vacía, el enlace no sale.
enum PrivacyPage {
    static var url: URL? { url(address: Bundle.main.object(forInfoDictionaryKey: "CenitPrivacyURL") as? String ?? "") }

    static func url(address: String) -> URL? {
        guard let url = URL(string: address.trimmingCharacters(in: .whitespaces)), url.scheme == "https", url.host() != nil else { return nil }
        return url
    }
}

/// Las hojas de Ajustes.
enum SettingsSheet: String, Identifiable {
    case health, healthRecovery, watch, assistants, icloud, planArchive, backup, export
    var id: String { rawValue }
}

struct SettingsSheetView: View {
    let sheet: SettingsSheet
    var recovery: HealthRecoveryModel?

    var body: some View {
        switch sheet {
        case .health: HealthSheet(recovery: recovery)
        case .healthRecovery:
            if let recovery { HealthRecoverySheet(model: recovery) } else { HealthSheet() }
        case .watch: WatchSheet()
        case .assistants: AssistantsSheet()
        case .planArchive: PlanArchiveSheet()
        case .icloud:
            if CloudSync.isEnabled {
                InfoSheet(title: Text(verbatim: "iCloud"), status: Text(SettingsText.iCloudValue(CloudSync.status())),
                          detail: Text(SettingsText.iCloudDetail(CloudSync.status())))
            } else {
                PlanArchiveSheet()
            }
        case .backup: BackupSheet()
        case .export: ExportSheet()
        }
    }
}

private extension SettingsView {
    var motion: Animation? { reduceMotion ? nil : CenitMotion.settle }

    func togglePanel(_ target: MosaicPanel) {
        example.stop()
        hideSample()
        withAnimation(motion) { panel = panel == target ? nil : target }
    }

    func pair<Content: View>(expanded: Bool = false, @ViewBuilder content: () -> Content) -> some View {
        let layout = linear || expanded ? AnyLayout(VStackLayout(spacing: MosaicMetrics.gap))
            : AnyLayout(EqualRow(spacing: MosaicMetrics.gap))
        return layout { content() }.fixedSize(horizontal: false, vertical: true)
    }

    var week: some View {
        let tu = account
        return VStack(spacing: MosaicMetrics.gap) {
            TuWeekControls(tu: tu)
            pair {
                link(Text("Programa"), TuData.programValue(tu.program), {
                    tu.push(tu.program == nil ? .explore : .program(nil))
                }) {
                    if let program = tu.program { TuProgramWeek(program: program, now: app.now) }
                    else { Image(systemName: "calendar.badge.plus").mosaicSymbol() }
                }
                link(Text("Objetivo"), TuData.focusValue(tu.profile?.focus), { tu.present(.focus) }) {
                    let mark = switch tu.profile?.focus {
                    case .strength: "dumbbell.fill"
                    case .muscle: "figure.strengthtraining.traditional"
                    case .health: "heart.text.square.fill"
                    case nil: "target"
                    }
                    Image(systemName: mark).mosaicSymbol()
                        .foregroundStyle(tu.profile?.focus == nil ? CenitColor.secondaryLabel : CenitColor.Progress.advance.color)
                }
            }
            pair(expanded: panel == .reminder) {
                reminderTile
                link(Text("Tu asistente"), AssistantModel.pendingValue(tu.pending) ?? String(localized: "Pregúntale"), {
                    tu.push(.assistant(connect: false))
                }) {
                    Image(systemName: tu.pending > 0 ? "bubble.left.fill" : "bubble.left").secondaryMosaicSymbol()
                }
            }
        }
    }

    var connections: some View {
        VStack(spacing: MosaicMetrics.gap) {
            pair {
                link(Text("Apple Watch"), watch.value, { sheet = .watch }) {
                    Image(systemName: watch == .paired ? "applewatch" : watch == .appMissing ? "applewatch.badge.exclamationmark" : "applewatch.slash")
                        .mosaicSymbol()
                        .foregroundStyle(watch == .paired ? CenitColor.Progress.week.color : CenitColor.secondaryLabel)
                }
                link(Text("Apple Salud"), health.value, { sheet = .health }) {
                    Image(systemName: health == .connected ? "heart.fill" : health == .partial ? "heart" : "heart.slash")
                        .mosaicSymbol().foregroundStyle(health == .connected ? CenitColor.Progress.week.color : CenitColor.secondaryLabel)
                }
            }
            ForEach(attention) { item in
                if case .noBackup = item {
                    EmptyView() // El estado y el destino ya están en la ficha Respaldo.
                } else {
                    SettingsAttentionCard(items: [item], isRetrying: workoutsRecovery?.isReading ?? false) { act(on: $0) }
                }
            }
            if assistants.isAvailable {
                SettingsRows {
                    SettingsRow(icon: SettingsAttention.assistantsIcon, title: Text("Claude y ChatGPT"),
                                value: AssistantText.connected(assistants)) { sheet = .assistants } trailing: { SettingsChevron() }
                }
            }
            pair {
                link(Text("Respaldo"), BackupText.lastValue(backup.last, now: app.now), { sheet = .backup }) {
                    Image(systemName: backup.last == nil ? "clock.badge.questionmark" : "clock.arrow.circlepath")
                        .secondaryMosaicSymbol()
                }
                if CloudSync.isEnabled {
                    link(Text(verbatim: "iCloud"), SettingsText.iCloudValue(CloudSync.status()), { sheet = .icloud }) {
                        Image(systemName: CloudSync.status() == .syncing ? "icloud.fill" : "icloud.slash").mosaicSymbol()
                    }
                } else {
                    link(Text("Copias de rutinas"), String(localized: "Admite iCloud Drive"), { sheet = .icloud }) {
                        Image(systemName: planBackupFailed ? "folder.badge.questionmark" : "folder").secondaryMosaicSymbol()
                    }
                }
            }
            pair {
                link(Text("Exportar"), "CSV", { sheet = .export }) {
                    Image(systemName: "square.and.arrow.up").secondaryMosaicSymbol()
                }
                link(Text("Ejercicios ocultos"), SettingsText.hiddenCount(hidden.count), { account.push(.hiddenExercises) }) {
                    Image(systemName: hidden.isEmpty ? "eye" : "eye.slash").secondaryMosaicSymbol()
                }
            }
        }
    }

    func link<Art: View>(_ title: Text, _ value: String, _ action: @escaping () -> Void,
                         @ViewBuilder art: () -> Art) -> some View {
        tile(title, Text(value), action: action, art: art)
    }

    func tile<Art: View>(_ title: Text, _ value: Text, arrow: String? = "chevron.right",
                         action: @escaping () -> Void, @ViewBuilder art: () -> Art) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                MosaicHeading(title: title, value: value, arrow: arrow, small: true)
                art().mosaicArt()
            }
            .mosaicCard(small: true)
        }
        .buttonStyle(.cenitPress)
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }

    func arrow(_ target: MosaicPanel) -> String {
        panel == target ? "chevron.up" : "chevron.down"
    }

    var reminderTile: some View {
        let enabled = demoReminder || settings?.reminderEnabled == true
        let canNotify = enabled && permission == .allowed && !reminderFailed
        return VStack(alignment: .leading, spacing: CenitSpacing.group) {
            Button { togglePanel(.reminder) } label: {
                VStack(alignment: .leading, spacing: CenitSpacing.group) {
                    MosaicHeading(title: Text("Recordatorio"), value: Text(reminderSummary), arrow: arrow(.reminder), small: panel != .reminder)
                        .frame(minHeight: CenitButtonHeight.minTapTarget)
                    if panel != .reminder {
                        Image(systemName: enabled ? "bell.badge.fill" : "bell.slash")
                            .mosaicSymbol().dynamicTypeSize(...DynamicTypeSize.xLarge)
                            .foregroundStyle(canNotify ? CenitColor.Progress.week.color : CenitColor.secondaryLabel)
                            .mosaicArt()
                    }
                }.contentShape(Rectangle())
            }
            .buttonStyle(.cenitPress)
            .accessibilityIdentifier("ajustes.parte.reminder")
            if panel == .reminder { reminder }
        }
        .mosaicCard(small: true)
        .id(MosaicPanel.reminder)
    }

    var spokenRest: String {
        let summary = SettingsText.rest(setting)
        guard case .heartRateRecovery = setting else { return summary }
        let reading = RestReading.still(setting, sample: example.sample)
        return [summary, reading.number, reading.caption].joined(separator: ", ")
    }

    var restTile: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            Button { togglePanel(.rest) } label: {
                VStack(spacing: CenitSpacing.group) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: CenitSpacing.item) {
                            Text("Descanso").cenitFont(MosaicMetrics.primaryTitle, weight: .semibold).fixedSize()
                            Text(restSummary).cenitText(.meta).fixedSize()
                            Spacer(minLength: 0)
                            Text("Ejemplo").cenitText(.meta).fixedSize()
                            Image(systemName: arrow(.rest)).cenitIcon(.chevron)
                                .dynamicTypeSize(...DynamicTypeSize.large)
                                .foregroundStyle(CenitColor.secondaryLabel).frame(width: MosaicMetrics.arrow, alignment: .trailing)
                        }
                        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                            MosaicHeading(title: Text("Descanso"), value: Text(restSummary), arrow: arrow(.rest), style: MosaicMetrics.primaryTitle)
                            Text("Ejemplo").cenitText(.meta)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: CenitSpacing.stack)
                    LiveRestDial(example: example)
                }.contentShape(Rectangle())
            }
            .buttonStyle(.cenitPress)
            .accessibilityLabel(Text("Descanso · ejemplo"))
            .accessibilityValue(Text(spokenRest))
            .accessibilityIdentifier("ajustes.parte.rest")
            if panel == .rest {
                RestControl(example: example, hasPulse: HealthServices.hasLivePulse) { setRest($0) }
                if let current = NextSet.live(app.session) {
                    VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                        Text("Tu próxima serie").cenitFont(.supporting, weight: .semibold)
                        NextSetSummary(next: current, unit: unit)
                    }
                }
            }
        }
        .mosaicCard()
        .id(MosaicPanel.rest)
    }

    var unitTile: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            MosaicTitle(title: Text("Unidad"), arrow: nil, style: MosaicMetrics.primaryTitle)
                #if DEBUG
                .measureMosaic(.title)
                #endif
                .frame(maxHeight: .infinity, alignment: .topLeading)
            HStack(spacing: CenitSpacing.item) {
                unitChoice(.kilograms)
                unitChoice(.pounds)
            }
            .mosaicArt(control: true)
        }
        .mosaicCard(small: true)
    }

    func unitChoice(_ choice: MassUnit) -> some View {
        let selected = choice == unit
        return Button {
            if !selected { setUnit(choice) }
        } label: {
            Text(verbatim: MassText.symbol(choice)).cenitFont(.bodyText, weight: .bold)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(selected ? CenitColor.background : CenitColor.label)
                .frame(width: MosaicMetrics.art, height: MosaicMetrics.art)
                .background(selected ? CenitColor.label : Color.clear, in: Circle())
                .overlay(Circle().strokeBorder(selected ? CenitColor.label : CenitColor.secondaryLabel, lineWidth: CenitStroke.now))
                .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityLabel(Text(GymText.unitName(choice)))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("ajustes.parte.weight." + MassText.symbol(choice))
    }

    var alertTile: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            Button { togglePanel(.alerts) } label: {
                VStack(alignment: .leading, spacing: CenitSpacing.group) {
                    MosaicHeading(title: Text("Fin del descanso"), value: Text(alerts.short),
                                  arrow: arrow(.alerts), small: panel != .alerts)
                    HStack(spacing: CenitSpacing.item) {
                        Image(systemName: alerts.sound && !alerts.isManual ? "speaker.wave.2.fill" : "speaker.slash")
                            .mosaicSymbol()
                            .foregroundStyle(alerts.sound && !alerts.isManual ? CenitColor.Progress.week.color : CenitColor.secondaryLabel)
                        Image(systemName: alerts.vibration && !alerts.isManual ? "iphone.radiowaves.left.and.right" : "iphone")
                            .mosaicSymbol()
                            .foregroundStyle(alerts.vibration && !alerts.isManual ? CenitColor.Progress.week.color : CenitColor.secondaryLabel)
                    }
                    .mosaicArt()
                }
                // Incluye el relleno de la ficha cerrada en el mismo botón.
                .padding(panel == .alerts ? 0 : MosaicMetrics.inset)
                .contentShape(Rectangle())
            }
            .buttonStyle(.cenitPress)
            .accessibilityLabel(Text("Fin del descanso"))
            .accessibilityValue(Text(alerts.short))
            .accessibilityIdentifier("ajustes.parte.alert")
            if panel == .alerts {
                AlertControl(alerts: alerts, rung: rung, sound: saved(\.restEndSound), vibration: saved(\.restEndVibration),
                             locked: lockedAlert, allow: allow, test: test)
            }
        }
        .mosaicCard(small: true, padded: panel == .alerts)
        .id(MosaicPanel.alerts)
    }

    var screenTile: some View {
        let light = settings?.keepScreenOn ?? true
        let ink = light ? CenitColor.Progress.due.color : CenitColor.secondaryLabel
        return switchTile(Text("Pantalla encendida"), saved(\.keepScreenOn), id: "screen") {
            let phone = RoundedRectangle(cornerRadius: CenitRadius.tight)
            phone.fill(light ? ink.opacity(CenitAlpha.half) : CenitColor.background)
                .overlay(phone.strokeBorder(ink, lineWidth: CenitStroke.now))
                .overlay(alignment: .top) {
                    Capsule().fill(CenitColor.label)
                        .frame(width: CenitSpacing.group, height: CenitSpacing.inline)
                        .padding(.top, CenitSpacing.inline)
                }
                .overlay {
                    Image(systemName: light ? "sun.max.fill" : "moon")
                        .cenitIcon(.inRow).foregroundStyle(light ? CenitColor.label : ink)
                        .dynamicTypeSize(...DynamicTypeSize.xLarge) // el teléfono no crece con la letra; su sol, tampoco
                        .padding(.top, CenitSpacing.inline)
                }
                .frame(width: CenitButtonHeight.roundInRow, height: MosaicMetrics.art)
        }
    }

    var warmTile: some View {
        let warm = preferences?.suggestedWarmup ?? true
        return switchTile(Text("Calentamiento"), Binding(get: { warm }) { on in
            withAnimation(motion) { Preferences.current(in: context).suggestedWarmup = on }
            context.saveOrReport()
        }, id: "warmup") {
            WarmupBars(isOn: warm).saturation(warm ? 1 : 0)
        }
    }

    func switchTile<Art: View>(_ title: Text, _ enabled: Binding<Bool>, id: String,
                               @ViewBuilder art: () -> Art) -> some View {
        let value = enabled.wrappedValue ? Text("Activado") : Text("Apagado")
        // El interruptor recibe sus propios gestos. El resto de la ficha toca el botón de fondo.
        return VStack(alignment: .leading, spacing: CenitSpacing.group) {
            MosaicHeading(title: title, value: value, arrow: nil, small: true)
                .allowsHitTesting(false).accessibilityHidden(true)
            HStack(spacing: CenitSpacing.item) {
                art().frame(maxWidth: .infinity, alignment: .leading)
                    .allowsHitTesting(false).accessibilityHidden(true)
                Toggle(isOn: enabled) { title }
                    .toggleStyle(.switch).labelsHidden().fixedSize()
                    .accessibilityLabel(title)
                    .accessibilityIdentifier("ajustes.parte." + id)
            }
            .mosaicArt(control: true)
        }
        .padding(MosaicMetrics.inset)
        .background {
            Button { enabled.wrappedValue.toggle() } label: {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
        }
        .mosaicCard(small: true, padded: false)
    }
}
