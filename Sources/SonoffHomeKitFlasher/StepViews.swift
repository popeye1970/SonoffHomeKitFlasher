import SwiftUI
import AppKit

// MARK: - Общие элементы

struct StepHeader: View {
    @EnvironmentObject var m: FlasherModel
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.largeTitle.bold())
                Spacer()
                Button { m.openHelp() } label: {
                    Label(tr("Справка"), systemImage: "questionmark.circle")
                }
                .buttonStyle(.borderless)
            }
            Text(subtitle).foregroundStyle(.secondary)
        }
        .padding(.bottom, 8)
    }
}

struct Card<Content: View>: View {
    var highlighted = false
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(highlighted ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(highlighted ? Color.accentColor : Color.secondary.opacity(0.2), lineWidth: highlighted ? 2 : 1)
            )
    }
}

struct NumberedStep: View {
    let n: Int
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)")
                .font(.callout.bold())
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.accentColor.opacity(0.2)))
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct WarningBanner: View {
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "bolt.trianglebadge.exclamationmark.fill")
                .foregroundStyle(.red)
                .font(.title2)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.red.opacity(0.1)))
    }
}

// MARK: - 1. Модель

struct ModelStepView: View {
    @EnvironmentObject var m: FlasherModel
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepHeader(title: tr("Какая у вас модель?"),
                       subtitle: tr("Название напечатано на корпусе. От модели зависят схема подключения и настройки прошивки."))
            Picker(tr("Модель"), selection: $m.model) {
                ForEach(Catalog.models) { item in
                    Text(item.marking == "—" ? item.title : "\(item.title)  ·  \(item.marking)").tag(item)
                }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: 420)
            HStack(spacing: 6) {
                Image(systemName: "cpu")
                Text(m.model.chip?.title ?? tr("определится автоматически"))
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            Card {
                Label(tr("Где контакты"), systemImage: "mappin.and.ellipse").font(.headline)
                Text(m.model.pinsText)
                Label(tr("Режим прошивки"), systemImage: "hand.point.up.left").font(.headline).padding(.top, 4)
                Text(m.model.bootText)
            }
        }
    }
}

// MARK: - 2. Прошивка

struct FirmwareStepView: View {
    @EnvironmentObject var m: FlasherModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepHeader(title: tr("Какую прошивку поставить?"),
                       subtitle: tr("Скачается самая свежая версия под ваш чип. Сменить прошивку потом можно в любой момент."))
            ForEach(FirmwareKind.allCases) { kind in
                let available = kind == .image ? !m.imageFiles.isEmpty : (kind == .haa ? m.model.haa : m.model.tasmota)
                Button { if available { m.firmware = kind } } label: {
                    Card(highlighted: m.firmware == kind) {
                        HStack {
                            Image(systemName: kind == .haa ? "homekit" : (kind == .image ? "internaldrive" : "globe"))
                                .font(.title)
                                .frame(width: 40)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(kind.title).font(.title3.bold())
                                    if kind == .haa {
                                        Text(tr("рекомендуется"))
                                            .font(.caption)
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(Capsule().fill(Color.green.opacity(0.2)))
                                    }
                                }
                                Text(kind.summary).foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
                .disabled(!available)
                .opacity(available ? 1 : 0.4)
            }
            if m.firmware == .image && !m.imageFiles.isEmpty {
                HStack {
                    Picker(tr("Файл"), selection: $m.selectedImage) {
                        ForEach(m.imageFiles, id: \.self) { u in
                            Text(u.lastPathComponent).tag(URL?.some(u))
                        }
                    }
                    .frame(maxWidth: 480)
                    Button(tr("Показать папку")) { m.revealImages() }
                }
            }
            if m.imageFiles.isEmpty {
                Text(tr("Готовых образов пока нет. Их делает кнопка «Сохранить образ с платы» на шаге прошивки."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear { m.refreshImages() }
    }
}

// MARK: - 3. Подключение

struct WiringStepView: View {
    @EnvironmentObject var m: FlasherModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepHeader(title: tr("Подключите плату к адаптеру"),
                       subtitle: tr("USB-TTL адаптер (CP2102, CH340 или FTDI) и 4 провода."))
            WarningBanner(text: tr("Sonoff не должен быть подключён к сети %@ В — ни во время распайки, ни во время прошивки. Питание идёт только от адаптера.", "\(Mains.volts)"))
            if let url = Bundle.main.url(forResource: "pinout_\(m.model.id)", withExtension: "jpg"),
               let img = NSImage(contentsOf: url) {
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: 760)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            WiringDiagram(modelName: m.model.title)
            VStack(alignment: .leading, spacing: 10) {
                NumberedStep(n: 1, text: tr("Переключите адаптер на 3.3 В (перемычка или переключатель). 5 В сожжёт чип."))
                NumberedStep(n: 2, text: m.model.pinsText)
                NumberedStep(n: 3, text: tr("Соедините: 3V3 → 3V3, GND → GND, TX адаптера → RX платы, RX адаптера → TX платы (крест-накрест)."))
                NumberedStep(n: 4, text: m.model.bootText)
                NumberedStep(n: 5, text: tr("Выберите порт ниже и нажмите «Подключиться»."))
            }
            Card {
                HStack {
                    Picker(tr("Порт"), selection: $m.selectedPort) {
                        if m.ports.isEmpty { Text(tr("Адаптер не найден")).tag(String?.none) }
                        ForEach(m.ports, id: \.self) { p in
                            Text(p.replacingOccurrences(of: "/dev/", with: "")).tag(String?.some(p))
                        }
                    }
                    .frame(maxWidth: 360)
                    Button { m.refreshPorts() } label: { Image(systemName: "arrow.clockwise") }
                        .help(tr("Обновить список портов"))
                }
                Toggle(tr("Быстрый режим (460800 бод)"), isOn: $m.fastMode)
                    .help(tr("Если связь обрывается при прошивке — выключите"))
                HStack {
                    Button(m.connected ? tr("Переподключиться") : tr("Подключиться")) { m.connect() }
                        .buttonStyle(.borderedProminent)
                        .disabled(m.busy || m.selectedPort == nil)
                    if m.connected {
                        Button(tr("Отключиться")) { m.disconnect() }.disabled(m.busy)
                    }
                }
                if let info = m.chipInfo {
                    Label(tr("Связь есть: %@, MAC %@", "\(info.name)", "\(info.mac)"), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }
            DeviceLogCard()
        }
        .onAppear { m.refreshPorts() }
    }
}

// MARK: - 4. Проверка

struct TestStepView: View {
    @EnvironmentObject var m: FlasherModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepHeader(title: tr("Проверка платы"),
                       subtitle: tr("Убедимся, что плата жива и всё подключено правильно, до того как что-то записывать."))
            if let info = m.chipInfo {
                Card {
                    infoRow(tr("Чип"), info.name)
                    infoRow(tr("MAC-адрес"), info.mac)
                    infoRow(tr("Память"), tr("%@ МБ", "\(m.model.backupSize(for: info.chip) / (1 << 20))"))
                    infoRow(tr("Загрузчик"), m.stubOK ? tr("вспомогательный (быстро, с бэкапом)") : tr("встроенный ROM (без бэкапа)"))
                    if let expected = m.model.chip, expected != info.chip {
                        Label(tr("Для %@ ожидался %@. Проверьте выбранную модель.", "\(m.model.title)", "\(expected.title)"), systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }
            }
            if m.canTestGPIO {
                Card {
                    Text(tr("Кнопка")).font(.headline)
                    HStack(spacing: 10) {
                        Circle()
                            .fill(m.buttonPressed == true ? Color.green : Color.secondary.opacity(0.3))
                            .frame(width: 18, height: 18)
                        Text(m.buttonPressed == true ? tr("Нажата") : tr("Нажмите кнопку на корпусе — индикатор загорится"))
                    }
                }
                Card {
                    Text(tr("Светодиод и реле")).font(.headline)
                    HStack {
                        Button(tr("Мигнуть светодиодом")) { m.blinkLED() }
                            .disabled(m.busy || m.model.ledGPIO == nil)
                        Button(tr("Щёлкнуть реле")) { m.clickRelay() }
                            .disabled(m.busy || m.model.relayGPIO == nil)
                    }
                    Text(tr("Реле при питании от USB обычно не щёлкает: его катушка питается от %@ В. Если светодиод мигнул — плата исправна.", "\(Mains.volts)"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                Card {
                    Text(tr("Тест кнопки и светодиода доступен только для плат на ESP8266. Для этой платы достаточно того, что чип ответил."))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .onAppear { m.startButtonWatch() }
        .onDisappear { m.stopButtonWatch() }
    }

    private func infoRow(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).foregroundStyle(.secondary).frame(width: 110, alignment: .leading)
            Text(v).textSelection(.enabled)
        }
    }
}

// MARK: - 5. Прошивка

struct FlashStepView: View {
    @EnvironmentObject var m: FlasherModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepHeader(title: tr("Прошивка"),
                       subtitle: "\(m.model.title) · \(m.firmware.title) · \(m.chipInfo?.name ?? "")")
            Card {
                Toggle(isOn: $m.makeBackup) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("Сохранить оригинальную прошивку для отката"))
                        Text(m.stubOK
                             ? tr("Файл сохранится в «Документы → Sonoff HomeKit Flasher». Займёт около минуты.")
                             : tr("Недоступно: вспомогательный загрузчик не запустился."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(!m.stubOK || m.busy)
            }
            HStack {
                Picker(tr("Что записать"), selection: $m.firmware) {
                    ForEach(FirmwareKind.allCases) { k in Text(k.title).tag(k) }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 560)
                .disabled(m.busy)
            }
            if m.firmware == .image {
                HStack {
                    if m.imageFiles.isEmpty {
                        Text(tr("Готовых образов пока нет. Их делает кнопка «Сохранить образ с платы» на шаге прошивки."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Picker(tr("Файл"), selection: $m.selectedImage) {
                            ForEach(m.imageFiles, id: \.self) { u in
                                Text(u.lastPathComponent).tag(URL?.some(u))
                            }
                        }
                        .frame(maxWidth: 480)
                    }
                    Button(tr("Показать папку")) { m.revealImages() }
                }
            }
            if m.firmware != .image {
                WiFiCard()
            }
            HStack {
                Button {
                    m.startFlash()
                } label: {
                    Label(m.firmware == .image ? tr("Записать образ") : tr("Прошить %@", "\(m.firmware.title)"), systemImage: "bolt.fill")
                        .padding(.horizontal, 10).padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(m.busy || !m.connected || m.wifiProblem != nil)

                Button(tr("Записать другой файл…")) { m.restoreBackup() }
                    .disabled(m.busy || !m.connected)
                Toggle(tr("Оставить мой Wi-Fi и настройки"), isOn: $m.imageKeepsSettings)
                    .toggleStyle(.checkbox)
                    .help(tr("Образ с вашим Wi-Fi нельзя никому передавать: в нём пароль"))
                Button(tr("Сохранить образ с платы")) { m.dumpFlash() }
                    .disabled(m.busy || !m.connected || !m.stubOK)
                    .help(tr("Снимает память платы и сохраняет готовый образ для других Sonoff (без данных HomeKit)"))
            }
            if m.busy || m.progress != nil {
                VStack(alignment: .leading, spacing: 6) {
                    Text(m.status)
                    if let p = m.progress {
                        ProgressView(value: p)
                        Text("\(Int(p * 100))%").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    } else {
                        ProgressView().progressViewStyle(.linear)
                    }
                }
            } else if !m.status.isEmpty {
                Text(m.status).foregroundStyle(.green)
            }
            LogView(lines: m.log)
        }
        .onAppear { m.refreshImages() }
    }
}

struct LogView: View {
    let lines: [String]
    var title: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if title != "" {
                Text(title ?? tr("Журнал")).font(.headline)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                            Text(line).font(.caption.monospaced()).id(i)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .textSelection(.enabled)
                }
                .frame(height: 180)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.06)))
                .onChange(of: lines.count) { n in
                    if n > 0 { proxy.scrollTo(n - 1, anchor: .bottom) }
                }
            }
        }
    }
}

// MARK: - Журнал устройства

struct DeviceLogCard: View {
    @EnvironmentObject var m: FlasherModel
    var body: some View {
        Card {
            Label(tr("Журнал устройства"), systemImage: "text.alignleft").font(.headline)
            if m.monitorActive && m.bootloaderStuck {
                Label(tr("Плата всё ещё в режиме прошивки. Выньте адаптер из USB и вставьте обратно, не нажимая кнопку, — Sonoff запустится с новой прошивкой."), systemImage: "arrow.triangle.2.circlepath")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(tr("Не отключая провода, выньте адаптер из USB и вставьте обратно, не нажимая кнопку. Sonoff запустится в обычном режиме, а здесь будет видно всё, что он пишет."))
                .fixedSize(horizontal: false, vertical: true)
            Text(tr("Питания от адаптера может не хватать для Wi-Fi: если в журнале видны постоянные перезагрузки, дело, скорее всего, в этом."))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                if m.monitorActive {
                    Button(tr("Остановить")) { m.stopMonitor() }
                    Label(m.monitorPortConnected ? tr("Порт открыт, читаю…") : tr("Жду адаптер…"),
                          systemImage: m.monitorPortConnected ? "dot.radiowaves.left.and.right" : "hourglass")
                        .foregroundStyle(m.monitorPortConnected ? .green : .secondary)
                } else {
                    Button(tr("Смотреть журнал")) { m.startMonitor() }
                        .disabled(m.busy || m.selectedPort == nil)
                }
                Spacer()
                if !m.deviceLog.isEmpty {
                    Button(tr("Скопировать журнал")) { m.copyToClipboard(m.deviceLog.joined(separator: "\n")) }
                }
            }
            if m.monitorActive || !m.deviceLog.isEmpty {
                LogView(lines: m.deviceLog, title: "")
            }
        }
    }
}

// MARK: - 6. Готово

/// «Сразу настроить Wi-Fi» — по желанию. Если выключено, заранее предупреждаем о ручных шагах.
struct WiFiCard: View {
    @EnvironmentObject var m: FlasherModel

    var body: some View {
        Card(highlighted: m.wifiWillBeUsed) {
            Toggle(isOn: $m.wifiSetupEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Сразу настроить Wi-Fi"))
                    Text(tr("Sonoff подключится к вашей сети без iPhone и страницы настройки."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .disabled(m.busy || !m.wifiAvailable)

            if !m.wifiAvailable {
                Text(tr("Для этой модели нет готовой конфигурации HAA, поэтому Wi-Fi и конфигурацию нужно будет ввести вручную на странице настройки после прошивки."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if m.wifiSetupEnabled {
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                    GridRow {
                        Text(tr("Сеть"))
                        TextField("", text: $m.wifiSSID)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 300)
                            .onChange(of: m.wifiSSID) { ssid in
                                if let saved = WiFiKeychain.password(for: ssid) { m.wifiPassword = saved }
                            }
                    }
                    GridRow {
                        Text(tr("Пароль"))
                        SecureField("", text: $m.wifiPassword)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 300)
                    }
                }
                .disabled(m.busy)
                Toggle(tr("Запомнить в Связке ключей"), isOn: $m.wifiRemember)
                    .toggleStyle(.checkbox)
                    .disabled(m.busy)
                Text(tr("Только 2.4 ГГц. Пароль передаётся только на Sonoff и больше никуда."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(m.firmware == .tasmota
                     ? tr("Настройки уйдут по проводу сразу после прошивки. Не отключайте провода, пока она не закончится.")
                     : tr("После прошивки отключите провода и включите Sonoff в розетку — Mac на полминуты подключится к нему и передаст настройки."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let p = m.wifiProblem {
                    Label(p, systemImage: "exclamationmark.circle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            } else {
                Label(m.firmware == .tasmota
                      ? tr("Без этого после прошивки понадобится iPhone или компьютер: подключиться к сети tasmota-…, выбрать домашний Wi-Fi и ввести пароль. Это ещё 3–5 минут.")
                      : tr("Без этого после прошивки понадобится iPhone: подключиться к сети Sonoff, выбрать домашний Wi-Fi, ввести пароль и вставить конфигурацию. Это ещё 3–5 минут."),
                      systemImage: "info.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct DoneStepView: View {
    @EnvironmentObject var m: FlasherModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepHeader(title: tr("Прошивка записана"),
                       subtitle: m.verifyResult == true ? tr("Контрольная сумма совпала.") : tr("Запись завершена."))
            Card {
                NumberedStep(n: 1, text: tr("Отключите провода адаптера и закройте корпус."))
                NumberedStep(n: 2, text: tr("Подключите Sonoff к сети %@ В.", "\(Mains.volts)"))
            }
            if m.flashedKind == .haa {
                if m.flashedWiFi != nil {
                    haaAutoSetup
                    if case .failed = m.wifiState { haaInstructions }
                } else {
                    haaInstructions
                }
            } else if m.flashedKind == .image {
                imageInstructions
            } else {
                if m.flashedWiFi != nil { tasmotaWiFiResult }
                if m.flashedWiFi == nil || isFailed { tasmotaInstructions } else { tasmotaModuleHint }
            }
            DeviceLogCard()
            if m.backupURL != nil {
                Button(tr("Показать бэкап в Finder")) { m.revealBackup() }
            }
            if AppInfo.repoURL != nil {
                Button(tr("Сообщить об ошибке…")) { m.reportIssue() }
            }
            Button(tr("Прошить ещё одно устройство")) { m.flashAnother() }
        }
    }

    private var isFailed: Bool {
        if case .failed = m.wifiState { return true }
        return false
    }

    /// Текущее состояние передачи Wi-Fi: ход работы, успех или ошибка.
    @ViewBuilder private var wifiStateView: some View {
        switch m.wifiState {
        case .idle:
            EmptyView()
        case .working(let s):
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text(s)
            }
        case .done(let s):
            Label(s, systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .fixedSize(horizontal: false, vertical: true)
        case .failed(let s):
            Label(s, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var haaAutoSetup: some View {
        Card(highlighted: true) {
            Text(tr("Передача настроек Wi-Fi")).font(.headline)
            NumberedStep(n: 3, text: tr("Включите Sonoff в розетку и нажмите кнопку ниже. Mac на полминуты подключится к сети %@, передаст ей Wi-Fi и конфигурацию и вернётся в вашу сеть.", m.haaAPName))
            wifiStateView
            HStack {
                switch m.wifiState {
                case .idle:
                    Button(tr("Передать настройки")) { m.sendHAAWiFi() }
                        .buttonStyle(.borderedProminent)
                case .working:
                    Button(tr("Отмена")) { m.cancelWiFi() }
                case .failed:
                    Button(tr("Попробовать ещё раз")) { m.sendHAAWiFi() }
                    Text(tr("Или настройте вручную с iPhone — инструкция ниже."))
                        .foregroundStyle(.secondary)
                case .done:
                    EmptyView()
                }
            }
            NumberedStep(n: 4, text: tr("В приложении «Дом»: + → Добавить аксессуар → Другие параметры. Код: 021-82-017. На предупреждение о несертифицированном аксессуаре нажмите «Всё равно добавить»."))
            HStack(alignment: .center, spacing: 20) {
                QRCodeView(text: HomeKitQR.haaPayload)
                VStack(alignment: .leading, spacing: 10) {
                    Text(tr("Наведите камеру iPhone на этот код: «Дом» → + → Добавить аксессуар."))
                        .fixedSize(horizontal: false, vertical: true)
                    Text("021-82-017").font(.title2.monospaced().bold())
                    Button(tr("Скопировать код")) { m.copyToClipboard("02182017") }
                }
            }
            Label(tr("Если в «Доме» уже есть устройства с HAA, не сканируйте QR-код: он у всех HAA одинаковый, и iPhone найдёт уже добавленное устройство. Нажмите + → Добавить аксессуар → Другие параметры, выберите новый Sonoff и введите код 021-82-017 вручную."), systemImage: "info.circle")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var tasmotaWiFiResult: some View {
        Card(highlighted: !isFailed) {
            Text(tr("Wi-Fi для Tasmota")).font(.headline)
            wifiStateView
        }
    }

    private var tasmotaModuleHint: some View {
        Card {
            Text(tr("Настройка Tasmota")).font(.headline)
            NumberedStep(n: 3, text: tr("Откройте его адрес в браузере → Configuration → Configure Module и выберите модель (или вставьте шаблон)."))
            if let url = m.model.templateURL {
                Link(tr("Шаблоны Tasmota для %@", "\(m.model.title)"), destination: url)
            }
        }
    }

    private var haaInstructions: some View {
        Card {
            Text(tr("Настройка HAA")).font(.headline)
            NumberedStep(n: 3, text: tr("На iPhone подключитесь к Wi-Fi сети HAA-XXXXXX — откроется страница настройки."))
            NumberedStep(n: 4, text: tr("Выберите домашний Wi-Fi (2.4 ГГц), введите пароль и вставьте конфигурацию ниже. Нажмите Save."))
            if let cfg = m.model.haaConfig {
                HStack(alignment: .top) {
                    Text(cfg)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.06)))
                    Button(tr("Скопировать")) { m.copyToClipboard(cfg) }
                }
            } else {
                Link(tr("Конфигурация для %@ — в базе HAA", "\(m.model.title)"), destination: HAAConfigs.wikiURL)
            }
            NumberedStep(n: 5, text: tr("Устройство само докачает основную прошивку и перезагрузится (2–5 минут)."))
            NumberedStep(n: 6, text: tr("В приложении «Дом»: + → Добавить аксессуар → Другие параметры. Код: 021-82-017. На предупреждение о несертифицированном аксессуаре нажмите «Всё равно добавить»."))
            HStack(alignment: .center, spacing: 20) {
                QRCodeView(text: HomeKitQR.haaPayload)
                VStack(alignment: .leading, spacing: 10) {
                    Text(tr("Наведите камеру iPhone на этот код: «Дом» → + → Добавить аксессуар."))
                        .fixedSize(horizontal: false, vertical: true)
                    Text("021-82-017").font(.title2.monospaced().bold())
                    Button(tr("Скопировать код")) { m.copyToClipboard("02182017") }
                }
            }
            Label(tr("Если в «Доме» уже есть устройства с HAA, не сканируйте QR-код: он у всех HAA одинаковый, и iPhone найдёт уже добавленное устройство. Нажмите + → Добавить аксессуар → Другие параметры, выберите новый Sonoff и введите код 021-82-017 вручную."), systemImage: "info.circle")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var imageInstructions: some View {
        Card {
            Text(tr("Готовый образ записан")).font(.headline)
            NumberedStep(n: 3, text: tr("Если в образе ваш Wi-Fi, Sonoff сам подключится к сети через минуту после включения. Если образ без настроек, появится сеть HAA-… со страницей настройки."))
            NumberedStep(n: 4, text: tr("В приложении «Дом»: + → Добавить аксессуар. Код: 021-82-017."))
            HStack(alignment: .center, spacing: 20) {
                QRCodeView(text: HomeKitQR.haaPayload)
                VStack(alignment: .leading, spacing: 10) {
                    Text("021-82-017").font(.title2.monospaced().bold())
                    Button(tr("Скопировать код")) { m.copyToClipboard("02182017") }
                }
            }
            Label(tr("Если в «Доме» уже есть устройства с HAA, не сканируйте QR-код: он у всех HAA одинаковый, и iPhone найдёт уже добавленное устройство. Нажмите + → Добавить аксессуар → Другие параметры, выберите новый Sonoff и введите код 021-82-017 вручную."), systemImage: "info.circle")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var tasmotaInstructions: some View {
        Card {
            Text(tr("Настройка Tasmota")).font(.headline)
            NumberedStep(n: 3, text: tr("Подключитесь к Wi-Fi сети tasmota-XXXXXX и откройте в браузере http://192.168.4.1."))
            NumberedStep(n: 4, text: tr("Введите домашний Wi-Fi (2.4 ГГц). Устройство перезагрузится и получит адрес в вашей сети."))
            NumberedStep(n: 5, text: tr("Откройте его адрес в браузере → Configuration → Configure Module и выберите модель (или вставьте шаблон)."))
            if let url = m.model.templateURL {
                Link(tr("Шаблоны Tasmota для %@", "\(m.model.title)"), destination: url)
            }
        }
    }
}
