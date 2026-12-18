import Foundation

/// Les données mal formées, réparées à l'entrée — à l'identique de l'appli web (index.html, « Données mal formées »).
///
/// Une journée ou un profil arrive du stockage de l'appareil ou du serveur. Une seule valeur de la mauvaise forme (un
/// repas qui n'est pas une liste, un aliment à `null`…) ferait échouer les calculs à chaque affichage ; et comme les
/// données sont synchronisées, réinstaller n'y changerait rien. Tout ce qui entre passe donc ici : ce qui n'a pas la
/// forme attendue reprend sa forme vide, les éléments illisibles d'une liste sont retirés, le reste n'est pas touché.
/// Chaque fonction rend la valeur réparée, ou `nil` quand il n'y a rien à en tirer.
public enum Assainir {

    /// Une liste d'objets : toute autre valeur donne une liste vide, les éléments qui ne sont pas des objets sont retirés.
    public static func listeObjets(_ v: JSONValeur?) -> [JSONValeur] {
        guard let l = v?.liste else { return [] }
        return l.filter { $0.estObjetSimple }
    }

    /// Une journée : les quatre repas existent toujours, chacun une liste d'aliments (des objets) ; le nom d'un
    /// aliment est un texte ; le sport du jour, s'il est là, est une liste d'objets.
    public static func journee(_ j: JSONValeur?) -> JSONValeur? {
        guard var o = j?.objet else { return nil }
        var repas = o["meals"]?.objet ?? [:]
        for (m, v) in repas {
            var aliments = listeObjets(v)
            for i in aliments.indices {
                // Un nom qui n'est pas du texte (un nombre) ferait échouer la recherche.
                if var a = aliments[i].objet, let nom = a["name"], !nom.estNul, nom.texte == nil {
                    a["name"] = .texte(nom.chaineJS)
                    aliments[i] = .objet(a)
                }
            }
            repas[m] = .liste(aliments)
        }
        for m in Fusion.repas where repas[m] == nil { repas[m] = .liste([]) }
        o["meals"] = .objet(repas)
        if let w = o["workouts"], !w.estNul { o["workouts"] = .liste(listeObjets(w)) }
        return .objet(o)
    }

    /// Un dictionnaire de journées (date → journée) : celles dont il n'y a rien à tirer sont retirées.
    public static func journees(_ v: JSONValeur?) -> [String: JSONValeur] {
        var sortie: [String: JSONValeur] = [:]
        for (jour, j) in v?.objet ?? [:] {
            if let r = journee(j) { sortie[jour] = r }
        }
        return sortie
    }

    /// Les exercices d'une séance (faite ou en cours) : chacun avec sa liste de séries.
    public static func exercicesSeance(_ v: JSONValeur?) -> [JSONValeur] {
        listeObjets(v).map { x in
            var o = x.objet ?? [:]
            o["series"] = .liste(listeObjets(o["series"]))
            return .objet(o)
        }
    }

    /// Une séance : sans forme d'objet il n'y a rien à en tirer ; ses exercices sont une liste d'objets.
    public static func seance(_ s: JSONValeur?) -> JSONValeur? {
        guard var o = s?.objet else { return nil }
        o["exercices"] = .liste(exercicesSeance(o["exercices"]))
        return .objet(o)
    }

    /// Un programme : les séries d'un exercice peuvent être un nombre (ancien format) ; seule une liste est nettoyée.
    public static func programme(_ p: JSONValeur?) -> JSONValeur? {
        guard var o = p?.objet else { return nil }
        o["exercices"] = .liste(listeObjets(o["exercices"]).map { x in
            var e = x.objet ?? [:]
            if e["series"]?.liste != nil { e["series"] = .liste(listeObjets(e["series"])) }
            return .objet(e)
        })
        return .objet(o)
    }

    /// Un profil : les ajustements, s'ils sont là, sont une liste d'objets datés (`l` : AAAA-MM-JJ).
    public static func profil(_ p: JSONValeur?) -> JSONValeur? {
        guard var o = p?.objet else { return nil }
        if let a = o["ajustements"], !a.estNul {
            o["ajustements"] = .liste(listeObjets(a).filter { estJour($0.objet?["l"]?.chaineJS ?? "undefined") })
        }
        return .objet(o)
    }

    /// Une date écrite AAAA-MM-JJ, et rien d'autre (`/^\d{4}-\d{2}-\d{2}$/`).
    public static func estJour(_ s: String) -> Bool {
        let u = Array(s.utf16)
        guard u.count == 10 else { return false }
        for (i, c) in u.enumerated() {
            if i == 4 || i == 7 { if c != 0x2D { return false } } else if c < 0x30 || c > 0x39 { return false }
        }
        return true
    }
}
