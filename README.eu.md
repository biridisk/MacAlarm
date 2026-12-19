<p align="center"><img src="docs/icono.png" width="128" alt=""></p>
<h1 align="center">MacAlarm</h1>
<p align="center">Zure MacBook-erako alarma: pantaila ixten badute edo entxufea kentzen badiote, Telegram bidez abisatzen dizu.</p>
<p align="center"><a href="README.md">Castellano</a> · <b>Euskara</b> · <a href="README.en.md">English</a></p>

## Deskargak
| Fitxategia | Zer den |
|---|---|
| 💿 **[MacAlarm.dmg](../../releases/latest/download/MacAlarm.dmg)** | Aplikazioa, instalatzeko prest |
| 📦 [Iturburu-kodea (zip)](../../archive/refs/heads/main.zip) | Aplikazioaren kode osoa |
| 📦 [Iturburu-kodea (tar.gz)](../../archive/refs/heads/main.tar.gz) | Aplikazioaren kode osoa |

<p align="center"><img src="docs/telegram-eu.png" width="340" alt="MacAlarm-en mezuak Telegramen"></p>
<p align="center"><em>Txataren irudikapena, app-aren benetako mezu eta botoiekin.</em></p>

## Zer egiten du
- Menu-barran bizi da. Armatu, blokeatu pantaila eta **zaintzen** hasten da: entxufatuta, kargagailua; bestela, pantaila.
- Alarmak jotzen badu, **Telegram mezu bat** iristen zaizu eta, nahi baduzu, **sirena** batek jotzen du bolumen osoan.
- Pantaila desblokeatzean **desarmatzen** da, edo Telegrametik.
- Txatetik armatu ere egin dezakezu, eta larrialdi-alarma bat joarazi.
- «🟢 Konektatuta» erakusten du, orduarekin: ordua gelditzen bada, Mac-ak konexioa galdu du.
- **Euskaraz, gaztelaniaz eta ingelesez**.

<p align="center"><img src="docs/ajustes-eu.png" width="420" alt="Ezarpenak"></p>

## Instalatu
**Apple Silicon duen MacBook** bat eta **macOS 15 edo berriagoa** behar dira. MacBook Air M4 batean bakarrik probatu da.

1. Deskargatu [MacAlarm.dmg](../../releases/latest/download/MacAlarm.dmg) eta arrastatu MacAlarm Aplikazioak karpetara.
2. Applek ez du app-a notarizatu, eta macOSek blokeatu egiten du lehen aldian. Ireki, itxi abisua eta sakatu
   **Ireki hala ere** Sistemaren ezarpenak → Pribatutasuna eta segurtasuna atalean.
3. Jarraitu **[Laguntzako](Recursos/Ayuda-eu.md)** urratsei (app-aren menuan ere badago): `sudo` arau bat, Mac-a pantaila
   itxita lokartu ez dadin, eta zure Telegram bot bat.

`sudo` arauak `pmset disablesleep 0` eta `pmset disablesleep 1` baino ez ditu baimentzen. Kentzeko:
`sudo rm /etc/sudoers.d/macalarm`.

## Fidatu aurretik
- **Ez eraman Mac-a armatuta motxilan edo zorroan**: ez da lokartzen, berotu egin daiteke eta bateria gastatzen du.
- Ez du antzematen Mac-a mugitzen dutenik, eta ez du abisatzen indarrez itzaltzen badute edo bateria agortzen bada.
- Sarerik gabe, mezuak konexioa itzuli arte itxaroten du. Laguntza bat da, ez lapurreten aurkako bermea.

## Pribatutasuna
Bot-aren tokena macOSeko Gako-katean gordetzen da. App-a Telegramekin bakarrik komunikatzen da, zure bot-aren bidez, eta
zure txat pribatuari bakarrik egiten dio kasu. Erregistroa `~/Library/Application Support/MacAlarm` karpetan geratzen da.

## Konpilatu
Xcode 16 edo berriagoarekin:
```sh
swift test
./compilar.sh --sin-instalar   # app-a .build/MacAlarm.app-en uzten du
./compilar.sh                  # gainera, /Applications karpetan instalatzen du
```

## Lizentzia
[PolyForm Noncommercial 1.0.0](LICENSE): erabili, aztertu, aldatu eta parteka dezakezu, helburu **ez-komertzialekin**.
Erabilera komertzialerako aldez aurreko baimena behar da: eskatu [issue](../../issues) bat irekita.
