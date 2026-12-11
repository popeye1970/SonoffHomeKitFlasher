import SwiftUI
import AppKit

struct HelpView: View {
    @EnvironmentObject var m: FlasherModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack(spacing: 0) {
            List(HelpContent.topics, selection: Binding(
                get: { m.helpTopicID as String? },
                set: { if let v = $0 { m.helpTopicID = v } })) { t in
                Label(t.title, systemImage: t.icon).tag(t.id as String?)
            }
            .listStyle(.sidebar)
            .frame(width: 230)
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                ScrollView {
                    let topic = HelpContent.topic(m.helpTopicID)
                    VStack(alignment: .leading, spacing: 14) {
                        Label(topic.title, systemImage: topic.icon).font(.title2.bold())
                        Text(Self.markdown(topic.body))
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                        if L10n.lang != "ru" && L10n.lang != "en" {
                            Text("Help is available in English and Russian.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Divider()
                HStack {
                    if AppInfo.repoURL != nil {
                        Button(tr("Сообщить об ошибке…")) { m.reportIssue() }
                    }
                    Spacer()
                    Button(tr("Закрыть")) { dismiss() }
                        .keyboardShortcut(.defaultAction)
                }
                .padding(12)
            }
        }
        .frame(width: 820, height: 560)
    }

    static func markdown(_ s: String) -> AttributedString {
        let opts = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: s, options: opts)) ?? AttributedString(s)
    }
}

struct SupportView: View {
    @EnvironmentObject var m: FlasherModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
            Text(AppInfo.name).font(.title2.bold())
            Text(tr("Версия %@", AppInfo.version)).foregroundStyle(.secondary)
            Text(tr("Программа бесплатная. Если она вам помогла, можно поддержать разработку небольшим пожертвованием."))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if AppInfo.activeDonations.isEmpty {
                Text(tr("Ссылки для пожертвований появятся в следующей версии."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                HStack(spacing: 10) {
                    ForEach(AppInfo.activeDonations) { d in
                        Button {
                            if let u = URL(string: d.url) { NSWorkspace.shared.open(u) }
                        } label: {
                            Label(d.name, systemImage: d.icon)
                        }
                        .controlSize(.large)
                    }
                }
            }
            Divider()
            Text(tr("Прошивку HAA бесплатно разрабатывает José A. Jiménez Campos. Его тоже стоит поддержать."))
                .font(.callout)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Link("HAA", destination: AppInfo.haaURL)
                Text("·").foregroundStyle(.secondary)
                Link("Tasmota", destination: AppInfo.tasmotaURL)
                Text("·").foregroundStyle(.secondary)
                Link("esptool", destination: AppInfo.esptoolURL)
                if let repo = AppInfo.repoURL {
                    Text("·").foregroundStyle(.secondary)
                    Link("GitHub", destination: repo)
                }
            }
            .font(.callout)
            Text(tr("SONOFF — торговая марка ITEAD, HomeKit — Apple. Проект не связан с ними. Лицензия GPL-2.0."))
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(tr("Закрыть")) { dismiss() }
                .keyboardShortcut(.defaultAction)
        }
        .padding(28)
        .frame(width: 520)
    }
}
