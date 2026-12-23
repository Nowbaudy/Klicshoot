import AppKit
import Carbon.HIToolbox
import Testing
@testable import Klicshoot
@testable import KlicshootCore

/// Pilote le véritable overlay avec des événements synthétiques, sans capturer l'écran.
@MainActor final class Pilote {
    var issue: Klicshoot.Issue?
    private(set) var session: SessionCapture!
    let outils = OutilsCourants()

    init(ecrans: [(CGRect, Int)] = [(CGRect(x: 0, y: 0, width: 800, height: 600), 2)]) {
        _ = NSApplication.shared
        let figes = ecrans.map { cadre, echelle in
            EcranFige(image: imageTest(Int(cadre.width) * echelle, Int(cadre.height) * echelle) { x, y in
                (x / 40 + y / 40) % 2 == 0 ? (235, 238, 242) : (205, 212, 220)
            }, cadre: cadre, margeHaute: 0)
        }
        session = SessionCapture(ecrans: figes, outils: outils) { [weak self] in self?.issue = $0 }
    }

    func vue(_ i: Int = 0) -> VueOverlay { session.panneaux[i].vue }

    private func souris(_ type: NSEvent.EventType, _ p: CGPoint, _ panneau: NSWindow) -> NSEvent {
        NSEvent.mouseEvent(with: type, location: CGPoint(x: p.x, y: panneau.frame.height - p.y), modifierFlags: [], timestamp: 0,
                           windowNumber: panneau.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
    }

    func glisser(_ points: [CGPoint], ecran: Int = 0) {
        let panneau = session.panneaux[ecran], vue = panneau.vue
        vue.mouseDown(with: souris(.leftMouseDown, points[0], panneau))
        for p in points.dropFirst() { vue.mouseDragged(with: souris(.leftMouseDragged, p, panneau)) }
        vue.mouseUp(with: souris(.leftMouseUp, points.last!, panneau))
    }

    func touche(_ caracteres: String, _ code: Int, _ modificateurs: NSEvent.ModifierFlags = [], ecran: Int = 0) {
        let panneau = session.panneaux[ecran]
        let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modificateurs, timestamp: 0,
                                     windowNumber: panneau.windowNumber, context: nil, characters: caracteres,
                                     charactersIgnoringModifiers: caracteres, isARepeat: false, keyCode: UInt16(code))!
        if !panneau.performKeyEquivalent(with: event) { panneau.firstResponder?.keyDown(with: event) }
    }

    func outil(_ outil: Outil?) { outils.outil = outil; vue().executer(.outil) }
}

private func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

@MainActor @Suite struct OverlayTests {
    @Test func parcoursSelectionFlecheCopie() throws {
        let pilote = Pilote()
        pilote.glisser([p(100, 100), p(300, 200), p(400, 300)])
        #expect(pilote.vue().selection == CGRect(x: 100, y: 100, width: 300, height: 200))
        #expect(!pilote.vue().barre.isHidden)
        pilote.outil(.fleche)
        pilote.glisser([p(150, 200), p(350, 200)])
        pilote.touche("c", kVK_ANSI_C, .command)

        guard case let .copie(image, echelle) = pilote.issue else { Testing.Issue.record("Aucune copie"); return }
        #expect(image.width == 600 && image.height == 400 && echelle == 2)
        #expect(pilote.session.panneaux.isEmpty)

        let presse = NSPasteboard(name: .init("klicshoot-test-\(UUID())"))
        defer { presse.releaseGlobally() }
        #expect(PressePapiers.copier(image, echelle: echelle, dans: presse))
        let collee = try #require(NSImage(pasteboard: presse))
        #expect(collee.size == NSSize(width: 300, height: 200))
        let png = try #require(presse.data(forType: .png))
        let pixels = Pixels(try #require(NSBitmapImageRep(data: png)?.cgImage))
        // Pointe de la flèche : point (340, 200) de l'écran = pixel (480, 200).
        #expect(pixels[480, 200][0] > 200 && pixels[480, 200][1] < 90)
    }

    @Test func entreeCopieEtEchapAnnule() {
        let a = Pilote()
        a.glisser([p(10, 10), p(60, 60)])
        a.touche("\r", kVK_Return)
        if case .copie = a.issue {} else { Testing.Issue.record("Entrée doit copier") }
        let b = Pilote()
        b.touche("\u{1b}", kVK_Escape)
        if case .annulee = b.issue {} else { Testing.Issue.record("Échap doit annuler") }
    }

    @Test func enregistrer() {
        let pilote = Pilote()
        pilote.glisser([p(10, 10), p(60, 60)])
        pilote.touche("s", kVK_ANSI_S, .command)
        if case .enregistrement = pilote.issue {} else { Testing.Issue.record("Cmd+S doit enregistrer") }
    }

    @Test func sansSelectionRienNEstCopie() {
        let pilote = Pilote()
        pilote.glisser([p(10, 10), p(11, 11)])
        pilote.touche("c", kVK_ANSI_C, .command)
        #expect(pilote.issue == nil && pilote.vue().selection == nil)
    }

    @Test func deplacerEtRedimensionner() {
        let pilote = Pilote(), vue = pilote.vue()
        pilote.glisser([p(100, 100), p(300, 200)])
        pilote.glisser([p(200, 150), p(250, 170)])
        #expect(vue.selection == CGRect(x: 150, y: 120, width: 200, height: 100))
        pilote.glisser([p(350, 220), p(799.5, 599.5)])
        #expect(vue.selection == CGRect(x: 150, y: 120, width: 650, height: 480))
    }

    @Test func annulerEtRetablirAuClavier() {
        let pilote = Pilote(), vue = pilote.vue()
        pilote.glisser([p(100, 100), p(500, 400)])
        for outil in [Outil.fleche, .rectangle, .trait, .surligneur, .floutage] {
            pilote.outil(outil)
            pilote.glisser([p(150, 150), p(200, 180), p(300, 250)])
        }
        #expect(vue.historique.present.count == 5)
        pilote.touche("z", kVK_ANSI_W, .command)
        pilote.touche("z", kVK_ANSI_W, .command)
        #expect(vue.historique.present.count == 3)
        pilote.touche("Z", kVK_ANSI_W, [.command, .shift])
        #expect(vue.historique.present.count == 4)
    }

    @Test func texteSaisiPuisCopie() {
        let pilote = Pilote(), vue = pilote.vue()
        pilote.glisser([p(100, 100), p(500, 400)])
        pilote.outil(.texte)
        pilote.glisser([p(200, 200)])
        vue.editeur?.insertText("Été", replacementRange: NSRange(location: NSNotFound, length: 0))
        #expect((vue.editeur?.frame.width ?? 0) > 20)
        pilote.touche("c", kVK_ANSI_C, .command)
        guard case let .texte(texte, _) = vue.historique.present.first?.forme else { Testing.Issue.record("Texte perdu"); return }
        #expect(texte == "Été")
        if case .copie = pilote.issue {} else { Testing.Issue.record("Cmd+C doit copier l'image") }
    }

    @Test func echapPendantLeTexteNeFermePasLOverlay() {
        let pilote = Pilote()
        pilote.glisser([p(100, 100), p(500, 400)])
        pilote.outil(.texte)
        pilote.glisser([p(200, 200)])
        pilote.touche("\u{1b}", kVK_Escape)
        #expect(pilote.issue == nil && pilote.vue().editeur == nil)
    }

    @Test func deuxEcransDEchellesDifferentes() {
        let pilote = Pilote(ecrans: [(CGRect(x: 0, y: 0, width: 800, height: 600), 2), (CGRect(x: 800, y: 100, width: 640, height: 480), 1)])
        pilote.glisser([p(10, 10), p(110, 60)])
        pilote.glisser([p(20, 20), p(120, 70)], ecran: 1)
        #expect(pilote.vue(0).selection == nil)
        pilote.touche("c", kVK_ANSI_C, .command, ecran: 1)
        guard case let .copie(image, echelle) = pilote.issue else { Testing.Issue.record("Aucune copie"); return }
        #expect(image.width == 100 && image.height == 50 && echelle == 1)
    }

    @Test func barreDansLEcranAvecSelectionTotale() {
        let pilote = Pilote(), vue = pilote.vue()
        pilote.glisser([p(0, 0), p(800, 600)])
        #expect(vue.selection == vue.bounds)
        #expect(vue.bounds.contains(vue.barre.frame) && vue.barre.frame.width > 300)
    }

    @Test func imageFigeeAfficheeALEndroit() throws {
        _ = NSApplication.shared
        let image = imageTest(400, 300) { x, y in (x < 200 ? 0 : 250, y < 150 ? 0 : 250, 0) }
        let vue = VueOverlay(ecran: EcranFige(image: image, cadre: CGRect(x: 0, y: 0, width: 400, height: 300), margeHaute: 0), outils: OutilsCourants())
        let panneau = PanneauOverlay(cadre: vue.frame, vue: vue)
        let rep = try #require(vue.bitmapImageRepForCachingDisplay(in: vue.bounds))
        vue.cacheDisplay(in: vue.bounds, to: rep)
        let e = rep.pixelsWide / 400
        func clair(_ x: Int, _ y: Int) -> [Bool] {
            let c = rep.colorAt(x: x * e, y: y * e)
            return [(c?.redComponent ?? 0) > 0.3, (c?.greenComponent ?? 0) > 0.3]
        }
        #expect(clair(50, 50) == [false, false] && clair(350, 50) == [true, false])
        #expect(clair(50, 250) == [false, true] && clair(350, 250) == [true, true])
        panneau.close()
    }

    /// Aperçu visuel, écrit seulement si KLICSHOOT_APERCU donne un dossier.
    @Test func apercu() throws {
        guard let dossier = ProcessInfo.processInfo.environment["KLICSHOOT_APERCU"] else { return }
        for sombre in [false, true] {
            let pilote = Pilote(), vue = pilote.vue()
            pilote.session.panneaux[0].appearance = NSAppearance(named: sombre ? .darkAqua : .aqua)
            pilote.glisser([p(120, 90), p(660, 430)])
            let gestes: [(Outil, [CGPoint])] = [
                (.fleche, [p(180, 350), p(330, 220)]), (.rectangle, [p(340, 130), p(480, 220)]),
                (.trait, [p(160, 140), p(190, 120), p(220, 160), p(250, 120), p(290, 150)]),
                (.surligneur, [p(360, 260), p(480, 262), p(620, 260)]), (.floutage, [p(400, 300), p(600, 400)]),
            ]
            for (outil, points) in gestes { pilote.outil(outil); pilote.glisser(points) }
            pilote.outil(.texte)
            pilote.glisser([p(500, 150)])
            vue.editeur?.insertText("Été 2026", replacementRange: NSRange(location: NSNotFound, length: 0))
            pilote.outil(.fleche)
            vue.layoutSubtreeIfNeeded()
            let debut = ContinuousClock.now
            let rep = try #require(vue.bitmapImageRepForCachingDisplay(in: vue.bounds))
            vue.cacheDisplay(in: vue.bounds, to: rep)
            print("Rendu de l'overlay :", ContinuousClock.now - debut)
            try rep.representation(using: .png, properties: [:])?.write(to: URL(filePath: dossier).appending(path: sombre ? "sombre.png" : "clair.png"))
            pilote.touche("c", kVK_ANSI_C, .command)
            if case let .copie(image, _) = pilote.issue {
                try Export.donnees(image, type: .png, echelle: 2)?.write(to: URL(filePath: dossier).appending(path: "export.png"))
            }
        }
    }
}

@MainActor @Suite(.serialized) struct RaccourciTests {
    @Test func affichageEtValidite() {
        #expect(Raccourci.parDefaut.description == "⇧⌘1")
        #expect(Raccourci.parDefaut.estUtilisable)
        #expect(!Raccourci(touche: UInt32(kVK_ANSI_A), modificateurs: UInt32(shiftKey)).estUtilisable)
        #expect(Raccourci(touche: UInt32(kVK_F13), modificateurs: 0).estUtilisable)
    }

    @Test func raccourciSystemeRefuse() {
        // Cmd+Espace ou Cmd+Maj+3 : au moins un raccourci système est actif sur ce Mac.
        let connus = [Raccourci(touche: UInt32(kVK_ANSI_3), modificateurs: UInt32(cmdKey | shiftKey)),
                      Raccourci(touche: UInt32(kVK_Space), modificateurs: UInt32(cmdKey))]
        #expect(connus.contains { RaccourciGlobal.utiliseParMacOS($0) })
        #expect(!RaccourciGlobal.utiliseParMacOS(.parDefaut))
    }

    @Test func conflitSignaleEtAncienRaccourciGarde() throws {
        _ = NSApplication.shared
        let nom = "klicshoot-test-\(UUID())"
        let preferences = try #require(UserDefaults(suiteName: nom))
        defer { preferences.removePersistentDomain(forName: nom) }
        // Combinaisons improbables, pour ne gêner aucune app.
        let toutes = UInt32(cmdKey | shiftKey | optionKey | controlKey)
        let pris = Raccourci(touche: UInt32(kVK_F17), modificateurs: toutes), libre = Raccourci(touche: UInt32(kVK_F18), modificateurs: toutes)
        let autre = RaccourciGlobal()
        try autre.activer(pris)
        defer { autre.desactiver() }
        let reglages = Reglages(preferences: preferences)
        defer { reglages.raccourciGlobal.desactiver() }
        reglages.changer(libre)
        #expect(reglages.raccourci == libre && reglages.erreurRaccourci == nil)
        reglages.changer(pris)
        #expect(reglages.raccourci == libre)
        #expect(reglages.erreurRaccourci?.contains("déjà pris") == true)
        #expect(Reglages(preferences: preferences).raccourci == libre)
    }
}
