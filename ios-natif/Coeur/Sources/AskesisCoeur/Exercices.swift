import Foundation

/// Un exercice : de la bibliothèque, ou créé par la personne.
public struct Exercice: Equatable, Sendable, Identifiable {
    public let id: String
    public var nom: String
    public var nomEn: String
    public var groupe: String
    public var secondaires: [String]
    public var materiel: String
    /// `true` : au poids du corps mais toujours chargé ; `false` : rien à charger ; `nil` : le matériel décide.
    public var charge: Bool?
    /// Une tenue, un étirement, du cardio : les secondes prennent la place des répétitions.
    public var temps: Bool
    public var perso: Bool
    /// Sa place dans l'ordre alphabétique de la bibliothèque (celui de l'appli web).
    public var ordre: Double = 0
    /// Les photos et les consignes données avec un exercice créé par quelqu'un (`img`, `ins`) ; celles de la
    /// bibliothèque sont dans `Bibliotheque.media`.
    public var photos: [String] = []
    public var consignes: [String] = []
    /// Un exercice créé par quelqu'un sur une machine à disques (`disques`, écrit par l'app).
    public var disques = false
    /// Les faisceaux choisis à la main (Administration), par groupe : un niveau, 1 ou 2, par faisceau.
    public var faisceaux: JSONValeur?
    /// Le nom et le nom anglais écrits pour la recherche : minuscules, sans accents.
    public let cle: String
    public let cleEn: String
    /// Un étirement ou une posture de souplesse : du bien, mais pas une série de musculation.
    public let souplesse: Bool

    public init(id: String, nom: String, nomEn: String = "", groupe: String = "", secondaires: [String] = [], materiel: String = "", charge: Bool? = nil, temps: Bool = false, perso: Bool = false) {
        self.id = id
        self.nom = nom
        self.nomEn = nomEn
        self.groupe = groupe
        self.secondaires = secondaires
        self.materiel = materiel
        self.charge = charge
        self.temps = temps
        self.perso = perso
        cle = Calculs.normaliserRecherche(.texte(nom))
        cleEn = Calculs.normaliserRecherche(.texte(nomEn))
        souplesse = Exercice.estSouplesse(id: id, cle: cle, cleEn: cleEn, perso: perso)
    }

    /// Une ligne de la bibliothèque embarquée (`BibliothequeBase`).
    init?(ligne: Substring) {
        let c = ligne.split(separator: "\t", omittingEmptySubsequences: false)
        guard c.count == 8 else { return nil }
        self.init(id: String(c[0]), nom: String(c[1]), nomEn: String(c[2]), groupe: String(c[3]), secondaires: c[4].split(separator: ",").map(String.init), materiel: String(c[5]),
                  charge: c[6].contains("C") ? true : c[6].contains("c") ? false : nil, temps: c[6].contains("T"))
        ordre = Double(c[7]) ?? 0
    }

    /// Un exercice créé par quelqu'un, tel qu'il est gardé dans le compte.
    init?(perso v: JSONValeur) {
        guard let o = v.objet, let id = o["id"]?.texte else { return nil }
        self.init(id: id, nom: o["nom"]?.texte ?? o["nom"]?.chaineJS ?? "", nomEn: o["nomEn"]?.texte ?? "", groupe: o["groupe"]?.texte ?? "", secondaires: (o["secondaires"]?.liste ?? []).compactMap(\.texte),
                  materiel: o["materiel"]?.texte ?? "", charge: o["charge"]?.bool, temps: o["temps"] == .bool(true), perso: true)
        photos = (o["img"]?.liste ?? []).compactMap(\.texte)
        consignes = (o["ins"]?.liste ?? []).compactMap(\.texte)
        disques = o["disques"] == .bool(true)
        faisceaux = o["faisceaux"]
    }

    /// Ce qu'on note pour une série de cet exercice (`mesureExercice`).
    public var mesure: Mesure { Mesure(self) }

    /// L'exercice une fois corrigé par l'administration (`Object.assign(exercice, donnees)`) : seuls les champs donnés
    /// changent.
    func corrige(_ d: [String: JSONValeur]) -> Exercice {
        func texte(_ cle: String, _ avant: String) -> String { d[cle].map { $0.texte ?? ($0.estNul ? "" : $0.chaineJS) } ?? avant }
        var e = Exercice(id: id, nom: texte("nom", nom), nomEn: texte("nomEn", nomEn), groupe: texte("groupe", groupe),
                         secondaires: d["secondaires"].map { ($0.liste ?? []).compactMap(\.texte) } ?? secondaires, materiel: texte("materiel", materiel),
                         charge: d["charge"].map { $0.bool } ?? charge, temps: d["temps"].map { $0 == .bool(true) } ?? temps, perso: perso)
        e.ordre = ordre
        e.photos = d["img"].map { ($0.liste ?? []).compactMap(\.texte) } ?? photos
        e.consignes = d["ins"].map { ($0.liste ?? []).compactMap(\.texte) } ?? consignes
        e.disques = disques
        e.faisceaux = d["faisceaux"] ?? faisceaux
        return e
    }
}

/// Ce qu'on note pour une série, selon l'exercice. La plupart se notent « charge × répétitions ». Deux cas à part :
/// - sans charge : au poids du corps ou avec un accessoire sans kilos, il n'y a rien à charger (un lest reste
///   possible au poids du corps, noté dans `poids`) ;
/// - au temps : les secondes prennent la place des répétitions, dans le même champ `reps`.
public struct Mesure: Equatable, Sendable {
    public let sansCharge: Bool
    public let temps: Bool
    public let lest: Bool
    public var aPart: Bool { sansCharge || temps }

    public init(_ exo: Exercice?) {
        let corps = exo?.materiel == "poids_corps"
        sansCharge = exo != nil && (exo?.charge == false || (corps && exo?.charge != true))
        temps = exo?.temps == true
        lest = corps
    }
}

/// La bibliothèque d'exercices : celle de l'appli web, embarquée, et les exercices créés par la personne.
public struct Bibliotheque: Sendable {
    /// Les exercices de la bibliothèque d'origine, doublons fusionnés.
    public static let base: [Exercice] = lignes(BibliothequeBase.exercices).compactMap(Exercice.init(ligne:))
    /// Les exercices retirés : encore connus, pour afficher les séances qui les utilisent.
    public static let retires: [Exercice] = lignes(BibliothequeBase.retires).compactMap(Exercice.init(ligne:))
    /// Exercice fusionné → exercice gardé.
    public static let fusions: [String: String] = paires(BibliothequeBase.fusions).reduce(into: [:]) { $0[$1[0]] = $1[1] }
    /// Les groupes musculaires, dans l'ordre de la bibliothèque : clé, nom.
    public static let groupes: [(cle: String, nom: String)] = paires(BibliothequeBase.groupes).map { ($0[0], $0[1]) }
    /// Le matériel, dans l'ordre de la bibliothèque : clé, nom, pas de charge par défaut.
    public static let materiels: [(cle: String, nom: String, increment: Double)] = paires(BibliothequeBase.materiels).map { ($0[0], $0[1], Double($0[2]) ?? 2.5) }
    /// Les grands classiques, en tête de la bibliothèque quand on ne cherche rien : identifiant → rang.
    public static let phares: [String: Int] = lignes(BibliothequeBase.phares).enumerated().reduce(into: [:]) { $0[String($1.element)] = $1.offset }
    /// Les noms de la bibliothèque écrits pour être comparés, dans l'ordre alphabétique : de quoi y ranger un exercice créé par quelqu'un.
    private static let clesTriees: [String] = base.sorted { $0.ordre < $1.ordre }.map(\.cle)
    /// La place d'un nom parmi eux.
    static func rang(_ cle: String) -> Int {
        var bas = 0, haut = clesTriees.count
        while bas < haut {
            let milieu = (bas + haut) / 2
            if clesTriees[milieu].compare(cle, options: .numeric) == .orderedAscending { bas = milieu + 1 } else { haut = milieu }
        }
        return bas
    }
    static let nomsGroupes: [String: String] = groupes.reduce(into: [:]) { $0[$1.cle] = $1.nom }
    static let nomsMateriels: [String: String] = materiels.reduce(into: [:]) { $0[$1.cle] = $1.nom }
    private static let retiresDOrigine: [String: Exercice] = retires.reduce(into: [:]) { if $0[$1.id] == nil { $0[$1.id] = $1 } }

    private static func lignes(_ t: String) -> [Substring] { t.split(separator: "\n", omittingEmptySubsequences: true) }
    private static func paires(_ t: String) -> [[String]] { lignes(t).map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) } }

    /// Le nom d'un groupe musculaire (« Ischio-jambiers »), ou sa clé s'il est inconnu.
    public static func nomGroupe(_ cle: String) -> String { nomsGroupes[cle] ?? cle }
    public static func nomMateriel(_ cle: String) -> String { nomsMateriels[cle] ?? cle }

    /// Les fusions de la bibliothèque dans l'ordre où l'appli web les passe en revue.
    static let fusionsDansLOrdre: [(source: String, cible: String)] = paires(BibliothequeBase.fusions).map { ($0[0], $0[1]) }

    /// Tous les exercices proposés (`toutesLesExercices`) : la bibliothèque, ceux de la personne, puis ceux des autres
    /// comptes — sans ceux qui ont été fusionnés ou retirés.
    public let exercices: [Exercice]
    private let parId: [String: Exercice]
    /// Les exercices retirés : encore connus, pour afficher les séances qui les utilisent.
    private let retiresParId: [String: Exercice]
    /// Exercice fusionné → exercice gardé (fusions de la bibliothèque, et celles décidées dans Administration).
    public let redirections: [String: String]
    /// Les exercices fusionnés ou retirés : jamais proposés, jamais renvoyés au serveur.
    public let supprimes: Set<String>
    /// Les exercices que la personne a créés elle-même : elle seule peut les modifier.
    public let siens: Set<String>

    /// La bibliothèque d'origine une fois passées les corrections de l'administration (`appliquerOverridesBase`).
    struct Etat {
        var base = Bibliotheque.depart
        var retires = Bibliotheque.retiresAuDepart
        /// Parmi les retirés : ceux que l'administration a supprimés (elle peut les restaurer)…
        var supprimesParAdmin: Set<String> = []
        /// … et ceux que les fusions de la bibliothèque ont écartés.
        var ecartesParFusion = Set(Bibliotheque.fusions.keys)
        var redirections = Bibliotheque.fusions
        var supprimes = Set(Bibliotheque.fusions.keys)

        /// Les corrections, ligne par ligne, dans l'ordre : `{ id, donnees }`.
        mutating func appliquer(_ lignes: [JSONValeur]) {
            for r in lignes {
                guard let brut = r["donnees"], brut.estVraiJS else { continue }
                let d = brut.objet ?? [:], id = MathJS.cle(r["id"])
                // Fusion : l'exercice est remplacé partout par un autre. Suppression : il quitte la bibliothèque. Dans
                // les deux cas il reste connu, pour que les séances qui l'utilisent s'affichent encore.
                let vers = MathJS.vrai(d["fusionneVers"]) ? MathJS.cle(d["fusionneVers"]) : nil
                redirections[id] = vers
                let retire = MathJS.vrai(d["supprime"]) || vers != nil
                if retire { supprimes.insert(id) } else { supprimes.remove(id) }
                let rang = base.firstIndex { $0.id == id }
                if retire {
                    if let rang {
                        let e = base.remove(at: rang)
                        if MathJS.vrai(d["supprime"]) { supprimesParAdmin.insert(id) }
                        if !retires.contains(where: { $0.id == id }) { retires.append(e) }
                    }
                    continue
                }
                guard let rang else {
                    // Un exercice de la bibliothèque restauré : il y revient.
                    if supprimesParAdmin.contains(id), let i = retires.firstIndex(where: { $0.id == id }) {
                        let e = retires.remove(at: i)
                        supprimesParAdmin.remove(id)
                        base.append(e.corrige(d))
                    }
                    continue
                }
                base[rang] = base[rang].corrige(d)
            }
            fusionner()
        }

        /// Les fusions de la bibliothèque (`appliquerFusionsBibliotheque`) : une décision de l'administration sur ces
        /// exercices passe avant — fusion vers un autre, suppression de la source ou de l'exercice gardé, fusion dans
        /// l'autre sens.
        mutating func fusionner() {
            for (source, cible) in Bibliotheque.fusionsDansLOrdre {
                let appliquee = redirections[source] == cible
                // L'administration a fusionné la source ailleurs : sa redirection reste.
                if redirections[source] != nil && !appliquee { continue }
                // Elle a supprimé la source : elle reste retirée, restaurable depuis Administration.
                if redirections[source] == nil && supprimes.contains(source) {
                    if ecartesParFusion.contains(source), retires.contains(where: { $0.id == source }) {
                        supprimesParAdmin.insert(source)
                        ecartesParFusion.remove(source)
                    }
                    continue
                }
                // Elle a fusionné l'exercice gardé dans la source, ou l'a supprimé : la fusion s'efface, la source revient.
                if redirections[cible] == source || (redirections[cible] == nil && supprimes.contains(cible)) {
                    if !appliquee { continue }
                    redirections[source] = nil
                    supprimes.remove(source)
                    if ecartesParFusion.contains(source), let i = retires.firstIndex(where: { $0.id == source }) {
                        let e = retires.remove(at: i)
                        ecartesParFusion.remove(source)
                        base.append(e)
                    }
                    continue
                }
                redirections[source] = cible
                supprimes.insert(source)
                if let rang = base.firstIndex(where: { $0.id == source }) {
                    let e = base.remove(at: rang)
                    ecartesParFusion.insert(source)
                    if !retires.contains(where: { $0.id == source }) { retires.append(e) }
                }
            }
        }
    }

    /// Les exercices des autres comptes tels qu'on les garde (`chargerExercicesCommunaute`) : les lignes de la table
    /// lue sans filtre, sans les siens ni ceux qui ont été supprimés.
    public static func communaute(_ lignes: [JSONValeur], moi: String) -> [JSONValeur] {
        lignes.compactMap { r in
            guard r["utilisateur"] != .texte(moi), var d = r["donnees"]?.objet, !MathJS.vrai(d["supprime"]) else { return nil }
            d["id"] = r["id"]
            return .objet(d)
        }
    }

    /// - Parameters:
    ///   - perso: les exercices créés par la personne ;
    ///   - communaute: ceux des autres comptes (`Bibliotheque.communaute`) ;
    ///   - corrections: les corrections de l'administration, telles que le serveur les rend (`{ id, donnees, maj }`).
    public init(perso: [JSONValeur] = [], communaute: [JSONValeur] = [], corrections: [JSONValeur] = []) {
        var etat = Etat()
        if !corrections.isEmpty { etat.appliquer(corrections) }
        let miens = perso.compactMap(Exercice.init(perso:))
        let mesIds = Set(miens.map(\.id))
        let autres = communaute.compactMap(Exercice.init(perso:)).filter { !mesIds.contains($0.id) }
        // Un exercice créé par quelqu'un, ou renommé par l'administration, se range parmi ceux de la bibliothèque à sa
        // place alphabétique ; ceux qui tombent au même endroit, dans l'ordre alphabétique entre eux.
        let origine: [String: Exercice] = corrections.isEmpty ? [:] : Bibliotheque.depart.reduce(into: [:]) { $0[$1.id] = $1 }
        var tous = etat.base + miens + autres
        let aRanger = tous.indices.filter { i in tous[i].perso || (origine[tous[i].id].map { $0.cle != tous[i].cle } ?? !corrections.isEmpty) }
        let ranges = aRanger.map { (rang: $0, place: Bibliotheque.rang(tous[$0].cle)) }.enumerated().sorted { a, b in
            if a.element.place != b.element.place { return a.element.place < b.element.place }
            let x = tous[a.element.rang].cle, y = tous[b.element.rang].cle
            if x != y { return x.compare(y, options: .numeric) == .orderedAscending }
            return a.offset < b.offset
        }
        for (suite, x) in ranges.enumerated() { tous[x.element.rang].ordre = Double(x.element.place) - 0.5 + Double(suite) * 1e-6 }
        tous = tous.filter { etat.redirections[$0.id] == nil && !etat.supprimes.contains($0.id) }
        exercices = tous
        parId = tous.reduce(into: [:]) { if $0[$1.id] == nil { $0[$1.id] = $1 } }
        retiresParId = corrections.isEmpty ? Bibliotheque.retiresDOrigine : etat.retires.reduce(into: [:]) { if $0[$1.id] == nil { $0[$1.id] = $1 } }
        redirections = etat.redirections
        supprimes = etat.supprimes
        siens = mesIds
    }

    /// L'exercice de cet identifiant (`trouverExercice`) : parmi ceux proposés, sinon parmi les retirés.
    public func trouver(_ id: String?) -> Exercice? {
        guard let id else { return nil }
        return parId[id] ?? retiresParId[id]
    }

    /// L'exercice qui a remplacé celui-ci après une ou plusieurs fusions (`cibleFusion`).
    public func cible(_ id: String) -> String {
        var v = id, n = 0
        while let suite = redirections[v], n < 10 {
            v = suite
            n += 1
        }
        return v
    }

    /// Le pas de charge d'un matériel (`incrementCharge`) : celui réglé dans le profil, sinon celui par défaut.
    public static func increment(_ materiel: String?, profil: [String: JSONValeur]) -> Double {
        let cle = materiel ?? "undefined"
        if let perso = profil["incrementsCharge"], perso.estVraiJS, let brut = perso[cle], !brut.estNul, brut != .texte("") {
            let v = brut.nombreJS
            if v.isFinite && v >= 0 { return v }
        }
        return materiels.first { $0.cle == cle }?.increment ?? 2.5
    }
}

// MARK: Les séries

/// Les calculs d'une série, à l'identique de l'appli web : ce qu'elle vaut, comment elle se dit.
public enum Series {
    public static let poidsCorpsRepere = 70.0
    /// Les types de série : clé, nom, lettre affichée à la place du numéro.
    public static let techniques: [(cle: String, nom: String, lettre: String)] = [
        ("echauffement", "Échauffement", "W"), ("degressif", "Dégressif", "D"), ("pyramidal", "Pyramidal", "P"), ("echec", "Échec", "É")
    ]
    public static func nomTechnique(_ t: String?) -> String? { techniques.first { $0.cle == t }?.nom }
    public static func lettreTechnique(_ t: String?) -> String? { techniques.first { $0.cle == t }?.lettre }

    /// `v == null || v === ''`.
    static func vide(_ v: JSONValeur?) -> Bool { v == nil || v == .nul || v == .texte("") }

    /// La charge maximale estimée sur une répétition (`unRmEstime`, formule d'Epley plafonnée à 15 répétitions).
    public static func unRm(_ poids: Double, _ reps: Double) -> Double {
        if !(poids > 0) || !(reps > 0) { return 0 }
        return reps == 1 ? poids : poids * (1 + MathJS.min(reps, 15) / 30)
    }

    /// Une durée en clair (`texteDuree`) : « 45 s », « 1 min 30 », « 12 min », « 1 h 05 ».
    public static func texteDuree(_ v: JSONValeur?) -> String { texteDuree(MathJS.nombre(v, ou: 0)) }
    public static func texteDuree(_ secondes: Double) -> String {
        let brut = MathJS.max(0, MathJS.arrondi(secondes.isNaN ? 0 : secondes))
        guard brut.isFinite, brut < 9e15 else { return JSONValeur.chaineJS(brut) + " s" }
        let sec = Int(brut)
        if sec < 60 { return "\(sec) s" }
        let h = sec / 3600, min = sec % 3600 / 60, reste = sec % 60
        func deux(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        if h != 0 { return "\(h) h \(deux(min))" }
        return "\(min) min" + (reste != 0 ? " " + deux(reste) : "")
    }

    /// Une durée tapée (`lireDuree`) : « 90 » (secondes), « 1:30 », « 1 min 30 », « 2 min ». `nil` si elle ne se lit pas.
    public static func lireDuree(_ texte: String?) -> Double? {
        var t = Repas.rogner(texte ?? "").lowercased()
        if let virgule = t.firstIndex(of: ",") { t.replaceSubrange(virgule...virgule, with: ".") }
        let u = Array(t.unicodeScalars)
        func chiffre(_ i: Int) -> Bool { i < u.count && u[i].value >= 0x30 && u[i].value <= 0x39 }
        func blancs(_ i: Int) -> Int { var j = i; while j < u.count, JSONValeur.estBlancJS(u[j]) { j += 1 }; return j }
        func suite(_ i: Int, _ mot: String) -> Int? {
            let m = Array(mot.unicodeScalars)
            guard i + m.count <= u.count, Array(u[i..<(i + m.count)]) == m else { return nil }
            return i + m.count
        }
        func entier(_ a: Int, _ b: Int) -> Double { Double(String(String.UnicodeScalarView(u[a..<b]))) ?? 0 }
        // Minutes, puis secondes : ^(\d{1,3})\s*(?::|min|mn|m|')\s*(\d{1,2})?\s*(?:s|sec|")?$
        var i = 0
        while chiffre(i) { i += 1 }
        if i >= 1 && i <= 3 {
            let apres = blancs(i)
            for separateur in [":", "min", "mn", "m", "'"] {
                guard let j0 = suite(apres, separateur) else { continue }
                let j = blancs(j0)
                var k = j
                while chiffre(k) { k += 1 }
                guard k - j <= 2 else { continue }
                let fin = blancs(k)
                for unite in ["", "s", "sec", "\""] where suite(fin, unite) == u.count {
                    return entier(0, i) * 60 + (k > j ? entier(j, k) : 0)
                }
            }
        }
        // Des secondes : ^(\d+(?:\.\d+)?)\s*(?:s|sec)?$
        guard i >= 1 else { return nil }
        var fin = i
        if fin < u.count, u[fin] == ".", chiffre(fin + 1) {
            fin += 1
            while chiffre(fin) { fin += 1 }
        }
        let reste = blancs(fin)
        for unite in ["", "s", "sec"] where suite(reste, unite) == u.count {
            return MathJS.arrondi(JSONValeur.nombreDepuisTexte(String(String.UnicodeScalarView(u[0..<fin]))))
        }
        return nil
    }

    /// Une série dite en clair, selon ce que l'exercice mesure (`texteSerie`) : « 60 kg × 8 », « 12 reps »,
    /// « +10 kg × 8 » (lest), « 45 s », « 20 kg · 45 s » (tenue chargée).
    public static func texte(_ exo: Exercice?, poids: JSONValeur?, reps: JSONValeur?) -> String {
        let m = Mesure(exo), p = MathJS.nombre(poids, ou: 0)
        let compte = vide(reps) ? "—" : m.temps ? texteDuree(reps) : (reps?.chaineJS ?? "")
        let lien = m.temps ? "·" : "×"
        if m.sansCharge { return p > 0 ? "+\(JSONValeur.nombreFr(p, decimales: 2)) kg \(lien) \(compte)" : m.temps ? compte : compte + " reps" }
        return "\(vide(poids) ? "—" : JSONValeur.nombreFr(p, decimales: 2)) kg \(lien) \(compte)"
    }

    /// Ce que vaut une série, pour comparer deux séries d'un même exercice (`valeurSerie`). Avec une charge : le 1RM
    /// estimé. Sans charge : le même calcul sur un poids de corps repère de 70 kg, plus le lest, sans plafond. Ce
    /// n'est pas une charge en kilos : à ne pas afficher.
    public static func valeur(_ exo: Exercice?, poids: JSONValeur?, reps: JSONValeur?) -> Double {
        let m = Mesure(exo), p = MathJS.nombre(poids, ou: 0), r = MathJS.nombre(reps, ou: 0)
        if !m.aPart { return unRm(p, r) }
        if !(r > 0) { return 0 }
        if m.sansCharge { return (poidsCorpsRepere + MathJS.max(0, p)) * (1 + r / 30) }
        return p > 0 ? p * (1 + r / 30) : 0
    }

    // MARK: Plage de répétitions, tempo

    /// Une plage de répétitions remise au propre (`normaliserPlage`) : « 8-12 », « 10 », « » si rien n'est écrit,
    /// `nil` si elle ne se lit pas.
    public static func normaliserPlage(_ v: JSONValeur?) -> String? {
        let t = Repas.rogner(v == nil || v == .nul ? "" : v!.chaineJS)
        if t.isEmpty { return "" }
        // ^(\d{1,3})(?:(?:\s*(?:-|–|—|à|a)\s*|\s+)(\d{1,3}))?$   (sans tenir compte de la casse)
        let u = Array(t.unicodeScalars)
        func chiffre(_ i: Int) -> Bool { i < u.count && u[i].value >= 0x30 && u[i].value <= 0x39 }
        func blanc(_ i: Int) -> Bool { i < u.count && JSONValeur.estBlancJS(u[i]) }
        func nombre(_ a: Int, _ b: Int) -> Double { Double(String(String.UnicodeScalarView(u[a..<b]))) ?? 0 }
        var i = 0
        while chiffre(i) { i += 1 }
        guard i >= 1 && i <= 3 else { return nil }
        var a = nombre(0, i), b = a
        if i < u.count {
            var j = i
            while blanc(j) { j += 1 }
            let espaces = j > i
            var lie = false
            if j < u.count, ["-", "–", "—", "à", "a", "À", "A"].contains(String(u[j])) {
                lie = true
                j += 1
                while blanc(j) { j += 1 }
            }
            guard lie || espaces else { return nil }
            var k = j
            while chiffre(k) { k += 1 }
            guard k - j >= 1, k - j <= 3, k == u.count else { return nil }
            b = nombre(j, k)
        }
        if a < 1 || b < 1 { return nil }
        if b < a { swap(&a, &b) }
        return a == b ? JSONValeur.chaineJS(a) : JSONValeur.chaineJS(a) + "-" + JSONValeur.chaineJS(b)
    }

    /// Le bas et le haut d'une plage (`lirePlageReps`), ou `nil` sans plage lisible.
    public static func plage(_ v: JSONValeur?) -> (min: Double, max: Double)? {
        guard let t = normaliserPlage(v), !t.isEmpty else { return nil }
        let p = t.split(separator: "-", omittingEmptySubsequences: false).map { JSONValeur.nombreDepuisTexte(String($0)) }
        let a = p[0], b = p.count > 1 ? p[1] : .nan
        return (a, b.isNaN || b == 0 ? a : b)
    }

    /// Une plage telle qu'elle s'affiche (`textePlage`) : « 8–12 », « 10 », ou rien.
    public static func textePlage(_ v: JSONValeur?) -> String {
        guard let p = plage(v) else { return "" }
        return p.min == p.max ? JSONValeur.chaineJS(p.min) : JSONValeur.chaineJS(p.min) + "–" + JSONValeur.chaineJS(p.max)
    }

    /// Un tempo remis au propre (`normaliserTempo`) : « 3-0-1-0 », « 30x0 » → « 3010 », « 30X0 » ; « » si rien
    /// n'est écrit, `nil` s'il ne se lit pas.
    public static func normaliserTempo(_ v: JSONValeur?) -> String? {
        let brut = MathJS.vrai(v) ? v!.chaineJS : ""
        let t = String(String.UnicodeScalarView(brut.uppercased().unicodeScalars.filter { s in
            !(JSONValeur.estBlancJS(s) || s == "-" || s == "/" || s == ".")
        }))
        if t.isEmpty { return "" }
        let u = Array(t.unicodeScalars)
        return u.count == 4 && u.allSatisfy { ($0.value >= 0x30 && $0.value <= 0x39) || $0 == "X" } ? t : nil
    }

    /// Les quatre temps d'un tempo, en clair (`resumeTempo`).
    public static func resumeTempo(_ tempo: String) -> String {
        let c = tempo.unicodeScalars.map { $0 == "X" ? "explosif" : "\($0) s" }
        guard c.count >= 4 else { return "" }
        return "Descente \(c[0]) · pause \(c[1]) · montée \(c[2]) · pause \(c[3])"
    }

    /// Le temps sous tension d'une répétition (`dureeRepTempo`), X compté pour une demi-seconde.
    public static func dureeRepTempo(_ tempo: String) -> Double {
        tempo.unicodeScalars.reduce(0) { $0 + ($1 == "X" ? 0.5 : Double(Int($1.value) - 0x30)) }
    }

    // MARK: Barre, repos

    public static let disques: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]

    /// Les disques à charger de chaque côté d'une barre olympique de 20 kg (`texteDisques`).
    public struct Barre: Equatable, Sendable {
        /// « Barre seule : 20 kg », « Barre seule (20 kg) » ou « Par côté : ».
        public let titre: String
        public let disques: [String]
        /// Ce qui ne se fait pas en disques (« + 0,6 kg »).
        public let reste: String
        /// La ligne entière, telle que l'appli web l'écrit.
        public var texte: String { titre + disques.joined() + reste }
    }

    public static func barre(_ total: JSONValeur?) -> Barre { barre(MathJS.nombre(total, ou: 0)) }
    public static func barre(_ total: Double) -> Barre {
        if total < 20 { return Barre(titre: "Barre seule : 20 kg", disques: [], reste: "") }
        var reste = MathJS.arrondi((total - 20) / 2 * 100) / 100
        if reste == 0 { return Barre(titre: "Barre seule (20 kg)", disques: [], reste: "") }
        var pris: [Double] = []
        for d in disques {
            while reste >= d - 1e-9 {
                pris.append(d)
                reste = MathJS.arrondi((reste - d) * 100) / 100
            }
        }
        return Barre(titre: "Par côté :", disques: pris.map { JSONValeur.nombreFr($0, decimales: 2) }, reste: reste > 0 ? "+ \(JSONValeur.nombreFr(reste, decimales: 2)) kg" : "")
    }

    /// Le minuteur de repos (`texteRepos`) : le temps qui reste, puis « + » le temps en plus.
    public static func texteRepos(_ sec: Double, cible: Double) -> String {
        let d = abs(cible - sec)
        let m = (d / 60).rounded(.down), s = d - m * 60
        let t = JSONValeur.chaineJS(m) + ":" + Texte.gauche(JSONValeur.chaineJS(s), 2, "0")
        return sec >= cible ? "+" + t : t
    }
}

/// Les textes, à la façon de JavaScript.
enum Texte {
    /// `String.padStart`.
    static func gauche(_ s: String, _ n: Int, _ c: Character) -> String {
        let manque = n - s.utf16.count
        return manque > 0 ? String(repeating: c, count: manque) + s : s
    }
}
