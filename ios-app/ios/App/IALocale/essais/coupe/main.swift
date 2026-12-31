import Foundation
var echecs = 0
func verifier(_ ok: Bool, _ quoi: String) { print(ok ? "ok  " : "ÉCHEC", quoi); if !ok { echecs += 1 } }
func noms(_ t: String?) -> [String]? {
    guard let t, let o = try? JSONSerialization.jsonObject(with: Data(t.utf8)) as? [String: Any], let a = o["aliments"] as? [[String: Any]] else { return nil }
    return a.map { $0["name"] as? String ?? "?" }
}
let a = #"{"name": "riz blanc", "grams": 150, "f100": 0.3, "x": 50}"#, b = #"{"name": "œuf \"mollet\" }]", "grams": 55, "f100": 10.0, "x": 50}"#
let entiere = #"{"type": "repas", "nom": "déjeuner", "aliments": [\#(a), \#(b)]}"#
verifier(JSONCoupe.refermer(entiere) == entiere, "une réponse entière ne change pas")
verifier(noms(JSONCoupe.refermer(entiere + "\n")) == ["riz blanc", "œuf \"mollet\" }]"], "ce qui suit est laissé")
// Coupée à chaque caractère possible : toujours du JSON lisible, ou rien si aucun aliment n'est entier.
var bons = 0, rien = 0
let finA = entiere.distance(from: entiere.startIndex, to: entiere.range(of: a)!.upperBound), finB = entiere.distance(from: entiere.startIndex, to: entiere.range(of: b)!.upperBound)
for n in 0..<entiere.count {
    let r = JSONCoupe.refermer(String(entiere.prefix(n))), attendu: [String]? = n < finA ? nil : n < finB ? ["riz blanc"] : ["riz blanc", "œuf \"mollet\" }]"]
    if noms(r) == attendu && (r == nil) == (attendu == nil) { if r == nil { rien += 1 } else { bons += 1 } } else { verifier(false, "coupée à \(n) : \(r ?? "nil")") }
}
verifier(bons + rien == entiere.count, "coupée à chacun de ses \(entiere.count) caractères : \(bons) fois ses aliments entiers, \(rien) fois rien")
verifier(JSONCoupe.refermer("") == nil && JSONCoupe.refermer("Bonjour") == nil && JSONCoupe.refermer("{]") == nil, "ni vide, ni texte, ni JSON tordu")
verifier(JSONCoupe.refermer(#"{"choix": [{"aliment":1,"entree":2},{"alim"#) == #"{"choix": [{"aliment":1,"entree":2}]}"#, "les autres formes aussi")
// De vraies réponses de Gemma (une par ligne) : coupées au milieu, elles se relisent.
if CommandLine.arguments.count > 1, let t = try? String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8) {
    var n = 0, lus = 0, illisibles = 0
    for l in t.split(separator: "\n") {
        guard let o = try? JSONSerialization.jsonObject(with: Data(l.utf8)) as? [String: Any], let r = o["reponse"] as? String else { continue }
        n += 1
        if let e = noms(r) { if e.count > 1 { let c = JSONCoupe.refermer(String(r.dropLast(40))); if noms(c)?.count == e.count - 1 { lus += 1 } else { verifier(false, "réponse \(n)") } } }
        else { illisibles += 1; print("     illisible à l'origine :", o["plat"] ?? "", "→", noms(JSONCoupe.refermer(r)) as Any) }
    }
    print("     \(n) réponses de Gemma ; coupées 40 caractères avant la fin, \(lus) relues ; \(illisibles) illisibles à l'origine")
}
print(echecs == 0 ? "tout est bon" : "\(echecs) échec(s)"); exit(echecs == 0 ? 0 : 1)
