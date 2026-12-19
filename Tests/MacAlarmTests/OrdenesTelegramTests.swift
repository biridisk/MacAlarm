import Foundation
import Testing
@testable import MacAlarm

private func respuesta(_ mensajes: [(id: Int, chat: Int64, texto: String)]) -> Data {
    let result = mensajes.map {
        #"{"update_id":\#($0.id),"message":{"message_id":\#($0.id * 10),"date":1000,"text":"\#($0.texto)","chat":{"id":\#($0.chat)},"from":{"id":\#($0.chat)}}}"#
    }
    return Data(#"{"ok":true,"result":[\#(result.joined(separator: ","))]}"#.utf8)
}

@Test func leeLaOrdenDelChatConfigurado() throws {
    let datos = respuesta([(7, 42, "/desarmar"), (8, 42, "hola")])
    let r = try Telegram.leerOrdenes(datos, offset: 0, chatID: "42")
    #expect(r.pedidos == [Pedido(orden: .desarmar, enviada: Date(timeIntervalSince1970: 1000))])
    #expect(r.mios == [70, 80], "todo lo tuyo se borra, también lo que no es una orden")
    #expect(r.offset == 9)
}

@Test func aceptaBotonComandoConNombreDelBotYMayusculas() throws {
    #expect(try Telegram.leerOrdenes(respuesta([(1, 42, "Armar")]), offset: 0, chatID: "42").pedidos.map(\.orden) == [.armar])
    #expect(try Telegram.leerOrdenes(respuesta([(1, 42, "/Desarmar@MiBot\\nya")]), offset: 0, chatID: "42").pedidos.map(\.orden) == [.desarmar])
}

@Test func aceptaLosBotonesDeSiempreDespierto() throws {
    let datos = respuesta([(1, 42, Orden.dormir.boton())])
    #expect(try Telegram.leerOrdenes(datos, offset: 0, chatID: "42").pedidos.map(\.orden) == [.dormir])
    #expect(Orden(texto: Orden.despertar.boton()) == .despertar)
    #expect(Orden(texto: "/despertar") == .despertar)
}

@Test func entregaTodasLasOrdenesEnOrden() throws {
    let datos = respuesta([(1, 42, "Desarmar"), (2, 42, Orden.dormir.boton())])
    #expect(try Telegram.leerOrdenes(datos, offset: 0, chatID: "42").pedidos.map(\.orden) == [.desarmar, .dormir])
}

@Test func ignoraOtroChatYOtrosTextos() throws {
    let datos = respuesta([(1, 99, "/desarmar"), (3, 42, "armarla"), (4, 42, "/desarmarlo")])
    let r = try Telegram.leerOrdenes(datos, offset: 0, chatID: "42")
    #expect(r.pedidos.isEmpty)
    #expect(r.mios == [30, 40], "lo de otro chat no se toca")
    #expect(r.offset == 5)
}

/// Un mensaje de grupo tal como lo manda Telegram: el chat es el grupo (negativo) y `from`, quien escribe.
@Test func ignoraUnGrupoAunqueSeaElConfigurado() throws {
    let datos = Data(#"""
    {"ok":true,"result":[{"update_id":512340001,"message":{"message_id":88,
     "from":{"id":123456789,"is_bot":false,"first_name":"Ana","language_code":"es"},
     "chat":{"id":-1001987654321,"title":"Casa","type":"supergroup"},
     "date":1765300000,"text":"/desarmar@MiAlarmaBot","entities":[{"offset":0,"length":21,"type":"bot_command"}]}}]}
    """#.utf8)
    #expect(try Telegram.leerOrdenes(datos, offset: 0, chatID: "-1001987654321").pedidos.isEmpty, "configurado el grupo")
    #expect(try Telegram.leerOrdenes(datos, offset: 0, chatID: "123456789").pedidos.isEmpty, "configurado quien escribe")
}

@Test func botonesSegunElEstado() {
    func b(armada: Bool = false, emergencia: Bool = false, despierto: Bool = false, enCurso: Orden? = nil) -> [Orden] {
        EstadoChat(armada: armada, emergencia: emergencia, despierto: despierto, enCurso: enCurso).botones
    }
    #expect(b() == [.armar, .despertar])
    #expect(b(despierto: true) == [.armar, .dormir])
    #expect(b(armada: true) == [.emergencia, .desarmar, .despertar])
    #expect(b(armada: true, despierto: true) == [.emergencia, .desarmar, .dormir])
    #expect(b(armada: true, emergencia: true, despierto: true) == [.calmar, .desarmar, .dormir])
    #expect(b(emergencia: true) == [.calmar, .armar, .despertar], "desarmada sigue sonando")
    #expect(b(enCurso: .armar) == [.despertar], "armando")
    #expect(b(enCurso: .despertar) == [.armar], "despertando")
}

@Test func sinMensajesMantieneElOffset() throws {
    let r = try Telegram.leerOrdenes(respuesta([]), offset: 17, chatID: "42")
    #expect(r.pedidos.isEmpty)
    #expect(r.offset == 17)
}

@Test func respuestaALasOrdenesSegunElEstado() {
    func r(_ o: Orden, armada: Bool = false, emergencia: Bool = false, ocupado: Bool = false, despierto: Bool = true)
        -> EstadoChat.Respuesta {
        EstadoChat(armada: armada, emergencia: emergencia, despierto: despierto, ocupado: ocupado).respuesta(a: o)
    }
    #expect(r(.desarmar, armada: true, ocupado: true) == .hacer, "desarmar no espera a nada")
    #expect(r(.armar) == .hacer)
    #expect(r(.dormir) == .hacer)
    #expect(r(.despertar, despierto: false) == .hacer)
    #expect(r(.armar, ocupado: true) == .contestar(.ocupada))
    #expect(r(.armar, armada: true) == .contestar(.yaEsta))
    #expect(r(.desarmar) == .contestar(.yaEsta))
    #expect(r(.despertar) == .contestar(.yaEsta), "botón viejo")
    #expect(r(.emergencia, armada: true, ocupado: true) == .hacer, "la emergencia no espera")
    #expect(r(.calmar, emergencia: true) == .hacer, "se calla también desarmada")
    #expect(r(.emergencia) == .contestar(.noArmada))
    #expect(r(.calmar) == .contestar(.yaEsta), "botón viejo")
}

@Test(.enCastellano) func unaOrdenDeHaceMasDeUnMinutoCaduca() {
    let ahora = Date()
    #expect(!Pedido(orden: .desarmar, enviada: ahora - 59).caducado(en: ahora))
    #expect(Pedido(orden: .desarmar, enviada: ahora - 61).caducado(en: ahora))
    #expect(Telegram.textoCaducado(Pedido(orden: .desarmar, enviada: ahora - 61)).contains("Desarmar"))
}

@Test(.enCastellano) func elTextoDeLaEmergenciaLeeSusToques() {
    #expect(Telegram.textoEmergencia(activada: true).contains("Pulsa \(Orden.calmar.toques) veces"))
}

@Test func unMensajeQueNoSeEntiendeNoTumbaElLote() throws {
    let datos = Data(#"{"ok":true,"result":[{"update_id":3,"message":{"rara":1}},{"update_id":4,"message":{"message_id":40,"date":1000,"text":"Armar","chat":{"id":42},"from":{"id":42}}}]}"#.utf8)
    let r = try Telegram.leerOrdenes(datos, offset: 0, chatID: "42")
    #expect(r.pedidos.map(\.orden) == [.armar])
    #expect(r.offset == 5)
}

@Test func laEmergenciaPideCincoToquesEnDiezSegundos() {
    var t = Toques()
    let t0 = Date()
    #expect([0, 1, 2, 3].map { t.tocar(.emergencia, en: t0 + Double($0)) } == [4, 3, 2, 1])
    #expect(t.tocar(.emergencia, en: t0 + 4) == 0)
    #expect(t.tocar(.emergencia, en: t0 + 5) == 4, "hecha, la cuenta vuelve a empezar")
    #expect(t.tocar(.emergencia, en: t0 + 16) == 4, "pasado el plazo, también")
    #expect(t.tocar(.calmar, en: t0 + 17) == 1, "otro botón empieza su cuenta")
    #expect(t.tocar(.calmar, en: t0 + 18) == 0)
}

@Test func losToquesDicenCuandoVenceSuPlazo() {
    var t = Toques()
    let t0 = Date(timeIntervalSince1970: 1000)
    _ = t.tocar(.emergencia, en: t0)
    _ = t.tocar(.emergencia, en: t0 + 3)
    #expect(t.vence == t0 + Toques.plazo, "el plazo cuenta desde el primer toque")
    _ = t.tocar(.calmar, en: t0 + 4)
    #expect(t.vence == t0 + 4 + Toques.plazo, "otro botón, otra cuenta")
    _ = t.tocar(.calmar, en: t0 + 5)
    #expect(t.vence == nil, "hecha, ya no hay plazo que vigilar")
}
