import Foundation

extension Application {
    /// Lit mes liens (demandes à accepter, gymbros acceptés) et publie ma saison pour mes gymbros. Sans réseau, rien ne change.
    public func actualiserGymbro() async {
        guard etat == .connectee, let serveur = try? await compte.serveur() else { return }
        if let liens = try? await serveur.gymbroLiens() {
            gymbroDemandes = liens.filter { $0.recue && !$0.acceptee }.count
            gymbroAmis = liens.filter(\.acceptee).count
        }
        await publierMaSaison(serveur)
        await chargerDefis()
    }

    /// Mon cadre : celui que j'ai choisi, sinon le plus beau débloqué ; « aucun » l'enlève (`monCadre`).
    func monCadre(_ calculs: Calculs, palierMax: Int) -> String? {
        let dispo = PasseSaisonRegles.recompenses.filter { $0.sorte == .cadre && $0.palier <= palierMax }.map(\.cle)
        let choix = depot?.coffre.profil["cadre"]?.texte
        if choix == "aucun" { return nil }
        if let choix, dispo.contains(choix) { return choix }
        return dispo.last
    }

    /// Publie l'XP de ma saison (une fois par valeur) : mes gymbros me voient dans leur classement (`publierMaSaison`).
    func publierMaSaison(_ serveur: ServeurSupabase) async {
        guard let coffre = depot?.coffre else { return }
        let calculs = Calculs(coffre: coffre, aujourdHui: aujourdHui())
        let p = calculs.passeSaison()
        let cadre = monCadre(calculs, palierMax: calculs.palierMax(p))
        let cle = serveur.utilisateur + p.saison.id + "|\(p.xp)|\(p.palier)|" + (cadre ?? "")
        if cle == saisonPubliee { return }
        saisonPubliee = cle
        do { try await serveur.publierSaison(id: p.saison.id, xp: p.xp, palier: p.palier, cadre: cadre) } catch { saisonPubliee = "" }
    }
}
