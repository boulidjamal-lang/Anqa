import XCTest
@testable import AskesisCoeur

/// L'analyse d'un repas par l'IA rend ce que rend celle de l'appli web (Tests/generer-ia.js) : la consigne, la lecture
/// de la réponse, les poids, la médiane des estimations, la marge, le total annoncé, la liste d'aliments à valider,
/// les quantités réglées, l'ajout au repas ou la création de la recette.
final class AnalyseIATests: XCTestCase {
    private func vecteurs() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "ia", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLaConsigneEstCelleDeLAppliWeb() throws {
        XCTAssertEqual(ConsigneIA.aliments, try vecteurs()["consigne"]?.texte)
    }

    func testLectureDuTexte() throws {
        let v = try vecteurs()
        for l in v["lectures"]?.liste ?? [] {
            let texte = l["texte"]?.texte ?? ""
            let attendu = l["resultat"] ?? .nul
            XCTAssertEqual(AnalyseIA.lire(texte) ?? .nul, attendu, "« \(texte) »")
        }
    }

    func testPoidsEstimes() throws {
        let v = try vecteurs()
        var n = 0, rien = 0
        for p in v["poids"]?.liste ?? [] {
            let m = AnalyseIA.poids(p["a"])
            let w = p["m"] ?? .nul
            XCTAssertEqual(m == nil, w == .nul, p["a"]?.json ?? "")
            if let m, w != .nul {
                XCTAssertEqual(m.grammes, w["grams"]?.nombre, p["a"]?.json ?? "")
                let calcul = w["calcul"]?.texte
                XCTAssertEqual(m.calcul == .unites ? "unites" : m.calcul == .volume ? "volume" : "direct", calcul)
                if m.calcul == .unites { XCTAssertEqual(m.unites, w["unites"]?.nombre); XCTAssertEqual(m.poidsUnite, w["poidsUnite"]?.nombre) }
                if m.calcul == .volume { XCTAssertEqual(m.volume, w["volume"]?.nombre); XCTAssertEqual(m.densite, w["densite"]?.nombre) }
            } else { rien += 1 }
            n += 1
        }
        XCTAssertGreaterThan(n, 600)
        XCTAssertGreaterThan(rien, 50)
    }

    func testDetailDuCalculEnClair() throws {
        let v = try vecteurs()
        var n = 0
        for c in v["calculs"]?.liste ?? [] {
            var m: EstimationPoids?
            if let o = c["m"], o != .nul {
                switch o["calcul"]?.texte {
                case "unites": m = EstimationPoids(grammes: 1, calcul: .unites); m?.unites = o["unites"]?.nombre ?? 0; m?.poidsUnite = o["poidsUnite"]?.nombre ?? 0
                case "volume": m = EstimationPoids(grammes: 1, calcul: .volume); m?.volume = o["volume"]?.nombre ?? 0; m?.densite = o["densite"]?.nombre ?? 0
                default: m = EstimationPoids(grammes: o["grams"]?.nombre ?? 0, calcul: .direct)
                }
            }
            XCTAssertEqual(AnalyseIA.texteCalcul(m), c["texte"]?.texte, c["m"]?.json ?? "")
            n += 1
        }
        XCTAssertGreaterThan(n, 400)
    }

    func testTotalAnnonce() throws {
        let v = try vecteurs()
        for t in v["totaux"]?.liste ?? [] {
            XCTAssertEqual(AnalyseIA.totalAnnonce(t["desc"]?.texte ?? ""), t["total"]?.nombre, "« \(t["desc"]?.texte ?? "") »")
        }
    }

    func testLaMarge() {
        XCTAssertEqual(AnalyseIA.marge(nil), 20)
        XCTAssertEqual(AnalyseIA.marge(.nul), 20)
        XCTAssertEqual(AnalyseIA.marge(.nombre(0)), 20)
        XCTAssertEqual(AnalyseIA.marge(.nombre(-3)), 20)
        XCTAssertEqual(AnalyseIA.marge(.nombre(2)), 5)
        XCTAssertEqual(AnalyseIA.marge(.nombre(25.5)), 26)
        XCTAssertEqual(AnalyseIA.marge(.texte("30")), 30)
        XCTAssertEqual(AnalyseIA.marge(.nombre(80)), 60)
        XCTAssertEqual(AnalyseIA.marge(.texte("abc")), 20)
    }

    // MARK: Des analyses entières

    private func compare(_ a: AlimentDetecte, _ w: JSONValeur, _ ou: String, cherche: Bool = true) {
        XCTAssertEqual(a.nom, w["name"]?.texte, ou)
        XCTAssertEqual(a.grammes, w["grams"]?.nombre, "\(ou) grams")
        XCTAssertEqual(a.estime, w["estime"]?.nombre, "\(ou) estime")
        XCTAssertEqual(a.marge, w["marge"]?.nombre, "\(ou) marge")
        XCTAssertEqual(a.calcul, w["calcul"]?.texte, "\(ou) calcul")
        XCTAssertEqual(a.nbEstimations, Int(w["nbEstimations"]?.nombre ?? -1), "\(ou) nb")
        XCTAssertEqual(a.fourchette, w["fourchette"]?.liste?.compactMap(\.nombre), "\(ou) fourchette")
        XCTAssertEqual(a.kcal100, w["kcal100"]?.nombre, "\(ou) kcal")
        XCTAssertEqual(a.p100, w["p100"]?.nombre, "\(ou) p")
        XCTAssertEqual(a.c100, w["c100"]?.nombre, "\(ou) c")
        XCTAssertEqual(a.f100, w["f100"]?.nombre, "\(ou) f")
        XCTAssertEqual(a.x, w["x"]?.nombre, "\(ou) x")
        XCTAssertEqual(a.y, w["y"]?.nombre, "\(ou) y")
        XCTAssertEqual(a.ramene, w["ramene"]?.bool ?? false, "\(ou) ramené")
    }

    func testDesAnalysesDeBoutEnBout() throws {
        let v = try vecteurs()
        var entieres = 0, recettes = 0, ramenees = 0, retirees = 0, redemandees = 0, vides = 0
        for (rang, a) in (v["analyses"]?.liste ?? []).enumerated() {
            let ou = "analyse \(rang)"
            let desc = Repas.rogner(a["desc"]?.texte ?? ""), photo = a["photo"]?.bool ?? false
            // Avant tout : une photo, une description, ou les deux.
            if let erreur = AnalyseIA.verifier(description: desc, photo: photo) {
                XCTAssertEqual(erreur, a["erreur"]?.texte, ou)
                XCTAssertEqual(a["envoye"], .nul, ou)
                vides += 1
                continue
            }
            XCTAssertEqual(a["erreur"]?.texte == AnalyseIA.rienAAnalyser, false, ou)
            // La demande : la consigne, avec les aliments qu'on mange souvent, et la photo.
            let journees = a["historique"]?.objet ?? [:]
            let habitudes = Habitudes(journees: journees, profil: [:])
            let connus = AnalyseIA.nomsConnus(habitudes)
            let envoye = try XCTUnwrap(a["envoye"], ou)
            let parts = envoye["parts"]?.liste ?? []
            XCTAssertEqual(parts.count, photo ? 2 : 1, ou)
            XCTAssertEqual(AnalyseIA.consigne(description: desc, photo: photo, connus: connus), parts.first?["text"]?.texte, ou)
            XCTAssertEqual(envoye["contexte"]?["desc"]?.texte, desc, ou)

            // Ce que l'IA a répondu devient la liste à valider.
            let textes = (a["textes"]?.liste ?? []).compactMap(\.texte)
            guard var repas = AnalyseIA.presenter(textes: textes, description: desc, photo: photo) else {
                XCTAssertEqual(a["erreur"]?.texte, AnalyseIA.aucunAliment, ou)
                XCTAssertEqual(a["liste"]?.liste?.count, 0, ou)
                continue
            }
            XCTAssertEqual(a["erreur"]?.texte, "", ou)
            XCTAssertEqual(repas.type, a["type"]?.texte, ou)
            XCTAssertEqual(repas.nomRecette, a["nom"]?.texte, ou)
            let liste = a["liste"]?.liste ?? []
            XCTAssertEqual(repas.aliments.count, liste.count, ou)
            for (i, w) in liste.enumerated() where repas.aliments.indices.contains(i) { compare(repas.aliments[i], w, "\(ou), aliment \(i)") }
            if repas.aliments.contains(where: \.ramene) { ramenees += 1 }
            entieres += 1

            // Les quantités réglées à la main, puis un aliment retiré.
            for g in a["reglages"]?.liste ?? [] {
                let i = Int(g["i"]?.nombre ?? -1)
                if let sens = g["pas"]?.nombre { repas.pas(i, sens: Int(sens)) } else { repas.regler(i, g["valeur"] ?? .nul) }
            }
            if let r = a["retire"]?.nombre, r >= 0 { repas.retirer(Int(r)); retirees += 1 }
            let avant = a["avant"]?.liste ?? []
            XCTAssertEqual(repas.aliments.count, avant.count, "\(ou) avant")
            for (i, w) in avant.enumerated() where repas.aliments.indices.contains(i) { compare(repas.aliments[i], w, "\(ou), après réglage, aliment \(i)") }

            // Puis l'ajout : au repas, ou une recette.
            let apres = try XCTUnwrap(a["apres"], ou)
            XCTAssertEqual(apres["autres"]?.nombre, 0, ou)
            if repas.estRecette {
                let w = try XCTUnwrap(apres["recettes"]?.liste?.first, ou)
                let id = w["id"]?.texte ?? ""
                XCTAssertEqual(repas.recette(id: id, nom: a["nomSaisi"]?.texte ?? ""), w, ou)
                XCTAssertEqual(apres["loguees"]?.liste, [.objet(["id": .texte(id), "repas": a["repas"] ?? .nul])], ou)
                XCTAssertEqual(apres["repas"]?.liste?.count ?? 0, 0, ou)
                recettes += 1
            } else {
                let notes = repas.alimentsNotes
                let total = notes.reduce(0) { $0 + ($1["kcal"]?.nombreOuZero ?? 0) }
                let confirme = a["confirmation"]?.bool ?? true
                if total > AnalyseIA.kcalPhoto {
                    XCTAssertEqual(apres["questions"]?.liste?.compactMap(\.texte), ["La photo donne \(JSONValeur.nombreFr(total, decimales: 0)) kcal en tout : c'est beaucoup pour un repas. Tu gardes ces aliments ?"], ou)
                    XCTAssertEqual(apres["repas"]?.liste ?? [], confirme ? notes : [], ou)
                    redemandees += 1
                } else {
                    XCTAssertEqual(apres["questions"]?.liste?.count ?? 0, 0, ou)
                    XCTAssertEqual(apres["repas"]?.liste ?? [], notes, ou)
                }
            }
        }
        XCTAssertGreaterThan(entieres, 120)
        XCTAssertGreaterThan(recettes, 20)
        XCTAssertGreaterThan(ramenees, 3)
        XCTAssertGreaterThan(retirees, 5)
        XCTAssertGreaterThan(redemandees, 3)
        XCTAssertGreaterThan(vides, 20)
    }
}
