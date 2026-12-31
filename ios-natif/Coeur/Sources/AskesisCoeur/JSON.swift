import Foundation

/// Une valeur JSON, telle que l'appli web la garde et l'envoie au serveur.
///
/// Les données d'Askēsis (journées, profil, séances, programmes) sont des objets JSON libres : l'appli web y ajoute
/// des champs au fil des versions. L'app iPhone ne les fige donc pas dans des structures : elle garde tout, y compris
/// ce qu'elle ne connaît pas, pour ne jamais effacer ce qu'un autre appareil a écrit.
///
/// « Absent » (la clé n'existe pas, `undefined` en JavaScript) se dit `nil` ; `null` se dit `.nul`.
public enum JSONValeur: Equatable, Hashable, Sendable {
    case nul
    case bool(Bool)
    case nombre(Double)
    case texte(String)
    case liste([JSONValeur])
    case objet([String: JSONValeur])

    // MARK: Accès

    public var objet: [String: JSONValeur]? { if case .objet(let o) = self { return o }; return nil }
    public var liste: [JSONValeur]? { if case .liste(let l) = self { return l }; return nil }
    public var texte: String? { if case .texte(let t) = self { return t }; return nil }
    public var bool: Bool? { if case .bool(let b) = self { return b }; return nil }
    public var estNul: Bool { if case .nul = self { return true }; return false }

    /// Ce que JavaScript tient pour vrai (`if (v)`) : tout sauf `null`, `false`, 0, NaN et le texte vide.
    public var estVraiJS: Bool {
        switch self {
        case .nul: return false
        case .bool(let b): return b
        case .nombre(let n): return n != 0 && !n.isNaN
        case .texte(let t): return !t.isEmpty
        case .liste, .objet: return true
        }
    }

    /// `Number(v)` de JavaScript, à l'identique : un nombre, vrai/faux (1/0), `null` (0), un texte qui en est un
    /// (blancs autour, `0x…`, `1e3`, vide = 0), une liste (lue comme son texte : `[5]` vaut 5). Le reste est NaN.
    public var nombreJS: Double {
        switch self {
        case .nombre(let n): return n
        case .bool(let b): return b ? 1 : 0
        case .nul: return 0
        case .texte(let t): return JSONValeur.nombreDepuisTexte(t)
        case .liste: return JSONValeur.nombreDepuisTexte(chaineJS)
        case .objet: return .nan
        }
    }

    /// `Number(v) || 0` : ce qui n'est pas un nombre vaut 0.
    public var nombreOuZero: Double {
        let n = nombreJS
        return n.isNaN || n == 0 ? 0 : n
    }

    /// Le nombre, ou `nil` quand JavaScript dirait NaN.
    public var nombre: Double? {
        let n = nombreJS
        return n.isNaN ? nil : n
    }

    /// `String(v)` de JavaScript : le texte tel quel, `null`, `true`, un nombre comme JavaScript l'écrit, une liste
    /// par ses éléments séparés de virgules (`null` y est vide), un objet `[object Object]`.
    public var chaineJS: String {
        switch self {
        case .nul: return "null"
        case .bool(let b): return b ? "true" : "false"
        case .nombre(let n): return JSONValeur.chaineJS(n)
        case .texte(let t): return t
        case .liste(let l): return l.map { $0.estNul ? "" : $0.chaineJS }.joined(separator: ",")
        case .objet: return "[object Object]"
        }
    }

    public subscript(cle: String) -> JSONValeur? {
        get { objet?[cle] }
        set {
            guard case .objet(var o) = self else { return }
            o[cle] = newValue
            self = .objet(o)
        }
    }

    /// Un objet simple (ni liste, ni `null`) : `estObjetSimple` de l'appli web.
    public var estObjetSimple: Bool { if case .objet = self { return true }; return false }

    // MARK: Lecture

    public enum Erreur: Error, Equatable { case illisible(Int) }

    public init(json: String) throws {
        var lecteur = Lecteur(Array(json.utf8))
        lecteur.blancs()
        self = try lecteur.valeur()
        lecteur.blancs()
        if lecteur.i != lecteur.o.count { throw Erreur.illisible(lecteur.i) }
    }

    public init(donnees: Data) throws {
        var lecteur = Lecteur(Array(donnees))
        lecteur.blancs()
        self = try lecteur.valeur()
        lecteur.blancs()
        if lecteur.i != lecteur.o.count { throw Erreur.illisible(lecteur.i) }
    }

    /// Les clés du premier objet d'un texte JSON, dans l'ordre où JavaScript les énumère (`Object.keys`) : celui où
    /// elles sont écrites, les clés entières d'abord. Une valeur JSON lue ici ne garde pas cet ordre ; il compte
    /// quand on reconnaît les colonnes d'une table à leur nom (la première qui convient l'emporte).
    public static func clesDuPremierObjet(donnees: Data) -> [String]? {
        var lecteur = Lecteur(Array(donnees))
        lecteur.noterCles = true
        lecteur.blancs()
        guard (try? lecteur.valeur()) != nil else { return nil }
        return lecteur.premieresCles.map(MathJS.ordreDesCles)
    }

    private struct Lecteur {
        let o: [UInt8]
        var i = 0
        /// Pour `clesDuPremierObjet` : les clés du premier objet rencontré, dans l'ordre du texte.
        var noterCles = false
        var premieresCles: [String]?
        init(_ octets: [UInt8]) { o = octets }

        mutating func blancs() {
            while i < o.count, o[i] == 0x20 || o[i] == 0x0A || o[i] == 0x0D || o[i] == 0x09 { i += 1 }
        }

        mutating func valeur() throws -> JSONValeur {
            guard i < o.count else { throw Erreur.illisible(i) }
            switch o[i] {
            case UInt8(ascii: "{"): return try objet()
            case UInt8(ascii: "["): return try liste()
            case UInt8(ascii: "\""): return .texte(try texte())
            case UInt8(ascii: "t"): try mot("true"); return .bool(true)
            case UInt8(ascii: "f"): try mot("false"); return .bool(false)
            case UInt8(ascii: "n"): try mot("null"); return .nul
            default: return .nombre(try nombre())
            }
        }

        mutating func mot(_ m: String) throws {
            let u = Array(m.utf8)
            guard i + u.count <= o.count, Array(o[i..<(i + u.count)]) == u else { throw Erreur.illisible(i) }
            i += u.count
        }

        /// Un nombre comme `JSON.parse` le lit : `-?(0|[1-9]\d*)(\.\d+)?([eE][+-]?\d+)?` — ni zéro devant (`01`), ni
        /// point seul (`.5`, `1.`), ni plus (`+1`).
        mutating func nombre() throws -> Double {
            let debut = i
            func chiffres() -> Int {
                let d = i
                while i < o.count, o[i] >= 0x30 && o[i] <= 0x39 { i += 1 }
                return i - d
            }
            if i < o.count, o[i] == UInt8(ascii: "-") { i += 1 }
            if i < o.count, o[i] == 0x30 { i += 1 } else if chiffres() == 0 { throw Erreur.illisible(debut) }
            if i < o.count, o[i] == UInt8(ascii: ".") {
                i += 1
                if chiffres() == 0 { throw Erreur.illisible(debut) }
            }
            if i < o.count, o[i] == UInt8(ascii: "e") || o[i] == UInt8(ascii: "E") {
                i += 1
                if i < o.count, o[i] == UInt8(ascii: "+") || o[i] == UInt8(ascii: "-") { i += 1 }
                if chiffres() == 0 { throw Erreur.illisible(debut) }
            }
            guard let s = String(bytes: o[debut..<i], encoding: .utf8), let n = Double(s) else { throw Erreur.illisible(debut) }
            return n
        }

        mutating func hex4() throws -> UInt16 {
            guard i + 4 <= o.count, let s = String(bytes: o[i..<(i + 4)], encoding: .utf8), let v = UInt16(s, radix: 16) else { throw Erreur.illisible(i) }
            i += 4
            return v
        }

        mutating func texte() throws -> String {
            i += 1   // guillemet ouvrant
            var unites: [UInt16] = []
            var brut: [UInt8] = []
            func vider(_ brut: inout [UInt8], dans unites: inout [UInt16]) {
                if brut.isEmpty { return }
                unites.append(contentsOf: Array(String(decoding: brut, as: UTF8.self).utf16))
                brut.removeAll(keepingCapacity: true)
            }
            while true {
                guard i < o.count else { throw Erreur.illisible(i) }
                let c = o[i]
                if c == UInt8(ascii: "\"") { i += 1; break }
                if c == UInt8(ascii: "\\") {
                    vider(&brut, dans: &unites)
                    i += 1
                    guard i < o.count else { throw Erreur.illisible(i) }
                    let e = o[i]
                    i += 1
                    switch e {
                    case UInt8(ascii: "\""): unites.append(0x22)
                    case UInt8(ascii: "\\"): unites.append(0x5C)
                    case UInt8(ascii: "/"): unites.append(0x2F)
                    case UInt8(ascii: "b"): unites.append(0x08)
                    case UInt8(ascii: "f"): unites.append(0x0C)
                    case UInt8(ascii: "n"): unites.append(0x0A)
                    case UInt8(ascii: "r"): unites.append(0x0D)
                    case UInt8(ascii: "t"): unites.append(0x09)
                    case UInt8(ascii: "u"): unites.append(try hex4())
                    default: throw Erreur.illisible(i)
                    }
                } else {
                    // Un retour à la ligne ou une tabulation dans un texte : `JSON.parse` le refuse.
                    if c < 0x20 { throw Erreur.illisible(i) }
                    brut.append(c)
                    i += 1
                }
            }
            vider(&brut, dans: &unites)
            // Un demi-couple isolé (texte mal formé) devient le caractère de remplacement, comme partout ailleurs.
            return String(decoding: unites, as: UTF16.self)
        }

        mutating func liste() throws -> JSONValeur {
            i += 1
            var l: [JSONValeur] = []
            blancs()
            if i < o.count, o[i] == UInt8(ascii: "]") { i += 1; return .liste(l) }
            while true {
                blancs()
                l.append(try valeur())
                blancs()
                guard i < o.count else { throw Erreur.illisible(i) }
                if o[i] == UInt8(ascii: ",") { i += 1; continue }
                if o[i] == UInt8(ascii: "]") { i += 1; return .liste(l) }
                throw Erreur.illisible(i)
            }
        }

        mutating func objet() throws -> JSONValeur {
            i += 1
            var d: [String: JSONValeur] = [:]
            // Le premier objet ouvert est celui dont on note les clés (pas un objet qu'il contient).
            let note = noterCles && premieresCles == nil
            var ordre: [String] = []
            if note { premieresCles = [] }
            blancs()
            if i < o.count, o[i] == UInt8(ascii: "}") { i += 1; return .objet(d) }
            while true {
                blancs()
                guard i < o.count, o[i] == UInt8(ascii: "\"") else { throw Erreur.illisible(i) }
                let cle = try texte()
                blancs()
                guard i < o.count, o[i] == UInt8(ascii: ":") else { throw Erreur.illisible(i) }
                i += 1
                blancs()
                if note && d[cle] == nil { ordre.append(cle) }
                d[cle] = try valeur()   // clé répétée : la dernière gagne, comme JSON.parse
                blancs()
                guard i < o.count else { throw Erreur.illisible(i) }
                if o[i] == UInt8(ascii: ",") { i += 1; continue }
                if o[i] == UInt8(ascii: "}") {
                    i += 1
                    if note { premieresCles = ordre }
                    return .objet(d)
                }
                throw Erreur.illisible(i)
            }
        }
    }

    // MARK: Écriture

    /// L'écriture canonique de l'appli web (`canonique`) : clés triées à toutes les profondeurs, sans espace.
    /// Deux valeurs sont « les mêmes » pour la synchro quand leurs écritures canoniques sont identiques.
    /// `nil` (absent) s'écrit `null`, comme `canonique(undefined)`.
    public static func canonique(_ v: JSONValeur?) -> String {
        var s = ""
        ecrire(v ?? .nul, dans: &s)
        return s
    }

    public var canonique: String { JSONValeur.canonique(self) }

    /// Le JSON à garder ou à envoyer (mêmes règles que la forme canonique : l'ordre des clés n'a pas de sens).
    public var json: String { JSONValeur.canonique(self) }

    private static func ecrire(_ v: JSONValeur, dans s: inout String) {
        switch v {
        case .nul: s += "null"
        case .bool(let b): s += b ? "true" : "false"
        case .nombre(let n): s += texteJS(n)
        case .texte(let t): ecrireTexte(t, dans: &s)
        case .liste(let l):
            s += "["
            var premier = true
            for x in l {
                if !premier { s += "," }
                premier = false
                ecrire(x, dans: &s)
            }
            s += "]"
        case .objet(let o):
            s += "{"
            var premier = true
            for cle in clesTriees(o) {
                if !premier { s += "," }
                premier = false
                ecrireTexte(cle, dans: &s)
                s += ":"
                ecrire(o[cle]!, dans: &s)
            }
            s += "}"
        }
    }

    /// Les clés dans l'ordre de `Array.prototype.sort()` : par unités UTF-16, pas par ordre alphabétique d'une langue.
    public static func clesTriees(_ o: [String: JSONValeur]) -> [String] {
        o.keys.sorted { $0.utf16.lexicographicallyPrecedes($1.utf16) }
    }

    /// `JSON.stringify` d'un texte.
    public static func ecrireTexte(_ t: String, dans s: inout String) {
        s += "\""
        for u in t.unicodeScalars {
            switch u.value {
            case 0x22: s += "\\\""
            case 0x5C: s += "\\\\"
            case 0x08: s += "\\b"
            case 0x0C: s += "\\f"
            case 0x0A: s += "\\n"
            case 0x0D: s += "\\r"
            case 0x09: s += "\\t"
            case 0..<0x20:
                let h = String(u.value, radix: 16)
                s += "\\u" + String(repeating: "0", count: 4 - h.count) + h
            default: s.unicodeScalars.append(u)
            }
        }
        s += "\""
    }

    /// Les chiffres significatifs les plus courts qui redonnent ce nombre (même règle que JavaScript), tirés de
    /// l'écriture de Swift (« 123.456 », « 1e-05 », « 1.2345e+20 », « 100.0 »), et `n`, la position de la virgule
    /// comptée depuis le début des chiffres : valeur = 0,chiffres × 10^n. Pour un nombre fini, positif ou nul.
    static func chiffresLesPlusCourts(_ x: Double) -> (chiffres: String, n: Int) {
        let brut = "\(x)"
        var mantisse = brut
        var exposant = 0
        if let e = brut.firstIndex(where: { $0 == "e" || $0 == "E" }) {
            mantisse = String(brut[brut.startIndex..<e])
            exposant = Int(brut[brut.index(after: e)...]) ?? 0
        }
        var entier = mantisse
        var fraction = ""
        if let p = mantisse.firstIndex(of: ".") {
            entier = String(mantisse[mantisse.startIndex..<p])
            fraction = String(mantisse[mantisse.index(after: p)...])
        }
        var chiffres = entier + fraction
        var n = entier.count + exposant
        while chiffres.hasPrefix("0") && chiffres.count > 1 { chiffres.removeFirst(); n -= 1 }
        while chiffres.hasSuffix("0") && chiffres.count > 1 { chiffres.removeLast() }
        return (chiffres, n)
    }

    /// Un nombre écrit à la française, comme `toLocaleString('fr-FR', { maximumFractionDigits })` : virgule, milliers
    /// séparés par une espace insécable, pas de zéros inutiles. L'arrondi se fait sur l'écriture décimale du nombre
    /// (1,005 donne 1,01 à deux décimales, là où un calcul en binaire donnerait 1), la moitié vers le haut.
    public static func nombreFr(_ x: Double, decimales: Int = 1) -> String {
        if x.isNaN { return "NaN" }
        if x.isInfinite { return x < 0 ? "-∞" : "∞" }
        let negatif = x.sign == .minus
        let (chiffres, n) = chiffresLesPlusCourts(abs(x))
        let d = Array(chiffres.utf8).map { Int($0) - 48 }
        // Le nombre compté en unités de 10^-decimales : les `e` premiers chiffres, arrondis d'après le suivant.
        let e = n + max(0, decimales)
        var unites: [Int] = e <= 0 ? [0] : (0..<e).map { $0 < d.count ? d[$0] : 0 }
        if e >= 0 && e < d.count && d[e] >= 5 {
            var i = unites.count - 1
            while i >= 0 && unites[i] == 9 { unites[i] = 0; i -= 1 }
            if i >= 0 { unites[i] += 1 } else { unites.insert(1, at: 0) }
        }
        while unites.count <= max(0, decimales) { unites.insert(0, at: 0) }
        var entier = unites.prefix(unites.count - max(0, decimales)).map(String.init).joined()
        var fraction = unites.suffix(max(0, decimales)).map(String.init).joined()
        while fraction.hasSuffix("0") { fraction.removeLast() }
        while entier.count > 1 && entier.hasPrefix("0") { entier.removeFirst() }
        var groupes: [String] = []
        while entier.count > 3 {
            groupes.insert(String(entier.suffix(3)), at: 0)
            entier.removeLast(3)
        }
        groupes.insert(entier, at: 0)
        return (negatif ? "-" : "") + groupes.joined(separator: "\u{a0}") + (fraction.isEmpty ? "" : "," + fraction)
    }

    /// Un nombre écrit comme JavaScript l'écrit (`String(n)`, donc `JSON.stringify`) : `1` et non `1.0`,
    /// `1e+21`, `1e-7`. NaN et l'infini s'écrivent `null`.
    public static func texteJS(_ x: Double) -> String {
        if x.isNaN || x.isInfinite { return "null" }
        if x == 0 { return "0" }
        let negatif = x < 0
        let (chiffres, n) = chiffresLesPlusCourts(abs(x))
        let k = chiffres.count
        var s: String
        if k <= n && n <= 21 {
            s = chiffres + String(repeating: "0", count: n - k)
        } else if 0 < n && n <= 21 {
            let coupe = chiffres.index(chiffres.startIndex, offsetBy: n)
            s = chiffres[chiffres.startIndex..<coupe] + "." + chiffres[coupe...]
        } else if -6 < n && n <= 0 {
            s = "0." + String(repeating: "0", count: -n) + chiffres
        } else {
            let e = n - 1
            let signe = e < 0 ? "-" : "+"
            if k == 1 {
                s = chiffres + "e" + signe + String(abs(e))
            } else {
                let coupe = chiffres.index(after: chiffres.startIndex)
                s = chiffres[chiffres.startIndex..<coupe] + "." + chiffres[coupe...] + "e" + signe + String(abs(e))
            }
        }
        return negatif ? "-" + s : s
    }

    /// `String(n)` : comme `texteJS`, mais NaN et l'infini gardent leur nom (`JSON.stringify` en fait `null`).
    public static func chaineJS(_ x: Double) -> String {
        if x.isNaN { return "NaN" }
        if x.isInfinite { return x < 0 ? "-Infinity" : "Infinity" }
        return texteJS(x)
    }

    /// `Math.max(a, b)` : NaN si l'un des deux l'est, et +0 devant -0.
    public static func maxJS(_ a: Double, _ b: Double) -> Double {
        if a.isNaN || b.isNaN { return .nan }
        if a == 0 && b == 0 { return (a.sign == .plus || b.sign == .plus) ? 0 : -0.0 }
        return a > b ? a : b
    }

    /// Les blancs que JavaScript retire autour d'un nombre écrit en texte (espaces de toutes sortes, tabulations,
    /// fins de ligne, U+FEFF) — ni plus, ni moins : U+0085 n'en est pas un.
    static func estBlancJS(_ u: Unicode.Scalar) -> Bool {
        switch u.value {
        case 0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20, 0xA0, 0x1680, 0x2000...0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF: return true
        default: return false
        }
    }

    /// `Number("…")` : NaN quand le texte n'est pas un nombre.
    static func nombreDepuisTexte(_ t: String) -> Double {
        var u = Substring.UnicodeScalarView(t.unicodeScalars)
        while let p = u.first, estBlancJS(p) { u.removeFirst() }
        while let d = u.last, estBlancJS(d) { u.removeLast() }
        if u.isEmpty { return 0 }
        return lireNombreJS(String(u)) ?? .nan
    }

    /// `Number("…")` pour un texte déjà débarrassé de ses blancs : décimal, exposant, signe, « Infinity »,
    /// et les entiers écrits en base 16, 8 ou 2 (« 0x1F », « 0o17 », « 0b101 », sans signe) ; tout le reste
    /// n'est pas un nombre.
    static func lireNombreJS(_ s: String) -> Double? {
        if s == "Infinity" || s == "+Infinity" { return .infinity }
        if s == "-Infinity" { return -.infinity }
        let u = Array(s.utf8)
        if u.count > 2, u[0] == UInt8(ascii: "0") {
            let base: Double
            switch u[1] {
            case UInt8(ascii: "x"), UInt8(ascii: "X"): base = 16
            case UInt8(ascii: "o"), UInt8(ascii: "O"): base = 8
            case UInt8(ascii: "b"), UInt8(ascii: "B"): base = 2
            default: base = 0
            }
            if base > 0 {
                var v = 0.0
                for c in u[2...] {
                    let d: Double
                    switch c {
                    case 0x30...0x39: d = Double(c - 0x30)
                    case 0x61...0x66: d = Double(c - 0x61 + 10)
                    case 0x41...0x46: d = Double(c - 0x41 + 10)
                    default: return nil
                    }
                    if d >= base { return nil }
                    v = v * base + d
                }
                return v
            }
        }
        var i = 0
        if i < u.count, u[i] == UInt8(ascii: "+") || u[i] == UInt8(ascii: "-") { i += 1 }
        var chiffres = 0
        while i < u.count, u[i] >= 0x30 && u[i] <= 0x39 { i += 1; chiffres += 1 }
        if i < u.count, u[i] == UInt8(ascii: ".") {
            i += 1
            while i < u.count, u[i] >= 0x30 && u[i] <= 0x39 { i += 1; chiffres += 1 }
        }
        if chiffres == 0 { return nil }
        if i < u.count, u[i] == UInt8(ascii: "e") || u[i] == UInt8(ascii: "E") {
            i += 1
            if i < u.count, u[i] == UInt8(ascii: "+") || u[i] == UInt8(ascii: "-") { i += 1 }
            var exp = 0
            while i < u.count, u[i] >= 0x30 && u[i] <= 0x39 { i += 1; exp += 1 }
            if exp == 0 { return nil }
        }
        if i != u.count { return nil }
        // « 5. » et « .5 » sont des nombres pour JavaScript ; Double(String) refuse le premier.
        var texte = s
        if texte.hasSuffix(".") { texte.removeLast() }
        if let p = texte.range(of: ".e") ?? texte.range(of: ".E") { texte.replaceSubrange(p, with: "e") }
        if texte.hasPrefix(".") { texte = "0" + texte }
        if texte.hasPrefix("-.") { texte = "-0" + texte.dropFirst() }
        if texte.hasPrefix("+.") { texte = "0" + texte.dropFirst() }
        return Double(texte)
    }
}

// Pas de `nil` littéral pour `null` : « dictionnaire[clé] = condition ? nil : valeur » y écrirait `null` au lieu de
// retirer la clé. `null` s'écrit toujours `.nul`.
extension JSONValeur: ExpressibleByBooleanLiteral, ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral,
    ExpressibleByStringLiteral, ExpressibleByArrayLiteral, ExpressibleByDictionaryLiteral {
    public init(booleanLiteral value: Bool) { self = .bool(value) }
    public init(integerLiteral value: Int) { self = .nombre(Double(value)) }
    public init(floatLiteral value: Double) { self = .nombre(value) }
    public init(stringLiteral value: String) { self = .texte(value) }
    public init(arrayLiteral elements: JSONValeur...) { self = .liste(elements) }
    public init(dictionaryLiteral elements: (String, JSONValeur)...) {
        var d: [String: JSONValeur] = [:]
        for (k, v) in elements { d[k] = v }
        self = .objet(d)
    }
}
