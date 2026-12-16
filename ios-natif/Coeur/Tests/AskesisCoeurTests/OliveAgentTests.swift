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
        XCTAssertTrue(i.contains("Avec Alex, tu es une vraie pote"), i)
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
        // Sans IA de l'iPhone, Olive répond elle-même avec le bon chapitre.
        XCTAssertTrue(OliveParle.reponseLocale("Tu viens d'où ?")?.contains("près d'Olympie") == true)
        XCTAssertTrue(OliveParle.reponseLocale("Raconte-moi ton histoire")?.contains("près d'Olympie") == true)
        XCTAssertTrue(OliveParle.reponseLocale("C'est quoi ta devise ?")?.contains("Petit à petit, l'olive fait son huile") == true)
        XCTAssertTrue(OliveParle.reponseLocale("Tu as quel âge ?")?.contains("je me bonifie") == true)
        XCTAssertTrue(OliveParle.reponseLocale("Parle-moi de ta famille")?.contains("tapenade") == true)
        XCTAssertTrue(OliveParle.reponseLocale("Pourquoi tu as un bandeau ?")?.contains("coureuse de fond") == true)
        XCTAssertTrue(OliveParle.reponseLocale("Ça veut dire quoi Askesis ?")?.contains("l'entraînement") == true)
        // Ce qui ne parle pas d'elle part à l'IA.
        for m in ["Ma famille vient dîner ce soir, je mange quoi ?", "Je préfère le riz ou les pâtes ?", "Ma séance de jambes était dure"] {
            XCTAssertNil(OliveHistoire.reponse(m), m)
        }
        // L'IA de l'iPhone la connaît : le résumé dans ses instructions, le récit complet par un outil.
        XCTAssertTrue(OliveAgent.instructions(contexte()).contains("Née sur un vieil olivier près d'Olympie"))
        XCTAssertTrue(OliveHistoire.recit.hasPrefix("D'où je viens : Je suis née"))
        XCTAssertEqual(OliveHistoire.recit.split(separator: "\n").count, OliveHistoire.chapitres.count)
    }

    private final class FausseConversation: ConversationIA {
        var recus: [String] = []
        var echoue = false
        func repondre(_ message: String) async throws -> String {
            recus.append(message)
            if echoue { throw ErreurIA.lisible("refus") }
            return "Olive : réponse \(recus.count)"
        }
    }

    func testUneVraieConversationRecoitChaqueMessageTelQuel() async {
        let fausse = FausseConversation()
        var salut = "", consignes = 0
        let modele = ModeleOlive(contexte: contexte(), ouvrirConversation: { s in salut = s; return fausse }) { _ in consignes += 1; return "en ligne" }
        await modele.envoyer("Tu t'appelles comment ?")
        await modele.envoyer("Et je mange quoi ce soir ?")
        // Tout part à la conversation, même son nom (pas de réponse toute faite) ; elle garde le fil elle-même.
        XCTAssertEqual(fausse.recus, ["Tu t'appelles comment ?", "Et je mange quoi ce soir ?"])
        XCTAssertEqual(modele.messages.map(\.texte).suffix(2), ["Et je mange quoi ce soir ?", "réponse 2"])
        XCTAssertEqual(salut, modele.messages.first?.texte)
        XCTAssertEqual(consignes, 0)
        XCTAssertFalse(modele.reflechit)
    }

    func testSansConversationOnGardeLeCheminHabituel() async {
        var consignes: [String] = []
        let modele = ModeleOlive(contexte: contexte(), ouvrirConversation: { _ in nil }) { c in consignes.append(c); return "en ligne" }
        await modele.envoyer("Je mange quoi ce soir ?")
        XCTAssertEqual(consignes.count, 1)
        XCTAssertEqual(modele.messages.last?.texte, "en ligne")
    }

    func testUnRefusDeLIPhoneRepartParLeCheminHabituel() async {
        let fausse = FausseConversation()
        fausse.echoue = true
        let modele = ModeleOlive(contexte: contexte(), ouvrirConversation: { _ in fausse }) { _ in "en ligne" }
        await modele.envoyer("Je mange quoi ce soir ?")
        XCTAssertEqual(modele.messages.last?.texte, "en ligne")
        XCTAssertFalse(modele.messages.last?.erreur ?? true)
    }
}
