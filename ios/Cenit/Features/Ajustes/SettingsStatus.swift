import SwiftUI
import SwiftData
import UserNotifications
import CenitCore
import CenitDesign

// Lo que no pasa al entrenar («Señálalo»): lo que falta por atender, las conexiones, el recordatorio y tus datos.

/// El permiso de avisos de iOS.
enum AlertPermission: Hashable, Sendable {
    /// Todavía no se lee.
    case unknown
    case notAsked, allowed, denied

    /// `-cenitAvisosEstado negado | permitido | sin-preguntar` (capturas, solo Debug).
    @MainActor static func current() async -> AlertPermission {
        switch LaunchFlags.argument("-cenitAvisosEstado") {
        case "negado": return .denied
        case "permitido": return .allowed
        case "sin-preguntar": return .notAsked
        default: break
        }
        return switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: .allowed
        case .denied: .denied
        default: .notAsked
        }
    }
}

// MARK: - Por atender

/// Algo que falta y se arregla con un toque.
enum SettingsAttention: Hashable, Identifiable {
    /// Entrenamientos que no están en Salud.
    case missingWorkouts(Int)
    /// Salud no contestó al revisar: puede que falten.
    case healthUnreadable
    /// Salud contestó, pero no deja ver los de otras apps.
    case healthBlind
    case healthPermissions
    case healthDenied
    /// Sin entrenamientos todavía y sin Salud: la invitación.
    case connectHealth
    /// Hace cuántos días y cuántos entrenamientos sin copia.
    case oldBackup(days: Int, workouts: Int)
    case noBackup(workouts: Int)
    /// La copia automática de rutinas no se pudo guardar.
    case planBackupFailed
    /// Se pidió desconectar a Claude o ChatGPT y el servicio aún no se entera: todavía pueden leer la copia.
    case assistantStillReads

    static let assistantsIcon = "bubble.left.and.text.bubble.right"

    var id: String {
        switch self {
        case .missingWorkouts, .healthUnreadable, .healthBlind: "faltan"
        case .healthPermissions, .healthDenied, .connectHealth: "salud"
        case .oldBackup, .noBackup: "respaldo"
        case .planBackupFailed: "copias"
        case .assistantStillReads: "asistentes"
        }
    }

    /// Un respaldo es viejo desde los 30 días, si desde entonces entrenaste.
    static let oldBackupDays = 30
    /// Sin ningún respaldo, se dice desde los 10 entrenamientos.
    static let firstBackupWorkouts = 10

    /// La lista, en orden. Sale de lo guardado y del estado real; sin nada, no hay tarjeta.
    static func list(health: HealthStatus, recovery: HealthRecoveryModel.Entry, recoveryPhase: HealthRecoveryModel.Phase,
                     workouts: Int, lastBackup: Date?, sinceBackup: Int, planBackupFailed: Bool, syncs: Bool, assistantStillReads: Bool = false, now: Date,
                     calendar: Calendar = .current) -> [SettingsAttention] {
        var result: [SettingsAttention] = assistantStillReads ? [.assistantStillReads] : []
        // Sin permiso no hay nada que agregar todavía: primero va el permiso.
        if health == .connected || health == .partial, case .missing(let count) = recovery {
            if let count { result.append(.missingWorkouts(count)) } else { result.append(recoveryPhase == .blind ? .healthBlind : .healthUnreadable) }
        }
        switch health {
        case .partial: result.append(.healthPermissions)
        case .denied: result.append(.healthDenied)
        case .notConnected where workouts == 0: result.append(.connectHealth)
        default: break
        }
        if let lastBackup {
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: lastBackup), to: calendar.startOfDay(for: now)).day ?? 0
            if days >= oldBackupDays, sinceBackup > 0 { result.append(.oldBackup(days: days, workouts: sinceBackup)) }
        } else if workouts >= firstBackupWorkouts, !syncs {
            result.append(.noBackup(workouts: workouts))
        }
        if planBackupFailed { result.append(.planBackupFailed) }
        return result
    }

    /// Una invitación, no algo que falló: va sin ámbar.
    var isInvitation: Bool { self == .connectHealth }

    var icon: String {
        switch id {
        case "respaldo": "externaldrive"
        case "copias": "folder"
        case "asistentes": Self.assistantsIcon
        default: "heart"
        }
    }

    var title: String {
        switch self {
        case .missingWorkouts, .healthBlind: String(localized: "Faltan en Apple Salud", comment: "Ajustes: entrenamientos que no están en Salud")
        case .healthUnreadable: String(localized: "No se pudo revisar Salud")
        case .healthPermissions: String(localized: "Faltan permisos en Salud")
        case .healthDenied: String(localized: "Salud no tiene permiso")
        case .connectHealth: String(localized: "Conecta Apple Salud")
        case .oldBackup(let days, _): String(localized: "Respaldo de hace \(days) días")
        case .noBackup: String(localized: "Aún no tienes respaldo")
        case .planBackupFailed: String(localized: "Rutinas sin copiar")
        case .assistantStillReads: String(localized: "Falta desconectar", comment: "Claude y ChatGPT: se pidió desconectar y el servicio aún no lo sabe")
        }
    }

    var detail: String {
        switch self {
        case .missingWorkouts(let count): String(localized: "\(count) entrenamientos")
        case .healthUnreadable: String(localized: "Tus datos siguen en Curlift")
        case .healthBlind: String(localized: "Revisa cuáles agregar")
        case .healthPermissions: String(localized: "Falta leer o guardar algo")
        case .healthDenied: String(localized: "Tus sesiones no llegan a Salud")
        case .connectHealth: String(localized: "Pulso, peso y entrenamientos")
        case .oldBackup(_, let count), .noBackup(let count): String(localized: "\(count) entrenamientos sin copia")
        case .planBackupFailed: String(localized: "Siguen en este iPhone")
        case .assistantStillReads: String(localized: "Aún pueden leer tu copia", comment: "Claude y ChatGPT")
        }
    }

    var action: String {
        switch self {
        case .missingWorkouts: String(localized: "Agregar")
        case .healthUnreadable, .planBackupFailed: String(localized: "Reintentar")
        case .healthBlind, .healthDenied, .assistantStillReads: String(localized: "Revisar")
        case .healthPermissions: String(localized: "Permitir", comment: "Dar un permiso que falta")
        case .connectHealth: String(localized: "Conectar", comment: "Conectar Apple Salud")
        case .oldBackup, .noBackup: String(localized: "Respaldar", comment: "Hacer un respaldo")
        }
    }
}

/// La tarjeta de lo que falta. Al resolverse, el renglón se cierra y la tarjeta se va con el último.
struct SettingsAttentionCard: View {
    let items: [SettingsAttention]
    /// Se está volviendo a preguntar a Salud.
    var isRetrying = false
    let act: (SettingsAttention) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items) { item in
                VStack(spacing: 0) {
                    if item != items.first { CenitSeparator() }
                    row(item)
                }
                .transition(.opacity)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .cenitRaisedCard()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Por atender"))
    }

    private func row(_ item: SettingsAttention) -> some View {
        CenitAdaptiveRow(spacing: CenitSpacing.group, stackedSpacing: CenitSpacing.item) {
            if !typeSize.isAccessibilitySize {
                Image(systemName: item.icon).cenitIcon(.inButton)
                    .foregroundStyle(item.isInvitation ? CenitColor.label : CenitColor.caution)
                    .frame(width: SettingsRow<EmptyView>.iconWidth)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                Text(item.title).cenitFont(.chip).foregroundStyle(CenitColor.label)
                Text(item.detail).cenitText(.meta)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if item.isInvitation {
                Button(item.action) { act(item) }.buttonStyle(.cenitCapsule(.primary, size: .filter))
            } else {
                Button(item.action) { act(item) }.buttonStyle(AttentionButtonStyle())
                    .disabled(isRetrying && item == .healthUnreadable)
            }
        }
        .padding(.horizontal, CenitSpacing.rowInset)
        .padding(.vertical, CenitSpacing.group)
        .frame(minHeight: CenitButtonHeight.row)
    }
}

// MARK: - Renglones

/// Un renglón de Ajustes: su ícono, su nombre, cómo está y a dónde lleva.
struct SettingsRow<Trailing: View>: View {
    let icon: String
    let title: Text
    var value: String?
    var isDestructive = false
    let action: () -> Void
    @ViewBuilder let trailing: Trailing

    @Environment(\.dynamicTypeSize) private var typeSize

    static var iconWidth: CGFloat { 24 }

    var body: some View {
        Button(action: action) {
            HStack(spacing: CenitSpacing.group) {
                if !typeSize.isAccessibilitySize {
                    Image(systemName: icon).cenitIcon(.inButton)
                        .foregroundStyle(isDestructive ? CenitColor.destructive : CenitColor.secondaryLabel)
                        .frame(width: Self.iconWidth)
                        .accessibilityHidden(true)
                }
                CenitAdaptiveRow(spacing: CenitSpacing.item, stackedSpacing: CenitSpacing.line) {
                    title.cenitFont(.bodyText).foregroundStyle(isDestructive ? CenitColor.destructive : CenitColor.label)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let value {
                        Text(value).cenitText(.supporting, numeric: true)
                            .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                trailing
            }
            .padding(.horizontal, CenitSpacing.rowInset)
            .padding(.vertical, CenitSpacing.group)
            .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// Renglones en una sola tarjeta, con su media línea entre uno y otro.
struct SettingsRows<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    if row.id != rows.first?.id { CenitSeparator().padding(.leading, typeSize.isAccessibilitySize ? 0 : Self.indent) }
                    row
                }
            }
        }
        .cenitRaisedCard()
    }

    /// Donde empieza el nombre.
    private static var indent: CGFloat { 52 }
}

struct SettingsChevron: View {
    var body: some View {
        Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.tertiaryLabel).accessibilityHidden(true)
    }
}

/// Cómo está una conexión: bien, por atender o sin poner. Salta un poco cuando cambia.
struct SettingsSeal: View {
    enum State: Hashable { case good, attention, off }
    let state: State
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let size: CGFloat = 20
    private static let popFrom: CGFloat = 0.7

    var body: some View {
        ZStack {
            switch state {
            case .good: Circle().fill(CenitColor.Progress.week.color).overlay { mark("checkmark") }
            case .attention: Circle().fill(CenitColor.caution).overlay { mark("exclamationmark") }
            case .off: Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
            }
        }
        .frame(width: Self.size, height: Self.size)
        .id(state)
        .transition(CenitMotion.transition(.asymmetric(insertion: .scale(scale: Self.popFrom).combined(with: .opacity), removal: .identity),
                                           reduceMotion: reduceMotion))
        .accessibilityHidden(true)
    }

    private func mark(_ symbol: String) -> some View {
        Image(systemName: symbol).cenitFont(.legend, weight: .bold).imageScale(.small)
            .foregroundStyle(CenitColor.Progress.onAdvance.color)
            .dynamicTypeSize(...DynamicTypeSize.large) // el sello no crece con la letra
    }
}

// MARK: - Recordatorio

/// El recordatorio para entrenar: el aviso tal como llega, con su hora.
struct SettingsReminderCard: View {
    let routine: String?
    let permission: AlertPermission
    let failed: Bool
    @Binding var isOn: Bool
    @Binding var time: Date
    let allow: () -> Void
    let retry: () -> Void

    private static let glow = 0.20, glowEnd = 0.07, edge = 0.32

    private var blocked: Bool { isOn && (permission == .denied || permission == .notAsked) }

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.cardGap) {
            MonoToggle(Text("Recordatorio").fontWeight(.semibold), subtitle: Text("Los días que te toca entrenar"), isOn: $isOn)
            if blocked {
                PermissionNote(text: Text("No te llega: falta permitir los avisos."), allow: allow)
            }
            if failed {
                FailureNote(text: Text("No se pudieron actualizar los avisos. Puede seguir activa la hora anterior."), retry: retry)
            }
            notice
        }
        .padding(CenitSpacing.cardPadding)
        .background {
            let color = CenitColor.Progress.strong.color
            RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous)
                .fill(LinearGradient(colors: [color.opacity(Self.glow), color.opacity(Self.glowEnd)], startPoint: .top, endPoint: .bottom))
                .strokeBorder(color.opacity(Self.edge), lineWidth: CenitStroke.outline)
                .opacity(isOn ? 1 : 0)
        }
        .cenitRaisedCard()
        .accessibilityElement(children: .contain)
    }

    private var notice: some View {
        CenitAdaptiveRow(spacing: CenitSpacing.group, stackedSpacing: CenitSpacing.item) {
            HStack(spacing: CenitSpacing.group) {
                AppIconImage.inNotice.opacity(isOn ? 1 : CenitAlpha.half)
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: "Curlift").cenitFont(.chip)
                    Group {
                        if let routine { Text("Hoy toca \(routine). Es hora de entrenar.", comment: "Aviso del día que toca") }
                        else { Text("Hoy toca tu rutina. Es hora de entrenar.", comment: "Ajustes: ejemplo del aviso, sin rutinas todavía") }
                    }
                    .cenitFont(.meta).foregroundStyle(CenitColor.secondaryOnFill)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            DatePicker(selection: $time, displayedComponents: .hourAndMinute) { Text("Hora del recordatorio") }
                .labelsHidden()
                .disabled(!isOn)
                .fixedSize()
        }
        .padding(CenitSpacing.group)
        .background(CenitFill(), in: RoundedRectangle(cornerRadius: SettingsNextSetCard.zoneRadius, style: .continuous))
    }
}

/// Algo falló: qué pasó y su arreglo.
struct FailureNote: View {
    let text: Text
    let retry: () -> Void

    var body: some View {
        CenitAdaptiveRow(spacing: CenitSpacing.group, stackedSpacing: CenitSpacing.item) {
            text.cenitFont(.meta).foregroundStyle(CenitColor.label)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            Button("Reintentar", action: retry).buttonStyle(.cenitCapsule(.secondary, size: .filter))
        }
    }
}

/// El ícono de la app, el mismo que trae el aviso.
struct AppIconImage: View {
    private static let noticeSize: CGFloat = 32
    /// Del tamaño en que va en un aviso.
    static var inNotice: some View {
        AppIconImage()
            .frame(width: noticeSize, height: noticeSize)
            .clipShape(RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous))
            .accessibilityHidden(true)
    }

    var body: some View {
        if let image = Self.image {
            Image(uiImage: image).resizable().scaledToFit()
        } else {
            Color(darkPlate: CenitColor.DarkPlate.island)
                .overlay { Image(systemName: "sun.max.fill").cenitIcon(.inRow).foregroundStyle(CenitColor.sun(for: 1)) }
        }
    }

    private static let image: UIImage? = {
        let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any]
        let primary = icons?["CFBundlePrimaryIcon"] as? [String: Any]
        return (primary?["CFBundleIconFiles"] as? [String])?.last.flatMap { UIImage(named: $0) }
    }()
}
