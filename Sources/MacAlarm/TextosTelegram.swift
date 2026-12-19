import Foundation

/// Los textos de los mensajes de Telegram, en el idioma de los Ajustes.
extension Telegram {
    // Todos con el mismo formato (`mensaje`): título con su emoji y el cuerpo sangrado bajo el texto del título.

    /// Sangría del cuerpo: un espacio largo y uno medio ocupan lo que «🔴 » en la letra de Telegram, así el cuerpo
    /// queda alineado con el texto del título.
    private static let sangria = "\u{2003}\u{2002}"

    /// Título y, si hay cuerpo, sus líneas; `junto` las pone justo debajo, sin línea en blanco. Todo va alineado con
    /// el texto del título: cada línea lleva la sangría, menos la primera del título (la del emoji). Una línea partida
    /// con `\n` queda así alineada con la de encima.
    private static func mensaje(_ titulo: String, _ cuerpo: [String] = [], junto: Bool = false) -> String {
        let lineas = (cuerpo.isEmpty || junto ? [] : [""]) + cuerpo.flatMap { $0.components(separatedBy: "\n") }
        let cabeza = titulo.components(separatedBy: "\n")
        return ([cabeza[0]] + (cabeza.dropFirst() + lineas).map { $0.isEmpty ? $0 : sangria + $0 }).joined(separator: "\n")
    }

    private static func hora(_ fecha: Date) -> String {
        fecha.formatted(date: .omitted, time: .shortened)
    }

    static func textoAviso(_ trigger: Trigger, fecha: Date = Date()) -> String {
        mensaje("🚨 \(trigger.descripcion.capitalizandoPrimera) (\(hora(fecha)))")
    }

    static func textoArmada(_ vigilancia: Vigilancia, fecha: Date = Date()) -> String {
        mensaje("🔒 " + L("Armada", eu: "Armatuta", en: "Armed") + " (\(hora(fecha)))", [vigilancia.activo.vigilando], junto: true)
    }

    /// `seDormira`: sin «Siempre despierto» y con la pantalla cerrada, el Mac se duerme al desarmar.
    static func textoDesarmada(seDormira: Bool, fecha: Date = Date()) -> String {
        mensaje("✅ " + L("Desarmada", eu: "Desarmatuta", en: "Disarmed") + " (\(hora(fecha)))", seDormira ? avisoDormirse : [])
    }

    /// Desarmada y sin «Siempre despierto».
    private static var avisoDormirse: [String] {
        [L("El Mac podría dormirse con la pantalla cerrada", eu: "Pantaila itxita egonik Mac-ak lo har dezake",
           en: "The Mac could sleep with the screen closed"),
         L("Mientras duerma podría no recibir órdenes", eu: "Lo bitartean baliteke agindurik ez jasotzea",
           en: "While asleep it could ignore commands")]
    }

    /// Se edita cada 10 s mientras está armada: si la hora deja de avanzar, el Mac ha perdido la conexión.
    static func textoConectado(fecha: Date = Date()) -> String {
        mensaje("🟢 " + L("Conectado", eu: "Konektatuta", en: "Connected") + " (\(fecha.formatted(date: .omitted, time: .standard)))")
    }

    static var textoArmando: String { mensaje("⏳ " + L("Armando…", eu: "Armatzen…", en: "Arming…")) }

    static func textoTapa(cerrada: Bool, fecha: Date = Date()) -> String {
        let titulo = cerrada ? L("Pantalla cerrada", eu: "Pantaila itxita", en: "Screen closed")
            : L("Pantalla abierta", eu: "Pantaila irekita", en: "Screen opened")
        return mensaje("ℹ️ \(titulo) (\(hora(fecha)))", [
            L("(No hace saltar la alarma)", eu: "(Ez du alarma abiarazten)", en: "(It doesn't trigger the alarm)"),
        ], junto: true)
    }

    static func textoCorriente(vigila: Trigger, silenciada: Bool) -> String {
        let titulo = switch (vigila, silenciada) {
        case (_, true): L("Vuelto a enchufar y alarma silenciada", eu: "Berriz entxufatuta eta alarma isilarazita",
                          en: "Plugged back in and alarm silenced")
        case (.adaptador, false): L("Enchufado", eu: "Entxufatuta", en: "Plugged in")
        case (.tapa, false): L("Desenchufado", eu: "Entxufea kenduta", en: "Unplugged")
        }
        return mensaje("🔌 " + titulo, [vigila.vigilando], junto: true)
    }

    /// Apagado, avisa de que el Mac podrá dormirse solo si está desarmada: armada no se duerme.
    static func textoDespierto(_ activo: Bool, armada: Bool) -> String {
        activo
            ? mensaje("☀️ " + L("«Siempre despierto» activado", eu: "«Beti esna» aktibatuta", en: "«Stay awake» is on"), [
                L("El Mac no se dormirá", eu: "Mac-a ez da lokartuko", en: "The Mac won't sleep"),
                L("Puedes armar con el botón,\nincluso con la pantalla cerrada",
                  eu: "Botoiarekin armatu dezakezu,\npantaila itxita egon arren",
                  en: "You can arm with the button,\neven with the screen closed"),
            ])
            : mensaje("🌙 " + L("«Siempre despierto» desactivado", eu: "«Beti esna» desaktibatuta", en: "«Stay awake» is off"), armada ? [] : [
                L("Cuidado: Alarma desarmada", eu: "Adi: Alarma desarmatuta", en: "Warning: Alarm disarmed"),
            ] + avisoDormirse)
    }

    static func textoCambiandoDespierto(_ activo: Bool) -> String {
        mensaje("⏳ " + (activo ? L("Activando «Siempre despierto»…", eu: "«Beti esna» aktibatzen…", en: "Turning on “Stay awake”…")
                               : L("Desactivando «Siempre despierto»…", eu: "«Beti esna» desaktibatzen…", en: "Turning off “Stay awake”…")))
    }

    static func textoEmergencia(activada: Bool) -> String {
        guard activada else {
            return mensaje("🟢 " + L("Alarma de emergencia desactivada", eu: "Larrialdi-alarma desaktibatuta", en: "Emergency alarm off"))
        }
        let boton = Orden.calmar.nombre(), toques = veces(Orden.calmar.toques)
        return mensaje("🚨 " + L("Alarma de emergencia sonando", eu: "Larrialdi-alarma jotzen", en: "Emergency alarm sounding"), [
            L("Pulsa \(toques) «\(boton)»\no identifícate en el Mac", eu: "Sakatu \(toques) «\(boton)»\nedo identifika zaitez Mac-en",
              en: "Press «\(boton)» \(toques)\nor identify yourself on the Mac"),
        ])
    }

    /// Cuenta atrás de un botón que pide varios toques.
    static func textoFaltanToques(_ orden: Orden, faltan: Int) -> String {
        let plazo = Int(Toques.plazo)
        return mensaje(orden.boton(), [L("Pulsa \(veces(faltan)) más en \(plazo)s", eu: "Sakatu \(veces(faltan)) gehiago \(plazo) segundotan",
                                         en: "Press \(veces(faltan)) more within \(plazo)s")])
    }

    static func textoTiempoAgotado(_ orden: Orden) -> String {
        mensaje("⏱️ " + L("Tiempo agotado", eu: "Denbora agortua", en: "Time's up"), [
            orden == .calmar
                ? L("No se ha desactivado la alarma de emergencia", eu: "Ez da larrialdi-alarma desaktibatu",
                    en: "The emergency alarm wasn't turned off")
                : L("No se ha activado la alarma de emergencia", eu: "Ez da larrialdi-alarma aktibatu",
                    en: "The emergency alarm wasn't turned on"),
        ], junto: true)
    }

    private static func veces(_ n: Int) -> String {
        n == 1 ? L("1 vez", eu: "1 aldiz", en: "once") : L("\(n) veces", eu: "\(n) aldiz", en: "\(n) times")
    }

    /// Contestación a una orden que no se hace, según su motivo y el estado de ahora.
    static func textoNoHecha(_ orden: Orden, _ motivo: EstadoChat.Motivo, _ estado: EstadoChat) -> String {
        switch (motivo, orden) {
        case (.ocupada, _):
            mensaje("ℹ️ " + L("Ocupada", eu: "Lanpetuta", en: "Busy"), [
                L("Hay algo a medias en el Mac", eu: "Zerbait dago erdixka Mac-en", en: "Something is in progress on the Mac"),
                L("Repite la orden en unos segundos", eu: "Errepikatu agindua segundo batzuk barru", en: "Repeat the command in a few seconds"),
            ])
        case (.noArmada, _):
            mensaje("ℹ️ " + L("La alarma de emergencia\nsolo se puede activar armada", eu: "Larrialdiko alarma\narmatuta bakarrik aktibatzen da",
                              en: "The emergency alarm\ncan only be turned on while armed"))
        case (.yaEsta, .armar): mensaje("ℹ️ " + L("Ya estaba armada", eu: "Armatuta zegoen jada", en: "It was already armed"))
        case (.yaEsta, .desarmar): mensaje("ℹ️ " + L("Ya estaba desarmada", eu: "Desarmatuta zegoen jada", en: "It was already disarmed"))
        case (.yaEsta, .despertar), (.yaEsta, .dormir): textoDespierto(estado.despierto, armada: estado.armada)
        case (.yaEsta, .emergencia), (.yaEsta, .calmar): textoEmergencia(activada: estado.emergencia)
        }
    }

    static func textoCaducado(_ pedido: Pedido) -> String {
        let enviada = hora(pedido.enviada)
        return mensaje("⚠️ " + L("No se ha hecho", eu: "Ez da egin", en: "Not done") + ": \(pedido.orden.boton())", [
            L("Enviada a las \(enviada)", eu: "Bidalita: \(enviada)", en: "Sent at \(enviada)"),
            L("No ha podido atenderla a tiempo", eu: "Ezin izan du garaiz egin", en: "It couldn't handle it in time"),
            L("Mac dormido, app cerrada o sin conexión", eu: "Mac-a lotan, app-a itxita edo konexiorik gabe", en: "Mac asleep, app closed or offline"),
            L("Puedes volver a pulsarlo", eu: "Berriro sakatu dezakezu", en: "You can press it again"),
        ])
    }

    static func textoNoArmada(_ error: Error) -> String {
        mensaje("⚠️ " + L("No se ha armado", eu: "Ez da armatu", en: "Not armed"), [error.localizedDescription])
    }

    static func textoNoDespierta(_ error: Error) -> String {
        mensaje("⚠️ " + L("No puede mantenerse despierto", eu: "Ezin da esna egon", en: "It can't stay awake"), [error.localizedDescription])
    }

    static func textoSinBloqueo(_ motivo: String?) -> String {
        mensaje("⚠️ " + L("Armada, pero la pantalla no se ha bloqueado", eu: "Armatuta, baina pantaila ez da blokeatu", en: "Armed, but the screen didn't lock"), [
            L("Todavía no vigila", eu: "Oraindik ez dago zaintzarik", en: "Not watching yet"),
            motivo ?? L("Comprueba que macOS pide\nla contraseña «inmediatamente»", eu: "Egiaztatu macOSek\npasahitza «berehala» eskatzen duela",
                        en: "Check that macOS requires\nthe password “immediately”"),
        ])
    }

    static func textoSirenaMal(_ fallo: String) -> String {
        mensaje("⚠️ " + L("La sirena no suena bien", eu: "Sirenak ez du ondo jotzen", en: "The siren isn't sounding properly"), [fallo])
    }

    static var textoPrueba: String {
        mensaje("🧪 " + L("Mensaje de prueba", eu: "Proba-mezua", en: "Test message"),
                [L("Si lo lees, los avisos llegarán aquí", eu: "Irakurtzen baduzu, abisuak zuzen iritsiko dira", en: "If you can read this, alerts will arrive here")])
    }
}
