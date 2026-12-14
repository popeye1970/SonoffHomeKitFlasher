import Foundation
import CryptoKit

enum ESPError: LocalizedError {
    case timeout(String)
    case noSync
    case failed(String, UInt8, UInt8)
    case unsupportedChip(UInt32)
    case stubFailed
    case badResponse(String)
    case md5Mismatch
    case notConnected
    case needsStub

    var errorDescription: String? {
        switch self {
        case .timeout(let what):
            return tr("Нет ответа от чипа (%@).", "\(what)")
        case .noSync:
            return tr("Не удалось связаться с загрузчиком. Проверьте, что TX и RX соединены крест-накрест, адаптер на 3.3 В, и плата в режиме прошивки: отключите USB, зажмите кнопку, подключите USB, через 2–3 секунды отпустите.")
        case .failed(let op, let status, let err):
            return tr("Чип вернул ошибку на команде %@ (статус %@, код 0x%@).", "\(op)", "\(status)", "\(String(err, radix: 16))")
        case .unsupportedChip(let magic):
            return tr("Неизвестный чип (код 0x%@). Поддерживаются ESP8266/ESP8285, ESP32 и ESP32-C3.", "\(String(magic, radix: 16))")
        case .stubFailed:
            return tr("Не удалось запустить вспомогательный загрузчик.")
        case .badResponse(let op):
            return tr("Некорректный ответ чипа на команду %@.", "\(op)")
        case .md5Mismatch:
            return tr("Контрольная сумма не совпала: данные записались или прочитались с ошибкой. Попробуйте ещё раз с выключенным быстрым режимом.")
        case .notConnected:
            return tr("Нет подключения к плате.")
        case .needsStub:
            return tr("Эта операция требует вспомогательного загрузчика, а он не запустился.")
        }
    }
}

struct ChipInfo {
    let chip: ChipType
    let isESP8285: Bool
    let mac: String

    var name: String {
        if chip == .esp8266 { return isESP8285 ? "ESP8285" : "ESP8266" }
        return chip.title
    }
}

/// Реализация последовательного протокола загрузчика ESP (то же, что делает esptool).
final class ESPLoader {
    let port: SerialPort
    private(set) var chip: ChipType?
    private(set) var isStub = false
    private(set) var baud = 115200
    var log: ((String) -> Void)?

    private var rx: [UInt8] = []
    private var frame: [UInt8] = []
    private var inFrame = false
    private var escaping = false

    private enum Op {
        static let flashBegin: UInt8 = 0x02
        static let flashData: UInt8 = 0x03
        static let flashEnd: UInt8 = 0x04
        static let runUserCode: UInt8 = 0xD3
        static let memBegin: UInt8 = 0x05
        static let memEnd: UInt8 = 0x06
        static let memData: UInt8 = 0x07
        static let sync: UInt8 = 0x08
        static let writeReg: UInt8 = 0x09
        static let readReg: UInt8 = 0x0A
        static let spiSetParams: UInt8 = 0x0B
        static let spiAttach: UInt8 = 0x0D
        static let changeBaud: UInt8 = 0x0F
        static let flashMD5: UInt8 = 0x13
        static let securityInfo: UInt8 = 0x14
        static let eraseFlash: UInt8 = 0xD0
        static let readFlash: UInt8 = 0xD2
    }

    init(port: SerialPort) { self.port = port }

    private func opName(_ op: UInt8) -> String { "0x" + String(format: "%02X", op) }

    // MARK: - SLIP

    private func resetRx() {
        rx.removeAll()
        frame.removeAll()
        inFrame = false
        escaping = false
    }

    private func writeSlip(_ data: [UInt8]) throws {
        var out: [UInt8] = [0xC0]
        out.reserveCapacity(data.count + 16)
        for b in data {
            switch b {
            case 0xC0: out += [0xDB, 0xDC]
            case 0xDB: out += [0xDB, 0xDD]
            default: out.append(b)
            }
        }
        out.append(0xC0)
        try port.write(out)
    }

    private func extractFrame() -> [UInt8]? {
        var i = 0
        var result: [UInt8]?
        while i < rx.count {
            let b = rx[i]
            i += 1
            if !inFrame {
                if b == 0xC0 { inFrame = true; frame.removeAll() }
                continue
            }
            if escaping {
                escaping = false
                if b == 0xDC { frame.append(0xC0) } else if b == 0xDD { frame.append(0xDB) } else { frame.append(b) }
                continue
            }
            if b == 0xDB { escaping = true; continue }
            if b == 0xC0 {
                if frame.isEmpty { continue } // два разделителя подряд
                inFrame = false
                result = frame
                frame.removeAll()
                break
            }
            frame.append(b)
        }
        if i > 0 { rx.removeFirst(i) }
        return result
    }

    private func readPacket(timeout: TimeInterval) throws -> [UInt8] {
        let deadline = Date().addingTimeInterval(timeout)
        while true {
            if let p = extractFrame() { return p }
            let remaining = deadline.timeIntervalSinceNow
            if remaining <= 0 { throw ESPError.timeout(tr("ожидание данных")) }
            let bytes = try port.read(timeout: min(remaining, 0.1))
            rx.append(contentsOf: bytes)
        }
    }

    // MARK: - Команды

    private func sendCommand(_ op: UInt8, _ data: [UInt8], checksum: UInt32) throws {
        var pkt: [UInt8] = [0x00, op]
        pkt += le16(UInt16(data.count))
        pkt += le32(checksum)
        pkt += data
        try writeSlip(pkt)
    }

    @discardableResult
    private func command(_ op: UInt8, _ data: [UInt8] = [], checksum: UInt32 = 0,
                         timeout: TimeInterval = 3) throws -> (value: UInt32, body: [UInt8]) {
        try sendCommand(op, data, checksum: checksum)
        let deadline = Date().addingTimeInterval(timeout)
        while true {
            let remaining = deadline.timeIntervalSinceNow
            if remaining <= 0 { throw ESPError.timeout(opName(op)) }
            let r: [UInt8]
            do { r = try readPacket(timeout: remaining) } catch ESPError.timeout { throw ESPError.timeout(opName(op)) }
            guard r.count >= 8, r[0] == 0x01, r[1] == op else { continue }
            return (readLE32(r, 4), Array(r[8...]))
        }
    }

    /// Команда с проверкой байта статуса в конце ответа.
    @discardableResult
    private func check(_ op: UInt8, _ data: [UInt8] = [], checksum: UInt32 = 0,
                       timeout: TimeInterval = 3) throws -> (value: UInt32, body: [UInt8]) {
        let r = try command(op, data, checksum: checksum, timeout: timeout)
        let sl: Int
        if isStub {
            sl = 2
        } else if let chip {
            sl = (chip == .esp8266) ? 2 : 4
        } else {
            sl = min(r.body.count, 4)
        }
        guard sl >= 2, r.body.count >= sl else { throw ESPError.badResponse(opName(op)) }
        let status = r.body[r.body.count - sl]
        let err = r.body[r.body.count - sl + 1]
        if status != 0 { throw ESPError.failed(opName(op), status, err) }
        return (r.value, Array(r.body[0..<(r.body.count - sl)]))
    }

    // MARK: - Подключение

    private func sync() throws {
        let data: [UInt8] = [0x07, 0x07, 0x12, 0x20] + [UInt8](repeating: 0x55, count: 32)
        try command(Op.sync, data, timeout: 0.3)
        // ROM отвечает на SYNC несколько раз: вычитываем лишнее
        for _ in 0..<7 { _ = try? readPacket(timeout: 0.05) }
    }

    /// Автосброс через DTR/RTS (сработает, если эти линии подключены; иначе ничего не делает).
    private func classicReset() {
        port.setDTR(false)
        port.setRTS(true)
        usleep(100_000)
        port.setDTR(true)
        port.setRTS(false)
        usleep(50_000)
        port.setDTR(false)
    }

    func connect() throws {
        for attempt in 0..<6 {
            if attempt % 2 == 1 { classicReset() }
            usleep(50_000)
            port.flushInput()
            resetRx()
            for _ in 0..<4 {
                do {
                    try sync()
                    log?(tr("Связь с загрузчиком установлена"))
                    return
                } catch {
                    if case SerialError.closed = error { throw error }
                }
            }
        }
        throw ESPError.noSync
    }

    func readReg(_ addr: UInt32) throws -> UInt32 {
        try check(Op.readReg, le32(addr)).value
    }

    func writeReg(_ addr: UInt32, _ value: UInt32) throws {
        try check(Op.writeReg, le32(addr) + le32(value) + le32(0xFFFF_FFFF) + le32(0))
    }

    func detectChip() throws -> ChipType {
        // Новые чипы (C3 и т.п.) сообщают ID через GET_SECURITY_INFO
        if let r = try? check(Op.securityInfo, timeout: 0.6), r.body.count >= 16 {
            let chipID = readLE32(r.body, 12)
            if chipID == 5 { chip = .esp32c3; return .esp32c3 }
        }
        let magic = try readReg(0x4000_1000)
        let detected: ChipType
        switch magic {
        case 0xFFF0_C101: detected = .esp8266
        case 0x00F0_1D83: detected = .esp32
        case 0x6921_506F, 0x1B31_506F, 0x4881_606F, 0x4361_606F: detected = .esp32c3
        default: throw ESPError.unsupportedChip(magic)
        }
        chip = detected
        return detected
    }

    func readChipInfo() throws -> ChipInfo {
        let c = try chip ?? detectChip()
        var mac: [UInt8] = []
        var is8285 = false
        switch c {
        case .esp8266:
            let e0 = try readReg(0x3FF0_0050)
            let e1 = try readReg(0x3FF0_0054)
            let e2 = try readReg(0x3FF0_0058)
            let e3 = try readReg(0x3FF0_005C)
            is8285 = (e0 & (1 << 4)) != 0 || (e2 & (1 << 16)) != 0
            let oui: [UInt8]
            if e3 != 0 {
                oui = [UInt8((e3 >> 16) & 0xFF), UInt8((e3 >> 8) & 0xFF), UInt8(e3 & 0xFF)]
            } else if ((e1 >> 16) & 0xFF) == 1 {
                oui = [0xAC, 0xD0, 0x74]
            } else {
                oui = [0x18, 0xFE, 0x34]
            }
            mac = oui + [UInt8((e1 >> 8) & 0xFF), UInt8(e1 & 0xFF), UInt8((e0 >> 24) & 0xFF)]
        case .esp32:
            let w1 = try readReg(0x3FF5_A004)
            let w2 = try readReg(0x3FF5_A008)
            mac = [UInt8((w2 >> 8) & 0xFF), UInt8(w2 & 0xFF)] + le32(w1).reversed()
        case .esp32c3:
            let m0 = try readReg(0x6000_8844)
            let m1 = try readReg(0x6000_8848)
            mac = [UInt8((m1 >> 8) & 0xFF), UInt8(m1 & 0xFF)] + le32(m0).reversed()
        }
        let macString = mac.map { String(format: "%02X", $0) }.joined(separator: ":")
        return ChipInfo(chip: c, isESP8285: is8285, mac: macString)
    }

    // MARK: - Стаб

    func loadStub() throws {
        guard let chip, let stub = Stubs.image(for: chip) else { throw ESPError.stubFailed }
        let block = 0x1800
        let segments: [([UInt8], UInt32)] = [(stub.text, stub.textStart), (stub.data, stub.dataStart)]
        for (seg, addr) in segments where !seg.isEmpty {
            let blocks = (seg.count + block - 1) / block
            try check(Op.memBegin, le32(UInt32(seg.count)) + le32(UInt32(blocks)) + le32(UInt32(block)) + le32(addr))
            for seq in 0..<blocks {
                let start = seq * block
                let chunk = Array(seg[start..<min(start + block, seg.count)])
                try check(Op.memData, le32(UInt32(chunk.count)) + le32(UInt32(seq)) + le32(0) + le32(0) + chunk,
                          checksum: espChecksum(chunk))
            }
        }
        // MEM_END: ROM может не ответить, ждём приветствие стаба "OHAI"
        try sendCommand(Op.memEnd, le32(0) + le32(stub.entry), checksum: 0)
        let deadline = Date().addingTimeInterval(3)
        while deadline.timeIntervalSinceNow > 0 {
            guard let p = try? readPacket(timeout: deadline.timeIntervalSinceNow) else { break }
            if p == [0x4F, 0x48, 0x41, 0x49] {
                isStub = true
                log?(tr("Вспомогательный загрузчик запущен"))
                return
            }
        }
        throw ESPError.stubFailed
    }

    func changeBaud(_ newBaud: Int) throws {
        try check(Op.changeBaud, le32(UInt32(newBaud)) + le32(isStub ? UInt32(baud) : 0))
        usleep(50_000)
        try port.setBaud(newBaud)
        usleep(50_000)
        port.flushInput()
        resetRx()
        baud = newBaud
        _ = try readReg(0x4000_1000) // проверка связи на новой скорости
        log?(tr("Скорость порта: %@", "\(newBaud)"))
    }

    // MARK: - Флеш

    func prepareFlash(size: Int) throws {
        if chip != .esp8266 {
            var arg = le32(0)
            if !isStub { arg += [0, 0, 0, 0] }
            try check(Op.spiAttach, arg)
        }
        try check(Op.spiSetParams, le32(0) + le32(UInt32(size)) + le32(0x10000) + le32(0x1000) + le32(0x100) + le32(0xFFFF))
    }

    func eraseFlash() throws {
        guard isStub else { throw ESPError.needsStub }
        log?(tr("Стираю всю память…"))
        try check(Op.eraseFlash, timeout: 180)
    }

    private func rom8266EraseSize(offset: Int, size: Int) -> UInt32 {
        let sectorsPerBlock = 16
        let sectorSize = 0x1000
        let numSectors = (size + sectorSize - 1) / sectorSize
        let startSector = offset / sectorSize
        var headSectors = sectorsPerBlock - (startSector % sectorsPerBlock)
        if numSectors < headSectors { headSectors = numSectors }
        if numSectors < 2 * headSectors {
            return UInt32((numSectors + 1) / 2 * sectorSize)
        }
        return UInt32((numSectors - headSectors) * sectorSize)
    }

    func writeFlash(_ image: [UInt8], at offset: UInt32, progress: (Double) -> Void) throws {
        let blockSize = isStub ? 0x4000 : 0x400
        let blocks = (image.count + blockSize - 1) / blockSize
        let eraseSize: UInt32
        if !isStub && chip == .esp8266 {
            eraseSize = rom8266EraseSize(offset: Int(offset), size: image.count)
        } else {
            eraseSize = UInt32(image.count)
        }
        var params = le32(eraseSize) + le32(UInt32(blocks)) + le32(UInt32(blockSize)) + le32(offset)
        if !isStub && chip == .esp32c3 { params += le32(0) }
        let eraseTimeout = max(10, 40 * Double(image.count) / 1_000_000 + 10)
        log?(tr("Запись %@ КБ по адресу 0x%@", "\(image.count / 1024)", "\(String(offset, radix: 16))"))
        try check(Op.flashBegin, params, timeout: eraseTimeout)
        for seq in 0..<blocks {
            let start = seq * blockSize
            var chunk = Array(image[start..<min(start + blockSize, image.count)])
            if chunk.count < blockSize {
                chunk += [UInt8](repeating: 0xFF, count: blockSize - chunk.count)
            }
            try check(Op.flashData, le32(UInt32(chunk.count)) + le32(UInt32(seq)) + le32(0) + le32(0) + chunk,
                      checksum: espChecksum(chunk), timeout: 15)
            progress(Double(seq + 1) / Double(blocks))
        }
    }

    func flashMD5(offset: UInt32, size: Int) throws -> String {
        let t = 10.0 + Double(size) / 1_000_000 * 10
        let r = try check(Op.flashMD5, le32(offset) + le32(UInt32(size)) + le32(0) + le32(0), timeout: t)
        if r.body.count >= 32 {
            return (String(bytes: r.body.prefix(32), encoding: .ascii) ?? "").lowercased()
        }
        return Array(r.body.prefix(16)).hex
    }

    /// Сверяет MD5 записанного с образом. nil — проверка недоступна (без стаба на ESP8266).
    func verify(_ image: [UInt8], at offset: UInt32) throws -> Bool? {
        if !isStub && chip == .esp8266 { return nil }
        let expected = Insecure.MD5.hash(data: Data(image)).map { String(format: "%02x", $0) }.joined()
        let actual = try flashMD5(offset: offset, size: image.count)
        log?("MD5: \(actual)")
        return expected == actual
    }

    func readFlash(offset: UInt32, length: Int, progress: (Double) -> Void) throws -> [UInt8] {
        guard isStub else { throw ESPError.needsStub }
        try check(Op.readFlash, le32(offset) + le32(UInt32(length)) + le32(0x1000) + le32(64))
        var data: [UInt8] = []
        data.reserveCapacity(length)
        var lastReport = 0
        while data.count < length {
            let p = try readPacket(timeout: 10)
            data += p
            try writeSlip(le32(UInt32(data.count)))
            if data.count - lastReport >= 16 * 1024 || data.count >= length {
                lastReport = data.count
                progress(min(1, Double(data.count) / Double(length)))
            }
        }
        if data.count > length { data = Array(data[0..<length]) }
        let digest = try readPacket(timeout: 10)
        let actual = Insecure.MD5.hash(data: Data(data)).map { UInt8($0) }
        if digest.count == 16 && digest != actual { throw ESPError.md5Mismatch }
        return data
    }

    // MARK: - GPIO (только ESP8266) для теста платы

    private static let ioMux: [Int: (UInt32, UInt32)] = [
        0: (0x34, 0), 2: (0x38, 0), 4: (0x3C, 0), 5: (0x40, 0),
        12: (0x04, 3), 13: (0x08, 3), 14: (0x0C, 3), 15: (0x10, 3)
    ]

    func gpioMakeOutput(_ pin: Int) throws {
        guard chip == .esp8266, let m = ESPLoader.ioMux[pin] else { return }
        let addr = 0x6000_0800 + m.0
        let funcBits = ((m.1 & 4) << 6) | ((m.1 & 3) << 4)
        let cur = try readReg(addr)
        try writeReg(addr, (cur & ~UInt32(0x130)) | funcBits)
        try writeReg(0x6000_0310, UInt32(1) << UInt32(pin))
    }

    /// Вход с подтяжкой к питанию (для кнопки).
    func gpioMakeInput(_ pin: Int) throws {
        guard chip == .esp8266, let m = ESPLoader.ioMux[pin] else { return }
        let addr = 0x6000_0800 + m.0
        let funcBits = ((m.1 & 4) << 6) | ((m.1 & 3) << 4)
        let cur = try readReg(addr)
        try writeReg(addr, (cur & ~UInt32(0x130)) | funcBits | 0x80) // 0x80 — подтяжка вверх
        try writeReg(0x6000_0314, UInt32(1) << UInt32(pin))          // выключить выход
    }

    func gpioSet(_ pin: Int, high: Bool) throws {
        guard chip == .esp8266 else { return }
        try writeReg(high ? 0x6000_0304 : 0x6000_0308, UInt32(1) << UInt32(pin))
    }

    func gpioInputs() throws -> UInt32 {
        try readReg(0x6000_0318)
    }

    // MARK: - Сброс

    func hardReset() {
        port.setRTS(true)
        usleep(100_000)
        port.setRTS(false)
    }

    /// Запускает записанную прошивку без линий DTR/RTS — для адаптеров, подключённых
    /// только 4 проводами (как esptool --after soft_reset). Работает на ESP8266/ESP8285;
    /// на ESP32 нужен сброс по питанию или RTS.
    func runUserCode() {
        guard chip == .esp8266 else { return }
        if isStub {
            // стаб сразу прыгает в прошивку и ничего не отвечает
            try? sendCommand(Op.runUserCode, [], checksum: 0)
        } else {
            // ROM: FLASH_BEGIN(0) + FLASH_END(«не оставаться в загрузчике»)
            _ = try? check(Op.flashBegin, le32(0) + le32(0) + le32(0x400) + le32(0))
            try? sendCommand(Op.flashEnd, le32(1), checksum: 0)
        }
        usleep(100_000)
    }

    func close() {
        port.close()
    }
}
