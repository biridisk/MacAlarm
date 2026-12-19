import AppKit
import Carbon.HIToolbox

/// Atajo de teclado global para armar y desarmar, con `RegisterEventHotKey` de Carbon (no necesita el permiso de
/// Accesibilidad). Se guarda en preferencias como código de tecla, modificadores Carbon y el texto que se muestra.
@MainActor
final class Atajo {
    struct Combinacion: Equatable {
        let tecla: UInt32
        let modificadores: UInt32
        let texto: String
    }

    private enum Clave {
        static let tecla = "atajoTecla", modificadores = "atajoModificadores", texto = "atajoTexto"
    }

    private let accion: () -> Void
    private var registro: EventHotKeyRef?
    private var manejador: EventHandlerRef?
    /// Monitor de teclado mientras se graba un atajo nuevo.
    private var monitor: Any?
    /// Por qué el atajo guardado no funciona, para el menú; `nil` si funciona o no hay atajo.
    private(set) var fallo: Fallo?

    init(accion: @escaping () -> Void) {
        self.accion = accion
        var tipo = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let estado = InstallEventHandler(GetApplicationEventTarget(), { _, _, contexto in
            guard let contexto else { return noErr }
            let atajo = Unmanaged<Atajo>.fromOpaque(contexto).takeUnretainedValue()
            MainActor.assumeIsolated { atajo.accion() }
            return noErr
        }, 1, &tipo, Unmanaged.passUnretained(self).toOpaque(), &manejador)  // Atajo vive lo que la app
        guard estado == noErr else {
            fallo = Fallo(L("El atajo de teclado no puede funcionar (Carbon \(estado)).", eu: "Teklatu-lasterbideak ezin du funtzionatu (Carbon \(estado)).",
                      en: "The keyboard shortcut can't work (Carbon \(estado))."))
            Registro.apuntar("atajo_fallo", fallo?.mensaje ?? "")
            return
        }
        registrar(Self.guardado)
    }

    /// La combinación guardada; `nil` si no hay atajo.
    static var guardado: Combinacion? {
        let d = UserDefaults.standard
        guard let texto = d.string(forKey: Clave.texto) else { return nil }
        return Combinacion(tecla: UInt32(d.integer(forKey: Clave.tecla)),
                           modificadores: UInt32(d.integer(forKey: Clave.modificadores)), texto: texto)
    }

    /// Activa y guarda una combinación (`nil` la quita). Si macOS no la acepta, no se guarda, sigue la anterior y
    /// devuelve el motivo.
    @discardableResult
    func cambiar(_ combinacion: Combinacion?) -> String? {
        if let error = registrar(combinacion) {
            registrar(Self.guardado)
            return error
        }
        let d = UserDefaults.standard
        if let combinacion {
            d.set(Int(combinacion.tecla), forKey: Clave.tecla)
            d.set(Int(combinacion.modificadores), forKey: Clave.modificadores)
            d.set(combinacion.texto, forKey: Clave.texto)
        } else {
            [Clave.tecla, Clave.modificadores, Clave.texto].forEach(d.removeObject(forKey:))
        }
        return nil
    }

    /// Graba la siguiente combinación con ⌥ o ⌃ y la guarda; Esc cancela. Mientras tanto el atajo actual no arma la
    /// alarma. `alTerminar` recibe el motivo si macOS no la acepta (entonces sigue la anterior).
    func grabar(alTerminar: @escaping (String?) -> Void) {
        guard monitor == nil else { return }
        registrar(nil)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] evento in
            let combinacion = Self.combinacion(de: evento)
            let esc = evento.keyCode == 53
            MainActor.assumeIsolated {
                guard let self else { return }
                if let combinacion {
                    self.quitarMonitor()
                    alTerminar(self.cambiar(combinacion))
                } else if esc {
                    self.cancelarGrabacion()
                    alTerminar(nil)
                }
            }
            return nil
        }
    }

    /// Deja de grabar y vuelve a activar el atajo guardado. Si no se estaba grabando, no hace nada.
    func cancelarGrabacion() {
        guard quitarMonitor() else { return }
        registrar(Self.guardado)
    }

    /// `false` si no se estaba grabando.
    @discardableResult
    private func quitarMonitor() -> Bool {
        guard let monitor else { return false }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        return true
    }

    @discardableResult
    private func registrar(_ combinacion: Combinacion?) -> String? {
        if let registro { UnregisterEventHotKey(registro) }
        registro = nil
        fallo = nil
        guard manejador != nil else {
            return L("El atajo de teclado no puede funcionar.", eu: "Teklatu-lasterbideak ezin du funtzionatu.", en: "The keyboard shortcut can't work.")
        }
        guard let combinacion else { return nil }
        let estado = RegisterEventHotKey(combinacion.tecla, combinacion.modificadores,
                                         EventHotKeyID(signature: OSType(0x4D41_4C4D), id: 1),  // 'MALM'
                                         GetApplicationEventTarget(), 0, &registro)
        guard estado == noErr else {
            Registro.apuntar("atajo_fallo", "\(combinacion.texto): \(estado)")
            fallo = Fallo(L("macOS no acepta el atajo \(combinacion.texto) (quizá lo usa otra app).", eu: "macOSek ez du \(combinacion.texto) lasterbidea onartzen (agian beste app batek erabiliko du).",
                      en: "macOS doesn't accept the shortcut \(combinacion.texto) (another app may be using it)."))
            return fallo?.mensaje
        }
        return nil
    }

    /// Convierte una pulsación en combinación; exige ⌥ o ⌃ para no robar teclas normales ni atajos ⌘ de otras apps.
    private nonisolated static func combinacion(de evento: NSEvent) -> Combinacion? {
        let flags = evento.modifierFlags.intersection([.command, .option, .control, .shift])
        guard !flags.intersection([.option, .control]).isEmpty else { return nil }
        var carbon: UInt32 = 0
        var texto = ""
        if flags.contains(.control) { carbon |= UInt32(controlKey); texto += "⌃" }
        if flags.contains(.option) { carbon |= UInt32(optionKey); texto += "⌥" }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey); texto += "⇧" }
        if flags.contains(.command) { carbon |= UInt32(cmdKey); texto += "⌘" }
        texto += (evento.charactersIgnoringModifiers ?? "?").uppercased()
        return Combinacion(tecla: UInt32(evento.keyCode), modificadores: carbon, texto: texto)
    }
}
