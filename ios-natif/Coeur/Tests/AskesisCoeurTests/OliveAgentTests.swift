import XCTest
@testable import AskesisCoeur

@MainActor
final class OliveAgentTests: XCTestCase {
    private let auj = "2026-12-15"

    private func contexte() -> OliveParle.Contexte {
        OliveParle.Contexte(pseudo: "alex.fit", heure: 19, kcalMange: 1068, kcalCible: 1941, proteinesMange: 73, proteinesCible: 133,
                            repasNotes: ["Petit-déjeuner", "Déjeuner"], repasTotal: 4, pas: 6200, eauBue: 1250, eauBesoin: 3000,
                            seancePrevue: "ce soir", serie: 4)
    }

    private func coffre() -> Coffre {
        var k = Coffre()
        k.profil = ["weight": 75, "height": 178, "age": 29, "gender": "m", "poidsVise": 72]
        let dejeuner: JSONValeur = [["name": "Riz basmati cuit", "grams": 200, "kcal": 260, "p": 6, "c": 56, "f": 1],
                                    ["name": "Poulet", "grams": 150, "kcal": 240, "p": 45, "c": 0, "f": 6]]
        k.journees[auj] = ["meals": ["breakfast": [["name": "Skyr", "grams": 150, "kcal": 90, "p": 15, "c": 6, "f": 0]], "lunch": dejeuner],
                           "eauMl": 1250, "steps": 6200, "weight": 74.3]
        k.journees["2026-12-14"] = ["meals": ["dinner": [["name": "Pâtes", "grams": 220, "kcal": 273, "p": 10, "c": 55, "f": 2]]]]
        k.seances = [["date": "2026-12-13", "programmeNom": "Haut du corps",
                      "exercices": [["nom": "Développé couché", "series": [["poids": 60, "reps": 10, "fait": true], ["poids": 62.5, "reps": 8, "fait": true]]]]]]
        return k
    }

    func testLesInstructionsFontDOliveUnePote() {
        let i = OliveAgent.instructions(contexte())
        XCTAssertTrue(i.contains("Avec Alex, tu es un vrai pote"), i)
        XCTAssertTrue(i.contains("au tutoiement"))
        XCTAssertTrue(i.contains("regarde ses données avec tes outils"))
        XCTAssertTrue(i.contains("N'invente jamais un chiffre"))
        XCTAssertTrue(i.contains("une question de culture générale"))
        XCTAssertTrue(i.contains("il lui reste 873 kcal"), i)
        XCTAssertTrue(i.contains("séance de musculation prévue ce soir"))
        XCTAssertTrue(i.contains("4 jours suivis d'affilée"), i)
    }

    func testLaJourneeDetailleLesRepasEtLesTotaux() {
        let j = OliveAgent.journee(coffre(), aujourdHui: auj, ilYa: 0)
        XCTAssertTrue(j.hasPrefix("Aujourd'hui (2026-12-15) :"), j)
        XCTAssertTrue(j.contains("- Petit-déjeuner (90 kcal) : Skyr 150\u{a0}g (90 kcal)"), j)
        XCTAssertTrue(j.contains("- Déjeuner (500 kcal) : Riz basmati cuit 200\u{a0}g (260 kcal), Poulet 150\u{a0}g (240 kcal)"), j)
        XCTAssertTrue(j.contains("- Dîner : rien de noté."))
        XCTAssertTrue(j.contains("Total : 590 kcal"), j)
        XCTAssertTrue(j.contains("Eau : 1,25 L"), j)
        XCTAssertTrue(j.contains("Pesée : 74,3 kg."), j)
        let hier = OliveAgent.journee(coffre(), aujourdHui: auj, ilYa: 1)
        XCTAssertTrue(hier.hasPrefix("Hier (2026-12-14) :"), hier)
        XCTAssertTrue(hier.contains("Pâtes 220\u{a0}g (273 kcal)"), hier)
    }

    func testLaSemaineEtLesSeances() {
        let s = OliveAgent.semaine(coffre(), aujourdHui: auj)
        XCTAssertTrue(s.contains("- Aujourd'hui (2026-12-15) : 590 /"), s)
        XCTAssertTrue(s.contains("(2026-12-13) : rien de noté, 1 séance de musculation."), s)
        XCTAssertTrue(s.contains("Jours notés : 2 sur 7"), s)
        let sc = OliveAgent.seances(coffre(), aujourdHui: auj)
        XCTAssertTrue(sc.contains("Haut du corps — Développé couché (2 série(s), meilleure 62.5kg×8)"), sc)
        XCTAssertTrue(sc.contains("- Avant-hier (2026-12-13) : Haut du corps"), sc)
        XCTAssertTrue(sc.hasPrefix("Pas de séance prévue aujourd'hui."), sc)
    }

    func testLObjectif() {
        let o = OliveAgent.objectif(coffre(), aujourdHui: auj)
        XCTAssertTrue(o.contains("Poids actuel : 74,3 kg."), o)
        XCTAssertTrue(o.contains("Poids visé : 72 kg."), o)
        XCTAssertTrue(o.contains("Cibles du jour :"), o)
    }

    func testLHistoireDOliveEstToujoursLaMeme() {
        // Sans IA de l'iPhone, Hector répond elle-même avec le bon chapitre.
        XCTAssertTrue(OliveParle.reponseLocale("Tu viens d'où ?")?.contains("près d'Olympie") == true)
        XCTAssertTrue(OliveParle.reponseLocale("Raconte-moi ton histoire")?.contains("près d'Olympie") == true)
        XCTAssertTrue(OliveParle.reponseLocale("C'est quoi ta devise ?")?.contains("Petit à petit, l'olive fait son huile") == true)
        XCTAssertTrue(OliveParle.reponseLocale("Tu as quel âge ?")?.contains("la récolte des olives") == true)
        XCTAssertTrue(OliveParle.reponseLocale("Parle-moi de ta famille")?.contains("tapenade") == true)
        XCTAssertTrue(OliveParle.reponseLocale("Pourquoi tu as une cape ?")?.contains("coureuse de fond") == true)
        XCTAssertTrue(OliveParle.reponseLocale("C'est quoi ton casque ?")?.contains("le T de l'icône") == true)
        XCTAssertTrue(OliveParle.reponseLocale("Ça veut dire quoi Askesis ?")?.contains("l'entraînement") == true)
        // Ce qui ne parle pas de lui part à l'IA.
        for m in ["Ma famille vient dîner ce soir, je mange quoi ?", "Je préfère le riz ou les pâtes ?", "Ma séance de jambes était dure"] {
            XCTAssertNil(OliveHistoire.reponse(m), m)
        }
        // L'IA de l'iPhone la connaît : le résumé dans ses instructions, le récit complet par un outil.
        XCTAssertTrue(OliveAgent.instructions(contexte()).contains("Né près d'Olympie, en Grèce, à l'ombre d'un vieil olivier"))
        XCTAssertTrue(OliveHistoire.recit.hasPrefix("D'où je viens : Je suis né"))
        XCTAssertEqual(OliveHistoire.recit.split(separator: "\n").count, OliveHistoire.chapitres.count)
    }

    func testLeRepasDUnAjout() {
        XCTAssertEqual(OliveAgent.cleRepas("déjeuner", heure: 20), "lunch")
        XCTAssertEqual(OliveAgent.cleRepas("ce midi", heure: 20), "lunch")
        XCTAssertEqual(OliveAgent.cleRepas("Petit-déjeuner", heure: 20), "breakfast")
        XCTAssertEqual(OliveAgent.cleRepas("goûter", heure: 9), "snack")
        XCTAssertEqual(OliveAgent.cleRepas("Dîner", heure: 9), "dinner")
        XCTAssertEqual(OliveAgent.cleRepas("", heure: 12), Calculs.repasDuMoment(heure: 12))
    }

    func testUneProposition() {
        let d = DemandeAjout(nom: "Frites", grammes: 150, repas: "déjeuner", kcal100: 312, proteines100: 3.4, glucides100: 41, lipides100: 15)
        guard let p = OliveAgent.proposition(d, habitudes: nil, heure: 13, id: 1) else { return XCTFail("pas de proposition") }
        XCTAssertEqual(p.nom, "Frites")
        XCTAssertEqual(p.repas, "lunch")
        XCTAssertEqual(p.kcal, 468)
        XCTAssertEqual(p.aliment["grams"], .nombre(150))
        XCTAssertEqual(p.aliment["kcal"], .nombre(468))
        XCTAssertFalse(p.depuisHistorique)
        // Une estimation folle est bornée ; sans nom, rien.
        guard let folle = OliveAgent.proposition(DemandeAjout(nom: "X", grammes: 50_000, repas: "", kcal100: 5000, proteines100: -3, glucides100: 0, lipides100: 0), habitudes: nil, heure: 13, id: 2) else { return XCTFail("pas de proposition") }
        XCTAssertEqual(folle.grammes, 2000)
        XCTAssertEqual(folle.kcal, 18_000)
        XCTAssertEqual(folle.proteines, 0)
        XCTAssertNil(OliveAgent.proposition(DemandeAjout(nom: "  ", grammes: 100, repas: "", kcal100: 100, proteines100: 0, glucides100: 0, lipides100: 0), habitudes: nil, heure: 13, id: 3))
        // Un aliment déjà mangé garde ses valeurs à lui.
        let habitudes = Habitudes(coffre: coffre(), nomsParCode: [])
        guard let poulet = OliveAgent.proposition(DemandeAjout(nom: "poulet", grammes: 100, repas: "dîner", kcal100: 999, proteines100: 0, glucides100: 0, lipides100: 0), habitudes: habitudes, heure: 13, id: 4) else { return XCTFail("pas de proposition") }
        XCTAssertTrue(poulet.depuisHistorique)
        XCTAssertEqual(poulet.kcal, 160)
        XCTAssertTrue(OliveAgent.reponseProposition(p).contains("Rien n'est ajouté tant qu'elle ou il ne touche pas « Ajouter »"))
        XCTAssertTrue(OliveAgent.instructions(contexte()).contains("appelle l'outil proposerAjout"))
    }

    func testLaCartePrendLesValeursDeLaTable() async throws {
        // Une estimation fantaisiste de l'IA pour un aliment jamais mangé : la table CIQUAL, si c'est sûrement le même.
        func carte(_ nom: String, _ kcal: Double) throws -> PropositionAjout {
            let d = DemandeAjout(nom: nom, grammes: 200, repas: "déjeuner", kcal100: kcal, proteines100: 1, glucides100: 1, lipides100: 1)
            return try XCTUnwrap(OliveAgent.proposition(d, habitudes: Habitudes(coffre: coffre(), nomsParCode: []), reference: TableReference.ciqual, heure: 13, id: 1))
        }
        let banane = try carte("Banane", 160)
        XCTAssertEqual(banane.nom, "Banane")
        XCTAssertEqual(banane.kcal, 181)
        XCTAssertTrue(banane.depuisReference)
        XCTAssertEqual(banane.origine, "CIQUAL (Anses)")
        XCTAssertTrue(banane.avec(grammes: 100).depuisReference)
        // Un plat que la table n'a pas : l'estimation reste. Un aliment déjà mangé garde ses valeurs.
        let plat = try carte("Curry de pois chiches", 130)
        XCTAssertEqual(plat.kcal, 260)
        XCTAssertEqual(plat.origine, "estimé par Hector")
        let poulet = try carte("poulet", 999)
        XCTAssertEqual(poulet.kcal, 320)
        XCTAssertEqual(poulet.origine, "comme d'habitude")
        // Crue sans que le nom le dise, et loin de l'estimation : des carottes à 100 kcal sont glacées.
        XCTAssertEqual(try carte("carottes", 100).kcal, 200)
    }

    /// Un poulet rôti noté un jour à 480 kcal (une réponse fausse de l'IA) ne revient pas dans une carte : la table, ni l'historique ni l'IA.
    func testUneEtiquetteFausseNeRevientPas() async throws {
        var k = coffre()
        k.journees["2026-12-13"] = ["meals": ["lunch": [["name": "poulet rôti", "grams": 525, "kcal": 2520, "p": 47.3, "c": 338.1, "f": 112.9]]]]
        let faux = DemandeAjout(nom: "poulet rôti", grammes: 200, repas: "déjeuner", kcal100: 480, proteines100: 9, glucides100: 64.4, lipides100: 21.5)
        let carte = try XCTUnwrap(OliveAgent.proposition(faux, habitudes: Habitudes(coffre: k, nomsParCode: []), reference: TableReference.ciqual, heure: 13, id: 1))
        XCTAssertEqual(carte.kcal, 426)
        XCTAssertEqual(carte.origine, "CIQUAL (Anses)")
    }

    func testLaCarteDAjoutSeConfirmeOuSAnnule() async {
        var proposer: (@MainActor (PropositionAjout) -> Void)?
        var notes: [PropositionAjout] = []
        let fausse = FausseConversation()
        let modele = ModeleOlive(contexte: contexte(), ouvrirConversation: { _, p in proposer = p; return fausse },
                                 noter: { notes.append($0); return true }) { _ in "en ligne" }
        await modele.envoyer("Ajoute des frites à mon déjeuner")
        let p = OliveAgent.proposition(DemandeAjout(nom: "Frites", grammes: 150, repas: "déjeuner", kcal100: 312, proteines100: 3.4, glucides100: 41, lipides100: 15), habitudes: nil, heure: 13, id: 1)!
        proposer?(p)
        XCTAssertEqual(modele.propositions, [p])
        XCTAssertTrue(notes.isEmpty)
        modele.confirmerProposition(p.id)
        XCTAssertEqual(notes, [p])
        XCTAssertTrue(modele.propositions.isEmpty)
        XCTAssertEqual(modele.messages.last?.texte, "C'est noté : Frites, 150 g au déjeuner (468 kcal).")
        proposer?(p)
        modele.annulerProposition(p.id)
        XCTAssertEqual(notes.count, 1)
        XCTAssertEqual(modele.messages.last?.texte, "Ok, je n'ajoute pas « Frites ».")
    }

    func testPlusieursAlimentsOntChacunLeurCarte() async {
        var proposer: (@MainActor (PropositionAjout) -> Void)?
        var notes: [String] = []
        let modele = ModeleOlive(contexte: contexte(), ouvrirConversation: { _, p in proposer = p; return FausseConversation() },
                                 noter: { notes.append("\($0.nom) \(Int($0.grammes)) \($0.repas)"); return true }) { _ in "en ligne" }
        await modele.envoyer("Ajoute des frites, un steak et une compote à mon déjeuner")
        func carte(_ nom: String, _ g: Double, _ repas: String, _ id: Int) -> PropositionAjout {
            OliveAgent.proposition(DemandeAjout(nom: nom, grammes: g, repas: repas, kcal100: 100, proteines100: 1, glucides100: 1, lipides100: 1), habitudes: nil, heure: 13, id: id)!
        }
        proposer?(carte("Frites", 150, "déjeuner", 1))
        proposer?(carte("Steak", 125, "déjeuner", 2))
        proposer?(carte("Compote", 100, "déjeuner", 3))
        // La seconde n'écrase pas la première : les trois attendent, dans l'ordre demandé.
        XCTAssertEqual(modele.propositions.map(\.nom), ["Frites", "Steak", "Compote"])
        // « Non, plutôt 200 g de frites » : la carte des frites se corrige à sa place. Au dîner, c'est un autre ajout.
        proposer?(carte("frites", 200, "déjeuner", 4))
        proposer?(carte("Frites", 80, "dîner", 5))
        XCTAssertEqual(modele.propositions.map(\.id), [4, 2, 3, 5])
        // Chaque carte se valide ou s'annule pour elle-même, dans n'importe quel ordre ; une carte partie ne fait plus rien.
        modele.confirmerProposition(2)
        modele.confirmerProposition(2)
        XCTAssertEqual(notes, ["Steak 125 lunch"])
        modele.annulerProposition(3)
        XCTAssertEqual(modele.messages.last?.texte, "Ok, je n'ajoute pas « Compote ».")
        XCTAssertEqual(modele.propositions.map(\.id), [4, 5])
        modele.confirmerProposition(4)
        modele.confirmerProposition(5)
        XCTAssertEqual(notes, ["Steak 125 lunch", "frites 200 lunch", "Frites 80 dinner"])
        XCTAssertTrue(modele.propositions.isEmpty)
    }

    func testOnDemandeALIAUnAppelParAliment() {
        XCTAssertTrue(OliveAgent.instructions(contexte()).contains("appelle-le une fois pour chacun"))
        let p = OliveAgent.proposition(DemandeAjout(nom: "Frites", grammes: 150, repas: "déjeuner", kcal100: 312, proteines100: 3.4, glucides100: 41, lipides100: 15), habitudes: nil, heure: 13, id: 1)
        XCTAssertTrue(OliveAgent.reponseProposition(p).contains("S'il reste un autre aliment demandé, propose-le maintenant"))
    }

    private final class FausseConversation: ConversationIA {
        var recus: [String] = []
        var echoue = false
        func repondre(_ message: String) async throws -> String {
            recus.append(message)
            if echoue { throw ErreurIA.lisible("refus") }
            return "Hector : réponse \(recus.count)"
        }
    }

    func testUneVraieConversationRecoitChaqueMessageTelQuel() async {
        let fausse = FausseConversation()
        var salut = "", consignes = 0
        let modele = ModeleOlive(contexte: contexte(), ouvrirConversation: { s, _ in salut = s; return fausse }) { _ in consignes += 1; return "en ligne" }
        await modele.envoyer("Tu t'appelles comment ?")
        await modele.envoyer("Et je mange quoi ce soir ?")
        // Tout part à la conversation, même son nom (pas de réponse toute faite) ; elle garde le fil elle-même.
        XCTAssertEqual(fausse.recus, ["Tu t'appelles comment ?", "Et je mange quoi ce soir ?"])
        XCTAssertEqual(modele.messages.map(\.texte).suffix(2), ["Et je mange quoi ce soir ?", "réponse 2"])
        XCTAssertEqual(salut, modele.messages.first?.texte)
        XCTAssertEqual(consignes, 0)
        XCTAssertFalse(modele.reflechit)
    }

    /// L'analyse d'une période : la conversation reçoit la consigne et ses chiffres, la personne ne voit que sa question ; la suite reste
    /// dans le même fil.
    func testLAnalyseDUnePeriodeResteDansLeFil() async {
        let fausse = FausseConversation()
        let modele = ModeleOlive(contexte: contexte(), ouvrirConversation: { _, _ in fausse }) { _ in "en ligne" }
        await modele.demander("Analyse ma période : 9 nov. → 8 déc.", .consigne("La consigne et ses chiffres")) { _ in "en ligne" }
        await modele.envoyer("Et pour les protéines ?")
        XCTAssertEqual(fausse.recus, ["La consigne et ses chiffres", "Et pour les protéines ?"])
        XCTAssertEqual(modele.messages.map(\.texte).suffix(4), ["Analyse ma période : 9 nov. → 8 déc.", "réponse 1", "Et pour les protéines ?", "réponse 2"])
        // Rien à analyser : Hector le dit, sans déranger l'IA.
        await modele.demander("Analyse ma période : 8 déc. → 8 déc.", .rien(AnalysePeriode.sansJournee)) { _ in "en ligne" }
        XCTAssertEqual(fausse.recus.count, 2)
        XCTAssertEqual(modele.messages.last?.texte, AnalysePeriode.sansJournee)
        XCTAssertFalse(modele.messages.last?.erreur ?? true)
    }

    func testSansConversationOnGardeLeCheminHabituel() async {
        var consignes: [String] = []
        let modele = ModeleOlive(contexte: contexte(), ouvrirConversation: { _, _ in nil }) { c in consignes.append(c); return "en ligne" }
        await modele.envoyer("Je mange quoi ce soir ?")
        XCTAssertEqual(consignes.count, 1)
        XCTAssertEqual(modele.messages.last?.texte, "en ligne")
    }

    func testUnRefusDeLIPhoneRepartParLeCheminHabituel() async {
        let fausse = FausseConversation()
        fausse.echoue = true
        let modele = ModeleOlive(contexte: contexte(), ouvrirConversation: { _, _ in fausse }) { _ in "en ligne" }
        await modele.envoyer("Je mange quoi ce soir ?")
        XCTAssertEqual(modele.messages.last?.texte, "en ligne")
        XCTAssertFalse(modele.messages.last?.erreur ?? true)
    }
}
