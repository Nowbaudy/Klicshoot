import CoreGraphics

public enum Poignee: CaseIterable, Sendable {
    case hautGauche, haut, hautDroite, droite, basDroite, bas, basGauche, gauche

    var gaucheMobile: Bool { self == .hautGauche || self == .gauche || self == .basGauche }
    var droiteMobile: Bool { self == .hautDroite || self == .droite || self == .basDroite }
    var hautMobile: Bool { self == .hautGauche || self == .haut || self == .hautDroite }
    var basMobile: Bool { self == .basGauche || self == .bas || self == .basDroite }

    public func position(sur r: CGRect) -> CGPoint {
        CGPoint(x: gaucheMobile ? r.minX : droiteMobile ? r.maxX : r.midX,
                y: hautMobile ? r.minY : basMobile ? r.maxY : r.midY)
    }
}

/// Opérations sur la zone sélectionnée, en coordonnées locales (origine en haut à gauche).
public enum Selection {
    public static func rect(de a: CGPoint, a b: CGPoint) -> CGRect {
        CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }

    public static func deplacer(_ r: CGRect, de delta: CGSize, dans limites: CGRect) -> CGRect {
        var resultat = r
        resultat.origin.x = min(max(r.minX + delta.width, limites.minX), limites.maxX - r.width)
        resultat.origin.y = min(max(r.minY + delta.height, limites.minY), limites.maxY - r.height)
        return resultat
    }

    /// Amène une poignée sur `point`. Franchir le bord opposé retourne le rectangle.
    public static func redimensionner(_ r: CGRect, _ poignee: Poignee, vers point: CGPoint) -> CGRect {
        let x0 = poignee.gaucheMobile ? point.x : r.minX
        let x1 = poignee.droiteMobile ? point.x : r.maxX
        let y0 = poignee.hautMobile ? point.y : r.minY
        let y1 = poignee.basMobile ? point.y : r.maxY
        return rect(de: CGPoint(x: x0, y: y0), a: CGPoint(x: x1, y: y1))
    }

    public static func poignee(sous point: CGPoint, de r: CGRect, tolerance: CGFloat = 8) -> Poignee? {
        // Les coins passent avant les côtés, pour rester saisissables sur une petite zone.
        let ordre: [Poignee] = [.hautGauche, .hautDroite, .basDroite, .basGauche, .haut, .droite, .bas, .gauche]
        return ordre.first {
            let p = $0.position(sur: r)
            return abs(p.x - point.x) <= tolerance && abs(p.y - point.y) <= tolerance
        }
    }
}

public enum Placement {
    /// Sous la sélection, sinon au-dessus, sinon à l'intérieur. Toujours entièrement dans `limites`.
    public static func barre(taille: CGSize, selection: CGRect, limites: CGRect, marge: CGFloat = 10) -> CGRect {
        let y: CGFloat
        if selection.maxY + marge + taille.height <= limites.maxY {
            y = selection.maxY + marge
        } else if selection.minY - marge - taille.height >= limites.minY {
            y = selection.minY - marge - taille.height
        } else {
            y = selection.maxY - marge - taille.height
        }
        return contenir(CGRect(origin: CGPoint(x: selection.maxX - taille.width, y: y), size: taille), dans: limites)
    }

    /// Étiquette des dimensions : au-dessus de la sélection, sinon à l'intérieur.
    public static func etiquette(taille: CGSize, selection: CGRect, limites: CGRect, marge: CGFloat = 6) -> CGRect {
        var y = selection.minY - marge - taille.height
        if y < limites.minY { y = max(selection.minY, limites.minY) + marge }
        return contenir(CGRect(origin: CGPoint(x: selection.minX, y: y), size: taille), dans: limites)
    }

    static func contenir(_ r: CGRect, dans limites: CGRect) -> CGRect {
        var resultat = r
        resultat.origin.x = max(limites.minX, min(r.minX, limites.maxX - r.width))
        resultat.origin.y = max(limites.minY, min(r.minY, limites.maxY - r.height))
        return resultat
    }
}
