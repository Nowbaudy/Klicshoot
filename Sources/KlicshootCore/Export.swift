import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum Export {
    /// Aplatit la sélection et ses annotations, à la résolution native de l'écran.
    public static func image(de source: ImageFigee, selection: CGRect, annotations: [Annotation]) -> CGImage? {
        let g = source.geometrie
        let zone = g.pixels(selection)
        guard zone.width >= 1, zone.height >= 1,
              let extrait = source.image.cropping(to: zone),
              let ctx = source.contexte(largeur: Int(zone.width), hauteur: Int(zone.height)) else { return nil }
        ctx.interpolationQuality = .none
        ctx.draw(extrait, in: CGRect(origin: .zero, size: zone.size))
        // Passage en points, origine en haut à gauche de l'écran.
        ctx.translateBy(x: -zone.minX, y: zone.maxY)
        ctx.scaleBy(x: g.echelleX, y: -g.echelleY)
        Rendu.dessiner(annotations, sur: source, dans: ctx)
        return ctx.makeImage()
    }

    /// `echelle` fixe la densité (144 ppp en Retina), pour un collage à la bonne taille.
    public static func donnees(_ image: CGImage, type: UTType, echelle: CGFloat) -> Data? {
        let donnees = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(donnees, type.identifier as CFString, 1, nil) else {
            return nil
        }
        var proprietes: [CFString: Any] = [
            kCGImagePropertyDPIWidth: 72 * echelle, kCGImagePropertyDPIHeight: 72 * echelle,
        ]
        if type == .tiff { proprietes[kCGImagePropertyTIFFDictionary] = [kCGImagePropertyTIFFCompression: 5] }
        CGImageDestinationAddImage(destination, image, proprietes as CFDictionary)
        return CGImageDestinationFinalize(destination) ? donnees as Data : nil
    }

    /// Écrit le PNG sans jamais écraser un fichier existant.
    public static func enregistrer(_ png: Data, dans dossier: URL, date: Date = Date()) throws -> URL {
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        let nom = nomFichier(date)
        for numero in 1...999 {
            let url = dossier.appending(path: numero == 1 ? "\(nom).png" : "\(nom) (\(numero)).png")
            do {
                try png.write(to: url, options: .withoutOverwriting)
                return url
            } catch CocoaError.fileWriteFileExists {
                continue
            }
        }
        throw CocoaError(.fileWriteFileExists)
    }

    static func nomFichier(_ date: Date) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd 'à' HH.mm.ss"
        return "Klicshoot \(format.string(from: date))"
    }
}
