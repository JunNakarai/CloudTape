import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppSettingsKey.restoreLastPlayback) private var restoreLastPlayback = false
    @AppStorage(AppSettingsKey.theme) private var themeRawValue = AppTheme.system.rawValue

    private var appVersion: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String

        switch (version, build) {
        case let (version?, build?) where !version.isEmpty && !build.isEmpty:
            return "\(version) (\(build))"
        case let (version?, _) where !version.isEmpty:
            return version
        default:
            return String(localized: "Unknown")
        }
    }

    private var selectedTheme: Binding<AppTheme> {
        Binding {
            AppTheme(rawValue: themeRawValue) ?? .system
        } set: { newValue in
            themeRawValue = newValue.rawValue
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(String(localized: "Resume Last Playback Position"), isOn: $restoreLastPlayback)
                } header: {
                    Text("Playback")
                } footer: {
                    Text("Resume from where you left off the next time you open CloudTape. Playback starts when you tap Play.")
                }

                Section(String(localized: "Appearance")) {
                    Picker(String(localized: "Theme"), selection: selectedTheme) {
                        ForEach(AppTheme.allCases) { theme in
                            Text(theme.title).tag(theme)
                        }
                    }
                }

                Section(String(localized: "About")) {
                    LabeledContent("App Version", value: appVersion)

                    NavigationLink("OSS Licenses") {
                        OSSLicensesView()
                    }

                    Link("Privacy Policy", destination: URL(string: "https://junnakarai.github.io/CloudTape/privacy-policy.html")!)
                }
            }
            .navigationTitle(String(localized: "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "Done")) {
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct OSSLicensesView: View {
    var body: some View {
        Form {
            Section {
                Text("CloudTape does not bundle third-party open source libraries.")
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("OSS Licenses")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
#Preview("Settings") {
    SettingsView()
}
#endif
