import Foundation

extension Application {
    /// Lit mes liens (demandes à accepter, gymbros acceptés) et publie ma saison pour mes gymbros. Sans réseau, rien ne change.
    public func actualiserGymbro() async {
        guard etat == .connectee, let serveur = try? await compte.serveur() else { return }
        if let liens = try? await serveur.gymbroLiens() { gymbroLiens = liens }
        await publierMaSaison(serveur)
        await chargerDefis()
        await chargerProfilSocial()
        await chargerDirect()
        await rafraichirWithings()
    }

    /// Les demandes à accepter, et les gymbros acceptés (badge « En équipe »).
    public var gymbroDemandes: Int { gymbroLiens.filter { $0.recue && !$0.acceptee }.count }
    public var gymbroAmis: Int { gymbroLiens.filter(\.acceptee).count }

    /// La rangée de Séance : mes gymbros, ceux qui s'entraînent en ce moment d'abord.
    public var rondsGymbros: [RondGymbro] {
        Gymbro.ronds(gymbroLiens, photos: gymbroPhotos, dernieres: gymbroDernieres, enSeance: Set(directVisibles.map { $0.pseudo.lowercased() }), aujourdHui: aujourdHui())
    }

    /// La photo et la dernière séance de mes gymbros, pour leur rangée : relues au plus toutes les cinq minutes, ou dès qu'un gymbro
    /// arrive ou s'en va. Sans réseau, rien ne change et la prochaine fois réessaie.
    public func chargerRondsGymbros() async {
        let noms = Set(gymbroLiens.filter(\.acceptee).map(\.id)), moi = utilisateur
        guard etat == .connectee, !noms.isEmpty, noms != gymbrosLus || horloge() - gymbrosLusLe > 300 else { return }
        gymbrosLus = noms
        gymbrosLusLe = horloge()
        guard let serveur = try? await compte.serveur() else { gymbrosLus = []; return }
        async let profils = try? serveur.gymbroProfils()
        async let fil = try? serveur.gymbroFil()
        let (lus, seances) = await (profils, fil)
        guard utilisateur == moi else { return }
        if let lus { noterPhotos(lus) }
        if let seances { noterDernieres(seances.fil) }
        if lus == nil || seances == nil { gymbrosLus = [] }
    }

    func noterPhotos(_ profils: [ProfilAmi]) {
        gymbroPhotos = profils.reduce(into: [:]) { photos, p in photos[p.pseudo.lowercased()] = p.avatar }
    }

    func noterDernieres(_ fil: [SeanceAmi]) {
        gymbroDernieres = fil.reduce(into: [:]) { jours, s in
            let nom = s.pseudo.lowercased(), jour = s.donnees["date"]?.texte ?? ""
            if jour > jours[nom] ?? "" { jours[nom] = jour }
        }
    }

    /// Le compte se ferme : rien de ses gymbros ni de son profil partagé ne reste pour le suivant.
    func oublierLesGymbros() {
        gymbroLiens = []
        gymbroPhotos = [:]
        gymbroDernieres = [:]
        gymbrosLus = []
        directAmis = []
        duos = []
        defis = []
        profilSocial = nil
        saisonPubliee = ""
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

/// Ma photo et ma bio, telles que mes gymbros les voient.
public struct ProfilSocial: Equatable, Sendable {
    public var bio: String
    public var avatar: String?
}

extension Application {
    public static let messageBioInterdite = "Cette bio contient un mot non autorisé. Modifie-la puis réessaie."
    public static let longueurBio = 160

    /// Lit ma photo et ma bio (`chargerMonProfil`). Sans réseau, rien ne change.
    func chargerProfilSocial() async {
        guard etat == .connectee else { return }
        let moi = utilisateur
        do {
            let l = try await compte.serveur().lireMonProfilSocial()
            guard etat == .connectee, utilisateur == moi else { return }
            profilSocial = ProfilSocial(bio: l.bio, avatar: l.avatar)
            profilSocialIndisponible = false
        } catch {
            if Messages.sqlManquant(error) { profilSocialIndisponible = true; profilSocial = nil }
        }
    }

    /// Enregistre ma bio et ma photo (`enregistrerProfil`) ; une photo `nil` l'efface. Rend ce qu'il faut dire si ça n'a pas marché.
    public func enregistrerProfilSocial(bio: String, avatar: String?) async -> String? {
        guard etat == .connectee, profilSocial != nil else { return Messages.sqlAbsent }
        let propre = String(bio.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Application.longueurBio))
        if Pseudo.texteInterdit(propre) { return Application.messageBioInterdite }
        let moi = utilisateur
        do {
            try await compte.serveur().ecrireMonProfilSocial(bio: propre, avatar: avatar)
            guard utilisateur == moi else { return nil }
            profilSocial = ProfilSocial(bio: propre, avatar: avatar)
            version += 1
            return nil
        } catch {
            if Messages.sqlManquant(error) { return Messages.sqlAbsent }
            if case .refus(_, _, let m)? = error as? ErreurServeur { return "Enregistrement du profil impossible : " + m }
            return "Enregistrement du profil impossible : " + Messages.compte(error)
        }
    }

    /// Partage, ou non, mes séances avec mes gymbros (`basculerPartageSeances`). Rend ce qu'il faut dire si ça n'a pas marché.
    public func changerPartageSeances(_ actif: Bool) async -> String? {
        guard etat == .connectee, pseudo != nil else { return nil }
        do {
            try await compte.serveur().ecrirePartageSeances(actif)
            partageSeances = actif
            return nil
        } catch { return "Impossible de changer le partage : " + Messages.compte(error) }
    }

    /// Le cadre de mon avatar (`monCadre`) : celui que j'ai choisi, sinon le plus beau débloqué.
    public func cadreChoisi() -> String? {
        guard let coffre = depot?.coffre else { return nil }
        let calculs = Calculs(coffre: coffre, aujourdHui: aujourdHui())
        return monCadre(calculs, palierMax: calculs.palierMax())
    }

    /// Choisit le cadre de mon avatar, ou « aucun » (`choisirCadre`) ; le choix suit le compte (profil synchronisé).
    public func choisirCadre(_ cle: String) {
        let valides = Set(["aucun"] + PasseSaisonRegles.recompenses.filter { $0.sorte == .cadre }.map(\.cle))
        depot?.modifierProfil { $0["cadre"] = valides.contains(cle) ? .texte(cle) : .nul }
        saisonPubliee = ""
        version += 1
        Task { await actualiserGymbro() }
    }
}
