import ServiceManagement
import SwiftUI

// MARK: Menú de la barra

struct MenuAlarma: View {
    @ObservedObject var coordinador: Coordinador
    let atajo: Atajo
    @Environment(\.openSettings) private var abrirAjustes
    @Environment(\.openWindow) private var abrirVentana
    /// Solo para que el menú se vuelva a dibujar al cambiar de idioma (los textos los da `L`).
    @AppStorage(Ajustes.Clave.idioma) private var idioma = Idioma.delSistema

    var body: some View {
        Text(descripcion)
        if let vigilancia = coordinador.alarma?.vigilancia { Text(vigilancia.activo.vigilando) }
        ForEach(coordinador.problemas, id: \.self) { Text("⚠️ \($0)") }
        Divider()
        if coordinador.activa {
            Button(L("Desarmar Alarma…", eu: "Desarmatu Alarma…", en: "Disarm Alarm…")) { coordinador.desarmar() }.disabled(coordinador.ocupado)
        } else {
            Button(L("Armar Alarma", eu: "Armatu Alarma", en: "Arm Alarm")) { coordinador.armar() }.disabled(coordinador.ocupado)
        }
        Toggle(L("Siempre despierto", eu: "Beti esna", en: "Stay awake"), isOn: Binding(
            get: { coordinador.mantenerDespierto }, set: {
                coordinador.cambiarMantenerDespierto($0)
            }))
            .disabled(coordinador.ocupado)
        if coordinador.mantenerDespierto {
            Text(L("El Mac no se dormirá: se puede armar desde Telegram incluso con la pantalla cerrada", eu: "Mac ez da lokartuko: Telegrametik armatu daiteke pantaila itxita egon arren", en: "The Mac won't sleep: you can arm it from Telegram even with the screen closed"))
        }
        if let fallo = atajo.fallo {
            Text("⚠️ \(fallo.mensaje)")
        } else if let guardado = Atajo.guardado {
            Text(L("Atajo: \(guardado.texto)", eu: "Lasterbidea: \(guardado.texto)", en: "Shortcut: \(guardado.texto)"))
        }
        Divider()
        Button(L("Ajustes…", eu: "Ezarpenak…", en: "Settings…")) {
            NSApp.activate(ignoringOtherApps: true)
            abrirAjustes()
        }
        Button(L("Ayuda", eu: "Laguntza", en: "Help")) {
            NSApp.activate(ignoringOtherApps: true)
            abrirVentana(id: "ayuda")
        }
        Divider()
        Button(L("Salir", eu: "Irten", en: "Quit")) { NSApplication.shared.terminate(nil) }
            .disabled(coordinador.motivoSinSalida != nil)  // armada o con la emergencia, nadie debe apagarla así
    }

    private var descripcion: String {
        switch coordinador.alarma?.fase {
        case nil: L("Alarma desarmada", eu: "Alarma desarmatuta", en: "Alarm disarmed")
        case .pendiente?: L("Alarma armada: en espera de que se bloquee la pantalla", eu: "Alarma armatuta: pantaila blokeatzeko zain", en: "Alarm armed: waiting for the screen to lock")
        case .armada?: L("Alarma armada: vigilando", eu: "Alarma armatuta: zaintzen", en: "Alarm armed: watching")
        case .disparada(let avisados)?:
            L("¡HA SALTADO!", eu: "ALARMAK JO DU!", en: "TRIGGERED!") + " ("
                + Trigger.allCases.filter(avisados.contains).map(\.descripcion).joined(separator: L(" y ", eu: " eta ", en: " and "))
                + ")"
        }
    }
}

extension Alarma? {
    var icono: String {
        switch self?.fase {
        case nil: "shield"
        case .pendiente?, .armada?: "lock.shield.fill"
        case .disparada?: "exclamationmark.shield.fill"
        }
    }
}

// MARK: Ajustes

struct VistaAjustes: View {
    @ObservedObject var coordinador: Coordinador
    let atajo: Atajo

    @AppStorage(Ajustes.Clave.sirena) private var sirena = Ajustes.PorDefecto.sirena
    @AppStorage(Ajustes.Clave.sonido) private var sonido = Ajustes.PorDefecto.sonido
    @AppStorage(Ajustes.Clave.chatID) private var chatID = ""
    @AppStorage(Ajustes.Clave.idioma) private var idioma = Idioma.delSistema

    @State private var token = ""
    @State private var resultadoTelegram: String?
    @State private var enviando = false
    @State private var textoAtajo = Atajo.guardado?.texto
    @State private var grabando = false
    @State private var errorAtajo: String?
    @State private var errorArranque: String?

    var body: some View {
        Form {
            Section(L("Sirena", eu: "Sirena", en: "Siren")) {
                Toggle(L("Hacer sonar la sirena", eu: "Sirena joarazi", en: "Sound the siren"), isOn: $sirena)
                Picker(L("Sonido", eu: "Soinua", en: "Sound"), selection: $sonido) {
                    ForEach(Sirena.sonidos(), id: \.self) { Text(Sirena.nombre($0)).tag($0) }
                }
                Button(L("Probar 2 segundos (a todo volumen)", eu: "Probatu 2 segundo (bolumen osoan)", en: "Test for 2 seconds (full volume)")) { coordinador.probarSirena() }
                    .disabled(coordinador.alarma != nil)
                Text(L("Suena siempre por los altavoces del Mac a volumen máximo, aunque esté silenciado o con auriculares.", eu: "Mac-en bozgorailuetatik jotzen du beti, bolumen maximoan, ixilik edo entzungailuekin egon arren.", en: "It always plays through the Mac's speakers at full volume, even when muted or with headphones."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Telegram") {
                SecureField(L("Token del bot", eu: "Bot-aren tokena", en: "Bot token"), text: $token,
                            prompt: Text(L("Déjalo vacío para conservar el guardado", eu: "Hutsik utz ezazu gordetakoa mantentzeko", en: "Leave empty to keep the saved one")))
                TextField("Chat ID", text: $chatID)
                if chatID.trimmingCharacters(in: .whitespaces).hasPrefix("-") {
                    Text(L("Ese chat ID es de un grupo o canal: los avisos llegarán, pero las órdenes (armar, desarmar…) solo valen desde tu chat privado con el bot.", eu: "Chat ID hori talde edo kanal batekoa da: abisuak iritsiko dira, baina aginduek (armatu, desarmatu…) bot-arekin duzun txat pribatutik bakarrik balio dute.", en: "That chat ID belongs to a group or channel: alerts will arrive, but commands (arm, disarm…) only work from your private chat with the bot."))
                        .foregroundStyle(.orange).font(.caption)
                }
                HStack {
                    Button(L("Guardar y enviar mensaje de prueba", eu: "Gorde eta bidali proba-mezua", en: "Save and send a test message")) { probarTelegram() }.disabled(enviando)
                    if enviando { ProgressView().controlSize(.small) }
                }
                if let resultadoTelegram { Text(resultadoTelegram).font(.caption) }
            }
            Section(L("Atajo de teclado (armar y desarmar)", eu: "Teklatu-lasterbidea (armatu eta desarmatu)", en: "Keyboard shortcut (arm and disarm)")) {
                HStack {
                    Text(grabando ? L("Pulsa la combinación (con ⌥ o ⌃)…", eu: "Sakatu konbinazioa (⌥ edo ⌃ teklarekin)…", en: "Press the combination (with ⌥ or ⌃)…")
                         : (textoAtajo ?? L("Sin atajo", eu: "Lasterbiderik gabe", en: "No shortcut")))
                    Spacer()
                    Button(grabando ? L("Cancelar", eu: "Ezeztatu", en: "Cancel") : L("Grabar", eu: "Grabatu", en: "Record")) { grabando ? cancelarGrabacion() : empezarGrabacion() }
                    Button(L("Quitar", eu: "Kendu", en: "Remove")) { atajo.cambiar(nil); textoAtajo = nil }.disabled(textoAtajo == nil || grabando)
                }
                if let errorAtajo { Text(errorAtajo).foregroundStyle(.red).font(.caption) }
            }
            Section(L("General", eu: "Orokorra", en: "General")) {
                Picker(L("Idioma", eu: "Hizkuntza", en: "Language"), selection: $idioma) {
                    ForEach(Idioma.allCases, id: \.self) { Text($0.nombre).tag($0) }
                }
                Toggle(L("Abrir MacAlarm al iniciar sesión", eu: "Ireki MacAlarm saioa hasterakoan", en: "Open MacAlarm at login"), isOn: Binding(
                    get: { SMAppService.mainApp.status == .enabled }, set: cambiarInicio))
                if let errorArranque { Text(errorArranque).foregroundStyle(.red).font(.caption) }
            }
        }
        .formStyle(.grouped)
        // Sin scroll: la ventana toma la altura de todo el contenido.
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 480)
        .navigationTitle(L("Ajustes de MacAlarm", eu: "MacAlarm ezarpenak", en: "MacAlarm Settings"))
        .onDisappear {
            cancelarGrabacion()
            // El token solo se guarda con el botón: lo escrito y no guardado se descarta al cerrar.
            token = ""
        }
    }

    private func probarTelegram() {
        enviando = true
        resultadoTelegram = nil
        Task {
            defer { enviando = false }
            do {
                try guardarToken()
                try await coordinador.probarTelegram()
                resultadoTelegram = L("✅ Enviado. Mira Telegram.", eu: "✅ Bidalita. Begiratu Telegram.", en: "✅ Sent. Check Telegram.")
            } catch {
                resultadoTelegram = "✗ \(error.localizedDescription)"
            }
        }
    }

    /// Guarda en el Llavero el token escrito, si hay alguno; el campo vacío conserva el guardado.
    private func guardarToken() throws {
        let nuevo = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !nuevo.isEmpty else { return }
        try Llavero.guardar(nuevo)
        token = ""
    }

    private func empezarGrabacion() {
        errorAtajo = nil
        grabando = true
        atajo.grabar { error in
            grabando = false
            errorAtajo = error
            textoAtajo = Atajo.guardado?.texto
        }
    }

    private func cancelarGrabacion() {
        atajo.cancelarGrabacion()
        grabando = false
    }

    private func cambiarInicio(_ activar: Bool) {
        do {
            if activar { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            errorArranque = SMAppService.mainApp.status == .requiresApproval
                ? L("macOS pide aprobarlo: Ajustes del Sistema → General → Ítems de inicio.", eu: "macOSek onartzeko eskatzen du: Sistemaren ezarpenak → Orokorra → Hasierako elementuak.",
                    en: "macOS asks you to approve it: System Settings → General → Login Items.") : nil
        } catch {
            errorArranque = L("No se puede cambiar: \(error.localizedDescription)", eu: "Ezin da aldatu: \(error.localizedDescription)",
                              en: "Can't change it: \(error.localizedDescription)")
        }
    }
}
