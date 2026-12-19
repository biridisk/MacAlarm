import Foundation

/// Mientras la app corre y el Mac no duerme, atiende las órdenes del chat configurado: quien las envía tiene tu
/// Telegram, que vale como autenticación. Todo lo que escribes allí se borra nada más leerlo: en el chat solo quedan los
/// mensajes del bot. Los fallos se reintentan con espera creciente (máx. 60 s) y se ven en el menú.
@MainActor
final class EscuchaTelegram {
    /// Problema para el menú; `nil` mientras se lee bien.
    private(set) var fallo: Fallo?

    /// Escucha desde ahora y toda la vida de la app; entrega las órdenes a `alPedido`, una a una y en orden.
    func empezar(alPedido: @escaping @MainActor (Pedido) -> Void) {
        Task { await escuchar(alPedido) }
    }

    /// Aparte, para no retrasar las órdenes; si falla se quedan en el chat (no vale la pena reintentarlo).
    private static func borrar(_ ids: [Int], _ credenciales: Credenciales) async {
        do {
            try await Telegram.borrar(ids, con: credenciales)
        } catch {
            Registro.apuntar("telegram_no_borrado", "\(error.localizedDescription) — tuyos: \(ids)")
        }
    }

    private func escuchar(_ alPedido: @MainActor (Pedido) -> Void) async {
        var offset = 0
        var tokenDelOffset = ""
        var espera = Duration.seconds(2)
        while true {
            do {
                let credenciales = try Ajustes.credenciales()
                if credenciales.token != tokenDelOffset {  // otro bot: sus `update_id` no siguen a los del anterior
                    offset = 0
                    tokenDelOffset = credenciales.token
                }
                let respuesta = try await Telegram.esperarOrdenes(offset: offset, con: credenciales)
                offset = respuesta.offset
                espera = .seconds(2)
                fallo = nil
                if !respuesta.mios.isEmpty { Task { await Self.borrar(respuesta.mios, credenciales) } }
                for pedido in respuesta.pedidos { alPedido(pedido) }
            } catch {
                let nuevo = Fallo(L("No se pueden leer las órdenes de Telegram (\(error.localizedDescription)): armar y desarmar desde allí no funcionará hasta que se pueda.", eu: "Ezin dira irakurri Telegram-en aginduak (\(error.localizedDescription)): handik armatzeak eta desarmatzeak ez du funtzionatuko ahal den arte.",
                              en: "Can't read Telegram commands (\(error.localizedDescription)): arming and disarming from there won't work until it can."))
                // Solo los cambios: sin Telegram configurado fallaría cada minuto, siempre igual.
                if nuevo.mensaje != fallo?.mensaje { Registro.apuntar("escucha_fallo", error.localizedDescription) }
                fallo = nuevo
                try? await Task.sleep(for: espera)
                espera = min(espera * 2, .seconds(60))
            }
        }
    }
}
