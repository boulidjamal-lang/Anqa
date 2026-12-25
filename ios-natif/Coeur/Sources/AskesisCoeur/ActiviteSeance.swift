import Foundation

/// La séance en cours vue de l'écran verrouillé (l'activité en direct) : l'exercice, la série à faire avec sa charge et
/// ses répétitions, l'avancement, et le repos qui défile. Trois gestes sans déverrouiller : valider la série, allonger le
/// repos, le passer.
extension Entrainement {
    public struct EtatActivite: Equatable, Sendable {
        public var titre: String
        /// L'exercice de la série à faire ; « Toutes les séries sont faites » à la fin.
        public var exercice: String
        /// « Série 2/4 » ; vide quand tout est fait.
        public var serie: String
        /// « 60 kg × 10 », « 12 reps », « 45 s » ; vide quand tout est fait.
        public var cible: String
        /// « 3/12 séries ».
        public var progression: String
        public var avancement: Double
        /// Les séries déjà faites : la série que montre la carte de l'écran verrouillé.
        public var faites: Int
        /// Le repos en cours : quand il a commencé, quand il finit (en secondes depuis 1970).
        public var debutRepos: Double?
        public var finRepos: Double?
        /// Il reste une série à valider.
        public var aValider: Bool
    }

    /// La série à faire : le premier exercice qui en a encore une, et laquelle.
    func serieAFaire() -> (ei: Int, si: Int)? {
        guard let s = seance else { return nil }
        for (ei, exo) in s.exercices.enumerated() { if let si = exo.courante { return (ei, si) } }
        return nil
    }

    /// Le repos qui tourne encore (le plus récent), et sa série.
    private func reposQuiTourne() -> (ei: Int, si: Int, debut: Double, cible: Double)? {
        var trouve: (ei: Int, si: Int, debut: Double, cible: Double)?
        for (cle, debut) in repos {
            let parts = cle.split(separator: "_").compactMap { Int($0) }
            guard parts.count == 2, let r = reposEnCours(parts[0], parts[1]), !r.fini else { continue }
            if trouve == nil || debut > trouve!.debut { trouve = (parts[0], parts[1], debut, r.cible) }
        }
        return trouve
    }

    public func etatActivite() -> EtatActivite? {
        guard let s = seance else { return nil }
        let total = s.seriesEnTout, faites = s.seriesFaites
        let progression = total == 0 ? "" : "\(faites)/\(total) série\(total > 1 ? "s" : "")"
        let avancement = total == 0 ? 0 : Double(faites) / Double(total)
        let r = reposQuiTourne()
        let debut = r.map { $0.debut / 1000 }, fin = r.map { ($0.debut + $0.cible * 1000) / 1000 }
        guard let (ei, si) = serieAFaire() else {
            return EtatActivite(titre: s.nom, exercice: total == 0 ? "Ajoute un exercice" : "Toutes les séries sont faites", serie: "", cible: "",
                                progression: progression, avancement: avancement, faites: faites, debutRepos: debut, finRepos: fin, aValider: false)
        }
        let exo = s.exercices[ei]
        let complet = carnet.trouver(exo.exerciceId), mesure = Mesure(complet)
        let nom = complet?.nom ?? exo.champs["nom"].map { $0.estNul ? "" : $0.chaineJS } ?? ""
        let poids = depart(ei, si, .poids), reps = depart(ei, si, .reps)
        let repsTexte = JSONValeur.nombreFr(reps, decimales: 0)
        let cible: String
        if mesure.temps {
            cible = poids > 0 ? "\(JSONValeur.nombreFr(poids, decimales: 2)) kg · \(Series.texteDuree(reps))" : Series.texteDuree(reps)
        } else if poids > 0 {
            cible = "\(JSONValeur.nombreFr(poids, decimales: 2)) kg × \(repsTexte)"
        } else {
            cible = "\(repsTexte) rep\(reps > 1 ? "s" : "")"
        }
        return EtatActivite(titre: s.nom, exercice: nom, serie: "Série \(si + 1)/\(exo.series.count)", cible: cible,
                            progression: progression, avancement: avancement, faites: faites, debutRepos: debut, finRepos: fin, aValider: true)
    }

    /// La dernière série vient d'être cochée : le temps de son repos n'est pas passé (il compte aussi après la dernière série
    /// d'un exercice, où rien ne défile à l'écran).
    var serieToutJusteFaite: Bool {
        guard let (cle, debut) = repos.max(by: { $0.value < $1.value }), let (ei, _) = Entrainement.position(cle) else { return false }
        return depot.maintenant() - debut < reposCible(ei) * 1000
    }

    /// « +30 s » : le repos qui tourne s'allonge (comme le + du minuteur dans l'app, retenu pour l'exercice).
    @discardableResult
    public func allongerRepos(_ secondes: Double = 30) -> Bool {
        guard let r = reposQuiTourne() else { return false }
        ajusterRepos(r.ei, secondes)
        return true
    }

    /// « Passer » : le repos qui tourne s'arrête.
    @discardableResult
    public func passerRepos() -> Bool {
        guard let r = reposQuiTourne() else { return false }
        arreterRepos(r.ei, r.si)
        return true
    }
}

extension ModeleSeance {
    /// Ce que montre l'activité en direct ; `nil` sans séance en cours.
    public func etatActivite() -> Entrainement.EtatActivite? { application.entrainement?.etatActivite() }

    /// « Série faite » depuis l'écran verrouillé : la série à faire, avec la charge et les répétitions proposées (un
    /// record se fête à l'ouverture de l'app ; une charge inhabituelle y attend sa réponse). `faites` : les séries déjà
    /// faites sur la carte touchée. L'app endormie met du temps à répondre : un second appui, sur la même carte, comptait
    /// aussi la série suivante. Une carte dépassée ne compte donc rien pendant le repos de la dernière série ; ce repos
    /// passé, c'est l'iPhone qui a tardé à la redessiner : l'appui vaut pour la série à faire (il était perdu). Rend
    /// `false` quand rien n'est compté : la carte est à redessiner.
    @discardableResult
    public func validerSerieAFaire(faites: Int? = nil) -> Bool {
        guard let e = application.entrainement, let (ei, si) = e.serieAFaire() else { return false }
        if let faites, e.seance?.seriesFaites != faites, e.serieToutJusteFaite { return false }
        valider(ei, si)
        return true
    }

    public func allongerRepos() {
        guard let e = application.entrainement, e.allongerRepos() else { return }
        rafraichir()
    }

    public func passerRepos() {
        guard let e = application.entrainement, e.passerRepos() else { return }
        rafraichir()
    }
}
