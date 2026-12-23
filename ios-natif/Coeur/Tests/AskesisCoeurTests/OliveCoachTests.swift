import XCTest
@testable import AskesisCoeur

@MainActor
final class OliveCoachTests: XCTestCase {
    private func contexte(heure: Int = 19, pseudo: String? = "alex.fit", seance: String? = "ce soir", serie: Int = 4) -> OliveParle.Contexte {
        OliveParle.Contexte(pseudo: pseudo, heure: heure, kcalMange: 1068, kcalCible: 1941, proteinesMange: 73, proteinesCible: 133,
                            repasNotes: ["Petit-déjeuner", "Déjeuner"], repasTotal: 4, pas: 6200, eauBue: 1250, eauBesoin: 3000,
                            seancePrevue: seance, serie: serie)
    }

    func testLePrenomVientDuNomDUtilisateur() {
        XCTAssertEqual(OliveParle.prenom("alex.fit"), "Alex")
        XCTAssertEqual(OliveParle.prenom("LEA_92"), "Lea")
        XCTAssertNil(OliveParle.prenom("x"))
        XCTAssertNil(OliveParle.prenom(nil))
        XCTAssertNil(OliveParle.prenom("  "))
    }

    func testLAccueilSuitLHeureEtLaJournee() {
        let soir = OliveParle.accueil(contexte(heure: 19), graine: 0)
        XCTAssertTrue(soir.contains("ce soir"), soir)
        XCTAssertTrue(soir.contains("4 jours d'affilée"), soir)
        let matin = OliveParle.accueil(contexte(heure: 8, seance: nil, serie: 0), graine: 0)
        XCTAssertTrue(matin.hasPrefix("Bien joué Alex"), matin)
        XCTAssertFalse(matin.contains("affilée"))
        let apresMidi = OliveParle.accueil(contexte(heure: 15, pseudo: nil, serie: 1), graine: 1)
        XCTAssertTrue(apresMidi.contains("873 kcal"), apresMidi)
        // Sans nom d'utilisateur : pas d'espace en trop.
        XCTAssertTrue(apresMidi.hasPrefix("Coucou !") || apresMidi.hasPrefix("Re !"), apresMidi)
        XCTAssertFalse(apresMidi.contains("  "), apresMidi)
        // La même graine donne la même tournure ; elle ne change pas à chaque ouverture.
        XCTAssertEqual(OliveParle.accueil(contexte(), graine: 3), OliveParle.accueil(contexte(), graine: 3))
    }

    func testLaConsigneDitQuiEstOliveLaJourneeEtLaConversation() {
        let conversation = [ModeleOlive.Message(id: 0, deMoi: false, texte: "Coucou Alex !"),
                            ModeleOlive.Message(id: 1, deMoi: true, texte: "Je mange quoi ce soir ?")]
        let c = OliveParle.consigne(contexte(), conversation: conversation)
        // Rédigée comme l'analyse de la journée : l'IA en ligne n'accepte que ses tâches.
        XCTAssertTrue(c.hasPrefix("Tâche : en t'appuyant sur la journée alimentaire et sportive de Alex"), c)
        XCTAssertTrue(c.contains("tu parles en tant qu'Hector"))
        XCTAssertTrue(c.contains("Tutoiement"))
        let mille = JSONValeur.nombreFr(1068, decimales: 0), cible = JSONValeur.nombreFr(1941, decimales: 0)
        XCTAssertTrue(c.contains("\(mille) kcal mangées sur un objectif de \(cible) kcal (873 kcal restantes)"), c)
        XCTAssertTrue(c.contains("Protéines : 73 g sur 133 g"))
        XCTAssertTrue(c.contains("Repas notés : 2 sur 4 (Petit-déjeuner, Déjeuner)"))
        XCTAssertTrue(c.contains("Eau : 1,25 L sur 3 L"), c)
        XCTAssertTrue(c.contains("prévue ce soir"))
        // Le message auquel répondre, en tête et en rappel ; le salut d'ouverture n'est pas envoyé (l'IA le recopiait).
        XCTAssertTrue(c.contains("Le message de Alex auquel répondre : « Je mange quoi ce soir ? »"), c)
        XCTAssertTrue(c.contains("Rappel, le message auquel répondre : « Je mange quoi ce soir ? »"), c)
        XCTAssertTrue(c.contains("(c'est son premier message)"), c)
        XCTAssertFalse(c.contains("Coucou Alex"), c)
        XCTAssertTrue(c.contains("ne commence pas par un salut"))
        XCTAssertTrue(c.contains("tu t'appelles Hector"))
    }

    func testLaConsigneMetLaConversationAvantLaJournee() {
        let conversation = [ModeleOlive.Message(id: 0, deMoi: false, texte: "Coucou Alex !"),
                            ModeleOlive.Message(id: 1, deMoi: true, texte: "Je mange quoi ce soir ?"),
                            ModeleOlive.Message(id: 2, deMoi: false, texte: "Du riz et du poulet."),
                            ModeleOlive.Message(id: 3, deMoi: true, texte: "Et si je n'aime pas le poulet ?")]
        let c = OliveParle.consigne(contexte(), conversation: conversation)
        XCTAssertTrue(c.contains("Alex : Je mange quoi ce soir ?\nHector : Du riz et du poulet.\n\nSa journée"), c)
        XCTAssertTrue(c.contains("auquel répondre : « Et si je n'aime pas le poulet ? »"), c)
        XCTAssertFalse(c.contains("Alex : Et si je n'aime pas le poulet ?"), c)
    }

    func testOliveRepondElleMemeASonNomAuxSalutsEtAuxMercis() {
        for m in ["Tu t’appelles comment", "comment tu t'appelles ?", "C'est quoi ton nom ?", "t'es qui ?", "Tu es qui toi"] {
            XCTAssertTrue(OliveParle.reponseLocale(m)?.contains("Hector") == true, m)
        }
        for m in ["Salut !", "Coucou Hector", "bonsoir", "Merci beaucoup !", "ok merci", "ça va ?", "Salut, ça va ?"] {
            XCTAssertNotNil(OliveParle.reponseLocale(m), m)
        }
        for m in ["Je mange quoi ce soir ?", "Comment s'appelle cet exercice ?", "Salut, je mange quoi ce soir ?", "ok mais je mange quoi ?",
                  "Super séance aujourd'hui, j'ai battu mon record", "Tu t'appelles comment et tu peux me dire quoi manger avant ma séance ce soir ?", ""] {
            XCTAssertNil(OliveParle.reponseLocale(m), m)
        }
        XCTAssertEqual(OliveParle.normaliser("Tu t’appelles comment ?!"), "tu t appelles comment")
    }

    func testSonNomNePartPasALIA() async {
        var appels = 0
        let modele = ModeleOlive(contexte: contexte()) { _ in appels += 1; return "…" }
        await modele.envoyer("Tu t'appelles comment")
        XCTAssertEqual(appels, 0)
        XCTAssertTrue(modele.messages.last?.texte.hasPrefix("Moi, c'est Hector") == true || modele.messages.last?.texte.hasPrefix("Hector, pour te servir") == true,
                      modele.messages.last?.texte ?? "")
        XCTAssertFalse(modele.messages.last?.deMoi ?? true)
    }

    func testLaConsigneNeGardeQueLesDerniersEchanges() {
        let longue = (0..<20).map { ModeleOlive.Message(id: $0, deMoi: $0 % 2 == 1, texte: "message \($0)") }
        let c = OliveParle.consigne(contexte(), conversation: longue)
        XCTAssertFalse(c.contains("message 11\n"))
        XCTAssertTrue(c.contains("message 12"))
        XCTAssertTrue(c.contains("message 19"))
    }

    func testLaReponseEstNettoyee() {
        XCTAssertEqual(OliveParle.nettoyer("  Hector : **Super** idée !  "), "Super idée !")
        XCTAssertEqual(OliveParle.nettoyer("« Bois un grand verre d'eau. »"), "Bois un grand verre d'eau.")
        XCTAssertEqual(OliveParle.nettoyer("- un skyr\n- deux œufs"), "un skyr\ndeux œufs")
        // L'IA en ligne qui refuse : Hector relance gentiment au lieu d'afficher « Hors sujet ».
        XCTAssertEqual(OliveParle.nettoyer("Hors sujet"), OliveParle.horsSujet)
        XCTAssertEqual(OliveParle.nettoyer("« Hors sujet. »"), OliveParle.horsSujet)
    }

    func testLesSuggestionsSuiventLaJournee() {
        XCTAssertEqual(OliveParle.suggestions(contexte()), ["Qu'est-ce que je mange ce soir ?", "Motive-moi pour ma séance",
                                                            "Comment se passe ma journée ?", "Comment avoir plus de protéines ?"])
        XCTAssertEqual(OliveParle.suggestions(contexte(heure: 9, seance: nil)).first, "Une idée de repas pour ce midi ?")
    }

    func testUneConversation() async {
        var consignes: [String] = []
        let modele = ModeleOlive(contexte: contexte(), graine: 0) { consigne in
            consignes.append(consigne)
            return "Hector : Un bon plat de riz et du poulet, et tu es au top !"
        }
        XCTAssertEqual(modele.messages.count, 1)
        XCTAssertFalse(modele.suggestions.isEmpty)
        await modele.envoyer("  Je mange quoi ce soir ?  ")
        XCTAssertEqual(modele.messages.map(\.texte).suffix(2), ["Je mange quoi ce soir ?", "Un bon plat de riz et du poulet, et tu es au top !"])
        XCTAssertTrue(modele.messages[1].deMoi)
        XCTAssertFalse(modele.messages[2].deMoi)
        XCTAssertTrue(modele.suggestions.isEmpty)
        XCTAssertFalse(modele.reflechit)
        XCTAssertEqual(consignes.count, 1)
        // Un message vide ne part pas.
        await modele.envoyer("   ")
        XCTAssertEqual(consignes.count, 1)
    }

    func testUneErreurSeDitSansRepartirALIA() async {
        var appels = 0
        let modele = ModeleOlive(contexte: contexte()) { _ in
            appels += 1
            if appels == 1 { throw ErreurIA.lisible("Pas de réseau.") }
            return "Me revoilà !"
        }
        await modele.envoyer("Une idée de dîner ?")
        XCTAssertTrue(modele.messages.last?.erreur == true)
        await modele.envoyer("Tu es là ?")
        XCTAssertEqual(modele.messages.last?.texte, "Me revoilà !")
    }

    func testLaJourneeMiseAJourSertALaReponseSuivante() async {
        var derniere = ""
        let modele = ModeleOlive(contexte: contexte()) { c in derniere = c; return "OK" }
        var c = contexte()
        c.kcalMange = 1941
        modele.mettreAJour(c)
        await modele.envoyer("Et maintenant ?")
        XCTAssertTrue(derniere.contains("(0 kcal restantes)"), derniere)
    }
}
