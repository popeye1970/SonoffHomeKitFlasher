import Foundation
import Darwin

enum SerialError: LocalizedError {
    case open(String)
    case io(String)
    case closed

    var errorDescription: String? {
        switch self {
        case .open(let s): return tr("Не удалось открыть порт: %@", "\(s)")
        case .io(let s): return tr("Ошибка порта: %@", "\(s)")
        case .closed: return tr("Порт закрыт или адаптер отключён")
        }
    }
}

private func errnoString() -> String { String(cString: strerror(errno)) }

/// Простой последовательный порт на POSIX (termios). Без внешних зависимостей.
final class SerialPort {
    let path: String
    private var fd: Int32 = -1

    // ioctl-константы macOS (макросы не импортируются в Swift)
    private static let IOSSIOSPEED: UInt = 0x8008_5402 // _IOW('T', 2, speed_t)
    private static let TIOCMBIS: UInt = 0x8004_746C    // _IOW('t', 108, int)
    private static let TIOCMBIC: UInt = 0x8004_746B    // _IOW('t', 107, int)
    private static let TIOCM_DTR: Int32 = 0x2
    private static let TIOCM_RTS: Int32 = 0x4

    init(path: String) { self.path = path }
    deinit { close() }

    var isOpen: Bool { fd >= 0 }

    /// Список последовательных портов. USB-адаптеры идут первыми.
    static func available() -> [String] {
        let items = (try? FileManager.default.contentsOfDirectory(atPath: "/dev")) ?? []
        let ports = items
            .filter { $0.hasPrefix("cu.") && !$0.contains("Bluetooth") && !$0.contains("debug-console") }
            .map { "/dev/" + $0 }
        return ports.sorted { a, b in
            let ua = isLikelyUSB(a), ub = isLikelyUSB(b)
            if ua != ub { return ua }
            return a < b
        }
    }

    static func isLikelyUSB(_ path: String) -> Bool {
        let p = path.lowercased()
        return p.contains("usbserial") || p.contains("slab") || p.contains("wchusb") || p.contains("usbmodem")
    }

    func open() throws {
        let f = Darwin.open(path, O_RDWR | O_NOCTTY | O_NONBLOCK)
        guard f >= 0 else { throw SerialError.open(errnoString()) }
        fd = f
        let flags = fcntl(fd, F_GETFL)
        _ = fcntl(fd, F_SETFL, flags & ~O_NONBLOCK)

        var t = termios()
        guard tcgetattr(fd, &t) == 0 else {
            let e = errnoString()
            close()
            throw SerialError.open(e)
        }
        cfmakeraw(&t)
        t.c_cflag |= tcflag_t(CLOCAL | CREAD)
        t.c_cflag &= ~tcflag_t(0x0003_0000) // CRTSCTS
        t.c_cflag &= ~tcflag_t(CSTOPB)
        withUnsafeMutableBytes(of: &t.c_cc) { cc in
            cc[Int(VMIN)] = 1
            cc[Int(VTIME)] = 0
        }
        cfsetspeed(&t, speed_t(115200))
        guard tcsetattr(fd, TCSANOW, &t) == 0 else {
            let e = errnoString()
            close()
            throw SerialError.open(e)
        }
        flushInput()
    }

    func close() {
        if fd >= 0 {
            Darwin.close(fd)
            fd = -1
        }
    }

    /// Любая скорость, в том числе нестандартные 230400/460800/921600.
    func setBaud(_ baud: Int) throws {
        guard fd >= 0 else { throw SerialError.closed }
        var s = speed_t(baud)
        let r = withUnsafeMutablePointer(to: &s) { ioctl(fd, SerialPort.IOSSIOSPEED, $0) }
        if r != 0 { throw SerialError.io(tr("скорость %@: %@", "\(baud)", "\(errnoString())")) }
    }

    func setDTR(_ on: Bool) { setModemBit(SerialPort.TIOCM_DTR, on) }
    func setRTS(_ on: Bool) { setModemBit(SerialPort.TIOCM_RTS, on) }

    private func setModemBit(_ bit: Int32, _ on: Bool) {
        guard fd >= 0 else { return }
        var b = bit
        let req = on ? SerialPort.TIOCMBIS : SerialPort.TIOCMBIC
        _ = withUnsafeMutablePointer(to: &b) { ioctl(fd, req, $0) }
    }

    func flushInput() {
        if fd >= 0 { tcflush(fd, TCIFLUSH) }
    }

    func write(_ bytes: [UInt8]) throws {
        guard fd >= 0 else { throw SerialError.closed }
        var off = 0
        try bytes.withUnsafeBytes { buf in
            while off < bytes.count {
                let n = Darwin.write(fd, buf.baseAddress!.advanced(by: off), bytes.count - off)
                if n < 0 {
                    if errno == EINTR || errno == EAGAIN { continue }
                    throw SerialError.io(errnoString())
                }
                off += n
            }
        }
    }

    /// Читает то, что пришло, ждёт не дольше timeout. Пустой массив = ничего не пришло.
    func read(timeout: TimeInterval) throws -> [UInt8] {
        guard fd >= 0 else { throw SerialError.closed }
        var pfd = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
        let ms = Int32(max(0, min(timeout, 60) * 1000))
        let r = poll(&pfd, 1, ms)
        if r < 0 {
            if errno == EINTR { return [] }
            throw SerialError.io(errnoString())
        }
        if r == 0 { return [] }
        let bad = Int16(POLLHUP | POLLERR | POLLNVAL)
        if (pfd.revents & bad) != 0 && (pfd.revents & Int16(POLLIN)) == 0 {
            throw SerialError.closed
        }
        var buf = [UInt8](repeating: 0, count: 4096)
        let n = Darwin.read(fd, &buf, buf.count)
        if n < 0 {
            if errno == EINTR || errno == EAGAIN { return [] }
            throw SerialError.io(errnoString())
        }
        if n == 0 { throw SerialError.closed }
        return Array(buf[0..<n])
    }
}
