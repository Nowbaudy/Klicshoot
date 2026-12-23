import AppKit
import KlicshootCore

/// Barre flottante : outils et actions en haut, couleurs et épaisseurs en bas.
final class BarreOutils: NSVisualEffectView {
    enum Action: Equatable { case outil, style, defaire, refaire, copier, enregistrer, annuler }

    var surAction: ((Action) -> Void)?
    private let outils: OutilsCourants
    private var boutonsOutils: [(Outil?, BoutonBarre)] = []
    private var boutonsCouleurs: [(Couleur, BoutonBarre)] = []
    private var boutonsEpaisseurs: [(Epaisseur, BoutonBarre)] = []
    private var defaire: BoutonBarre!
    private var refaire: BoutonBarre!

    init(outils: OutilsCourants) {
        self.outils = outils
        super.init(frame: .zero)
        material = .popover
        blendingMode = .withinWindow
        state = .active
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.masksToBounds = true

        let definitions: [(Outil?, String, String)] = [
            (nil, "arrow.up.and.down.and.arrow.left.and.right", "Déplacer la sélection"),
            (.fleche, "arrow.up.right", "Flèche"),
            (.rectangle, "rectangle", "Rectangle"),
            (.trait, "scribble", "Trait libre"),
            (.surligneur, "highlighter", "Surligneur"),
            (.texte, "textformat", "Texte"),
            (.floutage, "checkerboard.rectangle", "Flouter"),
        ]
        boutonsOutils = definitions.map { outil, symbole, nom in
            (outil, BoutonBarre(symbole: symbole, nom: nom) { [weak self] in self?.choisir { $0.outil = outil }; self?.surAction?(.outil) })
        }
        boutonsCouleurs = Couleur.palette.map { couleur in
            (couleur, BoutonBarre(image: Self.pastille(couleur), nom: couleur.nom) { [weak self] in
                self?.choisir { $0.couleur = couleur }; self?.surAction?(.style)
            })
        }
        boutonsEpaisseurs = Epaisseur.allCases.map { epaisseur in
            (epaisseur, BoutonBarre(image: Self.point(epaisseur), nom: "Épaisseur : \(epaisseur.nom.lowercased())") { [weak self] in
                self?.choisir { $0.epaisseur = epaisseur }; self?.surAction?(.style)
            })
        }
        defaire = bouton("arrow.uturn.backward", "Annuler la dernière action (⌘Z)", .defaire)
        refaire = bouton("arrow.uturn.forward", "Rétablir (⇧⌘Z)", .refaire)

        let haut = NSStackView(views: boutonsOutils.map(\.1) + [separateur(), defaire, refaire, separateur(),
            bouton("doc.on.doc", "Copier (⌘C)", .copier),
            bouton("square.and.arrow.down", "Enregistrer (⌘S)", .enregistrer),
            bouton("xmark", "Fermer sans copier (Échap)", .annuler)])
        let bas = NSStackView(views: boutonsCouleurs.map(\.1) + [separateur()] + boutonsEpaisseurs.map(\.1))
        for rangee in [haut, bas] { rangee.spacing = 2 }
        let colonne = NSStackView(views: [haut, bas])
        colonne.orientation = .vertical
        colonne.alignment = .leading
        colonne.spacing = 2
        colonne.translatesAutoresizingMaskIntoConstraints = false
        addSubview(colonne)
        NSLayoutConstraint.activate([
            colonne.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            colonne.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            colonne.topAnchor.constraint(equalTo: topAnchor, constant: 5),
            colonne.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -5),
        ])
        actualiser(peutAnnuler: false, peutRetablir: false)
    }

    required init?(coder: NSCoder) { nil }

    // Un clic entre deux boutons ne doit pas atteindre la sélection.
    override func mouseDown(with event: NSEvent) {}
    override func mouseDragged(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {}

    func actualiser(peutAnnuler: Bool, peutRetablir: Bool) {
        defaire.isEnabled = peutAnnuler
        refaire.isEnabled = peutRetablir
        for (outil, bouton) in boutonsOutils { bouton.actif = outil == outils.outil }
        for (couleur, bouton) in boutonsCouleurs { bouton.actif = couleur == outils.couleur }
        for (epaisseur, bouton) in boutonsEpaisseurs { bouton.actif = epaisseur == outils.epaisseur }
    }

    private func choisir(_ changement: (OutilsCourants) -> Void) { changement(outils) }

    private func bouton(_ symbole: String, _ nom: String, _ action: Action) -> BoutonBarre {
        BoutonBarre(symbole: symbole, nom: nom) { [weak self] in self?.surAction?(action) }
    }

    private func separateur() -> NSView {
        let trait = NSBox()
        trait.boxType = .separator
        trait.widthAnchor.constraint(equalToConstant: 5).isActive = true
        trait.heightAnchor.constraint(equalToConstant: 18).isActive = true
        return trait
    }

    private static func pastille(_ couleur: Couleur) -> NSImage {
        NSImage(size: NSSize(width: 18, height: 18), flipped: false) { cadre in
            let rond = NSBezierPath(ovalIn: cadre.insetBy(dx: 1.5, dy: 1.5))
            (NSColor(cgColor: couleur.cgColor()) ?? .red).setFill()
            rond.fill()
            NSColor.tertiaryLabelColor.setStroke()
            rond.stroke()
            return true
        }
    }

    private static func point(_ epaisseur: Epaisseur) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { cadre in
            let marge = (cadre.width - epaisseur.rawValue - 2) / 2
            NSColor.black.setFill()
            NSBezierPath(ovalIn: cadre.insetBy(dx: marge, dy: marge)).fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}

final class BoutonBarre: NSButton {
    private let geste: () -> Void

    var actif = false {
        didSet {
            needsDisplay = true
            contentTintColor = actif ? .controlAccentColor : .labelColor
            setAccessibilityValue(actif ? "sélectionné" : "")
        }
    }

    convenience init(symbole: String, nom: String, geste: @escaping () -> Void) {
        let configuration = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
        let image = NSImage(systemSymbolName: symbole, accessibilityDescription: nom)?.withSymbolConfiguration(configuration)
        self.init(image: image ?? NSImage(), nom: nom, geste: geste)
    }

    init(image: NSImage, nom: String, geste: @escaping () -> Void) {
        self.geste = geste
        super.init(frame: .zero)
        self.image = image
        imagePosition = .imageOnly
        isBordered = false
        refusesFirstResponder = true
        contentTintColor = .labelColor
        toolTip = nom
        setAccessibilityLabel(nom)
        target = self
        action = #selector(declencher)
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 30).isActive = true
        heightAnchor.constraint(equalToConstant: 28).isActive = true
    }

    required init?(coder: NSCoder) { nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    // Couleurs franches, lisibles quelle que soit l'image derrière la barre.
    override var allowsVibrancy: Bool { false }
    @objc private func declencher() { geste() }

    override func draw(_ dirtyRect: NSRect) {
        if actif {
            NSColor.controlAccentColor.withAlphaComponent(0.22).setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 6, yRadius: 6).fill()
        }
        super.draw(dirtyRect)
    }
}
