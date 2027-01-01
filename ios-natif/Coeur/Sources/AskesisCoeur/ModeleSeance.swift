import Foundation
import Observation

/// L'onglet « Séance », sans son dessin : la séance du jour, les programmes, les séances passées, et la séance en
/// train de se faire. Les écrans lisent cet état et appellent ces gestes ; tout le reste est dans `Entrainement`.
@MainActor
@Observable
public final class ModeleSeance {
    /// Une question à poser avant d'aller plus loin.
    public struct Question: Identifiable, Equatable, Sendable {
        public let id = UUID()
        public let texte: String
        public let ok: String
        public let refus: String
        /// « Abandonner », « Supprimer » : à écrire en rouge.
        public let danger: Bool
        let suite: Suite

        enum Suite: Equatable, Sendable {
            case inhabituel(ei: Int, si: Int, exercice: Int)
            case terminer
            case demarrer(programme: String?)
            case oubli(termine: Bool)
            case abandonner
            case supprimerSeance(String)
            case supprimerProgramme(String)
            case programmeDepuisSeance(JSONValeur)
        }

        public static func == (a: Question, b: Question) -> Bool { a.id == b.id }
    }

    /// La carte de la séance à faire.
    public struct SeanceDuJour: Equatable, Sendable {
        /// « Séance du jour », « Prochaine séance · demain soir ».
        public let titre: String
        public let programme: Carnet.CarteProgramme
        /// « Aujourd'hui », « lun. 7 déc. », ou « Jamais faite ».
        public let derniere: String
    }

    public private(set) var duJour: SeanceDuJour?
    /// Le corps de « Ta semaine » : les muscles de la semaine dans la couleur de leur zone.
    public private(set) var corps: Carnet.CorpsSemaine?
    /// Le mannequin féminin plutôt que masculin (le sexe du profil).
    public private(set) var femme = false
    public private(set) var programmes: [Carnet.CarteProgramme] = []
    public private(set) var seances: [Carnet.CarteSeance] = []
    /// « 3 séances · 42 séries » ces 7 derniers jours ; vide tant qu'il n'y a rien.
    public private(set) var semaine = ""
    /// La séance en cours, telle qu'elle s'affiche ; `nil` sans séance.
    public private(set) var vue: Entrainement.Vue?
    /// La même, sans les chronos : elle ne change que si la séance change. L'écran se dessine d'après elle, et ne lit dans `vue`
    /// que les chiffres qui avancent ; sinon il se referait en entier chaque seconde, les menus ouverts avec lui.
    public private(set) var ecran: Entrainement.Vue?
    /// Une séance est en cours. À part de `vue`, qui change chaque seconde : l'onglet se dessine d'après elle (il ne propose alors
    /// aucune autre séance).
    public private(set) var enSeance = false
    /// Le corps de la séance en cours : les muscles de la semaine, leurs noms autour.
    public private(set) var corpsEnCours: Entrainement.CorpsEnCours?
    public var question: Question?
    /// Ce qu'on vient de retirer et qu'on peut encore remettre.
    public private(set) var annulation: Entrainement.Annulation?
    /// Un record vient de tomber.
    public private(set) var fete: Entrainement.Fete?
    /// Le bilan de la séance qui vient de finir.
    public var bilan: Entrainement.Bilan?
    /// Ce qu'il faut dire après un geste refusé (tempo ou plage illisible).
    public var message: String?
    /// L'écran de la séance, un exercice à la fois ; comme `ecran`, il ne change que si la séance change.
    public private(set) var scene: Entrainement.Scene?
    /// Le repos qui avance, chaque seconde.
    public private(set) var compteRepos: Entrainement.CompteRepos?
    /// Tous les exercices de la séance, en une liste.
    public private(set) var lignesDeSeance: [Entrainement.LigneDeSeance] = []
    /// L'exercice ou la série qu'on est allé voir de soi-même ; le repos en petit pendant ce temps.
    @ObservationIgnored private var choix: Entrainement.Choix?
    @ObservationIgnored private var reposReduit = false
    /// Un repos vient de finir : monte d'un cran à chaque fois (l'écran vibre).
    public private(set) var sonneries = 0
    /// Le programme en cours de création ou de modification, tel que son éditeur l'affiche ; `nil` hors de l'éditeur.
    public private(set) var edition: Entrainement.VueEdition?
    /// Ce qu'on vient de retirer du programme en édition et qu'on peut encore remettre.
    public private(set) var annulationProgramme: Entrainement.AnnulationProgramme?
    /// L'écran Séance › Cardio : les minutes de la semaine, les dernières séances.
    public private(set) var cardio: Calculs.EcranCardio?
    /// La séance cardio qu'on vient de supprimer et qu'on peut encore remettre.
    public private(set) var annulationCardio: Depot.AnnulationCardio?

    @ObservationIgnored let application: Application
    @ObservationIgnored private var fuseau: TimeZone

    public init(application: Application, fuseau: TimeZone = .current) {
        self.application = application
        self.fuseau = fuseau
        rafraichir()
    }

    private var moteur: Entrainement? {
        guard let e = application.entrainement else { return nil }
        e.fuseau = fuseau
        return e
    }

    public var enCours: Bool { vue != nil }

    /// Relit les données (à appeler quand `application.version` bouge).
    public func rafraichir() {
        guard let e = moteur else {
            duJour = nil
            corps = nil
            programmes = []
            seances = []
            semaine = ""
            montrer(nil)
            corpsEnCours = nil
            edition = nil
            cardio = nil
            application.suivreLaSeance()
            return
        }
        e.relire()
        let carnet = e.carnet, auj = application.aujourdHui()
        programmes = carnet.programmes.indices.map { carnet.carte(programme: $0, aujourdHui: auj) }
        seances = carnet.historique.indices.map { carnet.carte(seance: $0, aujourdHui: auj) }
        let calculs = Calculs(coffre: e.depot.coffre, aujourdHui: auj, fuseau: fuseau)
        corps = carnet.corpsSemaine(aujourdHui: auj)
        femme = e.depot.coffre.profil["gender"] == .texte("f")
        duJour = calculs.seanceAAfficher().map { s in
            SeanceDuJour(titre: s.titre, programme: programmes[s.rang], derniere: s.derniere.isEmpty ? "Jamais faite" : DatesFr.proche(s.derniere, aujourdHui: auj))
        }
        let debut = Regles.natives ? Jours.decaler(auj, -6) : Calculs.lundiDe(auj)
        let cetteSemaine = carnet.historique.filter { h in (h["date"]?.texte).map { !MathJS.avant($0, debut) && !MathJS.avant(auj, $0) } ?? false }
        let series = cetteSemaine.reduce(0) { $0 + Calculs.seriesFaites($1) }
        semaine = series == 0 ? "" : "\(cetteSemaine.count) séance\(cetteSemaine.count > 1 ? "s" : "") · \(series) série\(series > 1 ? "s" : "")"
        montrer(e.vue())
        corpsEnCours = e.corpsEnCours()
        edition = e.vueEdition()
        cardio = calculs.ecranCardio()
        application.suivreLaSeance()
        application.apresSeanceDefis()
    }

    /// Le temps passe (chaque seconde, tant que l'écran de la séance est affiché) : le chrono, les repos.
    public func tic() {
        guard let e = moteur, e.seance != nil else { return }
        if !e.tic().isEmpty { sonneries += 1 }
        montrer(e.vue())
        application.suivreLaSeance()
    }

    private func montrer(_ nouvelle: Entrainement.Vue?) {
        vue = nouvelle
        let e = nouvelle == nil ? nil : moteur, nouvelleScene = e?.scene(choix, reposReduit: reposReduit)?.figee, lignes = e?.lignesDeSeance() ?? []
        if nouvelleScene != scene { scene = nouvelleScene }
        if lignes != lignesDeSeance { lignesDeSeance = lignes }
        let compte = e?.compteRepos()
        if compte != compteRepos { compteRepos = compte }
        let figee = nouvelle?.fige
        if figee != ecran { ecran = figee }
        if enSeance != (nouvelle != nil) { enSeance = nouvelle != nil }
    }

    /// Une série telle qu'elle est à cet instant : son repos, son chronomètre (le bloc de l'exercice, lui, est figé : `fige`).
    public func serie(_ ei: Int, _ si: Int) -> Entrainement.VueSerie? {
        guard let e = vue?.exercices, e.indices.contains(ei), e[ei].series.indices.contains(si) else { return nil }
        return e[ei].series[si]
    }

    /// Ce qu'il y avait à dire, une fois : à l'écran qui le montre de s'en charger.
    public func prendreMessage() -> String? {
        defer { message = nil }
        return message
    }

    public func oublierAnnulation() { annulation = nil }
    public func oublierFete() { fete = nil }

    // MARK: Démarrer, finir

    /// L'aperçu d'un programme avant de le démarrer.
    public func apercu(_ rang: Int) -> Carnet.ApercuProgramme? {
        guard let e = moteur, e.carnet.programmes.indices.contains(rang) else { return nil }
        return e.carnet.apercu(programme: rang, aujourdHui: application.aujourdHui())
    }

    /// Le détail d'une séance passée.
    public func detail(_ rang: Int) -> Carnet.DetailSeance? {
        guard let e = moteur, e.carnet.historique.indices.contains(rang) else { return nil }
        return e.carnet.detail(seance: rang, fuseau: fuseau)
    }

    /// Démarre la séance d'un programme, ou une séance vide (`nil`). Si une séance est déjà en cours, la question est posée d'abord.
    public func demarrer(programme id: String?) {
        guard let e = moteur else { return }
        if let q = e.questionDejaEnCours {
            question = Question(texte: q, ok: "Démarrer la nouvelle", refus: "Annuler", danger: true, suite: .demarrer(programme: id))
            return
        }
        lancer(id)
    }

    private func lancer(_ id: String?) {
        guard let e = moteur else { return }
        if let id { e.demarrer(programme: id) } else { e.demarrerLibre() }
        choix = nil
        reposReduit = false
        annulation = nil
        fete = nil
        rafraichir()
    }

    public func terminer() {
        guard let e = moteur else { return }
        finir(e.terminer())
    }

    private func finir(_ suite: Entrainement.SuiteFin) {
        switch suite {
        case .rien: break
        case .question(let t): question = Question(texte: t, ok: "Terminer", refus: "Annuler", danger: false, suite: .terminer)
        case .terminee(let b):
            bilan = b
            annulation = nil
            fete = nil
        }
        rafraichir()
    }

    public func demanderAbandon() {
        question = Question(texte: Entrainement.questionAbandon, ok: "Abandonner", refus: "Annuler", danger: true, suite: .abandonner)
    }

    /// Au retour dans l'app : une séance laissée en plan depuis plus de 30 min.
    public func auRetour() {
        guard question == nil, let o = moteur?.seanceOubliee() else { return }
        question = Question(texte: o.question, ok: o.ok, refus: o.refus, danger: !o.termine, suite: .oubli(termine: o.termine))
    }

    public func demanderSuppression(seance id: String) {
        question = Question(texte: "Supprimer définitivement cette séance de ton historique ?", ok: "Supprimer", refus: "Annuler", danger: true, suite: .supprimerSeance(id))
    }

    /// La réponse à la question posée. Vrai quand la séance en cours est à montrer : elle vient de démarrer, ou on la reprend.
    @discardableResult
    public func repondre(_ oui: Bool) -> Bool {
        guard let q = question, let e = moteur else { return false }
        question = nil
        var montrer = false
        switch q.suite {
        case .inhabituel(let ei, let si, let exercice): if oui { noter(e.confirmerInhabituel(ei, si, exercice: exercice), ei, si) }
        case .terminer: if oui { finir(e.terminer(verifie: true)) }
        case .demarrer(let id):
            if oui {
                lancer(id)
                montrer = true
            }
        case .oubli(let termine):
            montrer = !oui
            if !oui { e.reprendre() } else if termine { finir(e.terminer()) } else { e.abandonner() }
        case .abandonner: if oui { e.abandonner() }
        case .supprimerSeance(let id): if oui { if Regles.natives { e.depot.supprimerSeance(id) } else { e.depot.supprimer("seances_musculation", id: id) } }
        case .supprimerProgramme(let id): if oui { e.supprimerProgramme(id) }
        case .programmeDepuisSeance(let seance): if oui { e.creerProgramme(depuis: seance) }
        }
        rafraichir()
        return montrer && vue != nil
    }

    // MARK: Les séries

    private func noter(_ suite: Entrainement.SuiteCoche, _ ei: Int, _ si: Int) {
        switch suite {
        case .rien: break
        case .question(let t, let exercice):
            question = Question(texte: t, ok: "Valider la série", refus: "Corriger", danger: false, suite: .inhabituel(ei: ei, si: si, exercice: exercice))
        case .faite(let record, _):
            if let record { fete = record }
            // La séance reprend son cours : le repos en grand, puis la série suivante.
            choix = nil
            reposReduit = false
        }
        rafraichir()
    }

    public func valider(_ ei: Int, _ si: Int) { if let e = moteur { noter(e.valider(ei, si), ei, si) } }
    public func basculer(_ ei: Int, _ si: Int) { if let e = moteur { noter(e.basculer(ei, si), ei, si) } }

    // MARK: Se promener dans la séance

    /// Va voir un exercice (par son repère) : le repos continue en petit.
    public func allerA(exercice id: Int) {
        choix = Entrainement.Choix(exercice: id)
        reposReduit = true
        montrer(moteur?.vue())
    }
    /// Une série de l'exercice à l'écran dans le pavé : pour la corriger, la décocher, ou la faire avant une autre.
    public func choisir(serie si: Int) {
        guard let id = scene?.exercice?.id else { return }
        choix = Entrainement.Choix(exercice: id, serie: si)
        reposReduit = true
        montrer(moteur?.vue())
    }
    /// Revient à ce que la séance attend : le repos en grand s'il tourne encore, sinon la série à faire.
    public func reprendreLeFil() {
        choix = nil
        reposReduit = false
        montrer(moteur?.vue())
    }

    private func geste(_ faire: (Entrainement) -> Void) {
        guard let e = moteur else { return }
        faire(e)
        rafraichir()
    }

    public func ajuster(_ ei: Int, _ si: Int, _ champ: Entrainement.Champ, _ delta: Double) { geste { $0.ajuster(ei, si, champ, delta) } }
    public func saisir(_ ei: Int, _ si: Int, _ champ: Entrainement.Champ, _ texte: String) { geste { $0.saisir(ei, si, champ, texte) } }
    public func ajouterSerie(_ ei: Int) { geste { $0.ajouterSerie(ei) } }
    public func retirerSerie(_ ei: Int, _ si: Int) { geste { if let a = $0.retirerSerie(ei, si) { self.annulation = a } } }
    public func retirerExercice(_ ei: Int) { geste { if let a = $0.retirerExercice(ei) { self.annulation = a } } }
    public func annuler() {
        guard let a = annulation else { return }
        annulation = nil
        // Ce qui revient se voit : l'exercice remis est celui qu'on retrouve à l'écran.
        if case .exercice(let exo, _, _, _) = a.quoi { choix = Entrainement.Choix(exercice: exo.id) }
        geste { $0.annuler(a, recaler: true) }
    }
    public func reprendrePrecedente(_ ei: Int, _ si: Int) { geste { $0.reprendrePrecedente(ei, si) } }
    public func choisirTechnique(_ ei: Int, _ si: Int, _ technique: String?) { geste { $0.choisirTechnique(ei, si, technique) } }
    public func choisirRir(_ ei: Int, _ si: Int, _ valeur: Double?) { geste { $0.choisirRir(ei, si, valeur) } }
    public func ouvrirRir(_ ei: Int, _ si: Int) { geste { $0.ouvrirRir(ei, si) } }
    public func fermerRir() { geste { $0.fermerRir() } }
    public func basculerPaliers(_ ei: Int, _ si: Int) { geste { $0.basculerPaliers(ei, si) } }
    public func ajouterPalier(_ ei: Int, _ si: Int) { geste { $0.ajouterPalier(ei, si) } }
    public func modifierPalier(_ ei: Int, _ si: Int, _ pi: Int, _ champ: Entrainement.Champ, _ texte: String) {
        var t = Repas.rogner(texte)
        if let virgule = t.firstIndex(of: ",") { t.replaceSubrange(virgule...virgule, with: ".") }
        let v = JSONValeur.nombreDepuisTexte(t)
        geste { $0.modifierPalier(ei, si, pi, champ, t.isEmpty || !v.isFinite ? nil : max(0, v)) }
    }
    public func retirerPalier(_ ei: Int, _ si: Int, _ pi: Int) { geste { $0.retirerPalier(ei, si, pi) } }
    public func basculerChrono(_ ei: Int, _ si: Int) { geste { $0.basculerChrono(ei, si) } }
    /// Le chronomètre d'une tenue, qui avance chaque seconde (avec `vue`).
    public func chronoDeTenue(_ ei: Int, _ si: Int) -> (texte: String, enMarche: Bool)? {
        _ = vue
        return moteur?.chronoDeTenue(ei, si)
    }
    public func paliers(_ ei: Int, _ si: Int) -> [[String]] {
        _ = vue
        return moteur?.paliers(ei, si) ?? []
    }
    public func ajouterLest(_ ei: Int) { geste { $0.ajouterLest(ei) } }
    /// Le poids de la barre de cet exercice (10, 15 ou 20 kg), retenu pour les prochaines fois.
    public func choisirBarre(_ ei: Int, _ kg: Double) { geste { $0.choisirBarre(ei, kg) } }
    public func arreterRepos(_ ei: Int, _ si: Int) { geste { $0.arreterRepos(ei, si) } }
    public func ajusterRepos(_ ei: Int, _ delta: Double) { geste { if !$0.ajusterRepos(ei, delta).isEmpty { self.sonneries += 1 } } }

    // MARK: Les exercices

    public func basculerRepli(_ ei: Int) { geste { $0.basculerRepli(ei) } }
    public func replierTous(_ replier: Bool) { geste { $0.replierTous(replier) } }
    public func basculerNote(_ ei: Int) { geste { $0.basculerNote(ei) } }
    public func noter(_ ei: Int, _ texte: String) { geste { $0.noter(ei, texte) } }
    public func noterSeance(_ texte: String) { geste { $0.noterSeance(texte) } }
    public func changerTempo(_ ei: Int, _ texte: String) { geste { if let m = $0.changerTempo(ei, texte) { self.message = m } } }
    public func changerPlage(_ ei: Int, _ texte: String) { geste { if let m = $0.changerPlage(ei, texte) { self.message = m } } }
    public func appliquerSuggestion(_ ei: Int) { geste { $0.appliquerSuggestion(ei) } }
    public func ignorerSuggestion(_ ei: Int) { geste { $0.ignorerSuggestion(ei) } }
    public func ajouterExercice(_ id: String) { geste { $0.ajouterExercice(id) } }
    public func remplacerExercice(_ ei: Int, par id: String) {
        // Le remplaçant a un repère neuf : on reste sur lui.
        let aLEcran = scene?.exercice?.rang == ei
        geste {
            $0.remplacerExercice(ei, par: id)
            if aLEcran, let exos = $0.seance?.exercices, exos.indices.contains(ei) { self.choix = Entrainement.Choix(exercice: exos[ei].id) }
        }
    }
    public func deplacerExercice(_ ei: Int, _ delta: Int) { geste { $0.deplacerExercice(ei, delta) } }

    // Retirer, déplacer : l'exercice est désigné par son repère, pas par sa position. Un bloc encore à l'écran pendant que
    // la liste bouge ne peut pas agir sur le voisin qui a pris sa place ; un exercice déjà parti : rien.
    private func rang(exercice id: Int) -> Int? { moteur?.seance?.exercices.firstIndex { $0.id == id } }
    public func retirer(exercice id: Int) { if let i = rang(exercice: id) { retirerExercice(i) } }
    /// Déplace un exercice d'autant de places (vers le haut si c'est négatif).
    public func deplacer(exercice id: Int, de delta: Int) { if let i = rang(exercice: id) { deplacerExercice(i, delta) } }

    // MARK: Les programmes

    public func creerProgramme() { geste { $0.creerProgramme() } }
    public func modifierProgramme(_ id: String) { geste { $0.modifierProgramme(id) } }
    public func dupliquerProgramme(_ id: String) { geste { $0.dupliquerProgramme(id) } }
    public func demanderSuppression(programme id: String) {
        question = Question(texte: Entrainement.questionSuppressionProgramme, ok: "Supprimer", refus: "Annuler", danger: true, suite: .supprimerProgramme(id))
    }
    /// Le bilan est refermé : pour une séance sans programme, on propose d'en faire un.
    public func fermerBilan() {
        guard let b = bilan else { return }
        bilan = nil
        if b.libre {
            question = Question(texte: Entrainement.questionProgrammeDepuisSeance, ok: "Créer le programme", refus: "Non merci", danger: false, suite: .programmeDepuisSeance(b.entree))
        }
    }
    public var editionModifiee: Bool { moteur?.editionModifiee ?? false }

    public func fermerEdition() {
        annulationProgramme = nil
        geste { $0.fermerEdition() }
    }
    public func nommerProgramme(_ nom: String) { geste { $0.nommerProgramme(nom) } }
    public func ajouterAuProgramme(_ id: String) { geste { $0.ajouterAuProgramme(id) } }
    public func remplacerDansProgramme(_ i: Int, par id: String) { geste { $0.remplacerDansProgramme(i, par: id) } }
    public func retirerDuProgramme(_ i: Int) { geste { if let a = $0.retirerDuProgramme(i) { self.annulationProgramme = a } } }
    public func deplacerDansProgramme(_ i: Int, _ delta: Int) { geste { $0.deplacerDansProgramme(i, delta) } }
    private func rangAuProgramme(_ id: Int) -> Int? { moteur?.edition?.exercices.firstIndex { $0.id == id } }
    public func retirerDuProgramme(exercice id: Int) { if let i = rangAuProgramme(id) { retirerDuProgramme(i) } }
    public func deplacerDansProgramme(exercice id: Int, de delta: Int) { if let i = rangAuProgramme(id) { deplacerDansProgramme(i, delta) } }
    public func basculerSuperset(_ i: Int) { geste { $0.basculerSuperset(i) } }
    public func ajouterLestAuProgramme(_ i: Int) { geste { $0.ajouterLestAuProgramme(i) } }
    public func changerTempoDuProgramme(_ i: Int, _ texte: String) { geste { if let m = $0.changerTempoDuProgramme(i, texte) { self.message = m } } }
    public func changerPlageDuProgramme(_ i: Int, _ texte: String) { geste { if let m = $0.changerPlageDuProgramme(i, texte) { self.message = m } } }
    public func modifierSerieDuProgramme(_ i: Int, _ si: Int, _ champ: Entrainement.Champ, _ texte: String) {
        var t = Repas.rogner(texte)
        if let virgule = t.firstIndex(of: ",") { t.replaceSubrange(virgule...virgule, with: ".") }
        let v = JSONValeur.nombreDepuisTexte(t)
        geste { $0.modifierSerieDuProgramme(i, si, champ, t.isEmpty || !v.isFinite ? nil : max(0, v)) }
    }
    public func choisirTechniqueDuProgramme(_ i: Int, _ si: Int, _ technique: String?) { geste { $0.choisirTechniqueDuProgramme(i, si, technique) } }
    public func ajouterSerieAuProgramme(_ i: Int) { geste { $0.ajouterSerieAuProgramme(i) } }
    public func retirerSerieDuProgramme(_ i: Int, _ si: Int) { geste { if let a = $0.retirerSerieDuProgramme(i, si) { self.annulationProgramme = a } } }
    public func annulerDansProgramme() {
        guard let a = annulationProgramme else { return }
        annulationProgramme = nil
        geste { $0.annuler(a) }
    }
    public func oublierAnnulationProgramme() { annulationProgramme = nil }
    /// Enregistre le programme ; faux (et un message) s'il manque un nom ou un exercice.
    @discardableResult
    public func enregistrerProgramme() -> Bool {
        guard let e = moteur else { return false }
        if let m = e.enregistrerProgramme() {
            message = m
            return false
        }
        annulationProgramme = nil
        rafraichir()
        return true
    }

    // MARK: La bibliothèque

    /// La bibliothèque telle qu'on y choisit un exercice : la recherche, le muscle (« » pour tous), le matériel
    /// (« » pour tout), tous les exercices ou seulement ceux déjà pratiqués — dans l'ordre de l'appli web.
    public func choix(recherche: String = "", groupe: String = "", materiel: String = "", onglet: Carnet.ChoixExercices.Onglet = .tous) -> Carnet.ChoixExercices {
        guard let e = moteur else { return Carnet.ChoixExercices(compte: "", principaux: [], secondaires: [], titreSecondaires: "", vide: nil) }
        let auj = application.aujourdHui()
        // Les niveaux de force se rapportent au dernier poids connu.
        let poids = Calculs(coffre: e.depot.coffre, aujourdHui: auj, fuseau: fuseau).dernierPoidsConnu(auj)
        return e.carnet.choix(recherche: recherche, groupe: groupe, materiel: materiel, onglet: onglet, aujourdHui: auj, poidsCorps: poids)
    }

    /// Les exercices qui peuvent remplacer celui-ci : même muscle, même type de mouvement d'abord.
    public func similaires(_ exerciceId: String) -> [Carnet.ChoixExercices.Ligne] {
        guard let e = moteur else { return [] }
        let carnet = e.carnet, dates = carnet.dernieresDates(), auj = application.aujourdHui()
        return carnet.similaires(exerciceId).map { carnet.ligne($0, dates: dates, aujourdHui: auj) }
    }

    /// La clé du groupe musculaire d'un exercice (pour sa vignette).
    public func groupe(exercice id: String) -> String? { moteur?.carnet.trouver(.texte(id))?.groupe }

    // MARK: La fiche d'un exercice

    /// La fiche d'un exercice : comment le faire, où on en est (chiffres, records, niveau de force), toutes les fois
    /// où on l'a fait. Rien pour un exercice inconnu.
    public func fiche(_ exerciceId: String) -> Carnet.FicheExercice? {
        guard let e = moteur else { return nil }
        let auj = application.aujourdHui()
        let poids = Calculs(coffre: e.depot.coffre, aujourdHui: auj, fuseau: fuseau).dernierPoidsConnu(auj)
        return e.carnet.fiche(exerciceId, aujourdHui: auj, poidsCorps: poids)
    }

    /// La courbe de progression d'un exercice sur une période.
    public func courbe(_ exerciceId: String, periode: Carnet.Periode) -> Carnet.Courbe {
        guard let e = moteur else { return Carnet.Courbe(dates: [], series: []) }
        return e.carnet.courbe(exerciceId, periode: periode, aujourdHui: application.aujourdHui())
    }

    // MARK: Ses propres exercices

    /// Un exercice créé par la personne, tel qu'on le modifie.
    public struct ExercicePerso: Equatable, Sendable, Identifiable {
        /// `nil` : un nouvel exercice.
        public var id: String?
        public var nom = ""
        public var groupe = Bibliotheque.groupes.first?.cle ?? ""
        public var secondaires: [String] = []
        public var materiel = Bibliotheque.materiels.first?.cle ?? ""
        public var auTemps = false
        /// Le lien d'une photo, facultatif.
        public var photo = ""

        public init() {}
    }

    /// De quoi modifier un de ses exercices ; rien si ce n'est pas le sien.
    public func exercicePerso(_ id: String) -> ExercicePerso? {
        guard let e = moteur, let v = e.depot.coffre.exercicesPerso.first(where: { $0["id"]?.texte == id }) else { return nil }
        var x = ExercicePerso()
        x.id = id
        x.nom = v["nom"]?.texte ?? ""
        x.groupe = v["groupe"]?.texte ?? x.groupe
        x.secondaires = (v["secondaires"]?.liste ?? []).compactMap(\.texte)
        x.materiel = v["materiel"]?.texte ?? x.materiel
        if x.materiel == "machine" && v["disques"] == .bool(true) { x.materiel = Bibliotheque.machineADisques.cle }
        x.auTemps = v["temps"] == .bool(true)
        x.photo = v["img"]?.liste?.first?.texte ?? ""
        return x
    }

    /// Les muscles secondaires qu'on peut cocher pour ce muscle principal : clé et nom.
    public func secondairesProposes(_ principal: String) -> [(cle: String, nom: String)] {
        Entrainement.secondairesProposes(principal).map { ($0, Bibliotheque.nomGroupe($0)) }
    }

    /// Enregistre un exercice créé ou modifié. Rend ce qu'il faut dire quand il est refusé (pas de nom, lien de photo
    /// qui ne va pas), rien quand c'est fait.
    public func enregistrer(_ x: ExercicePerso) -> String? {
        guard let e = moteur else { return nil }
        // « Machine à disques » est une machine pour l'appli web ; l'app y ajoute les disques. Le muscle principal ne reste pas parmi les secondaires.
        let disques = x.materiel == Bibliotheque.machineADisques.cle
        let message = e.enregistrerExercice(x.id, nom: x.nom, groupe: x.groupe, secondaires: x.secondaires.filter { $0 != x.groupe }, materiel: disques ? "machine" : x.materiel, disques: disques, auTemps: x.auTemps, photo: x.photo)
        if message == nil { rafraichir() }
        return message
    }

    // MARK: Le cardio

    /// Ouvre la fenêtre « Séance cardio » : sur une séance notée, pour la modifier — sinon une nouvelle séance.
    public func saisieCardio(jour: String? = nil, index: Int? = nil) -> SaisieCardio? {
        guard let depot = moteur?.depot else { return nil }
        let auj = application.aujourdHui()
        var s = depot.ouvrirCardio(jour: jour, index: index, aujourdHui: auj)
        // Écrite comme on la tape et comme on la lit partout ailleurs : « 9,4 ».
        s.distance = s.distance.replacingOccurrences(of: ".", with: ",")
        depot.preparer(s, aujourdHui: auj)
        return s
    }

    /// Le jour de la séance vient de changer dans la fenêtre : sa journée s'ouvre, comme dans l'appli web.
    public func preparer(_ s: SaisieCardio) { moteur?.depot.preparer(s, aujourdHui: application.aujourdHui()) }

    /// L'en-tête de la fenêtre, d'après ce qui est tapé : l'activité, la dépense estimée, l'allure.
    public func heros(_ s: SaisieCardio) -> Depot.HerosCardio? { moteur?.depot.heros(s, aujourdHui: application.aujourdHui()) }

    /// Enregistre la séance. `verifie` : la personne a répondu « Enregistrer quand même » à la question posée.
    public func enregistrer(_ s: SaisieCardio, verifie: Bool = false) -> Depot.SuiteCardio {
        guard let depot = moteur?.depot else { return .faite }
        let suite = depot.enregistrer(s, aujourdHui: application.aujourdHui(), verifie: verifie)
        if suite == .faite { rafraichir() }
        return suite
    }

    /// Supprime la séance ouverte dans la fenêtre ; elle peut encore être remise.
    public func supprimer(_ s: SaisieCardio) {
        guard let depot = moteur?.depot else { return }
        if let a = depot.supprimerCardio(s) { annulationCardio = a }
        rafraichir()
    }

    public func annulerCardio() {
        guard let a = annulationCardio, let depot = moteur?.depot else { return }
        annulationCardio = nil
        depot.annuler(a)
        rafraichir()
    }

    public func oublierAnnulationCardio() { annulationCardio = nil }
}
