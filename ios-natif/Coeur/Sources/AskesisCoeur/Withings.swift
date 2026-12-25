import Foundation

/// La balance Withings : tout passe par la fonction « withings » du serveur, qui garde les jetons et lit les pesées. L'app ne connaît
/// qu'un état (balance reliée ou non) et reçoit les pesées déjà lues. Relier la balance se fait une fois depuis le site (le retour de
/// Withings arrive à l'adresse du site, pas à l'app).
public enum Withings {
    public static let joursDePesees = 90
    /// Au plus une lecture toutes les 30 minutes.
    public static let delaiEntreLectures: Double = 30 * 60
    /// Les types de mesure de Withings que la fonction serveur demande (`WITHINGS_MEASTYPES`).
    static let poids = 1.0, grassePct = 6.0, muscleKg = 76.0, osKg = 88.0, eauPct = 77.0

    /// La valeur d'une mesure : `value × 10^unit` (`valeurMesureWithings`).
    static func valeur(_ m: JSONValeur) -> Double { MathJS.nombre(m["value"]) * pow(10, MathJS.nombre(m["unit"])) }
}

/// Ce que répond la fonction « withings ».
public struct ReponseWithings: Sendable {
    public let statut: Int
    public let corps: JSONValeur
    /// Le message d'erreur du serveur, ou celui qu'on dit quand il ne répond pas (`appelWithings`).
    public var erreur: String? {
        if let e = corps["erreur"]?.texte, !e.isEmpty { return e }
        if (200..<300).contains(statut) { return nil }
        if statut == 404 { return "La connexion Withings attend le déploiement de la fonction serveur « withings »." }
        return statut == 0 ? "Le serveur Withings ne répond pas. Réessaie dans un instant." : "Le serveur Withings ne répond pas (erreur \(statut)). Réessaie dans un instant."
    }
}

extension ServeurSupabase {
    /// Un appel à la fonction « withings » avec le jeton du compte (`appelWithings`).
    public func appelerWithings(_ action: String, _ corps: [String: JSONValeur] = [:]) async -> ReponseWithings {
        do {
            let url = try Adresse.url(base, "/functions/v1/withings", [])
            let acces = try await jeton(nil)
            var envoi = corps
            envoi["action"] = .texte(action)
            let r = try await transport.envoyer(Demande(methode: "POST", url: url, entetes: ["apikey": cle, "Authorization": "Bearer " + acces, "Content-Type": "application/json", "Accept": "*/*"],
                                                        corps: Data(JSONValeur.objet(envoi).json.utf8), delai: 120))
            let json = (try? JSONValeur(donnees: r.corps)) ?? .objet([:])
            return ReponseWithings(statut: r.statut, corps: json.objet != nil ? json : .objet([:]))
        } catch {
            return ReponseWithings(statut: 0, corps: .objet([:]))
        }
    }
}

extension Depot {
    /// Range les pesées de la balance (`rangerPeseesWithings`) : une par jour, la plus récente ; le poids d'un jour sans pesée, et la
    /// composition (masse grasse, muscle, os, eau) là où elle manque. Ce qui est déjà noté ne change jamais. Rend le nombre de jours complétés.
    @discardableResult
    public func importerWithings(groupes: [JSONValeur], fuseau: TimeZone = .current) -> Int {
        var parJour: [String: JSONValeur] = [:], ordreJours: [String] = []
        let tries = groupes.enumerated().sorted { a, b in
            let x = MathJS.nombre(a.element["date"], ou: 0), y = MathJS.nombre(b.element["date"], ou: 0)
            return x == y ? a.offset < b.offset : x > y
        }.map(\.element)
        for g in tries {
            let d = DatesFr.jour(MathJS.nombre(g["date"]) * 1000, fuseau: fuseau)
            if parJour[d] == nil { parJour[d] = g; ordreJours.append(d) }
        }
        var mesures: [String: JSONValeur] = coffre.profil["mesures"].flatMap { $0.estVraiJS ? $0.objet : nil } ?? [:]
        var poidsAjoutes: [String: Double] = [:], completes = Set<String>(), jours = Set<String>(), mesuresChangees = false
        for d in ordreJours {
            guard let g = parJour[d] else { continue }
            func val(_ type: Double) -> Double? {
                (g["measures"]?.liste ?? []).first { MathJS.nombre($0["type"]) == type }.map(Withings.valeur)
            }
            var m = mesures[d].flatMap { $0.estVraiJS ? $0.objet : nil } ?? [:]
            var change = false
            let kg = MathJS.arrondi((val(Withings.poids) ?? 0) * 10) / 10
            if kg > 20 && kg < 400 {
                if !(MathJS.nombre(coffre.journees[d]?["weight"]) > 0) {
                    poidsAjoutes[d] = kg
                    jours.insert(d)
                    if m["poids"] == nil || m["poids"] == .nul { m["poids"] = .nombre(kg); change = true }
                }
            }
            for (cle, type, min, max) in [("grassePct", Withings.grassePct, 2.0, 70.0), ("muscleKg", Withings.muscleKg, 5.0, 200.0), ("osKg", Withings.osKg, 0.3, 15.0), ("eauPct", Withings.eauPct, 20.0, 90.0)] {
                let v = MathJS.arrondi((val(type) ?? 0) * 10) / 10
                if v > min && v < max && (m[cle] == nil || m[cle] == .nul) { m[cle] = .nombre(v); change = true }
            }
            if change { mesures[d] = .objet(m); mesuresChangees = true; completes.insert(d) }
            if jours.contains(d) { completes.insert(d) }
        }
        if completes.isEmpty { return 0 }
        for d in poidsAjoutes.keys.sorted() { modifierJournee(d) { $0["weight"] = .nombre(poidsAjoutes[d] ?? 0) } }
        if mesuresChangees { modifierProfil { $0["mesures"] = .objet(mesures) } }
        return completes.count
    }

    /// Les mêmes, aux règles de l'app (`rangerPesees`) : la première pesée du matin, avec sa composition.
    func rangerWithings(groupes: [JSONValeur], fuseau: TimeZone = .current) -> (completes: Int, douteuses: [Pesees.Douteuse]) {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = fuseau
        let lues = groupes.compactMap { g -> Pesees.Lue? in
            let quand = MathJS.nombre(g["date"])
            guard quand.isFinite, quand > 0 else { return nil }
            func val(_ type: Double) -> Double {
                let v = (g["measures"]?.liste ?? []).first { MathJS.nombre($0["type"]) == type }.map(Withings.valeur) ?? 0
                return MathJS.arrondi(v * 10) / 10
            }
            let x = c.dateComponents([.hour, .minute], from: Date(timeIntervalSince1970: quand))
            var l = Pesees.Lue(jour: DatesFr.jour(quand * 1000, fuseau: fuseau), heure: Double(x.hour ?? 0) + Double(x.minute ?? 0) / 60, kg: val(Withings.poids))
            for (cle, type, min, max) in [("grassePct", Withings.grassePct, 2.0, 70.0), ("muscleKg", Withings.muscleKg, 5.0, 200.0), ("osKg", Withings.osKg, 0.3, 15.0), ("eauPct", Withings.eauPct, 20.0, 90.0)] {
                let v = val(type)
                if v > min && v < max { l.composition[cle] = v }
            }
            return l
        }
        let r = rangerPesees(lues)
        return (r.completes.count, r.douteuses)
    }
}
