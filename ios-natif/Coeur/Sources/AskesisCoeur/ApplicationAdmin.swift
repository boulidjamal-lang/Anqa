import Foundation

extension Application {
    /// La version de cette app, datée comme celle du site (`VERSION_APPLI`) : l'Administration la compare.
    public static let versionAppli = "2026-12-11"
    /// Ce que l'appareil dit de lui-même à l'Administration (`plateformeAppareil`) ; l'app le précise au lancement.
    public static var plateformeAppareil = "iPhone · app native"
    static let cleAnnoncesFermees = "mc_annonces_fermees"
    static let cleAppareil = "mc_appareil"

    /// Demande au serveur si ce compte est administrateur (`verifierAdminServeur`). Sans réponse claire, rien ne change.
    public func verifierAdmin() async {
        guard etat == .connectee, let serveur = try? await compte.serveur() else { return }
        let moi = utilisateur
        guard let oui = await serveur.estAdmin(), etat == .connectee, utilisateur == moi else { return }
        estAdmin = oui
    }

    // MARK: Le message à tous

    /// Les messages que la personne a fermés sur cet appareil (les 20 derniers).
    var annoncesFermees: [String] {
        get { UserDefaults.standard.stringArray(forKey: Self.cleAnnoncesFermees) ?? [] }
        set { UserDefaults.standard.set(Array(newValue.suffix(20)), forKey: Self.cleAnnoncesFermees) }
    }

    /// Relit le message de l'administrateur (`chargerAnnonce`), au plus toutes les 10 minutes sauf `force`.
    public func chargerAnnonce(force: Bool = false) async {
        guard etat == .connectee, let serveur = try? await compte.serveur() else { return }
        let t = horloge()
        if !force && t - annonceChargeeLe < 600 { return }
        annonceChargeeLe = t
        let moi = utilisateur
        guard let lignes = try? await serveur.annonces(limite: 3) else { annonce = nil; return }
        var pro = false
        if lignes.contains(where: { $0["pour"]?.texte == "pro" }) {
            let a = try? await serveur.adminAbonnement(serveur.utilisateur)
            pro = Admin.proValide(a ?? nil, maintenantMs: t * 1000)
        }
        guard utilisateur == moi else { return }
        annonce = Admin.annonceAffichee(lignes, fermees: annoncesFermees, pro: pro, maintenantMs: t * 1000)
    }

    /// La personne ferme le message : il ne revient plus sur cet appareil (`fermerAnnonce`).
    public func fermerAnnonce() {
        if let a = annonce { annoncesFermees = annoncesFermees.filter { $0 != a.id } + [a.id] }
        annonce = nil
    }

    // MARK: L'appareil

    /// L'identifiant de cet appareil, tiré une fois (`idAppareil`).
    var idAppareil: String {
        if let id = UserDefaults.standard.string(forKey: Self.cleAppareil), !id.isEmpty { return id }
        let lettres = Array("abcdefghijklmnopqrstuvwxyz0123456789")
        let id = String((0..<8).map { _ in lettres.randomElement()! }) + String(Int(horloge() * 1000), radix: 36).suffix(4)
        UserDefaults.standard.set(id, forKey: Self.cleAppareil)
        return id
    }

    /// Note l'appareil au serveur (`signalerAppareil`), au plus toutes les 10 minutes sauf `force` : l'administrateur
    /// voit sa version et sa dernière synchronisation dans la fiche du compte.
    public func signalerAppareil(force: Bool = false) async {
        guard etat == .connectee, let serveur = try? await compte.serveur() else { return }
        let t = horloge()
        if !force && t - appareilNoteLe < 600 { return }
        appareilNoteLe = t
        try? await serveur.noterAppareil(id: idAppareil, plateforme: Self.plateformeAppareil, version: Self.versionAppli,
                                         synchroLe: derniereSynchroReussie, enAttente: depot?.coffre.marques.count ?? 0)
    }

    /// Ce que l'Administration a besoin de savoir au lancement et au retour dans l'app.
    public func actualiserAdmin() async {
        await verifierAdmin()
        await chargerAnnonce()
        await signalerAppareil()
    }

    /// Le serveur des demandes de l'Administration.
    public func serveurAdmin() async throws -> ServeurSupabase { try await compte.serveur() }

    /// Vérifie le mot de passe de l'administrateur (avant d'effacer un compte), sans toucher à sa session.
    public func verifierMotDePasse(_ motDePasse: String) async throws -> Bool { try await compte.verifierMotDePasse(motDePasse) }

    /// Un aliment renommé par l'administrateur : ses repas déjà notés (sur cet appareil, son compte) prennent le nouveau
    /// nom — par code-barres, sinon par l'ancien nom (`renommerDansHistorique`). Rend le nombre d'aliments renommés.
    @discardableResult
    public func renommerDansHistorique(ancienNom: String?, codes: [String], nouveauNom brut: String, nouveauCode: String) -> Int {
        func propre(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        let nouveauNom = propre(brut)
        guard !nouveauNom.isEmpty, let depot else { return 0 }
        let lesCodes = Set(codes.map(propre).filter { !$0.isEmpty })
        var nomsVus: Set<String> = []
        if let a = ancienNom.map(propre), !a.isEmpty { nomsVus.insert(a.lowercased()) }
        let journees = depot.coffre.journees
        func codeDe(_ it: JSONValeur) -> String { it["code"].flatMap { $0.estVraiJS ? propre($0.chaineJS) : nil } ?? "" }
        if !lesCodes.isEmpty {
            for (_, j) in journees {
                for (_, l) in j["meals"]?.objet ?? [:] {
                    for it in l.liste ?? [] where it.estVraiJS {
                        if lesCodes.contains(codeDe(it)), let n = it["name"], n.estVraiJS { nomsVus.insert(propre(n.chaineJS).lowercased()) }
                    }
                }
            }
        }
        let code = propre(nouveauCode).isEmpty ? (lesCodes.count == 1 ? lesCodes.first! : "") : propre(nouveauCode)
        var n = 0
        for jour in journees.keys.sorted() {
            guard var meals = journees[jour]?["meals"]?.objet else { continue }
            var change = false
            for m in meals.keys.sorted() {
                guard var liste = meals[m]?.liste else { continue }
                for i in liste.indices {
                    guard var it = liste[i].objet else { continue }
                    let sonCode = codeDe(liste[i])
                    let parCode = !sonCode.isEmpty && lesCodes.contains(sonCode)
                    let parNom = sonCode.isEmpty && (it["name"]?.estVraiJS ?? false) && nomsVus.contains(propre(it["name"]!.chaineJS).lowercased())
                    if !parCode && !parNom { continue }
                    if it["name"] == .texte(nouveauNom) && (!sonCode.isEmpty || code.isEmpty) { continue }
                    it["name"] = .texte(nouveauNom)
                    if sonCode.isEmpty && !code.isEmpty { it["code"] = .texte(code) }
                    liste[i] = .objet(it)
                    change = true
                    n += 1
                }
                meals[m] = .liste(liste)
            }
            if change { depot.modifierJournee(jour) { $0["meals"] = .objet(meals) } }
        }
        if n > 0 { version += 1 }
        return n
    }

    /// Les journées pas encore envoyées.
    public var journeesEnAttente: Int { depot?.coffre.marques.count ?? 0 }
}
