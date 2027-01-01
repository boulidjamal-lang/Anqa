import XCTest
@testable import AskesisCoeur

/// Les exercices des machines de salle que l'app ajoute à la bibliothèque de l'appli web.
final class BibliothequeMachinesTests: XCTestCase {
    override func setUp() { super.setUp(); Regles.natives = true }
    override func tearDown() { Regles.natives = false; super.tearDown() }

    func testChaqueLigneEstEntiere() {
        let lignes = (BibliothequeMachines.exercices + "\n" + BibliothequeMachines.autresVersions).split(separator: "\n").count
        XCTAssertEqual(Bibliotheque.machines.count, lignes)
        XCTAssertEqual(lignes, 85)
        XCTAssertTrue(BibliothequeMachines.enPhoto.isSubset(of: Set(Bibliotheque.machines.map(\.id))))
        let groupes = Set(Bibliotheque.groupes.map(\.cle)), materiels = Set(Bibliotheque.materiels.map(\.cle)), deja = Set(Bibliotheque.base.map(\.id))
        XCTAssertEqual(Set(Bibliotheque.machines.map(\.id)).count, lignes)
        for e in Bibliotheque.machines {
            XCTAssertFalse(deja.contains(e.id), e.id)
            XCTAssertTrue(groupes.contains(e.groupe), "\(e.id) : groupe \(e.groupe)")
            XCTAssertTrue(e.secondaires.allSatisfy { groupes.contains($0) && $0 != e.groupe }, "\(e.id) : \(e.secondaires)")
            XCTAssertTrue(materiels.contains(e.materiel), "\(e.id) : matériel \(e.materiel)")
            XCTAssertFalse(e.nom.isEmpty || e.nomEn.isEmpty, e.id)
            XCTAssertEqual(Bibliotheque.media(e).consignes.count, 3, "\(e.id) : consignes")
            XCTAssertFalse(e.souplesse, e.id)
            if Faisceaux.table[e.groupe] != nil { XCTAssertFalse((Faisceaux.repartition(e, e.groupe) ?? [:]).isEmpty, "\(e.id) : aucun faisceau") }
            if let choisis = e.faisceaux?.objet?[e.groupe]?.objet { XCTAssertTrue(choisis.keys.allSatisfy { k in Faisceaux.table[e.groupe]?.contains { $0.cle == k } == true }, "\(e.id) : \(choisis.keys)") }
        }
        // Aucun nom déjà pris : deux lignes pareilles dans la liste ne se distingueraient pas.
        let noms = (Bibliotheque.base + Bibliotheque.machines).map(\.cle)
        XCTAssertEqual(Set(Bibliotheque.machines.map(\.cle)).count, lignes)
        XCTAssertTrue(Bibliotheque.machines.allSatisfy { e in noms.filter { $0 == e.cle }.count == 1 })
    }

    func testDansLaBibliothequeDeLApp() {
        let b = Bibliotheque()
        XCTAssertEqual(b.exercices.count, Bibliotheque.base.count + 85)
        for e in Bibliotheque.machines { XCTAssertEqual(b.trouver(e.id)?.nom, e.nom) }
        // Rangés à leur place dans l'ordre alphabétique, jamais deux au même rang.
        let tries = b.exercices.sorted { $0.ordre < $1.ordre }
        XCTAssertEqual(Set(b.exercices.map(\.ordre)).count, b.exercices.count)
        for e in b.exercices where e.id.hasPrefix("m-") || BibliothequeMachines.retouches[e.id]?.nom != nil {
            guard let i = tries.firstIndex(where: { $0.id == e.id }) else { return XCTFail(e.id) }
            if i > 0 { XCTAssertNotEqual(tries[i - 1].cle.compare(e.cle, options: .numeric), .orderedDescending, "\(tries[i - 1].cle) avant \(e.cle)") }
            if i + 1 < tries.count { XCTAssertNotEqual(e.cle.compare(tries[i + 1].cle, options: .numeric), .orderedDescending, "\(e.cle) avant \(tries[i + 1].cle)") }
        }
        // Le squat pendulaire est une machine : on y note une charge ; les machines aussi ; le vélo, un temps.
        XCTAssertEqual(b.trouver("sw-squat-pendulaire")?.materiel, "machine")
        XCTAssertEqual(b.trouver("sw-squat-pendulaire")?.mesure.sansCharge, false)
        XCTAssertEqual(b.trouver("m-rowing-divergent")?.mesure.aPart, false)
        XCTAssertEqual(b.trouver("m-velo-a-bras")?.mesure.temps, true)
        XCTAssertEqual(b.trouver("m-velo-a-bras")?.mesure.sansCharge, true)
        // Le glute ham raise au banc, retiré de l'appli web, revient ici, une seule fois.
        XCTAssertEqual(b.exercices.filter { $0.id == "e189" }.map(\.materiel), ["poids_corps"])
    }

    /// Les exercices de l'appli web que l'app nomme, range ou explique autrement.
    func testLesRetouches() {
        let b = Bibliotheque(), noms = b.exercices.map(\.cle), groupes = Set(Bibliotheque.groupes.map(\.cle)), materiels = Set(Bibliotheque.materiels.map(\.cle))
        for (id, r) in BibliothequeMachines.retouches {
            guard let e = b.trouver(id), let avant = Bibliotheque.base.first(where: { $0.id == id }) else { return XCTFail(id) }
            XCTAssertEqual(b.exercices.filter { $0.id == id }.count, 1, id)
            XCTAssertEqual(e.nom, r.nom ?? avant.nom)
            XCTAssertEqual(e.nomEn, r.nomEn ?? avant.nomEn)
            XCTAssertEqual(e.materiel, r.materiel ?? avant.materiel)
            XCTAssertEqual(e.groupe, avant.groupe)
            XCTAssertTrue(materiels.contains(e.materiel), id)
            XCTAssertTrue(e.secondaires.allSatisfy { groupes.contains($0) && $0 != e.groupe }, id)
            XCTAssertEqual(noms.filter { $0 == e.cle }.count, 1, "\(id) : nom déjà pris")
            if let dites = r.consignes { XCTAssertEqual(Bibliotheque.media(e).consignes, dites) }
            if Faisceaux.table[e.groupe] != nil { XCTAssertFalse((Faisceaux.repartition(e, e.groupe) ?? [:]).isEmpty, "\(id) : aucun faisceau") }
        }
        XCTAssertFalse(b.exercices.contains { $0.nom == "Développé incliné marteau" })
        XCTAssertEqual(b.trouver("sw-tirage-circulaire")?.mesure.sansCharge, false)
        let carnet = Carnet(programmes: [], historique: [], profil: [:], biblio: b)
        func trouves(_ q: String) -> [String] { carnet.choix(recherche: q, aujourdHui: "2027-01-01").principaux.map(\.id) }
        XCTAssertTrue(trouves("tirage circ").contains("sw-tirage-circulaire"))
        XCTAssertTrue(trouves("hip thrust").contains("sw-pont-fessier-kas"))
        XCTAssertTrue(trouves("incliné machine").contains("sw-developpe-incline-marteau"))
    }

    /// Machine à disques ou machine guidée : chacune son nom et son filtre, sans rien changer aux données.
    func testLesDeuxSortesDeMachines() {
        let b = Bibliotheque(), connus = Dictionary((Bibliotheque.retires + b.exercices).map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        for id in BibliothequeMachines.aDisques {
            guard let e = connus[id] else { XCTFail("\(id) : inconnu"); continue }
            XCTAssertEqual(e.materiel, "machine", id)
            XCTAssertNotEqual(e.groupe, "cardio", id)
            XCTAssertFalse(e.cle.contains("smith"), id)
            XCTAssertEqual(e.nomMateriel, "Machine à disques", id)
        }
        // Un nom qui parle de disques ou de levier ne peut pas être une machine guidée.
        for e in connus.values where e.materiel == "machine" && (e.cle.contains("disques") || e.cleEn.contains("plate-loaded") || e.cleEn.contains("leverage")) { XCTAssertTrue(e.aDisques, "\(e.id) : \(e.nom)") }
        XCTAssertEqual(b.trouver("e10")?.nomMateriel, "Machine guidée")
        XCTAssertEqual(b.trouver("m-rowing-divergent")?.nomMateriel, "Machine guidée")
        XCTAssertEqual(Bibliotheque.choixDeMateriel.map(\.cle), ["barre", "haltere", "machine", "machine_disques", "poulie", "poids_corps", "kettlebell", "elastique", "autre"])
        XCTAssertEqual(b.trouver("m-v-squat")?.mesure.sansCharge, false)

        let carnet = Carnet(programmes: [], historique: [], profil: [:], biblio: b)
        func filtre(_ m: String) -> Set<String> { Set(b.exercices.filter { $0.estAvec(m) }.map(\.id)) }
        let toutes = Set(b.exercices.filter { $0.materiel == "machine" }.map(\.id)), guidees = filtre("machine"), disques = filtre("machine_disques")
        XCTAssertEqual(guidees.union(disques).symmetricDifference(toutes), [])
        XCTAssertTrue(guidees.isDisjoint(with: disques))
        XCTAssertTrue(disques.contains("sw-tirage-circulaire") && guidees.contains("m-presse-pectoraux-convergente"))
        XCTAssertEqual(carnet.choix(recherche: "viking", aujourdHui: "2027-01-01").principaux.first?.sousTitre, "Machine à disques")
        XCTAssertEqual(carnet.choix(recherche: "viking", materiel: "machine_disques", aujourdHui: "2027-01-01").principaux.map(\.id), ["m-viking-press"])
        XCTAssertTrue(carnet.choix(recherche: "viking", materiel: "machine", aujourdHui: "2027-01-01").principaux.isEmpty)

        // Un exercice créé par quelqu'un : « machine » pour l'appli web, les disques en plus.
        let sien = Exercice(perso: .objet(["id": .texte("perso-1"), "nom": .texte("Ma presse"), "groupe": .texte("pectoraux"), "materiel": .texte("machine"), "disques": .bool(true)]))
        XCTAssertEqual(sien?.nomMateriel, "Machine à disques")
        Regles.natives = false
        XCTAssertEqual(sien?.nomMateriel, "Machine guidée")
        XCTAssertEqual(Bibliotheque.choixDeMateriel.count, Bibliotheque.materiels.count)
        XCTAssertTrue(Set(Bibliotheque.base.filter { $0.materiel == "machine" }.map(\.id)).isSubset(of: filtre("machine")))
    }

    func testAvecLesDecisionsDeLAdministration() {
        let b = Bibliotheque(corrections: [.objet(["id": .texte("m-v-squat"), "donnees": .objet(["nom": .texte("V-squat")])]), .objet(["id": .texte("m-tibias"), "donnees": .objet(["supprime": .bool(true)])])])
        XCTAssertEqual(b.trouver("m-v-squat")?.nom, "V-squat")
        XCTAssertFalse(b.exercices.contains { $0.id == "m-tibias" })
        XCTAssertNotNil(b.trouver("m-tibias"))
        XCTAssertEqual(Set(b.exercices.map(\.ordre)).count, b.exercices.count)
    }

    /// Les presses à pectoraux s'appellent « Presse à pectoraux… » ou « Presse pectorale… » : la recherche les montre toutes, les noms tapés tels quels d'abord.
    func testLaRechercheMotAMot() {
        let carnet = Carnet(programmes: [], historique: [], profil: [:], biblio: Bibliotheque())
        func trouves(_ q: String) -> [String] { carnet.choix(recherche: q, aujourdHui: "2027-01-01").principaux.map(\.id) }
        let presses = trouves("Presse a pec")
        for id in ["e10", "m-presse-pectoraux-convergente", "m-presse-pectoraux-large", "m-presse-assise-convergente", "sw-presse-pectorale-a-la-machine"] { XCTAssertTrue(presses.contains(id), "\(id) : \(presses)") }
        let tels = presses.map { Bibliotheque().trouver($0)?.cle.hasPrefix("presse a pec") == true }
        XCTAssertEqual(tels, tels.filter { $0 } + tels.filter { !$0 }, "les noms tapés tels quels d'abord : \(presses)")
        XCTAssertTrue(trouves("machine decline").contains("sw-developpe-couche-decline"), "les mots dans l'autre ordre")
        XCTAssertTrue(trouves("presse zzz").isEmpty)
        // L'appli web cherche les mots collés, comme ils sont écrits.
        Regles.natives = false
        XCTAssertFalse(trouves("presse a pec").contains("sw-presse-pectorale-a-la-machine"))
    }

    func testLAppliWebGardeSaBibliotheque() {
        Regles.natives = false
        let b = Bibliotheque()
        XCTAssertEqual(b.exercices.count, Bibliotheque.base.count)
        XCTAssertNil(b.trouver("m-v-squat"))
        XCTAssertEqual(b.trouver("sw-squat-pendulaire")?.materiel, "poids_corps")
        XCTAssertEqual(b.trouver("sw-developpe-incline-marteau")?.nom, "Développé incliné marteau")
        XCTAssertEqual(b.trouver("sw-tirage-circulaire")?.nom, "Tirage circulaire")
        XCTAssertTrue(b.trouver("sw-tirage-circulaire").map { Bibliotheque.media($0).consignes.isEmpty } ?? false)
    }
}
