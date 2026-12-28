import Foundation

#if DEBUG
/// L'app sur un compte de démonstration, sans réseau ni vrai compte : c'est ce que la chaîne de compilation lance
/// pour photographier les écrans. Le jour est fixé (mardi 8 décembre 2026) : les captures sont les mêmes d'une fois
/// sur l'autre. N'existe pas dans l'app distribuée.
public enum Demonstration {
    public static let email = "demo@askesis.app"
    public static let motDePasse = "demonstration"
    public static let aujourdHui = "2026-12-08"
    static let utilisateur = "demo-0000-4000-8000-000000000000"

    static func aliment(_ nom: String, _ grammes: Double, _ kcal100: Double, _ p: Double, _ c: Double, _ f: Double, unite: String = "g") -> JSONValeur {
        var s = Repas.Saisie()
        s.nom = nom
        s.quantite = JSONValeur.texteJS(grammes)
        s.unite = unite
        s.kcal100 = JSONValeur.texteJS(kcal100)
        s.proteines100 = JSONValeur.texteJS(p)
        s.glucides100 = JSONValeur.texteJS(c)
        s.lipides100 = JSONValeur.texteJS(f)
        return Repas.alimentManuel(s) ?? .nul
    }

    /// Les journées du compte : trois semaines de repas, des pesées qui descendent doucement, des pas.
    static func journees() -> [String: JSONValeur] {
        let matin = [aliment("Skyr nature", 150, 64, 11, 4, 0.2), aliment("Flocons d'avoine", 60, 370, 13.5, 59, 7), aliment("Banane", 120, 89, 1.1, 20, 0.3)]
        let midi = [aliment("Riz basmati cuit", 180, 130, 2.7, 28, 0.3), aliment("Blanc de poulet", 160, 110, 23, 0, 1.8), aliment("Huile d'olive", 10, 884, 0, 0, 100)]
        let gouter = [aliment("Amandes", 25, 579, 21, 9, 50)]
        let soir = [aliment("Pâtes complètes cuites", 220, 124, 5, 25, 0.9), aliment("Saumon", 130, 208, 20, 0, 13), aliment("Courgettes", 200, 17, 1.2, 3.1, 0.3)]
        var j: [String: JSONValeur] = [:]
        for k in 0...21 {
            let jour = Jours.decaler(aujourdHui, -k)
            var o: [String: JSONValeur] = ["goal": .nul, "steps": .nombre(Double(6200 + (k * 977) % 5200)), "workouts": [], "maj": .nombre(Double(1_796_000_000_000 - k * 86_400_000))]
            // Aujourd'hui, la journée est en cours : le dîner n'est pas encore noté.
            o["meals"] = ["breakfast": .liste(matin), "lunch": .liste(k % 5 == 3 ? Array(midi.prefix(2)) : midi), "snack": .liste(k % 2 == 0 ? gouter : []), "dinner": .liste(k == 0 ? [] : soir)]
            o["weight"] = k % 3 == 0 ? .nombre(MathJS.arrondi((74.1 + Double(k) * 0.05) * 10) / 10) : .nul
            if k == 21 { o["goal"] = "seche" }
            if let sport = cardio[k] { o["workouts"] = [sport] }
            j[jour] = .objet(o)
        }
        return j
    }

    /// Les mesures du compte : la balance donne la masse grasse et le muscle une fois par semaine (ils descendent et
    /// montent doucement), le mètre ruban sort toutes les trois semaines.
    static func mesures() -> [String: JSONValeur] {
        var m: [String: JSONValeur] = [:]
        for (rang, k) in [21, 15, 9, 3].enumerated() {
            var jour: [String: JSONValeur] = ["poids": .nombre(MathJS.arrondi((74.1 + Double(k) * 0.05) * 10) / 10), "grassePct": .nombre(18.9 - Double(rang) * 0.3),
                                              "muscleKg": .nombre(57.2 + Double(rang) * 0.2)]
            if k == 21 { jour["tailleCm"] = 86; jour["poitrineCm"] = 101; jour["brasCm"] = 35.5 }
            if k == 3 { jour["tailleCm"] = 84.5; jour["poitrineCm"] = 101.5; jour["brasCm"] = 36 }
            m[Jours.decaler(aujourdHui, -k)] = .objet(jour)
        }
        return m
    }

    /// Les séances cardio du compte, par nombre de jours avant aujourd'hui : une natation ce matin, une course hier,
    /// puis du vélo, du rameur, de la marche et du HIIT sur les trois semaines d'avant.
    private static let cardio: [Int: JSONValeur] = [
        0: ["type": "natation", "time": 40, "intensite": 1, "distance": 1.5],
        1: ["type": "course", "time": 45, "intensite": 2, "distance": 8.2, "note": "Sortie longue"],
        3: ["type": "cyclisme", "time": 75, "intensite": 1, "distance": 32.5],
        5: ["type": "hiit", "time": 20, "intensite": 3],
        8: ["type": "course", "time": 30, "intensite": 3, "distance": 5.6, "note": "Fractionné"],
        10: ["type": "marche_rapide", "time": 60, "intensite": 1, "distance": 5.5],
        12: ["type": "rameur", "time": 25, "intensite": 2, "distance": 5],
        15: ["type": "course", "time": 52, "intensite": 2, "distance": 10],
        17: ["type": "foot", "time": 90, "intensite": 2],
        20: ["type": "cyclisme", "time": 60, "intensite": 1, "distance": 24]
    ]

    /// Deux programmes, et six semaines de séances le mardi, le jeudi et le samedi : aujourd'hui (un mardi), une
    /// séance est prévue. Les charges montent doucement d'une quinzaine à l'autre ; à la dernière séance du haut du
    /// corps, le développé couché a atteint le haut de sa plage sur toutes ses séries : une charge est à proposer.
    static func musculation() -> (programmes: [JSONValeur], seances: [JSONValeur]) {
        /// Un exercice de programme : identifiant dans la bibliothèque, charge du moment, plage visée.
        typealias Exo = (id: String, poids: Double, plage: String)
        let haut: [Exo] = [("e1", 60, "8-12"), ("sw-tirage-vertical-a-la-poulie", 50, "8-12"), ("e39", 35, "6-10"), ("e56", 25, "10-12"), ("e69", 20, "10-15")]
        let jambes: [Exo] = [("e265", 80, "6-10"), ("e82", 140, "8-12"), ("e84", 16, "10-12"), ("e94", 35, "10-15"), ("e108", 60, "12-15")]
        func programme(_ id: String, _ nom: String, _ exos: [Exo]) -> JSONValeur {
            ["id": .texte(id), "nom": .texte(nom), "maj": 1_790_000_000_000,
             "exercices": .liste(exos.map { e in
                 let bas = Series.plage(.texte(e.plage))?.min ?? 10
                 return ["exerciceId": .texte(e.id), "plage": .texte(e.plage), "series": .liste((0..<3).map { _ in ["poids": .nombre(e.poids), "reps": .nombre(bas)] })]
             })]
        }
        let listes = [haut, jambes]
        let programmes = [programme("p-haut", "Haut du corps", haut), programme("p-jambes", "Jambes", jambes)]
        var seances: [JSONValeur] = []
        var hautFait = false
        for k in 1...42 {
            let jour = Jours.decaler(aujourdHui, -k)
            guard let w = Calculs.jourSemaine(jour), [2, 4, 6].contains(w) else { continue }
            let rang = w == 4 ? 1 : 0, p = programmes[rang]
            let debut = (Double(Jours.numero(jour) ?? 0) * 86_400 + 18.5 * 3600) * 1000
            // La dernière séance du haut du corps : le développé couché au haut de sa plage partout.
            let auHaut = rang == 0 && !hautFait
            if rang == 0 { hautFait = true }
            let exercices: [JSONValeur] = listes[rang].enumerated().map { i, e in
                let haut = Series.plage(.texte(e.plage))?.max ?? 12
                let poids = e.poids - (e.poids >= 40 ? 2.5 : 1) * Double(k / 14)
                let reps: [Double] = auHaut && i == 0 ? [haut, haut, haut] : [haut, haut - 1, haut - 2]
                return ["exerciceId": .texte(e.id), "plage": .texte(e.plage), "series": .liste(reps.map { ["poids": .nombre(poids), "reps": .nombre($0), "fait": true, "technique": .nul] })]
            }
            seances.append(["id": .texte("s-\(k)"), "date": .texte(jour), "programmeId": p["id"] ?? .nul, "programmeNom": p["nom"] ?? .nul, "debut": .nombre(debut), "fin": .nombre(debut + 62 * 60_000),
                            "dureeMin": 62, "maj": .nombre(debut), "exercices": .liste(exercices)])
        }
        return (programmes, seances)
    }

    /// Une petite base d'aliments (valeurs pour 100 g), pour la recherche.
    public static let codeBarresDuYaourt = "3033490004743"

    static func base() -> [[String: JSONValeur]] {
        let aliments: [(String, Double, Double, Double, Double, Double?)] = [
            ("Riz basmati, cru", 352, 7.2, 78, 0.9, 1.4), ("Riz complet, cru", 353, 7.5, 72.8, 2.8, 3.5), ("Riz thaï, cru", 348, 7, 77, 0.6, nil), ("Riz au lait", 118, 3.2, 20, 2.6, nil),
            ("Pâtes sèches, crues", 359, 12.5, 71, 1.7, 3), ("Poulet, blanc, cru", 110, 23.3, 0, 1.8, nil), ("Bœuf haché 5 %, cru", 125, 21, 0, 4.5, nil), ("Saumon, cru", 208, 20, 0, 13, nil),
            ("Lentilles vertes, sèches", 332, 25, 48, 1.5, 11), ("Quinoa, cru", 368, 14, 64, 6, 7), ("Œuf, entier, cru", 140, 12.7, 0.3, 9.8, nil), ("Lait demi-écrémé", 46, 3.3, 4.8, 1.5, nil),
            ("Yaourt nature", 61, 4, 5.3, 2.7, nil), ("Fromage blanc 0 %", 48, 8, 4, 0.2, nil), ("Pomme", 54, 0.3, 11.7, 0.2, 2.4), ("Banane", 89, 1.1, 20, 0.3, 2.6),
            ("Avocat", 160, 2, 1.8, 14.7, 6.7), ("Huile d'olive", 884, 0, 0, 100, nil), ("Pain complet", 247, 9, 41, 3.4, 6.8), ("Amandes", 579, 21, 9, 50, 12.5)
        ]
        return aliments.enumerated().map { rang, a in
            var l: [String: JSONValeur] = ["id": .nombre(Double(rang + 1)), "nom": .texte(a.0), "kcal": .nombre(a.1), "proteines": .nombre(a.2), "glucides": .nombre(a.3), "lipides": .nombre(a.4),
                                           "recherche": .texte(Calculs.normaliserRecherche(.texte(a.0))), "source": "ciqual"]
            if let fibres = a.5 { l["fibres"] = .nombre(fibres) }
            // Un produit de la base porte un code-barres : de quoi montrer l'écran du code-barres.
            l["code_barre"] = a.0 == "Yaourt nature" ? .texte(codeBarresDuYaourt) : .nul
            return l
        }
    }

    /// Le serveur de démonstration, rempli. `accord` : le compte a accepté les conditions ; `vie` : un autre compte que celui de tous les
    /// jours (`vie(_:)`).
    static func serveur(accord: Bool = true, femme: Bool = false, vie: Vie? = nil) async -> FauxSupabase {
        let faux = FauxSupabase()
        await faux.ajouterCompte(email, motDePasse, id: utilisateur, accord: accord)
        await faux.poser("profil", [["utilisateur": .texte(utilisateur), "donnees": ["height": 178, "age": 29, "gender": femme ? "f" : "m", "weight": 75, "pasHabituels": 8000, "onboarding": "2026-11-01T09:00:00.000Z", "poidsVise": 72, "accordIA": "2026-11-12T09:30:00.000Z", "mesures": .objet(mesures()), "maj": 1_790_000_000_000], "maj": 1_790_000_000_000]])
        if let vie { await faux.poser("profil", [["utilisateur": .texte(utilisateur), "donnees": .objet(vie.profil), "maj": 1]]) }
        await faux.poser("journees", (vie?.journees ?? journees()).map { ["utilisateur": .texte(utilisateur), "jour": .texte($0.key), "donnees": $0.value, "maj": $0.value["maj"] ?? 1] })
        await faux.poser("pseudos", [["utilisateur": .texte(utilisateur), "pseudo": "alex.fit", "partage_seances": true]])
        await faux.poser("profils", [["utilisateur": .texte(utilisateur), "bio": "Objectif 100 kg au développé. Salle le soir, haltères le week-end.", "avatar": .nul]])
        await faux.poser("recettes_perso", [["utilisateur": .texte(utilisateur), "id": "demo-porridge", "maj": 1, "donnees": ["id": "demo-porridge", "nom": "Porridge protéiné", "portions": 2, "ingredients": [
            ["nom": "Flocons d'avoine", "grammes": 80, "kcal100": 370, "p100": 13, "c100": 60, "f100": 7],
            ["nom": "Lait demi-écrémé", "grammes": 300, "kcal100": 46, "p100": 3.2, "c100": 4.8, "f100": 1.5],
            ["nom": "Whey vanille", "grammes": 30, "kcal100": 380, "p100": 78, "c100": 6, "f100": 5],
        ]]]])
        await faux.poserPhotos(["\(utilisateur)/2026-09-08_ab0.jpg", "\(utilisateur)/2026-10-06_cd0.jpg", "\(utilisateur)/2026-11-10_ef0.jpg", "\(utilisateur)/2026-12-01_gh0.jpg"])
        await faux.poser("aliments_base", base())
        // Les gymbros de la démonstration : un ami qui s'entraîne, un autre, une demande à accepter.
        await faux.repondre("gymbro_mes_liens", [["pseudo": "lea.muscu", "sens": "envoyee", "statut": "acceptee"], ["pseudo": "tom_fit", "sens": "recue", "statut": "acceptee"],
                                                  ["pseudo": "sam.run", "sens": "recue", "statut": "attente"]])
        await faux.repondre("gymbro_profils", [["pseudo": "lea.muscu", "bio": "Pompes et pâtes. Objectif : 100 kg au développé.", "avatar": .nul, "membre_depuis": "2026-03-04T10:00:00Z"],
                                                ["pseudo": "tom_fit", "bio": "", "avatar": .nul, "membre_depuis": "2026-05-12T10:00:00Z"]])
        await faux.repondre("gymbro_saisons", [["pseudo": "lea.muscu", "saison": ["id": .texte(Saison.de("2026-12-08").id), "xp": 2310, "palier": 9, "cadre": .nul]],
                                                ["pseudo": "tom_fit", "saison": ["id": .texte(Saison.de("2026-12-08").id), "xp": 5120, "palier": 20, "cadre": "bronze"]]])
        await faux.repondre("gymbro_fil", [["pseudo": "lea.muscu", "seance_id": "ami-1", "respects": 3, "mon_respect": false,
                                            "donnees": ["id": "ami-1", "date": "2026-12-07", "programmeNom": "Jambes", "dureeMin": 62, "exercices": [
                                                ["exerciceId": "e1", "series": [["fait": true, "poids": 100, "reps": 8], ["fait": true, "poids": 100, "reps": 8], ["fait": true, "poids": 105, "reps": 6]]],
                                                ["exerciceId": "e2", "series": [["fait": true, "poids": 60, "reps": 12], ["fait": true, "poids": 60, "reps": 10]]]]]],
                                           ["pseudo": "tom_fit", "seance_id": "ami-2", "respects": 0, "mon_respect": true,
                                            "donnees": ["id": "ami-2", "date": "2026-12-05", "programmeNom": "Haut du corps", "dureeMin": 48, "exercices": [
                                                ["exerciceId": "e3", "series": [["fait": true, "poids": 80, "reps": 8], ["fait": true, "poids": 80, "reps": 7]]]]]]])
        // Les séances partagées d'un gymbro (90 jours) : la plus récente bat un record.
        let seancesAmi: [(jour: String, titre: String, duree: Int, exos: [(id: String, poids: Double, reps: Int)])] = [
            ("2026-12-07", "Push", 62, [("e1", 105, 6), ("e39", 40, 10), ("e69", 25, 12)]),
            ("2026-12-05", "Legs", 71, [("e265", 120, 6), ("e82", 180, 10), ("e108", 70, 12)]),
            ("2026-12-02", "Push", 58, [("e1", 100, 8), ("e39", 37.5, 10), ("e69", 25, 12)]),
            ("2026-11-28", "Legs", 66, [("e265", 115, 6), ("e82", 170, 10), ("e108", 65, 12)]),
            ("2026-11-24", "Push", 55, [("e1", 100, 7), ("e39", 35, 10), ("e69", 22.5, 12)]),
            ("2026-11-12", "Legs", 64, [("e265", 110, 6), ("e82", 160, 10), ("e108", 65, 12)]),
            ("2026-10-30", "Push", 52, [("e1", 95, 8), ("e39", 35, 10), ("e69", 22.5, 12)]),
        ]
        await faux.repondre("gymbro_seances", .liste(seancesAmi.enumerated().map { i, s in
            ["seance_id": .texte("ami-s\(i)"), "donnees": ["date": .texte(s.jour), "programmeNom": .texte(s.titre), "dureeMin": .nombre(Double(s.duree)),
                "exercices": .liste(s.exos.map { e in ["exerciceId": .texte(e.id), "series": .liste((0..<3).map { _ in ["fait": true, "poids": .nombre(e.poids), "reps": .nombre(Double(e.reps))] })] })]]
        }))
        // Un gymbro en pleine séance (une série en cours sur le deuxième exercice) et une invitation à s'entraîner à deux.
        let t = await faux.maintenant * 1000
        func iso(_ ms: Double) -> String { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]; return f.string(from: Date(timeIntervalSince1970: ms / 1000)) }
        await faux.repondre("gymbro_direct", ["direct": [["pseudo": "lea.muscu", "maj": .texte(iso(t - 20_000)), "donnees": ["v": 1, "nom": "Haut du corps", "debut": .nombre(t - 18 * 60_000), "repos": .nombre(t - 40_000), "rc": 90, "ex": [
            ["id": "e1", "nom": "Développé couché", "n": 3, "s": [[100, 8, 0], [100, 8, 0], [105, 6, 1]]],
            ["id": "e39", "nom": "Développé militaire", "n": 3, "s": [[40, 10, 0], .nul, .nul]],
            ["id": "e69", "nom": "Extension triceps", "n": 3, "s": []]]]]],
            "duos": [["id": "duo-demo", "pseudo": "tom_fit", "statut": "attente", "hote": false, "cree_le": .texte(iso(t - 10 * 60_000)),
                      "programme": ["nom": "Jambes", "debut": .nombre(t - 12 * 60_000), "ex": [["id": "e265", "nom": "Squat", "n": 4], ["id": "e82", "nom": "Presse à cuisses", "n": 3], ["id": "e108", "nom": "Mollets", "n": 3]]]]]])
        // (Un compte d'essai de Progrès garde ses pesées à lui : pas de balance reliée.)
        await faux.repondre("withings:etat", ["connecte": .bool(vie == nil), "autorise": true])
        await faux.repondre("withings:mesures", ["status": 0, "body": ["measuregrps": [["grpid": 1, "date": .nombre(await faux.maintenant - 3600 * 5), "measures": [
            ["value": 75300, "unit": -3, "type": 1], ["value": 1850, "unit": -2, "type": 6], ["value": 5820, "unit": -2, "type": 76]]]]]])
        await faux.repondre("mes_defis", [
            ["id": "11111111-1111-4111-8111-111111111111", "createur": "lea.muscu", "exercice_id": "e1", "exercice_nom": "Développé couché", "critere": "charge",
             "debut": "2026-12-03", "fin": "2026-12-16", "mon_statut": "accepte",
             "membres": [["pseudo": "lea.muscu", "statut": "accepte", "score": 85], ["pseudo": "tom_fit", "statut": "accepte", "score": 72.5],
                         ["pseudo": "alex.fit", "statut": "accepte", "score": 0], ["pseudo": "sam.run", "statut": "invite", "score": 0]]],
            ["id": "22222222-2222-4222-8222-222222222222", "createur": "tom_fit", "exercice_id": "e265", "exercice_nom": "Squat", "critere": "reps",
             "debut": "2026-12-08", "fin": "2026-12-21", "mon_statut": "invite",
             "membres": [["pseudo": "tom_fit", "statut": "accepte", "score": 0], ["pseudo": "alex.fit", "statut": "invite", "score": 0]]],
            ["id": "33333333-3333-4333-8333-333333333333", "createur": "alex.fit", "exercice_id": "e82", "exercice_nom": "Presse à cuisses", "critere": "tonnage",
             "debut": "2026-11-23", "fin": "2026-12-06", "mon_statut": "accepte",
             "membres": [["pseudo": "lea.muscu", "statut": "accepte", "score": 99000], ["pseudo": "alex.fit", "statut": "accepte", "score": 14200]]]])
        await faux.repondre("gymbro_respects_recus", [["pseudo": "lea.muscu", "seance_id": "s1", "seance_date": "2026-12-07", "cree_le": "2026-12-08T07:00:00Z"]])
        await faux.repondre("chercher_aliments", [["id": "d1", "nom": "Riz sauté aux légumes", "kcal100": 142, "p100": 3.4, "c100": 24, "f100": 3.6, "code_barre": "", "est_mien": false, "valide": true]])
        let m = musculation()
        await faux.poser("programmes_musculation", m.programmes.map { ["utilisateur": .texte(utilisateur), "id": $0["id"] ?? .nul, "donnees": $0, "maj": $0["maj"] ?? 1] })
        await faux.poser("seances_musculation", (vie?.seances ?? m.seances).map { ["utilisateur": .texte(utilisateur), "id": $0["id"] ?? .nul, "donnees": $0, "maj": $0["maj"] ?? 1] })
        return faux
    }


    /// L'Administration de démonstration : des comptes, le tableau de bord, des signalements, des erreurs, des aliments
    /// à valider, le journal, un message à tous. Tout est inventé (aucune donnée réelle).
    static func preparerAdmin(_ faux: FauxSupabase) async {
        let t = await faux.maintenant
        func iso(_ s: Double) -> JSONValeur {
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime]
            return .texte(f.string(from: Date(timeIntervalSince1970: s)))
        }
        let h = 3600.0, j = 86_400.0
        let comptes: [(id: String, email: String, pseudo: String?, cree: Double, connexion: Double, journees: Int, maj: Double?, statut: String?)] = [
            (utilisateur, email, "alex.fit", t - 400 * j, t - 2 * h, 64, t - 20 * 60, nil),
            ("lea-0000-4000-8000-000000000001", "lea@exemple.fr", "lea.muscu", t - 280 * j, t - 3 * h, 212, t - 3 * h, nil),
            ("tom-0000-4000-8000-000000000002", "tom@exemple.fr", "tom_fit", t - 190 * j, t - 26 * h, 140, t - 26 * h, nil),
            ("sam-0000-4000-8000-000000000003", "sam@exemple.fr", "sam.run", t - 4 * j, t - 5 * h, 4, t - 5 * h, nil),
            ("noe-0000-4000-8000-000000000004", "noe@exemple.fr", nil, t - 120 * j, t - 50 * j, 31, t - 48 * j, nil),
            ("ines-000-4000-8000-000000000005", "ines@exemple.fr", "ines.gym", t - 90 * j, t - 9 * j, 58, t - 9 * j, "suspendu"),
            ("max-0000-4000-8000-000000000006", "max@exemple.fr", "maxlift", t - 300 * j, t - 70 * j, 12, t - 70 * j, "supprime"),
            ("zoe-0000-4000-8000-000000000007", "zoe@exemple.fr", "zoe.cardio", t - 60 * j, t - 30 * 60, 47, t - 30 * 60, nil),
        ]
        await faux.repondre("est_admin", true)
        await faux.repondre("admin_liste_comptes", .liste(comptes.map { c in
            ["utilisateur": .texte(c.id), "email": .texte(c.email), "cree_le": iso(c.cree), "derniere_connexion": iso(c.connexion), "nb_journees": .nombre(Double(c.journees)),
             "maj": c.maj.map { .nombre(($0 * 1000).rounded()) } ?? .nul, "statut": c.statut.map { .texte($0) } ?? .nul]
        }))
        var pseudos = await faux.lignes("pseudos")
        for c in comptes where c.id != utilisateur { if let p = c.pseudo { pseudos.append(["utilisateur": .texte(c.id), "pseudo": .texte(p), "partage_seances": true]) } }
        await faux.poser("pseudos", pseudos)
        await faux.repondre("admin_apercu", [["total": 8, "actifs": 6, "suspendus": 1, "inactifs30": 1, "supprimes": 1]])
        let actifs: [Double] = [3, 4, 3, 5, 4, 6, 5, 4, 5, 6, 7, 5, 6, 6, 5, 7, 6, 5, 6, 7, 6, 5, 7, 6, 6, 5, 6, 7, 6, 5]
        await faux.repondre("admin_tableau_de_bord", ["comptes": 8, "actifs_jour": 5, "actifs_7j": 6,
            "par_jour": .liste(actifs.enumerated().map { i, n in ["jour": .texte(Jours.decaler(aujourdHui, i - 29)), "n": .nombre(n)] }),
            "seances_7j": 14, "seances_7j_avant": 11, "repas_7j": 186, "repas_7j_avant": 192,
            "nouveaux_7j": ["sam.run"], "usage_7j": ["repas": 5, "musculation": 4, "cardio": 3, "gymbro": 4],
            "en_seance": [["pseudo": "lea.muscu", "nom": "Haut du corps"]], "duos_7j": 2, "duos_comptes_7j": 3,
            "pro": ["total": 5, "fondateur": 4, "offert": 0, "payant": 1], "ia_mois": 23])
        await faux.repondre("admin_signalements", [
            ["id": 1, "cree_le": iso(t - 5 * h), "motif": "Photo de profil inappropriée", "traite": false, "auteur": .texte(comptes[2].id), "auteur_pseudo": "tom_fit",
             "cible": .texte(comptes[3].id), "cible_pseudo": "sam.run", "cible_bio": "Je cours le matin, je soulève le soir.", "cible_avatar": .nul, "cible_statut": .nul, "cible_nb": 1],
        ])
        await faux.repondre("admin_regles_ouvertes", 0)
        await faux.repondre("admin_compte_details", ["appareils": [
            ["appareil": "a1b2c3d4", "plateforme": "iPhone · app native", "version": .texte(Application.versionAppli), "synchro_le": iso(t - 3 * h), "en_attente": 0, "vu_le": iso(t - 3 * h)],
            ["appareil": "e5f6g7h8", "plateforme": "Mac · Safari", "version": "2026-11-20", "synchro_le": iso(t - 4 * j), "en_attente": 2, "vu_le": iso(t - 4 * j)]],
            "erreurs_7j": 1, "erreur": "Synchro : pas de réponse du serveur", "ia_mois": 2, "gymbros": 3, "signale": 0, "en_seance": true])
        await faux.repondre("admin_journal_lire", [
            ["id": 3, "fait_le": iso(t - 2 * h), "fait_par": .texte(email), "action": "aliment_valide_vers_base", "cible_id": "41", "cible_libelle": "Skyr vanille",
             "motif": .nul, "detail": ["createur": "lea@exemple.fr", "resultat": "ajoute", "kcal100": 72, "p100": 10, "c100": 6, "f100": 0.2]],
            ["id": 2, "fait_le": iso(t - 9 * j), "fait_par": .texte(email), "action": "suspendre", "cible_id": .texte(comptes[5].id), "cible_libelle": "ines@exemple.fr",
             "motif": "Messages insultants signalés trois fois", "detail": .nul],
            ["id": 1, "fait_le": iso(t - 20 * j), "fait_par": .texte(email), "action": "annonce_publiee", "cible_id": .nul, "cible_libelle": "Nouvelle version : les astuces arrivent dans l'app.",
             "motif": .nul, "detail": ["ton": "info", "pour": "tous", "jusqua": .nul]],
        ])
        await faux.poser("journal_utilisateurs", [
            ["id": 7, "fait_le": .texte(iso(t - 6 * h).texte!), "utilisateur": .texte(comptes[1].id), "email": "lea@exemple.fr", "action": "u_recette_creee", "cible_libelle": "Bowl poulet patate douce"],
            ["id": 6, "fait_le": .texte(iso(t - 30 * h).texte!), "utilisateur": .texte(comptes[3].id), "email": "sam@exemple.fr", "action": "u_aliment_cree", "cible_libelle": "Barre protéinée coco"],
        ])
        await faux.poser("erreurs_appli", [
            ["id": 1, "cree_le": iso(t - 3 * h), "utilisateur": .texte(comptes[1].id), "type": "synchro", "message": "pas de réponse du serveur", "ecran": "repas", "appareil": "iPhone · Safari", "version": "2026-12-07", "regle_le": .nul],
            ["id": 2, "cree_le": iso(t - 20 * h), "utilisateur": .texte(comptes[2].id), "type": "synchro", "message": "pas de réponse du serveur", "ecran": "seance", "appareil": "iPhone · app native", "version": .texte(Application.versionAppli), "regle_le": .nul],
            ["id": 3, "cree_le": iso(t - 2 * j), "utilisateur": .texte(comptes[4].id), "type": "js", "message": "Cannot read properties of undefined (reading 'meals')", "ecran": "stats", "appareil": "Android · Chrome", "version": "2026-11-20",
             "detail": "at renderStats (index.html:31234)", "regle_le": .nul],
        ])
        await faux.repondre("admin_aliments", [
            ["id": 51, "nom": "Barre protéinée coco", "code_barre": "3760123450012", "kcal100": 380, "p100": 30, "c100": 35, "f100": 12, "createur": "sam@exemple.fr", "cree_le": iso(t - 30 * h), "valide": false, "supprime": false],
            ["id": 52, "nom": "Galette de sarrasin maison", "code_barre": "", "kcal100": 196, "p100": 6.5, "c100": 38, "f100": 1.6, "createur": "lea@exemple.fr", "cree_le": iso(t - 3 * j), "valide": false, "supprime": false],
        ])
        await faux.poser("aliments_partages", [
            ["id": 51, "nom": "Barre protéinée coco", "code_barre": "3760123450012", "kcal100": 380, "p100": 30, "c100": 35, "f100": 12, "valide": false, "supprime": false, "cree_le": iso(t - 30 * h)],
            ["id": 52, "nom": "Galette de sarrasin maison", "code_barre": "", "kcal100": 196, "p100": 6.5, "c100": 38, "f100": 1.6, "valide": false, "supprime": false, "cree_le": iso(t - 3 * j)],
        ])
        await faux.poser("annonces", [["id": 9, "texte": "Nouvelle version : les astuces arrivent dans l'app. Touche l'ampoule pour les revoir.", "ton": "info", "bouton": .nul, "lien": .nul,
                                        "pour": "tous", "jusqua": iso(t + 3 * j), "retiree": false, "cree_le": iso(t - j)]])
        await faux.poser("abonnements", [["utilisateur": .texte(comptes[1].id), "formule": "fondateur", "statut": "actif", "fin": .nul]])
        var recettes = await faux.lignes("recettes_perso")
        recettes.append(["utilisateur": .texte(comptes[1].id), "id": "lea-bowl", "maj": 1, "donnees": ["id": "lea-bowl", "nom": "Bowl poulet patate douce", "portions": 2, "partagee": true, "ingredients": [
            ["nom": "Patate douce", "grammes": 300, "kcal100": 86, "p100": 1.6, "c100": 20, "f100": 0.1],
            ["nom": "Blanc de poulet", "grammes": 250, "kcal100": 110, "p100": 23, "c100": 0, "f100": 1.8],
            ["nom": "Avocat", "grammes": 100, "kcal100": 160, "p100": 2, "c100": 9, "f100": 15]]]])
        await faux.poser("recettes_perso", recettes)
        var exos = await faux.lignes("exercices_perso_musculation")
        exos.append(["utilisateur": .texte(comptes[2].id), "id": "perso-tom-1", "maj": 1, "donnees": ["id": "perso-tom-1", "nom": "Développé couché prise serrée (Smith)", "groupe": "triceps",
                                                                                                     "secondaires": ["pectoraux"], "materiel": "machine", "perso": true]])
        await faux.poser("exercices_perso_musculation", exos)
    }

    /// L'app branchée sur le serveur de démonstration. `connectee` : le compte est déjà connecté à l'ouverture.
    /// `admin` : le compte est administrateur, avec de quoi remplir l'Administration.
    @MainActor
    /// `femme` : le corps du compte ; `progres` : un cas de la page Progrès (`casDeProgres`) ; `jour` : un autre jour que celui de la
    /// démonstration.
    public static func application(dossier: URL, connectee: Bool = true, accord: Bool = true, admin: Bool = false, iaEnLigne: Bool = true, femme: Bool = false, progres: String? = nil,
                                   jour: String = aujourdHui, horloge: (@Sendable () -> Double)? = nil) async -> Application {
        let faux = await serveur(accord: accord, femme: femme, vie: progres.map(vie))
        if admin { await preparerAdmin(faux) }
        // L'heure est arrêtée, sauf demande : une notification programmée pour de vrai a besoin d'un temps qui passe.
        if let horloge { await faux.mettreALHeure(horloge()) }
        let heure = await faux.maintenant
        let a = Application(reglages: Reglages(serveur: URL(string: "https://demonstration.invalid")!, clePublique: "demonstration", dossier: dossier),
                            transport: faux, garde: nil, maintenant: horloge ?? { heure })
        a.aujourdHui = { jour }
        a.iaEnLigneCoupee = !iaEnLigne
        if connectee { _ = await a.connecter(email: email, motDePasse: motDePasse) } else { await a.demarrer() }
        return a
    }
}
#endif
