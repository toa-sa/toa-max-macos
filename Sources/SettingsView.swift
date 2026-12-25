import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("appTheme") private var appTheme = AppTheme.system.rawValue
    @State private var versions: [String: String] = [:]

    var body: some View {
        @Bindable var model = model
        TabView {
            Form {
                Section("المظهر") {
                    Picker("المظهر", selection: $appTheme) {
                        ForEach(AppTheme.allCases) { theme in
                            Text(theme.title).tag(theme.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text("الفحمي مظهر داكن محايد بهوية تُوَا؛ والفاتح هو الافتراضي للطباعة والنهار.")
                        .font(TOAFont.font(9.5))
                        .foregroundStyle(ToaCharcoal.textSecondary)
                }

                Section("مجلد التنزيل") {
                    HStack {
                        Text(model.downloadFolder.path)
                            .font(TOAFont.latin(9.5))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                        Spacer()
                        Button("تغيير") { model.changeFolder() }
                        Button("فتح") { model.openFolder() }
                    }
                }

                Section("الافتراضي للتنزيل") {
                    Picker("الصيغة", selection: $model.profile) {
                        ForEach(MediaProfile.allCases) { profile in
                            Text(profile.name).tag(profile)
                        }
                    }
                    Picker("الجودة", selection: $model.quality) {
                        ForEach(QualityCap.allCases) { cap in
                            Text(cap.label).tag(cap)
                        }
                    }
                    Picker("السرعة", selection: $model.speed) {
                        ForEach(DownloadSpeed.allCases) { speed in
                            Text("\(speed.title) — \(speed.detail)").tag(speed)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .tabItem { Label("عام", systemImage: "gearshape") }

            Form {
                Section("الأدوات") {
                    ForEach(["yt-dlp", "ffmpeg", "ffprobe", "deno", "aria2c"], id: \.self) { tool in
                        HStack {
                            Image(systemName: Tools.find(tool) != nil ? "checkmark.circle.fill" : "circle.dashed")
                                .foregroundStyle(Tools.find(tool) != nil ? ToaCharcoal.success : ToaCharcoal.warning)
                            Text(tool)
                                .font(TOAFont.latin(10.5))
                            Spacer()
                            Text(versions[tool] ?? (Tools.find(tool) == nil ? "غير مثبت" : "…"))
                                .font(TOAFont.latin(9))
                                .foregroundStyle(ToaCharcoal.textSecondary)
                                .lineLimit(1)
                        }
                    }
                }

                Section {
                    Text("""
                    تحديث الأدوات يحمي التنزيل من تغييرات المنصات. نفّذ الأمر في الطرفية عند الحاجة:
                    """)
                    .font(TOAFont.font(10))
                    .foregroundStyle(ToaCharcoal.textSecondary)

                    HStack {
                        Text("brew upgrade yt-dlp ffmpeg deno")
                            .font(TOAFont.latin(9.5))
                            .textSelection(.enabled)
                        Spacer()
                        Button("نسخ") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString("brew upgrade yt-dlp ffmpeg deno", forType: .string)
                        }
                    }
                } header: {
                    Text("التحديث")
                } footer: {
                    Text("التطبيق يعيد المحاولة تلقائيًا إذا تغيّرت صيغ الموقع، لكن تحديث yt-dlp يبقى الأهم. صور تيك توك تُقرأ مباشرة من صفحة المنشور، فلا تحتاج أداة إضافية.")
                        .font(TOAFont.font(9.5))
                        .foregroundStyle(ToaCharcoal.textSecondary)
                }

                Section {
                    Button("إعادة الفحص") { Task { await model.checkTools(); await loadVersions() } }
                }
            }
            .formStyle(.grouped)
            .tabItem { Label("الأدوات", systemImage: "wrench.and.screwdriver") }

            Form {
                Section("الخصوصية") {
                    Text("""
                    يعمل التطبيق محليًا بالكامل. لا حسابات، لا تتبّع، ولا تُرسل بياناتك لأي خادم. الاتصالات فقط إلى المنصة لجلب الوسائط (وصور تيك توك من خوادمها)، وإلى fxtwitter لبيانات منشورات X العامة، وإلى npm عند حاجة yt-dlp لمكوّنه الرسمي.
                    """)
                    .font(TOAFont.font(10.5))
                    .foregroundStyle(ToaCharcoal.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                }

                Section("إنستقرام") {
                    Text("""
                    يمرّر التطبيق كوكيز جلستك من متصفحك إلى yt-dlp وقت التنزيل فقط. \
                    لا يخزّنها ولا يرسلها لأي جهة، وقد يطلب macOS إذن Keychain أول مرة.
                    """)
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
                            Text("من تطبيقات TOA Digital · toa.sa")
                                .font(TOAFont.font(9.5))
                                .foregroundStyle(ToaCharcoal.textSecondary)
                        }
                        Spacer()
                    }
                    Text("مبني على yt-dlp و FFmpeg.")
                        .font(TOAFont.font(9.5))
                        .foregroundStyle(ToaCharcoal.textSecondary)
                }
            }
            .formStyle(.grouped)
            .tabItem { Label("الخصوصية", systemImage: "hand.raised") }
        }
        .frame(width: 580, height: 430)
        .task { await loadVersions() }
    }

    private func loadVersions() async {
        for tool in ["yt-dlp", "ffmpeg", "ffprobe", "deno", "aria2c"] {
            versions[tool] = await Tools.version(tool)
        }
    }
}
