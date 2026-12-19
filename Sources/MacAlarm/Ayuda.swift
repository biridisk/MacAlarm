import SwiftUI

/// Muestra `Ayuda-<idioma>.md` (copiadas en el .app por compilar.sh) en el idioma de Ajustes: títulos #, ##, listas
/// «- », bloques sangrados con 4 espacios (comandos) y párrafos con negritas y `código`.
struct VistaAyuda: View {
    @AppStorage(Ajustes.Clave.idioma) private var idioma = Idioma.delSistema

    private var bloques: [Bloque] {
        let nombre = "Ayuda-\(idioma.rawValue)"
        guard let url = Bundle.main.url(forResource: nombre, withExtension: "md"),
              let texto = try? String(contentsOf: url, encoding: .utf8) else {
            return [.parrafo(L("No se encuentra la ayuda dentro de la app (\(nombre).md). Vuelve a compilarla con compilar.sh.",
                               eu: "Laguntza ez dago app-aren barruan (\(nombre).md). Konpilatu berriro compilar.sh-rekin.", en: "The help file is missing from the app (\(nombre).md). Rebuild it with compilar.sh."))]
        }
        return Bloque.leer(texto)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(bloques.enumerated()), id: \.offset) { _, bloque in
                    switch bloque {
                    case .titulo(let t): Text(t).font(.title).bold()
                    case .seccion(let t): Text(t).font(.title2).bold().padding(.top, 8)
                    case .parrafo(let t): Text(Bloque.enLinea(t))
                    case .punto(let t): Text(Bloque.enLinea("•  " + t)).padding(.leading, 12)
                    case .codigo(let t):
                        Text(t).font(.system(.body, design: .monospaced)).textSelection(.enabled)
                            .padding(8).frame(maxWidth: .infinity, alignment: .leading)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minWidth: 560, minHeight: 600)
        .navigationTitle(L("Ayuda de MacAlarm", eu: "MacAlarm laguntza", en: "MacAlarm Help"))
    }

    enum Bloque {
        case titulo(String), seccion(String), parrafo(String), punto(String), codigo(String)

        static func enLinea(_ texto: String) -> AttributedString {
            (try? AttributedString(markdown: texto)) ?? AttributedString(texto)
        }

        /// Las líneas seguidas de un párrafo o de un punto se juntan; una línea en blanco los separa.
        static func leer(_ texto: String) -> [Bloque] {
            var bloques: [Bloque] = []
            var actual: Bloque?
            func cerrar() { if let actual { bloques.append(actual) }; actual = nil }
            for linea in texto.components(separatedBy: "\n") {
                if linea.hasPrefix("    ") {
                    let codigo = String(linea.dropFirst(4))
                    if case .codigo(let previo)? = actual { actual = .codigo(previo + "\n" + codigo) } else { cerrar(); actual = .codigo(codigo) }
                } else if linea.trimmingCharacters(in: .whitespaces).isEmpty {
                    cerrar()
                } else if linea.hasPrefix("## ") {
                    cerrar(); bloques.append(.seccion(String(linea.dropFirst(3))))
                } else if linea.hasPrefix("# ") {
                    cerrar(); bloques.append(.titulo(String(linea.dropFirst(2))))
                } else if linea.hasPrefix("- ") {
                    cerrar(); actual = .punto(String(linea.dropFirst(2)))
                } else {
                    let resto = linea.trimmingCharacters(in: .whitespaces)
                    switch actual {
                    case .parrafo(let previo)?: actual = .parrafo(previo + " " + resto)
                    case .punto(let previo)?: actual = .punto(previo + " " + resto)
                    default: cerrar(); actual = .parrafo(resto)
                    }
                }
            }
            cerrar()
            return bloques
        }
    }
}
