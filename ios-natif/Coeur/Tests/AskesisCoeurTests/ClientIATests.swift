import XCTest
@testable import AskesisCoeur

/// Le dialogue avec le serveur pour l'IA : le client Swift envoie les mêmes demandes que l'appli web (Tests/generer-ia-serveur.js),
/// dans le même ordre, et en tire la même chose — le résultat, le message d'erreur, les relances, ce qu'il garde pour le
/// retour dans l'appli, ce qu'il dit à la personne pendant l'attente.
final class RejoueurIA: Transport, @unchecked Sendable {
    private let verrou = NSLock()
    private var attendues: [JSONValeur] = []
    private var rang = 0
    private(set) var ecarts: [String] = []
    private(set) var lectures = 0

    func preparer(_ demandes: [JSONValeur]) {
        verrou.lock()
        defer { verrou.unlock() }
        attendues = demandes
        rang = 0
        ecarts = []
        lectures = 0
    }

    var restantes: Int { verrou.lock(); defer { verrou.unlock() }; return attendues.count - rang }

    func envoyer(_ demande: Demande) async throws -> Reponse {
        verrou.lock()
        defer { verrou.unlock() }
        let comp = URLComponents(url: demande.url, resolvingAgainstBaseURL: false)
        let params = (comp?.queryItems ?? []).map { [$0.name, $0.value ?? ""] }.sorted { $0.joined(separator: "=") < $1.joined(separator: "=") }
        let corps = demande.corps.flatMap { try? JSONValeur(donnees: $0) } ?? .nul
        let vu = "\(demande.methode) \(demande.url.path) \(params.map { $0.joined(separator: "=") }.joined(separator: "&")) \(corps.canonique)"
        if demande.url.path.hasSuffix("/analyses_ia") { lectures += 1 }
        guard rang < attendues.count else {
            ecarts.append("demande de trop : " + vu.prefix(300))
            return Reponse(statut: 418, corps: Data("{}".utf8))
        }
        let a = attendues[rang]
        rang += 1
        let attendu = "\(a["methode"]?.texte ?? "") \(a["chemin"]?.texte ?? "") \((a["parametres"]?.liste ?? []).map { ($0.liste ?? []).compactMap(\.texte) }.sorted { $0.joined(separator: "=") < $1.joined(separator: "=") }.map { $0.joined(separator: "=") }.joined(separator: "&")) \((a["corps"] ?? .nul).canonique)"
        if attendu != vu { ecarts.append("attendu : \(attendu.prefix(300))\n   envoyé : \(vu.prefix(300))") }
        // Les en-têtes qui comptent : le compte, la clé du projet.
        if demande.entetes["Authorization"]?.hasPrefix("Bearer ") != true || demande.entetes["apikey"] == nil { ecarts.append("en-têtes manquants : " + vu.prefix(80)) }
        guard let r = a["reponse"] else { return Reponse(statut: 418, corps: Data("{}".utf8)) }
        if r["coupure"]?.bool == true { throw ErreurServeur.reseau("réseau coupé") }
        return Reponse(statut: Int(r["statut"]?.nombre ?? 0), corps: Data((r["corps"] ?? .nul).json.utf8))
    }
}

/// Un serveur « ia » qui répond dans l'ordre à ce qu'on lui demande, et se souvient des demandes déposées.
final class ServeurIAScripte: ServeurIA, @unchecked Sendable {
    private let verrou = NSLock()
    private var reponses: [ReponseIA]
    private var lectures: [LigneAnalyseIA?]
    private var deposes: [JSONValeur] = []
    init(_ reponses: [ReponseIA], lignes: [LigneAnalyseIA?] = []) { self.reponses = reponses; lectures = lignes }
    var envoyes: [JSONValeur] { verrou.lock(); defer { verrou.unlock() }; return deposes }
    /// Les demandes « continuer » : le serveur est prié de relancer l'analyse.
    var relais: Int { envoyes.filter { $0["continuer"] != nil }.count }
    func appelerIA(_ methode: String, corps: JSONValeur?) async -> ReponseIA {
        verrou.lock(); defer { verrou.unlock() }
        if methode == "POST" { deposes.append(corps ?? .nul) }
        return reponses.isEmpty ? ReponseIA(statut: 418, corps: .objet([:])) : reponses.removeFirst()
    }
    /// La ligne de l'analyse, lecture après lecture ; la dernière se répète.
    func lireAnalyseIA(_ id: String) async throws -> LigneAnalyseIA? {
        verrou.lock(); defer { verrou.unlock() }
        return lectures.count > 1 ? lectures.removeFirst() : (lectures.first ?? nil)
    }
}

@MainActor
final class ClientIATests: XCTestCase {
    private func vecteurs() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "ia-serveur", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    /// Un nombre du relevé : `nil` pour « absent » comme pour `null`.
    static func entier(_ v: JSONValeur?) -> Int? {
        guard let v, v != .nul, let n = v.nombre else { return nil }
        return Int(n)
    }

    private static let parts: [JSONValeur] = [.objet(["text": "Analyse cette photo de repas. Consigne."]), .objet(["inline_data": .objet(["mime_type": "image/jpeg", "data": "QUJDREVGR0g="])])]
    private let depart = 1_800_000_000_000.0

    /// Un client prêt pour un scénario : le serveur rejoue ce que l'appli web a reçu, le temps passe quand on l'attend.
    @MainActor private final class Banc {
        let rejoueur = RejoueurIA()
        let client: ClientIA
        var horloge: Double
        var relances: [[String?]] = []
        var veilles: [Double] = []
        var confirmations: [String] = []
        var suivi: SuiviIA?
        var fermee = false
        var uneReponse: Bool
        var accepte: Bool
        var annonceOubliee = 0

        init(_ s: JSONValeur, id: String, depart: Double) {
            let serveur = ServeurSupabase(base: URL(string: "https://projet.supabase.co")!, cle: "cle-publique", utilisateur: "u-1-0000-4000-8000-000000000000", transport: rejoueur, jeton: { _ in "jeton" })
            client = ClientIA(serveur: serveur)
            horloge = depart
            let cfg = s["config"] ?? .nul
            uneReponse = cfg["uneReponse"]?.bool ?? false
            accepte = cfg["accord"]?.bool ?? true
            let reponseAccord = s["resultat"]?["accord"]?.bool ?? true
            if let l = cfg["suiviLocal"], l != .nul {
                suivi = SuiviIA(id: l["id"]?.texte ?? "", quand: depart - (l["ilYa"]?.nombre ?? 0), desc: l["desc"]?.texte ?? "", repas: l["repas"]?.texte ?? "", date: l["date"]?.texte ?? "")
            }
            if let l = cfg["suivi"], l != .nul { suivi = SuiviIA(id: id, quand: depart - (l["ilYa"]?.nombre ?? 0), desc: "riz", repas: "lunch", date: "2026-12-08") }
            client.etat = Self.etat(cfg["etatIA"]) ?? EtatIA(pret: true, pro: false, restant: 3, suivi: true)
            client.relances = { var r = RelancesIA(); r.delaisMs = [20, 40, 60, 80]; r.sondageMs = 30; r.maxMs = 2500; return r }()
            client.suivreLeFond = true
            client.nouvelId = { id }
            client.maintenant = { [unowned self] in self.horloge }
            client.accord = { [unowned self] in
                if self.accepte { return true }
                self.confirmations.append(ClientIA.questionAccord)
                if reponseAccord { self.accepte = true }
                return reponseAccord
            }
            client.lireSuivi = { [unowned self] in self.suivi }
            client.garderSuivi = { [unowned self] v in self.suivi = v }
            client.oublierSuivi = { [unowned self] i in if i == nil || self.suivi?.id == i { self.suivi = nil } }
            client.oublierAnnonce = { [unowned self] in self.annonceOubliee += 1 }
            client.fenetreSuit = { [unowned self] _ in !self.fermee }
            client.uneSeuleReponse = { [unowned self] in self.uneReponse }
            client.retenirUneSeuleReponse = { [unowned self] in self.uneReponse = true }
            client.veiller = { [unowned self] d in self.veilles.append(d ?? 600) }
            client.direRelance = { [unowned self] texte, note in
                let t = texte.map { $0.replacingOccurrences(of: #"dans \d+ s"#, with: "dans N s", options: .regularExpression) }
                if self.relances.last != [t, note] { self.relances.append([t, note]) }
            }
            let arret = cfg["arretApres"].map { $0 != .nul } ?? false, ferme = cfg["fermeApres"].map { $0 != .nul } ?? false
            client.attendre = { [unowned self] ms, fin, tic in
                await self.client.attendreLeFond()
                // L'arrêt ou la fermeture arrivent entre deux lectures (500 ms plus tard, dans le scénario).
                if self.rejoueur.lectures >= 2 {
                    if arret { self.client.arreter() }
                    if ferme { self.fermee = true }
                }
                if fin() { return }
                tic?(Int((ms / 1000).rounded(.up)))
                self.horloge += ms
            }
        }

        static func etat(_ v: JSONValeur?) -> EtatIA? {
            guard let v, v != .nul else { return nil }
            return EtatIA(pret: v["pret"]?.bool ?? false, pro: v["pro"]?.bool ?? false, restant: ClientIATests.entier(v["restant"]), suivi: v["suivi"]?.bool ?? false)
        }
    }

    private func verifierBilan(_ b: Banc, _ s: JSONValeur) {
        let nom = s["nom"]?.texte ?? ""
        XCTAssertEqual(b.rejoueur.ecarts, [], nom)
        XCTAssertEqual(b.rejoueur.restantes, 0, "\(nom) : des demandes de l'appli web n'ont pas été faites")
    }

    private func compareErreur(_ e: ErreurIA, _ w: JSONValeur, _ nom: String) {
        XCTAssertEqual(e.message, w["message"]?.texte, nom)
        XCTAssertEqual(e.lisible, w["lisible"]?.bool, "\(nom) lisible")
        XCTAssertEqual(e.passagere, w["passagere"]?.bool, "\(nom) passagère")
        if w["raisonCourte"] != nil { XCTAssertEqual(e.raisonCourte, w["raisonCourte"]?.texte, "\(nom) raison") }
        if w["arret"] != nil { XCTAssertEqual(e.arret, w["arret"]?.bool, "\(nom) arrêt") }
        if w["detachee"] != nil { XCTAssertEqual(e.detachee, w["detachee"]?.bool, "\(nom) détachée") }
        if w["candidatsRefuses"] != nil { XCTAssertEqual(e.candidatsRefuses, w["candidatsRefuses"]?.bool, "\(nom) candidats") }
        if w["affiche"] != nil { XCTAssertEqual(e.affiche, w["affiche"]?.texte, "\(nom) affiché") }
    }

    func testLEtatDeLIA() async throws {
        let v = try vecteurs()
        for s in v["etats"]?.liste ?? [] {
            let b = Banc(s, id: v["idSuivi"]?.texte ?? "", depart: depart)
            b.rejoueur.preparer(s["demandes"]?.liste ?? [])
            b.client.etat = nil
            await b.client.verifierEtat()
            XCTAssertEqual(b.client.etat, Banc.etat(s["resultat"]), s["nom"]?.texte ?? "")
            verifierBilan(b, s)
        }
    }

    func testLAnalyseDUnRepas() async throws {
        let v = try vecteurs()
        var reussies = 0, refusees = 0, relancees = 0
        for s in v["analyses"]?.liste ?? [] {
            let nom = s["nom"]?.texte ?? ""
            let b = Banc(s, id: v["idSuivi"]?.texte ?? "", depart: depart)
            b.rejoueur.preparer(s["demandes"]?.liste ?? [])
            let w = try XCTUnwrap(s["resultat"], nom)
            do {
                let textes = try await b.client.analyserRepas(parts: Self.parts, desc: "riz et poulet", repas: "lunch", date: "2026-12-08")
                XCTAssertEqual(textes, w["textes"]?.liste?.compactMap(\.texte), nom)
                XCTAssertNil(w["erreur"], nom)
                reussies += 1
            } catch let e as ErreurIA {
                XCTAssertNotNil(w["erreur"], "\(nom) : \(e.message)")
                if let attendue = w["erreur"] { compareErreur(e, attendue, nom) }
                refusees += 1
            }
            // Les essais rendus par l'annulation arrivent après la fin de l'analyse (la demande n'est pas attendue).
            XCTAssertEqual(b.client.etat?.restant, Self.entier(w["restant"]), "\(nom) restant")
            await b.client.attendreLeFond()
            let local = b.suivi
            XCTAssertEqual(local?.id, w["suiviLocal"]?["id"]?.texte, "\(nom) suivi gardé")
            if let local, let l = w["suiviLocal"], l != .nul { XCTAssertEqual([local.desc, local.repas, local.date], [l["desc"]?.texte, l["repas"]?.texte, l["date"]?.texte], nom) }
            XCTAssertEqual(b.relances, (w["relances"]?.liste ?? []).map { $0.liste?.map { $0.texte } ?? [] }, "\(nom) : ce qui est dit pendant l'attente")
            XCTAssertEqual(b.confirmations.count, w["confirmations"]?.liste?.count ?? 0, "\(nom) accord")
            if let q = w["confirmations"]?.liste?.first?.texte { XCTAssertEqual(q, ClientIA.questionAccord) }
            XCTAssertEqual(b.accepte, w["accord"]?.bool, "\(nom) accord gardé")
            XCTAssertEqual(b.client.analyse?.detachee ?? false, w["detachee"]?.bool ?? false, "\(nom) détachée")
            XCTAssertEqual(b.veilles, (w["veilles"]?.liste ?? []).compactMap(\.nombre), "\(nom) veille")
            XCTAssertEqual(b.uneReponse, w["uneReponse"]?.bool ?? false, "\(nom) : une seule réponse retenue")
            if !b.relances.isEmpty { relancees += 1 }
            verifierBilan(b, s)
        }
        XCTAssertGreaterThan(reussies, 12)
        XCTAssertGreaterThan(refusees, 12)
        XCTAssertGreaterThan(relancees, 6)
    }

    func testLeChoixDeLIA() async throws {
        let v = try vecteurs()
        for s in v["choix"]?.liste ?? [] {
            let nom = s["nom"]?.texte ?? ""
            let b = Banc(s, id: v["idSuivi"]?.texte ?? "", depart: depart)
            b.rejoueur.preparer(s["demandes"]?.liste ?? [])
            let w = try XCTUnwrap(s["resultat"], nom)
            do {
                let reponse = try await b.client.demanderChoix("Consigne du choix.")
                XCTAssertNil(w["erreur"], nom)
                XCTAssertEqual(reponse ?? .nul, w["reponse"] ?? .nul, nom)
            } catch let e as ErreurIA {
                XCTAssertNotNil(w["erreur"], "\(nom) : \(e.message)")
                if let attendue = w["erreur"] { compareErreur(e, attendue, nom) }
            }
            XCTAssertEqual(b.client.etat?.restant, Self.entier(w["restant"]), "\(nom) restant")
            XCTAssertEqual(b.confirmations.count, w["confirmations"]?.liste?.count ?? 0, "\(nom) accord")
            verifierBilan(b, s)
        }
    }

    func testLeRetourDansLAppli() async throws {
        let v = try vecteurs()
        for s in v["reprises"]?.liste ?? [] {
            let nom = s["nom"]?.texte ?? ""
            let id = v["idSuivi"]?.texte ?? ""
            let b = Banc(s, id: id, depart: depart)
            b.rejoueur.preparer(s["demandes"]?.liste ?? [])
            let w = try XCTUnwrap(s["resultat"], nom)
            let suite = await b.client.verifierSuivi()
            await b.client.attendreLeFond()
            var prete: JSONValeur = .nul, infos: [String] = [], veilles: [Double] = []
            switch suite {
            case .prete(let suivi, let resultat): prete = .objet(["id": .texte(suivi.id), "desc": .texte(suivi.desc), "resultat": resultat])
            case .info(let t): infos = [t]
            case .revoir(let d): veilles = [d]
            case .rien: break
            }
            XCTAssertEqual(prete, w["prete"] ?? .nul, nom)
            XCTAssertEqual(infos, (w["infos"]?.liste ?? []).compactMap(\.texte), nom)
            XCTAssertEqual(veilles, (w["veilles"]?.liste ?? []).compactMap(\.nombre), nom)
            XCTAssertEqual(b.suivi?.id, w["suiviLocal"]?["id"]?.texte, "\(nom) suivi gardé")
            verifierBilan(b, s)
        }
    }

    func testLaDateDuServeur() {
        XCTAssertEqual(ClientIA.dateMs("2100-01-01T00:00:00.000Z"), 4_102_444_800_000)
        XCTAssertEqual(ClientIA.dateMs("2000-01-01T00:00:00.000Z"), 946_684_800_000)
        XCTAssertEqual(ClientIA.dateMs("2026-12-10T06:34:31.123456+00:00"), 1_796_884_471_123)
        XCTAssertEqual(ClientIA.dateMs("2026-12-10T08:34:31+02:00"), 1_796_884_471_000)
        XCTAssertNil(ClientIA.dateMs("hier"))
    }

    // MARK: Les attentes et l'identifiant (ce que les scénarios du serveur ne mesurent pas : leur temps est raccourci)

    @MainActor private final class Montre {
        var horloge = 1_800_000_000_000.0
        var attentes: [Double] = []
        var ids = 0
    }

    /// Un client aux réglages d'origine (5 s, 10 s, 20 s, 30 s ; 15 minutes au plus), dont le temps ne passe que quand il attend.
    private func clientDeMontre(_ montre: Montre, _ reponses: [ReponseIA], suivi: Bool, lignes: [LigneAnalyseIA?] = []) -> (ClientIA, ServeurIAScripte) {
        let serveur = ServeurIAScripte(reponses, lignes: lignes)
        let client = ClientIA(serveur: serveur)
        client.etat = EtatIA(pret: true, pro: false, restant: 3, suivi: suivi)
        client.maintenant = { montre.horloge }
        client.attendre = { ms, _, _ in montre.attentes.append(ms); montre.horloge += ms }
        client.nouvelId = { montre.ids += 1; return "id-\(montre.ids)" }
        client.suivreLeFond = true
        client.relances.sondageMs = 1000
        return (client, serveur)
    }

    private static let reponseOK = ReponseIA(statut: 200, corps: (try? JSONValeur(json: #"{"candidates":[{"content":{"parts":[{"text":"ok"}]}}]}"#)) ?? .nul)
    private static let panne = ReponseIA(statut: 500, corps: ["erreur": "panne"])

    func testLesAttentesEntreLesEssais() async throws {
        let montre = Montre()
        let (client, serveur) = clientDeMontre(montre, Array(repeating: Self.panne, count: 5) + [Self.reponseOK], suivi: false)
        let textes = try await client.analyserRepas(parts: Self.parts, desc: "riz", repas: "lunch", date: "2026-12-08")
        XCTAssertEqual(textes, ["ok"])
        // 5 s, 10 s, 20 s, puis toutes les 30 s (comme IA_DELAIS_RELANCE_MS de l'appli web).
        XCTAssertEqual(montre.attentes, [5000, 10000, 20000, 30000, 30000])
        XCTAssertEqual(serveur.envoyes.count, 6)
        // Sans autre état connu : une analyse déposée, pas de relance chez soi.
        XCTAssertEqual(RelancesIA().maxMs, 15 * 60000)
        XCTAssertEqual(RelancesIA().sondageMs, 2500)
    }

    func testOnPersevereQuinzeMinutes() async throws {
        let montre = Montre()
        let debut = montre.horloge
        let (client, serveur) = clientDeMontre(montre, Array(repeating: Self.panne, count: 200), suivi: false)
        do {
            _ = try await client.analyserRepas(parts: Self.parts, desc: "riz", repas: "lunch", date: "2026-12-08")
            XCTFail("l'analyse aurait dû finir par abandonner")
        } catch let e as ErreurIA {
            XCTAssertEqual(e.message, "panne")
        }
        let attendu = montre.horloge - debut
        // Abandon dès que 15 minutes sont écoulées : au-delà de 15 minutes, et pas d'une attente (30 s) de plus.
        XCTAssertGreaterThan(attendu, 15 * 60000)
        XCTAssertLessThanOrEqual(attendu, 15 * 60000 + 30000)
        XCTAssertEqual(serveur.envoyes.count, montre.attentes.count + 1)
    }

    func testLeServeurSurchargeEstRelanceDeuxFois() async throws {
        let montre = Montre()
        let surcharge = ReponseIA(statut: 503, corps: ["erreur": "surchargé"])
        let (client, serveur) = clientDeMontre(montre, [surcharge, surcharge, Self.reponseOK], suivi: false)
        let textes = try await client.analyserRepas(parts: Self.parts, desc: "riz", repas: "lunch", date: "2026-12-08")
        XCTAssertEqual(textes, ["ok"])
        XCTAssertEqual(montre.attentes, [1500, 3000])
        XCTAssertEqual(serveur.envoyes.count, 3)
    }

    func testLesPartiesDUneReponseSontCollees() async throws {
        let montre = Montre()
        let deux = ReponseIA(statut: 200, corps: (try? JSONValeur(json: #"{"candidates":[{"content":{"parts":[{"text":"{\"a\":"},{"text":"1}"}]}}]}"#)) ?? .nul)
        let (client, _) = clientDeMontre(montre, [deux], suivi: false)
        let textes = try await client.analyserRepas(parts: Self.parts, desc: "riz", repas: "lunch", date: "2026-12-08")
        XCTAssertEqual(textes, [#"{"a":1}"#])
    }

    /// Une analyse déposée dont la ligne dit « en attente », `n` fois, puis « prête » : combien de fois le client demande-t-il
    /// au serveur de la relancer ? `prise` et `maj` : il y a combien de secondes que le serveur s'en occupe, et qu'il l'a touchée.
    private func relaisPendantLAttente(lectures n: Int, prise: Double?, maj: Double?) async throws -> Int {
        let montre = Montre()
        func date(_ ilYa: Double?) -> String? {
            guard let ilYa else { return nil }
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            return f.string(from: Date(timeIntervalSince1970: (montre.horloge - ilYa * 1000) / 1000))
        }
        let attente = LigneAnalyseIA(etat: "attente", resultat: .nul, erreur: nil, essais: 1, priseLe: date(prise), majLe: date(maj))
        let prete = LigneAnalyseIA(etat: "prete", resultat: Self.reponseOK.corps, erreur: nil, essais: 1, priseLe: date(prise), majLe: date(maj))
        let depot = ReponseIA(statut: 202, corps: ["suivi": "id-1", "etat": "attente", "essais": 1, "pro": false, "restant": 2])
        let (client, serveur) = clientDeMontre(montre, [depot], suivi: true, lignes: Array(repeating: attente, count: n) + [prete])
        let textes = try await client.analyserRepas(parts: Self.parts, desc: "riz", repas: "lunch", date: "2026-12-08")
        XCTAssertEqual(textes, ["ok"])
        await client.attendreLeFond()
        return serveur.relais
    }

    func testLeServeurEstRelanceQuandPersonneNeSEnOccupe() async throws {
        // Toujours pris et touché il y a 140 s : libre au bout de 150 s, soit onze lectures d'une seconde plus tard.
        let tot = try await relaisPendantLAttente(lectures: 8, prise: 140, maj: 140)
        XCTAssertEqual(tot, 0)
        let tard = try await relaisPendantLAttente(lectures: 14, prise: 140, maj: 140)
        XCTAssertEqual(tard, 1)
        // C'est le dernier passage du serveur qui compte, pas le premier.
        let recent = try await relaisPendantLAttente(lectures: 8, prise: 4000, maj: 1)
        XCTAssertEqual(recent, 0)
        // Personne ne l'a prise : libre tout de suite.
        let libre = try await relaisPendantLAttente(lectures: 3, prise: nil, maj: nil)
        XCTAssertEqual(libre, 1)
        // Libre depuis longtemps : une relance toutes les 10 s, pas plus souvent (aux lectures 0, 11 et 22).
        let souvent = try await relaisPendantLAttente(lectures: 23, prise: 4000, maj: 4000)
        XCTAssertEqual(souvent, 3)
    }

    func testLIdentifiantDeLAnalyseResteLeMemeAuxRelances() async throws {
        let montre = Montre()
        let (client, serveur) = clientDeMontre(montre, [Self.panne, Self.reponseOK], suivi: true)
        let textes = try await client.analyserRepas(parts: Self.parts, desc: "riz", repas: "lunch", date: "2026-12-08")
        XCTAssertEqual(textes, ["ok"])
        XCTAssertEqual(serveur.envoyes.count, 2)
        let ids = serveur.envoyes.map { $0["suivi"]?.texte }
        XCTAssertNotNil(ids[0])
        // Rien n'est compté deux fois : la demande repart sous le même identifiant.
        XCTAssertEqual(ids[0], ids[1])
        XCTAssertEqual(montre.ids, 1)
    }

    // MARK: Un aliment créé par l'IA rejoint la base partagée

    func testUnAlimentRejointLaBase() async throws {
        let v = try vecteurs()
        var envoyes = 0, connus = 0
        for s in v["partages"]?.liste ?? [] {
            let nom = s["nom"]?.texte ?? ""
            let rejoueur = RejoueurIA()
            rejoueur.preparer(s["demandes"]?.liste ?? [])
            let serveur = ServeurSupabase(base: URL(string: "https://projet.supabase.co")!, cle: "cle-publique", utilisateur: "u-1-0000-4000-8000-000000000000", transport: rejoueur, jeton: { _ in "jeton" })
            guard let fiche = FicheAlimentPartage(s["item"] ?? .nul), (s["item"]?["ingredients"]?.liste ?? []).isEmpty else {
                XCTAssertEqual((s["demandes"]?.liste ?? []).count, 0, nom)
                continue
            }
            let table = RechercheEnLigne.table
            let cree = try await serveur.partager(fiche, source: "ia", email: "moi@exemple.test") { SchemaAliments(colonnes: try await serveur.colonnes(table)) }
            XCTAssertEqual(rejoueur.ecarts, [], nom)
            XCTAssertEqual(rejoueur.restantes, 0, nom)
            let attendues = s["creees"]?.liste ?? []
            let enBase = (s["demandes"]?.liste ?? []).contains { $0["methode"]?.texte == "POST" && $0["reponse"]?["statut"]?.nombre == 201 }
            XCTAssertEqual(cree, enBase || (s["demandes"]?.liste ?? []).contains { $0["methode"]?.texte == "POST" }, nom)
            XCTAssertEqual(attendues.count, enBase ? 1 : 0, nom)
            if cree { envoyes += 1 } else { connus += 1 }
        }
        XCTAssertGreaterThan(envoyes, 3)
        XCTAssertGreaterThan(connus, 2)
    }

    func testLaFicheDUnAliment() {
        let f = FicheAlimentPartage(.objet(["name": " Riz au curry ", "grams": 150, "kcal": 195, "p": 4.05, "c": 42, "f": 0.45, "code": 3017620422003]))
        XCTAssertEqual(f?.nom, "Riz au curry")
        XCTAssertEqual(f?.kcal, 130)
        XCTAssertEqual(f?.prot, 2.7)
        XCTAssertEqual(f?.gluc, 28)
        XCTAssertEqual(f?.lip, 0.3)
        XCTAssertEqual(f?.code, "3017620422003")
        XCTAssertNil(FicheAlimentPartage(.objet(["name": "Pomme", "grams": 0, "kcal": 52])))
        XCTAssertNil(FicheAlimentPartage(.objet(["name": "", "grams": 100, "kcal": 52])))
        XCTAssertEqual(ServeurSupabase.echapperIlike("100% jus_pur\\"), "100\\% jus\\_pur\\\\")
    }
}
