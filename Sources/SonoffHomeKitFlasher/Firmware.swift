import Foundation

enum FirmwareKind: String, CaseIterable, Identifiable {
    case haa, tasmota, image

    var id: String { rawValue }

    var title: String {
        switch self {
        case .haa: return "HAA — HomeKit"
        case .tasmota: return "Tasmota"
        case .image: return tr("Готовый образ")
        }
    }

    var summary: String {
        switch self {
        case .haa:
            return tr("Добавляется прямо в приложение «Дом» на iPhone и Mac, без серверов и облака. Подходит, если пользуетесь только Apple Home.")
        case .tasmota:
            return tr("Веб-интерфейс в браузере, MQTT, Home Assistant, правила и таймеры. В «Дом» напрямую не добавляется — нужен Homebridge или Home Assistant.")
        case .image:
            return tr("Образ, снятый с уже настроенного Sonoff. Записывается за полминуты и ничего не скачивает. Если в нём ваш Wi-Fi, Sonoff сразу появится в «Доме».")
        }
    }

    /// Ссылки на последнюю версию. Несколько — на случай смены имени файла.
    func urls(for chip: ChipType) -> [URL] {
        let list: [String]
        switch (self, chip) {
        case (.haa, .esp8266):
            list = ["https://github.com/RavenSystem/haa/releases/latest/download/fullhaaboot.bin"]
        case (.haa, .esp32):
            list = ["https://github.com/RavenSystem/haa/releases/latest/download/fullhaaboot_esp32.bin"]
        case (.haa, .esp32c3):
            list = ["https://github.com/RavenSystem/haa/releases/latest/download/fullhaaboot_esp32c3.bin",
                    "https://github.com/RavenSystem/haa/releases/latest/download/fullhaaboot_ep32c3.bin"]
        case (.tasmota, .esp8266):
            list = ["https://ota.tasmota.com/tasmota/release/tasmota.bin"]
        case (.tasmota, .esp32):
            list = ["https://ota.tasmota.com/tasmota32/release/tasmota32.factory.bin"]
        case (.tasmota, .esp32c3):
            list = ["https://ota.tasmota.com/tasmota32/release/tasmota32c3.factory.bin"]
        case (.image, _):
            list = []
        }
        return list.compactMap { URL(string: $0) }
    }
}

enum FirmwareError: LocalizedError {
    case download(String)
    var errorDescription: String? {
        switch self {
        case .download(let s): return tr("Не удалось скачать прошивку: %@", "\(s)")
        }
    }
}

enum FirmwareStore {
    static var cacheDir: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("SonoffHomeKitFlasher", isDirectory: true)
    }

    /// Скачивает последнюю версию; если сети нет — берёт последнюю скачанную копию.
    static func fetch(_ kind: FirmwareKind, chip: ChipType, log: @escaping (String) -> Void) async throws -> [UInt8] {
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        var lastError = tr("нет ссылок")
        for url in kind.urls(for: chip) {
            let cached = cacheDir.appendingPathComponent("\(kind.rawValue)-\(chip.rawValue)-\(url.lastPathComponent)")
            do {
                log(tr("Скачиваю %@", "\(url.absoluteString)"))
                var request = URLRequest(url: url)
                request.cachePolicy = .reloadIgnoringLocalCacheData
                request.timeoutInterval = 60
                let (data, response) = try await URLSession.shared.data(for: request)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                guard code == 200 else { lastError = "HTTP \(code)"; continue }
                let bytes = [UInt8](data)
                try validate(bytes, chip: chip)
                try? data.write(to: cached, options: .atomic)
                log(tr("Скачано %@ КБ", "\(bytes.count / 1024)"))
                return bytes
            } catch {
                lastError = error.localizedDescription
                if let data = try? Data(contentsOf: cached), (try? validate([UInt8](data), chip: chip)) != nil {
                    log(tr("Сеть недоступна, использую ранее скачанный файл"))
                    return [UInt8](data)
                }
            }
        }
        throw FirmwareError.download(lastError)
    }

    static func validate(_ bytes: [UInt8], chip: ChipType) throws {
        guard bytes.count > 100_000 else { throw FirmwareError.download(tr("файл слишком маленький (%@ байт)", "\(bytes.count)")) }
        guard bytes[0] != 0x3C else { throw FirmwareError.download(tr("вместо прошивки пришла веб-страница")) }
        if chip == .esp8266 && bytes[0] != 0xE9 {
            throw FirmwareError.download(tr("это не образ ESP8266"))
        }
    }

    /// Для ESP8266/ESP8285: режим DOUT и размер флеша в заголовке образа (как esptool -fm dout -fs 1MB).
    static func patchESP8266Header(_ image: inout [UInt8], flashSize: Int) {
        guard image.count > 4, image[0] == 0xE9 else { return }
        let sizeCode: UInt8
        switch flashSize {
        case ..<(1 << 20): sizeCode = 0x00
        case 1 << 20: sizeCode = 0x20
        case 2 << 20: sizeCode = 0x30
        default: sizeCode = 0x40
        }
        image[2] = 0x03          // DOUT
        image[3] = sizeCode | 0x0 // 40 МГц
    }
}

/// Папки приложения: «Документы → Sonoff HomeKit Flasher → Images / Backups».
enum Folders {
    static var base: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("Sonoff HomeKit Flasher", isDirectory: true)
    }
    static var backups: URL { base.appendingPathComponent("Backups", isDirectory: true) }
    static var images: URL { base.appendingPathComponent("Images", isDirectory: true) }

    static func prepare() {
        let fm = FileManager.default
        for d in [backups, images] { try? fm.createDirectory(at: d, withIntermediateDirectories: true) }
        // старые бэкапы, которые лежали прямо в базовой папке
        if let items = try? fm.contentsOfDirectory(at: base, includingPropertiesForKeys: nil) {
            for u in items where u.pathExtension.lowercased() == "bin" {
                try? fm.moveItem(at: u, to: backups.appendingPathComponent(u.lastPathComponent))
            }
        }
    }

    static func binFiles(in dir: URL) -> [URL] {
        let fm = FileManager.default
        let items = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        func date(_ u: URL) -> Date {
            (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
        }
        return items.filter { $0.pathExtension.lowercased() == "bin" }.sorted { date($0) > date($1) }
    }
}

private func stamp() -> String {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd_HH-mm"
    return f.string(from: Date())
}

enum BackupStore {
    static var folder: URL { Folders.backups }

    static func save(_ data: [UInt8], model: SonoffModel, mac: String) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let safeMac = mac.replacingOccurrences(of: ":", with: "")
        let url = folder.appendingPathComponent("backup_\(model.id)_\(safeMac)_\(stamp()).bin")
        try Data(data).write(to: url, options: .atomic)
        return url
    }
}

enum ImageStore {
    static func list() -> [URL] { Folders.binFiles(in: Folders.images) }

    /// Убирает данные HomeKit (сектора, начинающиеся с метки «HAP»: ID, ключи и сопряжения),
    /// чтобы образ можно было записывать на другие устройства.
    static func sanitize(_ data: [UInt8], keepSettings: Bool = true) -> (image: [UInt8], removed: Int) {
        var out = data
        var removed = 0
        var s = 0
        func wipe(_ start: Int, _ count: Int) {
            let end = min(start + count * 4096, out.count)
            if start < end { for i in start..<end { out[i] = 0xFF } }
        }
        while s + 4096 <= out.count {
            if out[s] == 0x48 && out[s + 1] == 0x41 && out[s + 2] == 0x50 { // "HAP": ID и сопряжения HomeKit
                wipe(s, 1)
                removed += 1
            } else if !keepSettings && out[s] == 0x45 && out[s + 1] == 0x4F && out[s + 2] == 0x52 && out[s + 3] == 0x70 {
                // "EORp": настройки (sysparam) — Wi-Fi, пароль, конфигурация
                wipe(s, 4)
                removed += 4
            }
            s += 4096
        }
        return (out, removed)
    }

    static func save(_ data: [UInt8], model: SonoffModel, withSettings: Bool) throws -> URL {
        try FileManager.default.createDirectory(at: Folders.images, withIntermediateDirectories: true)
        let isHAA = Data(data).range(of: Data("Home Accessory Architect".utf8)) != nil
        let suffix = withSettings ? "wifi-PRIVATE" : "clean"
        let url = Folders.images.appendingPathComponent("\(isHAA ? "HAA" : "image")_\(model.id)_\(suffix)_\(stamp()).bin")
        try Data(data).write(to: url, options: .atomic)
        return url
    }
}
