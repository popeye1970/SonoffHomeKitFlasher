import Foundation

enum ChipType: String {
    case esp8266, esp32, esp32c3

    var title: String {
        switch self {
        case .esp8266: return "ESP8266 / ESP8285"
        case .esp32: return "ESP32"
        case .esp32c3: return "ESP32-C3"
        }
    }
}

struct SonoffModel: Identifiable, Hashable {
    let id: String
    let name: String
    let marking: String          // что написано на корпусе
    let chip: ChipType?          // nil — неизвестно, определим при подключении
    let flashSize: Int           // байт
    let whereArePins: String     // где искать 3V3/RX/TX/GND
    let bootHint: String         // как войти в режим прошивки
    let relayGPIO: Int?
    let ledGPIO: Int?            // светодиод горит при низком уровне
    let buttonGPIO: Int?
    let haaConfig: String?       // готовая конфигурация HAA (MEPLHAA)
    let tasmota: Bool
    let haa: Bool

    static func == (a: SonoffModel, b: SonoffModel) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    var title: String { tr(name) }
    var pinsText: String { tr(whereArePins) }
    var bootText: String { tr(bootHint) }

    var templateURL: URL? {
        URL(string: "https://templates.blakadder.com/search.html?q=" + (name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""))
    }

    /// Сколько читать для бэкапа.
    func backupSize(for chip: ChipType) -> Int {
        if self.chip == nil { return chip == .esp8266 ? 1 << 20 : 4 << 20 }
        return flashSize
    }
}

enum HAAConfigs {
    // Источник: github.com/RavenSystem/esp-homekit-devices/wiki/Sonoff-Devices
    static let basicSwitch = #"{"c":{"io":[[[12,13],2],[[0],6]],"l":13,"b":[[0,5]]},"a":[{"0":{"r":[[12]]},"1":{"r":[[12,1]]},"b":[[0]]}]}"#
    static let outlet = #"{"c":{"io":[[[12,13],2],[[0],6]],"l":13,"b":[[0,5]]},"a":[{"t":2,"0":{"r":[[12]]},"1":{"r":[[12,1]]},"b":[[0]]}]}"#
    static let wikiURL = URL(string: "https://github.com/RavenSystem/esp-homekit-devices/wiki/Sonoff-Devices")!
}

enum Catalog {
    private static let headerNearButton = "Четыре отверстия или площадки рядом с кнопкой, подписаны 3V3, RX, TX, GND. Сверяйтесь с надписями на плате."
    private static let holdButton = "Отключите USB, зажмите кнопку на корпусе, подключите USB и через 2–3 секунды отпустите."

    static let models: [SonoffModel] = [
        SonoffModel(id: "basicr2", name: "Basic R2", marking: "BASICR2", chip: .esp8266, flashSize: 1 << 20,
                    whereArePins: headerNearButton, bootHint: holdButton,
                    relayGPIO: 12, ledGPIO: 13, buttonGPIO: 0, haaConfig: HAAConfigs.basicSwitch, tasmota: true, haa: true),
        SonoffModel(id: "basicr2v10", name: "Basic R2 V1.0 (2017)", marking: "Basic R2 V1.0", chip: .esp8266, flashSize: 1 << 20,
                    whereArePins: "Пять контактов J1 рядом с кнопкой. Квадратный, ближайший к кнопке, — 3V3, дальше TX, RX, GND (на этой ревизии TX и RX идут в обратном порядке). Пятый, самый дальний, — GPIO14, его не подключайте.",
                    bootHint: holdButton,
                    relayGPIO: 12, ledGPIO: 13, buttonGPIO: 0, haaConfig: HAAConfigs.basicSwitch, tasmota: true, haa: true),
        SonoffModel(id: "basicr1", name: "Basic R1", marking: "BASIC", chip: .esp8266, flashSize: 1 << 20,
                    whereArePins: "Четыре отверстия или площадки рядом с кнопкой, подписаны 3V3, RX, TX, GND, пятый контакт — GPIO14. Сверяйтесь с надписями на плате.", bootHint: holdButton,
                    relayGPIO: 12, ledGPIO: 13, buttonGPIO: 0, haaConfig: HAAConfigs.basicSwitch, tasmota: true, haa: true),
        SonoffModel(id: "basicr3", name: "Basic R3", marking: "BASICR3", chip: .esp8266, flashSize: 1 << 20,
                    whereArePins: headerNearButton, bootHint: holdButton,
                    relayGPIO: 12, ledGPIO: 13, buttonGPIO: 0, haaConfig: HAAConfigs.basicSwitch, tasmota: true, haa: true),
        SonoffModel(id: "mini", name: "Mini (R1/R2)", marking: "MINI / MINIR2", chip: .esp8266, flashSize: 1 << 20,
                    whereArePins: "Подписанные площадки 3V3, RX, TX, GND на плате (нужно снять крышку).", bootHint: holdButton,
                    relayGPIO: 12, ledGPIO: 13, buttonGPIO: 0, haaConfig: HAAConfigs.basicSwitch, tasmota: true, haa: true),
        SonoffModel(id: "s26", name: "S20 / S26 (розетка)", marking: "S20 / S26", chip: .esp8266, flashSize: 1 << 20,
                    whereArePins: "Вскройте корпус: площадки 3V3 (VCC), RX, TX, GND на плате с чипом.", bootHint: holdButton,
                    relayGPIO: 12, ledGPIO: 13, buttonGPIO: 0, haaConfig: HAAConfigs.outlet, tasmota: true, haa: true),
        SonoffModel(id: "th", name: "TH10 / TH16", marking: "TH10 / TH16", chip: .esp8266, flashSize: 1 << 20,
                    whereArePins: headerNearButton, bootHint: holdButton,
                    relayGPIO: 12, ledGPIO: 13, buttonGPIO: 0, haaConfig: HAAConfigs.basicSwitch, tasmota: true, haa: true),
        SonoffModel(id: "pow", name: "POW (R1)", marking: "POW", chip: .esp8266, flashSize: 1 << 20,
                    whereArePins: headerNearButton, bootHint: holdButton,
                    relayGPIO: 12, ledGPIO: nil, buttonGPIO: 0, haaConfig: HAAConfigs.basicSwitch, tasmota: true, haa: true),
        SonoffModel(id: "sv", name: "SV", marking: "SV", chip: .esp8266, flashSize: 1 << 20,
                    whereArePins: headerNearButton, bootHint: holdButton,
                    relayGPIO: 12, ledGPIO: 13, buttonGPIO: 0, haaConfig: HAAConfigs.basicSwitch, tasmota: true, haa: true),
        SonoffModel(id: "4ch", name: "4CH", marking: "4CH", chip: .esp8266, flashSize: 1 << 20,
                    whereArePins: "Контакты 3V3, RX, TX, GND на плате, сверяйтесь с надписями.", bootHint: "Отключите USB, зажмите кнопку первого канала (GPIO0), подключите USB и отпустите.",
                    relayGPIO: 12, ledGPIO: 13, buttonGPIO: 0, haaConfig: nil, tasmota: true, haa: true),
        SonoffModel(id: "minir4", name: "Mini R4 Extreme", marking: "MINIR4", chip: .esp32, flashSize: 4 << 20,
                    whereArePins: "RX, TX, GND — на модуле ESP32; 3.3 В — на площадке U2 снизу платы (защитный лак нужно аккуратно соскоблить).",
                    bootHint: holdButton, relayGPIO: nil, ledGPIO: nil, buttonGPIO: nil, haaConfig: nil, tasmota: true, haa: true),
        SonoffModel(id: "basicr4", name: "Basic R4", marking: "BASICR4", chip: .esp32c3, flashSize: 4 << 20,
                    whereArePins: "Подписанные площадки 3V3, RX, TX, GND на плате.", bootHint: holdButton,
                    relayGPIO: nil, ledGPIO: nil, buttonGPIO: nil, haaConfig: nil, tasmota: true, haa: true),
        SonoffModel(id: "other", name: "Другая / не знаю", marking: "—", chip: nil, flashSize: 1 << 20,
                    whereArePins: "Ищите на плате подписи 3V3 (или VCC), RX, TX, GND. Тип чипа приложение определит само.",
                    bootHint: "Отключите USB, замкните GPIO0 на GND (обычно это кнопка на корпусе), подключите USB и отпустите.",
                    relayGPIO: nil, ledGPIO: nil, buttonGPIO: nil, haaConfig: nil, tasmota: true, haa: true)
    ]
}
