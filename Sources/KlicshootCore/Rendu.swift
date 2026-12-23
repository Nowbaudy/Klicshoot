import AppKit

/// Dessin des annotations, partagé par l'aperçu et l'export pour qu'ils soient identiques.
public enum Rendu {
    /// `ctx` doit être en points, origine en haut à gauche, axe y vers le bas.
    public static func dessiner(_ annotations: [Annotation], sur source: ImageFigee, dans ctx: CGContext) {
        for annotation in annotations {
            ctx.saveGState()
            dessiner(annotation, sur: source, dans: ctx)
            ctx.restoreGState()
        }
    }

    private static func dessiner(_ a: Annotation, sur source: ImageFigee, dans ctx: CGContext) {
        let largeur = a.epaisseur.rawValue
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        switch a.forme {
        case let .fleche(debut, fin):
            ctx.setFillColor(a.couleur.cgColor())
            ctx.addPath(cheminFleche(de: debut, a: fin, epaisseur: largeur))
            ctx.fillPath()
        case let .rectangle(rect):
            ctx.setStrokeColor(a.couleur.cgColor())
            ctx.setLineWidth(largeur)
            ctx.setLineJoin(.miter)
            ctx.stroke(rect)
        case let .trait(points):
            ctx.setStrokeColor(a.couleur.cgColor())
            ctx.setLineWidth(largeur)
            ctx.addPath(cheminLisse(points))
            ctx.strokePath()
        case let .surligneur(points):
            ctx.setStrokeColor(a.couleur.cgColor(alpha: 0.4))
            ctx.setLineWidth(largeur * 3 + 8)
            ctx.addPath(cheminLisse(points))
            ctx.strokePath()
        case let .texte(texte, origine):
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
            let couleur = NSColor(cgColor: a.couleur.cgColor()) ?? .red
            NSAttributedString(string: texte, attributes: [
                .font: Annotation.police(a.epaisseur), .foregroundColor: couleur,
            ]).draw(at: origine)
            NSGraphicsContext.restoreGraphicsState()
        case let .floutage(rect):
            // Couverture en pixels entiers : aucun bord d'origine ne transparaît.
            let pixels = source.geometrie.pixelsCouvrants(rect)
            guard let image = source.floutee(pixels) else { return }
            let cible = source.geometrie.points(pixels)
            ctx.interpolationQuality = .none
            ctx.translateBy(x: cible.minX, y: cible.maxY)
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(image, in: CGRect(origin: .zero, size: cible.size))
        }
    }

    static func cheminFleche(de a: CGPoint, a b: CGPoint, epaisseur e: CGFloat) -> CGPath {
        let chemin = CGMutablePath()
        let longueur = hypot(b.x - a.x, b.y - a.y)
        guard longueur > 0 else { return chemin }
        let tete = min(e * 3 + 8, longueur), demiTete = tete * 0.55, corps = min(e, tete * 0.5)
        // Flèche horizontale de l'origine vers la droite, puis orientée.
        let t = CGAffineTransform(translationX: a.x, y: a.y).rotated(by: atan2(b.y - a.y, b.x - a.x))
        chemin.addLines(between: [
            CGPoint(x: 0, y: -corps * 0.25),
            CGPoint(x: longueur - tete * 0.85, y: -corps / 2),
            CGPoint(x: longueur - tete, y: -demiTete),
            CGPoint(x: longueur, y: 0),
            CGPoint(x: longueur - tete, y: demiTete),
            CGPoint(x: longueur - tete * 0.85, y: corps / 2),
            CGPoint(x: 0, y: corps * 0.25),
        ], transform: t)
        chemin.closeSubpath()
        return chemin
    }

    static func cheminLisse(_ points: [CGPoint]) -> CGPath {
        let chemin = CGMutablePath()
        guard let premier = points.first else { return chemin }
        chemin.move(to: premier)
        for (p, q) in zip(points.dropFirst(), points.dropFirst(2)) {
            chemin.addQuadCurve(to: CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2), control: p)
        }
        chemin.addLine(to: points.last ?? premier)
        return chemin
    }
}
