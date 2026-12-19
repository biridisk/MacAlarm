import Foundation

/// `pmset disablesleep` (sin él, el Mac se suspende al cerrar la tapa y la alarma no puede sonar ni avisar).
/// Se ejecuta con `sudo -n` gracias a la regla de `/etc/sudoers.d/macalarm`, limitada a estos dos comandos.
/// El vigía lo restaura si la app muere con la alarma armada.
enum Reposo {

    /// Activa (`true`, el Mac no se suspende) o desactiva `disablesleep`.
    static func fijarDisablesleep(_ activo: Bool) throws {
        let (codigo, salida) = try ejecutar("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "disablesleep", activo ? "1" : "0"])
        guard codigo == 0 else {
            throw Fallo((activo
                ? L("No se puede desactivar el reposo del Mac", eu: "Ezin da Mac-en atsedena desaktibatu", en: "Can't turn off the Mac's sleep")
                : L("No se puede restaurar el reposo del Mac", eu: "Ezin da Mac-en atsedena berrezarri", en: "Can't restore the Mac's sleep"))
                + " (pmset: \(salida)). "
                + L("Comprueba la regla de /etc/sudoers.d/macalarm.", eu: "Egiaztatu /etc/sudoers.d/macalarm erregela.", en: "Check the rule in /etc/sudoers.d/macalarm."))
        }
    }

    /// Apaga la pantalla (`pmset displaysleepnow`, sin sudo); con la contraseña exigida al momento, queda bloqueada.
    static func apagarPantalla() throws {
        let (codigo, salida) = try ejecutar("/usr/bin/pmset", ["displaysleepnow"])
        guard codigo == 0 else { throw Fallo(L("No se puede apagar la pantalla (pmset: \(salida)).", eu: "Pantaila ezin da itzali (pmset: \(salida)).",
                                                       en: "Can't turn off the display (pmset: \(salida)).")) }
    }

    /// Si macOS pide la contraseña «inmediatamente» al bloquear (`sysadminctl -screenLock status`, sin sudo). Si no,
    /// la pantalla puede apagarse sin quedar bloqueada y la alarma se queda en espera sin vigilar.
    static func bloqueoInmediato() throws -> Bool {
        let (codigo, salida) = try ejecutar("/usr/sbin/sysadminctl", ["-screenLock", "status"])
        guard codigo == 0, salida.contains("screenLock delay is") else {
            throw Fallo(L("No se puede saber si macOS pide la contraseña al bloquear (sysadminctl, código \(codigo)).", eu: "Ezin da jakin macOSek pasahitza eskatzen duen blokeatzean (sysadminctl, \(codigo) kodea).",
                                  en: "Can't tell whether macOS requires the password when locking (sysadminctl, code \(codigo))."))
        }
        return salida.contains("screenLock delay is immediate")
    }

    // MARK: Vigía

    static let argumentoVigia = "--vigia"

    /// Lanza este mismo ejecutable como vigía de este proceso. La app lo termina al desarmar.
    static func lanzarVigia() throws -> Process {
        let vigia = Process()
        guard let ejecutable = Bundle.main.executableURL else {
            throw Fallo(L("No se encuentra el ejecutable de la app para lanzar el vigía del reposo.", eu: "Atsedeneko jagolea jaurtitzeko app-aren exekutagarria ez dago.",
                                  en: "The app's executable can't be found to launch the sleep watchdog."))
        }
        vigia.executableURL = ejecutable
        vigia.arguments = [argumentoVigia, String(getpid())]
        do { try vigia.run() } catch {
            throw Fallo(L("No se puede lanzar el vigía del reposo: \(error.localizedDescription)", eu: "Atsedeneko jagolea ezin da jaurti: \(error.localizedDescription)",
                                  en: "Can't launch the sleep watchdog: \(error.localizedDescription)"))
        }
        return vigia
    }

    /// Punto de entrada del vigía: espera a que muera la app (también por cierre forzado, que no mata a los hijos)
    /// y restaura el reposo. Si falla, lo recoge `Despierto` en el siguiente inicio de la app.
    static func vigilar(pid: pid_t) -> Never {
        let fuente = DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit, queue: .main)
        fuente.setEventHandler { restaurarYSalir() }
        fuente.resume()
        if kill(pid, 0) != 0 && errno == ESRCH { restaurarYSalir() }  // la app murió antes de empezar a vigilarla
        dispatchMain()
    }

    private static func restaurarYSalir() -> Never {
        do {
            try fijarDisablesleep(false)
            exit(0)
        } catch {
            Registro.apuntar("vigia_fallo", error.localizedDescription)
            exit(1)
        }
    }

    private static func ejecutar(_ ruta: String, _ argumentos: [String]) throws -> (Int32, String) {
        let proceso = Process()
        proceso.executableURL = URL(fileURLWithPath: ruta)
        proceso.arguments = argumentos
        let tubo = Pipe()
        proceso.standardOutput = tubo
        proceso.standardError = tubo
        do { try proceso.run() } catch {
            throw Fallo(L("No se puede ejecutar \(ruta): \(error.localizedDescription)", eu: "Ezin da exekutatu \(ruta): \(error.localizedDescription)",
                                  en: "Can't run \(ruta): \(error.localizedDescription)"))
        }
        let datos = tubo.fileHandleForReading.readDataToEndOfFile()
        proceso.waitUntilExit()
        let salida = String(decoding: datos, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return (proceso.terminationStatus, salida)
    }
}

/// Mantiene el Mac despierto: `disablesleep` y el vigía que lo restaura si la app muere, siempre juntos. Vive lo que
/// la app.
@MainActor
final class Despierto {
    /// Problema del reposo para el menú: no se ha podido restaurar o el vigía no se ha podido relanzar.
    private(set) var fallo: Fallo?
    /// Vigía del reposo; existe mientras el Mac está despierto.
    private var vigia: Process?
    /// Restauración en curso; `encender` la espera para que no se crucen los `pmset`.
    private var restauracion: Task<Void, Never>?

    /// Al iniciar no hay alarma armada (y solo corre una copia de la app): si `disablesleep` quedó activo
    /// (crash, vigía fallido), se restaura, sin leer antes `pmset -g`.
    init() {
        restauracion = Task { await restaurar() }
    }

    var activo: Bool { vigia != nil }

    /// Activa `disablesleep` y lanza el vigía. Si ya estaba despierto, no hace nada.
    func encender() async throws {
        guard vigia == nil else { return }
        await restauracion?.value
        do {
            try await Self.fijarDisablesleep(true)
            vigia = try lanzarVigia()
        } catch {
            await restaurar()  // por si `pmset` lo aplicó aunque diga que no
            throw error
        }
        fallo = nil
    }

    /// Deshace `encender`. Si no estaba despierto, no hace nada.
    func apagar() {
        guard terminarVigia() else { return }
        restauracion = Task { await restaurar() }
    }

    /// Al salir de la app (también al cerrar sesión, que puede matar al vigía antes que a la app): restaura ya, sin
    /// esperar, aunque no estuviera despierto (una restauración de `apagar` puede no haber terminado). Si falla, el
    /// vigía sigue vivo para reintentarlo cuando la app muera.
    func apagarAlSalir() {
        do {
            try Reposo.fijarDisablesleep(false)
            terminarVigia()
        } catch {
            Registro.apuntar("reposo_no_restaurado", error.localizedDescription)
        }
    }

    /// Termina el vigía; `false` si no estaba despierto.
    @discardableResult
    private func terminarVigia() -> Bool {
        guard let vigia else { return false }
        vigia.terminate()  // su terminationHandler ve que ya no es el vigía actual y no avisa
        self.vigia = nil
        fallo = nil
        return true
    }

    /// Desactiva `disablesleep`; si falla, queda a la vista en el menú hasta que una restauración salga bien.
    private func restaurar() async {
        do {
            try await Self.fijarDisablesleep(false)
            fallo = nil
        } catch {
            fallo = Fallo(error.localizedDescription + " "
                + L("El Mac no se dormirá con la tapa cerrada; MacAlarm lo reintentará al abrirse.", eu: "Mac ez da lokartuko pantaila itxita; MacAlarm berriz saiatuko da irekitzen denean.",
                    en: "The Mac won't sleep with the lid closed; MacAlarm will retry when it opens."))
            Registro.apuntar("reposo_no_restaurado", error.localizedDescription)
        }
    }

    private func lanzarVigia() throws -> Process {
        let nuevo = try Reposo.lanzarVigia()
        let pid = nuevo.processIdentifier
        nuevo.terminationHandler = { [weak self] _ in
            Task { @MainActor in self?.vigiaTerminado(pid) }
        }
        return nuevo
    }

    /// Si el vigía actual muere, el reposo ya no se restauraría tras un cierre forzado de la app: se lanza otro.
    private func vigiaTerminado(_ pid: pid_t) {
        guard vigia?.processIdentifier == pid else { return }
        Registro.apuntar("vigia_terminado")
        do {
            vigia = try lanzarVigia()
            fallo = nil
        } catch {
            fallo = Fallo(L("El vigía del reposo se ha cerrado y no se puede relanzar (\(error.localizedDescription)): si MacAlarm se cerrase de golpe, el Mac no volvería a dormirse.", eu: "Atsedeneko jagolea itxi egin da eta ezin da berriz abiarazi (\(error.localizedDescription)): MacAlarm bat-batean itxiko balitz, Mac ez litzateke berriro lokartuko.",
                      en: "The sleep watchdog has closed and can't be relaunched (\(error.localizedDescription)): if MacAlarm crashed, the Mac wouldn't go back to sleep."))
        }
    }

    /// `pmset` fuera del hilo principal: su espera haría girar el run loop y entrarían eventos a mitad de armar.
    private static func fijarDisablesleep(_ activo: Bool) async throws {
        try await Task.detached { try Reposo.fijarDisablesleep(activo) }.value
    }
}
