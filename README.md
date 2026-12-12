<p align="center"><img src="docs/icon.png" width="128" alt="Sonoff HomeKit Flasher icon"></p>

<h1 align="center">Sonoff HomeKit Flasher</h1>

<p align="center">
A free macOS app that flashes Sonoff smart switches with <b>HAA</b> (Apple HomeKit) or <b>Tasmota</b> —<br>
step by step, with wiring pictures, a built-in flasher and no command line.
</p>

<p align="center"><a href="#русский">Русская версия ниже</a></p>

<p align="center"><img src="docs/model.png" width="49%"> <img src="docs/wiring.png" width="49%"></p>

---

## Features

- **Step-by-step wizard**: model → firmware → wiring → board check → flash → add to Apple Home.
- **Built-in flasher** written in Swift. No Python, esptool or Homebrew needed.
- **Latest firmware downloaded automatically** for your chip (ESP8266, ESP8285, ESP32, ESP32-C3).
- **Board check** before writing anything: chip, MAC address, button and LED test.
- **Device log** over the serial wire: watch the firmware boot, connect to Wi-Fi and install.
- **Ready images**: save a configured device and flash identical ones in ~30 seconds. HomeKit identity is removed automatically, so every device gets its own.
- **QR code** for adding HAA devices to the Home app.
- **Wiring photos** for boards with confusing pinouts, and help for every step.
- Interface in 11 languages: English, 简体中文, हिन्दी, Español, العربية, Português, Русский, 日本語, Bahasa Indonesia, Français, Deutsch. Help is in English and Russian.

## Requirements

- macOS 13 Ventura or later (Apple Silicon or Intel).
- A Sonoff device with an ESP8266/ESP8285/ESP32/ESP32-C3 chip.
- A USB-TTL adapter with a **3.3 V** output (CP2102 recommended) and 4 wires.

## ⚠️ Safety

Never connect the device to mains while it is open or wired to the computer. Power the board only from the USB adapter set to 3.3 V. You use this software at your own risk; flashing third-party firmware voids the warranty.

## Install

1. Download `SonoffHomeKitFlasher-x.y.z.zip` from [Releases](../../releases) and unzip it.
2. Move **Sonoff HomeKit Flasher.app** to Applications.
3. The app is not signed with an Apple Developer ID, so the first time **right-click it → Open → Open**.
   Or run: `xattr -dr com.apple.quarantine "/Applications/Sonoff HomeKit Flasher.app"`

## Build from source

```bash
git clone https://github.com/popeye1970/SonoffHomeKitFlasher.git
cd SonoffHomeKitFlasher
./build.sh
```

Requires Xcode (or Xcode Command Line Tools). You can also open `Package.swift` in Xcode and press Run.

## Supported devices

Basic R1 / R2 / R2 V1.0 / R3 / R4, Mini, Mini R4, S20 / S26, TH10 / TH16, POW, SV, 4CH, and other ESP-based Sonoff devices via "Other / not sure". See the in-app help for details.

Have a board that is not covered or has a confusing pinout? [Share photos](../../issues/new?template=new_pinout.md) and it will get a wiring picture in the next version.

## Support

The app is free. If it saved you time, you can support its development:
[Ko-fi](https://ko-fi.com/xepcon) · [PayPal](https://paypal.me/VictorHeller)

HAA is developed for free by José A. Jiménez Campos — please consider [supporting him](https://github.com/RavenSystem/esp-homekit-devices) too.

## Credits and license

- Licensed under **GPL-2.0** (see [LICENSE](LICENSE)).
- The flasher stub comes from [esptool](https://github.com/espressif/esptool) by Espressif (GPL-2.0).
- [HAA — Home Accessory Architect](https://github.com/RavenSystem/esp-homekit-devices) and [Tasmota](https://tasmota.github.io) are downloaded from their official releases and are not distributed with this app.

SONOFF is a trademark of ITEAD Intelligent Systems. HomeKit and Apple Home are trademarks of Apple Inc. This project is not affiliated with, endorsed or sponsored by ITEAD or Apple. The app collects no data.

---

## Русский

**Sonoff HomeKit Flasher** — бесплатное приложение для macOS, которое прошивает выключатели Sonoff в **HAA** («Дом» Apple) или **Tasmota**: по шагам, с картинками распайки, встроенным прошивальщиком и без командной строки.

**Возможности:** мастер по шагам; встроенный прошивальщик без Python и esptool; автоматическая загрузка последней прошивки под чип; проверка платы перед записью; журнал устройства по проводу; готовые образы для быстрой прошивки одинаковых устройств (личность HomeKit удаляется автоматически); QR-код для «Дома»; фото распайки и справка на каждом шаге; интерфейс на 11 языках.

**Нужно:** macOS 13 или новее, Sonoff на ESP8266/ESP8285/ESP32/ESP32-C3, USB-TTL адаптер с выходом **3.3 В** (лучше CP2102) и 4 провода.

**⚠️ Безопасность:** никогда не подключайте устройство к сети, пока оно открыто или соединено с компьютером. Используете на свой риск.

**Установка:** скачайте архив из [Releases](../../releases), перенесите приложение в «Программы». Приложение не подписано, поэтому первый раз откройте его через **правый клик → Открыть → Открыть**.

**Поддержать:** программа бесплатная. Если она сэкономила вам время, можно поддержать разработку: [Ko-fi](https://ko-fi.com/xepcon) · [PayPal](https://paypal.me/VictorHeller). Автора HAA тоже стоит поддержать.
