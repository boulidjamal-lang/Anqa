import Foundation
// Les versions de Gemma sur l'iPhone : ce qui répond, ce qui s'efface, à chaque étape d'une mise à jour.
let fm = FileManager.default
let racine = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("ialocale-\(UUID().uuidString)", isDirectory: true)
try fm.createDirectory(at: racine, withIntermediateDirectories: true)
let nom = "gemma-4-e2b-askesis-repas-4bit", ancienne = "0c072b167758c7d673001694afa577bc84c0b774", nouvelle = "a8b1a5139413fb563aeef3d43d3d9456e6022f4b"
let v = VersionsModele(racine: racine, nom: nom, revision: nouvelle)
var echecs = 0
func verifier(_ ok: Bool, _ quoi: String) { print(ok ? "ok  " : "ÉCHEC", quoi); if !ok { echecs += 1 } }
func poser(_ dossier: URL, _ fichiers: [String]) throws {
    try fm.createDirectory(at: dossier, withIntermediateDirectories: true)
    for f in fichiers { try Data("x".utf8).write(to: dossier.appendingPathComponent(f)) }
}
func la(_ d: URL) -> Bool { fm.fileExists(atPath: d.path) }
let vieux = racine.appendingPathComponent(nom, isDirectory: true), autreModele = racine.appendingPathComponent("Qwen3-VL-4B-Instruct-4bit", isDirectory: true)
verifier(v.actif == nil && !v.aJour, "rien sur l'iPhone")
v.menage(); verifier(v.autres.isEmpty, "ménage sans rien")
// L'iPhone d'aujourd'hui : le 3e entraînement, entier, dans l'ancien dossier unique.
try poser(vieux, ["model.safetensors", "config.json", ".revision", ".complet-\(ancienne)"]); try poser(autreModele, ["model.safetensors", ".complet-abc"]); try poser(racine, ["journal.txt"])
v.menage()
verifier(v.actif?.lastPathComponent == nom && !v.aJour, "après la mise à jour de l'app, l'ancienne version répond")
verifier(la(autreModele) && la(racine.appendingPathComponent("journal.txt")), "les autres modèles et le journal ne sont pas touchés")
// Le téléchargement commence : place pour les deux.
v.fairePlace(libre: 9_000_000_000, taille: 3_541_825_436); try poser(v.dossier, ["config.json"])
verifier(v.actif?.lastPathComponent == nom, "pendant le téléchargement, l'ancienne répond"); v.menage()
verifier(la(vieux) && la(v.dossier), "app relancée au milieu : rien ne se perd, la reprise continue")
// Fini.
try poser(v.dossier, ["model.safetensors", ".complet-\(nouvelle)"])
verifier(v.aJour && v.actif == v.dossier, "téléchargée : la nouvelle répond"); v.menage()
verifier(!la(vieux) && la(v.dossier) && la(autreModele), "l'ancienne est effacée, elle seule")
// Pas la place des deux.
try poser(vieux, ["model.safetensors", ".complet-\(ancienne)"]); try fm.removeItem(at: v.dossier)
v.fairePlace(libre: 4_000_000_000, taille: 3_541_825_436); verifier(!la(vieux) && v.actif == nil, "pas la place des deux : l'ancienne laisse la sienne")
// Un téléchargement abandonné d'une autre version.
let abandon = VersionsModele(racine: racine, nom: nom, revision: "1111111122222222"); try poser(abandon.dossier, ["config.json"]); try poser(vieux, ["config.json", ".revision"])
v.menage(); verifier(!la(abandon.dossier) && !la(vieux), "les téléchargements abandonnés s'en vont")
// Deux entraînements plus tard : la précédente est elle aussi dans un dossier à son nom.
try poser(v.dossier, ["model.safetensors", ".complet-\(nouvelle)"]); let apres = VersionsModele(racine: racine, nom: nom, revision: "cccccccc99999999")
apres.menage(); verifier(apres.actif == v.dossier && !apres.aJour, "la version suivante laisse répondre celle-ci")
try apres.toutEffacer(); verifier(!la(v.dossier) && apres.actif == nil && la(autreModele), "« Supprimer le modèle » efface toutes ses versions")
try? fm.removeItem(at: racine); print(echecs == 0 ? "tout est bon" : "\(echecs) échec(s)"); exit(echecs == 0 ? 0 : 1)
