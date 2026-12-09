import XCTest
@testable import AskesisCoeur

/// Les demandes du client sont celles que l'appli web envoie au vrai serveur.
///
/// `Vecteurs/demandes.json` est le relevé des demandes de l'appli web (Tests/generer-demandes.js : la vraie
/// bibliothèque du serveur, face au faux serveur de ses propres tests). Pour chacune, le client Swift fait la même
/// opération et doit envoyer la même chose : même adresse, mêmes paramètres dans le même ordre, mêmes en-têtes qui
/// comptent, même corps. C'est ce que le serveur de production comprend aujourd'hui.
final class DemandesTests: XCTestCase {
    private static let base = URL(string: "https://serveur.test")!

    private func releve() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "demandes", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    /// Les paramètres d'une demande du relevé : des paires [nom, valeur], dans l'ordre.
    private func parametres(_ d: JSONValeur) -> [[String]] {
        (d["parametres"]?.liste ?? []).map { ($0.liste ?? []).map { $0.texte ?? "" } }
    }

    private func parametre(_ d: JSONValeur, _ nom: String) -> String? {
        parametres(d).first { $0.first == nom }?.last
    }

    /// Une demande du client, dans la forme du relevé.
    private func forme(_ d: Demande) -> (methode: String, chemin: String, parametres: [[String]], entetes: [String: String], corps: JSONValeur?) {
        let c = URLComponents(url: d.url, resolvingAgainstBaseURL: false)
        var entetes: [String: String] = [:]
        for (nom, valeur) in d.entetes { entetes[nom.lowercased()] = valeur }
        return (d.methode, c?.path ?? "", (c?.queryItems ?? []).map { [$0.name, $0.value ?? ""] }, entetes, d.corps.flatMap { try? JSONValeur(donnees: $0) })
    }

    func testLesTablesSontDemandeesCommeLeFaitLAppliWeb() async throws {
        let releve = try releve()
        let utilisateur = try XCTUnwrap(releve["utilisateur"]?.texte)
        // Le nom d'utilisateur et la suppression du compte ont leur propre test (testLesComptesSontCreesCommeLeFaitLAppliWeb).
        let web = (releve["demandes"]?.liste ?? []).filter { ($0["chemin"]?.texte ?? "").hasPrefix("/rest/v1/") && !($0["chemin"]?.texte ?? "").contains("pseudo") && !($0["chemin"]?.texte ?? "").contains("supprimer_mon_compte") && !($0["chemin"]?.texte ?? "").contains("recettes_perso") }
        var vues: [String: Int] = [:]
        var i = 0
        while i < web.count {
            let premiere = web[i]
            let methode = premiere["methode"]?.texte ?? "", chemin = premiere["chemin"]?.texte ?? ""
            let table = String(chemin.dropFirst("/rest/v1/".count))
            let cle = table == "journees" ? "jour" : "id"
            // Une lecture et ses pages suivantes (même table, « clé plus grande que la dernière reçue »).
            var operation = [premiere]
            if methode == "GET" {
                while i + operation.count < web.count {
                    let suite = web[i + operation.count]
                    guard suite["methode"]?.texte == "GET", suite["chemin"]?.texte == chemin, (parametre(suite, cle) ?? "").hasPrefix("gt.") else { break }
                    operation.append(suite)
                }
            }
            let reprises = operation.dropFirst().map { String((parametre($0, cle) ?? "").dropFirst(3)) }

            // Le serveur du test : des pages pleines qui finissent sur la clé que l'appli web a reprise, puis la fin.
            let transport = Enregistreur { d, rang in
                guard d.methode == "GET" else { return Reponse(statut: 201) }
                guard table != "profil", rang <= reprises.count else { return Reponse(statut: 200, corps: Data("[]".utf8)) }
                let lignes: [JSONValeur] = (1...ServeurSupabase.page).map { n in
                    [cle: .texte(n == ServeurSupabase.page ? reprises[rang - 1] : "0000-\(n)"), "donnees": [:], "maj": 1]
                }
                return Reponse(statut: 200, corps: Data(JSONValeur.liste(lignes).json.utf8))
            }
            let serveur = ServeurSupabase(base: Self.base, cle: "CLE", utilisateur: utilisateur, transport: transport) { _ in "JETON" }

            var sorte = methode + " " + table
            if methode == "GET" {
                var apres: Double?
                var jours: [String] = []
                if let depuis = parametre(premiere, "maj") {
                    apres = Double(depuis.dropFirst(3))
                    sorte += " (ce qui a changé)"
                } else if let ou = parametre(premiere, "or") {
                    // (maj.gt.X,jour.in.(a,b))
                    let dedans = ou.dropFirst().dropLast()
                    let coupe = try XCTUnwrap(dedans.range(of: ",jour.in.("))
                    apres = Double(dedans[dedans.startIndex..<coupe.lowerBound].dropFirst("maj.gt.".count))
                    jours = dedans[coupe.upperBound...].dropLast().split(separator: ",").map(String.init)
                    XCTAssertNotNil(apres, ou)
                    XCTAssertFalse(jours.isEmpty, ou)
                    sorte += " (ce qui a changé ou ces journées)"
                }
                if operation.count > 1 { sorte += " (par pages)" }
                // La bibliothèque partagée : les corrections de l'administration, les exercices de tous les comptes.
                if table == "exercices_base_overrides" { _ = try await serveur.lireCorrectionsBibliotheque() }
                else if parametre(premiere, "select") == "id,utilisateur,donnees" {
                    sorte += " (de tous les comptes)"
                    _ = try await serveur.lireExercicesDesAutres()
                }
                else if table == "profil" { _ = try await serveur.lireProfil() }
                else if table == "journees" { _ = try await serveur.lireJournees(apres: apres, jours: jours) }
                else { _ = try await serveur.lireCollection(table, apres: apres) }
            } else {
                let lignes = premiere["corps"]?.liste ?? []
                XCTAssertFalse(lignes.isEmpty, sorte)
                if table == "profil" {
                    try await serveur.ecrireProfil(lignes[0]["donnees"] ?? .nul, maj: lignes[0]["maj"]?.nombre ?? 0)
                } else {
                    let aEnvoyer = lignes.map { Ligne(cle: $0[cle]?.texte ?? "", donnees: $0["donnees"] ?? .nul, maj: $0["maj"]?.nombre ?? 0) }
                    if table == "journees" { try await serveur.ecrireJournees(aEnvoyer) } else { try await serveur.ecrireCollection(table, aEnvoyer) }
                }
            }

            let envoyees = await transport.demandes
            XCTAssertEqual(envoyees.count, operation.count, sorte)
            for (envoyee, attendue) in zip(envoyees, operation) {
                let f = forme(envoyee)
                let ou = "\(sorte) — étape « \(attendue["etape"]?.texte ?? "") »"
                XCTAssertEqual(f.methode, attendue["methode"]?.texte, ou)
                XCTAssertEqual(f.chemin, attendue["chemin"]?.texte, ou)
                XCTAssertEqual(f.parametres, parametres(attendue), ou)
                XCTAssertEqual(f.entetes["apikey"], attendue["entetes"]?["apikey"]?.texte, ou)
                XCTAssertEqual(f.entetes["authorization"], attendue["entetes"]?["authorization"]?.texte, ou)
                XCTAssertEqual(f.entetes["prefer"], attendue["entetes"]?["prefer"]?.texte, ou)
                XCTAssertEqual(f.entetes["content-type"], attendue["entetes"]?["content-type"]?.texte, ou)
                XCTAssertEqual(f.corps?.canonique, attendue["corps"].flatMap { $0 == .nul ? nil : $0.canonique }, ou)
            }
            vues[sorte, default: 0] += 1
            i += operation.count
        }

        // Le relevé couvre bien chaque sorte de demande de la synchronisation.
        for sorte in ["GET profil", "GET journees (par pages)", "GET journees (ce qui a changé)", "GET journees (ce qui a changé ou ces journées)",
                      "GET journees (ce qui a changé ou ces journées) (par pages)", "GET programmes_musculation", "GET seances_musculation (ce qui a changé)",
                      "GET exercices_perso_musculation", "GET exercices_perso_musculation (de tous les comptes)", "GET exercices_base_overrides", "POST profil", "POST journees", "POST programmes_musculation", "POST seances_musculation",
                      "POST exercices_perso_musculation"] {
            XCTAssertGreaterThan(vues[sorte] ?? 0, 0, "aucune demande « \(sorte) » dans le relevé : \(vues.keys.sorted())")
        }
    }

    func testLeCompteEstDemandeCommeLeFaitLAppliWeb() async throws {
        let releve = try releve()
        let email = try XCTUnwrap(releve["email"]?.texte)
        let web = (releve["demandes"]?.liste ?? []).filter { ($0["chemin"]?.texte ?? "").hasPrefix("/auth/v1/") }
        let connexion = try XCTUnwrap(web.first { parametre($0, "grant_type") == "password" })
        let renouvellement = try XCTUnwrap(web.first { parametre($0, "grant_type") == "refresh_token" })
        let deconnexion = try XCTUnwrap(web.first { $0["chemin"]?.texte == "/auth/v1/logout" })
        let jetonWeb = try XCTUnwrap(renouvellement["corps"]?["refresh_token"]?.texte)

        // La session que rend le serveur du test : son jeton de renouvellement est celui que l'appli web a présenté.
        let session: JSONValeur = ["access_token": "JETON", "refresh_token": .texte(jetonWeb), "expires_in": 3600, "user": ["id": "u1", "email": .texte(email)]]
        let transport = Enregistreur { d, _ in d.url.path == "/auth/v1/logout" ? Reponse(statut: 204) : Reponse(statut: 200, corps: Data(session.json.utf8)) }
        let compte = Compte(base: Self.base, cle: "CLE", transport: transport)

        try await compte.connecter(email: email, motDePasse: try XCTUnwrap(connexion["corps"]?["password"]?.texte))
        try await compte.renouveler()
        await compte.deconnecter()

        let envoyees = await transport.demandes.map(forme)
        XCTAssertEqual(envoyees.count, 3)
        for (f, attendue) in zip(envoyees, [connexion, renouvellement, deconnexion]) {
            let ou = attendue["chemin"]?.texte ?? ""
            XCTAssertEqual(f.methode, attendue["methode"]?.texte, ou)
            XCTAssertEqual(f.chemin, attendue["chemin"]?.texte, ou)
            XCTAssertEqual(f.entetes["apikey"], attendue["entetes"]?["apikey"]?.texte, ou)
            XCTAssertEqual(f.entetes["authorization"], attendue["entetes"]?["authorization"]?.texte, ou)
            XCTAssertEqual(f.entetes["x-supabase-api-version"], attendue["entetes"]?["x-supabase-api-version"]?.texte, ou)
        }
        // Connexion : mêmes paramètres ; l'adresse et le mot de passe sous les mêmes noms (l'appli web y joint un
        // champ vide pour les captchas, que le serveur n'exige pas).
        XCTAssertEqual(envoyees[0].parametres, [["grant_type", "password"]])
        XCTAssertEqual(envoyees[0].corps, ["email": .texte(email), "password": connexion["corps"]?["password"] ?? .nul])
        XCTAssertEqual(connexion["corps"]?["email"]?.texte, email)
        XCTAssertEqual(Set((connexion["corps"]?.objet ?? [:]).keys), ["email", "password", "gotrue_meta_security"])
        XCTAssertEqual(connexion["corps"]?["gotrue_meta_security"], [:])
        // Renouvellement : la même demande, au caractère près.
        XCTAssertEqual(envoyees[1].parametres, [["grant_type", "refresh_token"]])
        XCTAssertEqual(envoyees[1].corps?.canonique, renouvellement["corps"]?.canonique)
        // Déconnexion : l'appli web ferme la session sur TOUS les appareils du compte (« global ») ; l'app iPhone,
        // sur cet appareil seulement (« local »). C'est voulu : se déconnecter du téléphone ne déconnecte pas le site.
        XCTAssertEqual(parametres(deconnexion), [["scope", "global"]])
        XCTAssertEqual(envoyees[2].parametres, [["scope", "local"]])
    }

    /// Créer un compte, demander un nouveau mot de passe, le changer, lire et écrire son nom d'utilisateur : les
    /// demandes de l'appli web, au caractère près là où le serveur y regarde.
    func testLesComptesSontCreesCommeLeFaitLAppliWeb() async throws {
        let web = (try releve()["demandes"]?.liste ?? [])
        func trouver(_ methode: String, _ chemin: String, etape: String? = nil) throws -> JSONValeur {
            try XCTUnwrap(web.first { $0["methode"]?.texte == methode && $0["chemin"]?.texte == chemin && (etape == nil || $0["etape"]?.texte == etape) }, "\(methode) \(chemin)")
        }
        let dispo = try trouver("POST", "/rest/v1/rpc/pseudo_disponible")
        let creation = try trouver("POST", "/auth/v1/signup")
        let oubli = try trouver("POST", "/auth/v1/recover")
        let changement = try trouver("PUT", "/auth/v1/user")
        let lecture = try trouver("GET", "/rest/v1/pseudos")
        let ecriture = try trouver("POST", "/rest/v1/pseudos", etape: "connexion")
        let autreNom = try trouver("POST", "/rest/v1/pseudos", etape: "nom")
        let photosListe = try trouver("POST", "/storage/v1/object/list/photos-progression")
        let photosRetrait = try trouver("DELETE", "/storage/v1/object/photos-progression")
        let suppression = try trouver("POST", "/rest/v1/rpc/supprimer_mon_compte")

        let session: JSONValeur = ["access_token": "JETON", "refresh_token": "R", "expires_in": 3600, "user": ["id": "u1", "email": "moi@exemple.test"]]
        let transport = Enregistreur { d, _ in
            switch d.url.path {
            case "/auth/v1/token": return Reponse(statut: 200, corps: Data(session.json.utf8))
            case "/auth/v1/signup": return Reponse(statut: 200, corps: Data(#"{"id":"u2","identities":[{}]}"#.utf8))
            case "/rest/v1/rpc/pseudo_disponible": return Reponse(statut: 200, corps: Data("true".utf8))
            case "/storage/v1/object/list/photos-progression": return Reponse(statut: 200, corps: Data(#"[{"name":"avant.jpg"}]"#.utf8))
            default: return Reponse(statut: 200, corps: Data("[]".utf8))
            }
        }
        let compte = Compte(base: Self.base, cle: "CLE", transport: transport)
        let retour = try XCTUnwrap(parametre(creation, "redirect_to"))
        let nom = try XCTUnwrap(dispo["corps"]?["p"]?.texte)
        let donnees = try XCTUnwrap(creation["corps"]?["data"]?["consentement"])

        // Sans compte : le nom est-il libre, créer le compte, demander l'email de réinitialisation.
        let libre = await compte.pseudoDisponible(nom)
        XCTAssertEqual(libre, true)
        let suite = try await compte.creerCompte(email: creation["corps"]?["email"]?.texte ?? "", motDePasse: creation["corps"]?["password"]?.texte ?? "", consentement: donnees, retour: retour)
        XCTAssertEqual(suite, .aConfirmer)
        try await compte.motDePasseOublie(email: oubli["corps"]?["email"]?.texte ?? "", retour: try XCTUnwrap(parametre(oubli, "redirect_to")))
        // Connecté : changer le mot de passe, lire et écrire le nom.
        try await compte.connecter(email: "moi@exemple.test", motDePasse: "x")
        try await compte.changerMotDePasse(changement["corps"]?["password"]?.texte ?? "")
        let serveur = ServeurSupabase(base: Self.base, cle: "CLE", utilisateur: try XCTUnwrap(lecture["parametres"]?.liste?.last?.liste?.last?.texte).replacingOccurrences(of: "eq.", with: ""), transport: transport) { _ in "JETON" }
        _ = try await serveur.lirePseudo()
        try await serveur.ecrirePseudo(ecriture["corps"]?["pseudo"]?.texte ?? "", partageSeances: ecriture["corps"]?["partage_seances"] != .bool(false))
        try await serveur.ecrirePseudo(autreNom["corps"]?["pseudo"]?.texte ?? "", partageSeances: true)
        // Supprimer le compte : les photos du compte sont listées puis retirées, puis la fonction du serveur s'exécute.
        let photos = try await serveur.listerPhotos()
        XCTAssertEqual(photos.map { $0 as String }, (photosRetrait["corps"]?["prefixes"]?.liste ?? []).compactMap(\.texte))
        try await serveur.supprimerPhotos(photos)
        try await serveur.supprimerLeCompte()

        let envoyees = await transport.demandes.map(forme).filter { $0.chemin != "/auth/v1/token" }
        let attendues = [dispo, creation, oubli, changement, lecture, ecriture, autreNom, photosListe, photosRetrait, suppression]
        XCTAssertEqual(envoyees.count, attendues.count)
        for (f, attendue) in zip(envoyees, attendues) {
            let ou = (attendue["methode"]?.texte ?? "") + " " + (attendue["chemin"]?.texte ?? "")
            XCTAssertEqual(f.methode, attendue["methode"]?.texte, ou)
            XCTAssertEqual(f.chemin, attendue["chemin"]?.texte, ou)
            XCTAssertEqual(f.parametres, parametres(attendue), ou)
            XCTAssertEqual(f.entetes["apikey"], attendue["entetes"]?["apikey"]?.texte, ou)
            XCTAssertEqual(f.entetes["authorization"], attendue["entetes"]?["authorization"]?.texte, ou)
            XCTAssertEqual(f.entetes["prefer"], attendue["entetes"]?["prefer"]?.texte, ou)
            XCTAssertEqual(f.entetes["x-supabase-api-version"], attendue["entetes"]?["x-supabase-api-version"]?.texte, ou)
            // Le corps : l'appli web y joint des champs vides pour les captchas et le lien « PKCE », que le serveur
            // n'exige pas ; tout le reste est identique.
            var attenduCorps = attendue["corps"]
            if var o = attenduCorps?.objet, attendue["chemin"]?.texte?.hasPrefix("/auth/v1/") == true {
                for cle in ["gotrue_meta_security", "code_challenge", "code_challenge_method"] { o[cle] = nil }
                attenduCorps = .objet(o)
            }
            XCTAssertEqual(f.corps?.canonique, attenduCorps.flatMap { $0 == .nul ? nil : $0.canonique }, ou)
        }
    }

    /// Les recettes du compte : lire les siennes et celles que l'administration a partagées, enregistrer, supprimer.
    func testLesRecettesSontDemandeesCommeLeFaitLAppliWeb() async throws {
        let web = (try releve()["demandes"]?.liste ?? []).filter { $0["chemin"]?.texte == "/rest/v1/recettes_perso" }
        func trouver(_ methode: String, select: String? = nil) throws -> JSONValeur {
            try XCTUnwrap(web.first { $0["methode"]?.texte == methode && (select == nil || parametre($0, "select") == select) }, "\(methode) \(select ?? "")")
        }
        let siennes = try trouver("GET", select: "id,donnees")
        let partagees = try trouver("GET", select: "id,utilisateur,donnees")
        let ecriture = try trouver("POST")
        let suppression = try trouver("DELETE")
        let utilisateur = try XCTUnwrap(releve()["utilisateur"]?.texte)
        let recette = try XCTUnwrap(ecriture["corps"]?["donnees"])
        let transport = Enregistreur { _, _ in Reponse(statut: 200, corps: Data("[]".utf8)) }
        let serveur = ServeurSupabase(base: Self.base, cle: "CLE", utilisateur: utilisateur, transport: transport) { _ in "JETON" }
        _ = try await serveur.lireRecettes()
        _ = try await serveur.lireRecettesPartagees()
        try await serveur.ecrireRecette(recette, maj: ecriture["corps"]?["maj"]?.nombre ?? 0)
        try await serveur.supprimerRecette(id: try XCTUnwrap(recette["id"]?.texte))

        let envoyees = await transport.demandes.map(forme)
        let attendues = [siennes, partagees, ecriture, suppression]
        XCTAssertEqual(envoyees.count, attendues.count)
        for (f, attendue) in zip(envoyees, attendues) {
            let ou = (attendue["methode"]?.texte ?? "") + " " + (attendue["chemin"]?.texte ?? "")
            XCTAssertEqual(f.methode, attendue["methode"]?.texte, ou)
            XCTAssertEqual(f.chemin, attendue["chemin"]?.texte, ou)
            XCTAssertEqual(f.parametres, parametres(attendue), ou)
            XCTAssertEqual(f.entetes["apikey"], attendue["entetes"]?["apikey"]?.texte, ou)
            XCTAssertEqual(f.entetes["authorization"], attendue["entetes"]?["authorization"]?.texte, ou)
            XCTAssertEqual(f.entetes["prefer"], attendue["entetes"]?["prefer"]?.texte, ou)
            XCTAssertEqual(f.corps?.canonique, attendue["corps"].flatMap { $0 == .nul ? nil : $0.canonique }, ou)
        }
    }
}
