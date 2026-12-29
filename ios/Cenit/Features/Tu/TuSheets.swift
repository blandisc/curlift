import SwiftUI
import SwiftData
import PhotosUI
import CenitCore
import CenitDesign

/// Perfil (tablero `TuMapa`, "Tu nombre"): nombre, foto, fecha de nacimiento, estatura y peso. Se usan para calorías y
/// pulso. El diseño no dibuja esta hoja: va con las piezas de hoja del sistema (cabecera, filas y el − y +).
struct ProfileSheet: View {
    let firstDate: Date?

    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]
    @Query private var settingsList: [AppSettings]
    @State private var photo: PhotosPickerItem?

    private var unit: MassUnit { settingsList.first?.massUnit ?? .regional() }

    var body: some View {
        if let profile = profiles.first {
            content(profile)
        } else {
            Color.clear.task {
                _ = UserProfile.current(in: context)
                context.saveOrReport()
            }
        }
    }

    private func content(_ profile: UserProfile) -> some View {
        @Bindable var bindable = profile
        return CenitSheetScreen {
            SheetHeader(Text("Perfil"), subtitle: Text("Se usa para calorías y pulso."))
            HStack(spacing: CenitSpacing.group) {
                InitialsAvatar(initials: InitialsAvatar.initials(of: profile.name),
                               image: ProfilePhoto.image(profile.photoData))
                PhotosPicker(selection: $photo, matching: .images) { [hasPhoto = profile.photoData != nil] in
                    Text(hasPhoto ? "Cambiar foto" : "Elegir foto")
                }
                .buttonStyle(.cenitCapsule(.secondary, size: .compact))
            }
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                Text("Nombre").cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                TextField(String(localized: "Tu nombre"), text: $bindable.name)
                    .cenitFont(.bodyText)
                    .textContentType(.name)
                    .padding(.horizontal, CenitSpacing.screenMargin)
                    .frame(minHeight: CenitButtonHeight.compact)
                    .background(CenitColor.fill, in: Capsule())
            }
            birthDate(profile)
            // Con libras, en pies y pulgadas; siempre se guarda en centímetros (`HeightUnit`).
            let imperial = unit == .pounds
            measure(Text("Estatura"), value: Binding(get: { HeightUnit.shown(profile.heightCentimeters ?? 170, imperial: imperial) },
                                                     set: { profile.heightCentimeters = HeightUnit.centimeters($0, imperial: imperial) }),
                    range: HeightUnit.range(imperial: imperial), step: 1, isSet: profile.heightCentimeters != nil) {
                HeightUnit.label($0, imperial: imperial)
            }
            // Se escribe en la unidad elegida (de 0.5 en 0.5 kg o de 1 en 1 lb) y se guarda en kilos.
            let step = unit == .pounds ? 1.0 : 0.5
            measure(Text("Peso"), value: Binding(get: { (MassText.shown(profile.bodyMassKilograms ?? 75, unit: unit) / step).rounded() * step },
                                                 set: { profile.bodyMassKilograms = MassText.kilograms($0, unit: unit) }),
                    range: unit == .pounds ? 66...550 : 30...250, step: step, isSet: profile.bodyMassKilograms != nil) {
                MassText.native($0, unit: unit)
            }
            Text(Self.healthNote(HealthStatus.current))
                .cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onChange(of: photo) { _, item in
            Task {
                // Se guarda chica (256), no la foto completa.
                if let data = try? await item?.loadTransferable(type: Data.self) {
                    profile.photoData = ProfilePhoto.downsized(data) ?? data
                }
                context.saveOrReport()
            }
        }
        .onDisappear { context.saveOrReport() }
        // Al abrir, lo más nuevo de Salud: fecha de nacimiento, estatura y peso (si no los cambiaste aquí).
        .task { await HealthProfileSync.refresh(context: context) }
    }

    /// De dónde salen la estatura y el peso, según el permiso real de Apple Salud (`HealthProfileSync` los trae).
    static func healthNote(_ status: HealthStatus) -> String {
        switch status {
        case .connected, .partial:
            String(localized: "Tu fecha de nacimiento, estatura y peso vienen de Apple Salud. Si los cambias aquí, se queda lo tuyo.")
        case .denied:
            String(localized: "Curlift no tiene permiso de Apple Salud: escríbelos aquí o dale permiso en Salud: Perfil, Apps, Curlift.")
        case .notConnected, .unavailable:
            String(localized: "Apple Salud todavía no está conectada: escríbelos aquí.")
        }
    }

    private func birthDate(_ profile: UserProfile) -> some View {
        CenitAdaptiveRow(spacing: CenitSpacing.item) {
            Text("Fecha de nacimiento").cenitFont(.bodyText).frame(maxWidth: .infinity, alignment: .leading)
            DatePicker(selection: Binding(get: { profile.birthDate ?? Self.defaultBirth }, set: { profile.birthDate = $0 }),
                       in: ...Date.now, displayedComponents: .date) { Text("Fecha de nacimiento") }
                .labelsHidden()
        }
    }

    private static var defaultBirth: Date {
        Calendar(identifier: .gregorian).date(from: DateComponents(year: 1990, month: 1, day: 1)) ?? .now
    }

    private func measure<V: Strideable & Sendable>(_ title: Text, value: Binding<V>, range: ClosedRange<V>, step: V.Stride,
                                                   isSet: Bool, format: @escaping (V) -> String) -> some View where V.Stride: Sendable {
        CenitAdaptiveRow {
            title.cenitFont(.bodyText).frame(maxWidth: .infinity, alignment: .leading)
            CenitStepper(title, value: value, in: range, step: step, format: format)
                .opacity(isSet ? 1 : CenitAlpha.muted)
        }
    }
}

/// Objetivo (tablero `TuMapa`): fuerza, músculo o salud, como "¿Qué buscas?" de Antes de empezar.
struct FocusSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var profiles: [UserProfile]

    var body: some View {
        let current = profiles.first?.focus
        CenitSheetScreen {
            SheetHeader(Text("Objetivo"), subtitle: Text("Con esto Curlift te recomienda programa y cómo subir el peso."))
            SeparatedRows {
                ForEach(TrainingFocus.allCases) { focus in
                    RadioRow(Text(focus.localizedName), subtitle: Text(focus.detail), isOn: current == focus) {
                        UserProfile.current(in: context).focus = focus
                        context.saveOrReport()
                        dismiss.closingKeyboard()
                    }
                }
            }
        }
    }
}
