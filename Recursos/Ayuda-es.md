# Ayuda de MacAlarm

MacAlarm vigila tu Mac mientras no estás. Con la alarma **armada**, si alguien **cierra la tapa** o **desenchufa el
cargador**, te llega un mensaje a Telegram y, si la tienes activada, suena una sirena a todo volumen.

## Antes de usarla por primera vez

**1. Permiso para mantener el Mac despierto.** Con la tapa cerrada el Mac se dormiría y la alarma no podría sonar
ni avisar. MacAlarm lo impide mientras está armada, y para eso necesita una regla de sistema que se pone una sola vez.
Abre la app **Terminal** y escribe:

    sudo visudo -f /etc/sudoers.d/macalarm

Te pedirá tu contraseña. Pulsa `i`, pega esta línea (cambia `usuario` por tu nombre de usuario: te lo dice `whoami`):

    usuario ALL=(root) NOPASSWD: /usr/bin/pmset disablesleep 0, /usr/bin/pmset disablesleep 1

y guarda: `Esc`, escribe `:wq` y pulsa Intro. Si aparece «What now?», la línea tiene un error: pulsa `e` para
corregirla. La regla solo permite eso: mantener el Mac despierto o dejarlo como estaba.

**2. Bot de Telegram.** En Telegram, habla con **@BotFather**, escribe `/newbot` y sigue los pasos: al final te da
un **token**. Después envía cualquier mensaje a tu bot nuevo. Para saber tu **chat ID**, abre en el navegador
`https://api.telegram.org/bot<TOKEN>/getUpdates` (con tu token) y busca el número que aparece en `"chat":{"id":…}`.

**3. Ajustes de MacAlarm.** En **Ajustes → Telegram**, escribe el token y el chat ID y pulsa **Guardar y enviar
mensaje de prueba**: te debe llegar al momento. El token se guarda en el Llavero de macOS, nunca en texto plano. La primera vez,
macOS puede preguntar si MacAlarm puede usar el Llavero: pulsa **Permitir siempre**.

MacAlarm se abre sola al iniciar sesión; si no lo quieres, desactívalo en **Ajustes → General**.

**Idioma.** En **Ajustes → General** eliges el idioma de la app: euskera, castellano o inglés. Cambia al momento el
menú, los ajustes, esta ayuda y los mensajes nuevos de Telegram.

## Armar y desarmar

- **Armar**: menú de la barra (el escudo) → **Armar Alarma**, o con el atajo de teclado si lo has configurado.
- **Desarmar**: **desbloquea la pantalla** (Touch ID o contraseña) y se desarma sola, también si ya ha saltado. Desde
  el menú o el atajo también se puede, y pide igualmente Touch ID o contraseña: así nadie más puede apagarla.
  Identificarte así en el Mac lo para siempre todo, también la alarma de emergencia.
- Mientras está armada no se puede salir de la app: primero hay que desarmarla. Tampoco mientras suena la alarma de emergencia: primero hay que callarla.

El icono indica el estado: escudo vacío = desarmada; con candado = armada (o en espera); con exclamación = **ha saltado**.

Al armar, MacAlarm comprueba que llega a Telegram. Si no hay conexión te pregunta si quieres armar igualmente: la
sirena funcionará, pero el mensaje no saldrá hasta que vuelva la red.

## Qué la hace saltar

**La corriente manda**, siempre igual y sin nada que elegir:

- **Enchufado**: vigila el cargador. Salta cuando se **desenchufa** (del Mac o de la pared). La tapa da igual.
- **Sin enchufar**: vigila la tapa. Salta cuando pasa de **abierta a cerrada**. Abrirla no la hace saltar.

Puedes armar antes de enchufar: en cuanto lo enchufas pasa a vigilar el adaptador y
te llega «🔌 Enchufado»; si lo desenchufas antes de que empiece a vigilar, «🔌 Desenchufado» y vuelve a vigilar la
pantalla. Si salta y lo **vuelven a enchufar**, la alarma se calla (aunque también hayan cerrado la
tapa), te llega «🔌 Vuelto a enchufar y alarma silenciada» y **sigue armada**: si lo desenchufan otra vez, vuelve a saltar. Así,
si alguien lo desenchufa por error en la biblioteca, al enchufarlo deja de sonar; y mientras esté enchufado, sabes
que el Mac sigue ahí. Solo se desarma desbloqueando la pantalla o desde Telegram.

Aunque no haga saltar la alarma, abrir o cerrar la tapa mientras vigila te llega a Telegram como «ℹ️ Pantalla abierta»
o «ℹ️ Pantalla cerrada», solo para que lo sepas.

## Cuándo vigila: solo con la pantalla bloqueada

Tras armar queda **en espera**, y empieza a vigilar cuando bloqueas la pantalla (⌃⌘Q o cerrando la tapa). Al
desbloquearla se desarma; para la próxima vez hay que volver a armar.

Necesita que el Mac pida la contraseña **inmediatamente** al apagarse la pantalla (Ajustes del Sistema → Pantalla
bloqueada): si no, cerrar la tapa no la bloquea y la alarma no empieza a vigilar.

**Dejar el Mac con la tapa cerrada.** Puedes armar y cerrar la tapa tú mismo:
al cerrarla se bloquea la pantalla y la alarma empieza a vigilar **con la tapa ya cerrada**. A partir de ahí:

- **desenchufar el cargador** la hace saltar;
- sin cargador, **abrir la tapa** no la hace saltar, pero **abrirla y volver a cerrarla** sí.

Si lo dejas cerrado **sin cargador**, nada avisará de que se lo llevan hasta que alguien lo abra y lo vuelva a cerrar.
Para dejarlo cerrado, déjalo **enchufado**.

## Armar y desarmar desde Telegram

Bajo el chat con tu bot hay siempre dos botones: **Armar Alarma** o **Desarmar Alarma** (también en espera o disparada), y otro
que muestra si «Siempre despierto» está activado («☀️ … SÍ» / «🌙 … NO»); al pulsarlo se cambia. También vale
escribir `/armar` o `/desarmar`. Desarmar para la sirena y te llega «✅ Desarmada»; sirve, por ejemplo,
para recoger el Mac y desenchufarlo sin que salte. Mientras arma o cambia «Siempre despierto» te llega «⏳ …» y ese
botón desaparece hasta que termina. Las órdenes solo valen escritas por ti en tu chat privado con el bot (el chat ID
de Ajustes).

**El chat se limpia solo.** Lo que escribes o pulsas se borra en cuanto MacAlarm lo lee, y del bot solo queda lo
último: el estado de la alarma con lo que ha pasado en este armado (tapa, enchufe, avisos…), el de «Siempre
despierto» y, mientras suena, el de la emergencia. Los mensajes de paso («⏳ armando…», «ya estaba armada», la cuenta
de toques, los errores) se borran con el siguiente. Al desarmar se borra todo lo del armado y queda «✅ desarmada».
Telegram no deja borrar mensajes de hace más de 48 horas: esos se quedan.

**¿Hay conexión?** Mientras está armada, el chat muestra «🟢 Conectado» con una hora que el Mac actualiza cada 10
segundos. Si la hora deja de avanzar, el Mac ha perdido la conexión: sin red no puede avisar de la caída. Al desarmar,
el mensaje desaparece.

Una orden solo se hace si el Mac la recibe en menos de un minuto. Si estaba dormido o sin conexión, al recibirla te
contesta «⚠️ No se ha hecho: …» y puedes volver a pulsar el botón.

**Alarma de emergencia**: con la alarma armada, encima de Desarmar aparece **🔴 Activar alarma de emergencia**. Púlsalo
5 veces en 10 segundos (te va diciendo cuántas faltan) y suena la sirena «Sirena» a todo volumen, aunque en Ajustes
la sirena esté desactivada o tengas otro sonido elegido (no se cambia). Desarmar desde Telegram no la para: se calla
pulsando 2 veces en 10 segundos **🟢 Desactivar alarma de emergencia**, o en el Mac identificándote (desbloqueando la
pantalla con Touch ID o contraseña, o con **Desarmar…** del menú o el atajo), que siempre lo para todo. Mientras
suena, el Mac no se duerme.

**Siempre despierto** (menú de MacAlarm): desarmado, el Mac se duerme al cerrar la tapa y mientras duerme no atiende
a Telegram. Con este interruptor encendido no se duerme nunca, así que puedes armarla con el botón aunque la tapa
esté cerrada. Al cerrar la tapa la pantalla se bloquea igual, y al armar desde Telegram también. Se apaga al cerrar la
app o al reiniciar. Mientras está encendido gasta batería: no lo dejes así dentro de una mochila.

## Cuando salta

- **Telegram**: siempre, sin opción de quitarlo. El mensaje dice qué ha pasado (tapa o adaptador) y a qué hora. Si después salta la otra causa, llega un segundo mensaje.
- **Sirena** (si está activada): suena **por los altavoces del Mac a volumen máximo**, aunque el Mac esté silenciado
  o tenga auriculares conectados, y aunque la tapa esté cerrada. Se repite hasta que desarmes. En Ajustes puedes
  elegir el sonido.
- Si no hay red, el mensaje espera en cola y se envía en cuanto vuelva, aunque ya hayas desarmado. Al armar llega
  además «🔒 Armada» (con lo que vigila) y al desarmar, «✅ Desarmada».

## Avisos importantes

- **No lleves el Mac armado dentro de una mochila o funda.** Armado no se duerme ni con la tapa cerrada, y encerrado
  puede **calentarse** y gastar la batería.
- Al desarmar (salvo con «Siempre despierto») y al salir de la app, el Mac vuelve a dormirse con normalidad. Si la app se cerrase de golpe estando
  armada, un pequeño proceso vigilante lo restaura solo.

## Lo que MacAlarm no puede hacer

- No detecta que muevan o levanten el Mac (estos Mac no tienen un sensor de movimiento utilizable).
- No puede impedir que lo apaguen manteniendo pulsado el botón de encendido unos 10 s: es un apagado del hardware.
  Si antes han cerrado la tapa o desenchufado el cargador, el aviso ya habrá salido.
- No avisa si apagan el Mac a la fuerza (botón de encendido mantenido) o si se agota la batería.
- No muestra avisos en la pantalla: el aviso es el mensaje de Telegram y la sirena.

## Si algo falla

- **«No se puede desactivar el reposo del Mac»**: falta la regla del paso 1, o tiene un error. Compruébala en
  Terminal con `sudo -k; sudo -n /usr/bin/pmset disablesleep 0 && echo ok`: debe decir «ok» sin pedir contraseña.
- **«No se puede contactar con Telegram»**: revisa la conexión; si la red es de hotel o cafetería, abre antes el
  navegador para aceptar sus condiciones.
- **«Telegram ha respondido 401» o «404»**: el token no es correcto. **«400: chat not found»**: el chat ID no es
  correcto, o aún no has escrito a tu bot.
- **Historial**: MacAlarm apunta cada armado, disparo y envío en
  `~/Library/Application Support/MacAlarm/registro.jsonl`.
