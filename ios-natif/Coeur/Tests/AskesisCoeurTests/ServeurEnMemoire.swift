import Foundation
@testable import AskesisCoeur

struct PanneServeur: Error {}

/// Le faux serveur des scénarios (celui de l'appli web : tests/serveur.js) : les lignes d'un compte, en mémoire.
actor ServeurEnMemoire {
    var profil: Ligne?
    var journees: [String: Ligne] = [:]
    var collections: [String: [String: Ligne]] = [:]
    /// L'ordre dans lequel les lignes sont arrivées la première fois : c'est dans cet ordre que le faux serveur de
    /// l'appli web les rend (un vrai serveur ne promet aucun ordre), et un appareil range ce qu'il reçoit comme ça vient.
    private var ordre: [String: [String]] = [:]

    private func noter(_ table: String, _ cle: String, nouvelle: Bool) {
        if nouvelle { ordre[table, default: []].append(cle) }
    }

    private func rangees(_ table: String, _ lignes: [String: Ligne], apres: Double?, cles: [String] = []) -> [Ligne] {
        (ordre[table] ?? []).compactMap { lignes[$0] }.filter { l in apres.map { l.maj > $0 || cles.contains(l.cle) } ?? true }
    }

    func lireProfil() -> Ligne? { profil }

    func ecrireProfil(_ donnees: JSONValeur, maj: Double) { profil = Ligne(cle: "", donnees: donnees, maj: maj) }

    func lireJournees(apres: Double?, jours: [String]) -> [Ligne] { rangees("journees", journees, apres: apres, cles: jours) }

    func ecrireJournees(_ lignes: [Ligne]) {
        for l in lignes {
            noter("journees", l.cle, nouvelle: journees[l.cle] == nil)
            journees[l.cle] = l
        }
    }

    func lireCollection(_ table: String, apres: Double?) -> [Ligne] { rangees(table, collections[table] ?? [:], apres: apres) }

    func ecrireCollection(_ table: String, _ lignes: [Ligne]) {
        for l in lignes {
            noter(table, l.cle, nouvelle: collections[table]?[l.cle] == nil)
            collections[table, default: [:]][l.cle] = l
        }
    }

    func poser(profil: Ligne?) { self.profil = profil }

    /// Les lignes du compte, dans la forme que note le banc de l'appli web (`etatServeur`).
    func etat() -> JSONValeur {
        func lignes(_ d: [String: Ligne]) -> JSONValeur {
            .liste(d.values.sorted { $0.cle.utf16.lexicographicallyPrecedes($1.cle.utf16) }.map { ["cle": .texte($0.cle), "donnees": $0.donnees, "maj": .nombre($0.maj)] })
        }
        var o: [String: JSONValeur] = [
            "profil": profil.map { ["donnees": $0.donnees, "maj": .nombre($0.maj)] } ?? .nul,
            "journees": lignes(journees)
        ]
        for t in ["programmes_musculation", "seances_musculation", "exercices_perso_musculation"] { o[t] = lignes(collections[t] ?? [:]) }
        return .objet(o)
    }
}

/// Le guichet d'un appareil devant le serveur commun : une panne (la n-ième demande de cette sorte échoue) et un
/// geste « pendant » (fait au moment où la n-ième demande de cette sorte arrive, avant la réponse).
actor Guichet: ServeurSynchro {
    let serveur: ServeurEnMemoire
    private var panne: (table: String, op: String, rang: Int)?
    private var pendant: (table: String, op: String, rang: Int, geste: @Sendable () async -> Void)?
    private(set) var panneFaite = false
    private(set) var pendantFait = false

    init(_ serveur: ServeurEnMemoire) { self.serveur = serveur }

    func armer(panne: (table: String, op: String, rang: Int)?, pendant: (table: String, op: String, geste: @Sendable () async -> Void)?) {
        self.panne = panne
        self.pendant = pendant.map { ($0.table, $0.op, 1, $0.geste) }
        panneFaite = false
        pendantFait = false
    }

    private func passer(_ table: String, _ op: String) async throws {
        if var p = pendant, p.table == table, p.op == op {
            p.rang -= 1
            if p.rang == 0 {
                pendant = nil
                pendantFait = true
                await p.geste()
            } else { pendant = p }
        }
        if var p = panne, p.table == table, p.op == op {
            p.rang -= 1
            if p.rang == 0 {
                panne = nil
                panneFaite = true
                throw PanneServeur()
            } else { panne = p }
        }
    }

    func lireProfil() async throws -> Ligne? {
        try await passer("profil", "select")
        return await serveur.lireProfil()
    }

    func ecrireProfil(_ donnees: JSONValeur, maj: Double) async throws {
        try await passer("profil", "upsert")
        await serveur.ecrireProfil(donnees, maj: maj)
    }

    func lireJournees(apres: Double?, jours: [String]) async throws -> [Ligne] {
        try await passer("journees", "select")
        return await serveur.lireJournees(apres: apres, jours: jours)
    }

    func ecrireJournees(_ lignes: [Ligne]) async throws {
        try await passer("journees", "upsert")
        await serveur.ecrireJournees(lignes)
    }

    func lireCollection(_ table: String, apres: Double?) async throws -> [Ligne] {
        try await passer(table, "select")
        return await serveur.lireCollection(table, apres: apres)
    }

    func ecrireCollection(_ table: String, _ lignes: [Ligne]) async throws {
        try await passer(table, "upsert")
        await serveur.ecrireCollection(table, lignes)
    }
}

/// L'état d'un appareil dans la forme que note le banc de l'appli web (`etatDansLaPage`), et retour.
enum FormeWeb {
    static func nombres(_ v: JSONValeur?) -> [String: Double] {
        (v?.objet ?? [:]).compactMapValues { $0.nombre }
    }

    static func objet(_ d: [String: Double]) -> JSONValeur { .objet(d.mapValues { .nombre($0) }) }

    static func coffre(_ e: JSONValeur) -> Coffre {
        var c = Coffre()
        c.journees = e["journees"]?.objet ?? [:]
        c.profil = e["profil"]?.objet ?? [:]
        c.marques = nombres(e["marques"])
        c.curseurs = nombres(e["etat"]?["curseurs"])
        c.connus = (e["etat"]?["connus"]?.objet ?? [:]).mapValues { nombres($0) }
        c.bases = e["bases"]?.objet ?? [:]
        c.programmes = e["programmes"]?.liste ?? []
        c.seances = e["seances"]?.liste ?? []
        c.exercicesPerso = e["exercicesPerso"]?.liste ?? []
        c.tombes = (e["tombes"]?.objet ?? [:]).mapValues { nombres($0) }
        c.dernierReset = e["dernierReset"]?.nombre ?? 0
        return c
    }

    static func etat(_ c: Coffre) -> JSONValeur {
        [
            "journees": .objet(c.journees),
            "profil": .objet(c.profil),
            "marques": objet(c.marques),
            "etat": ["curseurs": objet(c.curseurs), "connus": .objet(c.connus.mapValues { objet($0) })],
            "bases": .objet(c.bases),
            "programmes": .liste(c.programmes),
            "seances": .liste(c.seances),
            "exercicesPerso": .liste(c.exercicesPerso),
            "tombes": .objet(c.tombes.mapValues { objet($0) }),
            "dernierReset": .nombre(c.dernierReset)
        ]
    }

    /// L'empreinte d'une écriture canonique (FNV-1a 64 bits sur l'UTF-8), comme Tests/generer-scenarios.js.
    static func empreinte(_ texte: String) -> String {
        var h: UInt64 = 0xcbf29ce484222325
        for o in texte.utf8 {
            h ^= UInt64(o)
            h = h &* 0x100000001b3
        }
        let s = String(h, radix: 16)
        return String(repeating: "0", count: 16 - s.count) + s
    }
}
