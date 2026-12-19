import Foundation
import Security

/// Preferencias de la app (UserDefaults; la pantalla de ajustes usa las mismas claves con @AppStorage) y el token de
/// Telegram (Llavero).
enum Ajustes {

    enum Clave {
        static let sirena = "sirena"
        static let sonido = "sonido"
        static let chatID = "chatID"
        static let avisoMochilaVisto = "avisoMochilaVisto"
        static let inicioConfigurado = "inicioConfigurado"
        static let idioma = "idioma"
    }

    /// Valores por defecto: la sirena generada. Única fuente: también los usa la pantalla de ajustes.
    enum PorDefecto {
        static let sirena = true
        static let sonido = Sirena.sonidoSirena
    }

    private static var defaults: UserDefaults { .standard }

    static func registrarValoresPorDefecto() {
        defaults.register(defaults: [
            Clave.sirena: PorDefecto.sirena, Clave.sonido: PorDefecto.sonido,
        ])
    }

    static var sirena: Bool { defaults.bool(forKey: Clave.sirena) }
    static var sonido: String { defaults.string(forKey: Clave.sonido) ?? PorDefecto.sonido }

    /// La primera vez que se abre la app ya se ha apuntado en el inicio de sesión (después manda el interruptor).
    static var inicioConfigurado: Bool {
        get { defaults.bool(forKey: Clave.inicioConfigurado) }
        set { defaults.set(newValue, forKey: Clave.inicioConfigurado) }
    }

    static var avisoMochilaVisto: Bool {
        get { defaults.bool(forKey: Clave.avisoMochilaVisto) }
        set { defaults.set(newValue, forKey: Clave.avisoMochilaVisto) }
    }

    /// Token (Llavero) y chat ID (preferencias). Falla con un mensaje claro si falta alguno. Se lee en cada envío,
    /// así un ajuste corregido vale también para los avisos que ya esperan en la cola.
    static func credenciales() throws -> Credenciales {
        guard let token = try Llavero.leer()?.trimmingCharacters(in: .whitespacesAndNewlines), !token.isEmpty else {
            throw Fallo(L("Falta el token del bot de Telegram (Ajustes → Telegram).",
                                    eu: "Telegrameko botaren tokena falta da (Ezarpenak → Telegram).",
                                    en: "The Telegram bot token is missing (Settings → Telegram)."))
        }
        guard let chatID = defaults.string(forKey: Clave.chatID)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !chatID.isEmpty else {
            throw Fallo(L("Falta el chat ID de Telegram (Ajustes → Telegram).",
                                    eu: "Telegrameko chat IDa falta da (Ezarpenak → Telegram).",
                                    en: "The Telegram chat ID is missing (Settings → Telegram)."))
        }
        return Credenciales(token: token, chatID: chatID)
    }
}

/// El token de Telegram en el Llavero: servicio «MacAlarm», cuenta «token».
enum Llavero {
    private static let consulta: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "MacAlarm",
        kSecAttrAccount as String: "token",
    ]

    /// `nil` si no hay token guardado.
    static func leer() throws -> String? {
        var consulta = consulta
        consulta[kSecReturnData as String] = true
        var resultado: CFTypeRef?
        let estado = SecItemCopyMatching(consulta as CFDictionary, &resultado)
        if estado == errSecItemNotFound { return nil }
        guard estado == errSecSuccess, let datos = resultado as? Data else {
            throw Fallo(L("No se puede leer el token del Llavero (\(mensaje(estado))).",
                                    eu: "Ezin da tokena Gako-katetik irakurri (\(mensaje(estado))).",
                                    en: "Can't read the token from the Keychain (\(mensaje(estado)))."))
        }
        return String(decoding: datos, as: UTF8.self)
    }

    /// Guarda el token: actualiza el existente y, si no hay ninguno, lo crea. Nunca borra antes de tener el nuevo.
    static func guardar(_ token: String) throws {
        let datos = [kSecValueData as String: Data(token.utf8)]
        let actualizado = SecItemUpdate(consulta as CFDictionary, datos as CFDictionary)
        if actualizado == errSecSuccess { return }
        guard actualizado == errSecItemNotFound else {
            throw Fallo(noGuardado(actualizado))
        }
        var nuevo = consulta
        nuevo[kSecValueData as String] = Data(token.utf8)
        let estado = SecItemAdd(nuevo as CFDictionary, nil)
        guard estado == errSecSuccess else {
            throw Fallo(noGuardado(estado))
        }
    }

    private static func noGuardado(_ estado: OSStatus) -> String {
        L("No se puede guardar el token en el Llavero (\(mensaje(estado))).",
          eu: "Ezin da tokena Gako-katean gorde (\(mensaje(estado))).",
          en: "Can't save the token to the Keychain (\(mensaje(estado))).")
    }

    private static func mensaje(_ estado: OSStatus) -> String {
        (SecCopyErrorMessageString(estado, nil) as String?) ?? "error \(estado)"
    }
}
