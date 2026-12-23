import AppKit
import KlicshootCore

/// Fond : image figée, affichée par le GPU.
private final class VueImage: NSView {
    let image: CGImage
    init(image: CGImage, frame: CGRect) {
        self.image = image
        super.init(frame: frame)
        wantsLayer = true
    }
    required init?(coder: NSCoder) { nil }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        layer?.contentsGravity = .resize
        layer?.contents = image
    }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// Voile, annotations, cadre, poignées et dimensions.
private final class VueDessin: NSView {
    weak var overlay: VueOverlay?
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        overlay?.dessiner(dans: ctx)
    }
}

/// Un écran de l'overlay : sélection, annotations et clavier.
@MainActor final class VueOverlay: NSView {
    private enum Geste {
        case selection(depart: CGPoint)
        case deplacement(depart: CGPoint, initiale: CGRect)
        case redimension(Poignee, initiale: CGRect)
        case dessin(depart: CGPoint)
    }

    let source: ImageFigee
    let outils: OutilsCourants
    private(set) var selection: CGRect?
    private(set) var historique = Historique<[Annotation]>([])
    private(set) var editeur: EditeurTexte?
    var surFin: ((Issue) -> Void)?
    var surNouvelleSelection: (() -> Bool)?

    private var geste: Geste?
    private var ebauche: Annotation?
    private let zoneBarre: CGRect
    private let vueDessin: VueDessin
    let barre: BarreOutils

    init(ecran: EcranFige, outils: OutilsCourants) {
        self.outils = outils
        source = ImageFigee(image: ecran.image, cadre: ecran.cadre)
        let limites = source.geometrie.limites
        // La barre évite l'encoche et reste à distance des bords.
        zoneBarre = CGRect(x: 0, y: ecran.margeHaute, width: limites.width, height: limites.height - ecran.margeHaute)
            .insetBy(dx: 6, dy: 6)
        vueDessin = VueDessin(frame: limites)
        barre = BarreOutils(outils: outils)
        super.init(frame: limites)
        wantsLayer = true
        vueDessin.overlay = self
        barre.isHidden = true
        for vue in [VueImage(image: ecran.image, frame: limites), vueDessin, barre] { addSubview(vue) }
        barre.surAction = { [weak self] in self?.executer($0) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
        setAccessibilityLabel("Zone de capture")
    }

    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func effacerSelection() {
        selection = nil
        geste = nil
        ebauche = nil
        rafraichir()
    }

    // MARK: Souris

    private func position(_ event: NSEvent) -> CGPoint {
        source.geometrie.borner(convert(event.locationInWindow, from: nil))
    }

    override func mouseEntered(with event: NSEvent) { mouseMoved(with: event) }

    override func mouseMoved(with event: NSEvent) {
        // Le clavier suit la souris d'un écran à l'autre.
        if let window, !window.isKeyWindow, window.isVisible { window.makeKey() }
        curseur(en: position(event)).set()
    }

    private func curseur(en p: CGPoint) -> NSCursor {
        if !barre.isHidden, barre.frame.contains(p) { return .arrow }
        guard let selection else { return .crosshair }
        if let poignee = Selection.poignee(sous: p, de: selection) {
            return .frameResize(position: poignee.positionCurseur, directions: .all)
        }
        if editeur?.frame.contains(p) == true { return .iBeam }
        guard selection.contains(p) else { return outils.outil == nil ? .crosshair : .arrow }
        return switch outils.outil {
        case nil: .openHand
        case .texte: .iBeam
        default: .crosshair
        }
    }

    override func mouseDown(with event: NSEvent) {
        if window?.isKeyWindow == false { window?.makeKey() }
        let p = position(event)
        if editeur != nil {
            validerTexte()
            return
        }
        guard let selection else {
            commencerSelection(p)
            return
        }
        if let poignee = Selection.poignee(sous: p, de: selection) {
            geste = .redimension(poignee, initiale: selection)
        } else if selection.contains(p) {
            switch outils.outil {
            case nil:
                geste = .deplacement(depart: p, initiale: selection)
                NSCursor.closedHand.set()
            case .texte:
                commencerTexte(en: p)
            case .some:
                geste = .dessin(depart: p)
            }
        } else if outils.outil == nil {
            commencerSelection(p)
        }
        rafraichir()
    }

    private func commencerSelection(_ p: CGPoint) {
        guard surNouvelleSelection?() ?? true else {
            NSSound.beep()
            return
        }
        selection = nil
        geste = .selection(depart: p)
        rafraichir()
    }

    override func mouseDragged(with event: NSEvent) {
        let p = position(event), g = source.geometrie
        switch geste {
        case let .selection(depart):
            selection = g.aligner(Selection.rect(de: depart, a: p))
        case let .deplacement(depart, initiale):
            let delta = CGSize(width: p.x - depart.x, height: p.y - depart.y)
            selection = g.aligner(Selection.deplacer(initiale, de: delta, dans: g.limites))
        case let .redimension(poignee, initiale):
            selection = g.aligner(Selection.redimensionner(initiale, poignee, vers: p))
        case let .dessin(depart):
            prolongerDessin(depart: depart, vers: p)
        case nil:
            return
        }
        rafraichir()
    }

    override func mouseUp(with event: NSEvent) {
        if case .dessin = geste, let ebauche { historique.enregistrer(historique.present + [ebauche]) }
        ebauche = nil
        geste = nil
        // Un simple clic ne sélectionne rien.
        if let s = selection, s.width < 3 || s.height < 3 { selection = nil }
        rafraichir()
        curseur(en: position(event)).set()
    }

    private func prolongerDessin(depart: CGPoint, vers p: CGPoint) {
        let distance = hypot(p.x - depart.x, p.y - depart.y)
        let forme: Forme
        switch outils.outil {
        case .fleche where distance >= 3: forme = .fleche(depart, p)
        case .rectangle where distance >= 3: forme = .rectangle(Selection.rect(de: depart, a: p))
        case .floutage where distance >= 3: forme = .floutage(Selection.rect(de: depart, a: p))
        case .trait: forme = .trait(points(depart, p))
        case .surligneur: forme = .surligneur(points(depart, p))
        default:
            ebauche = nil
            return
        }
        ebauche = Annotation(forme, couleur: outils.couleur, epaisseur: outils.epaisseur)
    }

    private func points(_ depart: CGPoint, _ p: CGPoint) -> [CGPoint] {
        switch ebauche?.forme {
        case let .trait(existants), let .surligneur(existants): existants + [p]
        default: [depart, p]
        }
    }

    // MARK: Texte

    private func commencerTexte(en p: CGPoint) {
        let hauteur = Annotation.police(outils.epaisseur).boundingRectForFont.height
        let editeur = EditeurTexte(origine: CGPoint(x: p.x, y: max(0, p.y - hauteur / 2)),
                                   couleur: outils.couleur, epaisseur: outils.epaisseur)
        editeur.surValidation = { [weak self] in self?.validerTexte() }
        editeur.surAbandon = { [weak self] in self?.fermerEditeur() }
        addSubview(editeur, positioned: .below, relativeTo: barre)
        self.editeur = editeur
        window?.makeFirstResponder(editeur)
    }

    private func validerTexte() {
        guard let editeur else { return }
        let texte = editeur.string.trimmingCharacters(in: .newlines)
        if !texte.trimmingCharacters(in: .whitespaces).isEmpty {
            let annotation = Annotation(.texte(texte, editeur.frame.origin), couleur: editeur.couleur, epaisseur: editeur.epaisseur)
            historique.enregistrer(historique.present + [annotation])
        }
        fermerEditeur()
    }

    private func fermerEditeur() {
        editeur?.removeFromSuperview()
        editeur = nil
        window?.makeFirstResponder(self)
        rafraichir()
    }

    // MARK: Clavier et actions

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53: executer(.annuler) // Échap
        case 36, 76: executer(.copier) // Retour, Entrée
        default: break
        }
    }

    /// Reçoit les raccourcis Cmd avant tout menu, y compris pendant la saisie d'un texte.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let touches = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard touches.contains(.command) else { return false }
        let lettre = event.charactersIgnoringModifiers?.lowercased()
        if touches == .command, editeur?.commande(lettre) == true { return true }
        switch (lettre, touches) {
        case ("c", .command): executer(.copier)
        case ("s", .command): executer(.enregistrer)
        case ("z", .command): executer(.defaire)
        case ("z", [.command, .shift]): executer(.refaire)
        default: break
        }
        return true
    }

    func executer(_ action: BarreOutils.Action) {
        switch action {
        case .style:
            editeur?.appliquer(couleur: outils.couleur, epaisseur: outils.epaisseur)
        case .outil:
            validerTexte()
        case .defaire:
            if editeur != nil { fermerEditeur() } else if !historique.annuler() { NSSound.beep() }
        case .refaire:
            if !historique.retablir() { NSSound.beep() }
        case .annuler:
            surFin?(.annulee)
            return
        case .copier, .enregistrer:
            validerTexte()
            guard geste == nil, let selection,
                  let image = Export.image(de: source, selection: selection, annotations: historique.present) else {
                NSSound.beep()
                return
            }
            let echelle = source.geometrie.echelleX
            surFin?(action == .copier ? .copie(image, echelle: echelle) : .enregistrement(image, echelle: echelle))
            return
        }
        rafraichir()
    }

    // MARK: Affichage

    private func rafraichir() {
        vueDessin.needsDisplay = true
        barre.actualiser(peutAnnuler: historique.peutAnnuler || editeur != nil, peutRetablir: historique.peutRetablir)
        let selectionEnCours = switch geste {
        case .selection, .redimension: true
        default: false
        }
        if let selection, !selectionEnCours {
            barre.frame = Placement.barre(taille: barre.fittingSize, selection: selection, limites: zoneBarre)
            barre.isHidden = false
        } else {
            barre.isHidden = true
        }
    }

    fileprivate func dessiner(dans ctx: CGContext) {
        let limites = source.geometrie.limites
        ctx.setFillColor(CGColor(gray: 0, alpha: 0.5))
        guard let selection, selection.width > 0, selection.height > 0 else {
            ctx.fill(limites)
            return
        }
        ctx.addRect(limites)
        ctx.addRect(selection)
        ctx.fillPath(using: .evenOdd)

        ctx.saveGState()
        ctx.clip(to: selection)
        Rendu.dessiner(historique.present + (ebauche.map { [$0] } ?? []), sur: source, dans: ctx)
        ctx.restoreGState()

        // Cadre à l'extérieur de la zone, lisible sur fond clair comme sur fond sombre.
        ctx.setLineWidth(1)
        ctx.setStrokeColor(CGColor(gray: 0, alpha: 0.6))
        ctx.stroke(selection.insetBy(dx: -1.5, dy: -1.5))
        ctx.setStrokeColor(CGColor(gray: 1, alpha: 1))
        ctx.stroke(selection.insetBy(dx: -0.5, dy: -0.5))
        for poignee in Poignee.allCases {
            let p = poignee.position(sur: selection)
            let rond = CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)
            ctx.setFillColor(CGColor(gray: 1, alpha: 1))
            ctx.fillEllipse(in: rond)
            ctx.setStrokeColor(NSColor.controlAccentColor.cgColor)
            ctx.setLineWidth(1.5)
            ctx.strokeEllipse(in: rond)
        }
        dessinerDimensions(selection, dans: ctx)
    }

    private func dessinerDimensions(_ selection: CGRect, dans ctx: CGContext) {
        let pixels = source.geometrie.pixels(selection)
        let texte = NSAttributedString(string: "\(Int(pixels.width)) × \(Int(pixels.height)) px", attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor.white,
        ])
        let taille = texte.size()
        let cadre = Placement.etiquette(taille: CGSize(width: taille.width + 14, height: taille.height + 6),
                                        selection: selection, limites: zoneBarre)
        ctx.setFillColor(CGColor(gray: 0, alpha: 0.75))
        ctx.addPath(CGPath(roundedRect: cadre, cornerWidth: 5, cornerHeight: 5, transform: nil))
        ctx.fillPath()
        texte.draw(at: CGPoint(x: cadre.minX + 7, y: cadre.minY + 3))
    }
}

private extension Poignee {
    var positionCurseur: NSCursor.FrameResizePosition {
        switch self {
        case .hautGauche: .topLeft
        case .haut: .top
        case .hautDroite: .topRight
        case .droite: .right
        case .basDroite: .bottomRight
        case .bas: .bottom
        case .basGauche: .bottomLeft
        case .gauche: .left
        }
    }
}
