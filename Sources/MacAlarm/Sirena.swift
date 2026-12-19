import AVFoundation
import CoreAudio

/// Sirena de la alarma. Suena siempre por los altavoces internos, sin silencio y a volumen máximo, aunque haya
/// auriculares de cable o Bluetooth: con auriculares de cable conectados, el Mac solo da sonido por los altavoces si
/// son la salida del sistema (comprobado en el M4; dirigir el audio a ellos no basta), así que mientras suena los
/// fija como salida. Al parar deja la salida, el volumen y el silencio como estaban.
///
/// Un único paso, `mantener`, hace todo y se repite cada medio segundo desde que se inicia: busca los altavoces,
/// guarda una vez el estado del usuario, impone salida, volumen y silencio, comprueba que han quedado y arranca o
/// rearranca el audio. Así un fallo al empezar o a mitad (audio ocupado, auriculares que entran o salen) se reintenta
/// solo, y el último problema queda en `fallo` para el menú y una vez en el registro.
@MainActor
final class Sirena {
    nonisolated static let sonidoSirena = "Sirena"
    private static let carpetaSonidos = "/System/Library/Sounds"
    /// UID de los altavoces internos de los Mac con Apple Silicon (comprobado en el MacBook Air M4).
    private static let uidAltavoces = "BuiltInSpeakerDevice"

    /// Sonidos que se pueden elegir: la sirena generada por la app y los del sistema.
    static func sonidos() -> [String] {
        let sistema = (try? FileManager.default.contentsOfDirectory(atPath: carpetaSonidos)) ?? []
        return [sonidoSirena] + sistema.filter { $0.hasSuffix(".aiff") }.map { String($0.dropLast(5)) }.sorted()
    }

    /// Nombre que se muestra de un sonido: la sirena generada, traducida; los del sistema, tal cual.
    static func nombre(_ sonido: String) -> String {
        sonido == sonidoSirena ? L("Sirena", eu: "Sirena", en: "Siren") : sonido
    }

    /// Estado del usuario antes de sonar; cada campo es `nil` si no se pudo leer (y entonces no se toca al parar).
    private struct Previo {
        let altavoces: AudioObjectID
        let salida: AudioObjectID?
        let volumen: Float32?
        let silencio: UInt32?
    }

    /// Recibe cada problema nuevo de la sirena (el mismo que queda en `fallo`).
    private let alFallar: (String) -> Void
    private var sonido = sonidoSirena
    private var temporizador: Timer?
    private var previo: Previo?
    private var motor: AVAudioEngine?
    private var reproductor: AVAudioPlayerNode?

    /// El problema actual de la sirena (no suena o no a tope), para el menú; `nil` si todo va bien.
    private(set) var fallo: Fallo?

    var sonando: Bool { temporizador != nil }

    init(alFallar: @escaping (String) -> Void) {
        self.alFallar = alFallar
    }

    func iniciar(sonido: String) {
        guard !sonando else { return }
        self.sonido = sonido
        let temporizador = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.mantener() }
        }
        RunLoop.main.add(temporizador, forMode: .common)
        self.temporizador = temporizador
        mantener()
    }

    func parar() {
        temporizador?.invalidate()
        temporizador = nil
        motor?.stop()
        motor = nil
        reproductor = nil
        if let previo {
            var sinRestaurar: [String] = []
            if let volumen = previo.volumen,
               Self.escribir(previo.altavoces, kAudioDevicePropertyVolumeScalar, volumen) != noErr { sinRestaurar.append("volumen") }
            if let silencio = previo.silencio,
               Self.escribir(previo.altavoces, kAudioDevicePropertyMute, silencio) != noErr { sinRestaurar.append("silencio") }
            // Si esa salida ya no existe (auriculares quitados), macOS lo rechaza y se queda en los altavoces.
            if let salida = previo.salida, salida != previo.altavoces,
               Self.escribir(Self.sistema, kAudioHardwarePropertyDefaultOutputDevice, salida) != noErr { sinRestaurar.append("salida") }
            if !sinRestaurar.isEmpty { Registro.apuntar("sirena_no_restaurado", sinRestaurar.joined(separator: ", ")) }
        }
        previo = nil
        fallo = nil
    }

    private func mantener() {
        do {
            let altavoces = try Self.buscarAltavoces()
            if previo == nil {
                previo = Previo(
                    altavoces: altavoces,
                    salida: Self.leer(Self.sistema, kAudioHardwarePropertyDefaultOutputDevice, AudioObjectID(0)),
                    volumen: Self.leer(altavoces, kAudioDevicePropertyVolumeScalar, Float32(0)),
                    silencio: Self.leer(altavoces, kAudioDevicePropertyMute, UInt32(0)))
            }
            try imponer(en: altavoces)
            if motor?.isRunning != true || reproductor?.isPlaying != true {
                if motor != nil { Registro.apuntar("sirena_rearrancada") }
                try arrancarMotor(en: altavoces)
            }
            anotar(nil)
        } catch {
            anotar(Fallo(error.localizedDescription))
        }
    }

    /// Fija los altavoces como salida, sin silencio y al máximo, y comprueba que ha quedado así.
    private func imponer(en altavoces: AudioObjectID) throws {
        if Self.leer(Self.sistema, kAudioHardwarePropertyDefaultOutputDevice, AudioObjectID(0)) != altavoces {
            Self.escribir(Self.sistema, kAudioHardwarePropertyDefaultOutputDevice, altavoces)
        }
        Self.escribir(altavoces, kAudioDevicePropertyMute, UInt32(0))
        Self.escribir(altavoces, kAudioDevicePropertyVolumeScalar, Float32(1))

        var mal: [String] = []
        if Self.leer(Self.sistema, kAudioHardwarePropertyDefaultOutputDevice, AudioObjectID(0)) != altavoces {
            mal.append(L("no son la salida", eu: "ez dira irteera", en: "not the output"))
        }
        if Self.leer(altavoces, kAudioDevicePropertyMute, UInt32(0)) != 0 { mal.append(L("siguen silenciados", eu: "isilduta jarraitzen dute", en: "still muted")) }
        if (Self.leer(altavoces, kAudioDevicePropertyVolumeScalar, Float32(0)) ?? 0) < 0.99 {
            mal.append(L("no están al máximo", eu: "ez daude bolumen maximoan", en: "not at full volume"))
        }
        let detalle = mal.joined(separator: ", ")
        if !mal.isEmpty { throw Fallo(L("Altavoces", eu: "Bozgorailuak", en: "Speakers") + ": \(detalle).") }
    }

    /// Arranca un motor nuevo y, solo si va bien, sustituye al anterior.
    private func arrancarMotor(en altavoces: AudioObjectID) throws {
        let nuevo = AVAudioEngine()
        do {
            try nuevo.outputNode.auAudioUnit.setDeviceID(altavoces)
        } catch {
            throw Fallo(L("No se puede dirigir el sonido a los altavoces: \(error.localizedDescription)", eu: "Ezin da soinua bozgorailuetara zuzendu: \(error.localizedDescription)",
                                  en: "Can't route the sound to the speakers: \(error.localizedDescription)"))
        }
        let buffer = try cargarSonido()
        let nuevoReproductor = AVAudioPlayerNode()
        nuevo.attach(nuevoReproductor)
        nuevo.connect(nuevoReproductor, to: nuevo.mainMixerNode, format: buffer.format)
        nuevo.mainMixerNode.outputVolume = 1
        do {
            try nuevo.start()
        } catch {
            throw Fallo(L("No se puede arrancar el audio: \(error.localizedDescription)", eu: "Ezin da audioa abiarazi: \(error.localizedDescription)",
                                  en: "Can't start the audio: \(error.localizedDescription)"))
        }
        nuevoReproductor.scheduleBuffer(buffer, at: nil, options: .loops)
        nuevoReproductor.play()
        motor?.stop()
        motor = nuevo
        reproductor = nuevoReproductor
    }

    /// Guarda el problema actual y lo apunta en el registro solo cuando cambia.
    private func anotar(_ nuevo: Fallo?) {
        guard nuevo?.mensaje != fallo?.mensaje else { return }
        fallo = nuevo
        Registro.apuntar(nuevo == nil ? "sirena_ok" : "sirena_fallo", nuevo?.mensaje ?? "")
        if let nuevo { alFallar(nuevo.mensaje) }
    }


    private func cargarSonido() throws -> AVAudioPCMBuffer {
        guard sonido != Self.sonidoSirena else { return Self.sirenaGenerada() }
        let url = URL(fileURLWithPath: "\(Self.carpetaSonidos)/\(sonido).aiff")
        do {
            let archivo = try AVAudioFile(forReading: url)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: archivo.processingFormat, frameCapacity: AVAudioFrameCount(archivo.length)) else {
                let sonido = sonido
                throw Fallo(L("No hay memoria para el sonido «\(sonido)».", eu: "Ez dago memoriarik «\(sonido)» soinurako.", en: "Not enough memory for the sound “\(sonido)”."))
            }
            try archivo.read(into: buffer)
            return buffer
        } catch let fallo as Fallo {
            throw fallo
        } catch {
            // Un sonido del sistema que ya no existe no puede dejar la alarma muda: se usa la sirena.
            Registro.apuntar("sirena_sonido_no_disponible", "\(sonido): \(error.localizedDescription)")
            sonido = Self.sonidoSirena
            return Self.sirenaGenerada()
        }
    }

    /// Sirena de 1,2 s que sube de 650 a 1500 Hz y vuelve a bajar, con la onda saturada para que suene más fuerte.
    private static func sirenaGenerada() -> AVAudioPCMBuffer {
        let frecuenciaMuestreo = 44_100.0
        let muestras = AVAudioFrameCount(frecuenciaMuestreo * 1.2)
        let formato = AVAudioFormat(standardFormatWithSampleRate: frecuenciaMuestreo, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: formato, frameCapacity: muestras)!
        buffer.frameLength = muestras
        let datos = buffer.floatChannelData![0]
        var fase = 0.0
        for i in 0..<Int(muestras) {
            let t = Double(i) / Double(muestras)          // 0…1 a lo largo del ciclo
            let barrido = t < 0.5 ? t * 2 : (1 - t) * 2   // sube y baja
            fase += 2 * .pi * (650 + 850 * barrido) / frecuenciaMuestreo
            datos[i] = Float(tanh(3 * sin(fase)) * 0.95)
        }
        return buffer
    }

    // MARK: CoreAudio

    private static let sistema = AudioObjectID(kAudioObjectSystemObject)

    private static func buscarAltavoces() throws -> AudioObjectID {
        var direccion = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslateUIDToDevice, mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var uid = uidAltavoces as CFString
        var dispositivo = AudioObjectID(kAudioObjectUnknown)
        var tamaño = UInt32(MemoryLayout<AudioObjectID>.size)
        let estado = withUnsafeMutablePointer(to: &uid) { puntero in
            AudioObjectGetPropertyData(sistema, &direccion, UInt32(MemoryLayout<CFString>.size), puntero, &tamaño, &dispositivo)
        }
        guard estado == noErr, dispositivo != kAudioObjectUnknown else {
            throw Fallo(L("No se encuentran los altavoces internos del Mac.", eu: "Ez daude Mac-en barne-bozgorailuak.", en: "The Mac's built-in speakers can't be found."))
        }
        return dispositivo
    }

    private static func direccion(_ objeto: AudioObjectID, _ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector, mScope: objeto == sistema ? kAudioObjectPropertyScopeGlobal : kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
    }

    /// `nil` si CoreAudio no lo deja leer.
    private static func leer<T: BitwiseCopyable>(_ objeto: AudioObjectID, _ selector: AudioObjectPropertySelector, _ inicial: T) -> T? {
        var direccion = direccion(objeto, selector)
        var valor = inicial
        var tamaño = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(objeto, &direccion, 0, nil, &tamaño, &valor) == noErr ? valor : nil
    }

    @discardableResult
    private static func escribir<T: BitwiseCopyable>(_ objeto: AudioObjectID, _ selector: AudioObjectPropertySelector, _ valor: T) -> OSStatus {
        var direccion = direccion(objeto, selector)
        var valor = valor
        return AudioObjectSetPropertyData(objeto, &direccion, 0, nil, UInt32(MemoryLayout<T>.size), &valor)
    }
}
