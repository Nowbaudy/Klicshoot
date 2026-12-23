import AppKit
import KlicshootCore

/// Choix de dessin, conservés d'une capture à l'autre.
@MainActor final class OutilsCourants {
    var outil: Outil?
    var couleur = Couleur.palette[0]
    var epaisseur = Epaisseur.moyenne
}

enum Issue {
    case annulee
    case copie(CGImage, echelle: CGFloat)
    case enregistrement(CGImage, echelle: CGFloat)
}

/// Overlay sur tous les écrans, de l'image figée jusqu'à la copie, l'enregistrement ou l'annulation.
@MainActor final class SessionCapture {
    private(set) var panneaux: [PanneauOverlay] = []
    private var surFin: ((Issue) -> Void)?

    init(ecrans: [EcranFige], outils: OutilsCourants, surFin: @escaping (Issue) -> Void) {
        self.surFin = surFin
        outils.outil = nil
        for ecran in ecrans {
            let vue = VueOverlay(ecran: ecran, outils: outils)
            vue.surFin = { [weak self] in self?.terminer($0) }
            vue.surNouvelleSelection = { [weak self, weak vue] in self?.libererAutresEcrans(sauf: vue) ?? true }
            panneaux.append(PanneauOverlay(cadre: ecran.cadre, vue: vue))
        }
    }

    func afficher() {
        panneaux.forEach { $0.orderFrontRegardless() }
        let geometries = panneaux.map(\.vue.source.geometrie)
        let indice = GeometrieEcran.indice(contenant: NSEvent.mouseLocation, parmi: geometries) ?? 0
        panneaux[indice].makeKey()
        NSCursor.crosshair.set()
    }

    func terminer(_ issue: Issue) {
        guard let surFin else { return }
        self.surFin = nil
        panneaux.forEach { $0.orderOut(nil) }
        panneaux.removeAll()
        NSCursor.arrow.set()
        surFin(issue)
    }

    /// Une seule sélection à la fois. Refuse si un autre écran porte déjà des annotations.
    private func libererAutresEcrans(sauf vue: VueOverlay?) -> Bool {
        let autres = panneaux.map(\.vue).filter { $0 !== vue }
        guard autres.allSatisfy({ $0.historique.present.isEmpty }) else { return false }
        autres.forEach { $0.effacerSelection() }
        return true
    }
}

/// Panneau sans activation : l'app d'origine garde sa place, prête pour le collage.
final class PanneauOverlay: NSPanel {
    let vue: VueOverlay

    init(cadre: CGRect, vue: VueOverlay) {
        self.vue = vue
        super.init(contentRect: cadre, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = true
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        allowsToolTipsWhenApplicationIsInactive = true
        contentView = vue
        setFrame(cadre, display: false)
        initialFirstResponder = vue
        makeFirstResponder(vue)
    }

    override var canBecomeKey: Bool { true }
    // macOS décalerait sinon le panneau sous la barre des menus.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}
