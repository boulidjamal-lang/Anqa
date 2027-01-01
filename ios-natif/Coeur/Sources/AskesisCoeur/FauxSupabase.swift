import Foundation

#if DEBUG
/// Un faux serveur au niveau des demandes HTTP (ce que fait tests/faux-supabase.js pour l'appli web) : comptes
/// (connexion, renouvellement, déconnexion) et tables (lecture filtrée, ordonnée, plafonnée ; envoi sur conflit).
/// Comme le vrai serveur, il ne rend pas plus de 1 000 lignes par demande, sans le dire.
///
/// Il sert aux tests, et à montrer l'app sur un compte de démonstration sans réseau (`Demonstration`). Il n'existe
/// pas dans l'app distribuée (compilation « release »).
actor FauxSupabase: Transport {
    struct Entree { var motDePasse: String; var id: String; var confirme = true; var meta: JSONValeur = FauxSupabase.accord }
    /// Les conditions et le traitement des données de santé acceptés (ce que l'appli web note dans le compte).
    static let accord: JSONValeur = ["consentement": ["conditions": 1, "sante": true, "le": "2026-01-01T00:00:00.000Z"]]

    var comptes: [String: Entree] = [:]            // adresse → compte
    private var acces: [String: String] = [:]      // jeton d'accès → identifiant du compte
    private var renouvellements: [String: String] = [:]
    private var tables: [String: [[String: JSONValeur]]] = [:]
    private var numero = 0
    /// Les demandes reçues : « GET /rest/v1/journees?… ».
    private(set) var journal: [String] = []
    /// Réseau coupé : aucune demande n'arrive.
    var panne = false
    /// L'heure du serveur (secondes) : sert à dater l'expiration des jetons.
    var maintenant: Double = 1_796_724_000
    func mettreALHeure(_ secondes: Double) { maintenant = secondes }
    var dureeJeton: Double = 3600
    /// Le serveur demande de confirmer l'adresse avant d'ouvrir un compte neuf (comme celui d'Askēsis).
    var confirmationParEmail = true
    /// Les emails de réinitialisation du mot de passe demandés : adresse et adresse de retour.
    private(set) var reinitialisations: [(email: String, retour: String)] = []
    static let maxLignes = 1000

    /// Les tables répondent par cette erreur (serveur en panne, base indisponible…).
    var erreurTables: (statut: Int, code: String)?
    /// Les tables refusent tous les jetons, même neufs.
    var toujours401 = false
    /// Le renouvellement du jeton est refusé par ce statut (429 : trop de demandes…).
    var refusRenouvellement: (statut: Int, code: String)?
    /// Les demandes dont l'écriture contient ce texte restent sans réponse jusqu'à `relacher()`.
    private var retenu: String?
    private var enAttente: [CheckedContinuation<Void, Never>] = []

    func ajouterCompte(_ email: String, _ motDePasse: String, id: String, confirme: Bool = true, accord: Bool = true) {
        comptes[email.lowercased()] = Entree(motDePasse: motDePasse, id: id, confirme: confirme, meta: accord ? FauxSupabase.accord : [:])
    }
    /// Le compte accepte les conditions (ailleurs : sur le site).
    func donnerAccord(_ email: String) { comptes[email.lowercased()]?.meta = FauxSupabase.accord }
    func tablesEnErreur(_ statut: Int?, _ code: String = "") { erreurTables = statut.map { ($0, code) } }
    func refuserTout(_ oui: Bool) { toujours401 = oui }
    func refuserLeRenouvellement(_ statut: Int?, _ code: String = "") { refusRenouvellement = statut.map { ($0, code) } }
    func retenir(_ texte: String?) { retenu = texte }
    var retenues: Int { enAttente.count }
    func relacher() {
        retenu = nil
        let suites = enAttente
        enAttente = []
        for s in suites { s.resume() }
    }
    /// Le nombre de demandes reçues dont l'écriture contient ce texte.
    func compter(_ texte: String) -> Int { journal.filter { $0.contains(texte) }.count }
    func couper(_ oui: Bool) { panne = oui }
    func avancer(_ secondes: Double) { maintenant += secondes }
    /// Tous les jetons d'accès cessent de valoir (comme au bout d'une heure) ; les jetons de renouvellement restent.
    func poserPhotos(_ chemins: [String]) { photos = chemins }
    func abonnement(_ oui: Bool) { abonnementActif = oui }
    func confirmationParEmail(_ oui: Bool) { confirmationParEmail = oui }
    /// L'adresse a été confirmée (le lien reçu par email a été ouvert).
    func confirmer(_ email: String) { comptes[email.lowercased()]?.confirme = true }
    func motDePasse(_ email: String) -> String? { comptes[email.lowercased()]?.motDePasse }
    /// Les photos de progression gardées par le serveur : « identifiant/nom.jpg ».
    var photos: [String] = []
    /// Les photos envoyées : leur chemin, leur taille, les en-têtes de la demande.
    var envoisPhotos: [(chemin: String, octets: Int, entetes: [String: String])] = []
    /// Le compte a un abonnement payé sur le site : le serveur refuse de le supprimer.
    var abonnementActif = false
    func perimerLesJetons() { acces = [:] }
    /// La session est révoquée : plus aucun jeton ne vaut.
    func revoquer() { acces = [:]; renouvellements = [:] }
    /// Ce que répondent les fonctions du serveur (`rpc`), par nom.
    var fonctions: [String: JSONValeur] = [:]
    func repondre(_ fonction: String, _ reponse: JSONValeur) { fonctions[fonction] = reponse }

    /// Les réponses de la fonction « ia », dans l'ordre des demandes (statut, corps) ; sans script, une analyse de démonstration.
    var scriptIA: [(statut: Int, corps: JSONValeur)] = []
    /// Les demandes reçues par la fonction « ia ».
    private var demandesIA: [JSONValeur] = []
    func scripterIA(_ reponses: [(Int, JSONValeur)]) { scriptIA = reponses.map { (statut: $0.0, corps: $0.1) } }
    /// Ce que répond la fonction « ia » à `GET` : où en est l'IA du compte.
    var etatIA: JSONValeur = ["pret": true, "pro": false, "restant": 3, "suivi": true]
    func fixerEtatIA(_ e: JSONValeur) { etatIA = e }
    func demandesRecues() -> [JSONValeur] { demandesIA }
    func lignes(_ table: String) -> [[String: JSONValeur]] { tables[table] ?? [] }
    func poser(_ table: String, _ lignes: [[String: JSONValeur]]) { tables[table] = lignes }
    func viderJournal() { journal = [] }

    /// Le lien d'un email touché : l'adresse est confirmée, et voici ce que le serveur ajoute à l'adresse de retour.
    func toucherLeLien(_ email: String, _ type: String) -> String {
        comptes[email.lowercased()]?.confirme = true
        let s = session(comptes[email.lowercased()]?.id ?? "", email)
        return "#access_token=\(s["access_token"]?.texte ?? "")&expires_in=3600&refresh_token=\(s["refresh_token"]?.texte ?? "")&token_type=bearer&type=\(type)"
    }

    private func session(_ id: String, _ email: String) -> JSONValeur {
        numero += 1
        let a = "acces-\(numero)-\(id)", r = "renouvellement-\(numero)-\(id)"
        acces[a] = id
        renouvellements[r] = id
        return ["access_token": .texte(a), "token_type": "bearer", "expires_in": .nombre(dureeJeton), "expires_at": .nombre(maintenant + dureeJeton), "refresh_token": .texte(r),
                "user": ["id": .texte(id), "email": .texte(email), "user_metadata": comptes[email.lowercased()]?.meta ?? [:]]]
    }

    private func json(_ statut: Int, _ v: JSONValeur) -> Reponse { Reponse(statut: statut, corps: Data(v.json.utf8)) }

    func envoyer(_ d: Demande) async throws -> Reponse {
        if panne { throw ErreurServeur.reseau("réseau coupé") }
        let composants = URLComponents(url: d.url, resolvingAgainstBaseURL: false)
        let chemin = composants?.path ?? ""
        let parametres: [(String, String)] = (composants?.queryItems ?? []).map { ($0.name, $0.value ?? "") }
        journal.append(d.methode + " " + chemin + (d.url.query.map { "?" + ($0.removingPercentEncoding ?? $0) } ?? ""))
        let corps = d.corps.flatMap { try? JSONValeur(donnees: $0) }
        let jeton = (d.entetes["Authorization"] ?? "").replacingOccurrences(of: "Bearer ", with: "")
        if let r = retenu, (journal.last ?? "").contains(r) { await withCheckedContinuation { enAttente.append($0) } }
        if panne { throw ErreurServeur.reseau("réseau coupé") }
        let uid = acces[jeton]

        if chemin == "/auth/v1/token" {
            switch parametres.first(where: { $0.0 == "grant_type" })?.1 {
            case "password":
                let email = (corps?["email"]?.texte ?? "").lowercased()
                guard let c = comptes[email], c.motDePasse == corps?["password"]?.texte else { return json(400, ["code": 400, "error_code": "invalid_credentials", "msg": "Invalid login credentials"]) }
                if !c.confirme { return json(400, ["code": 400, "error_code": "email_not_confirmed", "msg": "Email not confirmed"]) }
                return json(200, session(c.id, email))
            case "refresh_token":
                if let refus = refusRenouvellement { return json(refus.statut, ["code": .nombre(Double(refus.statut)), "error_code": .texte(refus.code), "msg": "refus du faux serveur"]) }
                guard let r = corps?["refresh_token"]?.texte, let id = renouvellements[r] else { return json(400, ["code": 400, "error_code": "refresh_token_not_found", "msg": "Invalid Refresh Token: Refresh Token Not Found"]) }
                renouvellements[r] = nil   // un jeton de renouvellement ne sert qu'une fois
                let email = comptes.first { $0.value.id == id }?.key ?? ""
                return json(200, session(id, email))
            default: return json(400, ["msg": "grant_type inconnu"])
            }
        }
        if chemin == "/auth/v1/logout" {
            acces[jeton] = nil
            return Reponse(statut: 204)
        }

        if chemin == "/auth/v1/signup" {
            let email = (corps?["email"]?.texte ?? "").trimmingCharacters(in: .whitespaces).lowercased()
            guard email.contains("@") else { return json(400, ["code": 400, "error_code": "validation_failed", "msg": "Unable to validate email address: invalid format"]) }
            guard (corps?["password"]?.texte ?? "").utf16.count >= 6 else { return json(422, ["code": 422, "error_code": "weak_password", "msg": "Password should be at least 6 characters."]) }
            if let existant = comptes[email] {
                // Comme le vrai serveur : pas d'erreur (on ne révèle pas quelles adresses ont un compte), mais un compte sans identité.
                return json(200, ["id": .texte(existant.id), "email": .texte(email), "identities": [], "user_metadata": [:]])
            }
            numero += 1
            let id = "nouveau-\(numero)-0000-4000-8000-000000000000"
            let meta = corps?["data"] ?? [:]
            comptes[email] = Entree(motDePasse: corps?["password"]?.texte ?? "", id: id, confirme: !confirmationParEmail, meta: meta)
            if !confirmationParEmail { return json(200, session(id, email)) }
            return json(200, ["id": .texte(id), "email": .texte(email), "identities": [["provider": "email"]], "user_metadata": meta])
        }
        if chemin == "/auth/v1/recover" {
            reinitialisations.append((corps?["email"]?.texte ?? "", parametres.first { $0.0 == "redirect_to" }?.1 ?? ""))
            return json(200, [:])   // le serveur répond de même pour une adresse sans compte
        }
        if chemin == "/auth/v1/user" {
            guard let id = uid, let email = comptes.first(where: { $0.value.id == id })?.key else { return json(401, ["code": 401, "error_code": "bad_jwt", "msg": "invalid JWT"]) }
            guard let nouveau = corps?["password"]?.texte else { return json(400, ["msg": "demande inconnue du faux serveur"]) }
            if nouveau.utf16.count < 6 { return json(422, ["code": 422, "error_code": "weak_password", "msg": "Password should be at least 6 characters."]) }
            if nouveau == comptes[email]?.motDePasse { return json(422, ["code": 422, "error_code": "same_password", "msg": "New password should be different from the old password."]) }
            comptes[email]?.motDePasse = nouveau
            return json(200, ["id": .texte(id), "email": .texte(email)])
        }
        if chemin == "/rest/v1/rpc/pseudo_disponible" {
            // Appelée avant que le compte existe : la clé publique suffit.
            if let r = fonctions["pseudo_disponible"] { return json(200, r) }
            let voulu = FauxSupabase.pseudoNu(corps?["p"]?.texte ?? "")
            return json(200, .bool(!(tables["pseudos"] ?? []).contains { FauxSupabase.pseudoNu($0["pseudo"]?.texte ?? "") == voulu }))
        }

        if chemin.hasPrefix("/storage/v1/object/") {
            guard let id = uid else { return json(401, ["statusCode": "401", "error": "Unauthorized", "message": "invalid JWT"]) }
            if d.methode == "POST" && chemin == "/storage/v1/object/list/photos-progression" {
                let prefixe = (corps?["prefix"]?.texte ?? "") + "/"
                var noms = photos.filter { $0.hasPrefix(prefixe) && $0.hasPrefix(id + "/") }.map { String($0.dropFirst(prefixe.count)) }
                noms.sort { $0.utf16.lexicographicallyPrecedes($1.utf16) }
                if corps?["sortBy"]?["order"]?.texte == "desc" { noms.reverse() }
                return json(200, .liste(noms.map { ["name": .texte($0)] }))
            }
            // Un lien signé par photo, à ouvrir sans clé (comme le vrai serveur : « /object/sign/… » relatif).
            if d.methode == "POST" && chemin == "/storage/v1/object/sign/photos-progression" {
                let chemins = (corps?["paths"]?.liste ?? []).compactMap(\.texte)
                return json(200, .liste(chemins.map { c in
                    let present = photos.contains(c) && c.hasPrefix(id + "/")
                    let lien: JSONValeur = present ? .texte("/object/sign/photos-progression/" + c + "?token=jeton-" + String(abs(c.hashValue % 100000))) : .nul
                    return ["error": present ? .nul : .texte("Object not found"), "path": .texte(c), "signedURL": lien]
                }))
            }
            if d.methode == "POST" && chemin.hasPrefix("/storage/v1/object/photos-progression/") {
                let cible = String(chemin.dropFirst("/storage/v1/object/photos-progression/".count))
                guard cible.hasPrefix(id + "/") else { return json(403, ["statusCode": "403", "error": "Unauthorized", "message": "new row violates row-level security policy"]) }
                if photos.contains(cible) { return json(400, ["statusCode": "409", "error": "Duplicate", "message": "The resource already exists"]) }
                photos.append(cible)
                envoisPhotos.append((chemin: cible, octets: d.corps?.count ?? 0, entetes: Dictionary(uniqueKeysWithValues: d.entetes.map { ($0.key.lowercased(), $0.value) })))
                return json(200, ["Id": .texte("objet-\(photos.count)"), "Key": .texte("photos-progression/" + cible)])
            }
            if d.methode == "DELETE" && chemin == "/storage/v1/object/photos-progression" {
                let aSupprimer = Set((corps?["prefixes"]?.liste ?? []).compactMap(\.texte).filter { $0.hasPrefix(id + "/") })
                photos.removeAll { aSupprimer.contains($0) }
                return json(200, [])
            }
            return json(404, ["message": .texte("route inconnue du faux serveur : " + chemin)])
        }
        if chemin == "/rest/v1/rpc/supprimer_mon_compte" {
            guard let id = uid else { return json(401, ["code": "PGRST301", "message": "JWT expired"]) }
            if abonnementActif { return json(400, ["code": "P0001", "message": "abonnement_actif"]) }
            for (nom, lignes) in tables { tables[nom] = lignes.filter { $0["utilisateur"] != .texte(id) } }
            comptes = comptes.filter { $0.value.id != id }
            acces = acces.filter { $0.value != id }
            renouvellements = renouvellements.filter { $0.value != id }
            return Reponse(statut: 204)
        }
        if chemin == "/functions/v1/ia" {
            guard uid != nil else { return json(401, ["erreur": "Connecte-toi pour utiliser l'IA."]) }
            if d.methode == "GET" { return json(200, etatIA) }
            demandesIA.append(corps ?? .nul)
            if !scriptIA.isEmpty {
                let r = scriptIA.removeFirst()
                return json(r.statut, r.corps)
            }
            return json(200, FauxSupabase.reponseIADemo(corps ?? .nul))
        }
        if chemin == "/functions/v1/withings" {
            guard uid != nil else { return json(401, ["erreur": "Connecte-toi pour relier ta balance."]) }
            let action = corps?["action"]?.texte ?? ""
            guard let r = fonctions["withings:" + action] else { return json(404, ["erreur": "Action inconnue."]) }
            return json(200, r)
        }
        guard chemin.hasPrefix("/rest/v1/") else { return json(404, ["message": .texte("route inconnue du faux serveur : " + chemin)]) }
        guard uid != nil, !toujours401 else { return json(401, ["code": "PGRST301", "message": "JWT expired"]) }
        if let e = erreurTables { return json(e.statut, ["code": .texte(e.code), "message": "erreur du faux serveur"]) }
        let table = String(chemin.dropFirst("/rest/v1/".count))
        // Les jetons Withings restent fermés à l'appli, administrateur compris (comme le vrai serveur).
        if table == "withings_jetons" { return json(403, ["code": "42501", "message": "permission denied for table withings_jetons"]) }
        // Une fonction du serveur : ce que le banc lui fait répondre, sinon une liste vide.
        if table.hasPrefix("rpc/") { return json(200, fonctions[String(table.dropFirst(4))] ?? []) }
        if d.methode == "GET" {
            var lignes = tables[table] ?? []
            var limite = FauxSupabase.maxLignes
            // Comme le vrai serveur, un filtre qu'il ne comprend pas est refusé, pas ignoré.
            for (nom, valeur) in parametres where !["select", "order", "limit", "offset"].contains(nom) {
                let filtres = nom == "or" ? FauxSupabase.termes(String(valeur.dropFirst().dropLast())).map(\.1) : [valeur]
                if nom == "or" && !(valeur.hasPrefix("(") && valeur.hasSuffix(")")) || filtres.isEmpty
                    || filtres.contains(where: { f in !FauxSupabase.operateurs.contains { f.hasPrefix($0) } }) {
                    return json(400, ["code": "PGRST100", "message": .texte("filtre inconnu du faux serveur : " + nom + "=" + valeur)])
                }
            }
            var decalage = 0
            for (nom, valeur) in parametres {
                switch nom {
                case "select": continue
                case "order":
                    let morceaux = valeur.split(separator: ".")
                    let col = String(morceaux.first ?? "")
                    lignes.sort { ($0[col]?.chaineJS ?? "").utf16.lexicographicallyPrecedes(($1[col]?.chaineJS ?? "").utf16) }
                    if morceaux.contains("desc") { lignes.reverse() }
                case "limit": limite = min(limite, Int(valeur) ?? limite)
                case "offset": decalage = max(0, Int(valeur) ?? 0)
                case "or":
                    let termes = FauxSupabase.termes(String(valeur.dropFirst().dropLast()))
                    lignes = lignes.filter { l in termes.contains { FauxSupabase.vrai(l, $0.0, $0.1) } }
                default: lignes = lignes.filter { FauxSupabase.vrai($0, nom, valeur) }
                }
            }
            let total = lignes.count
            let page = Array(lignes.dropFirst(decalage).prefix(limite))
            var entetes: [String: String] = [:]
            if (d.entetes["Prefer"] ?? "").contains("count=exact") {
                entetes["content-range"] = page.isEmpty ? "*/\(total)" : "\(decalage)-\(decalage + page.count - 1)/\(total)"
            }
            return Reponse(statut: 200, corps: Data(JSONValeur.liste(page.map { .objet($0) }).json.utf8), entetes: entetes)
        }
        if d.methode == "PATCH" {
            // Une modification : les lignes qui passent tous les filtres reçoivent les valeurs envoyées.
            let filtres = parametres.filter { !["select", "order", "limit"].contains($0.0) }
            guard !filtres.isEmpty, let valeurs = corps?.objet else { return json(400, ["message": "modification sans filtre refusée par le faux serveur"]) }
            var t = tables[table] ?? [], touchees: [[String: JSONValeur]] = []
            for i in t.indices where filtres.allSatisfy({ f in f.0 == "or" ? FauxSupabase.termes(String(f.1.dropFirst().dropLast())).contains { FauxSupabase.vrai(t[i], $0.0, $0.1) } : FauxSupabase.vrai(t[i], f.0, f.1) }) {
                t[i].merge(valeurs) { _, neuf in neuf }
                touchees.append(t[i])
            }
            tables[table] = t
            if (d.entetes["Prefer"] ?? "").contains("return=representation") { return json(200, .liste(touchees.map { .objet($0) })) }
            return Reponse(statut: 204)
        }
        if d.methode == "POST", (d.entetes["Prefer"] ?? "").contains("return=representation"), var o = corps?.objet {
            // Une création simple (un aliment partagé) : la ligne reçoit son identifiant et revient.
            var t = tables[table] ?? []
            if o["id"] == nil { o["id"] = .texte("faux-\(t.count + 1)") }
            t.append(o)
            tables[table] = t
            return json(201, .objet(o))
        }
        if d.methode == "POST", table == "erreurs_appli", let o = corps?.objet {
            // Un signalement (« Signaler un problème ») : une simple insertion, sans relecture.
            var t = tables[table] ?? []
            t.append(o)
            tables[table] = t
            return Reponse(statut: 201)
        }
        if d.methode == "POST" {
            let conflit = (parametres.first { $0.0 == "on_conflict" }?.1 ?? "id").split(separator: ",").map(String.init)
            guard (d.entetes["Prefer"] ?? "").contains("resolution=merge-duplicates") else { return json(400, ["message": "envoi sans « merge-duplicates »"]) }
            var t = tables[table] ?? []
            for l in corps?.liste ?? (corps.map { [$0] } ?? []) {
                guard let o = l.objet else { continue }
                if table == "pseudos", let p = o["pseudo"]?.texte {
                    // Le serveur refuse un nom interdit, et un nom pris par un autre compte (à un point ou tiret bas près).
                    if Pseudo.interdit(p) { return json(400, ["code": "P0001", "message": "pseudo_interdit"]) }
                    if t.contains(where: { $0["utilisateur"] != o["utilisateur"] && FauxSupabase.pseudoNu($0["pseudo"]?.texte ?? "") == FauxSupabase.pseudoNu(p) }) {
                        return json(409, ["code": "23505", "message": "duplicate key value violates unique constraint \"pseudos_pseudo_nu_key\""])
                    }
                }
                if let i = t.firstIndex(where: { x in conflit.allSatisfy { x[$0] == o[$0] } }) { t[i].merge(o) { _, neuf in neuf } } else { t.append(o) }
            }
            tables[table] = t
            return Reponse(statut: 201)
        }
        if d.methode == "DELETE" {
            // Les lignes qui passent tous les filtres sont retirées.
            let filtres = parametres.filter { !["select", "order", "limit"].contains($0.0) }
            guard !filtres.isEmpty else { return json(400, ["message": "suppression sans filtre refusée par le faux serveur"]) }
            let avant = tables[table] ?? []
            let retirees = avant.filter { l in filtres.allSatisfy { FauxSupabase.vrai(l, $0.0, $0.1) } }
            tables[table] = avant.filter { l in !filtres.allSatisfy { FauxSupabase.vrai(l, $0.0, $0.1) } }
            if (d.entetes["Prefer"] ?? "").contains("return=representation") { return json(200, .liste(retirees.map { .objet($0) })) }
            return Reponse(statut: 204)
        }
        return json(405, ["message": "méthode inconnue du faux serveur"])
    }

    /// Les opérateurs de filtre que le faux serveur comprend.
    static let operateurs = ["eq.", "gt.", "in.", "ilike.", "neq.", "is.", "gte.", "lt.", "lte."]

    /// « a,"b, c",d » → [a, b, c, d] : une valeur entre guillemets peut contenir des virgules.
    static func valeursIn(_ s: String) -> [String] {
        var sortie: [String] = [], courant = "", guillemets = false, echappe = false
        for c in s {
            if echappe { courant.append(c); echappe = false; continue }
            if c == "\\" && guillemets { echappe = true; continue }
            if c == "\"" { guillemets.toggle(); continue }
            if c == "," && !guillemets { sortie.append(courant); courant = ""; continue }
            courant.append(c)
        }
        sortie.append(courant)
        return sortie
    }

    /// Un nom d'utilisateur sans points ni tirets bas : deux noms qui n'en diffèrent que par là sont le même.
    static func pseudoNu(_ p: String) -> String { p.lowercased().filter { $0 != "." && $0 != "_" } }

    /// « maj.gt.5,jour.in.(a,b) » → [(maj, gt.5), (jour, in.(a,b))] : les virgules entre parenthèses ne séparent pas.
    private static func termes(_ s: String) -> [(String, String)] {
        var sortie: [String] = [], courant = "", niveau = 0
        for c in s {
            if c == "(" { niveau += 1 }
            if c == ")" { niveau -= 1 }
            if c == "," && niveau == 0 { sortie.append(courant); courant = "" } else { courant.append(c) }
        }
        if !courant.isEmpty { sortie.append(courant) }
        return sortie.compactMap { t in
            guard let p = t.firstIndex(of: ".") else { return nil }
            return (String(t[t.startIndex..<p]), String(t[t.index(after: p)...]))
        }
    }

    /// Une ligne passe-t-elle le filtre « colonne = opérateur.valeur » (eq, gt, in) ?
    private static func vrai(_ l: [String: JSONValeur], _ colonne: String, _ filtre: String) -> Bool {
        guard let p = filtre.firstIndex(of: ".") else { return true }
        let op = String(filtre[filtre.startIndex..<p]), brut = String(filtre[filtre.index(after: p)...])
        // « donnees->>partagee » : un champ de l'objet de la colonne, lu comme du texte.
        var v = l[colonne]
        if let c = colonne.range(of: "->>") { v = l[String(colonne[colonne.startIndex..<c.lowerBound])]?[String(colonne[c.upperBound...])] }
        switch op {
        case "eq": return (v?.chaineJS ?? "") == brut
        case "gt":
            if let n = Double(brut), let x = v?.nombre, v?.texte == nil { return x > n }
            return brut.utf16.lexicographicallyPrecedes((v?.chaineJS ?? "").utf16)
        case "in": return FauxSupabase.valeursIn(String(brut.dropFirst().dropLast())).contains(v?.chaineJS ?? "")
        case "neq": return (v?.chaineJS ?? "") != brut
        case "is":
            switch brut {
            case "null": return v == nil || v == .nul
            case "true": return v == .bool(true)
            case "false": return v == .bool(false)
            default: return false
            }
        case "gte", "lt", "lte":
            let x = v?.chaineJS ?? ""
            let compare: Int = {
                if let n = Double(brut), let a = v?.nombre, v?.texte == nil { return a < n ? -1 : a > n ? 1 : 0 }
                return x == brut ? 0 : (x.utf16.lexicographicallyPrecedes(brut.utf16) ? -1 : 1)
            }()
            return op == "gte" ? compare >= 0 : op == "lt" ? compare < 0 : compare <= 0
        case "ilike":
            // « %mot% » : le mot se retrouve dans la valeur, sans tenir compte des majuscules.
            let valeur = (v?.chaineJS ?? "").lowercased(), motif = brut.lowercased()
            if motif.hasPrefix("%") && motif.hasSuffix("%") && motif.count >= 2 { return valeur.contains(motif.dropFirst().dropLast()) }
            return valeur == motif
        default: return true
        }
    }

    /// Les lignes d'un compte, dans la forme que note le banc de l'appli web (`etatServeur`).
    func etat(_ utilisateur: String) -> JSONValeur {
        func lignes(_ table: String, _ cle: String) -> JSONValeur {
            .liste((tables[table] ?? []).filter { $0["utilisateur"] == .texte(utilisateur) }
                .sorted { ($0[cle]?.texte ?? "").utf16.lexicographicallyPrecedes(($1[cle]?.texte ?? "").utf16) }
                .map { ["cle": $0[cle] ?? .nul, "donnees": $0["donnees"] ?? .nul, "maj": $0["maj"] ?? .nul] })
        }
        let profil = (tables["profil"] ?? []).first { $0["utilisateur"] == .texte(utilisateur) }
        var o: [String: JSONValeur] = ["profil": profil.map { ["donnees": $0["donnees"] ?? .nul, "maj": $0["maj"] ?? .nul] } ?? .nul, "journees": lignes("journees", "jour")]
        for t in ["programmes_musculation", "seances_musculation", "exercices_perso_musculation"] { o[t] = lignes(t, "id") }
        return .objet(o)
    }
}

extension FauxSupabase {
    /// Ce que répond l'IA de démonstration : l'analyse d'un bol de riz au poulet ; au choix des entrées de la base, « aucune
    /// ne convient » (les aliments sont créés avec leur estimation).
    static func reponseIADemo(_ demande: JSONValeur) -> JSONValeur {
        let texte = demande["parts"]?.liste?.first?["text"]?.texte ?? ""
        func candidats(_ t: String) -> JSONValeur {
            var o: JSONValeur = ["candidates": [["content": ["parts": [["text": .texte(t)]]]]]]
            o["pro"] = false
            o["restant"] = 2
            return o
        }
        // Les analyses en texte (période, journée, idées de repas).
        switch demande["tache"]?.texte {
        case "periode"?:
            return candidats("Ton suivi est régulier : 6 jours renseignés sur 7, avec 4 jours à ± 10 % de l'objectif. La baisse de 0,4 kg est cohérente avec ton déficit moyen de 140 kcal par jour (−0,1 kg prévu par semaine). Deux conseils : garde tes protéines au-dessus de 1,8 g par kg, et ajoute une séance de 45 minutes pour atteindre 150 minutes d'activité par semaine.")
        case "journee"?:
            return candidats("Journée bien tenue : 1 980 kcal sur 2 150, avec 138 g de protéines sur 140. Il te reste 170 kcal et surtout de l'eau à boire (1,2 L sur 2,6 L). Un yaourt grec ce soir et deux verres d'eau suffiront.")
        case "programme"?:
            let exo: (String, Int, Int, Double?, String) -> JSONValeur = { id, series, reps, poids, plage in
                .objet(["exerciceId": .texte(id), "series": .nombre(Double(series)), "reps": .nombre(Double(reps)), "poids": poids.map { .nombre($0) } ?? .nul, "plage": .texte(plage)])
            }
            let reponse: JSONValeur = .objet([
                "explication": ["Trois séances par semaine : une répartition Haut / Bas tient dans ton emploi du temps.", "Tes pectoraux sont en priorité : plus de séries, en début de séance.", "Le volume reste sous le plafond de chaque muscle."],
                "programmes": [
                    .objet(["nom": "Haut du corps", "exercices": [exo("e265", 4, 6, 60, "6-8"), exo("e1", 3, 8, nil, "8-12"), exo("sw-tirage-vertical-a-la-poulie", 3, 10, 45, "10-12"), exo("e82", 3, 12, nil, "12-15")]]),
                    .objet(["nom": "Bas du corps", "exercices": [exo("e29", 4, 6, 80, "6-8"), exo("e39", 3, 10, 50, "10-12"), exo("e20", 3, 12, nil, "12-15")]]),
                ],
            ])
            return candidats(reponse.json)
        case "recettes"?:
            return candidats("1. Skyr aux fruits rouges et amandes — 5 min : 200 g de skyr, 80 g de fruits rouges, 15 g d'amandes. Environ 230 kcal, 24 g de protéines.\n2. Omelette aux légumes — 10 min : 3 œufs, poivron, oignon, une cuillère d'huile d'olive. Environ 360 kcal, 22 g de protéines.")
        default: break
        }
        if texte.hasPrefix("Pour chaque aliment reconnu") {
            let n = texte.components(separatedBy: "Aliment ").count - 1
            let choix = (1...Swift.max(1, n)).map { JSONValeur.objet(["aliment": .nombre(Double($0)), "entree": 0]) }
            return candidats(JSONValeur.objet(["choix": .liste(choix)]).json)
        }
        let analyse: JSONValeur = ["type": "recette", "nom": "Bol de riz au poulet curry", "echelle": "bol ~14 cm", "aliments": [
            ["name": "Riz basmati cuit", "unites": .nul, "volume_ml": 280, "densite": 0.8, "grams": 224, "marge": 25, "kcal100": 130, "p100": 2.7, "c100": 28, "f100": 0.3],
            ["name": "Poulet grillé", "unites": 1, "poids_unite": 150, "grams": 150, "marge": 15, "kcal100": 165, "p100": 31, "c100": 0, "f100": 3.6],
            ["name": "Sauce curry", "grams": 80, "marge": 30, "kcal100": 110, "p100": 2, "c100": 8, "f100": 8],
            ["name": "Huile d'olive", "grams": 10, "marge": 40, "kcal100": 884, "p100": 0, "c100": 0, "f100": 100]]]
        return candidats(analyse.json)
    }
}
#endif
