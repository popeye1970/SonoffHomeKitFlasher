import Foundation
import AppKit

@MainActor
final class FlasherModel: ObservableObject {
    enum Step: Int, CaseIterable, Identifiable {
        case model, firmware, wiring, test, flash, done
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .model: return tr("Модель")
            case .firmware: return tr("Прошивка")
            case .wiring: return tr("Подключение")
            case .test: return tr("Проверка")
            case .flash: return tr("Прошивка платы")
            case .done: return tr("Готово")
            }
        }
        var icon: String {
            switch self {
            case .model: return "switch.2"
            case .firmware: return "shippingbox"
            case .wiring: return "cable.connector"
            case .test: return "stethoscope"
            case .flash: return "bolt"
            case .done: return "checkmark.seal"
            }
        }
        var helpTopic: String {
            switch self {
            case .model: return "start"
            case .firmware: return "firmware"
            case .wiring: return "wiring"
            case .test: return "troubleshoot"
            case .flash: return "images"
            case .done: return "home"
            }
        }
    }

    @Published var language: AppLanguage = AppLanguage(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .system {
        didSet { applySettings() }
    }
    @Published var mains: MainsSetting = MainsSetting(rawValue: UserDefaults.standard.string(forKey: "mains") ?? "") ?? .auto {
        didSet { applySettings() }
    }

    @Published var step: Step = .model
    @Published var model: SonoffModel = Catalog.models[0]
    @Published var firmware: FirmwareKind = .haa

    @Published var ports: [String] = []
    @Published var selectedPort: String?
    @Published var fastMode = true

    @Published var chipInfo: ChipInfo?
    @Published var stubOK = false
    @Published var busy = false
    @Published var status = ""
    @Published var progress: Double?
    @Published var errorText: String?
    @Published var log: [String] = []

    @Published var makeBackup = false
    @Published var backupURL: URL?
    @Published var flashedKind: FirmwareKind?
    @Published var verifyResult: Bool?

    @Published var buttonPressed: Bool?

    @Published var deviceLog: [String] = []
    @Published var monitorActive = false
    @Published var monitorPortConnected = false
    private var monitor: SerialMonitor?
    private var partialLine = ""

    private var loader: ESPLoader?
    private let serialQueue = DispatchQueue(label: "sonoff.serial")
    private var watchTask: Task<Void, Never>?

    var connected: Bool { chipInfo != nil }

    @Published var imageKeepsSettings = true
    @Published var showHelp = false
    @Published var helpTopicID = "start"
    @Published var showSupport = false
    @Published var update: UpdateInfo?

    @Published var imageFiles: [URL] = []
    @Published var selectedImage: URL?

    // MARK: Wi-Fi сразу после прошивки (по желанию)
    enum WiFiState: Equatable {
        case idle
        case working(String)
        case done(String)
        case failed(String)
    }
    @Published var wifiSetupEnabled: Bool = UserDefaults.standard.object(forKey: "wifiSetup") as? Bool ?? true {
        didSet { UserDefaults.standard.set(wifiSetupEnabled, forKey: "wifiSetup") }
    }
    @Published var wifiSSID: String = UserDefaults.standard.string(forKey: "wifiSSID") ?? ""
    @Published var wifiPassword: String = ""
    @Published var wifiRemember: Bool = UserDefaults.standard.object(forKey: "wifiRemember") as? Bool ?? true {
        didSet { UserDefaults.standard.set(wifiRemember, forKey: "wifiRemember") }
    }
    @Published var wifiState: WiFiState = .idle
    /// Сеть, переданная (или передаваемая) на только что прошитое устройство.
    @Published private(set) var flashedWiFi: WiFiCredentials?
    @Published private(set) var flashedMAC: String?
    private var flashedConfig: String?
    private var wifiTask: Task<Void, Never>?

    init() {
        Folders.prepare()
        if !wifiSSID.isEmpty { wifiPassword = WiFiKeychain.password(for: wifiSSID) ?? "" }
        refreshImages()
        applySettings()
        refreshPorts()
        Task { [weak self] in
            let info = await UpdateChecker.check()
            self?.update = info
        }
    }

    func openHelp(_ topic: String? = nil) {
        helpTopicID = topic ?? step.helpTopic
        showHelp = true
    }

    /// Открывает готовый отчёт об ошибке на GitHub с журналом.
    func reportIssue() {
        guard let repo = AppInfo.repoURL else { return }
        var body = "**Model:** \(model.title)\n**Chip:** \(chipInfo?.name ?? "-")\n**Firmware:** \(firmware.title)\n"
        body += "**App:** \(AppInfo.version)\n**macOS:** \(ProcessInfo.processInfo.operatingSystemVersionString)\n\n"
        body += "**What happened:**\n\n\n**App log:**\n```\n" + log.suffix(40).joined(separator: "\n") + "\n```\n"
        if !deviceLog.isEmpty {
            body += "**Device log:**\n```\n" + deviceLog.suffix(40).joined(separator: "\n") + "\n```\n"
        }
        if body.count > 6000 { body = String(body.suffix(6000)) }
        var c = URLComponents(url: repo.appendingPathComponent("issues/new"), resolvingAgainstBaseURL: false)
        c?.queryItems = [URLQueryItem(name: "title", value: "[Bug] "), URLQueryItem(name: "body", value: body)]
        if let u = c?.url { NSWorkspace.shared.open(u) }
    }

    private func applySettings() {
        L10n.lang = language.resolved
        Mains.setting = mains
        UserDefaults.standard.set(language.rawValue, forKey: "language")
        UserDefaults.standard.set(mains.rawValue, forKey: "mains")
    }

    // MARK: - Навигация

    func canGo(to s: Step) -> Bool {
        switch s {
        case .model, .firmware, .wiring: return !busy
        case .test, .flash: return connected && !busy
        case .done: return flashedKind != nil && !busy
        }
    }

    func next() {
        if let n = Step(rawValue: step.rawValue + 1), canGo(to: n) { step = n }
    }

    func back() {
        if let p = Step(rawValue: step.rawValue - 1), !busy { step = p }
    }

    var nextEnabled: Bool {
        guard let n = Step(rawValue: step.rawValue + 1) else { return false }
        if step == .flash { return false }
        return canGo(to: n)
    }

    // MARK: - Порт

    func refreshPorts() {
        ports = SerialPort.available()
        if selectedPort == nil || !ports.contains(selectedPort!) {
            selectedPort = ports.first(where: SerialPort.isLikelyUSB) ?? ports.first
        }
    }

    private func appendLog(_ s: String) {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        log.append("[\(f.string(from: Date()))] \(s)")
        if log.count > 500 { log.removeFirst(log.count - 500) }
    }

    private func onSerial<T>(_ work: @escaping @Sendable (ESPLoader) throws -> T) async throws -> T {
        guard let loader else { throw ESPError.notConnected }
        return try await withCheckedThrowingContinuation { cont in
            serialQueue.async {
                do { cont.resume(returning: try work(loader)) } catch { cont.resume(throwing: error) }
            }
        }
    }

    private func progressHandler() -> (Double) -> Void {
        var last = -1.0
        return { [weak self] p in
            guard p - last >= 0.005 || p >= 1 else { return }
            last = p
            Task { @MainActor [weak self] in self?.progress = p }
        }
    }

    // MARK: - Подключение

    func connect() {
        guard let path = selectedPort else { errorText = tr("Выберите порт адаптера."); return }
        stopMonitor()
        disconnect()
        errorText = nil
        busy = true
        status = tr("Подключаюсь к %@…", "\(path)")
        appendLog(tr("Открываю %@", "\(path)"))
        let port = SerialPort(path: path)
        let l = ESPLoader(port: port)
        l.log = { [weak self] s in Task { @MainActor [weak self] in self?.appendLog(s) } }
        loader = l
        let wantFast = fastMode
        let flashSize = model.flashSize
        let currentModel = model
        Task {
            defer { busy = false; status = "" }
            do {
                let result: (ChipInfo, Bool) = try await onSerial { l in
                    try port.open()
                    try l.connect()
                    _ = try l.detectChip()
                    let info = try l.readChipInfo()
                    var stub = false
                    do { try l.loadStub(); stub = true } catch { l.log?(tr("Стаб не запустился, работаю через ROM (медленнее, без бэкапа)")) }
                    if stub && wantFast {
                        do { try l.changeBaud(460_800) } catch { l.log?(tr("Быстрый режим не включился: %@", "\(error.localizedDescription)")) ; throw error }
                    }
                    let size = currentModel.chip == nil ? currentModel.backupSize(for: info.chip) : flashSize
                    try l.prepareFlash(size: size)
                    return (info, stub)
                }
                chipInfo = result.0
                stubOK = result.1
                if !stubOK { makeBackup = false }
                appendLog(tr("Чип: %@, MAC %@", "\(result.0.name)", "\(result.0.mac)"))
                if let expected = model.chip, expected != result.0.chip {
                    appendLog(tr("Внимание: для %@ ожидался %@", "\(model.title)", "\(expected.title)"))
                }
            } catch {
                errorText = error.localizedDescription
                appendLog(tr("Ошибка: %@", "\(error.localizedDescription)"))
                disconnect()
            }
        }
    }

    func disconnect() {
        stopButtonWatch()
        if let l = loader {
            serialQueue.async { l.close() }
        }
        loader = nil
        chipInfo = nil
        stubOK = false
    }

    // MARK: - Тест платы (ESP8266)

    var canTestGPIO: Bool { chipInfo?.chip == .esp8266 }

    func startButtonWatch() {
        guard canTestGPIO, let pin = model.buttonGPIO ?? (model.chip == nil ? 0 : nil) else { return }
        stopButtonWatch()
        watchTask = Task { [weak self] in
            if let self { try? await self.onSerial { try $0.gpioMakeInput(pin) } }
            while !Task.isCancelled {
                guard let self else { return }
                if !self.busy, let v = try? await self.onSerial({ try $0.gpioInputs() }) {
                    self.buttonPressed = (v & (UInt32(1) << UInt32(pin))) == 0
                }
                try? await Task.sleep(nanoseconds: 150_000_000)
            }
        }
    }

    func stopButtonWatch() {
        watchTask?.cancel()
        watchTask = nil
        buttonPressed = nil
    }

    func blinkLED() {
        guard canTestGPIO, let pin = model.ledGPIO else { return }
        runGPIO(tr("Мигаю светодиодом")) { l in
            try l.gpioMakeOutput(pin)
            for _ in 0..<4 {
                try l.gpioSet(pin, high: false); usleep(300_000)
                try l.gpioSet(pin, high: true); usleep(300_000)
            }
        }
    }

    func clickRelay() {
        guard canTestGPIO, let pin = model.relayGPIO else { return }
        runGPIO(tr("Включаю и выключаю реле")) { l in
            try l.gpioMakeOutput(pin)
            for _ in 0..<2 {
                try l.gpioSet(pin, high: true); usleep(700_000)
                try l.gpioSet(pin, high: false); usleep(700_000)
            }
        }
    }

    private func runGPIO(_ title: String, _ work: @escaping @Sendable (ESPLoader) throws -> Void) {
        busy = true
        appendLog(title)
        Task {
            defer { busy = false }
            do { try await onSerial(work) } catch { errorText = error.localizedDescription }
        }
    }

    // MARK: - Wi-Fi

    /// Для HAA нужна готовая конфигурация модели (её отправляем вместе с Wi-Fi); для Tasmota — всегда.
    var wifiAvailable: Bool {
        switch firmware {
        case .tasmota: return true
        case .haa: return model.haaConfig != nil
        case .image: return false
        }
    }

    var wifiWillBeUsed: Bool { wifiSetupEnabled && wifiAvailable }

    var wifiProblem: String? {
        guard wifiWillBeUsed else { return nil }
        return WiFiCheck.problem(ssid: wifiSSID, password: wifiPassword)
    }

    var haaAPName: String { HAAWiFiSetup.apName(mac: flashedMAC ?? chipInfo?.mac ?? "00:00:00:00:00:00") }

    private func rememberWiFi() {
        UserDefaults.standard.set(wifiSSID, forKey: "wifiSSID")
        if wifiRemember { WiFiKeychain.save(wifiPassword, for: wifiSSID) } else { WiFiKeychain.delete(ssid: wifiSSID) }
    }

    /// HAA: Sonoff уже в розетке. Mac подключается к его сети и отправляет Wi-Fi и конфигурацию.
    func sendHAAWiFi() {
        guard let creds = flashedWiFi else { return }
        let ap = haaAPName
        let cfg = flashedConfig
        wifiTask?.cancel()
        if !monitorActive { startMonitor() }
        wifiState = .working(tr("Ищу сеть %@…", ap))
        appendLog(tr("Передача настроек Wi-Fi через %@", ap))
        wifiTask = Task { [weak self] in
            do {
                try await HAAWiFiSetup.run(apName: ap, credentials: creds, config: cfg) { s in
                    Task { @MainActor [weak self] in
                        guard let self, case .working = self.wifiState else { return }
                        self.wifiState = .working(s)
                        self.appendLog(s)
                    }
                }
                guard let self else { return }
                self.wifiState = .done(tr("Настройки переданы. Sonoff подключится к «%@» и за 2–5 минут сам докачает HAA. Потом добавьте его в «Дом» по QR-коду ниже.", creds.ssid))
                self.appendLog(tr("Настройки Wi-Fi переданы"))
            } catch is CancellationError {
                self?.wifiState = .idle
            } catch {
                self?.wifiState = .failed(error.localizedDescription)
                self?.appendLog(tr("Ошибка: %@", error.localizedDescription))
            }
        }
    }

    func cancelWiFi() {
        wifiTask?.cancel()
        wifiTask = nil
        wifiState = .idle
    }

    func flashAnother() {
        cancelWiFi()
        stopMonitor()
        disconnect()
        flashedKind = nil
        flashedWiFi = nil
        flashedMAC = nil
        status = ""
        step = .wiring
    }

    // MARK: - Прошивка

    func startFlash() {
        guard let info = chipInfo else { return }
        stopButtonWatch()
        errorText = nil
        verifyResult = nil
        busy = true
        let kind = firmware
        let currentModel = model
        let creds: WiFiCredentials? = wifiWillBeUsed ? WiFiCredentials(ssid: wifiSSID, password: wifiPassword) : nil
        if creds != nil { rememberWiFi() }
        cancelWiFi()
        Task {
            defer { busy = false; progress = nil }
            do {
                var image: [UInt8]
                if kind == .image {
                    guard let url = selectedImage, let d = try? Data(contentsOf: url), d.count >= 4096 else {
                        throw FirmwareError.download(tr("файл образа не найден"))
                    }
                    image = [UInt8](d)
                    appendLog(tr("Образ: %@", url.lastPathComponent))
                } else {
                    status = tr("Скачиваю %@…", "\(kind.title)")
                    progress = nil
                    image = try await FirmwareStore.fetch(kind, chip: info.chip) { [weak self] s in
                        Task { @MainActor [weak self] in self?.appendLog(s) }
                    }
                }

                if makeBackup && stubOK {
                    status = tr("Сохраняю оригинальную прошивку…")
                    progress = 0
                    let size = currentModel.backupSize(for: info.chip)
                    let handler = progressHandler()
                    let data = try await onSerial { l in try l.readFlash(offset: 0, length: size, progress: handler) }
                    let url = try BackupStore.save(data, model: currentModel, mac: info.mac)
                    backupURL = url
                    appendLog(tr("Бэкап сохранён: %@", "\(url.path)"))
                }

                if info.chip == .esp8266 && kind != .image {
                    FirmwareStore.patchESP8266Header(&image, flashSize: currentModel.backupSize(for: .esp8266))
                }
                try await write(image, erase: true)
                flashedWiFi = creds
                flashedMAC = info.mac
                flashedConfig = currentModel.haaConfig
                if kind == .tasmota, let creds {
                    let msg = tr("Передаю настройки Wi-Fi в Tasmota…")
                    status = msg
                    wifiState = .working(msg)
                    do {
                        let outcome = try await onSerial { l in
                            try TasmotaSerialSetup.configure(port: l.port, credentials: creds) { s in l.log?(s) }
                        }
                        switch outcome {
                        case .connected(let ip):
                            wifiState = .done(tr("Tasmota подключилась к «%@». Адрес: http://%@", creds.ssid, ip))
                        case .saved:
                            wifiState = .done(tr("Настройки Wi-Fi сохранены в Tasmota. После включения в розетку Sonoff подключится к «%@»; его адрес можно найти в роутере.", creds.ssid))
                        }
                    } catch {
                        wifiState = .failed(error.localizedDescription)
                        appendLog(tr("Ошибка: %@", error.localizedDescription))
                    }
                    status = tr("Готово")
                }
                flashedKind = kind
                step = .done
                startMonitor()
            } catch {
                errorText = error.localizedDescription
                appendLog(tr("Ошибка: %@", "\(error.localizedDescription)"))
                status = ""
            }
        }
    }

    /// Читает всю память платы в файл (без записи). Нужно, чтобы снять образ уже настроенного устройства.
    func dumpFlash() {
        guard let info = chipInfo, stubOK else { errorText = ESPError.needsStub.localizedDescription; return }
        stopButtonWatch()
        errorText = nil
        busy = true
        let currentModel = model
        Task {
            defer { busy = false; progress = nil }
            do {
                status = tr("Читаю память платы…")
                progress = 0
                let size = currentModel.backupSize(for: info.chip)
                let handler = progressHandler()
                let data = try await onSerial { l in try l.readFlash(offset: 0, length: size, progress: handler) }
                let raw = try BackupStore.save(data, model: currentModel, mac: info.mac)
                appendLog(tr("Бэкап сохранён: %@", raw.path))
                let keep = imageKeepsSettings
                let clean = ImageStore.sanitize(data, keepSettings: keep)
                appendLog(tr("Удалено данных HomeKit: %@ сект.", "\(clean.removed)"))
                let url = try ImageStore.save(clean.image, model: currentModel, withSettings: keep)
                appendLog(tr("Образ сохранён: %@", url.path))
                refreshImages()
                selectedImage = url
                status = tr("Образ сохранён: %@", url.lastPathComponent)
            } catch {
                errorText = error.localizedDescription
                status = ""
            }
        }
    }

    func restoreBackup() {
        guard chipInfo != nil else { return }
        let panel = NSOpenPanel()
        panel.title = tr("Выберите файл для записи")
        panel.allowsOtherFileTypes = true
        panel.directoryURL = Folders.images
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let data = try? Data(contentsOf: url), data.count >= 4096 else {
            errorText = tr("Файл не читается или слишком маленький.")
            return
        }
        stopButtonWatch()
        errorText = nil
        busy = true
        Task {
            defer { busy = false; progress = nil }
            do {
                appendLog(tr("Записываю %@", "\(url.lastPathComponent)"))
                try await write([UInt8](data), erase: false)
                flashedKind = nil
                status = tr("Файл записан. Отключите провода и включите Sonoff в розетку.")
            } catch {
                errorText = error.localizedDescription
                status = ""
            }
        }
    }

    private func write(_ image: [UInt8], erase: Bool) async throws {
        if erase && stubOK {
            status = tr("Стираю память…")
            progress = nil
            try await onSerial { try $0.eraseFlash() }
        }
        status = tr("Записываю прошивку…")
        progress = 0
        let handler = progressHandler()
        try await onSerial { l in try l.writeFlash(image, at: 0, progress: handler) }
        status = tr("Проверяю записанное…")
        progress = nil
        let ok = try await onSerial { l in try l.verify(image, at: 0) }
        verifyResult = ok
        if ok == false { throw ESPError.md5Mismatch }
        appendLog(ok == true ? tr("Проверка пройдена") : tr("Запись завершена (проверка недоступна)"))
        // Перезапуск по RTS (сработает, если линия сброса подключена). ESP8266 запоминает
        // режим загрузки с момента включения питания, поэтому программно запустить прошивку
        // на адаптере из 4 проводов нельзя: нужно переподключить питание (см. bootloaderStuck).
        try? await onSerial { l in l.hardReset() }
        status = tr("Готово")
    }

    // MARK: - Журнал устройства

    func startMonitor() {
        guard let path = selectedPort else { errorText = tr("Выберите порт адаптера."); return }
        disconnect()
        stopMonitor()
        deviceLog = []
        partialLine = ""
        let mon = SerialMonitor(path: path)
        mon.onText = { [weak self] s in Task { @MainActor [weak self] in self?.appendDeviceText(s) } }
        mon.onStatus = { [weak self] c in Task { @MainActor [weak self] in self?.monitorPortConnected = c } }
        monitor = mon
        monitorActive = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { mon.start() }
    }

    /// Плата всё ещё в режиме прошивки: ROM пишет «boot mode:(1,…)» — нужно переподключить питание.
    var bootloaderStuck: Bool {
        guard let last = deviceLog.last(where: { $0.contains("boot mode:(") }) else { return false }
        return last.contains("boot mode:(1,")
    }

    func stopMonitor() {
        monitor?.stop()
        monitor = nil
        monitorActive = false
        monitorPortConnected = false
    }

    private func appendDeviceText(_ s: String) {
        partialLine += s.replacingOccurrences(of: "\r", with: "")
        var lines = partialLine.components(separatedBy: "\n")
        partialLine = lines.removeLast()
        deviceLog.append(contentsOf: lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
        if deviceLog.count > 2000 { deviceLog.removeFirst(deviceLog.count - 2000) }
    }

    // MARK: - Образы

    func refreshImages() {
        imageFiles = ImageStore.list()
        if let sel = selectedImage, imageFiles.contains(sel) { return }
        let id = model.id.lowercased()
        selectedImage = imageFiles.first { $0.lastPathComponent.lowercased().contains(id) } ?? imageFiles.first
    }

    func revealImages() {
        NSWorkspace.shared.open(Folders.images)
    }

    // MARK: - Разное

    func copyToClipboard(_ s: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(s, forType: .string)
    }

    func revealBackup() {
        if let url = backupURL { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    }
}
