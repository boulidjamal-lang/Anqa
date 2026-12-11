import Foundation

/// Les noms d'utilisateur : leur forme, et ce qu'on refuse (`normaliserPseudo`, `erreurFormatPseudo`, `pseudoInterdit`).
/// Les mêmes listes sont dans le SQL du serveur, qui refuse aussi : même si on contournait l'app.
public enum Pseudo {
    /// Un nom écrit comme le serveur le garde : sans espaces autour, en minuscules, sans arobase au début.
    public static func normaliser(_ v: String) -> String {
        var t = Substring(v)
        while let c = t.unicodeScalars.first, JSONValeur.estBlancJS(c) { t = t.dropFirst() }
        while let c = t.unicodeScalars.last, JSONValeur.estBlancJS(c) { t = t.dropLast() }
        t = Substring(t.lowercased())
        while t.hasPrefix("@") { t = t.dropFirst() }
        return String(t)
    }

    /// 3 à 20 caractères : lettres minuscules, chiffres, point ou tiret bas.
    static func formeValide(_ p: String) -> Bool {
        let n = p.unicodeScalars.count
        return (3...20).contains(n) && p.unicodeScalars.allSatisfy { ($0.value >= 0x61 && $0.value <= 0x7A) || ($0.value >= 0x30 && $0.value <= 0x39) || $0 == "_" || $0 == "." }
    }

    public static let erreurLongueur = "3 à 20 caractères : lettres minuscules, chiffres, point ou tiret bas (sans espace ni accent)."
    public static let erreurInterdit = "Ce nom d'utilisateur n'est pas autorisé (offensant, dégradant ou réservé). Choisis-en un autre."
    public static let erreurVide = "Choisis un nom d'utilisateur."

    /// Vide si le nom convient, sinon la phrase qui dit pourquoi.
    public static func erreurFormat(_ p: String) -> String {
        if p.isEmpty { return erreurVide }
        if !formeValide(p) { return erreurLongueur }
        if interdit(p) { return erreurInterdit }
        return ""
    }

    /// Un nom comparé sans ses accents, avec les chiffres qui imitent des lettres remplacés (0→o, 1→i, 3→e, 4→a, 5→s,
    /// 7→t, 8→b, @→a, $→s), sans ponctuation, les lettres répétées réduites à une seule (`formeNormaliseePseudo`).
    static func forme(_ s: String) -> String {
        let imitations: [Unicode.Scalar: Character] = ["0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "8": "b", "@": "a", "$": "s"]
        var sortie = "", derniere: Character?
        for u in s.lowercased().decomposedStringWithCanonicalMapping.unicodeScalars {
            if u.value >= 0x300 && u.value <= 0x36F { continue }
            let c: Character
            if let i = imitations[u] { c = i } else if (u.value >= 0x61 && u.value <= 0x7A) || (u.value >= 0x30 && u.value <= 0x39) { c = Character(u) } else { continue }
            if c == derniere { continue }
            sortie.append(c)
            derniere = c
        }
        return sortie
    }

    /// Refusés s'ils apparaissent n'importe où dans le nom (des mots assez longs pour ne bloquer aucun nom innocent).
    static let partiel: [String] = [
        "connard", "connasse", "salope", "salaud", "encule", "batard", "putain", "niquer", "niquetamere", "tamere",
        "fdp", "filsdepute", "pouffiasse", "poufiasse", "grognasse", "branleur", "branlette", "suceur", "suceuse",
        "couille", "nichon", "enfoire", "abruti", "negre", "negro", "bougnoul", "youpin", "chinetoque", "bamboula",
        "gouine", "travelo", "tarlouze", "tapette", "pedophile", "violeur", "hitler", "siegheil", "heilhitler",
        "nazisme", "terroriste", "inceste", "merdeux", "tafiole", "sale arabe", "salearabe", "salenoir", "salejuif",
        "fuck", "fack", "fvck", "phuck", "fukyou", "fckyou", "bitch", "biatch", "cunt", "nigger", "nigga", "faggot",
        "whore", "slut", "pussy", "asshole", "bastard", "rapist", "tranny", "porno", "motherfucker", "dickhead",
        "jerkoff", "cumshot", "blowjob"
    ]
    /// Refusés seulement si c'est le nom entier, un de ses morceaux séparés par « . » ou « _ », ou le nom sans ses
    /// chiffres (des mots courts qui vivent dans des mots innocents : « con » dans « constant »). Y figurent aussi
    /// les noms réservés.
    static let exact: [String] = [
        "con", "conne", "pute", "pd", "pede", "pedale", "ntm", "nique", "bite", "zizi", "chatte", "cul", "chier",
        "merde", "catin", "trainee", "mongol", "mongole", "debile", "attarde", "cretin", "raton", "bicot", "nazi",
        "nazis", "pedo", "viol", "sexe", "sex", "xxx", "porn", "retard", "fag", "dick", "cock", "fck", "fuk", "kkk",
        "kike", "spic", "chink", "dyke", "rape", "shit", "tits", "anus", "penis", "vagin", "admin", "administrateur",
        "moderateur", "modo", "support", "anqa", "anqaa", "askesis", "claude", "root", "system", "systeme",
        "officiel", "official", "staff", "equipe", "team"
    ]
    /// Un mot partiel trop court une fois normalisé bloquerait des noms innocents : il est écarté.
    private static let partielNormalise: [String] = partiel.map(forme).filter { $0.count >= 4 }
    private static let exactNormalise: Set<String> = Set(exact.map(forme))

    /// Les mots exacts qui ne sont que des insultes : sans les noms réservés (« team », « support »… sont des mots normaux dans une phrase).
    private static let exactTexte: Set<String> = Set(exact.prefix(upTo: exact.firstIndex(of: "admin") ?? exact.endIndex).map(forme))

    /// Ce texte libre (la bio du profil) est-il refusé (`texteInterdit`) ? Les mêmes insultes qu'un nom, mais pas les noms réservés.
    public static func texteInterdit(_ t: String) -> Bool {
        let brut = t.lowercased()
        if brut.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return false }
        let tout = forme(brut)
        if partielNormalise.contains(where: { tout.contains($0) }) { return true }
        let separateurs = CharacterSet(charactersIn: ".,;:!?'’\"()-_/").union(.whitespacesAndNewlines)
        return brut.components(separatedBy: separateurs).map(forme).contains { f in !f.isEmpty && (exactTexte.contains(f) || partielNormalise.contains(where: { f.contains($0) })) }
    }

    /// Ce nom est-il refusé (`pseudoInterdit`) ?
    public static func interdit(_ p: String) -> Bool {
        let brut = p.lowercased()
        var formes = [forme(brut), forme(String(brut.filter { !($0.isASCII && $0.isNumber) }))]
        formes += brut.split(whereSeparator: { $0 == "." || $0 == "_" }).map { forme(String($0)) }
        for f in formes where !f.isEmpty {
            if exactNormalise.contains(f) { return true }
            if partielNormalise.contains(where: { f.contains($0) }) { return true }
        }
        return false
    }
}
