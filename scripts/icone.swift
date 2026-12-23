// Dessine l'icône de Klicshoot. Usage : swift scripts/icone.swift <dossier.iconset>
import AppKit

let dossier = URL(filePath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)

func couleur(_ hexa: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hexa >> 16 & 255) / 255, green: CGFloat(hexa >> 8 & 255) / 255, blue: CGFloat(hexa & 255) / 255, alpha: alpha)
}

func dessiner(_ cote: Int) -> Data {
    let ctx = CGContext(data: nil, width: cote, height: cote, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let echelle = CGFloat(cote) / 1024
    ctx.scaleBy(x: echelle, y: echelle)
    // Les ombres ne suivent pas l'échelle du contexte.
    func ombre(_ dy: CGFloat, _ flou: CGFloat, _ teinte: CGColor) {
        ctx.setShadow(offset: CGSize(width: 0, height: dy * echelle), blur: flou * echelle, color: teinte)
    }
    let fond = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 186, cornerHeight: 186, transform: nil)
    ctx.saveGState()
    ctx.addPath(fond)
    ctx.clip()
    ctx.drawLinearGradient(CGGradient(colorsSpace: nil, colors: [couleur(0xC9B8FA), couleur(0x8E78DE)] as CFArray, locations: nil)!,
                           start: CGPoint(x: 340, y: 924), end: CGPoint(x: 684, y: 100),
                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    // Halo clair en haut à gauche.
    ctx.drawRadialGradient(CGGradient(colorsSpace: nil, colors: [couleur(0xFFFFFF, 0.32), couleur(0xFFFFFF, 0)] as CFArray, locations: nil)!,
                           startCenter: CGPoint(x: 330, y: 830), startRadius: 0, endCenter: CGPoint(x: 330, y: 830), endRadius: 560, options: [])
    ctx.restoreGState()
    // Quatre coins très arrondis d'une sélection.
    ctx.saveGState()
    ombre(-10, 28, couleur(0x4B3A94, 0.28))
    ctx.setStrokeColor(couleur(0xFFFFFF))
    ctx.setLineWidth(50)
    ctx.setLineCap(.round)
    for (x, y, sx, sy) in [(282.0, 282.0, 1.0, 1.0), (742, 282, -1, 1), (282, 742, 1, -1), (742, 742, -1, -1)] {
        ctx.move(to: CGPoint(x: x + 145 * sx, y: y))
        ctx.addArc(tangent1End: CGPoint(x: x, y: y), tangent2End: CGPoint(x: x, y: y + 145 * sy), radius: 105)
        ctx.addLine(to: CGPoint(x: x, y: y + 145 * sy))
    }
    ctx.strokePath()
    // Déclic : un point et trois éclats.
    ctx.setFillColor(couleur(0xFFE0B8))
    ctx.setStrokeColor(couleur(0xFFE0B8))
    ctx.fillEllipse(in: CGRect(x: 420, y: 412, width: 168, height: 168))
    ctx.setLineWidth(40)
    for angle in [20.0, 65, 110].map({ $0 * .pi / 180 }) {
        ctx.move(to: CGPoint(x: 504 + 142 * cos(angle), y: 496 + 142 * sin(angle)))
        ctx.addLine(to: CGPoint(x: 504 + 190 * cos(angle), y: 496 + 190 * sin(angle)))
    }
    ctx.strokePath()
    ctx.restoreGState()
    return NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
}

for taille in [16, 32, 128, 256, 512] {
    try dessiner(taille).write(to: dossier.appending(path: "icon_\(taille)x\(taille).png"))
    try dessiner(taille * 2).write(to: dossier.appending(path: "icon_\(taille)x\(taille)@2x.png"))
}
