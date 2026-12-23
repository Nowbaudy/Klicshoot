import CoreGraphics

/// Correspondance entre les points d'un écran et les pixels de son image figée.
///
/// Les coordonnées locales ont leur origine en haut à gauche de l'écran.
/// Les coordonnées globales sont celles d'AppKit : origine en bas à gauche de l'écran principal.
public struct GeometrieEcran: Equatable, Sendable {
    public let cadre: CGRect
    public let taillePixels: CGSize

    public init(cadre: CGRect, taillePixels: CGSize) {
        self.cadre = cadre
        self.taillePixels = taillePixels
    }

    public var limites: CGRect { CGRect(origin: .zero, size: cadre.size) }
    public var echelleX: CGFloat { taillePixels.width / cadre.width }
    public var echelleY: CGFloat { taillePixels.height / cadre.height }

    public func local(depuisGlobal point: CGPoint) -> CGPoint {
        CGPoint(x: point.x - cadre.minX, y: cadre.maxY - point.y)
    }

    /// Ramène un point dans l'écran. Le dernier point avant le bord compte comme le bord,
    /// sinon la souris ne pourrait jamais atteindre la dernière rangée de pixels.
    public func borner(_ point: CGPoint) -> CGPoint {
        func borner(_ valeur: CGFloat, _ maximum: CGFloat) -> CGFloat {
            valeur >= maximum - 1 ? maximum : max(0, valeur)
        }
        return CGPoint(x: borner(point.x, cadre.width), y: borner(point.y, cadre.height))
    }

    /// Rectangle en pixels entiers, limité à l'image.
    public func pixels(_ rect: CGRect) -> CGRect {
        let r = rect.standardized
        let x0 = (r.minX * echelleX).rounded(), x1 = (r.maxX * echelleX).rounded()
        let y0 = (r.minY * echelleY).rounded(), y1 = (r.maxY * echelleY).rounded()
        let resultat = CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
            .intersection(CGRect(origin: .zero, size: taillePixels))
        return resultat.isNull ? .zero : resultat
    }

    /// Plus petit rectangle de pixels entiers qui couvre entièrement `rect`.
    public func pixelsCouvrants(_ rect: CGRect) -> CGRect {
        let r = rect.standardized
        let resultat = CGRect(x: r.minX * echelleX, y: r.minY * echelleY,
                              width: r.width * echelleX, height: r.height * echelleY)
            .integral
            .intersection(CGRect(origin: .zero, size: taillePixels))
        return resultat.isNull ? .zero : resultat
    }

    public func points(_ pixels: CGRect) -> CGRect {
        CGRect(x: pixels.minX / echelleX, y: pixels.minY / echelleY,
               width: pixels.width / echelleX, height: pixels.height / echelleY)
    }

    /// Cale un rectangle sur la grille de pixels de l'écran.
    public func aligner(_ rect: CGRect) -> CGRect { points(pixels(rect)) }

    /// Indice de l'écran qui contient un point global.
    public static func indice(contenant point: CGPoint, parmi ecrans: [GeometrieEcran]) -> Int? {
        ecrans.firstIndex { ecran in
            // AppKit donne y = maxY en haut de l'écran : ce bord appartient à l'écran, pas à son voisin.
            point.x >= ecran.cadre.minX && point.x < ecran.cadre.maxX
                && point.y > ecran.cadre.minY && point.y <= ecran.cadre.maxY
        }
    }
}
