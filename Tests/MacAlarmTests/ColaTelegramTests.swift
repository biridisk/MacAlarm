import Foundation
import Testing
@testable import MacAlarm

/// Registra lo enviado (su `message_id` es su posición, desde 1) y lo borrado; falla las primeras `fallos` veces.
private actor EnvioFalso {
    private(set) var enviados: [String] = []
    private(set) var borrados: [Int] = []
    private var fallos: Int
    init(fallos: Int = 0) { self.fallos = fallos }

    /// Envía al chat «bot/42», o al que se le diga.
    func enviar(_ texto: String, chat: String = "bot/42") throws -> Enviado {
        if fallos > 0 {
            fallos -= 1
            throw Fallo("sin red")
        }
        enviados.append(texto)
        return Enviado(chat: chat, id: enviados.count)
    }

    func borrar(_ ids: [Int]) { borrados += ids }

    /// Una cola que envía y borra aquí.
    nonisolated func cola(_ archivo: URL = archivoTemporal(), espera: Duration = .seconds(2)) -> ColaTelegram {
        ColaTelegram(archivo: archivo, esperaInicial: espera, enviar: { texto, _ in try await self.enviar(texto) },
                     borrar: { await self.borrar($0) })
    }
}

private func archivoTemporal() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("cola-\(UUID().uuidString).json")
}

/// Espera (máx. 2 s) a que la cola se vacíe.
private func esperarVacia(_ cola: ColaTelegram) async {
    for _ in 0..<200 where await !cola.pendientes.isEmpty {
        try? await Task.sleep(for: .milliseconds(10))
    }
}

/// Espera (máx. 2 s) a que se hayan borrado `n` mensajes: se borran aparte.
private func esperarBorrados(_ envio: EnvioFalso, _ n: Int) async {
    for _ in 0..<200 where await envio.borrados.count < n {
        try? await Task.sleep(for: .milliseconds(10))
    }
}

@Suite("Cola de Telegram")
struct ColaTelegramTests {
    init() {
        setenv("MACALARM_DATOS", FileManager.default.temporaryDirectory.appendingPathComponent("macalarm-tests").path, 1)
    }

    @Test func enviaEnOrden() async throws {
        let envio = EnvioFalso()
        let cola = envio.cola()
        await cola.encolar("uno", .temporal)
        await cola.encolar("dos", .temporal)
        await esperarVacia(cola)
        #expect(await envio.enviados == ["uno", "dos"])
    }

    @Test func reintentaHastaQueSale() async throws {
        let envio = EnvioFalso(fallos: 3)
        let cola = envio.cola(espera: .milliseconds(1))
        await cola.encolar("aviso", .temporal)
        await esperarVacia(cola)
        #expect(await envio.enviados == ["aviso"])
        #expect(await cola.ultimoFallo == nil)
    }

    /// Un aviso nuevo no se queda detrás de la espera de reintento (aquí, 60 s).
    @Test func unAvisoNuevoCortaLaEsperaDeReintento() async throws {
        let envio = EnvioFalso(fallos: 1)
        let cola = envio.cola(espera: .seconds(60))
        await cola.encolar("desarmada", .temporal)
        for _ in 0..<200 where await cola.ultimoFallo == nil { try? await Task.sleep(for: .milliseconds(10)) }
        await cola.encolar("🚨 aviso", .temporal)
        await esperarVacia(cola)
        #expect(await envio.enviados == ["desarmada", "🚨 aviso"])
    }

    @Test func colaDañadaSeApartaYEmpiezaVacia() async throws {
        let archivo = archivoTemporal()
        try Data("{roto".utf8).write(to: archivo)
        let cola = EnvioFalso().cola(archivo)
        #expect(await cola.pendientes.isEmpty)
        #expect(await cola.falloDisco != nil)
        #expect(!FileManager.default.fileExists(atPath: archivo.path))
    }

    @Test func lasPendientesSobrevivenAUnReinicio() async throws {
        let archivo = archivoTemporal()
        let sinRed = EnvioFalso(fallos: .max)
        let primera = sinRed.cola(archivo, espera: .seconds(60))
        await primera.encolar("aviso", .temporal)
        let pendientesPrimera = await primera.pendientes.count
        #expect(pendientesPrimera == 1)

        let envio = EnvioFalso()
        let segunda = envio.cola(archivo)
        #expect(await segunda.pendientes.map(\.texto) == ["aviso"])
        await segunda.reanudar()
        await esperarVacia(segunda)
        #expect(await envio.enviados == ["aviso"])
    }

    /// El chat solo enseña el último estado y lo de su ciclo: cada mensaje borra los temporales y, si es un estado,
    /// todo lo anterior de su tema.
    @Test func cadaMensajeBorraLoQueDejaDeSobra() async throws {
        let envio = EnvioFalso()
        let cola = envio.cola()
        let mensajes: [(String, Vida)] = [
            ("desarmada", .estado(.armado)),        // 1
            ("☀️ despierto", .estado(.despierto)),  // 2
            ("⏳ armando", .temporal),              // 3
            ("armada", .estado(.armado)),           // 4: borra 1 y 3
            ("ℹ️ tapa", .evento(.armado)),          // 5
            ("🚨 emergencia", .estado(.emergencia)), // 6
            ("pulsa 1 vez más", .temporal),         // 7
            ("desarmada", .estado(.armado)),        // 8: borra 4, 5 y 7; la emergencia sigue
            ("🟢 callada", .cierre(.emergencia)),   // 9: borra 6
            ("🌙 dormido", .estado(.despierto)),    // 10: borra 2 y 9
        ]
        for (texto, vida) in mensajes { await cola.encolar(texto, vida) }
        await esperarVacia(cola)
        await esperarBorrados(envio, 8)
        #expect(await Set(envio.borrados) == [1, 2, 3, 4, 5, 6, 7, 9])
        #expect(await cola.visibles.map(\.id) == [8, 10])
    }

    /// «Conectado» sustituye al anterior y se va con el ciclo de armado.
    @Test func conectadoSeVaConElArmado() async throws {
        let envio = EnvioFalso()
        let cola = envio.cola()
        let mensajes: [(String, Vida)] = [
            ("armada", .estado(.armado)),         // 1
            ("🟢 conectado", .estado(.conexion)), // 2
            ("🟢 conectado", .estado(.conexion)), // 3: borra 2
            ("desarmada", .estado(.armado)),      // 4: borra 1 y 3
        ]
        for (texto, vida) in mensajes { await cola.encolar(texto, vida) }
        await esperarVacia(cola)
        await esperarBorrados(envio, 3)
        #expect(await Set(envio.borrados) == [1, 2, 3])
        #expect(await cola.visibles.map(\.id) == [4])
    }

    @Test func losVisiblesSobrevivenAUnReinicio() async throws {
        let archivo = archivoTemporal()
        let envio = EnvioFalso()
        let primera = envio.cola(archivo)
        await primera.encolar("armada", .estado(.armado))
        await esperarVacia(primera)
        let segunda = envio.cola(archivo)
        #expect(await segunda.visibles == [ColaTelegram.Visible(chat: "bot/42", id: 1, tema: .armado)])
        await segunda.encolar("desarmada", .estado(.armado))
        await esperarVacia(segunda)
        await esperarBorrados(envio, 1)
        #expect(await envio.borrados == [1])
    }

    /// Cambiados el bot o el chat en Ajustes, los ids de antes señalarían otros mensajes: se olvidan sin borrarlos.
    @Test func otroChatOlvidaLosVisiblesSinBorrarlos() async throws {
        let envio = EnvioFalso()
        let cola = envio.cola()
        await cola.encolar("armada", .estado(.armado))
        await esperarVacia(cola)
        await cola.anotar(Enviado(chat: "bot/77", id: 5), .estado(.armado))
        #expect(await cola.visibles == [ColaTelegram.Visible(chat: "bot/77", id: 5, tema: .armado)])
        try await Task.sleep(for: .milliseconds(50))
        #expect(await envio.borrados.isEmpty)
    }

    /// Un `message_id` ilegible no se apunta, pero el mensaje sí borra lo que sobra.
    @Test func sinIdBorraPeroNoSeApunta() async throws {
        let envio = EnvioFalso()
        let cola = envio.cola()
        await cola.encolar("⏳ armando", .temporal)
        await esperarVacia(cola)
        await cola.anotar(Enviado(chat: "bot/42", id: nil), .estado(.armado))
        await esperarBorrados(envio, 1)
        #expect(await envio.borrados == [1])
        #expect(await cola.visibles.isEmpty)
    }
}
