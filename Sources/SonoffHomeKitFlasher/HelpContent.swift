import Foundation

/// Справка. Полностью на английском и русском; для остальных языков — английский.
struct HelpTopic: Identifiable, Hashable {
    let id: String
    let icon: String
    let titleEN: String
    let titleRU: String
    let bodyEN: String
    let bodyRU: String

    var title: String { L10n.lang == "ru" ? titleRU : titleEN }
    var body: String { L10n.lang == "ru" ? bodyRU : bodyEN }
}

enum HelpContent {
    static func topic(_ id: String) -> HelpTopic { topics.first { $0.id == id } ?? topics[0] }

    static let topics: [HelpTopic] = [
        HelpTopic(id: "start", icon: "flag.checkered",
                  titleEN: "Getting started", titleRU: "С чего начать",
                  bodyEN: """
**What you need**
• A Sonoff device with an ESP8266, ESP8285, ESP32 or ESP32-C3 chip (Basic, Mini, S20/S26, TH, POW, 4CH, Mini R4, Basic R4…).
• A USB-TTL adapter that can output **3.3 V** (CP2102 recommended, CH340 or FTDI also work).
• 4 Dupont wires and usually a 4–5 pin header soldered to the board.

**How it works**
1. **Model** — pick your device. It decides the wiring hints and the HomeKit configuration.
2. **Firmware** — HAA for Apple Home, Tasmota for Home Assistant/MQTT, or a ready image you saved earlier.
3. **Connection** — wire the board, put it into flashing mode and connect.
4. **Check** — the app reads the chip, MAC address and tests the button and LED.
5. **Flash board** — the latest firmware is downloaded and written, then verified.
6. **Done** — instructions for adding the device to Apple Home.

No Python, esptool or Homebrew is needed — the flashing protocol is built into the app.
""",
                  bodyRU: """
**Что понадобится**
• Sonoff на чипе ESP8266, ESP8285, ESP32 или ESP32-C3 (Basic, Mini, S20/S26, TH, POW, 4CH, Mini R4, Basic R4…).
• USB-TTL адаптер с выходом **3.3 В** (лучше CP2102, подойдут CH340 и FTDI).
• 4 провода Dupont и обычно гребёнка на 4–5 контактов, впаянная в плату.

**Как устроен процесс**
1. **Модель** — выберите устройство. От неё зависят подсказки по распайке и конфигурация HomeKit.
2. **Прошивка** — HAA для «Дома» Apple, Tasmota для Home Assistant/MQTT или сохранённый ранее готовый образ.
3. **Подключение** — подключите плату, переведите её в режим прошивки и подключитесь.
4. **Проверка** — приложение прочитает чип и MAC-адрес, проверит кнопку и светодиод.
5. **Прошивка платы** — свежая прошивка скачивается, записывается и проверяется.
6. **Готово** — инструкция, как добавить устройство в «Дом».

Python, esptool и Homebrew не нужны: протокол прошивки встроен в приложение.
"""),
        HelpTopic(id: "safety", icon: "bolt.trianglebadge.exclamationmark",
                  titleEN: "Safety", titleRU: "Безопасность",
                  bodyEN: """
**Never connect the device to mains while it is open or wired to the computer.** Sonoff boards carry mains voltage on exposed traces. A mistake can kill you and destroy your computer.

• Power the board only from the USB adapter while flashing.
• Set the adapter to **3.3 V**. 5 V will damage the chip.
• Close the case before plugging the device into the wall.
• Mains wiring should be done by a qualified person and follow local electrical codes.

You use this app at your own risk. Flashing third-party firmware voids the manufacturer's warranty.
""",
                  bodyRU: """
**Никогда не подключайте устройство к сети, пока оно открыто или соединено с компьютером.** На платах Sonoff сетевое напряжение идёт по открытым дорожкам. Ошибка может стоить жизни и сжечь компьютер.

• Во время прошивки плата питается только от USB-адаптера.
• Адаптер переключите на **3.3 В**. 5 В повредят чип.
• Закройте корпус, прежде чем включать устройство в розетку.
• Подключение к сети должен выполнять человек с допуском, по местным нормам.

Вы используете приложение на свой риск. Сторонняя прошивка лишает гарантии производителя.
"""),
        HelpTopic(id: "wiring", icon: "cable.connector",
                  titleEN: "Wiring and flashing mode", titleRU: "Распайка и режим прошивки",
                  bodyEN: """
**Wiring**
• Adapter **3V3** → board **3V3**
• Adapter **GND** → board **GND**
• Adapter **TX** → board **RX**, adapter **RX** → board **TX** (crossed)

Labels on boards are not always right. **If the app cannot connect, swap the TX and RX wires** — it is safe and often helps (for example on Sonoff Basic R2 V1.0).

**Flashing mode**
The chip enters flashing mode only if GPIO0 is held low at power-up. On most Sonoff devices GPIO0 is the button on the case:
1. Unplug the adapter from USB.
2. Hold the button.
3. Plug the adapter in.
4. Release the button after 2–3 seconds.
5. Press **Connect** in the app.

The board stays in flashing mode until power is removed, so you can run the check and flash one after another.
""",
                  bodyRU: """
**Распайка**
• **3V3** адаптера → **3V3** платы
• **GND** адаптера → **GND** платы
• **TX** адаптера → **RX** платы, **RX** адаптера → **TX** платы (крест-накрест)

Подписи на платах бывают неверными. **Если приложение не может подключиться, поменяйте местами провода TX и RX** — это безопасно и часто помогает (например, на Sonoff Basic R2 V1.0).

**Режим прошивки**
Чип входит в режим прошивки, только если при включении GPIO0 замкнут на землю. У большинства Sonoff это кнопка на корпусе:
1. Выньте адаптер из USB.
2. Зажмите кнопку.
3. Вставьте адаптер.
4. Через 2–3 секунды отпустите кнопку.
5. Нажмите в приложении **«Подключиться»**.

Плата остаётся в режиме прошивки, пока не пропадёт питание, поэтому проверку и прошивку можно делать подряд.
"""),
        HelpTopic(id: "firmware", icon: "shippingbox",
                  titleEN: "Which firmware to choose", titleRU: "Какую прошивку выбрать",
                  bodyEN: """
**HAA — Home Accessory Architect**
Works directly with the Apple Home app on iPhone, iPad and Mac. No server, no cloud. Best choice if you use Apple Home only. HAA is free and developed by José A. Jiménez Campos (RavenSystem) — please consider supporting him.

**Tasmota**
Web interface, MQTT, Home Assistant, rules and timers. Not added to Apple Home directly (you need Homebridge or Home Assistant).

**Ready image**
A copy of an already installed and configured device, saved with **Save image from board**. It is written in about 30 seconds and nothing is downloaded. Use it to flash many identical devices quickly.

The app always downloads the latest official release for your chip.
""",
                  bodyRU: """
**HAA — Home Accessory Architect**
Работает напрямую с приложением «Дом» на iPhone, iPad и Mac, без серверов и облака. Лучший вариант, если вы пользуетесь только «Домом» Apple. HAA бесплатна, её разрабатывает José A. Jiménez Campos (RavenSystem) — поддержите автора, если можете.

**Tasmota**
Веб-интерфейс, MQTT, Home Assistant, правила и таймеры. В «Дом» напрямую не добавляется (нужен Homebridge или Home Assistant).

**Готовый образ**
Копия уже установленного и настроенного устройства, сохранённая кнопкой **«Сохранить образ с платы»**. Записывается примерно за 30 секунд и ничего не скачивает. Удобно, чтобы быстро прошить несколько одинаковых устройств.

Приложение всегда скачивает последнюю официальную версию под ваш чип.
"""),
        HelpTopic(id: "home", icon: "house",
                  titleEN: "Adding to Apple Home", titleRU: "Добавление в «Дом»",
                  bodyEN: """
**Setting up Wi-Fi from the app (optional)**
On the flashing step, turn on **Set up Wi-Fi right away** and enter your 2.4 GHz network and password.
• **HAA:** after flashing, disconnect the wires, plug the Sonoff into mains and press **Send settings**. The Mac joins the device's **HAA-XXXXXX** network for about half a minute, sends the Wi-Fi and the configuration, and returns to its own network. On macOS 15 allow local network access when asked.
• **Tasmota:** the settings go over the wires right after flashing, so keep the wires connected until it finishes.
If it doesn't work, the manual steps below still apply.

**After flashing HAA (manual setup)**
1. Power the device (from the adapter or, with the case closed, from mains).
2. It creates a Wi-Fi network **HAA-XXXXXX**. Join it from your iPhone or Mac.
3. Open **http://192.168.4.1:4567** if the setup page does not open by itself.
4. Paste the configuration from the app into **MEPLHAA Script**, choose your 2.4 GHz Wi-Fi from the list, enter the password and press **Save**.
5. The device downloads the main firmware by itself (3–5 minutes) and reboots.
6. In the Home app: **+ → Add Accessory**, scan the QR code shown in the app or enter **021-82-017**. Confirm "Add Anyway" for the uncertified accessory.

**Tips**
• Your iPhone must be on the same Wi-Fi as the device when adding it.
• **Already have HAA devices in Home?** Don't scan the QR code — it's the same for every HAA device, so the iPhone finds the one already added ("already added"). Use **+ → Add Accessory → More options**, pick the new device and enter **021-82-017** by hand.
• If the device reboots right after installation, HAA may open its setup page in your home network instead: find the device IP in your router or in the device log and open **http://IP:4567**, then press Save.
• Devices flashed with a ready image that contains your Wi-Fi appear in Home right away.
""",
                  bodyRU: """
**Настройка Wi-Fi из приложения (по желанию)**
На шаге прошивки включите **Сразу настроить Wi-Fi** и введите свою сеть 2.4 ГГц и пароль.
• **HAA:** после прошивки отключите провода, включите Sonoff в розетку и нажмите **Передать настройки**. Mac примерно на полминуты подключится к сети устройства **HAA-XXXXXX**, передаст Wi-Fi и конфигурацию и вернётся в свою сеть. В macOS 15 разрешите доступ к локальной сети, когда система спросит.
• **Tasmota:** настройки уходят по проводу сразу после прошивки, поэтому не отключайте провода, пока она не закончится.
Если не получилось, ниже — ручной способ, он работает как раньше.

**После прошивки HAA (вручную)**
1. Подайте питание (от адаптера или, с закрытым корпусом, от сети).
2. Устройство создаст Wi-Fi сеть **HAA-XXXXXX**. Подключитесь к ней с iPhone или Mac.
3. Если страница настройки не открылась сама, откройте **http://192.168.4.1:4567**.
4. Вставьте конфигурацию из приложения в поле **MEPLHAA Script**, выберите свою сеть 2.4 ГГц из списка, введите пароль и нажмите **Save**.
5. Устройство само скачает основную прошивку (3–5 минут) и перезагрузится.
6. В приложении «Дом»: **+ → Добавить аксессуар**, наведите камеру на QR-код в приложении или введите **021-82-017**. На вопрос о несертифицированном аксессуаре ответьте «Всё равно добавить».

**Советы**
• При добавлении iPhone должен быть в той же сети Wi-Fi, что и устройство.
• **В «Доме» уже есть устройства с HAA?** Не сканируйте QR-код: он у всех HAA одинаковый, и iPhone найдёт уже добавленное устройство («уже добавлен»). Нажмите **+ → Добавить аксессуар → Другие параметры**, выберите новое устройство и введите **021-82-017** вручную.
• Если устройство перезагрузилось сразу после установки, HAA может открыть страницу настройки уже в вашей домашней сети: найдите IP устройства в роутере или в журнале устройства и откройте **http://IP:4567**, затем нажмите Save.
• Устройства, прошитые готовым образом с вашим Wi-Fi, появляются в «Доме» сразу.
"""),
        HelpTopic(id: "images", icon: "internaldrive",
                  titleEN: "Ready images and backups", titleRU: "Готовые образы и бэкапы",
                  bodyEN: """
**Save image from board** reads the whole memory of a working device and saves two files:
• the raw copy in **Documents → Sonoff HomeKit Flasher → Backups**;
• a ready image in **Images**, with HomeKit identity and pairings removed, so every device flashed with it gets its own HomeKit ID.

**Keep my Wi-Fi and settings** — if on, the image keeps your Wi-Fi name, password and configuration: flashed devices join your network and appear in Home immediately. **Never share such a file** — it contains your Wi-Fi password. Turn it off to make an image that is safe to share.

**Write another file…** writes any .bin file to the board as it is (for example, a backup of the original firmware).

**Save original firmware for rollback** — makes a backup before flashing. It is off by default to save time.
""",
                  bodyRU: """
**«Сохранить образ с платы»** читает всю память работающего устройства и сохраняет два файла:
• сырую копию в **Документы → Sonoff HomeKit Flasher → Backups**;
• готовый образ в **Images** — без «личности» HomeKit и сопряжений, чтобы каждое прошитое им устройство получило свой HomeKit ID.

**«Оставить мой Wi-Fi и настройки»** — если включено, в образе остаются имя и пароль вашей сети и конфигурация: прошитые устройства сразу подключаются к сети и появляются в «Доме». **Никому не передавайте такой файл** — в нём пароль от Wi-Fi. Выключите галочку, чтобы получить образ, которым можно делиться.

**«Записать другой файл…»** записывает на плату любой .bin как есть (например, бэкап оригинальной прошивки).

**«Сохранить оригинальную прошивку»** делает копию перед прошивкой. По умолчанию выключено, чтобы не тратить время.
"""),
        HelpTopic(id: "troubleshoot", icon: "wrench.and.screwdriver",
                  titleEN: "Troubleshooting", titleRU: "Если что-то не так",
                  bodyEN: """
**The adapter port is not in the list**
• Press the refresh button next to the port list.
• Use a data USB cable — many cables only charge.
• CH340 adapters on older macOS may need a driver from the chip vendor.

**"Could not talk to the bootloader"**
• Swap the TX and RX wires.
• Make sure the adapter is set to 3.3 V and GND is connected.
• Enter flashing mode again: unplug USB, hold the button, plug in, release.
• Turn off **Fast mode** and try again.

**The device keeps rebooting on adapter power**
Wi-Fi needs more current than many adapters can give. Watch the **Device log**: repeating boot messages mean a weak power supply. Finish the setup on mains with the case closed.

**HAA does not appear in Home**
• Watch the **Device log** — it shows Wi-Fi connection and download progress.
• Check that your Wi-Fi is 2.4 GHz and the password is correct.
• See "Adding to Apple Home" for the setup page in your home network.

**macOS says the app cannot be opened**
The app is not signed by an Apple developer account. Right-click the app → **Open** → **Open**. Or run in Terminal:
xattr -dr com.apple.quarantine "/Applications/Sonoff HomeKit Flasher.app"
""",
                  bodyRU: """
**Порта адаптера нет в списке**
• Нажмите кнопку обновления рядом со списком портов.
• Используйте USB-кабель с передачей данных — многие кабели только для зарядки.
• Адаптерам на CH340 на старых macOS может понадобиться драйвер производителя чипа.

**«Не удалось связаться с загрузчиком»**
• Поменяйте местами провода TX и RX.
• Проверьте, что адаптер на 3.3 В и GND подключён.
• Заново войдите в режим прошивки: выньте USB, зажмите кнопку, вставьте, отпустите.
• Выключите **«Быстрый режим»** и попробуйте ещё раз.

**Устройство постоянно перезагружается от адаптера**
Wi-Fi потребляет больше тока, чем могут дать многие адаптеры. Смотрите **«Журнал устройства»**: повторяющиеся строки загрузки означают слабое питание. Закончите настройку от сети с закрытым корпусом.

**HAA не появляется в «Доме»**
• Смотрите **«Журнал устройства»** — там видно подключение к Wi-Fi и ход загрузки.
• Проверьте, что сеть 2.4 ГГц и пароль верный.
• Про страницу настройки в домашней сети — в разделе «Добавление в «Дом»».

**macOS пишет, что приложение нельзя открыть**
Приложение не подписано аккаунтом разработчика Apple. Правый клик по приложению → **Открыть** → **Открыть**. Или в Терминале:
xattr -dr com.apple.quarantine "/Applications/Sonoff HomeKit Flasher.app"
"""),
        HelpTopic(id: "about", icon: "info.circle",
                  titleEN: "About and licenses", titleRU: "О программе и лицензии",
                  bodyEN: """
**Sonoff HomeKit Flasher** is free and open source, licensed under **GPL-2.0**.

• The flasher stub is taken from **esptool** by Espressif (GPL-2.0).
• **HAA** (Home Accessory Architect) by José A. Jiménez Campos is downloaded from its official releases and is not distributed with this app.
• **Tasmota** (GPL-3.0) is downloaded from its official servers.

SONOFF is a trademark of ITEAD Intelligent Systems. HomeKit and Apple Home are trademarks of Apple Inc. This project is not affiliated with, endorsed or sponsored by ITEAD or Apple.

The app collects no data. Network access is used only to download firmware and to check for app updates on GitHub.
""",
                  bodyRU: """
**Sonoff HomeKit Flasher** — бесплатная программа с открытым кодом, лицензия **GPL-2.0**.

• Вспомогательный загрузчик взят из **esptool** компании Espressif (GPL-2.0).
• **HAA** (Home Accessory Architect, автор José A. Jiménez Campos) скачивается из официальных релизов и вместе с приложением не распространяется.
• **Tasmota** (GPL-3.0) скачивается с официальных серверов.

SONOFF — торговая марка ITEAD Intelligent Systems. HomeKit и Apple Home — торговые марки Apple Inc. Проект не связан с ITEAD и Apple и не одобрен ими.

Приложение не собирает никаких данных. Сеть используется только для скачивания прошивок и проверки обновлений приложения на GitHub.
""")
    ]
}
