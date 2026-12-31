import Foundation

extension Application {
    /// La balance se montre quand elle sert à ce compte : déjà reliée, ou ouverte par le serveur (`withingsVisibleIci`).
    public var withingsVisible: Bool { withingsConnecte || withingsAutorise }

    /// Demande l'état au serveur (`rafraichirEtatWithings`), puis lit les pesées si la balance est reliée.
    public func rafraichirWithings() async {
        guard etat == .connectee, let serveur = try? await compte.serveur() else { return }
        let r = await serveur.appelerWithings("etat")
        guard r.erreur == nil else { return }
        withingsConnecte = r.corps["connecte"] == .bool(true)
        withingsAutorise = r.corps["autorise"] == .bool(true)
        withingsConnu = true
        await lireWithings()
    }

    /// Les pesées des 90 derniers jours complètent les jours qui n'en ont pas (`synchroniserWithings`) : au plus toutes les 30 minutes,
    /// sauf demande expresse. Rend le nombre de journées complétées.
    @discardableResult
    public func lireWithings(forcer: Bool = false) async -> Int {
        guard withingsConnecte, let depot, etat == .connectee else { return 0 }
        if !forcer && horloge() - derniereLectureWithings < Withings.delaiEntreLectures { return 0 }
        derniereLectureWithings = horloge()
        guard let serveur = try? await compte.serveur() else { return 0 }
        let depuis = Int(horloge()) - Withings.joursDePesees * 86400
        let r = await serveur.appelerWithings("mesures", ["depuis": .nombre(Double(depuis))])
        if r.corps["connecte"] == .bool(false) { withingsConnecte = false }
        guard r.erreur == nil, MathJS.nombre(r.corps["status"]) == 0, let groupes = r.corps["body"]?["measuregrps"]?.liste else { return 0 }
        guard self.depot === depot else { return 0 }
        return rangerWithings(groupes, dans: depot)
    }

    private func rangerWithings(_ groupes: [JSONValeur], dans depot: Depot) -> Int {
        guard Regles.natives else { return depot.importerWithings(groupes: groupes) }
        let r = depot.rangerWithings(groupes: groupes)
        noterDouteuses(r.douteuses, de: "withings")
        return r.completes
    }

    /// Importe maintenant ; rend ce qu'il faut dire à la personne.
    public func importerMaintenantWithings() async -> String {
        guard etat == .connectee else { return "Connecte-toi d'abord." }
        guard let serveur = try? await compte.serveur() else { return "Le serveur Withings ne répond pas. Réessaie dans un instant." }
        let r = await serveur.appelerWithings("mesures", ["depuis": .nombre(Double(Int(horloge()) - Withings.joursDePesees * 86400))])
        if r.corps["connecte"] == .bool(false) { withingsConnecte = false }
        if r.corps["code"]?.texte == "pro_requis" { withingsAutorise = false; return "La balance Withings n'est pas ouverte sur ce compte." }
        if let e = r.erreur { return e }
        guard MathJS.nombre(r.corps["status"]) == 0, let groupes = r.corps["body"]?["measuregrps"]?.liste, !groupes.isEmpty else { return "Aucune pesée trouvée sur ton compte Withings." }
        let n = depot.map { rangerWithings(groupes, dans: $0) } ?? 0
        derniereLectureWithings = horloge()
        if n == 0 && !(peseesDouteuses["withings"] ?? []).isEmpty { return "Une pesée est loin de ton poids habituel : dis si elle est à toi." }
        return n > 0 ? "\(n) journée\(n > 1 ? "s" : "") complétée\(n > 1 ? "s" : "") par ta balance." : "Tout est déjà à jour : aucune pesée nouvelle."
    }

    /// Délie la balance de ce compte (`deconnexionWithings`).
    public func deconnecterWithings() async {
        guard etat == .connectee, let serveur = try? await compte.serveur() else { return }
        let r = await serveur.appelerWithings("deconnecter")
        if r.erreur == nil { withingsConnecte = false }
    }
}
