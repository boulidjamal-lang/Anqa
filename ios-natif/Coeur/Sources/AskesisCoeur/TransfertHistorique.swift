import Foundation

/// L'historique d'un exercice rangé sous un autre : une machine qui manquait dans la bibliothèque, notée jusque-là sous le nom de sa
/// voisine. Rien n'est supprimé : les séries, les charges et les dates restent les mêmes, seul l'exercice change.
public struct TransfertHistorique: Equatable, Sendable, Identifiable {
    public let source: String
    public let cible: String
    public let nomSource: String
    public let nomCible: String
    /// Les séances où l'exercice a été fait, et celles où l'autre l'a déjà été.
    public let seances: Int
    public let dejaLa: Int
    /// Les programmes où il figure.
    public let programmes: Int

    public var id: String { source + "→" + cible }

    public var question: String {
        let ou = "sur « \(nomCible) »"
        let d = seances == 1 ? "Ta séance de « \(nomSource) » passe \(ou), avec ses charges et sa date." : "Tes \(seances) séances de « \(nomSource) » passent \(ou), avec leurs charges et leurs dates."
        if dejaLa == 0 { return d }
        return d + (seances == 1 ? " Elle s'ajoute " : " Elles s'ajoutent ") + (dejaLa == 1 ? "à la séance que tu y as déjà" : "aux \(dejaLa) séances que tu y as déjà") + " : on ne pourra plus les séparer."
    }
    /// Le bouton qui remplace aussi l'exercice dans les programmes ; `nil` : il n'est dans aucun.
    public var boutonProgrammes: String? { programmes == 0 ? nil : "Transférer, et dans " + (programmes == 1 ? "mon programme aussi" : "mes \(programmes) programmes aussi") }
    public var bouton: String { programmes == 0 ? "Transférer" : "Seulement l'historique" }
}

extension Carnet {
    /// Ce qu'un transfert ferait bouger ; ou pourquoi il ne se fait pas.
    public func transfert(de source: String, vers cible: String) -> Result<TransfertHistorique, Refus> {
        guard source != cible, let a = biblio.trouver(source), let b = biblio.trouver(cible) else { return .failure(Refus("Choisis un autre exercice.")) }
        func fois(_ id: String) -> Int { historique.filter { h in Carnet.exercices(h).contains { $0["exerciceId"] == .texte(id) && Carnet.series($0).contains(where: Carnet.fait) } }.count }
        let n = fois(source)
        if n == 0 { return .failure(Refus("Tu n'as encore jamais fait « \(a.nom) ».")) }
        if Mesure(a).temps != Mesure(b).temps { return .failure(Refus("« \(a.nom) » et « \(b.nom) » ne se notent pas pareil : l'un en répétitions, l'autre au chronomètre.")) }
        return .success(TransfertHistorique(source: source, cible: cible, nomSource: a.nom, nomCible: b.nom, seances: n, dejaLa: fois(cible),
                                            programmes: programmes.filter { p in Carnet.exercices(p).contains { $0["exerciceId"] == .texte(source) } }.count))
    }

    public struct Refus: Error, Equatable, Sendable {
        public let texte: String
        init(_ texte: String) { self.texte = texte }
    }
}

extension Depot {
    /// Range l'historique d'un exercice sous un autre ; et, si on le demande, le remplace dans les programmes et dans la séance en
    /// cours. Ce qui a changé repart au serveur.
    public func transferer(_ x: TransfertHistorique, programmes: Bool) {
        let t = maintenant(), source = JSONValeur.texte(x.source)
        /// Les exercices d'une séance ou d'un programme, réécrits ; `nil` si l'exercice n'y est pas.
        func ranger(_ element: JSONValeur, maj: Bool = true) -> JSONValeur? {
            guard var o = element.objet, let liste = o["exercices"]?.liste, liste.contains(where: { $0["exerciceId"] == source }) else { return nil }
            o["exercices"] = .liste(liste.map { e in
                guard e["exerciceId"] == source, var n = e.objet else { return e }
                n["exerciceId"] = .texte(x.cible)
                if n["nom"] != nil { n["nom"] = .texte(x.nomCible) }
                return .objet(n)
            })
            if maj { o["maj"] = .nombre(t) }
            return .objet(o)
        }
        for table in programmes ? ["seances_musculation", "programmes_musculation"] : ["seances_musculation"] {
            let avant = table == "programmes_musculation" ? coffre.programmes : coffre.seances, apres = avant.map { ranger($0) ?? $0 }
            if apres != avant { modifierCollection(table) { $0 = apres } }
        }
        if programmes, let s = coffre.seanceEnCours, let neuve = ranger(s, maj: false) { garderSeance(neuve, repos: coffre.reposEnCours) }
    }
}

extension ModeleSeance {
    /// Ce qu'un transfert ferait bouger, à confirmer ; ou pourquoi il ne se fait pas.
    public func transfert(de source: String, vers cible: String) -> Result<TransfertHistorique, Carnet.Refus> {
        application.entrainement?.carnet.transfert(de: source, vers: cible) ?? .failure(Carnet.Refus("Connecte-toi d'abord."))
    }

    public func transferer(_ x: TransfertHistorique, programmes: Bool) {
        guard let depot = application.depot else { return }
        depot.transferer(x, programmes: programmes)
        application.entrainement?.relire()
        rafraichir()
    }
}
