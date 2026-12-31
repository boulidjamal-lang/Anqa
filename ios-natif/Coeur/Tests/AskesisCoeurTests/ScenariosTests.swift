import XCTest
@testable import AskesisCoeur

/// Un appareil du banc : son dépôt, son guichet devant le serveur commun, son horloge.
@MainActor
final class Appareil {
    let depot: Depot
    let guichet: Guichet
    var horloge: Double

    /// Le stockage de l'appareil, quand le scénario garde ses données sur le disque.
    let stockage: Stockage?

    init(depart: JSONValeur, serveur: any ServeurSynchro, horloge: Double, dossier: URL? = nil) throws {
        depot = Depot(coffre: FormeWeb.coffre(depart))
        guichet = Guichet(serveur)
        self.horloge = horloge
        if let d = dossier {
            let s = try Stockage(dossier: d)
            s.seuil = 2500   // des photos souvent : un scénario en prend plusieurs
            s.garder(depot.coffre)
            depot.garder = { coffre in s.garder(coffre) }
            stockage = s
        } else { stockage = nil }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        depot.maintenant = { [unowned self] in self.horloge }
        depot.aujourdHui = { [unowned self] in Jours.jour(Date(timeIntervalSince1970: self.horloge / 1000), calendrier: utc) }
    }

    /// Un geste de la personne, comme le banc de l'appli web le fait dans la page (`gesteDansLaPage`).
    func geste(_ e: JSONValeur) {
        let jour = e["jour"]?.texte ?? ""
        switch e["t"]?.texte ?? "" {
        case "noter":
            let repas = e["repas"]?.texte ?? "", aliment = e["aliment"] ?? .nul
            depot.modifierJournee(jour) { j in
                var m = j["meals"]?.objet ?? [:]
                m[repas] = .liste((m[repas]?.liste ?? []) + [aliment])
                j["meals"] = .objet(m)
            }
        case "retirer":
            let repas = e["repas"]?.texte ?? "", i = Int(e["i"]?.nombre ?? 0)
            let liste = depot.coffre.journees[jour]?["meals"]?[repas]?.liste ?? []
            if liste.isEmpty {
                depot.ouvrirJournee(jour)   // la page crée la journée en l'ouvrant, sans rien noter
            } else {
                depot.modifierJournee(jour) { j in
                    var m = j["meals"]?.objet ?? [:]
                    var l = m[repas]?.liste ?? []
                    l.remove(at: i % l.count)
                    m[repas] = .liste(l)
                    j["meals"] = .objet(m)
                }
            }
        case "eau":
            let ml = e["ml"]?.nombre ?? 0
            depot.modifierJournee(jour) { j in j["eauMl"] = .nombre((j["eauMl"]?.nombreOuZero ?? 0) + ml) }
        case "champ":
            let cle = e["cle"]?.texte ?? "", valeur = e["valeur"] ?? .nul
            depot.modifierJournee(jour) { j in j[cle] = valeur }
        case "profil":
            let cle = e["cle"]?.texte ?? "", valeur = e["valeur"] ?? .nul
            depot.modifierProfil { p in p[cle] = valeur }
        case "profilDico":
            let cle = e["cle"]?.texte ?? "", sous = e["sous"]?.texte ?? "", valeur = e["valeur"] ?? .nul
            depot.modifierProfil { p in
                var d = p[cle]?.objet ?? [:]
                if valeur.estNul { d.removeValue(forKey: sous) } else { d[sous] = valeur }
                p[cle] = .objet(d)
            }
        case "programme":
            let id = e["id"] ?? .nul
            let p: JSONValeur = ["id": id, "nom": e["nom"] ?? .nul, "exercices": [], "maj": .nombre(horloge)]
            depot.modifierCollection("programmes_musculation") { l in
                if let i = l.firstIndex(where: { $0["id"] == id }) { l[i] = p } else { l.append(p) }
            }
        case "seance":
            let fin = e["fin"]?.nombre ?? 0
            let s: JSONValeur = ["id": e["id"] ?? .nul, "date": .texte(jour), "debut": .nombre(fin - 1_800_000), "fin": .nombre(fin), "dureeMin": 30, "exercices": [], "maj": .nombre(horloge)]
            depot.modifierCollection("seances_musculation") { l in l.insert(s, at: 0) }
        case "exo":
            let x: JSONValeur = ["id": e["id"] ?? .nul, "nom": e["nom"] ?? .nul, "groupe": "bras", "materiel": "halteres", "perso": true, "maj": .nombre(horloge)]
            depot.modifierCollection("exercices_perso_musculation") { l in l.append(x) }
        case "rouvrir":
            depot.rouvrir()
        case "supprimer":
            let table = e["table"]?.texte ?? "", id = e["id"]?.texte ?? ""
            let liste: [JSONValeur]
            switch table {
            case "programmes_musculation": liste = depot.coffre.programmes
            case "seances_musculation": liste = depot.coffre.seances
            default: liste = depot.coffre.exercicesPerso
            }
            if liste.contains(where: { $0["id"] == .texte(id) }) { depot.supprimer(table, id: id) }
        default:
            XCTFail("geste inconnu : \(e.canonique)")
        }
    }
}

/// Le serveur d'un scénario : ce que chaque appareil a devant lui, et les lignes du compte telles qu'il les garde.
struct Monde: Sendable {
    var serveur: @Sendable (_ appareil: String) async throws -> any ServeurSynchro
    var etat: @Sendable () async -> JSONValeur
    /// Juste avant la n-ième synchro du scénario (pour y glisser un jeton périmé, par exemple).
    var avantSynchro: @Sendable (_ rang: Int) async -> Void = { _ in }
    /// Le dossier où un appareil garde ses données, si le scénario les écrit sur le disque.
    var dossier: @Sendable (_ appareil: String) -> URL? = { _ in nil }
    /// Ce que le serveur a vu passer : toutes les demandes, et les renouvellements de jeton parmi elles.
    var bilan: @Sendable () async -> (demandes: Int, renouvellements: Int) = { (0, 0) }

    /// Les lignes du compte en mémoire, sans réseau : le faux serveur de l'appli web.
    static func enMemoire() -> Monde {
        let serveur = ServeurEnMemoire()
        return Monde(serveur: { _ in serveur }, etat: { await serveur.etat() })
    }

    /// Le même compte derrière de vraies demandes HTTP : chaque appareil s'y connecte et parle au serveur par le
    /// client de l'app (`Compte`, `ServeurSupabase`). Une synchro sur trois trouve son jeton d'accès périmé.
    static func parLeClient() async throws -> Monde {
        let faux = FauxSupabase()
        await faux.ajouterCompte("moi@exemple.test", "un-mot-de-passe", id: "u1")
        let base = URL(string: "https://serveur.test")!, heure = await faux.maintenant
        return Monde(serveur: { _ in
            let compte = Compte(base: base, cle: "cle-publique", transport: faux, maintenant: { heure })
            try await compte.connecter(email: "moi@exemple.test", motDePasse: "un-mot-de-passe")
            return try await compte.serveur()
        }, etat: { await faux.etat("u1") }, avantSynchro: { rang in
            if rang % 3 == 0 { await faux.perimerLesJetons() }
        }, bilan: { (await faux.journal.count, await faux.compter("grant_type=refresh_token")) })
    }
}

/// Les scénarios joués par l'appli web (Tests/generer-scenarios.js) : deux appareils, des gestes, des synchros, des
/// pannes, des gestes faits pendant une demande. Après chaque synchro, l'appareil et le serveur doivent être
/// exactement dans l'état où l'appli web les a laissés.
final class ScenariosTests: XCTestCase {

    @MainActor
    func testScenariosDeLAppliWeb() async throws {
        try await rejouerTout { Monde.enMemoire() }
    }

    /// Les mêmes scénarios, cette fois à travers le client du serveur : adresses, filtres, pages, envois, jetons.
    /// L'appareil et le serveur doivent finir dans les mêmes états, à chaque synchro.
    @MainActor
    func testScenariosParLeClientDuServeur() async throws {
        let vu = try await rejouerTout { try await Monde.parLeClient() }
        // Tout est bien passé par des demandes au serveur, et des jetons périmés ont été renouvelés en route.
        XCTAssertGreaterThan(vu.demandes, 15_000)
        XCTAssertGreaterThan(vu.renouvellements, 500)
    }

    /// Les mêmes scénarios, chaque appareil gardant ses données sur le disque : après chaque synchro, ce que le disque
    /// rendrait à la réouverture est exactement ce que l'appareil a en mémoire.
    @MainActor
    func testScenariosGardesSurLeDisque() async throws {
        let racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-scenarios-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: racine) }
        var numero = 0
        try await rejouerTout {
            numero += 1
            let n = numero
            var m = Monde.enMemoire()
            m.dossier = { appareil in racine.appendingPathComponent("\(n)-\(appareil)") }
            return m
        }
        // Les appareils ont bien écrit, et pris des photos en route.
        let dossiers = try FileManager.default.contentsOfDirectory(atPath: racine.path)
        XCTAssertGreaterThan(dossiers.count, 300)
        let generations = dossiers.compactMap { d in (try? FileManager.default.contentsOfDirectory(atPath: racine.appendingPathComponent(d).path))?.first { $0.hasPrefix("instantane-") } }
            .compactMap { Int($0.dropFirst("instantane-".count).dropLast(".json".count)) }
        XCTAssertGreaterThan(generations.filter { $0 > 2 }.count, 50, "des photos prises en cours de scénario")
    }

    @MainActor
    @discardableResult
    private func rejouerTout(_ monde: () async throws -> Monde) async throws -> (demandes: Int, renouvellements: Int) {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "scenarios", withExtension: "json", subdirectory: "Vecteurs"))
        let scenarios = try XCTUnwrap(JSONValeur(donnees: Data(contentsOf: url)).liste)
        XCTAssertGreaterThanOrEqual(scenarios.count, 100)
        var synchros = 0, mauvais = 0
        var vu = (demandes: 0, renouvellements: 0)
        for sc in scenarios {
            let m = try await monde()
            let ecart = try await rejouer(sc, dans: m, synchros: &synchros)
            let b = await m.bilan()
            vu = (vu.demandes + b.demandes, vu.renouvellements + b.renouvellements)
            if let e = ecart {
                mauvais += 1
                if mauvais <= 3 { XCTFail("scénario \(sc["graine"]?.canonique ?? "?") \(sc["nom"]?.texte ?? "") : \(e)") }
            }
        }
        XCTAssertEqual(mauvais, 0, "\(mauvais) scénarios sur \(scenarios.count) s'écartent de l'appli web")
        XCTAssertGreaterThan(synchros, 1000)
        return vu
    }

    /// Rejoue un scénario ; rend le premier écart avec l'appli web, ou `nil`.
    @MainActor
    private func rejouer(_ sc: JSONValeur, dans monde: Monde, synchros: inout Int) async throws -> String? {
        let t0 = sc["t0"]?.nombre ?? 0, decalage = sc["decalage"]?.nombre ?? 0
        let appareils: [String: Appareil] = [
            "tel": try Appareil(depart: sc["depart"]?["tel"] ?? .nul, serveur: try await monde.serveur("tel"), horloge: t0, dossier: monde.dossier("tel")),
            "tab": try Appareil(depart: sc["depart"]?["tab"] ?? .nul, serveur: try await monde.serveur("tab"), horloge: t0 + decalage, dossier: monde.dossier("tab"))
        ]
        for (rang, e) in (sc["etapes"]?.liste ?? []).enumerated() {
            let t = e["t"]?.texte ?? ""
            let pas = t == "attendre" ? (e["ms"]?.nombre ?? 0) : 1000
            for a in appareils.values { a.horloge += pas }
            if t == "attendre" { continue }
            let a = try XCTUnwrap(appareils[e["dev"]?.texte ?? ""])
            if t == "reglerHorloge" {   // l'horloge de l'appareil saute (remise à l'heure, ou déréglée)
                a.horloge += e["ms"]?.nombre ?? 0
                continue
            }
            guard t == "synchro" else {
                a.geste(e)
                continue
            }
            let panne = e["panne"].map { (table: $0["table"]?.texte ?? "", op: $0["op"]?.texte ?? "", rang: Int($0["rang"]?.nombre ?? 1)) }
            let pendant = e["pendant"].map { p in
                (table: p["table"]?.texte ?? "", op: p["op"]?.texte ?? "", geste: { @Sendable in await MainActor.run { a.geste(p["geste"] ?? .nul) } } as @Sendable () async -> Void)
            }
            await a.guichet.armer(panne: panne, pendant: pendant)
            await monde.avantSynchro(synchros)
            var erreur = false
            do { _ = try await a.depot.synchroniser(serveur: a.guichet, raison: RaisonSynchro(rawValue: e["raison"]?.texte ?? "auto") ?? .auto) } catch { erreur = true }
            synchros += 1
            let apres = e["apres"] ?? .nul
            let lieu = "étape \(rang + 1) (synchro de \(e["dev"]?.texte ?? "?"), \(e["raison"]?.texte ?? "auto"))"
            if a.horloge != apres["maintenant"]?.nombre { return "\(lieu) : l'horloge du banc ne suit pas (\(a.horloge))" }
            let panneFaite = await a.guichet.panneFaite, pendantFait = await a.guichet.pendantFait
            if erreur != (apres["erreur"]?.bool ?? false) { return "\(lieu) : \(erreur ? "échoue ici, pas" : "réussit ici, échoue") dans l'appli web" }
            if panneFaite != (apres["panne"]?.bool ?? false) || pendantFait != (apres["pendant"]?.bool ?? false) { return "\(lieu) : les demandes au serveur ne sont pas les mêmes (panne \(panneFaite), geste pendant \(pendantFait))" }
            // Ce qui est sur le disque est, à chaque instant, exactement ce que l'appareil a en mémoire : l'app tuée ici
            // et rouverte retrouverait tout, marques et bases comprises.
            if let s = a.stockage {
                if let e = s.erreur { return "\(lieu) : l'écriture sur le disque a échoué (\(e))" }
                let relu = Stockage.relire(dossier: s.dossier)
                if relu != a.depot.coffre {
                    let x = relu.json.objet ?? [:], y = a.depot.coffre.json.objet ?? [:]
                    let pieces = JSONValeur.clesTriees(y).filter { x[$0] != y[$0] }
                    let gardeAJour = s.coffre == a.depot.coffre
                    return "\(lieu) : ce qui est gardé sur le disque n'est pas ce que l'appareil a en mémoire — pièces : \(pieces) ; le stockage \(gardeAJour ? "croit avoir tout écrit" : "n'a pas reçu le dernier état")"
                        + "\n  disque  : \((x[pieces.first ?? ""]?.canonique ?? "").prefix(700))\n  mémoire : \((y[pieces.first ?? ""]?.canonique ?? "").prefix(700))"
                }
            }
            let etat: JSONValeur = ["local": FormeWeb.etat(a.depot.coffre), "serveur": await monde.etat()]
            if FormeWeb.empreinte(etat.canonique) != apres["empreinte"]?.texte {
                guard let attendu = apres["etat"] else { return "\(lieu) : l'état diffère de celui de l'appli web (empreinte)" }
                // Où est l'écart ? La première pièce qui diffère, côté appareil puis côté serveur.
                for cote in ["local", "serveur"] {
                    for cle in JSONValeur.clesTriees(attendu[cote]?.objet ?? [:]) where etat[cote]?[cle]?.canonique != attendu[cote]?[cle]?.canonique {
                        return "\(lieu) : \(cote).\(cle) diffère\n  attendu : \((attendu[cote]?[cle]?.canonique ?? "").prefix(1800))\n  rendu   : \((etat[cote]?[cle]?.canonique ?? "").prefix(1800))"
                    }
                }
                return "\(lieu) : l'empreinte diffère, pas les pièces (écriture canonique ?)"
            }
        }
        return nil
    }
}
