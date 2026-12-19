import AppKit
import LocalAuthentication
import ServiceManagement

/// Une la máquina de estados (`Alarma?`) con el mundo: sensores, reposo, Telegram y sirena. Vive lo que la app.
@MainActor
final class Coordinador: ObservableObject {
    /// `nil`: desarmada.
    @Published private(set) var alarma: Alarma?
    /// Armando o desarmando (comprobaciones, Touch ID): el menú desactiva el botón mientras tanto.
    @Published private(set) var ocupado = false
    /// Problemas que el menú debe mostrar (sensores, reposo, Telegram, disco, sirena).
    @Published private(set) var problemas: [String] = []
    /// «Siempre despierto» (menú): el Mac no se duerme ni desarmado, para poder armar desde Telegram con la tapa
    /// cerrada. No se guarda: al abrir la app empieza apagado.
    @Published private(set) var mantenerDespierto = false
    /// Alarma de emergencia (Telegram): suena hasta que se calla con su botón, aunque se desarme.
    @Published private(set) var emergencia = false

    private var sensores: Sensores?
    /// Con la tapa cerrada nadie ve el menú: si la sirena de la alarma falla, se avisa por Telegram.
    private lazy var sirena = Sirena { [weak self] fallo in
        guard let self, sonidoPedido != nil else { return }
        encolar(Telegram.textoSirenaMal(fallo), .evento(.armado))
    }
    private let despierto = Despierto()
    private let escucha = EscuchaTelegram()
    /// Orden de Telegram que se está haciendo (ver `EstadoChat.enCurso`).
    private var enCurso: Orden?
    private var toques = Toques()
    /// Avisa «Tiempo agotado» cuando vence el plazo de los toques; cada toque la sustituye.
    private var retiradaToques: Task<Void, Never>?
    /// Sonido que suena porque lo pide la alarma o la emergencia; `nil` si ninguna. Solo lo escribe `ajustarSirena`.
    private var sonidoPedido: String?
    /// Prueba de sonido de Ajustes en curso; `ajustarSirena` la cancela si la alarma o la emergencia piden sirena.
    private var prueba: Task<Void, Never>?
    /// Último estado de la pantalla leído por `sondearPantalla`, para ver cuándo se desbloquea.
    private var pantallaBloqueada = Sensores.pantallaBloqueada() ?? false
    private let archivoCola: URL
    /// Se crea al primer uso para que su envío pueda leer `botones` en el momento de enviar. Su cierre retiene
    /// `self` (ciclo Coordinador → cola → cierre): da igual, los dos viven lo que la app.
    private lazy var cola = ColaTelegram(archivo: archivoCola, enviar: { texto, vida in
        let botones = await self.botones
        return try await Telegram.enviar(texto, botones: botones, mudo: vida.tema == .conexion, con: Ajustes.credenciales())
    }, borrar: { ids in
        try await Telegram.borrar(ids, con: Ajustes.credenciales())
    })
    /// Problemas fijos del arranque; los demás se recalculan cada pocos segundos.
    private var problemasArranque: [Fallo] = []
    private var falloPantalla: Fallo?
    /// Se calcula una vez al armar; el menú lo muestra mientras la alarma está en espera.
    private var falloBloqueo: Fallo?
    /// Si la última actualización de «Conectado» falló; solo para apuntar en el registro cuándo se pierde y se recupera.
    private var sinConexion = false

    init() {
        Ajustes.registrarValoresPorDefecto()
        var carpeta = FileManager.default.temporaryDirectory
        var falloCarpeta: Fallo?
        do {
            carpeta = try Datos.carpeta()
        } catch {
            falloCarpeta = Fallo(L("No se puede usar la carpeta de datos (\(error.localizedDescription)): la cola de Telegram no sobrevivirá a un reinicio.", eu: "Ezin da datu-karpeta (\(error.localizedDescription)) erabili: Telegram-en ilarak ez du bizirik iraungo berrabiarazte batetik.",
                             en: "Can't use the data folder (\(error.localizedDescription)): the Telegram queue won't survive a restart."))
        }
        archivoCola = carpeta.appendingPathComponent("cola.json")
        if let falloCarpeta { problemasArranque.append(falloCarpeta) }
        do {
            sensores = try Sensores(alEvento: { [weak self] evento in self?.aplicar(evento) },
                                    alAvisoPantalla: { [weak self] in self?.sondearPantalla() })
        } catch {
            problemasArranque.append(Fallo(error.localizedDescription))
        }
        if !Ajustes.inicioConfigurado {
            // Por defecto arranca al iniciar sesión; se puede quitar en Ajustes → General.
            do {
                try SMAppService.mainApp.register()
                Ajustes.inicioConfigurado = true
            } catch {
                problemasArranque.append(Fallo(L("No se ha podido activar el arranque al iniciar sesión: \(error.localizedDescription)", eu: "Ezin izan da abiaraztea aktibatu saioa hastean: \(error.localizedDescription)",
                                           en: "Couldn't turn on opening at login: \(error.localizedDescription)")))
            }
        }
        Registro.apuntar("inicio")
        Task { await cola.reanudar() }
        escucha.empezar { [weak self] pedido in self?.atender(pedido) }
        Task {  // vive lo que la app, como el Coordinador
            while true {
                sondearPantalla()
                await revisarProblemas()
                try? await Task.sleep(for: .seconds(2))
            }
        }
        Task {  // vive lo que la app; solo trabaja armada
            while true {
                try? await Task.sleep(for: .seconds(10))
                if alarma != nil { await actualizarConexion() }
            }
        }
    }

    // MARK: Menú y atajo

    /// Atajo de teclado: arma si está desarmada; si no, desarma.
    func alternar() {
        if activa { desarmar() } else { armar() }
    }

    /// Armada o con la emergencia sonando: lo que para identificarse en el Mac (`alIdentificarse`).
    var activa: Bool { alarma != nil || emergencia }

    func armar() {
        guard alarma == nil else { return }
        conOcupado { await self.armarComprobando() }
    }

    private func armarComprobando() async {
        // Primera comprobación, para no hacer esperar si ya se sabe que no se puede armar.
        do { _ = try planear() } catch { return await Dialogo.avisar(Self.noSePuedeArmar, error.localizedDescription) }
        let credenciales: Credenciales
        do {
            credenciales = try Ajustes.credenciales()
        } catch {
            return await Dialogo.avisar(L("Telegram no está configurado", eu: "Telegram ez dago konfiguratuta", en: "Telegram isn't set up"), error.localizedDescription)
        }
        do {
            try await Telegram.comprobar(credenciales)
        } catch {
            guard await Dialogo.confirmar(
                L("No se puede contactar con Telegram", eu: "Ezin da Telegramekin harremanetan jarri", en: "Can't reach Telegram"),
                error.localizedDescription + "\n\n"
                    + L("El aviso no saldrá hasta que haya conexión (la sirena sí funciona). ¿Armar igualmente?", eu: "Abisua ez da aterako konexioa egon arte (sirenak bai funtzionatzen du). Armatu hala ere?",
                        en: "The alert won't go out until there's a connection (the siren does work). Arm anyway?"),
                boton: L("Armar igualmente", eu: "Armatu hala ere", en: "Arm anyway")) else { return }
        }
        if !Ajustes.avisoMochilaVisto {
            await Dialogo.avisar(
                L("Antes de nada", eu: "Ezer baino lehen", en: "Before you start"),
                L("No lleves el Mac armado dentro de una mochila o funda: armado no se duerme ni con la tapa cerrada y puede calentarse y gastar la batería.", eu: "Ez eraman Mac armaturik motxila edo zorro baten barruan: armatua ez da lokartzen, ezta pantaila itxita ere, eta berotu egin daiteke eta bateria gastatu.",
                  en: "Don't carry the Mac armed inside a backpack or sleeve: when armed it doesn't sleep even with the lid closed, and it can overheat and drain the battery."))
            Ajustes.avisoMochilaVisto = true
        }
        do { try await armarYa() } catch { await Dialogo.avisar(Self.noSePuedeArmar, error.localizedDescription) }
    }

    private static var noSePuedeArmar: String { L("No se puede armar", eu: "Ezin da armatu", en: "Can't arm") }

    /// Menú y atajo: con Touch ID o contraseña, desarma y calla la emergencia (`alIdentificarse`).
    func desarmar() {
        guard activa else { return }
        conOcupado {
            guard await Self.autenticar() else { return }
            self.alIdentificarse()
        }
    }

    /// Identificarse en el Mac (Touch ID o contraseña, al desbloquear la pantalla o desde el menú o el atajo) lo para
    /// todo: desarma y calla la emergencia. Desde Telegram, Desarmar no calla la emergencia: solo su botón.
    private func alIdentificarse() {
        aplicar(.desarmar)
        if emergencia { fijarEmergencia(false) }
    }

    /// Pide Touch ID o contraseña para desarmar; si no sale bien lo apunta y, salvo que se cancele, lo dice en un diálogo.
    private static func autenticar() async -> Bool {
        do {
            try await LAContext().evaluatePolicy(.deviceOwnerAuthentication,
                                                 localizedReason: L("desarmar la alarma", eu: "alarma desarmatzea", en: "disarm the alarm"))
            return true
        } catch {
            Registro.apuntar("desarmar_denegado", error.localizedDescription)
            let cancelado = [LAError.userCancel, .systemCancel, .appCancel].contains((error as? LAError)?.code)
            if !cancelado {
                await Dialogo.avisar(L("No se ha podido desarmar la alarma", eu: "Ezin izan da alarma desarmatu", en: "Couldn't disarm the alarm"),
                                     error.localizedDescription)
            }
            return false
        }
    }

    /// Interruptor del menú.
    func cambiarMantenerDespierto(_ activo: Bool) {
        conOcupado {
            do {
                try await self.fijarMantenerDespierto(activo)
            } catch {
                await Dialogo.avisar(L("No se puede mantener despierto", eu: "Ezin da esna mantendu", en: "Can't keep it awake"), error.localizedDescription)
            }
        }
    }

    /// Botón de Ajustes: 2 s del sonido elegido, a todo volumen, solo con la alarma desarmada.
    func probarSirena() {
        guard alarma == nil, !ocupado, !sirena.sonando else { return }
        sirena.iniciar(sonido: Ajustes.sonido)
        prueba = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            sirena.parar()
        }
    }

    /// Por qué no se puede salir ahora; `nil` si se puede. Lo comparten el menú y ⌘Q.
    var motivoSinSalida: String? {
        if alarma != nil {
            return L("MacAlarm está armada: desármala antes de salir.", eu: "MacAlarm armatuta dago: desarmala irten aurretik.", en: "MacAlarm is armed: disarm it before quitting.")
        }
        if emergencia {
            return L("Suena la alarma de emergencia: cállala (Desarmar del menú o su botón de Telegram) antes de salir.", eu: "Larrialdi-alarma jotzen ari da: isildu (Desarmatu menutik edo Telegrameko bere botoitik) irten aurretik.",
                     en: "The emergency alarm is sounding: silence it (Disarm in the menu or its Telegram button) before quitting.")
        }
        return nil
    }

    /// Hace `trabajo` con `ocupado` activo, para que no se crucen dos cambios; si ya hay uno a medias, no hace nada
    /// y devuelve `false`. El trabajo empieza en el siguiente turno del hilo principal.
    @discardableResult
    private func conOcupado(_ trabajo: @escaping @MainActor () async -> Void) -> Bool {
        guard !ocupado else { return false }
        ocupado = true
        Task {
            defer { ocupado = false }
            await trabajo()
        }
        return true
    }

    // MARK: Órdenes de Telegram

    /// Una orden del chat: si ha llegado a tiempo, qué hacer lo decide `EstadoChat.respuesta`.
    private func atender(_ pedido: Pedido) {
        let orden = pedido.orden
        Registro.apuntar("\(orden.rawValue)_telegram")
        guard !pedido.caducado(en: Date()) else { return encolar(Telegram.textoCaducado(pedido), .temporal) }
        let estado = estadoChat
        switch estado.respuesta(a: orden) {
        case .contestar(let motivo):
            encolar(Telegram.textoNoHecha(orden, motivo, estado), .temporal)
        case .hacer:
            hacer(pedido)
        }
    }

    /// Una orden que toca ahora.
    private func hacer(_ pedido: Pedido) {
        let orden = pedido.orden
        switch orden {
        case .desarmar:
            aplicar(.desarmar)
        case .armar:
            hacerDesdeTelegram(orden, aviso: Telegram.textoArmando) { await self.armarDesdeTelegram() }
        case .despertar, .dormir:
            let activo = orden == .despertar
            hacerDesdeTelegram(orden, aviso: Telegram.textoCambiandoDespierto(activo)) {
                do {
                    try await self.fijarMantenerDespierto(activo)
                } catch {
                    self.encolar(Telegram.textoNoDespierta(error), .temporal)
                }
            }
        case .emergencia, .calmar:
            let faltan = toques.tocar(orden, en: pedido.enviada)
            retiradaToques?.cancel()
            guard faltan == 0 else {
                encolar(Telegram.textoFaltanToques(orden, faltan: faltan), .temporal)
                // Acabado el plazo sin completarlos, el «pulsa N veces más» ya no vale: lo sustituye «Tiempo agotado»
                // (borrarlo sin más se llevaría los botones, que van con el último mensaje). Lo que queda se mide en
                // hora de Telegram, la de los toques, y se espera desde ahora.
                let queda = toques.vence.map { $0.timeIntervalSince(pedido.enviada) } ?? 0
                retiradaToques = Task {
                    // Otro toque la cancela, también si llega con la espera ya acabada y esto aún sin correr.
                    do { try await Task.sleep(for: .seconds(queda)) } catch { return }
                    guard !Task.isCancelled else { return }
                    // Si mientras tanto ya está como pedían los toques (p. ej. callada en el Mac), no hay nada que decir.
                    guard emergencia != (orden == .emergencia) else { return }
                    encolar(Telegram.textoTiempoAgotado(orden), .temporal)
                }
                return
            }
            fijarEmergencia(orden == .emergencia)
        }
    }

    /// Con `ocupado`, envía `aviso` sin el botón de `orden` y hace `trabajo`; el botón vuelve con el siguiente mensaje.
    private func hacerDesdeTelegram(_ orden: Orden, aviso: String, _ trabajo: @escaping @MainActor () async -> Void) {
        let aceptado = conOcupado {
            defer { self.enCurso = nil }
            await trabajo()
        }
        guard aceptado else { return }
        enCurso = orden  // ya, antes de que empiece el trabajo: si no espera nada, acabaría antes de fijarse
        encolar(aviso, .temporal)
    }

    /// La emergencia suena con «Sirena» hasta que se calla con su botón, aunque se desarme; mientras, el Mac no duerme.
    private func fijarEmergencia(_ activa: Bool) {
        emergencia = activa
        Registro.apuntar(activa ? "emergencia_si" : "emergencia_no")
        ajustarSirena()
        encolar(Telegram.textoEmergencia(activada: activa), activa ? .estado(.emergencia) : .cierre(.emergencia))
        dormirSiSobra()
    }

    /// Arma y bloquea la pantalla al terminar, para que quien esté delante no pueda usar el Mac.
    private func armarDesdeTelegram() async {
        do {
            try await armarYa()
        } catch {
            return encolar(Telegram.textoNoArmada(error), .temporal)
        }
        guard !pantallaBloqueada else { return }  // `armarYa` acaba de leerla
        await bloquearPantalla()
        try? await Task.sleep(for: .seconds(2))
        sondearPantalla()  // el aviso de bloqueo puede haber llegado antes de que la sesión lo reflejara
        if alarma?.fase == .pendiente {
            encolar(Telegram.textoSinBloqueo(falloPantalla?.mensaje), .evento(.armado))
        }
    }

    // MARK: Armar

    private func planear() throws -> Vigilancia {
        guard sensores != nil else {
            throw Fallo(L("La vigilancia de tapa y adaptador no ha arrancado. Cierra y vuelve a abrir MacAlarm.", eu: "Pantailaren eta kargagailuaren zaintza ez da abiatu. Itxi eta ireki berriro MacAlarm.",
                                  en: "Lid and charger monitoring hasn't started. Quit and reopen MacAlarm."))
        }
        return Vigilancia(sirena: Ajustes.sirena, enchufado: Sensores.estaEnchufado() ?? false)  // si no se sabe, la tapa
    }

    /// Despierta el Mac (si no lo estaba) y arma; las comprobaciones previas son de quien llama (desde el menú,
    /// `armarComprobando`; desde Telegram, ninguna: si no se puede, se contesta por allí).
    private func armarYa() async throws {
        try await despierto.encender()
        // Se planea tras la espera (Telegram, avisos, `pmset`), con la corriente de ahora: lo que cambie mientras
        // llega con la alarma desarmada y se ignora. De aquí a `aplicar` no hay esperas, así que no se cuela nada.
        let vigilancia: Vigilancia
        do {
            vigilancia = try planear()
        } catch {
            dormirSiSobra()
            throw error
        }
        sondearPantalla()  // al día antes de armar: un desbloqueo de hace un momento no desarma la alarma nueva
        aplicar(.armar(vigilancia))
        encolar(Telegram.textoArmada(vigilancia), .estado(.armado))
        encolar(Telegram.textoConectado(), .estado(.conexion))
        sinConexion = false
        falloBloqueo = nil
        Task { falloBloqueo = await Self.consultarBloqueo() }  // aparte: si `sysadminctl` se colgara, no deja ocupada la app
        // Si ya estaba bloqueada (o se bloqueó mientras se armaba), vigila desde ya y no dentro de hasta 2 s.
        if pantallaBloqueada { aplicar(.bloqueo) }
        Registro.apuntar("armada", "enchufado: \(vigilancia.enchufado)")
    }

    // MARK: Máquina de estados y efectos

    private func aplicar(_ evento: Evento) {
        // Con `disablesleep` activo macOS no bloquea al cerrar la tapa: lo hace la app, en cualquier
        // estado. Armada ya está bloqueada y apagar la pantalla no cambia nada. Después de aplicar el evento: el
        // bloqueo que provoca no puede adelantarse al cierre de la tapa y convertirlo en un disparo.
        defer { if evento == .disparo(.tapa), despierto.activo { Task { await bloquearPantalla() } } }
        let efectos = alarma.aplicar(evento)
        ajustarSirena()
        for efecto in efectos {
            switch efecto {
            case .informarTapa(let cerrada):
                Registro.apuntar("tapa", cerrada ? "cerrada" : "abierta")
                encolar(Telegram.textoTapa(cerrada: cerrada), .evento(.armado))
            case .avisarCorriente(let vigila, let silenciada):
                Registro.apuntar("corriente", vigila.rawValue + (silenciada ? ", silenciada" : ""))
                encolar(Telegram.textoCorriente(vigila: vigila, silenciada: silenciada), .evento(.armado))
            case .avisar(let trigger):
                Registro.apuntar("disparo", trigger.rawValue)
                encolar(Telegram.textoAviso(trigger), .evento(.armado))
            case .finVigilancia:
                Registro.apuntar("desarmada")
                dormirSiSobra()
                let seDormira = !despierto.activo && sensores?.tapaCerrada == true
                encolar(Telegram.textoDesarmada(seDormira: seDormira), .estado(.armado))
            }
        }
    }

    /// Hace sonar lo que piden la emergencia («Sirena», aunque en Ajustes esté desactivada u otro sonido) o la alarma
    /// disparada (el de Ajustes), o nada. Solo actúa si cambia: así la prueba de sonido de Ajustes no se corta.
    private func ajustarSirena() {
        let pedido = emergencia ? Sirena.sonidoSirena : alarma?.pideSirena == true ? Ajustes.sonido : nil
        guard pedido != sonidoPedido else { return }
        sonidoPedido = pedido
        prueba?.cancel()
        prueba = nil
        sirena.parar()
        if let pedido { sirena.iniciar(sonido: pedido) }
    }

    private var estadoChat: EstadoChat {
        EstadoChat(armada: alarma != nil, emergencia: emergencia, despierto: mantenerDespierto, ocupado: ocupado,
                   enCurso: enCurso)
    }

    /// Botones que deben quedar bajo el chat de Telegram ahora mismo.
    var botones: [Orden] { estadoChat.botones }

    /// Encola un mensaje de Telegram; sus botones se calculan al enviarlo y su `vida` decide qué borra y cuándo se borra.
    private func encolar(_ texto: String, _ vida: Vida) {
        Task { await cola.encolar(texto, vida) }
    }

    /// Botón de Ajustes: envía ya, sin cola, para decir si ha salido; como temporal, lo borra el siguiente mensaje.
    func probarTelegram() async throws {
        let enviado = try await Telegram.enviar(Telegram.textoPrueba, botones: botones, con: Ajustes.credenciales())
        await cola.anotar(enviado, .temporal)
    }

    /// Armada, cada 10 s: pone la hora de ahora en «🟢 Conectado», y esa edición es la prueba de que hay comunicación.
    /// Si no llega, la hora deja de avanzar: sin red no se puede avisar de la caída. Si no se puede editar
    /// pero Telegram responde, lo que falla es el mensaje (borrado a mano, otro chat en Ajustes, id ilegible): se envía
    /// uno nuevo, salvo que ya haya uno en la cola.
    private func actualizarConexion() async {
        do {
            let credenciales = try Ajustes.credenciales()
            do {
                let enChat = await cola.visibles.last { $0.tema == .conexion && $0.chat == credenciales.chat }
                guard let enChat else { throw Fallo("sin «Conectado» en el chat") }
                try await Telegram.editar(enChat.id, Telegram.textoConectado(), con: credenciales)
            } catch {
                try await Telegram.comprobar(credenciales)
                let enCola = await cola.pendientes.contains { $0.vida.tema == .conexion }
                if !enCola, alarma != nil {
                    Registro.apuntar("conexion_mensaje_nuevo", error.localizedDescription)
                    encolar(Telegram.textoConectado(), .estado(.conexion))
                }
            }
            if sinConexion { Registro.apuntar("conexion_recuperada") }
            sinConexion = false
        } catch {
            guard alarma != nil else { return }  // desarmada mientras tanto: el mensaje ya se ha borrado
            if !sinConexion { Registro.apuntar("conexion_perdida", error.localizedDescription) }
            sinConexion = true
        }
    }

    /// Fuera del hilo principal, como todo `pmset`: su espera haría girar el run loop y entrarían eventos a medias.
    private func bloquearPantalla() async {
        do {
            try await Task.detached { try Reposo.apagarPantalla() }.value
            falloPantalla = nil
        } catch {
            falloPantalla = Fallo(error.localizedDescription + " "
                + L("Al cerrar la tapa la pantalla no se bloquea.", eu: "Pantaila ixtean pantaila ez da blokeatzen.", en: "Closing the lid won't lock the screen."))
            Registro.apuntar("pantalla_no_apagada", error.localizedDescription)
        }
    }

    // MARK: Despierto (reposo y vigía)

    /// Al salir de la app: que el Mac pueda volver a dormirse aunque el vigía no llegue a restaurarlo.
    func alSalir() {
        despierto.apagarAlSalir()
    }

    /// Encender «Siempre despierto» pide Telegram configurado: sin él no sirve de nada.
    private func fijarMantenerDespierto(_ activo: Bool) async throws {
        if activo {
            _ = try Ajustes.credenciales()
            try await despierto.encender()
        }
        mantenerDespierto = activo
        encolar(Telegram.textoDespierto(activo, armada: alarma != nil), .estado(.despierto))
        Registro.apuntar(activo ? "despierto_si" : "despierto_no")
        dormirSiSobra()
    }

    /// Deshace `despierto.encender()` si ya no hace falta: desarmada, sin «Siempre despierto» y sin emergencia (con la
    /// tapa cerrada el Mac se dormiría y la callaría).
    private func dormirSiSobra() {
        guard alarma == nil, !mantenerDespierto, !emergencia else { return }
        despierto.apagar()
    }

    /// En espera, por qué puede que la pantalla no llegue a bloquearse; `nil` si macOS pide la contraseña al momento.
    /// Fuera del hilo principal, como `pmset`.
    private static func consultarBloqueo() async -> Fallo? {
        do {
            let inmediato = try await Task.detached { try Reposo.bloqueoInmediato() }.value
            return inmediato ? nil : Fallo(L(
                "macOS no pide la contraseña «inmediatamente» al bloquear: la alarma no vigilará hasta que la pantalla quede bloqueada. Cámbialo en Ajustes del Sistema → Pantalla de bloqueo.",
                eu: "macOSek ez du pasahitza «berehala» eskatzen blokeatzean: alarmak ez du zainduko pantaila blokeatu arte. Aldatu Sistemaren ezarpenak atalean → Blokeo-pantaila.",
                en: "macOS doesn't require the password “immediately” when locking: the alarm won't watch until the screen is locked. Change it in System Settings → Lock Screen."))
        } catch {
            return Fallo(error.localizedDescription)
        }
    }

    /// El estado real de la pantalla manda, no los avisos de macOS (los puede publicar cualquiera y, con Touch ID,
    /// llegan antes de que la sesión cambie): se lee con cada aviso y cada 2 s. Bloqueada, la alarma en espera empieza
    /// a vigilar; pasar de bloqueada a desbloqueada es identificarse. En espera no hay ese paso (aún no se ha visto
    /// bloqueada), así que desbloqueada no desarma.
    private func sondearPantalla() {
        guard let bloqueada = Sensores.pantallaBloqueada() else { return }  // ilegible: se queda como estaba
        let desbloqueada = pantallaBloqueada && !bloqueada
        pantallaBloqueada = bloqueada
        if bloqueada { aplicar(.bloqueo) }
        if desbloqueada { alIdentificarse() }
    }

    /// Cada 2 s: junta el `fallo` de cada pieza para el menú.
    private func revisarProblemas() async {
        var fallos = problemasArranque + [despierto.fallo, escucha.fallo, falloPantalla].compactMap { $0 }
        fallos += [await cola.falloDisco, Registro.ultimoFallo].compactMap { $0 }
        if alarma?.fase == .pendiente, let falloBloqueo { fallos.append(falloBloqueo) }
        var lista = fallos.map(\.mensaje)  // se escriben ahora, en el idioma de ahora
        if let fallo = await cola.ultimoFallo { lista.append("Telegram: \(fallo.mensaje)") }
        if let fallo = sirena.fallo { lista.append(L("Sirena", eu: "Sirena", en: "Siren") + ": \(fallo.mensaje)") }
        if problemas != lista { problemas = lista }
    }
}
