import Foundation

// MARK: Le coffre écrit en JSON

extension Coffre {
    /// Le coffre entier, tel qu'il est gardé sur l'appareil.
    public var json: JSONValeur {
        func nombres(_ d: [String: Double]) -> JSONValeur { .objet(d.mapValues { .nombre($0) }) }
        var j: [String: JSONValeur] = [
            "journees": .objet(journees), "profil": .objet(profil), "marques": nombres(marques), "curseurs": nombres(curseurs),
            "connus": .objet(connus.mapValues(nombres)), "bases": .objet(bases),
            "programmes": .liste(programmes), "seances": .liste(seances), "exercicesPerso": .liste(exercicesPerso),
            "tombes": .objet(tombes.mapValues(nombres)), "dernierReset": .nombre(dernierReset),
            "exercicesSupprimes": .liste(exercicesSupprimes.sorted().map { .texte($0) })
        ]
        if !corrections.isEmpty { j["corrections"] = .liste(corrections) }
        if !communaute.isEmpty { j["communaute"] = .liste(communaute) }
        if let s = seanceEnCours {
            j["seanceEnCours"] = s
            if !reposEnCours.isEmpty { j["reposEnCours"] = nombres(reposEnCours) }
        }
        if !defisGagnes.isEmpty { j["defisGagnes"] = .liste(defisGagnes) }
        if !rangsDefis.isEmpty { j["rangsDefis"] = nombres(rangsDefis) }
        return .objet(j)
    }

    public init(json j: JSONValeur) {
        func nombres(_ v: JSONValeur?) -> [String: Double] { (v?.objet ?? [:]).compactMapValues { $0.nombre } }
        self.init()
        journees = j["journees"]?.objet ?? [:]
        if let p = j["profil"]?.objet { profil = p }
        marques = nombres(j["marques"])
        curseurs = nombres(j["curseurs"])
        connus = (j["connus"]?.objet ?? [:]).mapValues { nombres($0) }
        bases = j["bases"]?.objet ?? [:]
        programmes = j["programmes"]?.liste ?? []
        seances = j["seances"]?.liste ?? []
        exercicesPerso = j["exercicesPerso"]?.liste ?? []
        tombes = (j["tombes"]?.objet ?? [:]).mapValues { nombres($0) }
        dernierReset = j["dernierReset"]?.nombre ?? 0
        exercicesSupprimes = Set((j["exercicesSupprimes"]?.liste ?? []).compactMap(\.texte))
        corrections = j["corrections"]?.liste ?? []
        communaute = j["communaute"]?.liste ?? []
        if let s = j["seanceEnCours"], s.estObjetSimple {
            seanceEnCours = s
            reposEnCours = nombres(j["reposEnCours"])
        }
        defisGagnes = j["defisGagnes"]?.liste ?? []
        rangsDefis = nombres(j["rangsDefis"])
    }

    /// Ce qui a changé de `ancien` à ce coffre, ou `nil` si rien : seulement les journées touchées, le profil s'il a
    /// bougé… C'est ce qui est ajouté au journal à chaque enregistrement — quelques centaines d'octets pour un repas
    /// noté, pas le compte entier.
    func difference(depuis ancien: Coffre) -> JSONValeur? {
        func nombres(_ d: [String: Double]) -> JSONValeur { .objet(d.mapValues { .nombre($0) }) }
        var d: [String: JSONValeur] = [:]
        /// Un dictionnaire de valeurs : les entrées neuves ou changées, et les clés retirées.
        func entrees(_ nom: String, _ avant: [String: JSONValeur], _ apres: [String: JSONValeur]) {
            if avant == apres { return }
            let changees = apres.filter { avant[$0.key] != $0.value }
            let otees = avant.keys.filter { apres[$0] == nil }.sorted()
            if !changees.isEmpty { d[nom] = .objet(changees) }
            if !otees.isEmpty { d[nom + "Otees"] = .liste(otees.map { .texte($0) }) }
        }
        entrees("journees", ancien.journees, journees)
        entrees("bases", ancien.bases, bases)
        if ancien.profil != profil { d["profil"] = .objet(profil) }
        if ancien.marques != marques { d["marques"] = nombres(marques) }
        if ancien.curseurs != curseurs { d["curseurs"] = nombres(curseurs) }
        if ancien.connus != connus {
            // Les versions connues du serveur : une table qui n'a fait que grandir n'écrit que ses nouvelles entrées.
            var plus: [String: JSONValeur] = [:], entieres: [String: JSONValeur] = [:]
            for (table, apres) in connus {
                let avant = ancien.connus[table] ?? [:]
                if avant == apres && ancien.connus[table] != nil { continue }
                if avant.keys.contains(where: { apres[$0] == nil }) || ancien.connus[table] == nil { entieres[table] = nombres(apres) } else {
                    plus[table] = nombres(apres.filter { avant[$0.key] != $0.value })
                }
            }
            let otees = ancien.connus.keys.filter { connus[$0] == nil }.sorted()
            if !plus.isEmpty { d["connusPlus"] = .objet(plus) }
            if !entieres.isEmpty { d["connusTables"] = .objet(entieres) }
            if !otees.isEmpty { d["connusOtees"] = .liste(otees.map { .texte($0) }) }
        }
        if ancien.programmes != programmes { d["programmes"] = .liste(programmes) }
        if ancien.seances != seances { d["seances"] = .liste(seances) }
        if ancien.exercicesPerso != exercicesPerso { d["exercicesPerso"] = .liste(exercicesPerso) }
        if ancien.tombes != tombes { d["tombes"] = .objet(tombes.mapValues(nombres)) }
        if ancien.dernierReset != dernierReset { d["dernierReset"] = .nombre(dernierReset) }
        if ancien.exercicesSupprimes != exercicesSupprimes { d["exercicesSupprimes"] = .liste(exercicesSupprimes.sorted().map { .texte($0) }) }
        if ancien.corrections != corrections { d["corrections"] = .liste(corrections) }
        if ancien.communaute != communaute { d["communaute"] = .liste(communaute) }
        // La séance en cours : écrite entière à chaque geste (quelques kilo-octets), `null` quand il n'y en a plus.
        if ancien.seanceEnCours != seanceEnCours { d["seanceEnCours"] = seanceEnCours ?? .nul }
        if ancien.reposEnCours != reposEnCours { d["reposEnCours"] = nombres(reposEnCours) }
        if ancien.defisGagnes != defisGagnes { d["defisGagnes"] = .liste(defisGagnes) }
        if ancien.rangsDefis != rangsDefis { d["rangsDefis"] = nombres(rangsDefis) }
        return d.isEmpty ? nil : .objet(d)
    }

    /// Rejoue un changement noté par `difference`.
    mutating func appliquer(_ d: JSONValeur) {
        func nombres(_ v: JSONValeur?) -> [String: Double] { (v?.objet ?? [:]).compactMapValues { $0.nombre } }
        func textes(_ v: JSONValeur?) -> [String] { (v?.liste ?? []).compactMap(\.texte) }
        for (k, v) in d["journees"]?.objet ?? [:] { journees[k] = v }
        for k in textes(d["journeesOtees"]) { journees.removeValue(forKey: k) }
        for (k, v) in d["bases"]?.objet ?? [:] { bases[k] = v }
        for k in textes(d["basesOtees"]) { bases.removeValue(forKey: k) }
        if let p = d["profil"]?.objet { profil = p }
        if d["marques"] != nil { marques = nombres(d["marques"]) }
        if d["curseurs"] != nil { curseurs = nombres(d["curseurs"]) }
        for (table, v) in d["connusTables"]?.objet ?? [:] { connus[table] = nombres(v) }
        for (table, v) in d["connusPlus"]?.objet ?? [:] { connus[table, default: [:]].merge(nombres(v)) { _, neuf in neuf } }
        for table in textes(d["connusOtees"]) { connus.removeValue(forKey: table) }
        if let l = d["programmes"]?.liste { programmes = l }
        if let l = d["seances"]?.liste { seances = l }
        if let l = d["exercicesPerso"]?.liste { exercicesPerso = l }
        if let t = d["tombes"]?.objet { tombes = t.mapValues { nombres($0) } }
        if let n = d["dernierReset"]?.nombre { dernierReset = n }
        if d["exercicesSupprimes"] != nil { exercicesSupprimes = Set(textes(d["exercicesSupprimes"])) }
        if let l = d["corrections"]?.liste { corrections = l }
        if let l = d["communaute"]?.liste { communaute = l }
        if let s = d["seanceEnCours"] { seanceEnCours = s.estObjetSimple ? s : nil }
        if d["reposEnCours"] != nil { reposEnCours = nombres(d["reposEnCours"]) }
        if let l = d["defisGagnes"]?.liste { defisGagnes = l }
        if d["rangsDefis"] != nil { rangsDefis = nombres(d["rangsDefis"]) }
    }
}

// MARK: Le stockage

/// Les données d'un compte gardées sur l'appareil, dans un dossier à lui.
///
/// Ce que la personne note ne doit jamais se perdre ni s'abîmer, même si l'app est tuée au pire moment. Deux sortes
/// de fichiers :
/// - une **photo** du compte entier (`instantane-N.json`), écrite d'un seul coup : elle existe en entier ou pas du tout ;
/// - un **journal** (`journal-N.jsonl`) : à chaque enregistrement, une ligne qui dit ce qui a changé depuis.
/// À l'ouverture, la photo est relue puis le journal rejoué. Une ligne coupée en route (l'app tuée pendant qu'elle
/// l'écrivait) est ignorée : on retrouve l'état d'avant cet enregistrement, entier, jamais un mélange. Quand le
/// journal a grossi, une nouvelle photo le remplace.
///
/// Rien n'est jamais effacé sur un doute : une photo illisible est mise de côté (`.illisible`), et l'app repart du
/// serveur.
@MainActor
public final class Stockage {
    public static let seuilJournal = 512 * 1024
    static let version = 1.0

    public let dossier: URL
    /// Ce qui est gardé sur l'appareil, tel qu'il sera relu à la prochaine ouverture.
    public private(set) var coffre: Coffre
    /// Les fichiers trouvés n'ont pas pu être relus : le compte repart de zéro sur cet appareil (et du serveur).
    public private(set) var repartiDeZero = false
    /// La dernière écriture a échoué (plus de place…) : ce qui a été noté depuis n'est pas encore sur l'appareil.
    public private(set) var erreur: String?

    /// Au-delà de cette taille de journal, une nouvelle photo est prise.
    var seuil = Stockage.seuilJournal
    /// L'écriture d'une ligne dans le journal, et celle d'une photo (les tests y glissent une panne).
    var ecrire: (FileHandle, Data) throws -> Void = { f, d in try f.write(contentsOf: d) }
    var ecrirePhoto: (Data, URL) throws -> Void = { d, url in try d.write(to: url, options: .atomic) }

    private var generation: Int
    private var journal: FileHandle?
    private var tailleJournal = 0
    private var journalDouteux = false
    private let fichiers = FileManager.default

    private func photo(_ g: Int) -> URL { dossier.appendingPathComponent("instantane-\(g).json") }
    private func journalDe(_ g: Int) -> URL { dossier.appendingPathComponent("journal-\(g).jsonl") }

    /// Les numéros des fichiers présents, d'une sorte (« instantane », « journal »).
    private static func numeros(_ dossier: URL, _ sorte: String, _ suffixe: String) -> [Int] {
        let noms = (try? FileManager.default.contentsOfDirectory(atPath: dossier.path)) ?? []
        return noms.compactMap { n in
            guard n.hasPrefix(sorte + "-"), n.hasSuffix(suffixe) else { return nil }
            return Int(n.dropFirst(sorte.count + 1).dropLast(suffixe.count))
        }.sorted()
    }

    /// Ce que disent les fichiers d'un dossier, sans y toucher.
    struct Lecture {
        var coffre = Coffre()
        /// La photo relue (0 : aucune), le dernier journal rejoué.
        var photo = 0
        var dernier = 0
        /// Les photos qui ne se relisent pas ; une ligne de journal coupée ; plusieurs journaux rejoués à la suite.
        var illisibles: [Int] = []
        var coupe = false
        var journauxRejoues = 0
        /// Des fichiers étaient là, mais rien n'a pu en être tiré.
        var perdu = false
        var neuf = false
    }

    static func lire(_ dossier: URL) -> Lecture {
        var l = Lecture()
        // La photo la plus récente qui se relit.
        let photos = numeros(dossier, "instantane", ".json")
        var trouvee = false
        for g in photos.reversed() {
            if let d = try? Data(contentsOf: dossier.appendingPathComponent("instantane-\(g).json")), let j = try? JSONValeur(donnees: d),
               j["v"]?.nombre == version, let c = j["coffre"], c.estObjetSimple {
                l.coffre = Coffre(json: c)
                l.photo = g
                trouvee = true
                break
            }
            l.illisibles.append(g)
        }
        let journaux = numeros(dossier, "journal", ".jsonl")
        guard trouvee else {
            // Aucune photo lisible : un dossier neuf, ou des fichiers dont il n'y a plus rien à tirer (un journal ne dit
            // que ce qui a changé depuis sa photo).
            l.neuf = photos.isEmpty && journaux.isEmpty
            l.perdu = !l.neuf
            return l
        }
        l.dernier = l.photo
        // Le journal de cette photo, et les suivants (l'app tuée pendant qu'elle prenait la photo d'après).
        for g in journaux where g >= l.photo {
            l.dernier = max(l.dernier, g)
            l.journauxRejoues += 1
            guard let d = try? Data(contentsOf: dossier.appendingPathComponent("journal-\(g).jsonl")) else { continue }
            var debut = d.startIndex
            while debut < d.endIndex {
                // Une ligne sans fin de ligne, ou qui ne se relit pas : l'écriture a été coupée, on s'arrête là.
                guard let fin = d[debut...].firstIndex(of: 0x0A), let ligne = try? JSONValeur(donnees: Data(d[debut..<fin])),
                      ligne["v"]?.nombre == version, let c = ligne["c"] else {
                    l.coupe = true
                    return l
                }
                l.coffre.appliquer(c)
                debut = d.index(after: fin)
            }
        }
        return l
    }

    /// Ce qui est gardé dans un dossier, relu sans rien y changer.
    public static func relire(dossier: URL) -> Coffre { lire(dossier).coffre }

    /// Ouvre le stockage d'un compte (le crée s'il n'existe pas) et relit ce qui y est gardé.
    public init(dossier: URL) throws {
        self.dossier = dossier
        try fichiers.createDirectory(at: dossier, withIntermediateDirectories: true)
        let l = Stockage.lire(dossier)
        coffre = l.coffre
        generation = max(l.dernier, Stockage.numeros(dossier, "instantane", ".json").last ?? 0, Stockage.numeros(dossier, "journal", ".jsonl").last ?? 0)
        repartiDeZero = l.perdu
        // Rien n'est effacé sur un doute : ce qui ne se relit pas est mis de côté.
        let cote = ".illisible-\(Int(Date().timeIntervalSince1970))"
        for g in l.illisibles { try? fichiers.moveItem(at: photo(g), to: dossier.appendingPathComponent("instantane-\(g).json" + cote)) }
        if l.perdu {
            for g in Stockage.numeros(dossier, "journal", ".jsonl") { try? fichiers.moveItem(at: journalDe(g), to: dossier.appendingPathComponent("journal-\(g).jsonl" + cote)) }
        }
        // Dossier neuf, ligne coupée, photo abîmée, plusieurs journaux à la suite : une photo neuve et un journal propre.
        if l.neuf || l.perdu || l.coupe || !l.illisibles.isEmpty || l.journauxRejoues > 1 {
            try photographier()
        } else {
            try ouvrirJournal()
            nettoyer()
        }
    }

    /// Garde ce coffre : ajoute au journal ce qui a changé depuis le dernier enregistrement. Rien à écrire si rien n'a
    /// changé. Ne lève pas d'erreur (l'app continue) : `erreur` dit si l'écriture a échoué, et la prochaine réessaie.
    public func garder(_ nouveau: Coffre) {
        guard let d = nouveau.difference(depuis: coffre) else { return }
        do {
            if journalDouteux {
                // Une écriture a échoué en route : le journal finit peut-être sur une ligne coupée, et rien ne doit
                // s'écrire derrière elle (ce serait perdu à la relecture). On repart d'une photo.
                let ancien = coffre
                coffre = nouveau
                do { try photographier() } catch {
                    coffre = ancien
                    throw error
                }
            } else {
                if journal == nil { try ouvrirJournal() }
                let ligne = Data((JSONValeur.objet(["v": .nombre(Stockage.version), "c": d]).json + "\n").utf8)
                if let f = journal { try ecrire(f, ligne) }
                tailleJournal += ligne.count
                coffre = nouveau
                if tailleJournal > seuil { try photographier() }
            }
            journalDouteux = false
            erreur = nil
        } catch {
            // L'état gardé reste l'ancien : le prochain enregistrement reprendra tout ce qui manque.
            self.erreur = "\(error)"
            journalDouteux = true
            try? journal?.close()
            journal = nil
        }
    }

    /// Fait descendre sur le disque ce qui est encore en mémoire du système (à l'entrée en arrière-plan).
    public func vider() {
        try? journal?.synchronize()
    }

    /// Prend une photo du compte et repart d'un journal vide. L'ancienne photo et son journal ne sont retirés qu'une
    /// fois la nouvelle écrite en entier.
    public func photographier() throws {
        let suivante = generation + 1
        let donnees = Data(JSONValeur.objet(["v": .nombre(Stockage.version), "coffre": coffre.json]).json.utf8)
        try ecrirePhoto(donnees, photo(suivante))
        proteger(photo(suivante))
        try? journal?.close()
        journal = nil
        generation = suivante
        try ouvrirJournal()
        nettoyer()
    }

    private func ouvrirJournal() throws {
        let url = journalDe(generation)
        if !fichiers.fileExists(atPath: url.path) {
            _ = fichiers.createFile(atPath: url.path, contents: nil)
            proteger(url)
        }
        let f = try FileHandle(forWritingTo: url)
        tailleJournal = Int(try f.seekToEnd())
        journal = f
    }

    /// Retire les photos et journaux d'avant la génération en cours.
    private func nettoyer() {
        guard fichiers.fileExists(atPath: photo(generation).path) else { return }
        for g in Stockage.numeros(dossier, "instantane", ".json") where g < generation { try? fichiers.removeItem(at: photo(g)) }
        for g in Stockage.numeros(dossier, "journal", ".jsonl") where g < generation { try? fichiers.removeItem(at: journalDe(g)) }
    }

    /// Sur iPhone, les fichiers restent lisibles téléphone verrouillé une fois qu'il a été déverrouillé depuis son
    /// allumage : une synchronisation en arrière-plan doit pouvoir les lire.
    private func proteger(_ url: URL) {
        #if os(iOS)
        try? fichiers.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: url.path)
        #endif
    }

    /// Efface tout ce qui est gardé pour ce compte sur l'appareil (suppression du compte).
    public static func effacer(dossier: URL) throws {
        if FileManager.default.fileExists(atPath: dossier.path) { try FileManager.default.removeItem(at: dossier) }
    }
}
