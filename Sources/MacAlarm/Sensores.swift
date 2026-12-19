import CoreGraphics
import Foundation
import IOKit
import IOKit.ps

/// Escucha la tapa y el adaptador y los entrega como eventos de la alarma, en el hilo principal, y avisa cuando
/// macOS dice que la pantalla se ha bloqueado o desbloqueado. Escucha siempre: la máquina de estados ignora lo que no
/// toca. Vive lo que vive la app.
@MainActor
final class Sensores {

    /// Mensaje de IOPMrootDomain al cambiar la tapa (`kIOPMMessageClamshellStateChange`, macro no importada a Swift);
    /// el bit 0 del argumento indica tapa cerrada. Llega también con cada cambio de alimentación.
    private static let mensajeTapa: UInt32 = 0xE003_4100

    private let alEvento: (Evento) -> Void
    private(set) var tapaCerrada: Bool
    private var enchufado: Bool
    private var notificadorTapa: io_object_t = 0
    private var observadores: [NSObjectProtocol] = []

    /// `alAvisoPantalla`: macOS dice que la pantalla ha cambiado. Cualquier proceso puede publicar ese aviso y con
    /// Touch ID llega antes de que la sesión cambie, así que quien lo recibe lee el estado real (`pantallaBloqueada`).
    init(alEvento: @escaping (Evento) -> Void, alAvisoPantalla: @escaping () -> Void) throws {
        self.alEvento = alEvento
        enchufado = Sensores.estaEnchufado() ?? false
        let raiz = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard raiz != 0 else { throw Fallo(L("No se encuentra IOPMrootDomain: no se puede vigilar la tapa.", eu: "Ez dago IOPMrootDomain: ezin da pantaila zaindu.",
                                                   en: "IOPMrootDomain not found: the lid can't be watched.")) }
        defer { IOObjectRelease(raiz) }
        guard let cerrada = IORegistryEntryCreateCFProperty(raiz, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? Bool else { throw Fallo(L("No se puede leer el estado de la tapa.", eu: "Ezin da pantailaren egoera irakurri.", en: "Can't read the lid state.")) }
        tapaCerrada = cerrada

        // `passUnretained`: quien crea Sensores lo guarda toda la vida de la app. Nada queda registrado hasta que
        // todo lo que puede fallar ha salido bien, para no dejar avisos apuntando a un objeto ya liberado.
        let contexto = Unmanaged.passUnretained(self).toOpaque()
        guard let fuenteAdaptador = IOPSNotificationCreateRunLoopSource({ contexto in
            guard let contexto else { return }
            let sensores = Unmanaged<Sensores>.fromOpaque(contexto).takeUnretainedValue()
            MainActor.assumeIsolated { sensores.alimentacionCambiada() }
        }, contexto)?.takeRetainedValue() else {
            throw Fallo(L("No se puede vigilar el adaptador de corriente.", eu: "Kargagailua ezin da zaindu.", en: "Can't watch the power charger."))
        }
        guard let puerto = IONotificationPortCreate(kIOMainPortDefault) else {
            throw Fallo(L("No se puede crear el puerto de notificaciones de IOKit.", eu: "Ezin da IOKit jakinarazpen-ataka sortu.",
                                   en: "Can't create the IOKit notification port."))
        }
        let r = IOServiceAddInterestNotification(puerto, raiz, kIOGeneralInterest, { contexto, _, tipo, argumento in
            guard tipo == Sensores.mensajeTapa, let contexto else { return }
            let cerrada = UInt(bitPattern: argumento) & 1 != 0
            let sensores = Unmanaged<Sensores>.fromOpaque(contexto).takeUnretainedValue()
            MainActor.assumeIsolated { sensores.tapa(cerrada: cerrada) }
        }, contexto, &notificadorTapa)
        guard r == KERN_SUCCESS else {
            IONotificationPortDestroy(puerto)
            throw Fallo(L("No se puede vigilar la tapa (IOKit \(r)).", eu: "Ezin da pantaila zaindu (IOKit \(r)).", en: "Can't watch the lid (IOKit \(r))."))
        }
        // `.commonModes`: con `.defaultMode` los avisos no llegan mientras el menú de la barra está abierto.
        CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(puerto).takeUnretainedValue(), .commonModes)
        CFRunLoopAddSource(CFRunLoopGetMain(), fuenteAdaptador, .commonModes)

        let centro = DistributedNotificationCenter.default()
        for nombre in ["com.apple.screenIsLocked", "com.apple.screenIsUnlocked"] {
            observadores.append(centro.addObserver(forName: .init(nombre), object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { alAvisoPantalla() }
            })
        }
    }

    /// Si nadie puede usar ahora esta sesión sin Touch ID o contraseña: pantalla bloqueada, o la sesión no está en
    /// pantalla (otro usuario ha entrado con el cambio rápido). `nil` si no se puede leer: no se sabe, y pasar de
    /// bloqueada a desbloqueada desarma.
    static func pantallaBloqueada() -> Bool? {
        guard let sesion = CGSessionCopyCurrentDictionary() as? [String: Any] else { return nil }
        return sesion["CGSSessionScreenIsLocked"] as? Bool ?? false || sesion[kCGSessionOnConsoleKey] as? Bool != true
    }

    /// Si el Mac se alimenta ahora del adaptador; `nil` si macOS no lo dice.
    static func estaEnchufado() -> Bool? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let tipo = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() else { return nil }
        return (tipo as String) == kIOPSACPowerValue
    }

    private func tapa(cerrada: Bool) {
        defer { tapaCerrada = cerrada }
        if cerrada != tapaCerrada { alEvento(cerrada ? .disparo(.tapa) : .aperturaTapa) }
    }

    private func alimentacionCambiada() {
        guard let ahora = Sensores.estaEnchufado() else { return }  // lectura fallida: no es una desconexión
        defer { enchufado = ahora }
        if enchufado != ahora { alEvento(ahora ? .enchufe : .disparo(.adaptador)) }
    }
}
