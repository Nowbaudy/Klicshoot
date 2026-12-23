import AppKit
import KlicshootCore

/// Saisie sur place. Entrée valide, Maj+Entrée va à la ligne, Échap abandonne ce texte.
final class EditeurTexte: NSTextView {
    private(set) var couleur: Couleur
    private(set) var epaisseur: Epaisseur
    // La vue ne retient pas son stockage quand on assemble la pile de texte à la main.
    private let stockage = NSTextStorage()
    var surValidation: (() -> Void)?
    var surAbandon: (() -> Void)?

    init(origine: CGPoint, couleur: Couleur, epaisseur: Epaisseur) {
        self.couleur = couleur
        self.epaisseur = epaisseur
        let infini = CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        let gestion = NSLayoutManager(), conteneur = NSTextContainer(size: infini)
        stockage.addLayoutManager(gestion)
        gestion.addTextContainer(conteneur)
        conteneur.lineFragmentPadding = 0
        super.init(frame: CGRect(origin: origine, size: CGSize(width: 12, height: 20)), textContainer: conteneur)
        textContainerInset = .zero
        drawsBackground = false
        isRichText = false
        allowsUndo = false
        isContinuousSpellCheckingEnabled = false
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = false
        maxSize = infini
        isHorizontallyResizable = true
        isVerticallyResizable = true
        appliquer(couleur: couleur, epaisseur: epaisseur)
    }

    required init?(coder: NSCoder) { nil }

    func appliquer(couleur: Couleur, epaisseur: Epaisseur) {
        self.couleur = couleur
        self.epaisseur = epaisseur
        let teinte = NSColor(cgColor: couleur.cgColor()) ?? .red
        font = Annotation.police(epaisseur)
        textColor = teinte
        insertionPointColor = teinte
        typingAttributes = [.font: Annotation.police(epaisseur), .foregroundColor: teinte]
        minSize = CGSize(width: 12, height: Annotation.police(epaisseur).boundingRectForFont.height)
        sizeToFit()
    }

    override func keyDown(with event: NSEvent) {
        if hasMarkedText() { return super.keyDown(with: event) }
        switch event.keyCode {
        case 53: surAbandon?()
        case 36, 76:
            if event.modifierFlags.contains(.shift) { insertNewline(nil) } else { surValidation?() }
        default: super.keyDown(with: event)
        }
    }

    /// Couper, coller et tout sélectionner. Cmd+C copie le texte seulement si une partie est sélectionnée.
    func commande(_ lettre: String?) -> Bool {
        switch lettre {
        case "v": pasteAsPlainText(nil)
        case "x": cut(nil)
        case "a": selectAll(nil)
        case "c" where selectedRange().length > 0: copy(nil)
        default: return false
        }
        return true
    }
}
