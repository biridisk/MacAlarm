# MacAlarm laguntza

MacAlarm-ek zure Mac-a zaintzen du zu ez zauden bitartean. Alarma **armatuta** dagoela, norbaitek **pantaila ixten**
badu edo **kargagailua deskonektatzen** badu, mezu bat iristen zaizu Telegramera eta, aktibatuta baduzu, sirena batek
jotzen du bolumen osoan.

## Lehen aldiz erabili aurretik

**1. Mac-a esna mantentzeko baimena.** Pantaila itxita, Mac-a lokartuko litzateke, eta alarmak ezingo luke ez jo ez
abisatu. MacAlarm-ek hori eragozten du armatuta dagoen bitartean, eta horretarako behin bakarrik jartzen den
sistema-arau bat behar du. Ireki **Terminal** aplikazioa eta idatzi:

    sudo visudo -f /etc/sudoers.d/macalarm

Zure pasahitza eskatuko dizu. Sakatu `i`, itsatsi lerro hau (aldatu `erabiltzailea` zure erabiltzaile-izenera:
`whoami` komandoak esaten dizu):

    erabiltzailea ALL=(root) NOPASSWD: /usr/bin/pmset disablesleep 0, /usr/bin/pmset disablesleep 1

eta gorde: `Esc`, idatzi `:wq` eta sakatu Intro. «What now?» agertzen bada, lerroak errore bat du: sakatu `e`
zuzentzeko. Arauak hori bakarrik baimentzen du: Mac-a esna mantentzea edo zegoen bezala uztea.

**2. Telegrameko bota.** Telegramen, hitz egin **@BotFather**-ekin, idatzi `/newbot` eta jarraitu urratsei: azkenean
**token** bat emango dizu. Ondoren, bidali edozein mezu zure bot berriari. Zure **chat IDa** jakiteko, ireki
nabigatzailean `https://api.telegram.org/bot<TOKEN>/getUpdates` (zure tokenarekin) eta bilatu `"chat":{"id":…}`
atalean agertzen den zenbakia.

**3. MacAlarm ezarpenak.** **Ezarpenak → Telegram** atalean, idatzi tokena eta chat IDa eta sakatu **Gorde eta bidali
proba-mezua**: berehala iritsi behar zaizu. Tokena macOSeko Gako-katean gordetzen da, inoiz ez testu lauan. Lehen
aldian, macOSek galde dezake ea MacAlarm-ek Gako-katea erabil dezakeen: sakatu **Baimendu beti**.

MacAlarm berez irekitzen da saioa hastean; nahi ez baduzu, desaktibatu **Ezarpenak → Orokorra** atalean.

**Hizkuntza.** **Ezarpenak → Orokorra** atalean aukeratzen duzu app-aren hizkuntza: euskara, gaztelania edo ingelesa.
Berehala aldatzen ditu menua, ezarpenak, laguntza hau eta Telegrameko mezu berriak.

## Armatzea eta desarmatzea

- **Armatzea**: barrako menua (ezkutua) → **Armatu Alarma**, edo teklatu-lasterbidearekin, konfiguratu baduzu.
- **Desarmatzea**: **desblokeatu pantaila** (Touch ID edo pasahitza) eta berez desarmatzen da, baita alarmak jo badu
  ere. Menutik edo lasterbidetik ere egin daiteke, eta hor ere Touch ID edo pasahitza eskatzen du: horrela beste inork
  ezin du itzali. Mac-ean horrela identifikatzeak dena gelditzen du beti, baita larrialdi-alarma ere.
- Armatuta dagoen bitartean ezin da app-etik irten: lehenik desarmatu egin behar da. Ezta larrialdi-alarmak jotzen duen bitartean ere: lehenik isildu egin behar da.

Ikonoak egoera adierazten du: ezkutu hutsa = desarmatuta; giltzarrapoarekin = armatuta (edo zain); harridura-ikurrarekin
= **alarmak jo du**.

Armatzean, MacAlarm-ek egiaztatzen du Telegramera iristen dela. Konexiorik ez badago, hala ere armatu nahi duzun
galdetzen dizu: sirenak funtzionatuko du, baina mezua ez da aterako sarea itzuli arte.

## Zerk jotzen du alarma

**Korronteak agintzen du**, beti berdin eta ezer aukeratu gabe:

- **Entxufatuta**: kargagailua zaintzen du. **Deskonektatzen** denean jotzen du (Mac-etik edo hormatik). Pantailak berdin dio.
- **Entxufatu gabe**: pantaila zaintzen du. **Irekita egotetik itxita egotera** pasatzen denean jotzen du. Irekitzeak ez du jotzen.

Entxufatu aurretik arma dezakezu: entxufatu bezain laster
kargagailua zaintzen hasten da eta «🔌 Entxufatuta» iristen zaizu; zaintzen hasi aurretik entxufea kentzen badiozu, «🔌 Entxufea kenduta» eta
pantaila zaintzera itzultzen da. Alarmak jo eta **berriro entxufatzen** badute,
alarma isildu egiten da (pantaila ere itxi badute ere), «🔌 Berriz entxufatuta eta alarma isilarazita» iristen zaizu eta **armatuta
jarraitzen du**: berriro deskonektatzen badute, berriz jotzen du. Horrela, liburutegian norbaitek nahi gabe
deskonektatzen badu, entxufatzean isildu egiten da; eta entxufatuta dagoen bitartean, badakizu Mac-a hor dagoela.
Pantaila desblokeatuta edo Telegrametik bakarrik desarmatzen da.

Alarma jotzen ez badu ere, zaintzen ari den bitartean pantaila irekitzea edo ixtea Telegramera iristen zaizu
«ℹ️ Pantaila irekita» edo «ℹ️ Pantaila itxita» gisa, jakin dezazun bakarrik.

## Noiz zaintzen du: pantaila blokeatuta dagoenean bakarrik

Armatu ondoren **zain** geratzen da, eta pantaila blokeatzen duzunean hasten da zaintzen (⌃⌘Q edo pantaila itxita).
Desblokeatzean desarmatu egiten da; hurrengorako berriz armatu behar da.

Pantaila itzaltzean Mac-ak pasahitza **berehala** eskatzea behar du (Sistemaren ezarpenak → Blokeo-pantaila): bestela,
pantaila ixteak ez du pantaila blokeatzen eta alarma ez da zaintzen hasten.

**Mac-a pantaila itxita uztea.** Zuk zeuk arma dezakezu eta pantaila itxi: ixtean pantaila blokeatzen da eta alarma
zaintzen hasten da **pantaila itxita dagoela**. Hortik aurrera:

- **kargagailua deskonektatzeak** alarma jotzen du;
- kargagailurik gabe, **pantaila irekitzeak** ez du jotzen, baina **ireki eta berriz ixteak** bai.

**Kargagailurik gabe** itxita uzten baduzu, ezerk ez du abisatuko eramaten ari direla norbaitek ireki eta berriz itxi
arte. Itxita uzteko, utzi **entxufatuta**.

## Telegrametik armatzea eta desarmatzea

Zure botarekin duzun txataren azpian bi botoi daude beti: **Armatu Alarma** edo **Desarmatu Alarma** (baita zain dagoenean edo
alarmak jo duenean ere), eta beste bat, «Beti esna» aktibatuta dagoen erakusten duena («☀️ … BAI» / «🌙 … EZ»);
sakatzean aldatu egiten da. `/armar` edo `/desarmar` idaztea ere balio du. Desarmatzeak sirena gelditzen du eta «✅ Desarmatuta» iristen zaizu; balio du,
adibidez, Mac-a jaso eta deskonektatzeko alarmak jo gabe. Armatzen ari den edo «Beti esna» aldatzen ari den
bitartean «⏳ …» iristen zaizu, eta botoi hori desagertu egiten da amaitu arte. Aginduek botarekin duzun txat
pribatuan zuk idatzita bakarrik balio dute (Ezarpenetako chat IDa).

**Txata bera garbitzen da.** Idazten edo sakatzen duzuna ezabatu egiten da MacAlarm-ek irakurri bezain laster, eta
botaren mezuetatik azkena bakarrik geratzen da: alarmaren egoera, armatze honetan gertatutakoarekin (pantaila,
entxufea, abisuak…), «Beti esna»-rena eta, jotzen duen bitartean, larrialdiarena. Bidean doazen mezuak («⏳ Armatzen…»,
«Armatuta zegoen jada», ukituen kontaketa, erroreak) hurrengoarekin ezabatzen dira. Desarmatzean, armatze horretako
guztia ezabatzen da eta «✅ Desarmatuta» geratzen da. Telegramek ez du uzten duela 48 ordu baino gehiagoko mezuak
ezabatzen: horiek geratu egiten dira.

**¿Konexiorik al dago?** Armatuta dagoen bitartean, txatak «🟢 Konektatuta» erakusten du Mac-ak 10 segunduro
eguneratutako orduarekin batera. Orduak ez badu aurrera egiten, Mac-ak konexioa galdu duela esan nahi du: sarerik gabe
ezin bait du erortzearen abisurik eman. Desarmatzerakoan, mezua desagertzen da.

Agindu bat Mac-ak minutu bat baino lehen jasotzen badu bakarrik betetzen da. Lo edo konexiorik gabe bazegoen,
jasotzean «⚠️ Ez da egin …» erantzuten dizu, eta botoia berriro saka dezakezu.

**Larrialdi-alarma**: alarma armatuta dagoela, Desarmatu botoiaren gainean **🔴 Aktibatu larrialdi-alarma** agertzen
da. Sakatu 5 aldiz 10 segundotan (zenbat falta diren esaten dizu) eta «Sirena» soinuak jotzen du bolumen osoan, nahiz
eta Ezarpenetan sirena desaktibatuta egon edo beste soinu bat aukeratuta izan (ez da aldatzen). Telegrametik
desarmatzeak ez du gelditzen: 10 segundotan 2 aldiz sakatuz **🟢 Desaktibatu larrialdi-alarma** isiltzen da, edo
Mac-ean identifikatuz (pantaila Touch ID edo pasahitzarekin desblokeatuz, edo menuko edo lasterbideko
**Desarmatu…** erabiliz), horrek beti gelditzen baitu dena. Jotzen duen bitartean, Mac-a ez da lokartzen.

**Beti esna** (MacAlarm menua): desarmatuta, Mac-a lokartu egiten da pantaila ixtean, eta lo dagoen bitartean ez dio
Telegrami erantzuten. Etengailu hau piztuta, ez da inoiz lokartzen; beraz, botoiarekin arma dezakezu pantaila itxita
egon arren. Pantaila ixtean pantaila blokeatu egiten da hala ere, eta Telegrametik armatzean ere bai. App-a ixtean edo
berrabiaraztean itzaltzen da. Piztuta dagoen bitartean bateria gastatzen du: ez utzi horrela motxila baten barruan.

## Alarmak jotzen duenean

- **Telegram**: beti, kentzeko aukerarik gabe. Mezuak zer gertatu den (pantaila edo kargagailua) eta zer ordutan esaten du. Ondoren beste kausak ere jotzen badu, bigarren mezu bat iristen da.
- **Sirena** (aktibatuta badago): **Mac-aren bozgorailuetatik jotzen du bolumen maximoan**, nahiz eta Mac-a isilduta
  egon edo entzungailuak konektatuta izan, eta pantaila itxita egon arren. Desarmatu arte errepikatzen da.
  Ezarpenetan soinua aukera dezakezu.
- Sarerik ez badago, mezua ilaran itxaroten geratzen da eta sarea itzuli bezain laster bidaltzen da, nahiz eta
  dagoeneko desarmatu duzun. Armatzean, gainera, «🔒 Armatuta» iristen da (zer zaintzen duen) eta desarmatzean,
  «✅ Desarmatuta».

## Ohar garrantzitsuak

- **Ez eraman Mac-a armatuta motxila edo zorro baten barruan.** Armatuta ez da lokartzen, ezta pantaila itxita ere, eta
  itxita **berotu** egin daiteke eta bateria gastatu.
- Desarmatzean («Beti esna» piztuta ez badago) eta app-etik irtetean, Mac-a ohi bezala lokartzen da berriro. App-a armatuta dagoela bat-batean itxiko balitz,
  zaintza-prozesu txiki batek berak berrezarriko luke.

## MacAlarm-ek egin ezin duena

- Ez du detektatzen Mac-a mugitzen edo altxatzen dutenik (Mac hauek ez dute mugimendu-sentsore erabilgarririk).
- Ezin du eragotzi pizteko botoia 10 s inguru sakatuta itzaltzea: hardwarearen itzalaldi bat da.
  Aurretik pantaila itxi edo kargagailua deskonektatu badute, abisua aterata egongo da.
- Ez du abisatzen Mac-a indarrez itzaltzen badute (pizteko botoia sakatuta mantenduz) edo bateria agortzen bada.
- Ez du abisurik erakusten pantailan: abisua Telegrameko mezua eta sirena dira.

## Zerbaitek huts egiten badu

- **«Ezin da Mac-en atsedena desaktibatu»**: 1. urratseko araua falta da, edo errore bat du. Egiaztatu Terminalean
  `sudo -k; sudo -n /usr/bin/pmset disablesleep 0 && echo ok` aginduarekin: «ok» esan behar du pasahitzik eskatu gabe.
- **«Ezin da Telegramekin harremanetan jarri»**: berrikusi konexioa; sarea hotel edo kafetegi batekoa bada, ireki
  lehenago nabigatzailea haren baldintzak onartzeko.
- **«Telegramek 401 erantzun du» edo «404»**: tokena ez da zuzena. **«400: chat not found»**: chat IDa ez da zuzena,
  edo oraindik ez diozu zure botari idatzi.
- **Historia**: MacAlarm-ek armatze, alarma-jotze eta bidalketa bakoitza idazten du
  `~/Library/Application Support/MacAlarm/registro.jsonl` fitxategian.
