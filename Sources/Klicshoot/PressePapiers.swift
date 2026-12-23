import AppKit
import KlicshootCore
import UniformTypeIdentifiers

enum PressePapiers {
    /// PNG et TIFF, pour les apps récentes comme anciennes.
    /// L'image n'est pas partagée avec les autres appareils via le presse-papiers universel.
    @MainActor static func copier(_ image: CGImage, echelle: CGFloat, dans presse: NSPasteboard = .general) -> Bool {
        guard let png = Export.donnees(image, type: .png, echelle: echelle),
              let tiff = Export.donnees(image, type: .tiff, echelle: echelle) else { return false }
        presse.prepareForNewContents(with: .currentHostOnly)
        let element = NSPasteboardItem()
        element.setData(png, forType: .png)
        element.setData(tiff, forType: .tiff)
        return presse.writeObjects([element])
    }
}
