import Foundation

/// Idioma de la app (Ajustes → General): menú, ajustes, diálogos, mensajes de Telegram y ayuda. Cambia al momento,
/// también en los avisos que siguen en el menú (`Fallo` se escribe al mostrarse); los mensajes ya enviados o en cola
/// se quedan como se escribieron. Los tipos del registro van en castellano; sus detalles, como se escribieron.
enum Idioma: String, CaseIterable, Sendable {
    case eu, es, en

    /// El elegido en Ajustes o, si aún no se ha elegido, el del sistema. Las vistas se redibujan al cambiarlo porque
    /// leen la misma clave con `@AppStorage(Ajustes.Clave.idioma)` (el menú, solo para eso); una vista nueva, igual.
    static var actual: Idioma {
        forzado ?? UserDefaults.standard.string(forKey: Ajustes.Clave.idioma).flatMap(Idioma.init) ?? delSistema
    }

    /// Para los tests: fija el idioma solo dentro de su tarea, sin tocar los Ajustes que comparten al correr en paralelo.
    @TaskLocal static var forzado: Idioma?

    /// El primero de los idiomas preferidos de macOS que tenga la app; si no hay ninguno, castellano.
    static var delSistema: Idioma {
        Locale.preferredLanguages.lazy.compactMap { Idioma(rawValue: String($0.prefix(2))) }.first ?? .es
    }

    /// Nombre en su propio idioma, para el selector.
    var nombre: String {
        switch self {
        case .eu: "Euskara"
        case .es: "Castellano"
        case .en: "English"
        }
    }

    func texto(_ es: String, eu: String, en: String) -> String {
        switch self {
        case .eu: eu
        case .es: es
        case .en: en
        }
    }
}

/// El texto en el idioma actual: `L("Armar", eu: "Armatu", en: "Arm")`.
func L(_ es: String, eu: String, en: String) -> String {
    Idioma.actual.texto(es, eu: eu, en: en)
}

extension String {
    /// Con la primera letra en mayúscula: una línea que en algún idioma empieza por un texto variable en minúscula
    /// («pantaila eta kargagailua zaintzen»).
    var capitalizandoPrimera: String { prefix(1).uppercased() + dropFirst() }
}
