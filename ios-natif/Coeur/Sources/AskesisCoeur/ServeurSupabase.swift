import Foundation

/// Le serveur d'Askēsis (les tables du compte), tel que la synchronisation le demande.
///
/// Mêmes demandes que l'appli web : lecture par pages de 1 000 lignes dans l'ordre de la clé (le serveur n'en rend
/// pas plus par demande, sans le dire), chaque page reprenant après la dernière clé de la précédente ; lecture des
/// journées par « ce qui a changé OU ces journées-là » ; envoi par lots qui remplacent la ligne de même clé.
public struct ServeurSupabase: ServeurSynchro {
    public static let page = 1000

    public let base: URL
    /// La clé publique du projet (celle de l'appli web : elle ne donne accès à rien sans un compte).
    public let cle: String
    public let utilisateur: String
    public let transport: any Transport
    /// Le jeton d'accès du compte. `refuse` : celui que le serveur vient de refuser, s'il y en a un — il en faut un
    /// autre (le compte en demande un neuf, ou rend celui qu'une autre demande vient d'obtenir).
    public let jeton: @Sendable (_ refuse: String?) async throws -> String

    public init(base: URL, cle: String, utilisateur: String, transport: any Transport, jeton: @escaping @Sendable (_ refuse: String?) async throws -> String) {
        self.base = base
        self.cle = cle
        self.utilisateur = utilisateur
        self.transport = transport
        self.jeton = jeton
    }

    // MARK: Ce que demande la synchronisation

    public func lireProfil() async throws -> Ligne? {
        let r = try await demander("GET", "/rest/v1/profil", [("select", "donnees,maj"), ("utilisateur", "eq." + utilisateur)])
        guard let lignes = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible("profil") }
        guard let l = lignes.first else { return nil }
        return Ligne(cle: utilisateur, donnees: l["donnees"] ?? .nul, maj: l["maj"]?.nombreOuZero ?? 0)
    }

    public func ecrireProfil(_ donnees: JSONValeur, maj: Double) async throws {
        try await ecrire("profil", conflit: ["utilisateur"], [["utilisateur": .texte(utilisateur), "donnees": donnees, "maj": .nombre(maj)]])
    }

    public func lireJournees(apres: Double?, jours: [String]) async throws -> [Ligne] {
        var filtres = [("utilisateur", "eq." + utilisateur)]
        if let a = apres {
            let depuis = "maj.gt." + JSONValeur.texteJS(a)
            if jours.isEmpty { filtres.append(("maj", "gt." + JSONValeur.texteJS(a))) } else { filtres.append(("or", "(" + depuis + ",jour.in.(" + jours.joined(separator: ",") + "))")) }
        }
        return try await lire("journees", cle: "jour", filtres)
    }

    public func ecrireJournees(_ lignes: [Ligne]) async throws {
        try await ecrire("journees", conflit: ["utilisateur", "jour"], lignes.map { ["utilisateur": .texte(utilisateur), "jour": .texte($0.cle), "donnees": $0.donnees, "maj": .nombre($0.maj)] })
    }

    public func lireCollection(_ table: String, apres: Double?) async throws -> [Ligne] {
        var filtres = [("utilisateur", "eq." + utilisateur)]
        if let a = apres { filtres.append(("maj", "gt." + JSONValeur.texteJS(a))) }
        return try await lire(table, cle: "id", filtres)
    }

    public func ecrireCollection(_ table: String, _ lignes: [Ligne]) async throws {
        try await ecrire(table, conflit: ["utilisateur", "id"], lignes.map { ["utilisateur": .texte(utilisateur), "id": .texte($0.cle), "donnees": $0.donnees, "maj": .nombre($0.maj)] })
    }

    // MARK: La bibliothèque d'exercices

    /// Les corrections de l'administration : la table entière, comme l'appli web la demande.
    public func lireCorrectionsBibliotheque() async throws -> [JSONValeur]? {
        let r = try await demander("GET", "/rest/v1/exercices_base_overrides", [("select", "id,donnees,maj")])
        guard let lignes = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible("exercices_base_overrides") }
        return lignes
    }

    /// Les exercices créés par les autres comptes : la table lue sans filtre de compte (le serveur l'autorise en
    /// lecture à tout compte valide), dont on retire les siens et ceux qui ont été supprimés.
    public func lireExercicesDesAutres() async throws -> [JSONValeur]? {
        let r = try await demander("GET", "/rest/v1/exercices_perso_musculation", [("select", "id,utilisateur,donnees")])
        guard let lignes = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible("exercices_perso_musculation") }
        return Bibliotheque.communaute(lignes, moi: utilisateur)
    }

    // MARK: La recherche d'aliments

    /// Les colonnes d'une table d'aliments : celles de sa première ligne, dans l'ordre. `nil` : la table est vide.
    public func colonnes(_ table: String) async throws -> [String]? {
        let r = try await demander("GET", "/rest/v1/" + table, [("select", "*"), ("limit", "1")])
        guard let lignes = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible(table) }
        if lignes.isEmpty { return nil }
        return JSONValeur.clesDuPremierObjet(donnees: r.corps) ?? []
    }

    /// Les lignes d'une table où chaque mot se retrouve dans la colonne, dans n'importe quel ordre (30 au plus) :
    /// « poulet blanc » trouve « Poulet, blanc, cru ».
    public func chercher(_ table: String, colonne: String, mots: [String]) async throws -> [JSONValeur] {
        let r = try await demander("GET", "/rest/v1/" + table, [("select", "*"), ("limit", "30")] + mots.map { (colonne, "ilike.%" + $0 + "%") })
        guard let lignes = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible(table) }
        return lignes
    }

    /// Les lignes d'une table où une colonne vaut exactement une valeur (un code-barres), avec un délai : au magasin,
    /// une table qui ne répond pas ne doit pas faire attendre.
    public func lignes(_ table: String, colonnes: String, ou colonne: String, vaut valeur: String, limite: Int, delai: Double? = nil) async throws -> [JSONValeur] {
        let r = try await demander("GET", "/rest/v1/" + table, [("select", colonnes), (colonne, "eq." + valeur), ("limit", String(limite))], delai: delai)
        guard let lignes = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible(table) }
        return lignes
    }

    /// Appelle une fonction du serveur et rend sa réponse.
    public func appeler(_ fonction: String, _ arguments: JSONValeur) async throws -> JSONValeur {
        let r = try await demander("POST", "/rest/v1/rpc/" + fonction, [], corps: Data(arguments.json.utf8))
        return (try? JSONValeur(donnees: r.corps)) ?? .nul
    }

    // MARK: Le nom d'utilisateur

    /// Le nom d'utilisateur du compte et s'il partage ses séances (`chargerMonPseudo`) ; `nil` s'il n'en a pas encore.
    public func lirePseudo() async throws -> (pseudo: String, partageSeances: Bool)? {
        let r = try await demander("GET", "/rest/v1/pseudos", [("select", "pseudo,partage_seances"), ("utilisateur", "eq." + utilisateur)])
        guard let lignes = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible("pseudos") }
        guard let l = lignes.first, let pseudo = l["pseudo"]?.texte else { return nil }
        return (pseudo, l["partage_seances"] != .bool(false))
    }

    /// Enregistre le nom d'utilisateur du compte (celui qui existe est remplacé). Le serveur refuse un nom pris (ou
    /// presque identique, à un point ou tiret bas près) ou interdit.
    public func ecrirePseudo(_ pseudo: String, partageSeances: Bool) async throws {
        let ligne: JSONValeur = ["utilisateur": .texte(utilisateur), "pseudo": .texte(pseudo), "partage_seances": .bool(partageSeances)]
        _ = try await demander("POST", "/rest/v1/pseudos", [("on_conflict", "utilisateur")], corps: Data(ligne.json.utf8), plus: ["Prefer": "resolution=merge-duplicates"])
    }

    // MARK: Les recettes du compte

    /// Les recettes du compte (`chargerRecettesPerso`) : chacune est ce que le serveur garde (`donnees`), avec son `id`.
    public func lireRecettes() async throws -> [JSONValeur] {
        let r = try await demander("GET", "/rest/v1/recettes_perso", [("select", "id,donnees"), ("utilisateur", "eq." + utilisateur)])
        guard let lignes = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible("recettes_perso") }
        return lignes.compactMap { l in
            guard var o = l["donnees"]?.objet, l["donnees"]?.estVraiJS == true else { return nil }
            o["id"] = l["id"] ?? .nul
            return .objet(o)
        }
    }

    /// Les recettes que l'administration a rendues accessibles à tous (`chargerRecettesPartagees`), sans les siennes ;
    /// chacune porte `partageePar` (le compte qui l'a créée).
    public func lireRecettesPartagees() async throws -> [JSONValeur] {
        let r = try await demander("GET", "/rest/v1/recettes_perso", [("select", "id,utilisateur,donnees"), ("donnees->>partagee", "eq.true")])
        guard let lignes = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible("recettes_perso") }
        return lignes.compactMap { l in
            guard var o = l["donnees"]?.objet, MathJS.vrai(l["donnees"]?["partagee"]), l["utilisateur"]?.texte != utilisateur else { return nil }
            o["id"] = l["id"] ?? .nul
            o["partageePar"] = l["utilisateur"] ?? .nul
            return .objet(o)
        }
    }

    /// Enregistre une recette du compte (celle de même `id` est remplacée).
    public func ecrireRecette(_ recette: JSONValeur, maj: Double) async throws {
        let ligne: JSONValeur = ["utilisateur": .texte(utilisateur), "id": recette["id"] ?? .nul, "donnees": recette, "maj": .nombre(maj)]
        _ = try await demander("POST", "/rest/v1/recettes_perso", [("on_conflict", "utilisateur,id")], corps: Data(ligne.json.utf8), plus: ["Prefer": "resolution=merge-duplicates"])
    }

    public func supprimerRecette(id: String) async throws {
        _ = try await demander("DELETE", "/rest/v1/recettes_perso", [("utilisateur", "eq." + utilisateur), ("id", "eq." + id)])
    }

    // MARK: Supprimer le compte

    /// Le stockage des photos de progression : un dossier par compte, nommé d'après son identifiant.
    public static let stockagePhotos = "photos-progression"

    /// Les chemins des photos du compte (1 000 au plus, comme l'appli web).
    public func listerPhotos() async throws -> [String] {
        let corps: JSONValeur = ["limit": 1000, "offset": 0, "sortBy": ["column": "name", "order": "asc"], "prefix": .texte(utilisateur)]
        let r = try await demander("POST", "/storage/v1/object/list/" + Self.stockagePhotos, [], corps: Data(corps.json.utf8))
        return ((try? JSONValeur(donnees: r.corps))?.liste ?? []).compactMap { $0["name"]?.texte }.map { utilisateur + "/" + $0 }
    }

    public func supprimerPhotos(_ chemins: [String]) async throws {
        let corps: JSONValeur = ["prefixes": .liste(chemins.map { .texte($0) })]
        _ = try await demander("DELETE", "/storage/v1/object/" + Self.stockagePhotos, [], corps: Data(corps.json.utf8))
    }

    /// Efface pour de bon les données du compte, puis le compte (fonction `supprimer_mon_compte` du serveur). Le serveur
    /// refuse tant qu'un abonnement payé sur le site est en cours (`abonnement_actif`).
    public func supprimerLeCompte() async throws {
        _ = try await appeler("supprimer_mon_compte", [:])
    }

    // MARK: Les demandes

    /// Toutes les lignes d'une lecture, par pages : chacune reprend après la dernière clé de la précédente (une ligne
    /// ajoutée entre deux pages ne décale rien). Une page qui reprend la précédente au lieu de la suivre (un
    /// intermédiaire qui ressert la même réponse…) arrête la lecture par une erreur : elle ne tourne jamais en rond.
    private func lire(_ table: String, cle: String, _ filtres: [(String, String)]) async throws -> [Ligne] {
        var lignes: [Ligne] = []
        var apres: String?
        while true {
            var parametres = [("select", cle + ",donnees,maj")] + filtres + [("order", cle + ".asc"), ("limit", String(Self.page))]
            if let a = apres { parametres.append((cle, "gt." + a)) }
            let r = try await demander("GET", "/rest/v1/" + table, parametres)
            guard let page = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible(table) }
            if let a = apres, page.contains(where: { $0[cle]?.texte == a }) { throw ErreurServeur.illisible(table + " : la page suivante reprend la précédente") }
            for l in page {
                // Une clé qui n'est pas du texte ne désigne rien : la ligne est ignorée, comme une ligne illisible.
                guard let c = l[cle]?.texte else { continue }
                lignes.append(Ligne(cle: c, donnees: l["donnees"] ?? .nul, maj: l["maj"]?.nombreOuZero ?? 0))
            }
            guard page.count >= Self.page, let derniere = page.last?[cle]?.texte else { return lignes }
            apres = derniere
        }
    }

    /// Envoie des lignes : celle qui existe déjà sous la même clé est remplacée. La demande est celle de l'appli web,
    /// au paramètre près : les colonnes envoyées sont nommées (`columns`), le serveur ne rend pas les lignes.
    private func ecrire(_ table: String, conflit: [String], _ lignes: [JSONValeur]) async throws {
        if lignes.isEmpty { return }
        let colonnes = (conflit + ["donnees", "maj"]).map { "\"" + $0 + "\"" }.joined(separator: ",")
        _ = try await demander("POST", "/rest/v1/" + table, [("on_conflict", conflit.joined(separator: ",")), ("columns", colonnes)],
                               corps: Data(JSONValeur.liste(lignes).json.utf8), plus: ["Prefer": "resolution=merge-duplicates"])
    }

    /// Une demande avec le jeton du compte. Jeton refusé (périmé entre-temps) : un autre est demandé, une seule fois.
    private func demander(_ methode: String, _ chemin: String, _ parametres: [(String, String)], corps: Data? = nil, plus: [String: String] = [:], delai: Double? = nil) async throws -> Reponse {
        let url = try Adresse.url(base, chemin, parametres)
        var refuse: String?
        while true {
            let acces = try await jeton(refuse)
            var entetes = ["apikey": cle, "Authorization": "Bearer " + acces, "Accept": "application/json"]
            if corps != nil { entetes["Content-Type"] = "application/json" }
            for (nom, valeur) in plus { entetes[nom] = valeur }
            let r = try await transport.envoyer(Demande(methode: methode, url: url, entetes: entetes, corps: corps, delai: delai))
            if r.statut == 401 && refuse == nil {
                refuse = acces
                continue
            }
            guard (200..<300).contains(r.statut) else { throw ErreurServeur.deReponse(r) }
            return r
        }
    }
}
