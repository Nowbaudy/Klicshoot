/// Pile annuler/rétablir. Une nouvelle action efface ce qui pouvait être rétabli.
public struct Historique<Etat> {
    public private(set) var present: Etat
    private var passe: [Etat] = []
    private var futur: [Etat] = []

    public init(_ initial: Etat) { present = initial }

    public var peutAnnuler: Bool { !passe.isEmpty }
    public var peutRetablir: Bool { !futur.isEmpty }

    public mutating func enregistrer(_ etat: Etat) {
        passe.append(present)
        present = etat
        futur.removeAll()
    }

    @discardableResult
    public mutating func annuler() -> Bool {
        guard let precedent = passe.popLast() else { return false }
        futur.append(present)
        present = precedent
        return true
    }

    @discardableResult
    public mutating func retablir() -> Bool {
        guard let suivant = futur.popLast() else { return false }
        passe.append(present)
        present = suivant
        return true
    }
}
