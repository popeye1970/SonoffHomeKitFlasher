import Foundation

/// Читает всё, что плата пишет в UART (журнал прошивки). Переживает
/// отключение USB: ждёт, пока порт появится снова, и открывает его заново.
final class SerialMonitor {
    private let path: String
    private let baud: Int
    private let queue = DispatchQueue(label: "sonoff.monitor")
    private let lock = NSLock()
    private var _running = false
    var onText: ((String) -> Void)?
    var onStatus: ((Bool) -> Void)?

    init(path: String, baud: Int = 115200) {
        self.path = path
        self.baud = baud
    }

    private var running: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _running }
        set { lock.lock(); _running = newValue; lock.unlock() }
    }

    func start() {
        running = true
        queue.async { [weak self] in self?.loop() }
    }

    func stop() { running = false }

    private func loop() {
        var reported: Bool?
        while running {
            let port = SerialPort(path: path)
            do {
                try port.open()
                if baud != 115200 { try port.setBaud(baud) }
                // RTS/DTR в «отпущенное» состояние, чтобы плата грузилась в обычном режиме
                port.setDTR(false)
                port.setRTS(false)
                if reported != true { reported = true; onStatus?(true) }
                while running {
                    let bytes = try port.read(timeout: 0.2)
                    if !bytes.isEmpty { onText?(String(decoding: bytes, as: UTF8.self)) }
                }
                port.close()
            } catch {
                port.close()
                if reported != false { reported = false; onStatus?(false) }
                Thread.sleep(forTimeInterval: 0.5)
            }
        }
    }
}
