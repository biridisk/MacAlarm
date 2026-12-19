import Foundation

/// Cuánto vive un mensaje del bot en el chat, que solo enseña el último estado y lo de su ciclo:
/// al enviarlo se borran los temporales anteriores y, si `borra`, todo lo anterior de ese tema.
struct Vida: Codable, Equatable, Sendable {
    enum Tema: String, Codable, Sendable {
        /// Ciclo de armado: Armada, sus eventos (tapa, enchufe, disparos…) y Desarmada.
        case armado
        /// «🟢 Conectado (hora)» mientras está armada: se edita cada 10 s y se va con el ciclo de armado.
        case conexion
        case despierto
        case emergencia
        /// Temporales: «⏳», «ya estaba», errores…; los borra el siguiente mensaje.
        case suelto

        /// Lo que se borra al borrar este tema: el ciclo de armado se lleva también su «Conectado».
        func abarca(_ otro: Tema) -> Bool { otro == self || (self == .armado && otro == .conexion) }
    }

    let tema: Tema
    let borra: Tema?

    /// Nuevo estado: sustituye todo lo anterior de su tema.
    static func estado(_ tema: Tema) -> Vida { Vida(tema: tema, borra: tema) }
    /// Se suma a su tema, hasta el siguiente estado.
    static func evento(_ tema: Tema) -> Vida { Vida(tema: tema, borra: nil) }
    /// Cierra un tema (lo borra) y queda como temporal.
    static func cierre(_ tema: Tema) -> Vida { Vida(tema: .suelto, borra: tema) }
    static let temporal = Vida(tema: .suelto, borra: nil)
}

/// Mensajes pendientes de enviar, guardados en disco, que se reintentan en orden hasta que salen; sobreviven a un
/// reinicio de la app. Desarmar no los descarta: un aviso ya en cola se entrega igualmente.
/// Entrega «al menos una vez»: si Telegram recibe un mensaje pero la respuesta no llega, se reenvía (duplicado
/// aceptable en una alarma). Los errores permanentes (token o chat ID mal) también se reintentan, para que el aviso
/// salga en cuanto se corrijan los ajustes; `Telegram.comprobar` al armar evita llegar a eso.
/// También apunta los mensajes del bot que siguen en el chat, con su `Vida`, para borrar los que sobran.
actor ColaTelegram {
    struct Pendiente: Codable, Equatable {
        let id: UUID
        let texto: String
        let vida: Vida
        let creado: Date
    }

    /// Mensaje del bot que sigue en el chat (`Credenciales.chat`).
    struct Visible: Codable, Equatable, Sendable {
        let chat: String
        let id: Int
        let tema: Vida.Tema
    }

    /// Lo que se guarda en disco, en un solo archivo para que pendientes y visibles cambien a la vez.
    private struct Guardado: Codable {
        var pendientes: [Pendiente]
        var visibles: [Visible]
    }

    private let archivo: URL
    private let esperaInicial: Duration
    /// Envía un texto y dice dónde ha ido; los botones del chat los pone quien envía, con el estado del momento.
    private let enviar: @Sendable (String, Vida) async throws -> Enviado
    private let borrar: @Sendable ([Int]) async throws -> Void
    private(set) var pendientes: [Pendiente]
    private(set) var visibles: [Visible]
    /// El último error de envío, para mostrarlo en el menú; `nil` cuando el último envío salió bien.
    private(set) var ultimoFallo: Fallo?
    /// Error al guardar la cola en disco (los avisos no sobrevivirían a un reinicio); `nil` si se guardó bien.
    private(set) var falloDisco: Fallo?
    private var procesando = false
    /// Espera antes de reintentar; un mensaje nuevo la corta para que un aviso no se quede detrás (hasta 60 s).
    private var pausa: Task<Void, Never>?

    init(archivo: URL, esperaInicial: Duration = .seconds(2),
         enviar: @escaping @Sendable (String, Vida) async throws -> Enviado,
         borrar: @escaping @Sendable ([Int]) async throws -> Void) {
        self.archivo = archivo
        self.esperaInicial = esperaInicial
        self.enviar = enviar
        self.borrar = borrar
        pendientes = []
        visibles = []
        guard FileManager.default.fileExists(atPath: archivo.path) else { return }
        do {
            let decodificador = JSONDecoder()
            decodificador.dateDecodingStrategy = .iso8601
            let guardado = try decodificador.decode(Guardado.self, from: Data(contentsOf: archivo))
            pendientes = guardado.pendientes
            visibles = guardado.visibles
        } catch {
            // Una cola ilegible no puede dejar la alarma sin avisos: se aparta para revisarla y se empieza de cero.
            let apartado = archivo.deletingPathExtension()
                .appendingPathExtension("corrupta-\(Int(Date().timeIntervalSince1970)).json")
            do {
                try FileManager.default.moveItem(at: archivo, to: apartado)
                falloDisco = Fallo(L("La cola de Telegram estaba dañada; se ha apartado en \(apartado.lastPathComponent).", eu: "Telegramen ilara kaltetuta zegoen; \(apartado.lastPathComponent) izenarekin baztertu da.",
                               en: "The Telegram queue was damaged; it has been set aside as \(apartado.lastPathComponent)."))
            } catch let errorMover {
                falloDisco = Fallo(L("La cola de Telegram está dañada y no se puede apartar (\(errorMover.localizedDescription)); se sobrescribirá con el próximo aviso.", eu: "Telegramen ilara kaltetuta dago eta ezin da baztertu (\(errorMover.localizedDescription)); hurrengo abisuarekin gainidatziko da.",
                               en: "The Telegram queue is damaged and can't be set aside (\(errorMover.localizedDescription)); it will be overwritten with the next alert."))
            }
            Registro.apuntar("cola_corrupta", "\(error.localizedDescription) — \(falloDisco?.mensaje ?? "")")
        }
    }

    /// Añade un mensaje y lo envía en cuanto se pueda: si se estaba esperando para reintentar, se reintenta ya.
    /// Si no se puede guardar en disco, se envía igualmente.
    func encolar(_ texto: String, _ vida: Vida) {
        pendientes.append(Pendiente(id: UUID(), texto: texto, vida: vida, creado: Date()))
        guardar()
        pausa?.cancel()
        reanudar()
    }

    /// Arranca el envío de lo pendiente (al iniciar la app quedan los mensajes de la vez anterior).
    func reanudar() {
        guard !procesando, !pendientes.isEmpty else { return }
        procesando = true
        Task { await procesar() }
    }

    /// Apunta un mensaje del bot ya enviado (por la cola o fuera de ella) y borra del chat los que deja de sobra,
    /// aparte, para no retrasar el siguiente aviso. Si no se pueden borrar se quedan: Telegram no deja borrarlos pasadas
    /// 48 h y no vale la pena reintentarlo. Los de otro bot o chat (cambiados en Ajustes) se olvidan sin borrarlos: sus
    /// `message_id` señalarían otros mensajes del chat de ahora.
    func anotar(_ enviado: Enviado, _ vida: Vida) {
        let sobran = visibles.filter { $0.chat == enviado.chat && ($0.tema == .suelto || vida.borra?.abarca($0.tema) == true) }.map(\.id)
        visibles.removeAll { $0.chat != enviado.chat || sobran.contains($0.id) }
        if let id = enviado.id { visibles.append(Visible(chat: enviado.chat, id: id, tema: vida.tema)) }
        guardar()
        guard !sobran.isEmpty else { return }
        Task { [borrar] in
            do {
                try await borrar(sobran)
            } catch {
                Registro.apuntar("telegram_no_borrado", "\(error.localizedDescription) — \(sobran)")
            }
        }
    }

    private func procesar() async {
        var espera = esperaInicial
        while let primero = pendientes.first {
            do {
                let enviado = try await enviar(primero.texto, primero.vida)
                pendientes.removeFirst()
                ultimoFallo = nil
                espera = esperaInicial
                Registro.apuntar("telegram_enviado", primero.texto)
                anotar(enviado, primero.vida)  // también guarda el `removeFirst`
            } catch {
                ultimoFallo = Fallo(error.localizedDescription)
                Registro.apuntar("telegram_fallo", "\(error.localizedDescription) — reintento en \(espera)")
                let pausa = Task { [espera] in _ = try? await Task.sleep(for: espera) }
                self.pausa = pausa
                await pausa.value
                self.pausa = nil
                espera = min(espera * 2, .seconds(60))
            }
        }
        procesando = false
    }

    private func guardar() {
        do {
            let codificador = JSONEncoder()
            codificador.dateEncodingStrategy = .iso8601
            try codificador.encode(Guardado(pendientes: pendientes, visibles: visibles)).write(to: archivo, options: .atomic)
            falloDisco = nil
        } catch {
            falloDisco = Fallo(L("No se puede guardar la cola de Telegram: \(error.localizedDescription)", eu: "Ezin da gorde Telegram-en ilara: \(error.localizedDescription)",
                           en: "Can't save the Telegram queue: \(error.localizedDescription)"))
            Registro.apuntar("cola_no_guardada", error.localizedDescription)
        }
    }
}
