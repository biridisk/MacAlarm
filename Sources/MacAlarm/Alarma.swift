// Máquina de estados de la alarma, sin efectos: decide el estado siguiente y qué hay que hacer.
// Quien la usa ejecuta los efectos (sirena, Telegram, reposo).

enum Trigger: String, CaseIterable, Codable {
    case tapa, adaptador

    var descripcion: String {
        switch self {
        case .tapa: L("pantalla cerrada", eu: "pantaila itxita", en: "screen closed")
        case .adaptador: L("adaptador desconectado", eu: "kargagailua deskonektatuta", en: "charger unplugged")
        }
    }

    /// Qué se vigila cuando este es el activo: lo dicen el menú y los avisos de armado y de corriente.
    var vigilando: String {
        switch self {
        case .tapa: L("Vigilando con la pantalla", eu: "Pantailaren bidez zaintzen", en: "Watching the screen")
        case .adaptador: L("Vigilando con el adaptador", eu: "Kargagailuaren bidez zaintzen", en: "Watching the charger")
        }
    }
}

/// Lo que se vigila durante un armado: la corriente manda. Enchufado, el adaptador (la tapa da igual); sin enchufar,
/// la tapa.
struct Vigilancia: Equatable {
    let sirena: Bool
    /// Si el Mac está enchufado ahora; lo cambian los eventos `enchufe` y `disparo(.adaptador)`.
    var enchufado: Bool

    var activo: Trigger { enchufado ? .adaptador : .tapa }
}

enum Evento: Equatable {
    case armar(Vigilancia)
    /// Ya autenticado con Touch ID o contraseña.
    case desarmar
    case bloqueo
    /// `disparo(.adaptador)` es desenchufar; esto, enchufar.
    case enchufe
    /// `disparo(.tapa)` es cerrarla; esto, abrirla.
    case aperturaTapa
    case disparo(Trigger)
}

enum Efecto: Equatable {
    case avisar(Trigger)
    /// Aviso informativo: la tapa se ha abierto o cerrado sin hacer saltar la alarma.
    case informarTapa(cerrada: Bool)
    /// La corriente ha cambiado lo que se vigila: desde ahora, `vigila`; `silenciada` si enchufar ha parado la alarma.
    case avisarCorriente(vigila: Trigger, silenciada: Bool)
    /// Restaurar el reposo (salvo con «Siempre despierto»), terminar el vigía y avisar «Desarmada».
    case finVigilancia
}

/// Una alarma armada; desarmada es `nil` (`Alarma?`).
struct Alarma: Equatable {
    enum Fase: Equatable {
        /// Esperando a que se bloquee la pantalla para empezar a vigilar.
        case pendiente
        case armada
        case disparada(avisados: Set<Trigger>)
    }

    var vigilancia: Vigilancia
    var fase: Fase

    /// Si la sirena debe sonar: disparada y con la sirena activada en Ajustes. Quien la usa la enciende o la apaga
    /// cuando cambia (junto con la emergencia, que va aparte).
    var pideSirena: Bool {
        if case .disparada = fase { return vigilancia.sirena }
        return false
    }
}

extension Alarma? {
    /// Aplica un evento y devuelve los efectos que hay que ejecutar. Los eventos que no vienen al caso se ignoran.
    mutating func aplicar(_ evento: Evento) -> [Efecto] {
        guard var alarma = self else {
            if case .armar(let v) = evento { self = Alarma(vigilancia: v, fase: .pendiente) }
            return []
        }
        let efectos = alarma.reaccionar(evento)
        self = efectos.contains(.finVigilancia) ? nil : alarma
        return efectos
    }
}

private extension Alarma {
    /// Lo que hace un evento con la alarma armada; `.finVigilancia` la desarma.
    mutating func reaccionar(_ evento: Evento) -> [Efecto] {
        switch evento {
        case .armar:  // ya armada
            return []

        case .desarmar:
            return [.finVigilancia]

        case .bloqueo:
            if fase == .pendiente { fase = .armada }
            return []

        // Enchufar pasa a vigilar el adaptador y, si había saltado (por lo que sea), la calla: la corriente manda.
        case .enchufe:
            guard !vigilancia.enchufado else { return [] }
            vigilancia.enchufado = true
            guard case .disparada = fase else { return [.avisarCorriente(vigila: .adaptador, silenciada: false)] }
            fase = .armada
            return [.avisarCorriente(vigila: .adaptador, silenciada: true)]

        // En espera, abrir o cerrar la tapa no cuenta: quien lo hace eres tú, y la app bloquea la pantalla (Coordinador).
        case .aperturaTapa:
            return fase == .pendiente ? [] : [.informarTapa(cerrada: false)]

        case .disparo(let t):
            let vigilado = t == vigilancia.activo
            if t == .adaptador { vigilancia.enchufado = false }  // sin corriente, vuelve a contar la tapa
            let avisados: Set<Trigger>
            switch fase {
            // En espera nada salta, pero desenchufar cambia lo vigilado y se dice, como al enchufar.
            case .pendiente: return vigilado && t == .adaptador ? [.avisarCorriente(vigila: .tapa, silenciada: false)] : []
            case .armada: avisados = []
            case .disparada(let ya): avisados = ya
            }
            guard vigilado, !avisados.contains(t) else {
                // La tapa que no hace saltar (no cuenta o ya avisó) se informa.
                return t == .tapa ? [.informarTapa(cerrada: true)] : []
            }
            fase = .disparada(avisados: avisados.union([t]))
            return [.avisar(t)]
        }
    }
}
