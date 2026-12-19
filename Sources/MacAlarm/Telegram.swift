import Foundation

struct Credenciales: Equatable, Sendable {
    let token: String
    let chatID: String

    /// Bot y chat: un `message_id` solo vale dentro de ellos. El número del bot es la parte pública del token.
    var chat: String { "\(token.prefix { $0 != ":" })/\(chatID)" }
}

/// Un mensaje enviado: su chat (`Credenciales.chat`) y su `message_id`, `nil` si la respuesta no lo trae legible.
struct Enviado: Equatable, Sendable {
    let chat: String
    let id: Int?
}

/// API de bots de Telegram.
enum Telegram {

    /// Envía `texto` y deja bajo el chat los `botones` (siempre visibles, uno por fila). Devuelve dónde ha ido, para
    /// poder borrarlo cuando sobre. `mudo`: llega sin sonido. Un `message_id` ilegible no es un fallo de envío (se reenviaría): sale `nil`.
    static func enviar(_ texto: String, botones: [Orden], mudo: Bool = false, con credenciales: Credenciales) async throws -> Enviado {
        let teclado: [String: Any] = ["keyboard": botones.map { [["text": $0.boton()]] }, "resize_keyboard": true,
                                      "is_persistent": true]
        let datos = try await llamar(
            "sendMessage", ["chat_id": credenciales.chatID, "text": texto, "reply_markup": teclado, "disable_notification": mudo],
            credenciales, segundos: 10)
        struct Respuesta: Decodable { struct Enviado: Decodable { let messageId: Int }; let result: Enviado }
        let decodificador = JSONDecoder()
        decodificador.keyDecodingStrategy = .convertFromSnakeCase
        do {
            return Enviado(chat: credenciales.chat, id: try decodificador.decode(Respuesta.self, from: datos).result.messageId)
        } catch {
            Registro.apuntar("telegram_id_ilegible", error.localizedDescription)
            return Enviado(chat: credenciales.chat, id: nil)
        }
    }

    /// Borra mensajes del chat, del bot o tuyos (en un chat privado el bot puede borrar los dos). Telegram solo deja
    /// borrar los de menos de 48 h y se salta los que no encuentra.
    static func borrar(_ ids: [Int], con credenciales: Credenciales) async throws {
        for inicio in stride(from: 0, to: ids.count, by: 100) {  // `deleteMessages` admite hasta 100 a la vez
            let lote = Array(ids[inicio..<min(inicio + 100, ids.count)])
            try await llamar("deleteMessages", ["chat_id": credenciales.chatID, "message_ids": lote], credenciales, segundos: 10)
        }
    }

    /// Cambia el texto de un mensaje del bot; sus botones no cambian.
    static func editar(_ id: Int, _ texto: String, con credenciales: Credenciales) async throws {
        try await llamar("editMessageText", ["chat_id": credenciales.chatID, "message_id": id, "text": texto], credenciales,
                         segundos: 10)
    }

    /// Comprueba que se llega a Telegram y que el token y el chat ID valen (`getChat`). Se hace al armar y deja la
    /// conexión abierta, así el primer aviso no paga el arranque en frío (3,6 s en la prueba de viabilidad, frente a
    /// 0,1–0,2 s en caliente).
    static func comprobar(_ credenciales: Credenciales) async throws {
        try await llamar("getChat", ["chat_id": credenciales.chatID], credenciales, segundos: 3)
    }

    /// Espera hasta 50 s (long polling, `getUpdates`) mensajes nuevos para el bot. Devuelve, en orden, las órdenes
    /// enviadas por ti en tu chat privado con el bot (el chat ID configurado), con su hora; los `message_id` de todo
    /// lo que has escrito allí (órdenes o no), para borrarlo, y el `offset` de la siguiente llamada, que da por leídos
    /// los de esta. Las que llegaron con el Mac dormido o la app cerrada también
    /// salen: `Pedido.caducado` las descarta.
    static func esperarOrdenes(offset: Int, con credenciales: Credenciales) async throws -> Lectura {
        let datos = try await llamar(
            "getUpdates", ["offset": offset, "timeout": 50, "allowed_updates": ["message"]], credenciales, segundos: 60)
        return try leerOrdenes(datos, offset: offset, chatID: credenciales.chatID)
    }

    struct Lectura {
        let pedidos: [Pedido]
        let mios: [Int]
        let offset: Int
    }

    static func leerOrdenes(_ datos: Data, offset: Int, chatID: String) throws -> Lectura {
        struct Respuesta: Decodable { let result: [Actualizacion] }
        /// Un mensaje que no se entiende no es una orden: se salta sin tumbar el lote, para que el offset avance.
        struct Actualizacion: Decodable {
            let updateId: Int
            let message: Mensaje?
            enum CodingKeys: String, CodingKey { case updateId, message }
            init(from decoder: Decoder) throws {
                let c = try decoder.container(keyedBy: CodingKeys.self)
                updateId = try c.decode(Int.self, forKey: .updateId)
                message = try? c.decode(Mensaje.self, forKey: .message)
            }
        }
        struct Mensaje: Decodable {
            let messageId: Int; let text: String?; let date: TimeInterval; let chat: Persona; let from: Persona?
        }
        struct Persona: Decodable { let id: Int64 }
        let decodificador = JSONDecoder()
        decodificador.keyDecodingStrategy = .convertFromSnakeCase
        let actualizaciones = try decodificador.decode(Respuesta.self, from: datos).result
        let mios = actualizaciones.compactMap(\.message).filter {
            String($0.chat.id) == chatID && String($0.from?.id ?? 0) == chatID  // en un grupo, nadie más que tú
        }
        let pedidos = mios.compactMap { mensaje -> Pedido? in
            guard let texto = mensaje.text, let orden = Orden(texto: texto) else { return nil }
            return Pedido(orden: orden, enviada: Date(timeIntervalSince1970: mensaje.date))
        }
        return Lectura(pedidos: pedidos, mios: mios.map(\.messageId),
                       offset: actualizaciones.map { $0.updateId + 1 }.max() ?? offset)
    }

    @discardableResult
    private static func llamar(
        _ metodo: String, _ cuerpo: [String: Any], _ credenciales: Credenciales, segundos: TimeInterval
    ) async throws -> Data {
        guard let url = URL(string: "https://api.telegram.org/bot\(credenciales.token)/\(metodo)") else {
            throw Fallo(L("El token de Telegram no es válido.", eu: "Telegrameko tokenak ez du balio.", en: "The Telegram token isn't valid."))
        }
        var peticion = URLRequest(url: url, timeoutInterval: segundos)
        peticion.httpMethod = "POST"
        peticion.setValue("application/json", forHTTPHeaderField: "Content-Type")
        peticion.httpBody = try JSONSerialization.data(withJSONObject: cuerpo)
        let datos: Data, respuesta: URLResponse
        do {
            (datos, respuesta) = try await URLSession.shared.data(for: peticion)
        } catch {
            let detalle = error.localizedDescription.replacingOccurrences(of: credenciales.token, with: "***")
            throw Fallo(L("No se puede contactar con Telegram (\(detalle)).", eu: "Ezin da Telegramekin harremanetan jarri (\(detalle)).",
                                    en: "Can't reach Telegram (\(detalle))."))
        }
        let codigo = (respuesta as? HTTPURLResponse)?.statusCode ?? 0
        guard codigo == 200 else {
            let json = try? JSONSerialization.jsonObject(with: datos) as? [String: Any]
            let descripcion = (json?["description"] as? String).map { ": \($0)" } ?? ""
            throw Fallo(L("Telegram ha respondido \(codigo)\(descripcion).", eu: "Telegramek \(codigo) erantzun du\(descripcion).",
                                    en: "Telegram replied \(codigo)\(descripcion)."))
        }
        return datos
    }
}
