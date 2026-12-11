import Foundation

/// Всё, что меняется при публикации, — в одном месте.
enum AppInfo {
    static let name = "Sonoff HomeKit Flasher"

    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
    }

    /// Репозиторий на GitHub в виде "owner/repo". Пока пусто — проверка
    /// обновлений и кнопка «Сообщить об ошибке» скрыты.
    static let githubRepo = "popeye1970/SonoffHomeKitFlasher"

    static var repoURL: URL? {
        githubRepo.isEmpty ? nil : URL(string: "https://github.com/\(githubRepo)")
    }

    struct Donation: Identifiable {
        let name: String
        let url: String
        let icon: String
        var id: String { name }
    }

    /// Ссылки для пожертвований. Пустая строка — кнопка не показывается.
    static let donations: [Donation] = [
        Donation(name: "GitHub Sponsors", url: "", icon: "heart.fill"),
        Donation(name: "Ko-fi", url: "https://ko-fi.com/xepcon", icon: "cup.and.saucer.fill"),
        Donation(name: "Buy Me a Coffee", url: "", icon: "mug.fill"),
        Donation(name: "PayPal", url: "https://paypal.me/VictorHeller", icon: "creditcard.fill")
    ]

    static var activeDonations: [Donation] { donations.filter { !$0.url.isEmpty } }

    static let haaURL = URL(string: "https://github.com/RavenSystem/esp-homekit-devices")!
    static let tasmotaURL = URL(string: "https://tasmota.github.io")!
    static let esptoolURL = URL(string: "https://github.com/espressif/esptool")!
}

struct UpdateInfo: Equatable {
    let version: String
    let url: URL
}

enum UpdateChecker {
    /// Последний релиз на GitHub, если он новее текущей версии.
    static func check() async -> UpdateInfo? {
        guard !AppInfo.githubRepo.isEmpty,
              let api = URL(string: "https://api.github.com/repos/\(AppInfo.githubRepo)/releases/latest") else { return nil }
        var req = URLRequest(url: api)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.timeoutInterval = 10
        guard let result = try? await URLSession.shared.data(for: req) else { return nil }
        let (data, response) = result
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = obj["tag_name"] as? String,
              let html = obj["html_url"] as? String,
              let url = URL(string: html) else { return nil }
        let v = tag.trimmingCharacters(in: CharacterSet(charactersIn: "vV "))
        return isNewer(v, than: AppInfo.version) ? UpdateInfo(version: v, url: url) : nil
    }

    static func isNewer(_ a: String, than b: String) -> Bool {
        b == "dev" ? false : a.compare(b, options: .numeric) == .orderedDescending
    }
}
