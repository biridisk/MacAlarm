import Testing
@testable import MacAlarm

private func vigilancia(sirena: Bool = true, enchufado: Bool = false) -> Vigilancia {
    Vigilancia(sirena: sirena, enchufado: enchufado)
}

private func alarma(_ fase: Alarma.Fase, _ v: Vigilancia) -> Alarma? {
    Alarma(vigilancia: v, fase: fase)
}

@Suite("Qué vigila")
struct VigilanciaTests {
    @Test func laCorrienteManda() {
        #expect(vigilancia(enchufado: true).activo == .adaptador)
        #expect(vigilancia().activo == .tapa)
    }

    @Test(.enCastellano) func resumenDeLoQueVigila() {
        #expect(vigilancia().activo.vigilando == "Vigilando con la pantalla")
        #expect(vigilancia(enchufado: true).activo.vigilando == "Vigilando con el adaptador")
    }
}

@Suite("Estados")
struct AlarmaTests {

    @Test func armarEsperaAlBloqueo() {
        var e: Alarma? = nil
        #expect(e.aplicar(.armar(vigilancia())) == [])
        #expect(e == alarma(.pendiente, vigilancia()))
        #expect(e.aplicar(.disparo(.adaptador)) == [], "pendiente no vigila")
        #expect(e.aplicar(.disparo(.tapa)) == [], "cerrar la tapa en espera no salta")
        #expect(e == alarma(.pendiente, vigilancia()))
        _ = e.aplicar(.bloqueo)
        #expect(e == alarma(.armada, vigilancia()))
    }

    @Test func armadaIgnoraOtroBloqueo() {
        var e = alarma(.armada, vigilancia())
        #expect(e.aplicar(.bloqueo) == [])
        #expect(e == alarma(.armada, vigilancia()))
    }

    @Test func dispararIniciaSirenaYAvisa() {
        var e = alarma(.armada, vigilancia())
        #expect(e?.pideSirena == false)
        #expect(e.aplicar(.disparo(.tapa)) == [.avisar(.tapa)])
        #expect(e == alarma(.disparada(avisados: [.tapa]), vigilancia()))
        #expect(e?.pideSirena == true)
    }

    @Test func sinSirenaSoloAvisa() {
        var e = alarma(.armada, vigilancia(sirena: false, enchufado: true))
        #expect(e.aplicar(.disparo(.adaptador)) == [.avisar(.adaptador)])
        #expect(e?.pideSirena == false)
    }

    @Test func triggerInactivoNoDispara() {
        var e = alarma(.armada, vigilancia())
        #expect(e.aplicar(.disparo(.adaptador)) == [])
        #expect(e == alarma(.armada, vigilancia()))
    }

    @Test func disparadaAvisaUnaVezPorTipo() {
        var e = alarma(.armada, vigilancia(enchufado: true))
        _ = e.aplicar(.disparo(.adaptador))
        #expect(e.aplicar(.disparo(.adaptador)) == [], "el mismo trigger no se repite")
        #expect(e.aplicar(.disparo(.tapa)) == [.avisar(.tapa)], "sin corriente vuelve a contar la tapa")
        #expect(e.aplicar(.disparo(.tapa)) == [.informarTapa(cerrada: true)], "ya avisó: solo informa")
    }

    @Test func enchufadoLaTapaNoCuenta() {
        var e = alarma(.armada, vigilancia(enchufado: true))
        #expect(e.aplicar(.disparo(.tapa)) == [.informarTapa(cerrada: true)])
        #expect(e.aplicar(.aperturaTapa) == [.informarTapa(cerrada: false)])
        #expect(e == alarma(.armada, vigilancia(enchufado: true)))
    }

    @Test func enchufarArmadaPasaAVigilarElAdaptador() {
        var e = alarma(.armada, vigilancia())
        #expect(e.aplicar(.enchufe) == [.avisarCorriente(vigila: .adaptador, silenciada: false)])
        #expect(e == alarma(.armada, vigilancia(enchufado: true)))
        #expect(e.aplicar(.disparo(.tapa)) == [.informarTapa(cerrada: true)])
        #expect(e.aplicar(.disparo(.adaptador)) == [.avisar(.adaptador)])
        #expect(e?.pideSirena == true)
    }

    @Test func enchufarEnEsperaTambienCuenta() {
        var e = alarma(.pendiente, vigilancia())
        #expect(e.aplicar(.enchufe) == [.avisarCorriente(vigila: .adaptador, silenciada: false)])
        #expect(e == alarma(.pendiente, vigilancia(enchufado: true)))
        #expect(e.aplicar(.disparo(.adaptador)) == [.avisarCorriente(vigila: .tapa, silenciada: false)],
                "desenchufar en espera también se dice")
        #expect(e == alarma(.pendiente, vigilancia()))
    }

    @Test func reenchufarSilenciaAunqueHayaSaltadoLaTapaYSigueArmada() {
        var e = alarma(.armada, vigilancia(enchufado: true))
        _ = e.aplicar(.disparo(.adaptador))
        _ = e.aplicar(.disparo(.tapa))
        #expect(e.aplicar(.enchufe) == [.avisarCorriente(vigila: .adaptador, silenciada: true)])
        #expect(e == alarma(.armada, vigilancia(enchufado: true)))
        #expect(e?.pideSirena == false)
        #expect(e.aplicar(.disparo(.adaptador)) == [.avisar(.adaptador)], "desenchufar otra vez salta")
        #expect(e?.pideSirena == true)
    }

    @Test func enchufarCallaTambienLaTapa() {
        var e = alarma(.disparada(avisados: [.tapa]), vigilancia())
        #expect(e.aplicar(.enchufe) == [.avisarCorriente(vigila: .adaptador, silenciada: true)])
        #expect(e == alarma(.armada, vigilancia(enchufado: true)))
    }

    @Test func desarmadaIgnoraElEnchufe() {
        var e: Alarma? = nil
        #expect(e.aplicar(.enchufe) == [])
        #expect(e.aplicar(.disparo(.adaptador)) == [])
        #expect(e == nil)
    }

    @Test(arguments: [
        alarma(.pendiente, vigilancia()),
        alarma(.armada, vigilancia()),
        alarma(.disparada(avisados: [.tapa]), vigilancia()),
    ])
    func desarmarDesdeCualquierEstadoArmado(inicial: Alarma?) {
        var e = inicial
        #expect(e.aplicar(.desarmar) == [.finVigilancia])
        #expect(e == nil)
    }

    @Test func desarmadaIgnoraDesarmarBloqueoYDisparos() {
        var e: Alarma? = nil
        #expect(e.aplicar(.desarmar) == [])
        #expect(e.aplicar(.bloqueo) == [])
        #expect(e.aplicar(.disparo(.tapa)) == [])
        #expect(e.aplicar(.aperturaTapa) == [])
        #expect(e == nil)
    }

    @Test func armarYaArmadaNoCambiaNada() {
        var e = alarma(.armada, vigilancia())
        #expect(e.aplicar(.armar(vigilancia(enchufado: true))) == [])
        #expect(e == alarma(.armada, vigilancia()))
    }
}
