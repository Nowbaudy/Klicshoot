import AppKit
import ServiceManagement
import SwiftUI

@MainActor final class Reglages: ObservableObject {
    @Published private(set) var raccourci: Raccourci
    @Published private(set) var erreurRaccourci: String?
    @Published private(set) var dossier: URL
    @Published private(set) var ouvertureSession = false
    @Published private(set) var messageSession: String?

    let raccourciGlobal = RaccourciGlobal()
    private let preferences: UserDefaults

    init(preferences: UserDefaults = .standard) {
        self.preferences = preferences
        raccourci = preferences.data(forKey: "raccourci").flatMap { try? JSONDecoder().decode(Raccourci.self, from: $0) } ?? .parDefaut
        dossier = preferences.string(forKey: "dossier").map { URL(filePath: $0) } ?? URL.picturesDirectory.appending(path: "Klicshoot")
    }

    func activerRaccourci() {
        do {
            try raccourciGlobal.activer(raccourci)
            erreurRaccourci = nil
        } catch {
            erreurRaccourci = error.message(raccourci)
        }
    }

    /// Garde l'ancien raccourci si le nouveau est refusé.
    func changer(_ nouveau: Raccourci) {
        guard nouveau.estUtilisable else {
            activerRaccourci()
            erreurRaccourci = "Ajoutez au moins ⌘, ⌃ ou ⌥ au raccourci."
            return
        }
        do {
            try raccourciGlobal.activer(nouveau)
            raccourci = nouveau
            erreurRaccourci = nil
            preferences.set(try? JSONEncoder().encode(nouveau), forKey: "raccourci")
        } catch {
            activerRaccourci()
            erreurRaccourci = error.message(nouveau)
        }
    }

    func changer(dossier: URL) {
        self.dossier = dossier
        preferences.set(dossier.path(percentEncoded: false), forKey: "dossier")
    }

    func lireOuvertureSession() {
        let statut = SMAppService.mainApp.status
        ouvertureSession = statut == .enabled || statut == .requiresApproval
        messageSession = statut == .requiresApproval
            ? "À autoriser dans Réglages Système > Général > Ouverture et extensions." : nil
    }

    func changer(ouvertureSession active: Bool) {
        do {
            if active { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            lireOuvertureSession()
        } catch {
            lireOuvertureSession()
            if messageSession == nil { messageSession = "Changement impossible : \(error.localizedDescription)" }
        }
    }
}

struct VueReglages: View {
    @ObservedObject var reglages: Reglages

    var body: some View {
        Form {
            Section {
                LabeledContent("Raccourci de capture") {
                    ChampRaccourci(reglages: reglages).frame(width: 170, height: 26)
                }
                if let erreur = reglages.erreurRaccourci { alerte(erreur) }
            }
            Section {
                LabeledContent("Dossier d'enregistrement") {
                    HStack {
                        Text(reglages.dossier.lastPathComponent)
                            .lineLimit(1).truncationMode(.middle)
                            .help(reglages.dossier.path(percentEncoded: false))
                        Button("Choisir…", action: choisirDossier)
                    }
                }
            }
            Section {
                Toggle("Lancer à l'ouverture de session", isOn: Binding(
                    get: { reglages.ouvertureSession }, set: { reglages.changer(ouvertureSession: $0) }))
                if let message = reglages.messageSession {
                    alerte(message)
                    Button("Ouvrir les Réglages Système") { SMAppService.openSystemSettingsLoginItems() }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func alerte(_ texte: String) -> some View {
        Label(texte, systemImage: "exclamationmark.triangle.fill")
            .font(.callout).foregroundStyle(.orange)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func choisirDossier() {
        let panneau = NSOpenPanel()
        panneau.canChooseDirectories = true
        panneau.canChooseFiles = false
        panneau.canCreateDirectories = true
        panneau.directoryURL = reglages.dossier
        panneau.prompt = "Choisir"
        if panneau.runModal() == .OK, let url = panneau.url { reglages.changer(dossier: url) }
    }
}

private struct ChampRaccourci: NSViewRepresentable {
    @ObservedObject var reglages: Reglages

    func makeNSView(context: Context) -> BoutonRaccourci { BoutonRaccourci(reglages: reglages) }
    func updateNSView(_ vue: BoutonRaccourci, context: Context) { vue.actualiser() }
}

/// Un clic, puis la combinaison voulue. Échap abandonne.
final class BoutonRaccourci: NSButton {
    private let reglages: Reglages
    private var ecoute = false

    init(reglages: Reglages) {
        self.reglages = reglages
        super.init(frame: .zero)
        bezelStyle = .push
        target = self
        action = #selector(commencer)
        toolTip = "Cliquer, puis taper le nouveau raccourci"
        actualiser()
    }

    required init?(coder: NSCoder) { nil }
    override var acceptsFirstResponder: Bool { true }

    func actualiser() { title = ecoute ? "Tapez le raccourci…" : reglages.raccourci.description }

    @objc private func commencer() {
        ecoute = true
        // Sinon la combinaison actuelle lancerait une capture.
        reglages.raccourciGlobal.desactiver()
        window?.makeFirstResponder(self)
        actualiser()
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard ecoute else { return super.performKeyEquivalent(with: event) }
        recevoir(event)
        return true
    }

    override func keyDown(with event: NSEvent) {
        if ecoute { recevoir(event) } else { super.keyDown(with: event) }
    }

    private func recevoir(_ event: NSEvent) {
        guard event.type == .keyDown else { return }
        ecoute = false
        let nouveau = Raccourci(event: event)
        if event.keyCode == 53, nouveau.modificateurs == 0 { reglages.activerRaccourci() } else { reglages.changer(nouveau) }
        actualiser()
    }

    override func resignFirstResponder() -> Bool {
        if ecoute {
            ecoute = false
            reglages.activerRaccourci()
            actualiser()
        }
        return super.resignFirstResponder()
    }

    // Fermer la fenêtre pendant l'écoute ne doit pas laisser le raccourci coupé.
    override func viewWillMove(toWindow nouvelle: NSWindow?) {
        super.viewWillMove(toWindow: nouvelle)
        NotificationCenter.default.removeObserver(self)
        if let nouvelle {
            NotificationCenter.default.addObserver(self, selector: #selector(fenetrePerdue), name: NSWindow.didResignKeyNotification, object: nouvelle)
        }
    }

    @objc private func fenetrePerdue() {
        if ecoute { window?.makeFirstResponder(nil) }
    }
}
