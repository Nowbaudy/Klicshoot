import AppKit

public struct Couleur: Equatable, Sendable {
    public let nom: String
    public let rouge, vert, bleu: CGFloat

    public init(_ nom: String, _ rouge: CGFloat, _ vert: CGFloat, _ bleu: CGFloat) {
        self.nom = nom
        self.rouge = rouge
        self.vert = vert
        self.bleu = bleu
    }

    public func cgColor(alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: rouge, green: vert, blue: bleu, alpha: alpha)
    }

    public static let palette: [Couleur] = [
        Couleur("Rouge", 0.91, 0.16, 0.20),
        Couleur("Orange", 0.98, 0.52, 0.08),
        Couleur("Jaune", 1.00, 0.82, 0.10),
        Couleur("Vert", 0.16, 0.68, 0.34),
        Couleur("Bleu", 0.10, 0.45, 0.93),
        Couleur("Violet", 0.56, 0.28, 0.84),
        Couleur("Noir", 0.07, 0.07, 0.08),
        Couleur("Blanc", 1.00, 1.00, 1.00),
    ]
}

public enum Epaisseur: CGFloat, CaseIterable, Sendable {
    case fine = 2, moyenne = 4, epaisse = 7, tresEpaisse = 12

    public var nom: String {
        switch self {
        case .fine: "Fin"
        case .moyenne: "Moyen"
        case .epaisse: "Épais"
        case .tresEpaisse: "Très épais"
        }
    }

    public var tailleTexte: CGFloat {
        switch self {
        case .fine: 15
        case .moyenne: 21
        case .epaisse: 30
        case .tresEpaisse: 44
        }
    }
}

public enum Outil: CaseIterable, Sendable {
    case fleche, rectangle, trait, surligneur, texte, floutage
}

/// Coordonnées en points, relatives à l'écran : une annotation reste collée à l'image
/// même si la sélection bouge.
public enum Forme: Equatable, Sendable {
    case fleche(CGPoint, CGPoint)
    case rectangle(CGRect)
    case trait([CGPoint])
    case surligneur([CGPoint])
    case texte(String, CGPoint)
    case floutage(CGRect)
}

public struct Annotation: Equatable, Sendable {
    public var forme: Forme
    public var couleur: Couleur
    public var epaisseur: Epaisseur

    public init(_ forme: Forme, couleur: Couleur, epaisseur: Epaisseur) {
        self.forme = forme
        self.couleur = couleur
        self.epaisseur = epaisseur
    }

    public static func police(_ epaisseur: Epaisseur) -> NSFont {
        .systemFont(ofSize: epaisseur.tailleTexte, weight: .semibold)
    }
}
