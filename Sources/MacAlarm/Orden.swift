import Foundation

/// Órdenes desde el chat: con los botones del teclado del bot o escribiéndolas (`/armar`, `desarmar`…).
enum Orden: String, Codable, CaseIterable, Sendable {
    case armar, desarmar
    /// Encender o apagar «Siempre despierto».
    case despertar, dormir
    /// Hacer sonar o callar la alarma de emergencia; piden varios toques seguidos (`toques`).
    case emergencia, calmar

    /// Nombre de la orden en `idioma`, sin emoji (así la citan los mensajes).
    func nombre(_ idioma: Idioma = .actual) -> String {
        switch self {
        case .armar: idioma.texto("Armar Alarma", eu: "Armatu Alarma", en: "Arm Alarm")
        case .desarmar: idioma.texto("Desarmar Alarma", eu: "Desarmatu Alarma", en: "Disarm Alarm")
        case .despertar: idioma.texto("Siempre despierto: NO", eu: "Beti esna: EZ", en: "Stay awake: OFF")
        case .dormir: idioma.texto("Siempre despierto: SÍ", eu: "Beti esna: BAI", en: "Stay awake: ON")
        case .emergencia: idioma.texto("Activar alarma de emergencia", eu: "Aktibatu larrialdi-alarma", en: "Turn on emergency alarm")
        case .calmar: idioma.texto("Desactivar alarma de emergencia", eu: "Desaktibatu larrialdi-alarma", en: "Turn off emergency alarm")
        }
    }

    /// Texto del botón: su emoji y su nombre. Al pulsarlo, Telegram lo envía como mensaje. Los de «Siempre despierto»
    /// muestran el estado actual, y pulsarlos lo cambia.
    func boton(_ idioma: Idioma = .actual) -> String {
        let emoji = switch self {
        case .armar, .desarmar: ""
        case .despertar: "🌙 "
        case .dormir: "☀️ "
        case .emergencia: "🔴 "
        case .calmar: "🟢 "
        }
        return emoji + nombre(idioma)
    }

    /// Toques seguidos que pide el botón para hacerse; con 1 basta uno (ver `Toques`).
    var toques: Int {
        switch self {
        case .emergencia: 5
        case .calmar: 2
        case .armar, .desarmar, .despertar, .dormir: 1
        }
    }

    /// El texto de un botón en cualquier idioma (tras cambiarlo puede quedar un teclado viejo), o una orden escrita:
    /// su primera palabra, con o sin `/` y `@bot` (`/armar`, `desarmar`…).
    init?(texto: String) {
        let limpio = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        if let orden = Orden.allCases.first(where: { orden in
            Idioma.allCases.contains { orden.boton($0).caseInsensitiveCompare(limpio) == .orderedSame }
        }) {
            self = orden
            return
        }
        guard let palabra = limpio.split(whereSeparator: \.isWhitespace).first?.split(separator: "@").first else { return nil }
        self.init(rawValue: String(palabra.lowercased().trimmingPrefix("/")))
    }
}

/// Una orden del chat y cuándo se envió.
struct Pedido: Equatable, Sendable {
    /// Pasado este tiempo una orden no se hace (Mac dormido, app cerrada o sin red): se contesta y se puede repetir.
    static let caducidad: TimeInterval = 60

    let orden: Orden
    let enviada: Date

    func caducado(en ahora: Date) -> Bool {
        ahora.timeIntervalSince(enviada) > Self.caducidad
    }
}

/// Lo que el chat ve del estado de la app: decide los botones y qué hacer con cada orden.
struct EstadoChat: Equatable {
    var armada = false
    var emergencia = false
    var despierto = false
    /// Hay algo a medias en el Mac (armando, Touch ID…).
    var ocupado = false
    /// Orden de Telegram que se está haciendo; su botón no se muestra hasta que termine.
    var enCurso: Orden?

    /// Qué hacer con una orden. Sin diálogos: puede que nadie esté delante del Mac, así que lo que no se hace se
    /// contesta por Telegram, con su motivo.
    enum Respuesta: Equatable {
        case hacer
        case contestar(Motivo)
    }

    enum Motivo: Equatable {
        /// Hay algo a medias en el Mac: que la repita en unos segundos.
        case ocupada
        /// Ya está como pide (ya armada, botón viejo…): se contesta con el estado de ahora.
        case yaEsta
        /// La emergencia solo se activa armada.
        case noArmada
    }

    /// Botones que deben quedar bajo el chat: encima, el de emergencia (activarla, armada; callarla, mientras suena,
    /// aunque se haya desarmado); armar o desarmar, y el interruptor de «Siempre despierto». Salvo `enCurso`, que
    /// vuelve al terminar.
    var botones: [Orden] {
        let encima: [Orden] = emergencia ? [.calmar] : armada ? [.emergencia] : []
        return (encima + [armada ? .desarmar : .armar, despierto ? .dormir : .despertar]).filter { $0 != enCurso }
    }

    /// Desarmar y la emergencia no esperan a nada: con algo a medias en el Mac (Touch ID abierto) también se hacen.
    func respuesta(a orden: Orden) -> Respuesta {
        switch orden {
        case .desarmar where armada: .hacer
        case .emergencia where emergencia, .calmar where !emergencia: .contestar(.yaEsta)
        case .emergencia where !armada: .contestar(.noArmada)
        case .emergencia, .calmar: .hacer
        case _ where ocupado: .contestar(.ocupada)
        case .desarmar: .contestar(.yaEsta)
        case .armar where armada, .despertar where despierto, .dormir where !despierto: .contestar(.yaEsta)
        case .armar, .despertar, .dormir: .hacer
        }
    }
}

/// Cuenta los toques seguidos a un botón que pide varios (`Orden.toques`): valen los dados en `plazo` desde el
/// primero; otro botón o un toque más tarde empiezan la cuenta de nuevo.
struct Toques {
    static let plazo: TimeInterval = 10
    private var orden: Orden?
    /// Fin del plazo de la cuenta en curso; `nil` si no hay ninguna (o se acaba de completar).
    private(set) var vence: Date?
    private var cuenta = 0

    /// Suma un toque de `orden` enviado en `fecha`; devuelve cuántos faltan. Con 0 se hace y la cuenta vuelve a cero.
    mutating func tocar(_ orden: Orden, en fecha: Date) -> Int {
        if orden != self.orden || vence.map({ fecha > $0 }) ?? true {
            self.orden = orden
            vence = fecha + Self.plazo
            cuenta = 0
        }
        cuenta += 1
        let faltan = orden.toques - cuenta
        if faltan == 0 {
            self.orden = nil
            vence = nil
        }
        return faltan
    }
}
