import Foundation

/// Carpeta de datos: ~/Library/Application Support/MacAlarm (cola de Telegram y registro).
/// Se comprueba en cada uso, así un borrado de la carpeta no deja sin registro ni cola.
/// Los tests la cambian con la variable de entorno MACALARM_DATOS para no tocar los datos reales.
enum Datos {
    static func carpeta() throws -> URL {
        let url = try ProcessInfo.processInfo.environment["MACALARM_DATOS"].map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("MacAlarm", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
