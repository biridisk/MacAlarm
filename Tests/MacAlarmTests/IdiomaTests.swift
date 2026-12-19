import Foundation
import Testing
@testable import MacAlarm

/// `@Test(.enCastellano)`: los tests que comparan textos los quieren en castellano, sea cual sea el idioma del Mac.
struct EnCastellano: TestTrait, SuiteTrait, TestScoping {
    func provideScope(for test: Test, testCase: Test.Case?, performing function: @Sendable () async throws -> Void) async throws {
        try await Idioma.$forzado.withValue(.es) { try await function() }
    }
}

extension Trait where Self == EnCastellano {
    static var enCastellano: Self { EnCastellano() }
}

@Test func reconoceLosBotonesDeTodosLosIdiomas() {
    for orden in Orden.allCases {
        for idioma in Idioma.allCases {
            #expect(Orden(texto: orden.boton(idioma)) == orden, "\(orden) en \(idioma)")
        }
    }
}

@Test(.enCastellano) func lasLineasPartidasQuedanAlineadas() {
    let lineas = Telegram.textoSinBloqueo(nil).components(separatedBy: "\n")
    #expect(lineas.last == "\u{2003}\u{2002}la contraseña «inmediatamente»")
    #expect(Telegram.textoArmada(Vigilancia(sirena: true, enchufado: true)).components(separatedBy: "\n").count == 2,
            "armada va sin línea en blanco")
}

@Test func cadaIdiomaTieneSuTexto() {
    #expect(Idioma.eu.texto("Armar", eu: "Armatu", en: "Arm") == "Armatu")
    #expect(Idioma.en.texto("Armar", eu: "Armatu", en: "Arm") == "Arm")
}

@Test func elAvisoDeDormirseSoloVaDesarmada() {
    #expect(Telegram.textoDespierto(false, armada: true).components(separatedBy: "\n").count == 1)
    #expect(Telegram.textoDespierto(false, armada: false).components(separatedBy: "\n").count == 5)
}

@Test func unFalloSeEscribeEnElIdiomaDeCuandoSeMuestra() {
    let fallo = Fallo(L("Sin red", eu: "Sarerik gabe", en: "No network"))
    #expect(Idioma.$forzado.withValue(.eu) { fallo.mensaje } == "Sarerik gabe")
    #expect(Idioma.$forzado.withValue(.en) { fallo.localizedDescription } == "No network")
}

@Test func desarmadaAvisaSiElMacSeDormira() {
    #expect(Telegram.textoDesarmada(seDormira: false).components(separatedBy: "\n").count == 1)
    #expect(Telegram.textoDesarmada(seDormira: true).components(separatedBy: "\n").count == 4)
}
