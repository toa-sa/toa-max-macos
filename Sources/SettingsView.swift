import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(Localization.self) private var loc
    @AppStorage("appTheme") private var appTheme = AppTheme.system.rawValue
    @State private var versions: [String: String] = [:]

    var body: some View {
        @Bindable var model = model
        @Bindable var loc = loc
        TabView {
            Form {
                Section {
                    Picker(loc.t(.settingsLanguage), selection: $loc.setting) {
                        ForEach(AppLanguage.pickerOrder) { language in
                            Text(languageTitle(language)).tag(language)
                        }
                    }
                } footer: {
                    Text(loc.t(.settingsLanguageNote))
                        .font(TOAFont.font(9.5))
                        .foregroundStyle(ToaCharcoal.textSecondary)
                }

                Section(loc.t(.menuAppearance)) {
                    Picker(loc.t(.menuAppearance), selection: $appTheme) {
                        ForEach(AppTheme.allCases) { theme in
                            Text(loc.themeTitle(theme)).tag(theme.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text(loc.t(.settingsAppearanceNote))
                        .font(TOAFont.font(9.5))
                        .foregroundStyle(ToaCharcoal.textSecondary)
                }

                Section(loc.t(.settingsDownloadFolder)) {
                    HStack {
                        Text(model.downloadFolder.path)
                            .font(TOAFont.latin(9.5))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                        Spacer()
                        Button(loc.t(.settingsChange)) { model.changeFolder() }
                        Button(loc.t(.actionOpen)) { model.openFolder() }
                    }
                }

                Section(loc.t(.settingsDefaults)) {
                    Picker(loc.t(.inspectorFormat), selection: $model.profile) {
                        ForEach(MediaProfile.allCases) { profile in
                            Text(profile.name).tag(profile)
                        }
                    }
                    Picker(loc.t(.settingsQuality), selection: $model.quality) {
                        ForEach(QualityCap.allCases) { cap in
                            Text(loc.qualityCapLabel(cap)).tag(cap)
                        }
                    }
                    Picker(loc.t(.inspectorSpeed), selection: $model.speed) {
                        ForEach(DownloadSpeed.allCases) { speed in
                            Text("\(loc.speedTitle(speed)) — \(loc.speedDetail(speed))").tag(speed)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .tabItem { Label(loc.t(.settingsTabGeneral), systemImage: "gearshape") }

            Form {
                Section(loc.t(.settingsTabTools)) {
                    ForEach(["yt-dlp", "ffmpeg", "ffprobe", "deno", "aria2c"], id: \.self) { tool in
                        HStack {
                            Image(systemName: Tools.find(tool) != nil ? "checkmark.circle.fill" : "circle.dashed")
                                .foregroundStyle(Tools.find(tool) != nil ? ToaCharcoal.success : ToaCharcoal.warning)
                            Text(tool)
                                .font(TOAFont.latin(10.5))
                            Spacer()
                            Text(versions[tool] ?? (Tools.find(tool) == nil ? loc.t(.settingsNotInstalled) : "…"))
                                .font(TOAFont.latin(9))
                                .foregroundStyle(ToaCharcoal.textSecondary)
                                .lineLimit(1)
                        }
                    }
                }

                Section {
                    Text(loc.t(.settingsToolsUpdateNote))
                        .font(TOAFont.font(10))
                        .foregroundStyle(ToaCharcoal.textSecondary)

                    HStack {
                        Text("brew upgrade yt-dlp ffmpeg deno")
                            .font(TOAFont.latin(9.5))
                            .textSelection(.enabled)
                        Spacer()
                        Button(loc.t(.settingsCopy)) {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString("brew upgrade yt-dlp ffmpeg deno", forType: .string)
                        }
                    }
                } header: {
                    Text(loc.t(.settingsUpdates))
                } footer: {
                    Text(loc.t(.settingsToolsFooter))
                        .font(TOAFont.font(9.5))
                        .foregroundStyle(ToaCharcoal.textSecondary)
                }

                Section {
                    Button(loc.t(.settingsRecheck)) { Task { await model.checkTools(); await loadVersions() } }
                }
            }
            .formStyle(.grouped)
            .tabItem { Label(loc.t(.settingsTabTools), systemImage: "wrench.and.screwdriver") }

            Form {
                Section(loc.t(.settingsTabPrivacy)) {
                    Text(loc.t(.settingsPrivacyText))
                        .font(TOAFont.font(10.5))
                        .foregroundStyle(ToaCharcoal.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Section(loc.t(.settingsInstagram)) {
                    Text(loc.t(.settingsInstagramCookies))
                        .font(TOAFont.font(10.5))
                        .foregroundStyle(ToaCharcoal.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Section {
                    HStack(spacing: 12) {
                        TOADigitalLogo(height: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: "TOA Max " + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""))
                                .font(TOAFont.font(11, .bold))
                            Text(loc.t(.settingsCredits))
                                .font(TOAFont.font(9.5))
                                .foregroundStyle(ToaCharcoal.textSecondary)
                        }
                        Spacer()
                    }
                    Text(loc.t(.settingsBuiltOn))
                        .font(TOAFont.font(9.5))
                        .foregroundStyle(ToaCharcoal.textSecondary)
                }
            }
            .formStyle(.grouped)
            .tabItem { Label(loc.t(.settingsTabPrivacy), systemImage: "hand.raised") }
        }
        .frame(width: 580, height: 430)
        .task { await loadVersions() }
        .onChange(of: loc.setting) { _, _ in
            model.languageChanged()
        }
    }

    private func languageTitle(_ language: AppLanguage) -> String {
        switch language {
        case .system: loc.t(.langSystem)
        case .arabic: loc.t(.langArabic)
        case .english: loc.t(.langEnglish)
        }
    }

    private func loadVersions() async {
        for tool in ["yt-dlp", "ffmpeg", "ffprobe", "deno", "aria2c"] {
            versions[tool] = await Tools.version(tool)
        }
    }
}
