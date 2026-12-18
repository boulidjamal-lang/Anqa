import Foundation

/// Une analyse de repas restée au serveur, dont le résultat est arrivé : ses aliments sont à valider.
public struct AnalysePrete: Equatable, Sendable {
    public var suivi: SuiviIA
    public var resultat: JSONValeur
}

/// Le serveur de l'IA du compte connecté : chaque demande prend le jeton du moment.
struct ServeurIACompte: ServeurIA {
    let compte: Compte

    func appelerIA(_ methode: String, corps: JSONValeur?) async -> ReponseIA {
        do {
            return try await compte.serveur().appelerIA(methode, corps: corps)
        } catch {
            return ReponseIA(statut: 401, corps: ["erreur": "Connecte-toi pour utiliser l'IA."])
        }
    }

    func lireAnalyseIA(_ id: String) async throws -> LigneAnalyseIA? {
        try await compte.serveur().lireAnalyseIA(id)
    }
}

/// L'IA du compte : son accord, ses analyses gardées au serveur, leur retour dans l'appli.
extension Application {
    func creerClientIA() -> ClientIA {
        let c = ClientIA(serveur: ServeurIACompte(compte: compte))
        c.accord = { [weak self] in await self?.accorderIA() ?? false }
        c.lireSuivi = { [weak self] in self?.lireSuiviIA() }
        c.garderSuivi = { [weak self] v in self?.garderSuiviIA(v) }
        c.oublierSuivi = { [weak self] id in self?.oublierSuiviIA(id) }
        c.oublierAnnonce = { [weak self] in self?.analysePrete = nil }
        c.veiller = { [weak self] delai in self?.veillerSuiviIA(delai ?? 600) }
        c.uneSeuleReponse = { [weak self] in self?.lireUneSeuleReponse() ?? false }
        c.retenirUneSeuleReponse = { [weak self] in self?.garderUneSeuleReponse() }
        c.moteurLocal = moteurLocal
        c.reglageMoteur = { [weak self] in self?.moteurIAChoisi ?? .apple }
        c.enLigne = !iaEnLigneCoupee
        return c
    }

    // MARK: Le moteur : Apple Intelligence ou l'IA en ligne

    private var fichierMoteurIA: URL? { dossierDuCompte?.appendingPathComponent("ia-moteur") }

    /// Le moteur choisi dans Profil, gardé sur cet iPhone (`reglagesIA().moteur`) : Apple Intelligence tant qu'on ne choisit pas
    /// l'IA en ligne.
    public var moteurIAChoisi: MoteurIA {
        if iaEnLigneCoupee { return .apple }
        guard let f = fichierMoteurIA, let t = try? String(contentsOf: f, encoding: .utf8) else { return .apple }
        return t == MoteurIA.gemini.rawValue ? .gemini : .apple
    }

    public func choisirMoteurIA(_ m: MoteurIA) {
        guard let f = fichierMoteurIA else { return }
        if m == .apple { try? FileManager.default.removeItem(at: f) } else { try? Data(m.rawValue.utf8).write(to: f, options: .atomic) }
        iaSurIphone = clientIA?.appleIntelligencePrete == true && moteurIAChoisi == .apple
        version += 1
    }

    /// Relit ce que sait faire l'iPhone, et ce qui en découle pour les écrans (`majEtatIAIphone`).
    public func majMoteurIA() async {
        guard let c = clientIA else { return }
        await c.rafraichirMoteurLocal()
        etatIAIphone = c.etatLocal
        iaSurIphone = c.appleIntelligencePrete && c.moteurActif() == .apple
    }

    /// Ce qui mène à l'IA pour du texte (coach, idées de repas, bilan) se montre quand l'IA en ligne est là, ou Apple Intelligence.
    public var iaPourTexte: Bool { iaPrete || iaSurIphone }

    /// « Programme par IA » se propose quand l'IA en ligne répond, ou, celle-ci coupée, quand l'IA de l'iPhone répond.
    public var iaPourProgramme: Bool { iaPrete || (iaEnLigneCoupee && iaSurIphone) }

    /// L'analyse d'un repas (« Photo IA ») se propose quand une IA peut répondre : celle en ligne, ou Apple Intelligence sur
    /// cet iPhone, quel que soit le moteur choisi (l'analyse revérifie l'IA en ligne avant de partir).
    public var iaPourRepas: Bool { iaPrete || iaSurIphone || etatIAIphone?.appareil == true }

    /// Relit si l'IA en ligne répond quand elle ne répondait pas (`verifierIAServeur`) : un lancement sans réseau, une session
    /// pas encore rafraîchie laissaient ses boutons cachés jusqu'au prochain lancement. Au plus une fois toutes les 20 s.
    public func actualiserIA() async {
        guard etat == .connectee, let c = clientIA, !iaPrete else { return }
        let maintenant = horloge()
        if let derniere = iaRelueLe, maintenant - derniere < 20 { return }
        iaRelueLe = maintenant
        await c.verifierEtat()
        guard clientIA === c else { return }
        iaPrete = c.etat?.pret == true
        await majMoteurIA()
    }

    func oublierIA() {
        veilleIA?.cancel()
        veilleIA = nil
        clientIA?.arreter()
        clientIA = nil
        iaPrete = false
        iaSurIphone = false
        etatIAIphone = nil
        analysePrete = nil
        infoIA = nil
        // Une question restée sans réponse : refusée, pour ne pas laisser l'analyse suspendue.
        suiteAccordIA?.resume(returning: false)
        suiteAccordIA = nil
        accordIAEnAttente = false
    }

    // MARK: L'accord

    /// Quand la personne a accepté d'envoyer ses repas à Gemini (gardé dans le profil, donc sur tous ses appareils) ; `nil` :
    /// pas encore.
    public var accordIADonne: String? {
        guard let a = depot?.coffre.profil["accordIA"], a.estVraiJS else { return nil }
        return a.chaineJS
    }

    /// Avant le premier envoi à l'IA : un accord explicite, demandé une fois et gardé dans le profil, retirable dans
    /// « Mon compte ». Apple l'exige (règle 5.1.2) ; c'est la bonne pratique partout (`accordIA`).
    func accorderIA() async -> Bool {
        if accordIADonne != nil { return true }
        if suiteAccordIA != nil { return false }
        accordIAEnAttente = true
        let ok = await withCheckedContinuation { suiteAccordIA = $0 }
        accordIAEnAttente = false
        if ok { depot?.modifierProfil { $0["accordIA"] = .texte(Application.instantISO(horloge())) } }
        return ok
    }

    /// La réponse de la personne à la question de l'accord.
    public func repondreAccordIA(_ accepte: Bool) {
        suiteAccordIA?.resume(returning: accepte)
        suiteAccordIA = nil
    }

    /// Retire l'accord : la question sera reposée avant le prochain envoi (`retirerAccordIA`).
    public func retirerAccordIA() {
        depot?.modifierProfil { $0.removeValue(forKey: "accordIA") }
        version += 1
    }

    // MARK: Les analyses gardées au serveur

    private var fichierSuiviIA: URL? { dossierDuCompte?.appendingPathComponent("ia-suivi.json") }
    private var fichierUneReponse: URL? { dossierDuCompte?.appendingPathComponent("ia-une-reponse") }

    func lireSuiviIA() -> SuiviIA? {
        guard let f = fichierSuiviIA, let d = try? Data(contentsOf: f), let v = try? JSONValeur(donnees: d), let id = v["id"]?.texte else { return nil }
        return SuiviIA(id: id, quand: v["quand"]?.nombreOuZero ?? 0, desc: v["desc"]?.texte ?? "", repas: v["repas"]?.texte ?? "", date: v["date"]?.texte ?? "")
    }

    func garderSuiviIA(_ v: SuiviIA) {
        guard let f = fichierSuiviIA else { return }
        let o: JSONValeur = ["id": .texte(v.id), "quand": .nombre(v.quand), "desc": .texte(v.desc), "repas": .texte(v.repas), "date": .texte(v.date)]
        try? Data(o.json.utf8).write(to: f, options: .atomic)
    }

    func oublierSuiviIA(_ id: String?) {
        guard let f = fichierSuiviIA else { return }
        if let id, lireSuiviIA()?.id != id { return }
        try? FileManager.default.removeItem(at: f)
    }

    /// Le modèle n'a pas voulu de plusieurs réponses à la fois : on s'en souvient (`IA_UNE_REPONSE_LS`).
    func lireUneSeuleReponse() -> Bool {
        guard let f = fichierUneReponse, let t = try? String(contentsOf: f, encoding: .utf8) else { return false }
        return t == ClientIA.modele
    }

    func garderUneSeuleReponse() {
        guard let f = fichierUneReponse else { return }
        try? Data(ClientIA.modele.utf8).write(to: f, options: .atomic)
    }

    /// Une analyse en ligne est encore gardée au serveur (pas encore rendue, ni annoncée, ni oubliée).
    public var analyseEnSuspens: Bool { lireSuiviIA() != nil }

    /// Une analyse gardée au serveur et que la fenêtre ne suit plus (refermée, appli quittée puis rouverte) : on la surveille
    /// jusqu'à son résultat, annoncé par un message à toucher (`verifierSuiviIA`).
    public func verifierSuiviIA() async {
        guard etat == .connectee, let c = clientIA else { return }
        switch await c.verifierSuivi() {
        case .rien: break
        case .prete(let v, let r): analysePrete = AnalysePrete(suivi: v, resultat: r)
        case .info(let t): infoIA = t
        case .revoir(let ms): veillerSuiviIA(ms)
        }
    }

    func veillerSuiviIA(_ delaiMs: Double) {
        veilleIA?.cancel()
        veilleIA = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delaiMs * 1_000_000))
            if Task.isCancelled { return }
            await self?.verifierSuiviIA()
        }
    }

    /// « Voir » : le résultat retrouvé s'ouvre comme une analyse qui vient de finir ; il n'est plus gardé.
    public func prendreAnalysePrete() -> AnalysePrete? {
        guard let p = analysePrete else { return nil }
        analysePrete = nil
        oublierSuiviIA(p.suivi.id)
        return p
    }

    /// « × » : l'analyse retrouvée n'est pas gardée.
    public func ignorerAnalysePrete() {
        if let p = analysePrete { oublierSuiviIA(p.suivi.id) }
        analysePrete = nil
    }
}
