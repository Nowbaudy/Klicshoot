import CoreGraphics

/// Image figée d'un écran, avec le calcul du floutage.
public final class ImageFigee {
    public let image: CGImage
    public let geometrie: GeometrieEcran
    private var cache: [String: CGImage] = [:]

    public init(image: CGImage, cadre: CGRect) {
        self.image = image
        geometrie = GeometrieEcran(cadre: cadre, taillePixels: CGSize(width: image.width, height: image.height))
    }

    var espaceCouleur: CGColorSpace {
        if let espace = image.colorSpace, espace.model == .rgb, espace.supportsOutput { return espace }
        return CGColorSpace(name: CGColorSpace.sRGB)!
    }

    func contexte(largeur: Int, hauteur: Int) -> CGContext? {
        CGContext(data: nil, width: largeur, height: hauteur, bitsPerComponent: 8, bytesPerRow: 0,
                  space: espaceCouleur, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    }

    /// Version floutée d'une zone de pixels. Chaque bloc est réduit à sa seule couleur moyenne,
    /// puis agrandi : le détail d'origine n'existe plus dans le résultat.
    public func floutee(_ zone: CGRect) -> CGImage? {
        guard zone.width >= 1, zone.height >= 1 else { return nil }
        let cle = "\(zone)"
        if let connue = cache[cle] { return connue }
        guard let extrait = image.cropping(to: zone),
              let source = contexte(largeur: extrait.width, hauteur: extrait.height) else { return nil }
        source.draw(extrait, in: CGRect(origin: .zero, size: zone.size))

        let bloc = Self.tailleBloc(zone: zone.size, echelle: geometrie.echelleX)
        let colonnes = (extrait.width + bloc - 1) / bloc, lignes = (extrait.height + bloc - 1) / bloc
        guard let octets = source.data?.assumingMemoryBound(to: UInt8.self),
              let mosaique = contexte(largeur: colonnes, hauteur: lignes),
              let blocs = mosaique.data?.assumingMemoryBound(to: UInt8.self),
              let sortie = contexte(largeur: extrait.width, hauteur: extrait.height) else { return nil }

        for ligne in 0..<lignes {
            for colonne in 0..<colonnes {
                let x0 = colonne * bloc, x1 = min(x0 + bloc, extrait.width)
                let y0 = ligne * bloc, y1 = min(y0 + bloc, extrait.height)
                var r = 0, v = 0, b = 0
                for y in y0..<y1 {
                    var p = octets + y * source.bytesPerRow + x0 * 4
                    for _ in x0..<x1 {
                        r += Int(p[0]); v += Int(p[1]); b += Int(p[2])
                        p += 4
                    }
                }
                let n = (x1 - x0) * (y1 - y0)
                let q = blocs + ligne * mosaique.bytesPerRow + colonne * 4
                q[0] = UInt8(r / n); q[1] = UInt8(v / n); q[2] = UInt8(b / n); q[3] = 255
            }
        }
        guard let petite = mosaique.makeImage() else { return nil }
        // Les lignes sont stockées de haut en bas : la grille part du coin haut gauche.
        let cadre = CGRect(x: 0, y: extrait.height - lignes * bloc, width: colonnes * bloc, height: lignes * bloc)
        sortie.interpolationQuality = .none
        sortie.draw(petite, in: cadre)
        sortie.interpolationQuality = .high
        sortie.draw(petite, in: cadre)

        let resultat = sortie.makeImage()
        if cache.count > 32 { cache.removeAll() }
        cache[cle] = resultat
        return resultat
    }

    /// Au moins 16 points, soit une ligne de texte courante, et plus gros sur une grande zone.
    static func tailleBloc(zone: CGSize, echelle: CGFloat) -> Int {
        max(8, Int((max(16 * echelle, min(zone.width, zone.height) / 12)).rounded()))
    }
}
