import Foundation

#if DEBUG
/// Des comptes inventés, un pour chaque visage de la page Progrès (« -demo progres-vite ») : les mêmes jours et les mêmes valeurs à
/// chaque fois. N'existe pas dans l'app distribuée.
extension Demonstration {
    struct Vie {
        var profil: [String: JSONValeur] = ["height": 178, "age": 34, "gender": "m", "weight": 75, "pasHabituels": 8000, "onboarding": "2026-06-01T09:00:00.000Z",
                                            "accordIA": "2026-06-02T09:30:00.000Z", "maj": 1_790_000_000_000]
        var journees: [String: JSONValeur] = [:]
        var seances: [JSONValeur] = []
    }

    /// Chaque cas, et ce que son chemin doit montrer.
    static let casDeProgres: [(nom: String, cas: Reperes.Cas)] = [
        ("route", .route), ("rien", .sansPesee), ("neuf", .neuf), ("vite", .route), ("remonte", .eloigne), ("atteint", .atteint), ("garder", .maintien), ("masse", .route),
        ("oubli", .ancienne), ("autre", .saut), ("enorme", .route), ("mince", .tropBas), ("contraire", .contraire), ("sansbut", .sansBut)
    ]

    static func vie(_ cas: String) -> Vie {
        var v = Vie(), graine = UInt64(7)
        func hasard(_ ampleur: Double) -> Double {
            graine = graine &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return (Double(graine >> 33) / Double(UInt64(1) << 31) * 2 - 1) * ampleur
        }
        // Combien de jours, le poids au départ et par semaine, les calories, l'objectif, le poids visé.
        var jours = 91, depart = 78.0, rythme = -0.3, kcal = 1990.0, objectif = "seche", vise: Double? = 72, minutes = 64.0, pas = 7200.0, partiel = 11, pesees = 2
        switch cas {
        case "rien": return v
        case "neuf": (jours, depart, vise, kcal) = (4, 79.8, 74, 1900)
        case "vite": (jours, depart, rythme, kcal, vise) = (91, 92, -1.2, 1450, 74)
        case "remonte": (depart, rythme, kcal, pesees) = (74.2, 0.3, 2450, 3)
        case "atteint": (depart, rythme) = (76, -0.31)
        case "garder": (depart, rythme, kcal, objectif, vise, minutes, pas) = (75, 0, 2450, "maintien", nil, 82, 9400)
        case "masse": (depart, rythme, kcal, objectif, vise) = (70, 0.2, 2800, "masse", 76)
        case "mince": (depart, rythme, kcal, vise) = (58, -0.3, 1500, 50)
        case "contraire": (depart, rythme, kcal, objectif) = (77, 0.05, 2500, "masse")
        case "sansbut": vise = nil
        default: break
        }
        if let vise { v.profil["poidsVise"] = .nombre(vise) }
        if cas == "mince" { v.profil["gender"] = "f"; v.profil["height"] = 172 }
        if cas == "oubli" { partiel = 3 }

        /// Les repas d'un jour, qui font à peu près ces calories.
        func repas(_ kcal: Double, _ k: Int) -> JSONValeur {
            let menu: [(String, [(String, Double, Double, Double, Double, Double)])] = [
                ("breakfast", [("Skyr nature", 150, 64, 11, 4, 0.2), ("Flocons d'avoine", 60, 370, 13.5, 59, 7), ("Banane", 120, 89, 1.1, 20, 0.3)]),
                ("lunch", k % 3 == 0 ? [("Pâtes complètes cuites", 200, 124, 5, 25, 0.9), ("Steak haché 5 %", 125, 125, 21, 0, 4.5), ("Tomates", 150, 18, 0.9, 3.5, 0.2)]
                    : [("Riz basmati cuit", 180, 130, 2.7, 28, 0.3), ("Blanc de poulet", 160, 110, 23, 0, 1.8), ("Huile d'olive", 10, 884, 0, 0, 100)]),
                ("snack", k % 2 == 0 ? [("Amandes", 25, 579, 21, 9, 50)] : [("Pomme", 150, 54, 0.3, 11.7, 0.2)]),
                ("dinner", k % 4 == 1 ? [("Lentilles cuites", 220, 116, 9, 16, 0.6), ("Œufs", 120, 140, 12.7, 0.3, 9.8), ("Pain complet", 60, 247, 9, 41, 3.4)]
                    : [("Pommes de terre", 250, 80, 2, 17, 0.1), ("Saumon", 130, 208, 20, 0, 13), ("Courgettes", 200, 17, 1.2, 3.1, 0.3)])
            ]
            let total = menu.flatMap(\.1).reduce(0) { $0 + $1.1 * $1.2 / 100 }, part = kcal / total
            return .objet(Dictionary(uniqueKeysWithValues: menu.map { nom, l in (nom, .liste(l.map { aliment($0.0, ($0.1 * part / 5).rounded() * 5, $0.2, $0.3, $0.4, $0.5) })) }))
        }

        for k in stride(from: jours, through: 0, by: -1) {
            var o: [String: JSONValeur] = ["goal": .texte(objectif), "steps": .nombre((pas + hasard(1700)).rounded()), "eauMl": .nombre(k % 4 == 3 ? 0 : 1750 + (hasard(1) > 0 ? 250 : 0)),
                                           "maj": .nombre(Double(1_796_000_000_000 - k * 86_400_000))]
            let muette = cas == "oubli" && k < 38
            if k % pesees == 0 && !muette || k == 0 && !muette { o["weight"] = .nombre(((depart + rythme * Double(jours - k) / 7 + hasard(0.35)) * 10).rounded() / 10) }
            // La journée d'aujourd'hui n'est pas finie ; une sur onze est à moitié notée.
            if k > 0, k % 6 != 5 || jours < 10 {
                o["meals"] = repas(kcal + hasard(150) + (Calculs.jourSemaine(Jours.decaler(aujourdHui, -k)) == 6 ? 240 : 0), k)
                if k % partiel == partiel - 1, let tous = o["meals"]?.objet { o["meals"] = .objet(tous.filter { $0.key == "breakfast" || $0.key == "snack" }) }
            }
            if k % 7 == 2 || k % 7 == 5 { o["workouts"] = [["type": k % 7 == 2 ? "course" : "marche_rapide", "time": .nombre((minutes + hasard(8)).rounded()), "intensite": 2, "distance": .nombre(k % 7 == 2 ? 8.4 + (hasard(0.6) * 10).rounded() / 10 : 5.5)]] }
            v.journees[Jours.decaler(aujourdHui, -k)] = .objet(o)
        }
        func changer(_ k: Int, _ cle: String, _ valeur: JSONValeur) {
            let j = Jours.decaler(aujourdHui, -k)
            var o = v.journees[j]?.objet ?? [:]
            o[cle] = valeur
            v.journees[j] = .objet(o)
        }
        // Quelqu'un d'autre sur la balance, trois fois de suite.
        if cas == "autre" { for (k, kg) in [(0, 82.6), (2, 82.3), (4, 82.8)] { changer(k, "weight", .nombre(kg)) } }
        // Un repas impossible, il y a trois jours ; « lointain » : il y a treize jours, le plus loin où l'on demande de vérifier.
        if cas == "enorme" || cas == "lointain" {
            var plat = aliment("Riz basmati cuit", 18_000, 130, 2.7, 28, 0.3)
            if case .objet(var o) = plat { o["kcal"] = 25_000; plat = .objet(o) }
            changer(cas == "enorme" ? 3 : 13, "meals", ["lunch": [plat]])
        }
        if jours > 30 {
            func mesure(_ k: Int, _ gras: Double, _ muscle: Double, _ taille: Double) -> (String, JSONValeur) {
                (Jours.decaler(aujourdHui, -k), ["grassePct": .nombre(gras), "muscleKg": .nombre(muscle), "tailleCm": .nombre(taille), "hanchesCm": .nombre(taille + 12), "brasCm": .nombre(36 + (90 - Double(k)) / 90)])
            }
            v.profil["mesures"] = .objet(Dictionary(uniqueKeysWithValues: [mesure(84, 20.4, 57.2, 88), mesure(56, 19.6, 57.5, 86.5), mesure(28, 18.8, 57.7, 85), mesure(7, 18.1, 57.9, 84)]))
            // Trois séances par semaine, dont les charges montent ; plus rien depuis un mois pour qui a tout laissé.
            let exos: [(String, Double, Double, Double)] = [("e1", 55, 60, 12), ("sw-tirage-vertical-a-la-poulie", 45, 50, 12), ("e39", 33, 35, 10), ("e55", 23, 25, 12), ("e69", 20, 20, 12), ("e265", 80, 92.5, 8)]
            for k in stride(from: jours, through: 1, by: -1) where [0, 2, 5].contains(k % 7) && !(cas == "oubli" && k < 30) {
                let jour = Jours.decaler(aujourdHui, -k), avance = Double(jours - k) / Double(jours), debut = (Double(Jours.numero(jour) ?? 0) * 86_400 + 18.5 * 3600) * 1000
                let faits = k % 7 == 5 ? [exos[5], exos[1], exos[4]] : Array(exos.prefix(5))
                v.seances.insert(["id": .texte("v-\(k)"), "date": .texte(jour), "programmeId": .texte(k % 7 == 5 ? "p-jambes" : "p-haut"), "programmeNom": .texte(k % 7 == 5 ? "Jambes" : "Haut du corps"),
                                  "debut": .nombre(debut), "fin": .nombre(debut + 58 * 60_000), "dureeMin": 58, "maj": .nombre(debut), "exercices": .liste(faits.map { e in
                    let charge = ((e.1 + (e.2 - e.1) * avance) / 2.5).rounded() * 2.5
                    return ["exerciceId": .texte(e.0), "plage": "8-12", "series": .liste((0..<3).map { ["poids": .nombre(charge), "reps": .nombre(e.3 - Double($0)), "fait": true, "technique": .nul] })]
                })], at: 0)
            }
        }
        return v
    }
}
#endif
