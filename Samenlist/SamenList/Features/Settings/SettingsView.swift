import SwiftUI
import UserNotifications
import UIKit

enum SortMode: String, CaseIterable, Identifiable {
    case smart = "Slim"
    case category = "Categorie"
    case store = "Winkel"
    case alphabetical = "Alfabetisch"
    var id: String { rawValue }
}

enum AppAppearance: Int, CaseIterable, Identifiable {
    case system = 0, light = 1, dark = 2
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .system: return "Systeem"
        case .light:  return "Licht"
        case .dark:   return "Donker"
        }
    }
}

struct SettingsView: View {
    @AppStorage("notificationsEnabled") private var notificationsEnabled = true
    @AppStorage("notifyOnAdd")         private var notifyOnAdd = true
    @AppStorage("notifyOnCheck")       private var notifyOnCheck = true

    @AppStorage("approvalsRequired")   private var approvalsRequired = false

    @AppStorage("sortMode")            private var sortModeRaw = SortMode.smart.rawValue
    @AppStorage("groupByStore")        private var groupByStore = true

    @AppStorage("autosuggest")         private var autosuggest = true
    @AppStorage("suggestionsLimit")    private var suggestionsLimit = 10

    @AppStorage("appearance")          private var appearanceRaw = AppAppearance.system.rawValue

    @State private var notifStatus: UNAuthorizationStatus = .notDetermined

    private var sortMode: Binding<SortMode> {
        Binding(
            get: { SortMode(rawValue: sortModeRaw) ?? .smart },
            set: { sortModeRaw = $0.rawValue }
        )
    }
    private var appearance: Binding<AppAppearance> {
        Binding(
            get: { AppAppearance(rawValue: appearanceRaw) ?? .system },
            set: { appearanceRaw = $0.rawValue }
        )
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Familie")) {
                    Toggle("Nieuwe items moeten worden goedgekeurd", isOn: $approvalsRequired)
                        .onChange(of: approvalsRequired) { SettingsSync.shared.set($0, forKey: "approvalsRequired") }

                    NavigationLink {
                        ShareFamilyView()
                    } label: {
                        Label("Delen en uitnodigen", systemImage: "person.2.badge.plus")
                    }
                }

                Section(header: Text("Lijst")) {
                    Picker("Sorteren", selection: sortMode) {
                        ForEach(SortMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .onChange(of: sortMode.wrappedValue) { SettingsSync.shared.set($0.rawValue, forKey: "sortMode") }

                    Toggle("Groepeer per winkel", isOn: $groupByStore)
                        .onChange(of: groupByStore) { SettingsSync.shared.set($0, forKey: "groupByStore") }
                }

                Section(header: Text("Suggesties")) {
                    Toggle("Auto-suggesties", isOn: $autosuggest)
                        .onChange(of: autosuggest) { SettingsSync.shared.set($0, forKey: "autosuggest") }

                    Stepper(value: $suggestionsLimit, in: 4...50) {
                        Text("Maximaal: \(suggestionsLimit)")
                    }
                    .onChange(of: suggestionsLimit) { SettingsSync.shared.set($0, forKey: "suggestionsLimit") }

                    Button(role: .destructive) {
                        clearSuggestions()
                    } label: {
                        Label("Wis suggesties", systemImage: "trash")
                    }
                }

                Section(header: Text("Notificaties"), footer: notifFooter) {
                    Toggle("Notificaties aan", isOn: $notificationsEnabled)
                        .onChange(of: notificationsEnabled) { newVal in
                            SettingsSync.shared.set(newVal, forKey: "notificationsEnabled")
                            if newVal { requestNotifications() }
                        }

                    Toggle("Melding bij toevoegen", isOn: $notifyOnAdd)
                        .onChange(of: notifyOnAdd) { SettingsSync.shared.set($0, forKey: "notifyOnAdd") }
                        .disabled(!notificationsEnabled)

                    Toggle("Melding bij afvinken", isOn: $notifyOnCheck)
                        .onChange(of: notifyOnCheck) { SettingsSync.shared.set($0, forKey: "notifyOnCheck") }
                        .disabled(!notificationsEnabled)

                    if notifStatus == .denied {
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            Label("Open iOS instellingen", systemImage: "gearshape")
                        }
                    }
                }

                Section(header: Text("Weergave")) {
                    Picker("Thema", selection: appearance) {
                        ForEach(AppAppearance.allCases) { a in
                            Text(a.label).tag(a)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: appearance.wrappedValue) { newVal in
                        SettingsSync.shared.set(newVal.rawValue, forKey: "appearance")
                        applyAppearance(newVal)
                    }
                }

                Section {
                    HStack {
                        Text("Versie"); Spacer()
                        Text(appVersionString()).foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Instellingen")
        }
        .onAppear {
            refreshNotificationStatus()
            applyAppearance(AppAppearance(rawValue: appearanceRaw) ?? .system)
        }
    }

    private var notifFooter: some View {
        Group {
            switch notifStatus {
            case .authorized, .provisional, .ephemeral: Text("Meldingen zijn toegestaan.")
            case .denied: Text("Meldingen zijn geblokkeerd in iOS. Open de iOS instellingen om dit te wijzigen.")
            default: Text("Sta meldingen toe om updates te ontvangen bij wijzigingen in de lijst.")
            }
        }
    }

    private func refreshNotificationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                notifStatus = settings.authorizationStatus
                notificationsEnabled = (settings.authorizationStatus == .authorized
                                        || settings.authorizationStatus == .provisional
                                        || settings.authorizationStatus == .ephemeral)
            }
        }
    }

    private func requestNotifications() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
            DispatchQueue.main.async {
                notificationsEnabled = granted
                SettingsSync.shared.set(granted, forKey: "notificationsEnabled")
                refreshNotificationStatus()
            }
        }
    }

    private func clearSuggestions() {
        SuggestionStore.shared.clearAll()
    }

    private func applyAppearance(_ a: AppAppearance) {
        let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        let style: UIUserInterfaceStyle = {
            switch a {
            case .system: return .unspecified
            case .light:  return .light
            case .dark:   return .dark
            }
        }()
        scene?.windows.forEach { $0.overrideUserInterfaceStyle = style }
    }

    private func appVersionString() -> String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "-"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "-"
        return "\(v) (\(b))"
    }
}

struct ShareFamilyView: View {
    var body: some View {
        Form {
            Section(header: Text("Uitnodigen")) {
                Button { } label: { Label("Stuur uitnodiging", systemImage: "envelope") }
                Button { } label: { Label("Toon QR-code", systemImage: "qrcode") }
            }
            Section(header: Text("Beheer")) {
                NavigationLink { Text("Ledenoverzicht komt hier").navigationTitle("Familieleden") } label: {
                    Label("Familieleden", systemImage: "person.3")
                }
            }
        }
        .navigationTitle("Delen")
    }
}
