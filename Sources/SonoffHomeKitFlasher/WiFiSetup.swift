import Foundation
import CoreWLAN
import Security
import Darwin

/// Домашний Wi-Fi, который передаётся на Sonoff сразу после прошивки.
struct WiFiCredentials: Sendable, Equatable {
    let ssid: String
    let password: String
}

enum WiFiSetupError: LocalizedError {
    case noWiFiAdapter
    case deviceNotFound(String)
    case semicolon
    case noAnswer
    case notAccepted(String)

    var errorDescription: String? {
        switch self {
        case .noWiFiAdapter:
            return tr("На этом Mac нет Wi-Fi, поэтому передать настройки не получится. Настройте вручную с iPhone — инструкция ниже.")
        case .deviceNotFound(let ap):
            return tr("Не нашёл сеть %@. Проверьте, что Sonoff включён в розетку и стоит недалеко от Mac.", ap)
        case .semicolon:
            return tr("В имени сети или пароле есть «;» — Tasmota не примет их по проводу. Настройте Wi-Fi вручную — инструкция ниже.")
        case .noAnswer:
            return tr("Tasmota не ответила по проводу. Настройте Wi-Fi вручную — инструкция ниже.")
        case .notAccepted(let ap):
            return tr("Sonoff не подтвердил настройки. Выньте его из розетки, включите снова и попробуйте ещё раз (сеть %@ должна снова появиться).", ap)
        }
    }
}

enum WiFiCheck {
    /// nil — данные в порядке, иначе — что исправить.
    static func problem(ssid: String, password: String) -> String? {
        if ssid.isEmpty { return tr("Введите имя сети Wi-Fi.") }
        if ssid.utf8.count > 32 { return tr("Имя сети — не длиннее 32 байт.") }
        if !password.isEmpty && (password.count < 8 || password.utf8.count > 63) {
            return tr("Пароль Wi-Fi — от 8 до 63 символов (пустой — для открытой сети).")
        }
        return nil
    }
}

/// Пароль Wi-Fi в «Связке ключей» (по желанию пользователя).
enum WiFiKeychain {
    private static let service = "io.github.sonoff-homekit-flasher.wifi"

    static func password(for ssid: String) -> String? {
        guard !ssid.isEmpty else { return nil }
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: ssid,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ password: String, for ssid: String) {
        guard !ssid.isEmpty else { return }
        delete(ssid: ssid)
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: ssid,
            kSecAttrLabel as String: "Sonoff HomeKit Flasher — Wi-Fi \(ssid)",
            kSecValueData as String: Data(password.utf8),
        ]
        SecItemAdd(q as CFDictionary, nil)
    }

    static func delete(ssid: String) {
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: ssid,
        ]
        SecItemDelete(q as CFDictionary)
    }
}

// MARK: - Tasmota: команды по проводу

enum TasmotaSerialSetup {
    enum Outcome: Sendable {
        case connected(ip: String)
        case saved
    }

    /// Плата ещё подключена к адаптеру. Перезапускает её в обычном режиме, ждёт загрузки Tasmota
    /// и отправляет SSID1/Password1 командой в консоль. Возвращает IP, если Sonoff успел подключиться.
    static func configure(port: SerialPort, credentials: WiFiCredentials, log: (String) -> Void) throws -> Outcome {
        if credentials.ssid.contains(";") || credentials.password.contains(";") { throw WiFiSetupError.semicolon }

        try port.setBaud(115200)
        port.setDTR(false)
        port.setRTS(true)
        usleep(120_000)
        port.setRTS(false)
        port.flushInput()

        var text = ""
        func pump(_ seconds: Double, until: (String) -> Bool) throws -> Bool {
            let end = Date().addingTimeInterval(seconds)
            while Date() < end {
                let b = try port.read(timeout: 0.2)
                if !b.isEmpty {
                    text += String(decoding: b, as: UTF8.self)
                    if text.count > 60_000 { text = String(text.suffix(30_000)) }
                    if until(text) { return true }
                }
            }
            return false
        }

        log(tr("Жду запуска Tasmota…"))
        _ = try pump(15) { $0.contains("Project ") || $0.contains("WIF:") }
        _ = try pump(1.5) { _ in false } // дать консоли подняться

        var command = "Backlog SSID1 \(credentials.ssid)"
        if !credentials.password.isEmpty { command += "; Password1 \(credentials.password)" }
        command += "\n"

        var answered = false
        for _ in 0..<3 {
            text = ""
            try port.write(Array(command.utf8))
            answered = try pump(6) { $0.lowercased().contains("\"ssid1\"") }
            if answered { break }
        }
        guard answered else { throw WiFiSetupError.noAnswer }
        log(tr("Настройки Wi-Fi приняты, Tasmota перезапускается"))

        // После перезапуска Tasmota пишет: «HTP: Web server active on … with IP address 192.168.1.23»
        text = ""
        let found = try pump(45) { $0.range(of: #"IP address \d+\.\d+\.\d+\.\d+"#, options: .regularExpression) != nil }
        if found, let r = text.range(of: #"IP address \d+\.\d+\.\d+\.\d+"#, options: .regularExpression) {
            let ip = text[r].replacingOccurrences(of: "IP address ", with: "")
            if !ip.hasPrefix("192.168.4.") { return .connected(ip: ip) }
        }
        return .saved
    }
}

// MARK: - HAA: страница настройки на самом Sonoff

/// После прошивки HAA поднимает открытую сеть «HAA-XXXXXX» (последние 3 байта MAC)
/// со страницей настройки на 192.168.4.1:4567/sn. Mac ненадолго подключается к ней,
/// отправляет ту же форму, что и iPhone (sid, psw, cnf), и возвращается в свою сеть.
enum HAAWiFiSetup {
    static let host = "192.168.4.1"
    static let port: UInt16 = 4567

    static func apName(mac: String) -> String {
        let hex = mac.split(separator: ":").suffix(3).joined().uppercased()
        return "HAA-\(hex)"
    }

    static func run(apName: String, credentials: WiFiCredentials, config: String?,
                    status: @escaping @Sendable (String) -> Void) async throws {
        guard let iface = CWWiFiClient.shared().interface() else { throw WiFiSetupError.noWiFiAdapter }
        let ifName = iface.interfaceName ?? "en0"
        let wasOff = !iface.powerOn()
        if wasOff {
            try? iface.setPower(true)
            try await Task.sleep(nanoseconds: 2_000_000_000)
        }
        defer {
            // вернуть Mac в его сеть и не запоминать сеть Sonoff
            _ = networksetup(["-removepreferredwirelessnetwork", ifName, apName])
            iface.disassociate()
            if wasOff { try? iface.setPower(false) }
        }

        status(tr("Ищу сеть %@…", apName))
        var reached = false
        let deadline = Date().addingTimeInterval(120)
        while Date() < deadline {
            try Task.checkCancellation()
            if pageAvailable() { reached = true; break }
            status(tr("Подключаюсь к %@…", apName))
            let r = networksetup(["-setairportnetwork", ifName, apName])
            if r.status != 0 || r.output.lowercased().contains("could not") || r.output.lowercased().contains("error") || r.output.lowercased().contains("failed") {
                joinWithCoreWLAN(iface, apName)
            }
            for _ in 0..<6 {
                try Task.checkCancellation()
                if pageAvailable() { reached = true; break }
                try await Task.sleep(nanoseconds: 1_000_000_000)
            }
            if reached { break }
            status(tr("Ищу сеть %@…", apName))
            try await Task.sleep(nanoseconds: 3_000_000_000)
        }
        guard reached else { throw WiFiSetupError.deviceNotFound(apName) }

        status(tr("Передаю настройки…"))
        var fields = [("sid", credentials.ssid)]
        if !credentials.password.isEmpty { fields.append(("psw", credentials.password)) }
        if let config { fields.append(("cnf", config)) }
        let body = fields.map { "\($0.0)=\(formEncode($0.1))" }.joined(separator: "&")
        let request = "POST /sn HTTP/1.1\r\nHost: \(host):\(port)\r\nContent-Type: application/x-www-form-urlencoded\r\n"
            + "Content-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n" + body
        // HAA дочитывает запрос (≈1 с тишины), отвечает «OK» и только потом сохраняет настройки
        // и перезагружается. Если оборвать соединение раньше, HAA молча выбросит запрос,
        // поэтому ждём ответа и считаем успехом только «OK».
        guard let reply = tcpRequest(Array(request.utf8), timeout: 10), reply.contains("OK") else {
            throw WiFiSetupError.notAccepted(apName)
        }
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        status(tr("Возвращаю Mac в обычную сеть…"))
    }

    // MARK: Вспомогательное

    private static func joinWithCoreWLAN(_ iface: CWInterface, _ name: String) {
        if let nets = try? iface.scanForNetworks(withName: name), let net = nets.first {
            try? iface.associate(to: net, password: nil)
        }
    }

    static func networksetup(_ args: [String]) -> (status: Int32, output: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        do { try p.run() } catch { return (-1, error.localizedDescription) }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (p.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private static func formEncode(_ s: String) -> String {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    /// Отвечает ли страница настройки HAA (настоящий HTTP-ответ, а не просто открытый порт).
    static func pageAvailable() -> Bool {
        let req = "GET /sn HTTP/1.1\r\nHost: \(host):\(port)\r\nConnection: close\r\n\r\n"
        guard let reply = tcpRequest(Array(req.utf8), timeout: 4) else { return false }
        return reply.hasPrefix("HTTP/")
    }

    /// Отправляет запрос и читает ответ, пока сервер не закроет соединение или не выйдет время.
    /// nil — не удалось подключиться или отправить. Обычный сокет, а не URLSession:
    /// так не мешают правила ATS для http.
    static func tcpRequest(_ data: [UInt8], timeout: Double) -> String? {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        defer { Darwin.close(fd) }
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        let flags = fcntl(fd, F_GETFL, 0)
        _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        inet_pton(AF_INET, host, &addr.sin_addr)
        let r = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        if r != 0 && errno != EINPROGRESS { return nil }
        var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
        guard poll(&pfd, 1, 2000) == 1 else { return nil }
        var err: Int32 = 0
        var len = socklen_t(MemoryLayout<Int32>.size)
        getsockopt(fd, SOL_SOCKET, SO_ERROR, &err, &len)
        guard err == 0 else { return nil }

        let end = Date().addingTimeInterval(timeout)
        var off = 0
        while off < data.count {
            guard Date() < end else { return nil }
            let n = data.withUnsafeBytes { Darwin.write(fd, $0.baseAddress!.advanced(by: off), data.count - off) }
            if n > 0 { off += n; continue }
            if n < 0 && errno != EAGAIN && errno != EINTR { return nil }
            var w = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
            _ = poll(&w, 1, 200)
        }

        var reply = [UInt8]()
        var buf = [UInt8](repeating: 0, count: 2048)
        while Date() < end {
            var rp = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
            let ready = poll(&rp, 1, 200)
            if ready < 0 && errno != EINTR { break }
            if ready <= 0 { continue }
            let n = Darwin.read(fd, &buf, buf.count)
            if n > 0 { reply.append(contentsOf: buf[0..<n]); if reply.count > 64_000 { break }; continue }
            if n < 0 && (errno == EAGAIN || errno == EINTR) { continue }
            break // 0 — сервер закрыл соединение
        }
        return String(decoding: reply, as: UTF8.self)
    }
}
