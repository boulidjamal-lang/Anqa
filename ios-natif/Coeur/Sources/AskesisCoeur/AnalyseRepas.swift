import Foundation

/// Le poids d'un aliment selon une estimation de l'IA, recalculé ici (`poidsEstimeIA`) : unités × poids d'une unité,
/// sinon volume × densité, sinon le poids donné. Une valeur hors des limites plausibles fait passer à la suivante.
public struct EstimationPoids: Equatable, Sendable {
    public enum Calcul: Equatable, Sendable { case unites, volume, direct }
    public var grammes: Double
    public var calcul: Calcul
    public var unites = 0.0, poidsUnite = 0.0, volume = 0.0, densite = 0.0

    public init(grammes: Double, calcul: Calcul) {
        self.grammes = grammes
        self.calcul = calcul
    }
}

/// Un aliment reconnu par l'IA, à valider : son nom, son poids (estimé, puis compté en haut de la marge d'erreur), ses
/// valeurs pour 100 g, et d'où elles viennent (`detectedBufferGemini`).
public struct AlimentDetecte: Equatable, Sendable, Identifiable {
    /// Son rang d'arrivée : il ne change pas quand un autre aliment est retiré (la recherche dans la base, qui prend
    /// du temps, retrouve ainsi ses aliments).
    public var id = 0
    public var nom: String
    /// Le poids retenu : l'estimation augmentée de sa marge d'erreur, pour ne jamais sous-estimer les calories.
    public var grammes: Double
    public var estime: Double
    /// La marge d'erreur de l'IA sur son poids, en %.
    public var marge: Double
    /// Le calcul du poids, en clair (« 2 × 60 g », « ≈ 240 ml × 0,85 g/ml »).
    public var calcul: String
    public var nbEstimations: Int
    /// Le plus petit et le plus grand poids estimés, quand il y a plusieurs estimations.
    public var fourchette: [Double]?
    public var kcal100: Double, p100: Double, c100: Double, f100: Double
    /// Sa place sur la photo, en % de la largeur et de la hauteur ; -1 : inconnue.
    public var x = -1.0, y = -1.0
    /// Le poids a été ramené au total donné par l'utilisateur.
    public var ramene = false
    /// D'où viennent ses valeurs (« Ta base », « Aliments partagés »…), `nil` : estimées par l'IA.
    public var source: String?
    public var enLigne = false
    public var dejaEnBase = false
    /// Un aliment que la base ne connaît pas : il y sera créé quand le repas est validé.
    public var nouveau = false
    /// Le nom de l'entrée choisie dans la base, `nil` si l'aliment a été créé d'après l'estimation de l'IA.
    public var choisi: String?
    /// Le nom donné par l'IA, avant que l'entrée de la base ne le remplace.
    public var nomIA: String?
    /// Les valeurs que l'IA avait estimées, gardées pour y revenir (« Créer … »).
    public var estimeIA: ValeursIA?
    /// Elles sont impossibles pour cet aliment (`TableReference.corriger`) : on n'y revient pas.
    public var estimeImpossible = false
    public var propositions: [EntreeIA] = []
    /// La recherche dans la base est faite.
    public var cherche = false
}

/// Les valeurs pour 100 g d'un aliment.
public struct ValeursIA: Equatable, Sendable {
    public var kcal100: Double, p100: Double, c100: Double, f100: Double
    public init(kcal100: Double, p100: Double, c100: Double, f100: Double) {
        self.kcal100 = kcal100
        self.p100 = p100
        self.c100 = c100
        self.f100 = f100
    }
}

/// Une entrée de la base proposée pour un aliment reconnu : son nom, ses valeurs pour 100 g, sa source (`entreeIA`).
public struct EntreeIA: Equatable, Sendable {
    public var nom: String
    public var kcal100: Double, p100: Double, c100: Double, f100: Double
    public var source: String
    public var enLigne: Bool
    public var dansTaBase: Bool
}

/// Ce que l'IA a vu dans un repas, prêt à être validé : un aliment ou plusieurs, ou une recette (`presenterAnalyseIA`).
public struct RepasDetecte: Equatable, Sendable {
    /// « recette » : un plat composé, qui mérite d'être gardé ; « aliment » : des aliments séparés.
    public var type = "aliment"
    public var nomRecette = "Recette détectée"
    public var aliments: [AlimentDetecte] = []
    /// Le numéro du prochain aliment ajouté.
    var prochainId = 0
    /// Les poids comptés sont ceux que l'IA estime, sans leur marge (`lier`) ; sinon (règles de l'appli web) le haut de
    /// la marge d'erreur.
    public var poidsEstimes = false

    public init() {}

    public var estRecette: Bool { type == "recette" }

    public struct Totaux: Equatable, Sendable { public var kcal = 0.0, p = 0.0, c = 0.0, f = 0.0 }

    /// Le total des aliments, à leurs quantités (`totalDetecteIA`).
    public var total: Totaux {
        aliments.reduce(into: Totaux()) { t, a in
            let k = a.grammes / 100
            t.kcal += a.kcal100 * k
            t.p += a.p100 * k
            t.c += a.c100 * k
            t.f += a.f100 * k
        }
    }

    /// La quantité d'un aliment réglée à la main (`reglerQuantiteIA`) : un nombre de grammes, au gramme près, jamais négatif.
    public mutating func regler(_ i: Int, _ valeur: JSONValeur) {
        guard aliments.indices.contains(i) else { return }
        aliments[i].grammes = MathJS.max(0, MathJS.arrondi(valeur.nombreOuZero))
    }

    /// « + » et « − » (`pasQuantiteIA`) : au multiple du pas suivant (88 g → 90 g → 100 g ; 88 g → 80 g).
    public mutating func pas(_ i: Int, sens: Int) {
        guard aliments.indices.contains(i) else { return }
        let g = aliments[i].grammes
        let pas = g >= 200 ? 25.0 : g >= 50 ? 10.0 : 5.0
        let suivant = sens > 0 ? (g / pas).rounded(.down) * pas + pas : (g / pas).rounded(.up) * pas - pas
        regler(i, .nombre(MathJS.max(0, suivant)))
    }

    /// Un aliment en trop se retire (`retirerAlimentIA`).
    public mutating func retirer(_ i: Int) {
        guard aliments.indices.contains(i) else { return }
        aliments.remove(at: i)
    }

    /// Les aliments tels qu'ils sont notés dans un repas (`ajouterIngredientsGemini`).
    public var alimentsNotes: [JSONValeur] {
        aliments.map { a in
            let k = a.grammes / 100
            return .objet(["name": .texte(a.nom), "grams": .nombre(a.grammes), "kcal": .nombre(a.kcal100 * k),
                           "p": .nombre(a.p100 * k), "c": .nombre(a.c100 * k), "f": .nombre(a.f100 * k)])
        }
    }

    /// La recette qu'on crée avec ces aliments (`creerEtLoguerRecetteGemini`) : une portion, ses ingrédients. Le nom
    /// tapé, sinon celui que l'IA a donné au plat.
    public func recette(id: String, nom saisi: String) -> JSONValeur {
        let tape = Repas.rogner(saisi)
        return .objet(["id": .texte(id), "nom": .texte(tape.isEmpty ? nomRecette : tape), "portions": 1,
                       "ingredients": .liste(aliments.map { a in
                           let g = MathJS.arrondi(a.grammes)
                           return .objet(["nom": .texte(a.nom), "grammes": .nombre(g.isNaN || g == 0 ? 0 : g),
                                          "kcal100": .nombre(a.kcal100), "p100": .nombre(a.p100), "c100": .nombre(a.c100), "f100": .nombre(a.f100)])
                       })])
    }
}

/// L'analyse d'un repas par l'IA : la demande, la lecture de la réponse, les poids, la liste des aliments à valider.
/// Mêmes règles que l'appli web (`analyserRepasGemini`, `presenterAnalyseIA`).
public enum AnalyseIA {
    /// Au-delà, une photo mal lue (portion multipliée) se voit au total : on demande avant de garder (`GARDE_FOUS.kcalPhoto`).
    public static let kcalPhoto = 2000.0
    public static let margeParDefaut = 20.0, margeMin = 5.0, margeMax = 60.0
    /// Le dernier mot de la lecture d'un repas par l'IA : le message quand rien n'a été reconnu.
    public static let aucunAliment = "Aucun aliment détecté."
    public static let rienAAnalyser = "Ajoute une photo, une description, ou les deux."

    // MARK: Lecture de la réponse

    /// `parseJsonObject` : le JSON qu'un texte contient, du premier « { » au dernier « } » (l'IA l'entoure parfois de
    /// phrases ou de blocs de code), sinon le texte entier ; `nil` s'il n'est pas lisible.
    public static func lire(_ texte: String) -> JSONValeur? {
        if let debut = texte.firstIndex(of: "{"), let fin = texte.lastIndex(of: "}"), debut < fin {
            return try? JSONValeur(json: String(texte[debut...fin]))
        }
        return try? JSONValeur(json: texte)
    }

    // MARK: Poids

    /// `poidsEstimeIA`. Plus de 1,2 kg par le calcul en unités (« 10 × 150 g » de morceaux de poulet) : pas cru, on
    /// passe au suivant.
    public static func poids(_ a: JSONValeur?) -> EstimationPoids? {
        guard let a, case .objet = a else { return nil }
        func nombre(_ c: String) -> Double { a[c]?.nombreJS ?? .nan }
        let u = nombre("unites"), pu = nombre("poids_unite"), v = nombre("volume_ml"), d = nombre("densite"), g = nombre("grams")
        if u > 0 && u <= 60 && pu > 0 && pu <= 2000 && u * pu <= 1200 {
            var m = EstimationPoids(grammes: u * pu, calcul: .unites)
            m.unites = u
            m.poidsUnite = pu
            return m
        }
        if v > 0 && v <= 5000 && d >= 0.05 && d <= 1.6 {
            var m = EstimationPoids(grammes: v * d, calcul: .volume)
            m.volume = v
            m.densite = d
            return m
        }
        if g > 0 && g <= 5000 { return EstimationPoids(grammes: g, calcul: .direct) }
        return nil
    }

    /// Un nombre comme `toLocaleString('fr-FR', { maximumFractionDigits })` l'écrit : milliers séparés par une fine
    /// espace insécable.
    static func nombreFr(_ x: Double, _ decimales: Int = 0) -> String {
        JSONValeur.nombreFr(x, decimales: decimales).replacingOccurrences(of: "\u{a0}", with: "\u{202f}")
    }

    /// Le détail d'un poids, en clair (`texteCalculIA`) : « ≈ 240 ml × 0,85 g/ml », « 2 × 60 g ».
    public static func texteCalcul(_ m: EstimationPoids?) -> String {
        guard let m else { return "" }
        switch m.calcul {
        // Les unités sont collées à leur nombre par une espace insécable, comme dans l'appli web.
        case .volume: return "≈\u{a0}\(nombreFr(m.volume))\u{a0}ml × \(nombreFr(m.densite, 2))\u{a0}g/ml"
        case .unites: return "\(nombreFr(m.unites, 1)) × \(nombreFr(m.poidsUnite))\u{a0}g"
        case .direct: return ""
        }
    }

    /// La marge d'erreur de l'IA sur un poids, en % (`margeIA`) : celle qu'elle donne, entre 5 et 60 ; 20 si elle n'en
    /// donne pas.
    public static func marge(_ v: JSONValeur?) -> Double {
        let m = v?.nombreJS ?? .nan
        return MathJS.arrondi(m.isFinite && m > 0 ? MathJS.min(margeMax, MathJS.max(margeMin, m)) : margeParDefaut)
    }

    // MARK: Plusieurs estimations du même repas

    /// Un aliment d'une réponse de l'IA, avec le poids retenu parmi toutes les estimations.
    struct AlimentEstime {
        var brut: [String: JSONValeur]
        var mesure: EstimationPoids?
        var nbEstimations: Int
        var marge: JSONValeur?
        var fourchette: [Double]?
    }

    struct Estimations {
        var type: JSONValeur?
        var nom: JSONValeur?
        var aliments: [AlimentEstime]
    }

    /// `combinerEstimationsIA` : la liste d'aliments de l'estimation du milieu (par nombre d'aliments) ; pour chaque
    /// aliment, le poids médian des estimations où il apparaît (même nom, ou mêmes mots), avec son calcul, et la marge
    /// médiane.
    static func combiner(_ donnees: [JSONValeur?]) -> Estimations? {
        let retenues: [(d: JSONValeur, l: [JSONValeur])] = donnees.compactMap { d in
            guard let d, let l = d["aliments"]?.liste, !l.isEmpty else { return nil }
            return (d, l)
        }
        if retenues.isEmpty { return nil }
        let valides = retenues.map(\.l)
        // Trié par nombre d'aliments (à nombre égal, dans l'ordre reçu), on prend celle du milieu.
        let ordre = valides.indices.sorted { valides[$0].count != valides[$1].count ? valides[$0].count < valides[$1].count : $0 < $1 }
        let b = ordre[(valides.count - 1) / 2]

        func nomNormalise(_ a: JSONValeur) -> String { Calculs.normaliserRecherche(a["name"]) }
        func mots(_ a: JSONValeur) -> Set<String> { Set(nomNormalise(a).split(separator: " ").map(String.init).filter { $0.utf16.count > 2 }) }
        func proche(_ a: JSONValeur, _ b: JSONValeur) -> Bool {
            let x = mots(a), y = mots(b)
            if x.isEmpty || y.isEmpty { return false }
            let n = x.intersection(y).count
            return Double(n) / Double(x.count + y.count - n) >= 0.5
        }
        func mediane(_ l: [Double]) -> Double { l.sorted()[(l.count - 1) / 2] }

        let aliments: [AlimentEstime] = valides[b].map { a in
            let cle = nomNormalise(a)
            var pareils: [JSONValeur] = []
            for (k, liste) in valides.enumerated() {
                let trouve: JSONValeur? = k == b ? a : (liste.first { nomNormalise($0) == cle } ?? liste.first { proche($0, a) })
                if let t = trouve, t.estVraiJS { pareils.append(t) }
            }
            // Les estimations qui tiennent debout, du plus léger au plus lourd (tri stable).
            let mesures = pareils.compactMap { poids($0) }.enumerated().sorted { $0.element.grammes != $1.element.grammes ? $0.element.grammes < $1.element.grammes : $0.offset < $1.offset }.map(\.element)
            let milieu = mesures.isEmpty ? nil : mesures[(mesures.count - 1) / 2]
            let marges = pareils.map { $0["marge"]?.nombreJS ?? .nan }.filter { $0 > 0 }
            return AlimentEstime(
                brut: a.objet ?? [:], mesure: milieu, nbEstimations: mesures.count,
                marge: marges.isEmpty ? a["marge"] : .nombre(mediane(marges)),
                fourchette: mesures.count > 1 ? [MathJS.arrondi(mesures[0].grammes), MathJS.arrondi(mesures[mesures.count - 1].grammes)] : nil)
        }
        let base = retenues[b].d
        return Estimations(type: base["type"], nom: base["nom"], aliments: aliments)
    }

    // MARK: Ce que dit l'utilisateur

    /// `totalAnnonceIA` : « 400 g au total », « 400 g en tout », « total de 1,2 kg » — les poids estimés sont ramenés à
    /// ce total, dans les mêmes proportions. 0 : pas de total annoncé (ou hors de 20 g – 5 kg).
    public static func totalAnnonce(_ texte: String) -> Double {
        // Seule la première virgule devient un point, comme `replace(',', '.')`.
        var propre = texte
        if let v = propre.firstIndex(of: ",") { propre.replaceSubrange(v...v, with: ".") }
        // Les mots et les chiffres de JavaScript sont ceux de l'ASCII (`\w`, `\d`, `\b`), ses espaces ceux d'Unicode :
        // tout ce qui n'est pas de l'ASCII devient une espace (si JavaScript la tient pour telle) ou un signe, sans
        // changer le nombre de caractères que `{0,20}` compte.
        var ascii = String.UnicodeScalarView()
        for u in propre.utf16 {
            if u == 0x0B { ascii.append(" ") } else if u < 128 { ascii.append(Unicode.Scalar(UInt8(u))) } else if estEspaceJS(u) { ascii.append(" ") } else { ascii.append("§") }
        }
        let t = String(ascii)
        let motif = #"(\d+(?:\.\d+)?)\s*(kg|g)\b[^.;]{0,20}?\b(au total|en tout|total)\b|\btotal(?:e)?\s*(?:de\s*)?(\d+(?:\.\d+)?)\s*(kg|g)\b"#
        guard let re = try? NSRegularExpression(pattern: motif, options: [.caseInsensitive]),
              let m = re.firstMatch(in: t, options: [], range: NSRange(t.startIndex..., in: t)) else { return 0 }
        func groupe(_ i: Int) -> String? {
            let r = m.range(at: i)
            guard r.location != NSNotFound, let rr = Range(r, in: t) else { return nil }
            return String(t[rr])
        }
        guard let valeur = Double(groupe(1) ?? groupe(4) ?? ""), let unite = (groupe(2) ?? groupe(5))?.lowercased() else { return 0 }
        let g = unite == "kg" ? valeur * 1000 : valeur
        return g >= 20 && g <= 5000 ? g : 0
    }

    /// Les espaces de `\s` en JavaScript (hors ASCII).
    static func estEspaceJS(_ u: UInt16) -> Bool {
        switch u {
        case 0xA0, 0x1680, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF: return true
        case 0x2000...0x200A: return true
        default: return false
        }
    }

    // MARK: La demande

    /// Ce qu'il faut pour lancer une analyse : une photo, une description, ou les deux (`analyserRepasGemini`).
    public static func verifier(description: String, photo: Bool) -> String? {
        Repas.rogner(description).isEmpty && !photo ? rienAAnalyser : nil
    }

    /// Les noms de tes aliments (ceux que tu manges le plus), donnés à l'IA : elle reprend le même nom quand elle
    /// reconnaît l'un d'eux (`nomsConnusIA`).
    public static func nomsConnus(_ habitudes: Habitudes, max: Int = 80) -> [String] {
        var vus: Set<String> = [], noms: [String] = []
        for e in habitudes.aliments {
            let n = Repas.rogner(e.nom), k = Calculs.normaliserRecherche(.texte(n))
            if n.isEmpty || vus.contains(k) { continue }
            vus.insert(k)
            noms.append(n)
            if noms.count >= max { break }
        }
        return noms
    }

    /// La consigne envoyée à l'IA : selon qu'il y a une photo, une description ou les deux, puis les aliments qu'on
    /// mange souvent, dont elle reprend le nom.
    public static func consigne(description: String, photo: Bool, connus: [String]) -> String {
        let desc = description.replacingOccurrences(of: "\"", with: "'")
        var t: String
        if photo && !desc.isEmpty {
            t = "L'utilisateur precise : \"" + desc + "\". Tiens compte de ce descriptif en priorite sur ta seule lecture de l'image (recette, cuisson, marque, matieres grasses ajoutees). Analyse cette photo de repas. " + ConsigneIA.aliments
        } else if photo {
            t = "Analyse cette photo de repas. " + ConsigneIA.aliments
        } else {
            // Pas de photo : l'IA n'a que la description pour estimer les aliments.
            t = "Aucune photo n'est fournie. Voici uniquement la description par l'utilisateur de ce qu'il/elle a mangé : \"" + desc + "\". Liste chaque aliment et chaque boisson qu'il cite, sans en oublier ni en ajouter : un plat assemblé se décompose (sandwich, burger, wrap : le pain, puis chaque garniture et chaque sauce). A partir de cette seule description, estime leurs quantités probables. " + ConsigneIA.aliments
        }
        if !connus.isEmpty {
            t += " Aliments que l'utilisateur mange souvent : quand c'est le même aliment, reprends exactement son nom. " + connus.joined(separator: " ; ") + "."
        }
        return t
    }

    // MARK: La liste à valider

    /// La réponse de l'IA devient la liste des aliments à valider (`presenterAnalyseIA`, avant la recherche dans la base) :
    /// les textes de ses estimations (une à trois) sont lus et réunis ; `nil` si aucun aliment n'a été reconnu.
    /// - Parameter portions: le poids d'un plat entier que Gemma récite devient une portion ordinaire (`remettreEnPortion`) ; non : les
    ///   règles de l'appli web.
    public static func presenter(textes: [String], description: String, photo: Bool, portions: Bool = false) -> RepasDetecte? {
        presenter(combiner(textes.map(lire)), description: description, photo: photo, portions: portions)
    }

    static func presenter(_ data: Estimations?, description: String, photo: Bool, portions: Bool = false) -> RepasDetecte? {
        guard let data else { return nil }
        // Un petit modèle peut boucler (« poire, pomme, poire, pomme… ») : chaque aliment n'est gardé qu'une fois, et 12 au plus.
        var vus: Set<String> = []
        let gardes = data.aliments.filter { a in
            let k = Calculs.normaliserRecherche(a.brut["name"])
            if k.isEmpty || vus.contains(k) { return false }
            vus.insert(k)
            return true
        }.prefix(12)
        if gardes.isEmpty { return nil }

        var repas = RepasDetecte()
        repas.type = data.type == .texte("recette") ? "recette" : "aliment"
        let nom = Repas.rogner(data.nom.map { $0.estVraiJS ? $0.chaineJS : "" } ?? "")
        repas.nomRecette = nom.isEmpty ? "Recette détectée" : nom
        // Le poids retenu est le haut de la marge d'erreur donnée par l'IA : mieux vaut compter un peu trop que pas assez.
        repas.aliments = gardes.map { a in
            let estime = a.mesure?.grammes ?? 100, marge = AnalyseIA.marge(a.marge)
            func nombre(_ c: String) -> Double { a.brut[c]?.nombreJS ?? .nan }
            var kcal = nombre("kcal100")
            let p = a.brut["p100"]?.nombreOuZero ?? 0, c = a.brut["c100"]?.nombreOuZero ?? 0, f = a.brut["f100"]?.nombreOuZero ?? 0
            // Pas de calories, mais des macros : les calories en découlent (4 / 4 / 9 kcal par gramme).
            if !(kcal > 0) && p + c + f > 0 { kcal = MathJS.arrondi(4 * p + 4 * c + 9 * f) }
            func position(_ v: JSONValeur?) -> Double {
                let n = v?.nombreJS ?? .nan
                return n.isFinite && n >= 0 && n <= 100 ? n : -1
            }
            var d = AlimentDetecte(
                nom: a.brut["name"].map { $0.estVraiJS ? $0.chaineJS : "Aliment" } ?? "Aliment",
                grammes: MathJS.arrondi(estime * (1 + marge / 100)), estime: MathJS.arrondi(estime), marge: marge,
                calcul: texteCalcul(a.mesure), nbEstimations: a.nbEstimations == 0 ? 1 : a.nbEstimations, fourchette: a.fourchette,
                kcal100: kcal.isNaN || kcal == 0 ? 0 : kcal, p100: p, c100: c, f100: f)
            if photo { d.x = position(a.brut["x"]); d.y = position(a.brut["y"]) }
            return d
        }
        for i in repas.aliments.indices { repas.aliments[i].id = i }
        if portions { for i in repas.aliments.indices { repas.aliments[i].remettreEnPortion(description: description) } }
        repas.prochainId = repas.aliments.count
        let total = totalAnnonce(description), somme = repas.aliments.reduce(0) { $0 + $1.estime }
        if total != 0 && somme > 0 && abs(total - somme) > 5 {
            let k = total / somme
            // Le poids est donné par l'utilisateur : plus de marge à ajouter.
            for i in repas.aliments.indices {
                repas.aliments[i].estime = MathJS.arrondi(repas.aliments[i].estime * k)
                repas.aliments[i].grammes = repas.aliments[i].estime
                repas.aliments[i].marge = 0
                repas.aliments[i].calcul = ""
                repas.aliments[i].ramene = true
            }
        }
        return repas
    }
}
