// Dessine l'icône de Klicshoot. Usage : swift scripts/icone.swift <dossier.iconset>
import AppKit

let dossier = URL(filePath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)

func dessiner(_ cote: Int) -> Data {
    let ctx = CGContext(data: nil, width: cote, height: cote, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: CGFloat(cote) / 1024, y: CGFloat(cote) / 1024)
    let fond = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 186, cornerHeight: 186, transform: nil)
    ctx.saveGState()
    ctx.addPath(fond)
    ctx.clip()
    let teintes = [CGColor(srgbRed: 0.13, green: 0.55, blue: 0.56, alpha: 1), CGColor(srgbRed: 0.05, green: 0.21, blue: 0.33, alpha: 1)]
    ctx.drawLinearGradient(CGGradient(colorsSpace: nil, colors: teintes as CFArray, locations: nil)!,
                           start: CGPoint(x: 300, y: 924), end: CGPoint(x: 724, y: 100),
                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    ctx.restoreGState()
    // Quatre coins d'une sélection.
    ctx.setStrokeColor(CGColor(srgbRed: 0.95, green: 0.98, blue: 0.97, alpha: 1))
    ctx.setLineWidth(46)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    for (x, y, dx, dy) in [(270.0, 270.0, 130.0, 130.0), (754, 270, -130, 130), (270, 754, 130, -130), (754, 754, -130, -130)] {
        ctx.addLines(between: [CGPoint(x: x + dx, y: y), CGPoint(x: x, y: y), CGPoint(x: x, y: y + dy)])
    }
    ctx.strokePath()
    // Déclic : un point et trois éclats.
    ctx.setFillColor(CGColor(srgbRed: 1, green: 0.66, blue: 0.22, alpha: 1))
    ctx.setStrokeColor(CGColor(srgbRed: 1, green: 0.66, blue: 0.22, alpha: 1))
    ctx.fillEllipse(in: CGRect(x: 432, y: 432, width: 160, height: 160))
    ctx.setLineWidth(38)
    for angle in [20.0, 65, 110].map({ $0 * .pi / 180 }) {
        ctx.move(to: CGPoint(x: 512 + 128 * cos(angle), y: 512 + 128 * sin(angle)))
        ctx.addLine(to: CGPoint(x: 512 + 188 * cos(angle), y: 512 + 188 * sin(angle)))
    }
    ctx.strokePath()
    return NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
}

for taille in [16, 32, 128, 256, 512] {
    try dessiner(taille).write(to: dossier.appending(path: "icon_\(taille)x\(taille).png"))
    try dessiner(taille * 2).write(to: dossier.appending(path: "icon_\(taille)x\(taille)@2x.png"))
}
