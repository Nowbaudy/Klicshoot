import AppKit
import SwiftUI

enum Autorisation {
    static var accordee: Bool { CGPreflightScreenCaptureAccess() }

    @MainActor static func ouvrirReglages() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    /// macOS n'applique parfois l'autorisation qu'au lancement suivant.
    @MainActor static func relancer() {
        let relance = Process()
        relance.executableURL = URL(filePath: "/bin/sh")
        relance.arguments = ["-c", "while kill -0 \"$0\" 2>/dev/null; do sleep 0.1; done; open \"$1\"",
                             String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath]
        do {
            try relance.run()
            NSApp.terminate(nil)
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}

struct VueAutorisation: View {
    var fermer: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Klicshoot a besoin de voir l'écran", systemImage: "camera.viewfinder")
                .font(.title2.bold())
            Text("macOS demande votre accord avant qu'une app puisse capturer l'écran. Klicshoot ne s'en sert que lorsque vous lancez une capture. Les images restent sur ce Mac : rien n'est envoyé.")
            VStack(alignment: .leading, spacing: 6) {
                Text("1. Cliquez sur « Demander l'autorisation ».")
                Text("2. Activez Klicshoot dans Confidentialité et sécurité > Enregistrement de l'écran.")
                Text("3. Relancez Klicshoot.")
            }
            Text("Vous avez déjà refusé ? macOS ne repose pas la question : ouvrez directement les Réglages Système.")
                .font(.callout).foregroundStyle(.secondary)
            HStack {
                Button("Ouvrir les Réglages Système") { Autorisation.ouvrirReglages() }
                Button("Relancer Klicshoot") { Autorisation.relancer() }
                Spacer()
                Button("Demander l'autorisation") {
                    if CGRequestScreenCaptureAccess() { fermer() }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(22)
        .frame(width: 560)
    }
}
