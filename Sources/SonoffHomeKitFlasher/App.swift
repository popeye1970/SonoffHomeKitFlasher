import SwiftUI
import AppKit

@main
struct SonoffHomeKitFlasherApp: App {
    @StateObject private var model = FlasherModel()

    init() {
        // Нужно, когда приложение запущено не из .app (swift run)
        NSApplication.shared.setActivationPolicy(.regular)
        DispatchQueue.main.async { NSApplication.shared.activate(ignoringOtherApps: true) }
    }

    var body: some Scene {
        WindowGroup("Sonoff HomeKit Flasher") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 880, minHeight: 640)
        }
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .help) {
                Button(tr("Справка Sonoff HomeKit Flasher")) { model.openHelp("start") }
                    .keyboardShortcut("?", modifiers: .command)
                Button(tr("Безопасность")) { model.openHelp("safety") }
                Button(tr("Если что-то не так")) { model.openHelp("troubleshoot") }
                if AppInfo.repoURL != nil {
                    Divider()
                    Button(tr("Сообщить об ошибке…")) { model.reportIssue() }
                }
            }
            CommandGroup(after: .appInfo) {
                Button(tr("Поддержать проект…")) { model.showSupport = true }
            }
        }

        Settings {
            SettingsView()
                .environmentObject(model)
        }
    }
}

struct PreferencePickers: View {
    @EnvironmentObject var m: FlasherModel
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(tr("Язык")).font(.caption).foregroundStyle(.secondary)
            Picker("", selection: $m.language) {
                ForEach(AppLanguage.allCases) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            Text(tr("Напряжение сети")).font(.caption).foregroundStyle(.secondary)
                .padding(.top, 4)
            Picker("", selection: $m.mains) {
                ForEach(MainsSetting.allCases) { Text($0.title).tag($0) }
            }
            .labelsHidden()
        }
    }
}

struct SettingsView: View {
    var body: some View {
        PreferencePickers()
            .padding(20)
            .frame(width: 320)
    }
}

struct ContentView: View {
    @EnvironmentObject var m: FlasherModel

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(spacing: 0) {
                if let up = m.update {
                    HStack {
                        Image(systemName: "arrow.down.circle.fill").foregroundStyle(.blue)
                        Text(tr("Доступна новая версия %@", up.version))
                        Spacer()
                        Link(tr("Скачать"), destination: up.url)
                        Button { m.update = nil } label: { Image(systemName: "xmark") }
                            .buttonStyle(.borderless)
                    }
                    .padding(10)
                    .background(Color.blue.opacity(0.12))
                }
                ScrollView {
                    Group {
                        switch m.step {
                        case .model: ModelStepView()
                        case .firmware: FirmwareStepView()
                        case .wiring: WiringStepView()
                        case .test: TestStepView()
                        case .flash: FlashStepView()
                        case .done: DoneStepView()
                        }
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if let e = m.errorText {
                    HStack(alignment: .top) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        Text(e).textSelection(.enabled)
                        Spacer()
                        Button(tr("Справка")) { m.openHelp("troubleshoot") }
                        if AppInfo.repoURL != nil {
                            Button(tr("Сообщить об ошибке…")) { m.reportIssue() }
                        }
                        Button { m.errorText = nil } label: { Image(systemName: "xmark") }
                            .buttonStyle(.borderless)
                    }
                    .padding(12)
                    .background(Color.orange.opacity(0.12))
                }
                Divider()
                footer
            }
        }
        .environment(\.layoutDirection, m.language.resolved == "ar" ? .rightToLeft : .leftToRight)
        .sheet(isPresented: $m.showHelp) { HelpView().environmentObject(m) }
        .sheet(isPresented: $m.showSupport) { SupportView().environmentObject(m) }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Sonoff HomeKit Flasher")
                .font(.title3.bold())
                .padding(.bottom, 12)
            ForEach(FlasherModel.Step.allCases) { s in
                Button {
                    if m.canGo(to: s) { m.step = s }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: s.icon).frame(width: 20)
                        Text(s.title)
                        Spacer()
                        if s.rawValue < m.step.rawValue {
                            Image(systemName: "checkmark").foregroundStyle(.green)
                        }
                    }
                    .padding(.vertical, 7)
                    .padding(.horizontal, 10)
                    .background(m.step == s ? Color.accentColor.opacity(0.18) : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .opacity(m.canGo(to: s) || m.step == s ? 1 : 0.45)
            }
            Spacer()
            HStack(spacing: 14) {
                Button { m.openHelp() } label: { Label(tr("Справка"), systemImage: "questionmark.circle") }
                Button { m.showSupport = true } label: { Label(tr("Поддержать"), systemImage: "heart") }
            }
            .buttonStyle(.borderless)
            .font(.callout)
            .padding(.bottom, 10)
            PreferencePickers()
                .padding(.bottom, 8)
            if let info = m.chipInfo {
                VStack(alignment: .leading, spacing: 2) {
                    Label(tr("Подключено"), systemImage: "dot.radiowaves.left.and.right")
                        .foregroundStyle(.green)
                    Text("\(info.name) · \(info.mac)")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .frame(width: 220)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.6))
    }

    private var footer: some View {
        HStack {
            Button(tr("Назад")) { m.back() }
                .disabled(m.step == .model || m.busy)
            Spacer()
            if m.busy {
                ProgressView().controlSize(.small)
                Text(m.status).foregroundStyle(.secondary)
            }
            Spacer()
            if m.step != .done && m.step != .flash {
                Button(tr("Далее")) { m.next() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!m.nextEnabled)
            }
        }
        .padding(14)
    }
}
