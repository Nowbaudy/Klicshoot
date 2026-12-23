import AppKit
import Combine
import KlicshootCore
import ScreenCaptureKit
import SwiftUI

@MainActor final class Application: NSObject, NSApplicationDelegate {
    private let reglages = Reglages()
    private let outils = OutilsCourants()
    private var session: SessionCapture?
    private var captureEnCours = false
    private var icone: NSStatusItem?
    private var elementCapture: NSMenuItem?
    private var fenetreReglages: NSWindow?
    private var fenetreAutorisation: NSWindow?
    private var abonnement: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        creerMenus()
        reglages.raccourciGlobal.surAppui = { [weak self] in self?.capturer() }
        reglages.activerRaccourci()
        abonnement = reglages.$raccourci.sink { [weak self] in self?.elementCapture?.title = "Capturer une zone (\($0.description))" }
        NotificationCenter.default.addObserver(self, selector: #selector(ecransModifies),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        if !Autorisation.accordee { montrerAutorisation() }
        if reglages.erreurRaccourci != nil { montrerReglages() }
    }

    /// Double-clic sur l'app alors qu'elle tourne déjà.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        montrerReglages()
        return false
    }

    // MARK: Capture

    private func capturer() {
        guard session == nil, !captureEnCours else { return }
        guard Autorisation.accordee else {
            montrerAutorisation()
            return
        }
        captureEnCours = true
        Task {
            defer { captureEnCours = false }
            do {
                // L'overlay n'est créé qu'une fois toutes les images obtenues : il ne peut pas y figurer.
                let ecrans = try await CaptureEcran.tousLesEcrans()
                let session = SessionCapture(ecrans: ecrans, outils: outils) { self.conclure($0) }
                self.session = session
                session.afficher()
            } catch let erreur as SCStreamError where erreur.code == .userDeclined {
                montrerAutorisation()
            } catch {
                alerter("La capture a échoué", error.localizedDescription)
            }
        }
    }

    private func conclure(_ issue: Issue) {
        session = nil
        switch issue {
        case .annulee:
            break
        case let .copie(image, echelle):
            if PressePapiers.copier(image, echelle: echelle) { confirmer() } else {
                alerter("La copie a échoué", "L'image n'a pas pu être placée dans le presse-papiers.")
            }
        case let .enregistrement(image, echelle):
            do {
                guard let png = Export.donnees(image, type: .png, echelle: echelle) else { throw CocoaError(.fileWriteUnknown) }
                _ = try Export.enregistrer(png, dans: reglages.dossier)
                confirmer()
            } catch {
                // Ne pas perdre la capture : elle reste disponible par collage.
                let copiee = PressePapiers.copier(image, echelle: echelle)
                alerter("L'enregistrement a échoué", error.localizedDescription
                    + (copiee ? "\n\nLa capture a été placée dans le presse-papiers. " : "\n\n")
                    + "Vérifiez le dossier d'enregistrement dans les réglages.")
            }
        }
    }

    @objc private func ecransModifies() { session?.terminer(.annulee) }

    /// Coche brève dans la barre des menus.
    private func confirmer() {
        icone?.button?.image = Self.symbole("checkmark.circle.fill", "Capture terminée")
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            icone?.button?.image = Self.symbole("camera.viewfinder", "Klicshoot")
        }
    }

    private func alerter(_ titre: String, _ texte: String) {
        let alerte = NSAlert()
        alerte.messageText = titre
        alerte.informativeText = texte
        NSApp.activate()
        alerte.runModal()
    }

    // MARK: Menus et fenêtres

    private static func symbole(_ nom: String, _ description: String) -> NSImage? {
        NSImage(systemSymbolName: nom, accessibilityDescription: description)
    }

    private func creerMenus() {
        let icone = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        icone.button?.image = Self.symbole("camera.viewfinder", "Klicshoot")
        let menu = NSMenu()
        let capture = NSMenuItem(title: "Capturer une zone", action: #selector(capturerDepuisMenu), keyEquivalent: "")
        menu.addItem(capture)
        menu.addItem(withTitle: "Ouvrir le dossier des captures", action: #selector(ouvrirDossier), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Réglages…", action: #selector(montrerReglages), keyEquivalent: ",")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quitter Klicshoot", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        for element in menu.items where element.action != #selector(NSApplication.terminate) { element.target = self }
        icone.menu = menu
        self.icone = icone
        elementCapture = capture

        // Menu invisible, pour que ⌘W et ⌘Q marchent dans les fenêtres.
        let principal = NSMenu(), app = NSMenu()
        app.addItem(withTitle: "Fermer", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        app.addItem(withTitle: "Quitter Klicshoot", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        principal.addItem(NSMenuItem())
        principal.items[0].submenu = app
        NSApp.mainMenu = principal
    }

    @objc private func capturerDepuisMenu() {
        Task {
            // Laisse le menu disparaître avant de figer l'écran.
            try? await Task.sleep(for: .milliseconds(250))
            capturer()
        }
    }

    @objc private func ouvrirDossier() {
        do {
            try FileManager.default.createDirectory(at: reglages.dossier, withIntermediateDirectories: true)
            NSWorkspace.shared.open(reglages.dossier)
        } catch {
            alerter("Dossier inaccessible", error.localizedDescription)
        }
    }

    @objc private func montrerReglages() {
        reglages.lireOuvertureSession()
        let fenetre = fenetreReglages ?? creerFenetre("Réglages de Klicshoot", VueReglages(reglages: reglages))
        fenetreReglages = fenetre
        presenter(fenetre)
    }

    private func montrerAutorisation() {
        let fenetre = fenetreAutorisation ?? creerFenetre("Autorisation", VueAutorisation { [weak self] in self?.fenetreAutorisation?.close() })
        fenetreAutorisation = fenetre
        presenter(fenetre)
    }

    private func creerFenetre(_ titre: String, _ vue: some View) -> NSWindow {
        let fenetre = NSWindow(contentViewController: NSHostingController(rootView: vue))
        fenetre.title = titre
        fenetre.styleMask = [.titled, .closable]
        fenetre.isReleasedWhenClosed = false
        fenetre.center()
        return fenetre
    }

    private func presenter(_ fenetre: NSWindow) {
        NSApp.activate()
        fenetre.makeKeyAndOrderFront(nil)
        fenetre.orderFrontRegardless()
    }
}
