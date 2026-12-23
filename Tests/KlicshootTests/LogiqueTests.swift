import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import KlicshootCore

/// Image de test dont chaque pixel a une couleur calculable.
func imageTest(_ largeur: Int, _ hauteur: Int, _ couleur: (Int, Int) -> (UInt8, UInt8, UInt8)) -> CGImage {
    let ctx = CGContext(data: nil, width: largeur, height: hauteur, bitsPerComponent: 8, bytesPerRow: largeur * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let p = ctx.data!.assumingMemoryBound(to: UInt8.self)
    for y in 0..<hauteur {
        for x in 0..<largeur {
            let c = couleur(x, y), i = (y * largeur + x) * 4
            p[i] = c.0; p[i + 1] = c.1; p[i + 2] = c.2; p[i + 3] = 255
        }
    }
    return ctx.makeImage()!
}

func degrade(_ x: Int, _ y: Int) -> (UInt8, UInt8, UInt8) { (UInt8(x % 256), UInt8(y % 256), UInt8((x / 256) * 16 + y / 256)) }

struct Pixels {
    let largeur: Int, hauteur: Int, octets: [UInt8]
    init(_ image: CGImage) {
        largeur = image.width; hauteur = image.height
        let ctx = CGContext(data: nil, width: largeur, height: hauteur, bitsPerComponent: 8, bytesPerRow: largeur * 4,
                            space: image.colorSpace!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: largeur, height: hauteur))
        octets = Array(UnsafeRawBufferPointer(start: ctx.data!, count: largeur * hauteur * 4))
    }
    subscript(x: Int, y: Int) -> [UInt8] { Array(octets[((y * largeur + x) * 4)..<((y * largeur + x) * 4 + 3)]) }
}

let rouge = Couleur.palette[0]

@Suite struct GeometrieTests {
    // Écran Retina principal, écran externe 1x à droite et plus haut, écran 2x à gauche en coordonnées négatives.
    let ecrans = [
        GeometrieEcran(cadre: CGRect(x: 0, y: 0, width: 1512, height: 982), taillePixels: CGSize(width: 3024, height: 1964)),
        GeometrieEcran(cadre: CGRect(x: 1512, y: 200, width: 1920, height: 1080), taillePixels: CGSize(width: 1920, height: 1080)),
        GeometrieEcran(cadre: CGRect(x: -2560, y: -300, width: 2560, height: 1440), taillePixels: CGSize(width: 5120, height: 2880)),
    ]

    @Test func globalVersLocal() {
        #expect(ecrans[0].local(depuisGlobal: CGPoint(x: 0, y: 982)) == .zero)
        #expect(ecrans[1].local(depuisGlobal: CGPoint(x: 1612, y: 1180)) == CGPoint(x: 100, y: 100))
        #expect(ecrans[2].local(depuisGlobal: CGPoint(x: -2560, y: -300)) == CGPoint(x: 0, y: 1440))
    }

    @Test func ecranSousLePoint() {
        #expect(GeometrieEcran.indice(contenant: CGPoint(x: 10, y: 982), parmi: ecrans) == 0)
        #expect(GeometrieEcran.indice(contenant: CGPoint(x: 1512, y: 500), parmi: ecrans) == 1)
        #expect(GeometrieEcran.indice(contenant: CGPoint(x: -1, y: 0), parmi: ecrans) == 2)
        #expect(GeometrieEcran.indice(contenant: CGPoint(x: 9999, y: 0), parmi: ecrans) == nil)
    }

    @Test func memeZoneEchellesDifferentes() {
        let zone = CGRect(x: 10, y: 20, width: 100, height: 50)
        #expect(ecrans[0].pixels(zone) == CGRect(x: 20, y: 40, width: 200, height: 100))
        #expect(ecrans[1].pixels(zone) == zone)
    }

    @Test func calageSurLesPixels() {
        let zone = CGRect(x: 10.2, y: 20.3, width: 30.4, height: 40.1)
        #expect(ecrans[0].aligner(zone) == CGRect(x: 10, y: 20.5, width: 30.5, height: 40))
        #expect(ecrans[1].aligner(zone) == CGRect(x: 10, y: 20, width: 31, height: 40))
    }

    @Test func couvertureEtDebordement() {
        #expect(ecrans[1].pixelsCouvrants(CGRect(x: 1.2, y: 1.2, width: 1, height: 1)) == CGRect(x: 1, y: 1, width: 2, height: 2))
        #expect(ecrans[0].pixels(CGRect(x: 1500, y: 970, width: 100, height: 100)) == CGRect(x: 3000, y: 1940, width: 24, height: 24))
        #expect(ecrans[0].pixels(CGRect(x: 5000, y: 0, width: 10, height: 10)) == .zero)
    }

    @Test func bordsAtteignables() {
        #expect(ecrans[0].borner(CGPoint(x: 1511.5, y: 981)) == CGPoint(x: 1512, y: 982))
        #expect(ecrans[0].borner(CGPoint(x: -5, y: 40)) == CGPoint(x: 0, y: 40))
    }
}

@Suite struct SelectionTests {
    let limites = CGRect(x: 0, y: 0, width: 1000, height: 800)
    let r = CGRect(x: 100, y: 100, width: 200, height: 100)

    @Test func traceDansTousLesSens() {
        #expect(Selection.rect(de: CGPoint(x: 300, y: 200), a: CGPoint(x: 100, y: 100)) == r)
    }

    @Test func deplacementRetenuParLesBords() {
        #expect(Selection.deplacer(r, de: CGSize(width: 10, height: -20), dans: limites).origin == CGPoint(x: 110, y: 80))
        let coin = Selection.deplacer(r, de: CGSize(width: 9999, height: 9999), dans: limites)
        #expect(coin == CGRect(x: 800, y: 700, width: 200, height: 100))
    }

    @Test func redimensionnement() {
        #expect(Selection.redimensionner(r, .droite, vers: CGPoint(x: 350, y: 0)) == CGRect(x: 100, y: 100, width: 250, height: 100))
        #expect(Selection.redimensionner(r, .hautGauche, vers: CGPoint(x: 50, y: 60)) == CGRect(x: 50, y: 60, width: 250, height: 140))
        // Franchir le bord opposé.
        #expect(Selection.redimensionner(r, .gauche, vers: CGPoint(x: 400, y: 0)) == CGRect(x: 300, y: 100, width: 100, height: 100))
    }

    @Test func priseDesPoignees() {
        for p in Poignee.allCases { #expect(Selection.poignee(sous: p.position(sur: r), de: r) == p) }
        #expect(Selection.poignee(sous: CGPoint(x: 160, y: 150), de: r) == nil)
    }

    @Test func barreToujoursVisible() {
        let taille = CGSize(width: 400, height: 80)
        for x in stride(from: 0.0, through: 990, by: 45) {
            for y in stride(from: 0.0, through: 790, by: 45) {
                for cote in [5.0, 200, 1000] {
                    let s = CGRect(x: x, y: y, width: cote, height: cote).intersection(limites)
                    #expect(limites.contains(Placement.barre(taille: taille, selection: s, limites: limites)))
                    #expect(limites.contains(Placement.etiquette(taille: CGSize(width: 90, height: 20), selection: s, limites: limites)))
                }
            }
        }
        #expect(Placement.barre(taille: taille, selection: CGRect(x: 100, y: 100, width: 600, height: 100), limites: limites).minY == 210)
        #expect(Placement.barre(taille: taille, selection: CGRect(x: 100, y: 600, width: 600, height: 200), limites: limites).maxY == 590)
    }
}

@Suite struct HistoriqueTests {
    @Test func annulerRetablir() {
        var h = Historique([Int]())
        #expect(!h.annuler() && !h.retablir())
        h.enregistrer([1]); h.enregistrer([1, 2])
        #expect(h.annuler() && h.present == [1])
        #expect(h.annuler() && h.present == [])
        #expect(!h.peutAnnuler)
        #expect(h.retablir() && h.retablir() && h.present == [1, 2])
        #expect(!h.peutRetablir)
    }

    @Test func nouvelleActionEffaceLeFutur() {
        var h = Historique([Int]())
        h.enregistrer([1]); h.annuler(); h.enregistrer([2])
        #expect(!h.retablir() && h.present == [2])
    }
}

@Suite struct ExportTests {
    func source(echelle: Int) -> ImageFigee {
        ImageFigee(image: imageTest(300 * echelle, 200 * echelle, degrade), cadre: CGRect(x: 0, y: 0, width: 300, height: 200))
    }

    @Test(arguments: [1, 2]) func pixelsExactsEnResolutionNative(echelle: Int) throws {
        let sortie = Pixels(try #require(Export.image(de: source(echelle: echelle), selection: CGRect(x: 30, y: 40, width: 50, height: 60), annotations: [])))
        #expect(sortie.largeur == 50 * echelle && sortie.hauteur == 60 * echelle)
        for (x, y) in [(0, 0), (50 * echelle - 1, 0), (0, 60 * echelle - 1), (17, 23)] {
            let c = degrade(30 * echelle + x, 40 * echelle + y)
            #expect(sortie[x, y] == [c.0, c.1, c.2])
        }
    }

    @Test func annotationAuBonEndroit() throws {
        let fond = ImageFigee(image: imageTest(600, 400) { _, _ in (255, 255, 255) }, cadre: CGRect(x: 0, y: 0, width: 300, height: 200))
        let fleche = Annotation(.fleche(CGPoint(x: 60, y: 60), CGPoint(x: 160, y: 60)), couleur: rouge, epaisseur: .epaisse)
        let sortie = Pixels(try #require(Export.image(de: fond, selection: CGRect(x: 50, y: 50, width: 200, height: 100), annotations: [fleche])))
        // Point (130, 60) de l'écran = pixel (160, 20) de l'export 2x.
        #expect(sortie[160, 20][0] > 200 && sortie[160, 20][1] < 80)
        #expect(sortie[160, 120] == [255, 255, 255])
        #expect(sortie[160, 180] == [255, 255, 255])
    }

    @Test func texteAEndroitEtDansLeBonSens() throws {
        let fond = ImageFigee(image: imageTest(200, 100) { _, _ in (255, 255, 255) }, cadre: CGRect(x: 0, y: 0, width: 200, height: 100))
        let texte = Annotation(.texte("L", CGPoint(x: 10, y: 10)), couleur: Couleur.palette[6], epaisseur: .tresEpaisse)
        let p = Pixels(try #require(Export.image(de: fond, selection: CGRect(x: 0, y: 0, width: 200, height: 100), annotations: [texte])))
        func sombres(_ lignes: Range<Int>) -> Int { lignes.reduce(0) { n, y in n + (0..<200).count { p[$0, y][0] < 128 } } }
        // La barre du L est en bas.
        let ys = (0..<100).filter { sombres($0..<($0 + 1)) > 0 }
        let haut = try #require(ys.first), bas = try #require(ys.last)
        #expect(haut > 10)
        #expect(sombres((bas - 2)..<(bas + 1)) > 2 * sombres(haut..<(haut + 3)))
    }

    /// Deux images différentes mais de même moyenne par bloc donnent un résultat identique :
    /// rien dans l'export ne permet de retrouver l'original.
    @Test func floutageIrreversible() throws {
        let cadre = CGRect(x: 0, y: 0, width: 200, height: 200)
        let damier = ImageFigee(image: imageTest(400, 400) { x, y in (x + y) % 2 == 0 ? (0, 0, 0) : (200, 200, 200) }, cadre: cadre)
        let rayures = ImageFigee(image: imageTest(400, 400) { x, _ in x % 2 == 0 ? (0, 0, 0) : (200, 200, 200) }, cadre: cadre)
        let flou = Annotation(.floutage(CGRect(x: 32, y: 32, width: 96, height: 64)), couleur: rouge, epaisseur: .moyenne)
        let zone = CGRect(x: 32, y: 32, width: 96, height: 64)
        let a = Pixels(try #require(Export.image(de: damier, selection: zone, annotations: [flou])))
        let b = Pixels(try #require(Export.image(de: rayures, selection: zone, annotations: [flou])))
        #expect(a.octets == b.octets)
        #expect(a[0, 0] == [100, 100, 100] && a[191, 127] == [100, 100, 100])
    }

    @Test func floutageCouvreLesBordsFractionnaires() throws {
        let source = ImageFigee(image: imageTest(200, 200) { x, y in (x + y) % 2 == 0 ? (0, 0, 0) : (200, 200, 200) }, cadre: CGRect(x: 0, y: 0, width: 200, height: 200))
        let flou = Annotation(.floutage(CGRect(x: 20.4, y: 20.4, width: 60.2, height: 60.2)), couleur: rouge, epaisseur: .moyenne)
        let p = Pixels(try #require(Export.image(de: source, selection: CGRect(x: 20, y: 20, width: 61, height: 61), annotations: [flou])))
        for y in 0..<61 { for x in 0..<61 { #expect(abs(Int(p[x, y][0]) - 100) <= 2) } }
    }

    @Test func floutageGardeLesCouleursALeurPlace() throws {
        let source = ImageFigee(image: imageTest(200, 200) { _, y in y < 100 ? (250, 0, 0) : (0, 0, 250) }, cadre: CGRect(x: 0, y: 0, width: 200, height: 200))
        let p = Pixels(try #require(source.floutee(CGRect(x: 0, y: 0, width: 200, height: 200))))
        #expect(p[100, 10][0] > 200 && p[100, 190][2] > 200)
    }

    @Test func pngRelisibleAvecDensiteRetina() throws {
        let image = try #require(Export.image(de: source(echelle: 2), selection: CGRect(x: 0, y: 0, width: 40, height: 30), annotations: []))
        let png = try #require(Export.donnees(image, type: .png, echelle: 2))
        let lecteur = try #require(CGImageSourceCreateWithData(png as CFData, nil))
        let relue = try #require(CGImageSourceCreateImageAtIndex(lecteur, 0, nil))
        #expect(Pixels(relue).octets == Pixels(image).octets)
        let p = CGImageSourceCopyPropertiesAtIndex(lecteur, 0, nil) as? [CFString: Any]
        #expect(((p?[kCGImagePropertyDPIWidth] as? Double) ?? 0).rounded() == 144)
    }

    @Test func enregistrementSansEcraser() throws {
        let dossier = FileManager.default.temporaryDirectory.appending(path: "klicshoot-\(UUID())/sous-dossier")
        defer { try? FileManager.default.removeItem(at: dossier.deletingLastPathComponent()) }
        let date = Date(timeIntervalSince1970: 0)
        let un = try Export.enregistrer(Data([1]), dans: dossier, date: date)
        let deux = try Export.enregistrer(Data([2]), dans: dossier, date: date)
        #expect(un != deux && deux.lastPathComponent.hasSuffix("(2).png"))
        #expect(try Data(contentsOf: un) == Data([1]))
    }

    @Test func selectionVide() {
        #expect(Export.image(de: source(echelle: 1), selection: .zero, annotations: []) == nil)
    }
}
