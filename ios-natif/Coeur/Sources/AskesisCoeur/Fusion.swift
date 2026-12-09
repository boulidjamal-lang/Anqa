import Foundation

/// La fusion des données entre appareils, à l'identique de l'appli web (index.html : fusionnerListe,
/// fusionnerJournee, fusionnerSansBase, fusionnerProfil…). Les deux applis écrivent les mêmes lignes sur le même
/// serveur : une règle différente d'un côté suffirait à perdre un repas ou à en doubler un. Chaque fonction est
/// donc vérifiée par des vecteurs tirés de l'appli web elle-même.
///
/// Les journées et les profils passés ici sont déjà réparés (`Assainir`), comme dans la synchronisation de l'appli
/// web : un objet, ou rien.
public enum Fusion {

    /// Les quatre repas d'une journée, dans l'ordre de l'appli.
    public static let repas = ["breakfast", "lunch", "snack", "dinner"]

    private static func tableau(_ x: JSONValeur?) -> [JSONValeur] { x?.liste ?? [] }

    private static func compter(_ liste: [JSONValeur]) -> [String: Int] {
        var m: [String: Int] = [:]
        for x in liste { m[JSONValeur.canonique(x), default: 0] += 1 }
        return m
    }

    /// Fusion à trois versions d'une liste (aliments d'un repas, sport du jour) : chaque élément apparaît autant
    /// de fois que dans la base, plus ce que chaque appareil a ajouté, moins ce qu'il a retiré. Deux bananes
    /// identiques restent deux bananes ; un aliment retiré d'un côté ne revient pas de l'autre.
    public static func fusionnerListe(base: JSONValeur?, local: JSONValeur?, distant: JSONValeur?) -> [JSONValeur] {
        let b = tableau(base), l = tableau(local), d = tableau(distant)
        let nb = compter(b), nl = compter(l), nd = compter(d)
        var voulu: [String: Int] = [:]
        for k in Set(nb.keys).union(nl.keys).union(nd.keys) {
            voulu[k] = max(0, (nl[k] ?? 0) + (nd[k] ?? 0) - (nb[k] ?? 0))
        }
        var sortie: [JSONValeur] = []
        var pris: [String: Int] = [:]
        for x in l + d {
            let k = JSONValeur.canonique(x)
            let n = pris[k] ?? 0
            if n < (voulu[k] ?? 0) {
                sortie.append(x)
                pris[k] = n + 1
            }
        }
        return sortie
    }

    /// Réunion de deux listes sans version commune : tout ce qui est d'un côté ou de l'autre, sans doublon pour ce
    /// qui est des deux côtés.
    public static func reunirListes(_ a: JSONValeur?, _ b: JSONValeur?) -> [JSONValeur] {
        let la = tableau(a), lb = tableau(b)
        let nA = compter(la)
        var sortie = la
        var vus: [String: Int] = [:]
        for x in lb {
            let k = JSONValeur.canonique(x)
            let n = (vus[k] ?? 0) + 1
            vus[k] = n
            if n > (nA[k] ?? 0) { sortie.append(x) }
        }
        return sortie
    }

    /// `Number(x) || 0` : une valeur absente, ou qui n'est pas un nombre, vaut 0.
    private static func nombreOuZero(_ v: JSONValeur?) -> Double { v?.nombreOuZero ?? 0 }

    private static func maj(_ o: [String: JSONValeur]) -> Double { nombreOuZero(o["maj"]) }

    /// Fusion d'une journée modifiée des deux côtés depuis la base : listes élément par élément, eau bue
    /// additionnée, et pour le reste (poids, pas, objectif…) la valeur qui a changé ; si les deux ont changé,
    /// la plus récente. La version (`maj`) n'en fait pas partie : c'est la synchro qui la pose.
    public static func fusionnerJournee(base: JSONValeur?, local: JSONValeur?, distant: JSONValeur?) -> JSONValeur {
        let b = base?.objet ?? [:], l = local?.objet ?? [:], d = distant?.objet ?? [:]
        var sortie: [String: JSONValeur] = [:]
        let localPlusRecent = maj(l) >= maj(d)
        for k in Set(b.keys).union(l.keys).union(d.keys) {
            if k == "maj" || k == "meals" || k == "workouts" { continue }
            let vb = b[k], vl = l[k], vd = d[k]
            if k == "eauMl" {
                sortie["eauMl"] = .nombre(JSONValeur.maxJS(0, nombreOuZero(vl) + nombreOuZero(vd) - nombreOuZero(vb)))
                continue
            }
            let lChange = JSONValeur.canonique(vl) != JSONValeur.canonique(vb)
            let dChange = JSONValeur.canonique(vd) != JSONValeur.canonique(vb)
            let v = lChange && !dChange ? vl : (dChange && !lChange ? vd : (localPlusRecent ? vl : vd))
            if let v = v { sortie[k] = v }
        }
        let bm = b["meals"]?.objet ?? [:], lm = l["meals"]?.objet ?? [:], dm = d["meals"]?.objet ?? [:]
        var meals: [String: JSONValeur] = [:]
        for m in Set(repas).union(bm.keys).union(lm.keys).union(dm.keys) {
            meals[m] = .liste(fusionnerListe(base: bm[m], local: lm[m], distant: dm[m]))
        }
        sortie["meals"] = .objet(meals)
        sortie["workouts"] = .liste(fusionnerListe(base: b["workouts"], local: l["workouts"], distant: d["workouts"]))
        return .objet(sortie)
    }

    /// Fusion d'une journée modifiée des deux côtés sans version commune connue : chaque élément présent d'un
    /// côté ou de l'autre est gardé ; l'eau, la plus grande des deux ; pour le reste, la valeur la plus récente
    /// (ou la seule connue).
    public static func fusionnerSansBase(local: JSONValeur?, distant: JSONValeur?, localPlusRecent: Bool) -> JSONValeur {
        let l = local?.objet ?? [:], d = distant?.objet ?? [:]
        let recent = localPlusRecent ? l : d, ancien = localPlusRecent ? d : l
        var sortie: [String: JSONValeur] = [:]
        for k in Set(l.keys).union(d.keys) {
            if k == "maj" || k == "meals" || k == "workouts" { continue }
            if k == "eauMl" {
                sortie["eauMl"] = .nombre(JSONValeur.maxJS(nombreOuZero(l["eauMl"]), nombreOuZero(d["eauMl"])))
                continue
            }
            // La valeur la plus récente si elle existe et n'est pas null, sinon l'autre.
            let r = recent[k]
            let v: JSONValeur? = (r != nil && !(r!.estNul)) ? r : ancien[k]
            if let v = v { sortie[k] = v }
        }
        let lm = l["meals"]?.objet ?? [:], dm = d["meals"]?.objet ?? [:]
        var meals: [String: JSONValeur] = [:]
        for m in Set(repas).union(lm.keys).union(dm.keys) {
            meals[m] = .liste(reunirListes(lm[m], dm[m]))
        }
        sortie["meals"] = .objet(meals)
        sortie["workouts"] = .liste(reunirListes(l["workouts"], d["workouts"]))
        return .objet(sortie)
    }

    /// Deux journées au même contenu, version (`maj`) mise à part.
    public static func memeJournee(_ a: JSONValeur?, _ b: JSONValeur?) -> Bool {
        sansMaj(a) == sansMaj(b)
    }

    /// L'écriture canonique sans la version. Une valeur qui n'est pas un objet donne `{}` (comme
    /// `Object.assign({}, v, { maj: undefined })`), une liste garde ses éléments sous leurs indices.
    private static func sansMaj(_ v: JSONValeur?) -> String {
        var o: [String: JSONValeur] = [:]
        switch v {
        case .objet(let d)?: o = d
        case .liste(let l)?: for (i, x) in l.enumerated() { o[String(i)] = x }
        case .texte(let t)?: for (i, c) in Array(t.utf16).enumerated() { o[String(i)] = .texte(String(decoding: [c], as: UTF16.self)) }
        default: break
        }
        o["maj"] = nil
        return JSONValeur.canonique(.objet(o))
    }

    // MARK: Profil

    private static func choisirVersion(_ b: JSONValeur?, _ l: JSONValeur?, _ d: JSONValeur?, avecBase: Bool, localPlusRecent: Bool) -> JSONValeur? {
        if !avecBase {
            let recent = localPlusRecent ? l : d, ancien = localPlusRecent ? d : l
            return (recent != nil && !(recent!.estNul)) ? recent : ancien
        }
        let lChange = JSONValeur.canonique(l) != JSONValeur.canonique(b)
        let dChange = JSONValeur.canonique(d) != JSONValeur.canonique(b)
        if lChange && !dChange { return l }
        if dChange && !lChange { return d }
        return localPlusRecent ? l : d
    }

    /// Le profil, à trois versions : chaque champ changé d'un seul côté prend cette valeur (une suppression
    /// comprise) ; changé des deux côtés, le plus récent l'emporte. Les dictionnaires (pesées par date, réglages
    /// par exercice…) se fusionnent clé par clé. Sans base, rien n'est perdu : la valeur la plus récente, ou la
    /// seule connue.
    public static func fusionnerProfil(base: JSONValeur?, local: JSONValeur?, distant: JSONValeur?, localPlusRecent: Bool) -> JSONValeur {
        let b: [String: JSONValeur]? = base?.objet
        let l = local?.objet ?? [:], d = distant?.objet ?? [:]
        var sortie: [String: JSONValeur] = [:]
        for k in Set((b ?? [:]).keys).union(l.keys).union(d.keys) {
            if k == "maj" { continue }
            let vb = b?[k], vl = l[k], vd = d[k]
            if k == "mesures" || ((vl?.estObjetSimple ?? false) && (vd?.estObjetSimple ?? false)) {
                let bo = vb?.objet ?? [:], lo = vl?.objet ?? [:], dso = vd?.objet ?? [:]
                var fusion: [String: JSONValeur] = [:]
                for c in Set(bo.keys).union(lo.keys).union(dso.keys) {
                    if let v = choisirVersion(bo[c], lo[c], dso[c], avecBase: b != nil, localPlusRecent: localPlusRecent) { fusion[c] = v }
                }
                sortie[k] = .objet(fusion)
                continue
            }
            if let v = choisirVersion(vb, vl, vd, avecBase: b != nil, localPlusRecent: localPlusRecent) { sortie[k] = v }
        }
        return .objet(sortie)
    }

    /// Deux profils au même contenu, version (`maj`) mise à part.
    public static func memeProfil(_ a: JSONValeur?, _ b: JSONValeur?) -> Bool {
        sansMaj(a) == sansMaj(b)
    }
}
