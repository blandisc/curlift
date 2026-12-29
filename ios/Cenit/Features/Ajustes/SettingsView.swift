import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitConnect

/// Ajustes («Señálalo»): abre con tu próxima serie armada con tus ajustes de verdad. Tocas la parte que te estorbó y su
/// control se abre debajo. Lo que no pasa al entrenar (conexiones, recordatorio y tus datos) va después, y lo que falta por
/// atender, arriba de todo, con su arreglo.
struct SettingsView: View {
    var onBack: () -> Void
    var onHidden: () -> Void
    /// «Cómo usar Curlift» y Novedades.
    var onGuide: () -> Void = {}
    var onNews: () -> Void = {}
    /// Los entrenamientos que faltan en Salud, si quien abre ya los contó: así su renglón no entra tarde.
    var recovery: HealthRecoveryModel?
    /// Tu próxima serie, si quien abre ya la armó.
    var prepared: NextSet?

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

    @State private var part = SettingsPart.initial
    /// Nil hasta el primer cuadro: se lee al aparecer y entra ya completa, sin cambiar a la vista.
    @State private var next: NextSet?
    @State private var example = RestExample()
    @State private var ownRecovery: HealthRecoveryModel?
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
    private var workoutsRecovery: HealthRecoveryModel? { recovery ?? ownRecovery }
    private var setting: RestSetting { preferences?.restSetting ?? .defaultRecovery }
    private static let bottomID = "fondo", controlID = "control", connectionsID = "conexiones"

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: CenitSpacing.cardGap) {
                    header
                    if let next {
                        if !attention.isEmpty {
                            SettingsAttentionCard(items: attention, isRetrying: workoutsRecovery?.isReading ?? false) { act(on: $0) }
                                .transition(CenitMotion.transition(.opacity, reduceMotion: reduceMotion))
                        }
                        Text("Así entrenas. Toca lo que quieras cambiar.").cenitText(.supporting)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CenitSpacing.inline)
                        nextSet(next, proxy)
                        control.id(Self.controlID)
                        connections.id(Self.connectionsID)
                        reminder(next)
                        data
                        introduction
                        erasing
                        notice.padding(.horizontal, CenitSpacing.inline).padding(.top, CenitSpacing.group).id(Self.bottomID)
                    }
                }
                .padding(.horizontal, CenitSpacing.screenMargin)
                .padding(.bottom, CenitSpacing.screenBottom)
                .frame(maxWidth: sizeClass == .regular ? TuView.regularWidth : .infinity, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .task {
                // `-cenitScroll fondo` (capturas): al final, después de que la barra de pestañas se acomoda.
                guard let target = DemoClock.scrollTarget, [Self.bottomID, Self.controlID, Self.connectionsID].contains(target) else { return }
                try? await Task.sleep(for: .milliseconds(400))
                proxy.scrollTo(target, anchor: target == Self.bottomID ? .bottom : .top)
            }
        }
        .overlay(alignment: .top) {
            if let next {
                RestAlertSample(next: next, isShown: showsSample, close: hideSample)
                    .padding(.horizontal, CenitSpacing.screenMargin)
                    .frame(maxWidth: sizeClass == .regular ? TuView.regularWidth : .infinity)
            }
        }
        .cenitBalancedEdges()
        .cenitScreenBackground(ground: true)
        .foregroundStyle(CenitColor.label)
        .ownHeader()
        .sensoryFeedback(.selection, trigger: part)
        .sensoryFeedback(.success, trigger: example.shakes)
        // Antes del primer cuadro: la serie ya es la tuya cuando la pantalla entra.
        .onAppear {
            let loaded = next ?? prepared ?? NextSet.load(in: context, now: app.now)
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) {
                example.adopt(setting, natural: loaded.sample)
                readState()
                next = loaded
            }
        }
        .onDisappear { example.stop(); sampleTask?.cancel(); showsSample = false }
        .onChange(of: setting) { if setting != example.setting, let next { example.adopt(setting, natural: next.sample) } }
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
            // Un respaldo restaurado trae otras rutinas.
            let loaded = NextSet.load(in: context, now: app.now)
            if loaded != next {
                example.adopt(setting, natural: loaded.sample)
                withAnimation(settle) { next = loaded }
            }
        }) { SettingsSheetView(sheet: $0, recovery: workoutsRecovery) }
        .cenitConfirm(isPresented: $confirmsErase, title: Text("¿Borrar todos tus datos?"),
                      message: eraseMessage, confirm: Text("Borrar todo"), cancel: Text("Conservar mis datos")) { erase() }
        .alert(Text("No se pudieron borrar tus datos"),
               isPresented: Binding(get: { eraseError != nil }, set: { if !$0 { eraseError = nil } })) {
            // El arreglo en el mismo aviso; lo que cancela dice qué conservas.
            Button("Reintentar", role: .destructive) { erase() }
            Button("Conservar mis datos", role: .cancel) {}
        } message: {
            Text("Tus datos siguen en este iPhone. Vuelve a intentarlo; si sigue pasando, cierra y abre Curlift.")
        }
        .task {
            if settingsList.isEmpty { _ = AppSettings.current(in: context) }
            if preferencesList.isEmpty { _ = Preferences.current(in: context) }
            context.saveOrReport()
            await readPermission()
            if recovery == nil, HealthServices.store != nil {
                let own = HealthRecoveryModel(context: context)
                ownRecovery = own
                await own.load()
            }
            #if DEBUG
            await openDemo()
            #endif
        }
        .animation(next == nil ? nil : settle, value: attention)
    }

    private var settle: Animation { CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion) }

    private var header: some View {
        HStack(spacing: CenitSpacing.group) {
            RoundIconButton(Text("Atrás"), systemImage: "chevron.left", action: onBack)
            Text("Ajustes").cenitFont(.screenTitle).accessibilityAddTraits(.isHeader)
        }
        .padding(.top, CenitSpacing.group)
        .padding(.bottom, CenitSpacing.inline)
        .padding(.horizontal, CenitSpacing.inline)
    }

    // MARK: Tu próxima serie y su control

    private var alerts: RestEndAlerts {
        RestEndAlerts(sound: settings?.restEndSound ?? true, vibration: settings?.restEndVibration ?? true, locked: restAlert,
                      permission: permission, isManual: setting == .manual)
    }

    private func nextSet(_ next: NextSet, _ proxy: ScrollViewProxy) -> some View {
        SettingsNextSetCard(next: next, part: part, example: example, screenOn: settings?.keepScreenOn ?? true,
                            alertText: alerts.short, warmupOn: preferences?.suggestedWarmup ?? true, unit: unit) { tapped in
            withAnimation(settle) {
                part = tapped
                // El control abierto, completo a la vista; si ya lo estaba, nada se mueve.
                proxy.scrollTo(Self.controlID)
            }
        }
    }

    private var control: some View {
        SettingsControlCard(part: part) {
            switch part {
            case .rest: RestControl(example: example, hasPulse: HealthServices.hasLivePulse) { setRest($0) }
            case .alert:
                AlertControl(alerts: alerts, rung: rung, sound: saved(\.restEndSound), vibration: saved(\.restEndVibration), locked: lockedAlert,
                             allow: allow, test: test)
            case .screen:
                let on = settings?.keepScreenOn ?? true
                SwitchControl(title: Text("Pantalla siempre encendida"),
                              detail: on ? Text("El iPhone no se bloquea mientras entrenas") : Text("El iPhone se bloquea como siempre"),
                              isOn: saved(\.keepScreenOn))
            case .warmup:
                let on = preferences?.suggestedWarmup ?? true
                SwitchControl(title: Text("Calentamiento sugerido"),
                              detail: on ? Text("Series de 40, 60 y 80 % antes de las pesadas con barra, con los discos que tienes") : Text("Vas directo a tus series"),
                              isOn: Binding(get: { on }) { on in
                                  withAnimation(settle) { Preferences.current(in: context).suggestedWarmup = on }
                                  context.saveOrReport()
                              })
            case .weight: UnitsControl(unit: Binding(get: { unit }, set: { setUnit($0) }))
            }
        }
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
                if planBackupFailed { sheet = .icloud }
            }
        }
    }

    // MARK: Conexiones, recordatorio y datos

    private var connections: some View {
        SettingsRows {
            SettingsRow(icon: "heart", title: Text("Apple Salud"), value: health.value) { sheet = .health } trailing: {
                SettingsSeal(state: health == .connected ? .good : health == .partial || health == .denied ? .attention : .off)
            }
            SettingsRow(icon: "applewatch", title: Text("Apple Watch"), value: watch.value) { sheet = .watch } trailing: {
                SettingsSeal(state: watch == .paired ? .good : watch == .appMissing ? .attention : .off)
            }
            // Sin la dirección del servicio no existe (`AssistantServices.address`).
            if assistants.isAvailable {
                SettingsRow(icon: SettingsAttention.assistantsIcon, title: Text("Claude y ChatGPT"), value: AssistantText.connected(assistants)) {
                    sheet = .assistants
                } trailing: {
                    SettingsSeal(state: assistants.canStillRead || assistants.isChecking ? .attention : assistants.connections.isEmpty ? .off : .good)
                }
            }
        }
    }

    private func reminder(_ next: NextSet) -> some View {
        SettingsReminderCard(routine: next.routine, permission: permission, failed: reminderFailed,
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

    private var data: some View {
        SettingsRows {
            SettingsRow(icon: "externaldrive", title: Text("Respaldo"), value: BackupText.lastValue(backup.last, now: app.now)) {
                sheet = .backup
            } trailing: { SettingsChevron() }
            if CloudSync.isEnabled {
                SettingsRow(icon: "icloud", title: Text(verbatim: "iCloud"), value: SettingsText.iCloudValue(CloudSync.status())) {
                    sheet = .icloud
                } trailing: { SettingsChevron() }
            } else {
                SettingsRow(icon: "folder", title: Text("Copias de rutinas"), value: String(localized: "Puedes usar iCloud Drive")) {
                    sheet = .icloud
                } trailing: { SettingsChevron() }
            }
            SettingsRow(icon: "square.and.arrow.up", title: Text("Exportar"), value: "CSV") { sheet = .export } trailing: { SettingsChevron() }
            SettingsRow(icon: "eye.slash", title: Text("Ejercicios ocultos"), value: SettingsText.hiddenCount(hidden.count), action: onHidden) {
                SettingsChevron()
            }
        }
    }

    /// Cómo se usa, lo que ha llegado y lo que viste el primer día: nada de esto guarda ni mueve algo.
    private var introduction: some View {
        SettingsRows {
            SettingsRow(icon: "questionmark.circle", title: Text("Cómo usar Curlift"), action: onGuide) { SettingsChevron() }
                .accessibilityIdentifier("ajustes.guia")
            SettingsRow(icon: "megaphone", title: Text("Novedades"), action: onNews) { SettingsChevron() }
                .accessibilityIdentifier("ajustes.novedades")
            SettingsRow(icon: "play.rectangle", title: Text("Volver a ver la introducción")) { replays = true } trailing: { SettingsChevron() }
                .accessibilityIdentifier("ajustes.introduccion")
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
        guard assistants.isAvailable, assistants.mayHaveCopy else { return mine }
        return Text("\(mine)\n\nClaude y ChatGPT dejan de leer tu copia cuando haya internet y abras Curlift.")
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

    /// Al final de Ajustes, para quien ya no vuelve a ver el recorrido inicial.
    private var notice: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            Text("Curlift te ayuda a registrar y organizar tus entrenamientos. No es consejo médico. Consulta a un médico antes de empezar, si tienes una lesión o una condición de salud, o antes de decidir algo sobre tu salud. Si sientes dolor, mareo o falta de aire fuera de lo normal, detente.")
                .cenitText(.meta).fixedSize(horizontal: false, vertical: true)
            Text("Los videos son de YouTube y Curlift usa los servicios de la API de YouTube. Al abrir un ejercicio con internet, tu iPhone pide la imagen de portada a Google; al reproducir, carga el reproductor de YouTube. Google recibe datos técnicos como tu dirección de internet (IP), tu aparato y lo que ves, y el reproductor puede guardar cookies o datos parecidos en tu iPhone. No le mandamos tus entrenamientos ni tus datos de Salud. Aplican la [Política de privacidad de Google](http://www.google.com/policies/privacy) y, al usar los videos, aceptas los [Términos de YouTube](https://www.youtube.com/t/terms).")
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
            try app.eraseAllData(context: context)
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
            next = NextSet(exercise: String(localized: "Press banca") + " con mancuernas y agarre neutro en banco inclinado", number: 10, total: 12,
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
            for tapped in SettingsPart.allCases { await step("parte-\(round)", 1) { withAnimation(settle) { part = tapped } } }
            for tapped in SettingsPart.allCases { await step("parte-encima-\(round)", 0.15) { withAnimation(settle) { part = tapped } } }
            await step("quieta", 1) {}
            await step("parte-\(round)", 1) { withAnimation(settle) { part = .alert } }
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
    case health, healthRecovery, watch, assistants, icloud, backup, export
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
