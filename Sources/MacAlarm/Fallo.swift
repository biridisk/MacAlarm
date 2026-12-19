import Foundation

/// Error o aviso de la app. Guarda cómo escribir su mensaje, no el texto: se escribe cada vez que se muestra (menú,
/// diálogos, Telegram), así un aviso que sigue a la vista cambia de idioma con los Ajustes.
struct Fallo: LocalizedError {
    private let texto: @Sendable () -> String

    init(_ texto: @autoclosure @escaping @Sendable () -> String) {
        self.texto = texto
    }

    var mensaje: String { texto() }
    var errorDescription: String? { mensaje }
}
