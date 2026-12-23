import AppKit
import KlicshootCore
import ScreenCaptureKit

/// Image d'un écran, prise avant l'affichage de tout overlay.
struct EcranFige: @unchecked Sendable {
    let image: CGImage
    /// Cadre AppKit global.
    let cadre: CGRect
    /// Hauteur masquée par l'encoche.
    let margeHaute: CGFloat
}

enum ErreurCapture: LocalizedError {
    case aucunEcran

    var errorDescription: String? { "Aucun écran n'a pu être capturé." }
}

enum CaptureEcran {
    private struct Demande: @unchecked Sendable {
        let filtre: SCContentFilter
        let cadre: CGRect
        let margeHaute: CGFloat
    }

    @MainActor static func tousLesEcrans() async throws -> [EcranFige] {
        let contenu = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        let demandes = NSScreen.screens.compactMap { ecran -> Demande? in
            let cle = NSDeviceDescriptionKey("NSScreenNumber")
            guard let id = ecran.deviceDescription[cle] as? CGDirectDisplayID,
                  let affichage = contenu.displays.first(where: { $0.displayID == id }) else { return nil }
            return Demande(filtre: SCContentFilter(display: affichage, excludingWindows: []),
                           cadre: ecran.frame, margeHaute: ecran.safeAreaInsets.top)
        }
        guard !demandes.isEmpty else { throw ErreurCapture.aucunEcran }
        return try await withThrowingTaskGroup(of: EcranFige.self) { groupe in
            for demande in demandes { groupe.addTask { try await capturer(demande) } }
            var resultats: [EcranFige] = []
            for try await ecran in groupe { resultats.append(ecran) }
            return resultats
        }
    }

    private static func capturer(_ demande: Demande) async throws -> EcranFige {
        let configuration = SCStreamConfiguration()
        // Échelle propre à chaque écran : 2 en Retina, 1 sur un écran classique.
        let echelle = CGFloat(demande.filtre.pointPixelScale)
        configuration.width = Int((demande.cadre.width * echelle).rounded())
        configuration.height = Int((demande.cadre.height * echelle).rounded())
        configuration.captureResolution = .best
        configuration.showsCursor = false
        let image = try await SCScreenshotManager.captureImage(contentFilter: demande.filtre, configuration: configuration)
        return EcranFige(image: image, cadre: demande.cadre, margeHaute: demande.margeHaute)
    }
}
