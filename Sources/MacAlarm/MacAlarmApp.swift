import SwiftUI

/// Entrada: el mismo ejecutable hace de app o de vigía del reposo (`--vigia <pid>`, ver Reposo).
@main
enum Entrada {
    static func main() {
        let argumentos = CommandLine.arguments
        if argumentos.count == 3, argumentos[1] == Reposo.argumentoVigia, let pid = pid_t(argumentos[2]) {
            Reposo.vigilar(pid: pid)
        }
        // Una sola copia: una segunda restauraría el reposo con la primera armada. Sin paquete (`swift run`) no se
        // podría saber si hay otra, así que no arranca.
        guard let identificador = Bundle.main.bundleIdentifier else {
            print("MacAlarm solo funciona como app (compílala e instálala con compilar.sh).")
            exit(1)
        }
        let otras = NSRunningApplication.runningApplications(withBundleIdentifier: identificador)
        if otras.contains(where: { $0 != NSRunningApplication.current }) { exit(0) }
        MacAlarmApp.main()
    }
}

/// Con una ventana de la app abierta (Ajustes, Ayuda), ⌘Q saldría sin autenticar: armada, no se sale.
final class Delegado: NSObject, NSApplicationDelegate {
    @MainActor static weak var coordinador: Coordinador?

    @MainActor func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let motivo = Self.coordinador?.motivoSinSalida else { return .terminateNow }
        Registro.apuntar("salida_bloqueada", motivo)
        Dialogo.avisarYa(L("No se puede salir", eu: "Ezin da irten", en: "Can't quit"), motivo)
        return .terminateCancel
    }

    @MainActor func applicationWillTerminate(_ notification: Notification) {
        Self.coordinador?.alSalir()
    }
}

struct MacAlarmApp: App {
    @NSApplicationDelegateAdaptor(Delegado.self) private var delegado
    @StateObject private var coordinador: Coordinador
    private let atajo: Atajo

    init() {
        let coordinador = Coordinador()
        _coordinador = StateObject(wrappedValue: coordinador)
        atajo = Atajo { coordinador.alternar() }
        Delegado.coordinador = coordinador
    }

    var body: some Scene {
        MenuBarExtra {
            MenuAlarma(coordinador: coordinador, atajo: atajo)
        } label: {
            Image(systemName: coordinador.alarma.icono)
        }
        Settings {
            VistaAjustes(coordinador: coordinador, atajo: atajo)
        }
        Window("MacAlarm", id: "ayuda") {  // título: el de VistaAyuda, en el idioma elegido
            VistaAyuda()
        }
        .defaultSize(width: 640, height: 760)
        .defaultLaunchBehavior(.suppressed)  // que no se abra sola al arrancar
    }
}
