import Foundation

/// Le formulaire « Lancer un défi » (`defiBrouillon`).
public struct BrouillonDefi: Equatable, Sendable {
    public var exerciceId: String?
    public var jours = 14
    public var critere = CritereDefi.charge
    /// Les gymbros invités (leur nom d'utilisateur).
    public var amis: Set<String> = []
    public var recherche = ""
    public var envoiEnCours = false
}

extension ModeleGymbro {
    /// Les défis se jouent à plusieurs, sur un serveur qui les connaît (`defisHTML`).
    public var defisDisponibles: Bool { !application.defisIndisponibles && liens.contains(where: \.acceptee) }

    /// Les défis à montrer : les invitations, les défis en cours, les trois derniers terminés.
    public var defisAffiches: [DefiGymbro] { defisDisponibles ? Defis.affiches(application.defis, aujourdHui: aujourdHui) : [] }

    /// Le classement d'un défi, moi compris.
    public func classement(_ d: DefiGymbro) -> [LigneDefi] { application.classementDefi(d) }

    public func fini(_ d: DefiGymbro) -> Bool { Defis.fini(d, aujourdHui: aujourdHui) }
    public func quand(_ d: DefiGymbro) -> String { Defis.quand(d, aujourdHui: aujourdHui) }
    /// Le gagnant d'un défi fini : premier, avec un score, sans ex æquo (la coupe).
    public func gagnant(_ d: DefiGymbro, _ cl: [LigneDefi]) -> Bool {
        fini(d) && !cl.isEmpty && cl[0].score > 0 && (cl.count < 2 || cl[0].score > cl[1].score)
    }

    // MARK: Lancer un défi

    private var biblioDefis: Bibliotheque {
        let c = application.depot?.coffre ?? Coffre()
        return Bibliotheque(perso: c.exercicesPerso, communaute: c.communaute, corrections: c.corrections)
    }

    /// Ouvre le formulaire : l'exercice que je fais le plus, tous mes gymbros invités (`ouvrirNouveauDefi`).
    public func ouvrirNouveauDefi() {
        guard !amis.isEmpty else { message = Defis.messageAjouteUnGymbro; return }
        let seances = application.depot?.coffre.seances ?? []
        brouillon = BrouillonDefi(exerciceId: Defis.exercicesFrequents(seances, biblio: biblioDefis).first?.id, amis: Set(amis.map(\.pseudo)))
    }

    /// Les exercices que propose le formulaire.
    public var propositionsDefi: [Exercice] {
        guard let b = brouillon else { return [] }
        return Defis.propositions(recherche: b.recherche, choisi: b.exerciceId, seances: application.depot?.coffre.seances ?? [], biblio: biblioDefis)
    }

    public var exerciceDuBrouillon: Exercice? { brouillon?.exerciceId.flatMap { biblioDefis.trouver($0) } }

    public var explicationDuBrouillon: String {
        guard let b = brouillon else { return "" }
        return Defis.explication(exercice: exerciceDuBrouillon?.nom, critere: b.critere, jours: b.jours)
    }

    public func basculerAmiDuDefi(_ pseudo: String) {
        guard var b = brouillon else { return }
        if b.amis.contains(pseudo) { b.amis.remove(pseudo) } else { b.amis.insert(pseudo) }
        brouillon = b
    }

    public var peutLancer: Bool { (brouillon?.envoiEnCours == false) && exerciceDuBrouillon != nil && !(brouillon?.amis.isEmpty ?? true) }

    /// Envoie le défi (`lancerDefi`) ; le formulaire se ferme si tout va bien.
    public func lancerDefi() async {
        guard let b = brouillon, let exo = exerciceDuBrouillon, !b.amis.isEmpty, !b.envoiEnCours else { return }
        brouillon?.envoiEnCours = true
        let pseudos = amis.map(\.pseudo).filter { b.amis.contains($0) }
        if let erreur = await application.lancerDefi(exercice: exo, critere: b.critere, jours: b.jours, pseudos: pseudos) {
            brouillon?.envoiEnCours = false
            message = erreur
        } else {
            brouillon = nil
            onglet = .classement
        }
    }

    // MARK: Répondre, quitter

    public func repondreAuDefi(_ d: DefiGymbro, accepter: Bool) async {
        if let erreur = await application.repondreDefi(d.id, accepter: accepter) { message = erreur }
    }

    public func quitterLeDefi(_ d: DefiGymbro) async {
        if let erreur = await application.quitterDefi(d.id) { message = erreur }
    }
}

extension ModeleGymbro {
    /// Lit les séances partagées d'un gymbro (90 jours) si elles ne sont pas déjà là, pour sa fiche (`comparerGymbro`).
    public func chargerFiche(_ pseudo: String, force: Bool = false) async {
        if !force && seancesAmis[pseudo.lowercased()] != nil { return }
        guard let serveur = try? await application.compte.serveur() else { return }
        if let lues = try? await serveur.gymbroSeances(pseudo) { seancesAmis[pseudo.lowercased()] = lues }
        else { ficheEnEchec.insert(pseudo.lowercased()) }
    }

    /// Ses séances n'ont pas pu être lues.
    public func ficheIndisponible(_ pseudo: String) -> Bool { seancesAmis[pseudo.lowercased()] == nil && ficheEnEchec.contains(pseudo.lowercased()) }

    /// La fiche d'un gymbro face à moi, une fois ses séances lues.
    public func fiche(_ pseudo: String) -> FaceAFace? {
        guard let siennes = seancesAmis[pseudo.lowercased()] else { return nil }
        let c = application.depot?.coffre ?? Coffre()
        let depuis = Jours.decaler(aujourdHui, -90)
        let miennes = c.seances.filter { !MathJS.avant($0["date"]?.texte ?? "", depuis) }
        return Gymbro.faceAFace(pseudo: pseudo, siennes: siennes, miennes: miennes, carnet: carnet, aujourdHui: aujourdHui, profil: profils[pseudo.lowercased()],
                                saison: saisons.first { $0.pseudo.lowercased() == pseudo.lowercased() })
    }
}
