import XCTest
@testable import AskesisCoeur

/// Les notifications d'une séance en cours du cœur Swift sont celles de l'appli web (Tests/generer-rappels-seance.js).
final class RappelsTests: XCTestCase {
    private func vecteurs() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "rappels-seance", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    @MainActor
    func testLesRappelsDUneSeance() async throws {
        let v = try vecteurs()
        var repos = 0, pauses = 0
        for (k, w) in (v["seances"]?.liste ?? []).enumerated() {
            let maintenant = w["maintenant"]?.nombre ?? 0
            var coffre = Coffre()
            if let p = w["profilRepos"], !p.estNul { coffre.profil["reposDefaut"] = p }
            let depot = Depot(coffre: coffre)
            depot.maintenant = { maintenant }
            // La séance et ses repos tels que l'appli web les avait.
            var actifs: [String: Double] = [:]
            for (clef, debut) in w["sonde"]?["reposActifs"]?.objet ?? [:] { actifs[clef] = debut.nombre }
            depot.garderSeance(w["session"], repos: actifs)
            let e = Entrainement(depot: depot)
            e.reposSignales = Set((w["sonde"]?["reposSignales"]?.objet ?? [:]).keys)
            let ou = "séance \(k + 1)"

            let attendus = (w["repos"]?.liste ?? []).sorted { ($0["id"]?.nombre ?? 0) < ($1["id"]?.nombre ?? 0) }
            let prevus = e.rappelsDeRepos(maintenant: maintenant)
            XCTAssertEqual(prevus.map { Int($0.id) }, attendus.map { Int($0["id"]?.nombre ?? -1) }, "\(ou) : numéros des repos")
            for (p, a) in zip(prevus, attendus) {
                XCTAssertEqual(p.titre, a["title"]?.texte, ou)
                XCTAssertEqual(p.texte, a["body"]?.texte, ou)
                XCTAssertEqual(p.quand, a["at"]?.nombre, ou)
                XCTAssertEqual(p.son, a["sound"]?.texte, ou)
            }
            repos += prevus.count

            let pause = e.rappelDePause(maintenant: maintenant)
            if let a = w["pause"], !a.estNul {
                XCTAssertEqual(pause?.id, Int(a["id"]?.nombre ?? -1), ou)
                XCTAssertEqual(pause?.titre, a["title"]?.texte, ou)
                XCTAssertEqual(pause?.texte, a["body"]?.texte, ou)
                XCTAssertEqual(pause?.quand, a["at"]?.nombre, ou)
                XCTAssertEqual(pause?.extra, ["rappel": a["extra"]?["rappel"]?.texte ?? ""], ou)
                pauses += 1
            } else {
                XCTAssertNil(pause, "\(ou) : pas de rappel de pause")
            }
        }
        print("Rappels de séance : \(v["seances"]?.liste?.count ?? 0) séances, \(repos) fins de repos, \(pauses) rappels de pause")
        XCTAssertGreaterThan(repos, 400)
        XCTAssertGreaterThan(pauses, 150)
    }
}

/// Les rappels du téléphone (protéines, eau, séance, pesée, série) sont ceux de l'appli web (Tests/generer-rappels-jour.js).
final class RappelsDuJourTests: XCTestCase {
    private func releve(_ nom: String) throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: nom, withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLesRappelsDuJour() throws {
        let calculs = try releve("calculs"), rappels = try releve("rappels-jour")
        XCTAssertEqual(rappels["appli_calculs"]?.texte, calculs["appli_web"]?.texte, "les comptes viennent de la même version de calculs.json")
        let mondes = try XCTUnwrap(calculs["mondes"]?.liste)
        var total = 0, parSorte: [String: Int] = [:]
        for (k, r) in (rappels["rappels"]?.liste ?? []).enumerated() {
            let m = mondes[Int(r["monde"]?.nombre ?? 0)]
            let fuseau = try XCTUnwrap(TimeZone(identifier: m["fuseau"]?.texte ?? ""))
            let calc = Calculs(journees: m["journees"]?.objet ?? [:], profil: m["profil"]?.objet ?? [:], programmes: m["programmes"]?.liste ?? [], seances: m["seances"]?.liste ?? [],
                               aujourdHui: m["aujourdHui"]?.texte ?? "", accesPro: m["accesPro"]?.bool ?? true, fuseau: fuseau)
            var reglages = ReglagesRappels(json: r["reglages"])
            reglages[.seance].heure = nil
            let ou = "rappel \(k + 1) (\(m["fuseau"]?.texte ?? ""), \(m["aujourdHui"]?.texte ?? ""))"
            let (prevus, ancre) = calc.rappelsPrevus(maintenant: r["maintenant"]?.nombre ?? 0, reglages: reglages, ancrePesee: r["ancre"]?.texte)
            let attendus = r["prevus"]?.liste ?? []
            XCTAssertEqual(prevus.map(\.id), attendus.map { Int($0["id"]?.nombre ?? -1) }, "\(ou) : numéros")
            for (p, a) in zip(prevus, attendus) {
                XCTAssertEqual(p.titre, a["titre"]?.texte, ou)
                XCTAssertEqual(p.texte, a["texte"]?.texte, ou)
                XCTAssertEqual(p.quand, a["at"]?.nombre, "\(ou), \(p.titre)")
                XCTAssertEqual(p.extra["rappel"], a["type"]?.texte, ou)
                XCTAssertEqual(p.extra["date"], a["date"]?.texte, ou)
                parSorte[a["type"]?.texte ?? "?", default: 0] += 1
            }
            XCTAssertEqual(ancre, r["ancreApres"]?.texte, "\(ou) : jour de pesée retenu")
            total += prevus.count
        }
        print("Rappels du jour : \(rappels["rappels"]?.liste?.count ?? 0) jeux de réglages, \(total) rappels (\(parSorte.sorted { $0.key < $1.key }.map { "\($0.key) × \($0.value)" }.joined(separator: ", ")))")
        XCTAssertGreaterThan(total, 2000)
    }

    func testLesReglagesDesRappels() {
        var r = ReglagesRappels(json: ["proteines": ["on": true, "heure": "7:00"], "pesee": ["on": true, "heure": "06:45"], "eau": ["on": 1, "heure": "ab:cd"]])
        XCTAssertEqual(r[.proteines].heure, "18:00", "une heure qui n'est pas « hh:mm » redevient celle par défaut")
        XCTAssertEqual(r[.pesee].heure, "06:45")
        XCTAssertTrue(r[.eau].on)
        XCTAssertEqual(r[.eau].heure, "16:00")
        XCTAssertFalse(r[.serie].on)
        XCTAssertTrue(r.unAllume)
        r[.proteines].on = false; r[.pesee].on = false; r[.eau].on = false
        XCTAssertFalse(r.unAllume)
        XCTAssertEqual(ReglagesRappels(json: r.json), r)
        XCTAssertNil(ReglagesRappels()[.seance].heure)
    }
}

/// Un centre de notifications factice : ce qu'il autorise, et tout ce qu'on lui a demandé.
actor CentreFactice: CentreDeRappels {
    var etat = Rappels.Autorisation.inconnue
    var accepte = true
    var questions = 0
    var programmees: [Int: Rappels.Prevu] = [:]
    var journal: [String] = []

    func regler(etat: Rappels.Autorisation, accepte: Bool = true) { self.etat = etat; self.accepte = accepte }
    func autorisation() async -> Rappels.Autorisation { etat }
    func demander() async -> Bool {
        questions += 1
        etat = accepte ? .accordee : .refusee
        return accepte
    }
    func annuler(_ ids: [Int]) async {
        journal.append("annuler \(ids.count > 3 ? "\(ids.count) numéros" : ids.map(String.init).joined(separator: ","))")
        for i in ids { programmees[i] = nil }
    }
    func programmer(_ rappels: [Rappels.Prevu]) async {
        journal.append("programmer " + rappels.map { String($0.id) }.joined(separator: ","))
        for r in rappels { programmees[r.id] = r }
    }
}

final class RappelsAppTests: XCTestCase {
    /// Attend que la file d'appels au centre de notifications soit vide.
    private func attendre(_ centre: CentreFactice, _ condition: @escaping @Sendable ([Int: Rappels.Prevu]) -> Bool) async {
        for _ in 0..<200 {
            if condition(await centre.programmees) { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    @MainActor
    func testLesFinsDeReposEtLaSeanceEnPlan() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-rappels-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let centre = CentreFactice()
        a.centreRappels = centre
        let ecran = ModeleSeance(application: a, fuseau: TimeZone(identifier: "UTC")!)
        ecran.demarrer(programme: "p-haut")
        // Une série cochée : un repos part, une notification est programmée (l'autorisation est demandée à cet instant).
        ecran.valider(0, 0)
        await attendre(centre) { $0[Rappels.baseRepos] != nil }
        let questions = await centre.questions
        XCTAssertEqual(questions, 1)
        let repos = await centre.programmees[Rappels.baseRepos]
        XCTAssertEqual(repos?.titre, "Repos terminé")
        XCTAssertEqual(repos?.texte, "Développé couché avec barre : à toi pour la série suivante.")
        XCTAssertEqual(repos?.son, "fin-repos.wav")
        // La séance laissée en plan : 30 minutes après la dernière action, une fois l'autorisation connue.
        await attendre(centre) { $0[Rappels.idPause] != nil }
        let pause = await centre.programmees[Rappels.idPause]
        XCTAssertEqual(pause?.titre, "Séance en pause")
        XCTAssertEqual(pause?.extra, ["rappel": "pause"])

        // Le repos est arrêté (le geste suivant) : sa notification disparaît.
        ecran.valider(0, 1)
        await attendre(centre) { $0[Rappels.baseRepos] == nil && $0[Rappels.baseRepos + 1] != nil }
        let apres = await centre.programmees
        XCTAssertNil(apres[Rappels.baseRepos], "cocher la série suivante arrête le repos d'avant")
        XCTAssertNotNil(apres[Rappels.baseRepos + 1])

        // La séance est terminée : plus rien ne reste programmé.
        ecran.terminer()
        await attendre(centre) { $0.isEmpty }
        let fini = await centre.programmees
        XCTAssertTrue(fini.isEmpty, "\(fini.keys.sorted())")
        let questionsFin = await centre.questions
        XCTAssertEqual(questionsFin, 1, "l'autorisation n'est demandée qu'une fois")
    }

    @MainActor
    func testNotificationsRefuseesRienNeEstProgramme() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-rappels-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let centre = CentreFactice()
        await centre.regler(etat: .inconnue, accepte: false)
        a.centreRappels = centre
        let ecran = ModeleSeance(application: a, fuseau: TimeZone(identifier: "UTC")!)
        ecran.demarrer(programme: "p-haut")
        ecran.valider(0, 0)
        try? await Task.sleep(for: .milliseconds(300))
        let programmees = await centre.programmees
        XCTAssertTrue(programmees.isEmpty)
        let questions = await centre.questions
        XCTAssertEqual(questions, 1)
    }

    /// Refusées au premier repos, puis rallumées dans les Réglages de l'iPhone, l'app encore ouverte : au retour, le repos qui
    /// court et la séance en pause se programment, sans reposer la question. (L'app gardait le refus jusqu'à sa fermeture.)
    /// Recoupées : plus rien ne reste programmé.
    @MainActor
    func testRallumeesDansLesReglagesLesFinsDeReposReviennent() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-rappels-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let centre = CentreFactice()
        await centre.regler(etat: .inconnue, accepte: false)
        a.centreRappels = centre
        let ecran = ModeleSeance(application: a, fuseau: TimeZone(identifier: "UTC")!)
        ecran.demarrer(programme: "p-haut")
        ecran.valider(0, 0)
        for _ in 0..<100 where await centre.questions == 0 { try? await Task.sleep(for: .milliseconds(10)) }
        try? await Task.sleep(for: .milliseconds(100))
        let refusees = await centre.programmees
        XCTAssertTrue(refusees.isEmpty)

        await centre.regler(etat: .accordee)
        await a.auPremierPlan()
        await attendre(centre) { $0[Rappels.baseRepos] != nil && $0[Rappels.idPause] != nil }
        let rallumees = await centre.programmees
        XCTAssertEqual(rallumees[Rappels.baseRepos]?.titre, "Repos terminé")
        XCTAssertNotNil(rallumees[Rappels.idPause])
        let questions = await centre.questions
        XCTAssertEqual(questions, 1, "l'iPhone ne repose pas la question")

        await centre.regler(etat: .refusee)
        await a.auPremierPlan()
        await attendre(centre) { $0.isEmpty }
        let coupees = await centre.programmees
        XCTAssertTrue(coupees.isEmpty, "\(coupees.keys.sorted())")
    }

    /// À deux secondes de la fin, l'écran de séance n'a plus rien à programmer, mais la notification du repos doit sonner (app
    /// fermée, ou sur un autre écran) : elle n'est retirée que si le repos s'arrête.
    @MainActor
    func testUnReposQuiFinitGardeSaNotification() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-rappels-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let montre = Horloge(1_796_724_000)
        let a = await Demonstration.application(dossier: dossier, horloge: { montre.maintenant })
        a.depot?.maintenant = { montre.maintenant * 1000 }
        let centre = CentreFactice()
        await centre.regler(etat: .accordee)
        a.centreRappels = centre
        let ecran = ModeleSeance(application: a, fuseau: TimeZone(identifier: "UTC")!)
        ecran.demarrer(programme: "p-haut")
        ecran.valider(0, 0)
        await attendre(centre) { $0[Rappels.baseRepos] != nil }
        let prevu = await centre.programmees[Rappels.baseRepos]
        let duree = try XCTUnwrap(prevu).quand / 1000 - montre.maintenant
        // Une seconde avant la fin, puis juste après, l'écran encore ouvert.
        for ecoule in [duree - 1, 2] {
            montre.avancer(ecoule)
            ecran.tic()
            try? await Task.sleep(for: .milliseconds(150))
            let encore = await centre.programmees[Rappels.baseRepos]
            XCTAssertNotNil(encore, "la notification du repos qui finit reste")
        }
        // La série suivante cochée : celle du repos fini part (elle quitte aussi l'écran verrouillé), la nouvelle arrive.
        ecran.valider(0, 1)
        await attendre(centre) { $0[Rappels.baseRepos] == nil && $0[Rappels.baseRepos + 1] != nil }
        let apres = await centre.programmees
        XCTAssertNil(apres[Rappels.baseRepos])
        XCTAssertNotNil(apres[Rappels.baseRepos + 1])
        // La séance finie, plus rien ne reste.
        ecran.terminer()
        await attendre(centre) { $0.isEmpty }
        let fini = await centre.programmees
        XCTAssertTrue(fini.isEmpty, "\(fini.keys.sorted())")
    }

    /// Une « Séance en pause » programmée avant que l'app ne se ferme, la séance finie depuis : elle est retirée au lancement.
    @MainActor
    func testUneSeanceEnPauseOublieeDuLancementDAvant() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-rappels-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let centre = CentreFactice()
        await centre.regler(etat: .accordee)
        await centre.programmer([Rappels.Prevu(id: Rappels.idPause, titre: "Séance en pause", texte: "", quand: 0)])
        a.centreRappels = centre
        await a.auPremierPlan()
        await attendre(centre) { $0.isEmpty }
        let reste = await centre.programmees
        XCTAssertTrue(reste.isEmpty)
    }

    /// Ce que l'app dit quand l'iPhone coupe quelque chose.
    func testCeQueLIPhoneCoupe() {
        XCTAssertNil(EtatNotifications().alerteSeance)
        XCTAssertTrue(EtatNotifications().reposOK)
        XCTAssertEqual(EtatNotifications().texteRepos, "Activées")
        // Pas encore demandé : l'iPhone pose la question au premier repos, rien à dire avant.
        XCTAssertNil(EtatNotifications(autorisation: .inconnue).alerteSeance)
        XCTAssertFalse(EtatNotifications(autorisation: .inconnue).reposOK)
        XCTAssertEqual(EtatNotifications(autorisation: .refusee).alerteSeance, "Notifications coupées : rien ne sonnera à la fin de tes repos, écran verrouillé.")
        XCTAssertEqual(EtatNotifications(autorisation: .refusee, activites: false).alerteSeance,
                       "Notifications et activités en direct coupées : rien ne s'affichera sur l'écran verrouillé, ni la séance, ni la fin des repos.")
        XCTAssertEqual(EtatNotifications(activites: false).alerteSeance, "Activités en direct coupées : ta séance ne s'affiche pas sur l'écran verrouillé.")
        XCTAssertEqual(EtatNotifications(son: false).alerteSeance, "Tes fins de repos arrivent sans son.")
        XCTAssertEqual(EtatNotifications(ecranVerrouille: false).texteRepos, "Cachées sur l'écran verrouillé")
        XCTAssertEqual(EtatNotifications(resume: true).texteRepos, "Retardées par le résumé programmé")
        XCTAssertEqual(EtatNotifications(son: false, activites: false).alerteSeance,
                       "Tes fins de repos arrivent sans son. Activités en direct coupées : ta séance ne s'affiche pas sur l'écran verrouillé.")
    }

    @MainActor
    func testLesRappelsDuJourSeProgramment() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-rappels-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let centre = CentreFactice()
        await centre.regler(etat: .accordee)
        a.centreRappels = centre
        XCTAssertFalse(a.reglagesRappels.unAllume)
        // Allumer les protéines à 18:00.
        let refus = await a.changerRappel(.proteines, on: true)
        XCTAssertNil(refus)
        await attendre(centre) { $0.keys.contains { $0 >= ReglagesRappels.Sorte.proteines.base && $0 < ReglagesRappels.Sorte.proteines.base + 7 } }
        let proteines = await centre.programmees.values.filter { $0.extra["rappel"] == "proteines" }
        XCTAssertGreaterThanOrEqual(proteines.count, 6)
        // Aujourd'hui, il manque des grammes ; les jours à venir, rien n'est noté : le texte dit l'objectif.
        XCTAssertTrue(proteines.allSatisfy { $0.titre == "Protéines" && ($0.texte.hasPrefix("Il te manque ") || $0.texte.hasPrefix("Rien de noté aujourd'hui : ton objectif est de ")) })
        XCTAssertTrue(proteines.contains { $0.texte.hasPrefix("Rien de noté aujourd'hui") })
        // Rien d'autre que ce qui est allumé.
        let autres = await centre.programmees.values.filter { $0.extra["rappel"] != "proteines" }
        XCTAssertTrue(autres.isEmpty)
        // Le réglage est gardé sur l'appareil : une autre ouverture de l'app le retrouve.
        XCTAssertTrue(a.reglagesRappels[.proteines].on)
        var r = Reglages(serveur: Banc.base, clePublique: "cle", dossier: dossier)
        r.delaiEnvoi = .milliseconds(15)
        XCTAssertTrue(Application(reglages: r).reglagesRappels[.proteines].on)
        // L'heure change : les notifications suivent.
        let heure = await a.changerRappel(.proteines, on: true, heure: "19:15")
        XCTAssertNil(heure)
        try? await Task.sleep(for: .milliseconds(1200))
        let tardives = await centre.programmees.values.filter { $0.extra["rappel"] == "proteines" }
        XCTAssertFalse(tardives.isEmpty)
        let utc = TimeZone(identifier: "UTC")!
        XCTAssertTrue(tardives.allSatisfy { Calendar(identifier: .gregorian).dateComponents(in: TimeZone.current, from: Date(timeIntervalSince1970: $0.quand / 1000)).minute == 15 }, "\(utc)")
        // Éteint : les notifications du jour partent.
        let eteint = await a.changerRappel(.proteines, on: false)
        XCTAssertNil(eteint)
        await attendre(centre) { $0.isEmpty }
        let vide = await centre.programmees
        XCTAssertTrue(vide.isEmpty)
    }

    @MainActor
    func testRappelsCoupesDansLesReglagesDeLIPhone() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-rappels-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let centre = CentreFactice()
        await centre.regler(etat: .refusee)
        a.centreRappels = centre
        let refus = await a.changerRappel(.eau, on: true)
        XCTAssertEqual(refus, "Les notifications sont coupées pour Askēsis. Active-les dans Réglages › Askēsis › Notifications, puis réessaie.")
        XCTAssertFalse(a.reglagesRappels[.eau].on, "il reste éteint")
        let questions = await centre.questions
        XCTAssertEqual(questions, 0, "refusé dans les Réglages : l'iPhone ne repose pas la question")
    }

    /// iOS demande à l'app s'il faut montrer une notification : elle n'est tue que si l'app est active. Écran qui se verrouille
    /// juste comme le repos finit, la séance encore « à l'écran » : elle se montre en entier.
    func testUneNotificationNEstTueQuAppActive() {
        for finDeRepos in [true, false] {
            for seance in [true, false] {
                XCTAssertEqual(Rappels.affichage(finDeRepos: finDeRepos, appActive: false, seanceALEcran: seance), .complete)
            }
        }
        XCTAssertEqual(Rappels.affichage(finDeRepos: true, appActive: true, seanceALEcran: true), .tue, "la séance sonne elle-même")
        XCTAssertEqual(Rappels.affichage(finDeRepos: true, appActive: true, seanceALEcran: false), .bandeau)
        XCTAssertEqual(Rappels.affichage(finDeRepos: false, appActive: true, seanceALEcran: false), .tue)
        XCTAssertEqual(Rappels.affichage(finDeRepos: false, appActive: true, seanceALEcran: true), .tue)
    }
}
