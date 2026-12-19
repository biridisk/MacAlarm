<p align="center"><img src="docs/icono.png" width="128" alt=""></p>
<h1 align="center">MacAlarm</h1>
<p align="center">An alarm for your MacBook: if someone closes the lid or unplugs it, you get a Telegram message.</p>
<p align="center"><a href="README.md">Castellano</a> · <a href="README.eu.md">Euskara</a> · <b>English</b></p>

## Downloads
| File | What it is |
|---|---|
| 💿 **[MacAlarm.dmg](../../releases/latest/download/MacAlarm.dmg)** | The app, ready to install |
| 📦 [Source code (zip)](../../archive/refs/heads/main.zip) | All the app's code |
| 📦 [Source code (tar.gz)](../../archive/refs/heads/main.tar.gz) | All the app's code |

<p align="center"><img src="docs/telegram-en.png" width="340" alt="MacAlarm messages in Telegram"></p>
<p align="center"><em>Recreation of the chat with the app's own messages and buttons.</em></p>

## What it does
- It lives in the menu bar. Arm it, lock the screen and it **watches**: the charger when plugged in, the lid when not.
- When triggered, you get a **Telegram message** and, if you want, a full-volume **siren**.
- It **disarms** when you unlock the screen, or from Telegram.
- From the chat you can also arm it and sound an emergency alarm.
- It shows "🟢 Connected" with the time: if it stops moving, the Mac has gone offline.
- Available in **Basque, Spanish and English**.

<p align="center"><img src="docs/ajustes-en.png" width="420" alt="Settings"></p>

## Install
Requires an **Apple Silicon MacBook** with **macOS 15 or later**. Only tested on an M4 MacBook Air.

1. Download [MacAlarm.dmg](../../releases/latest/download/MacAlarm.dmg) and drag MacAlarm to Applications.
2. The app is not notarized by Apple, so macOS blocks it the first time. Open it, dismiss the warning and click
   **Open Anyway** in System Settings → Privacy & Security.
3. Follow the steps in **[Help](Recursos/Ayuda-en.md)** (also in the app's menu): a `sudo` rule so the Mac stays awake
   with the lid closed, and your own Telegram bot.

The `sudo` rule only allows `pmset disablesleep 0` and `pmset disablesleep 1`. To remove it:
`sudo rm /etc/sudoers.d/macalarm`.

## Before you rely on it
- **Don't carry the Mac armed in a bag or sleeve**: it does not sleep, can overheat and drains the battery.
- It does not detect the Mac being moved, a forced shutdown or an empty battery.
- Without a network, the message waits until the connection is back. It helps, but it is not theft protection.

## Privacy
The bot token is stored in the macOS Keychain. The app only talks to Telegram, through your own bot, and only obeys your
private chat. Its log stays in `~/Library/Application Support/MacAlarm`.

## Build
With Xcode 16 or later:
```sh
swift test
./compilar.sh --sin-instalar   # leaves the app in .build/MacAlarm.app
./compilar.sh                  # also installs it in /Applications
```

## License
[PolyForm Noncommercial 1.0.0](LICENSE): you may use, study, modify and share it for **noncommercial** purposes.
Any commercial use requires prior permission: ask by opening an [issue](../../issues).
