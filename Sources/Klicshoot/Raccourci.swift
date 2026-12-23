import AppKit
import Carbon.HIToolbox

struct Raccourci: Codable, Equatable {
    var touche: UInt32
    /// Modificateurs au format Carbon.
    var modificateurs: UInt32

    static let parDefaut = Raccourci(touche: UInt32(kVK_ANSI_1), modificateurs: UInt32(cmdKey | shiftKey))

    init(touche: UInt32, modificateurs: UInt32) {
        self.touche = touche
        self.modificateurs = modificateurs
    }

    init(event: NSEvent) {
        var m = 0
        if event.modifierFlags.contains(.command) { m |= cmdKey }
        if event.modifierFlags.contains(.shift) { m |= shiftKey }
        if event.modifierFlags.contains(.option) { m |= optionKey }
        if event.modifierFlags.contains(.control) { m |= controlKey }
        self.init(touche: UInt32(event.keyCode), modificateurs: UInt32(m))
    }

    private static let touchesFonction: [Int: String] = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7",
        kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13",
        kVK_F14: "F14", kVK_F15: "F15", kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19",
    ]
    private static let touchesNommees: [Int: String] = [
        kVK_Space: "Espace", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
    ]

    /// Sans Cmd, Ctrl ou Option, le raccourci bloquerait la frappe normale. Les touches F font exception.
    var estUtilisable: Bool {
        modificateurs & UInt32(cmdKey | controlKey | optionKey) != 0 || Self.touchesFonction[Int(touche)] != nil
    }

    var description: String {
        var texte = ""
        if modificateurs & UInt32(controlKey) != 0 { texte += "⌃" }
        if modificateurs & UInt32(optionKey) != 0 { texte += "⌥" }
        if modificateurs & UInt32(shiftKey) != 0 { texte += "⇧" }
        if modificateurs & UInt32(cmdKey) != 0 { texte += "⌘" }
        return texte + nomTouche
    }

    private var nomTouche: String {
        if let nom = Self.touchesFonction[Int(touche)] ?? Self.touchesNommees[Int(touche)] { return nom }
        let simple = caractere(maj: false), majuscule = caractere(maj: true)
        // Sur un clavier AZERTY, la rangée du haut donne « & » : le chiffre est plus parlant.
        if let c = majuscule.first, c.isNumber { return majuscule }
        return simple.isEmpty ? "touche \(touche)" : simple.uppercased()
    }

    private func caractere(maj: Bool) -> String {
        guard let clavier = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointeur = TISGetInputSourceProperty(clavier, kTISPropertyUnicodeKeyLayoutData) else { return "" }
        let donnees = Unmanaged<CFData>.fromOpaque(pointeur).takeUnretainedValue() as Data
        var etat: UInt32 = 0, longueur = 0
        var caracteres = [UniChar](repeating: 0, count: 4)
        let statut = donnees.withUnsafeBytes { octets in
            UCKeyTranslate(octets.bindMemory(to: UCKeyboardLayout.self).baseAddress, UInt16(touche),
                           UInt16(kUCKeyActionDisplay), maj ? UInt32(shiftKey >> 8) : 0, UInt32(LMGetKbdType()),
                           OptionBits(kUCKeyTranslateNoDeadKeysMask), &etat, 4, &longueur, &caracteres)
        }
        guard statut == noErr else { return "" }
        return String(utf16CodeUnits: caracteres, count: longueur).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum ErreurRaccourci: Error, Equatable {
    case reserveParMacOS, dejaPris, refuse(OSStatus)

    func message(_ raccourci: Raccourci) -> String {
        switch self {
        case .reserveParMacOS:
            "\(raccourci.description) est déjà utilisé par macOS. Choisissez-en un autre, ou libérez-le dans Réglages Système > Clavier > Raccourcis clavier."
        case .dejaPris:
            "\(raccourci.description) est déjà pris par une autre app. Choisissez-en un autre."
        case let .refuse(code):
            "macOS a refusé \(raccourci.description) (code \(code)). Choisissez-en un autre."
        }
    }
}

/// Raccourci global via Carbon : aucune autorisation Accessibilité nécessaire.
@MainActor final class RaccourciGlobal {
    var surAppui: (() -> Void)?
    private var reference: EventHotKeyRef?
    private var gestionnaire: EventHandlerRef?

    func activer(_ raccourci: Raccourci) throws(ErreurRaccourci) {
        desactiver()
        if Self.utiliseParMacOS(raccourci) { throw .reserveParMacOS }
        installerGestionnaire()
        let id = EventHotKeyID(signature: 0x4B4C_4943, id: 1) // « KLIC »
        // Le mode exclusif est le seul qui signale un conflit avec une autre app.
        let statut = RegisterEventHotKey(raccourci.touche, raccourci.modificateurs, id,
                                         GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &reference)
        guard statut == noErr else {
            reference = nil
            throw statut == OSStatus(eventHotKeyExistsErr) ? .dejaPris : .refuse(statut)
        }
    }

    func desactiver() {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
    }

    private func installerGestionnaire() {
        guard gestionnaire == nil else { return }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, contexte in
            guard let contexte else { return OSStatus(eventNotHandledErr) }
            let adresse = UInt(bitPattern: contexte)
            // Carbon appelle ce gestionnaire sur le fil principal.
            MainActor.assumeIsolated {
                guard let pointeur = UnsafeRawPointer(bitPattern: adresse) else { return }
                Unmanaged<RaccourciGlobal>.fromOpaque(pointeur).takeUnretainedValue().surAppui?()
            }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &gestionnaire)
    }

    static func utiliseParMacOS(_ raccourci: Raccourci) -> Bool {
        var liste: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&liste) == noErr, let cles = liste?.takeRetainedValue() as? [[String: Any]] else { return false }
        return cles.contains { cle in
            (cle[kHISymbolicHotKeyEnabled as String] as? Bool) == true
                && (cle[kHISymbolicHotKeyCode as String] as? Int) == Int(raccourci.touche)
                && ((cle[kHISymbolicHotKeyModifiers as String] as? Int) ?? 0) & 0x1F00 == Int(raccourci.modificateurs)
        }
    }
}
