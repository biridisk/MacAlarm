import AppKit

/// Diálogos de la app. Se abren desde el run loop y no desde la tarea que los pide: un `runModal` dentro de una
/// tarea del hilo principal lo congela (escucha de Telegram incluida) mientras el diálogo está abierto.
@MainActor
enum Dialogo {
    static func avisar(_ titulo: String, _ texto: String) async {
        _ = await mostrar(titulo, texto, boton: nil)
    }

    /// `true` si se pulsa `boton`; el otro es «Cancelar».
    static func confirmar(_ titulo: String, _ texto: String, boton: String) async -> Bool {
        await mostrar(titulo, texto, boton: boton)
    }

    /// Aviso que espera a cerrarse, para llamadas de AppKit fuera de tareas (como `applicationShouldTerminate`):
    /// ahí `runModal` no congela nada y AppKit no repite la llamada mientras está abierto.
    static func avisarYa(_ titulo: String, _ texto: String) {
        _ = alerta(titulo, texto, boton: nil).runModal()
    }

    private static func mostrar(_ titulo: String, _ texto: String, boton: String?) async -> Bool {
        await withCheckedContinuation { continuacion in
            RunLoop.main.perform(inModes: [.common]) {
                MainActor.assumeIsolated {
                    continuacion.resume(returning: alerta(titulo, texto, boton: boton).runModal() == .alertFirstButtonReturn)
                }
            }
        }
    }

    private static func alerta(_ titulo: String, _ texto: String, boton: String?) -> NSAlert {
        NSApp.activate(ignoringOtherApps: true)
        let alerta = NSAlert()
        alerta.messageText = titulo
        alerta.informativeText = texto
        // Botones siempre explícitos: los de AppKit («Aceptar») irían en el idioma del sistema, no en el de la app.
        alerta.addButton(withTitle: boton ?? L("Aceptar", eu: "Onartu", en: "OK"))
        if boton != nil { alerta.addButton(withTitle: L("Cancelar", eu: "Ezeztatu", en: "Cancel")) }
        return alerta
    }
}
