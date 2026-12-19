<p align="center"><img src="docs/icono.png" width="128" alt=""></p>
<h1 align="center">MacAlarm</h1>
<p align="center">Una alarma para tu MacBook: si cierran la tapa o lo desenchufan, te avisa por Telegram.<br>
<a href="CHANGELOG.md">Cambios</a></p>
<p align="center"><b>Castellano</b> · <a href="README.eu.md">Euskara</a> · <a href="README.en.md">English</a></p>

## Descargas
| Archivo | Qué es |
|---|---|
| 💿 **[MacAlarm.dmg](../../releases/latest/download/MacAlarm.dmg)** | La app, lista para instalar |
| 📦 [Código fuente (zip)](../../archive/refs/heads/main.zip) | Todo el código de la app |
| 📦 [Código fuente (tar.gz)](../../archive/refs/heads/main.tar.gz) | Todo el código de la app |

<p align="center"><img src="docs/telegram-es.png" width="340" alt="Mensajes de MacAlarm en Telegram"></p>
<p align="center"><em>Recreación del chat con los mensajes y botones de la app.</em></p>

## Qué hace
- Vive en la barra de menús. La armas, bloqueas la pantalla y **vigila**: enchufado, el cargador; sin enchufar, la tapa.
- Si salta, te llega un **mensaje a Telegram** y, si quieres, suena una **sirena** a todo volumen.
- Se **desarma** al desbloquear la pantalla, o desde Telegram.
- Desde el chat también puedes armarla y hacer sonar una alarma de emergencia.
- Muestra «🟢 Conectado» con la hora: si deja de avanzar, el Mac ha perdido la conexión.
- En **euskera, castellano e inglés**.

<p align="center"><img src="docs/ajustes-es.png" width="420" alt="Ajustes"></p>

## Instalar
Necesita un **MacBook con Apple Silicon** y **macOS 15 o posterior**. Solo se ha probado en un MacBook Air M4.

1. Descarga [MacAlarm.dmg](../../releases/latest/download/MacAlarm.dmg) y arrastra MacAlarm a Aplicaciones.
2. La app no está notarizada por Apple, así que la primera vez macOS la bloquea. Ábrela, cierra el aviso y pulsa
   **Abrir igualmente** en Ajustes del Sistema → Privacidad y seguridad.
3. Sigue los pasos de **[Ayuda](Recursos/Ayuda-es.md)** (también en el menú de la app): una regla de `sudo` para que el
   Mac no se duerma con la tapa cerrada, y un bot de Telegram propio.

La regla de `sudo` solo permite `pmset disablesleep 0` y `pmset disablesleep 1`. Para quitarla:
`sudo rm /etc/sudoers.d/macalarm`.

## Antes de fiarte de ella
- **No lleves el Mac armado en una mochila o funda**: no se duerme, puede calentarse y gasta batería.
- No detecta que muevan el Mac, ni avisa si lo apagan a la fuerza o se queda sin batería.
- Sin red, el mensaje espera hasta que vuelva la conexión. Es una ayuda, no un seguro contra robos.

## Privacidad
El token del bot se guarda en el Llavero de macOS. La app solo se comunica con Telegram, con tu propio bot, y solo
obedece a tu chat privado. El registro queda en `~/Library/Application Support/MacAlarm`.

## Compilar
Con Xcode 16 o posterior:
```sh
swift test
./compilar.sh --sin-instalar   # deja la app en .build/MacAlarm.app
./compilar.sh                  # además, la instala en /Applications
```

## Licencia
[PolyForm Noncommercial 1.0.0](LICENSE): puedes usarla, estudiarla, modificarla y compartirla para fines **no
comerciales**. Para cualquier uso comercial hace falta permiso previo: pídelo abriendo una [incidencia](../../issues).
