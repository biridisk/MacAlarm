import Foundation
import os

/// Registro local de eventos: una línea JSON por evento (fecha, tipo, detalle) en `registro.jsonl`.
/// Si no se puede escribir, queda constancia en el registro del sistema (app Consola, subsistema eus.macalarm.app).
enum Registro {
    private static let candado = NSLock()
    private static let sistema = Logger(subsystem: "eus.macalarm.app", category: "registro")
    private static let formato: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    /// El último error al escribir el registro, para mostrarlo en el menú; `nil` si la última escritura salió bien.
    static var ultimoFallo: Fallo? {
        candado.lock()
        defer { candado.unlock() }
        return fallo
    }
    nonisolated(unsafe) private static var fallo: Fallo?  // protegido por `candado`

    static func apuntar(_ tipo: String, _ detalle: String = "") {
        candado.lock()
        defer { candado.unlock() }
        do {
            var linea = try JSONSerialization.data(
                withJSONObject: ["fecha": formato.string(from: Date()), "tipo": tipo, "detalle": detalle], options: [.sortedKeys])
            linea.append(0x0A)
            let url = try Datos.carpeta().appendingPathComponent("registro.jsonl")
            if !FileManager.default.fileExists(atPath: url.path) {
                try Data().write(to: url)
            }
            let archivo = try FileHandle(forWritingTo: url)
            defer { try? archivo.close() }
            try archivo.seekToEnd()
            try archivo.write(contentsOf: linea)
            fallo = nil
        } catch {
            fallo = Fallo(L("No se puede escribir el registro: \(error.localizedDescription)", eu: "Ezin da erregistroa idatzi: \(error.localizedDescription)",
                      en: "Can't write the log: \(error.localizedDescription)"))
            sistema.error("No se puede escribir el registro (\(tipo, privacy: .public): \(detalle, privacy: .public)): \(error.localizedDescription, privacy: .public)")
        }
    }
}
