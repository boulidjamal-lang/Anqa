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
    public private(set) var programmes: [Carnet.CarteProgramme] = []
    public private(set) var seances: [Carnet.CarteSeance] = []
    /// « 3 séances · 42 séries » cette semaine ; vide tant qu'il n'y a rien.
    public private(set) var semaine = ""
    /// La séance en cours, telle qu'elle s'affiche ; `nil` sans séance.
    public private(set) var vue: Entrainement.Vue?
    public var question: Question?
    /// Ce qu'on vient de retirer et qu'on peut encore remettre.
    public private(set) var annulation: Entrainement.Annulation?
    /// Un record vient de tomber.
    public private(set) var fete: Entrainement.Fete?
    /// Le bilan de la séance qui vient de finir.
    public var bilan: Entrainement.Bilan?
    /// Ce qu'il faut dire après un geste refusé (tempo ou plage illisible).
    public var message: String?
    /// L'exercice à amener à l'écran (celui qui vient de s'ouvrir).
    public private(set) var aMontrer: Int?
    /// Un repos vient de finir : monte d'un cran à chaque fois (l'écran vibre).
    public private(set) var sonneries = 0

    @ObservationIgnored private let application: Application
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
            programmes = []
            seances = []
            semaine = ""
            vue = nil
            return
        }
        e.relire()
        let carnet = e.carnet, auj = application.aujourdHui()
        programmes = carnet.programmes.indices.map { carnet.carte(programme: $0, aujourdHui: auj) }
        seances = carnet.historique.indices.map { carnet.carte(seance: $0, aujourdHui: auj) }
        let calculs = Calculs(coffre: e.depot.coffre, aujourdHui: auj, fuseau: fuseau)
        duJour = calculs.seanceAAfficher().map { s in
            SeanceDuJour(titre: s.titre, programme: programmes[s.rang], derniere: s.derniere.isEmpty ? "Jamais faite" : DatesFr.proche(s.derniere, aujourdHui: auj))
        }
        let lundi = Calculs.lundiDe(auj)
        let cetteSemaine = carnet.historique.filter { h in (h["date"]?.texte).map { !MathJS.avant($0, lundi) && !MathJS.avant(auj, $0) } ?? false }
        let series = cetteSemaine.reduce(0) { $0 + Calculs.seriesFaites($1) }
        semaine = series == 0 ? "" : "\(cetteSemaine.count) séance\(cetteSemaine.count > 1 ? "s" : "") · \(series) série\(series > 1 ? "s" : "")"
        vue = e.vue()
    }

    /// Le temps passe (chaque seconde, tant que l'écran de la séance est affiché) : le chrono, les repos.
    public func tic() {
        guard let e = moteur, e.seance != nil else { return }
        if !e.tic().isEmpty { sonneries += 1 }
        vue = e.vue()
    }

    public func oublierAnnulation() { annulation = nil }
    public func oublierFete() { fete = nil }
    public func oublierAMontrer() { aMontrer = nil }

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

    /// La réponse à la question posée.
    public func repondre(_ oui: Bool) {
        guard let q = question, let e = moteur else { return }
        question = nil
        switch q.suite {
        case .inhabituel(let ei, let si, let exercice): if oui { noter(e.confirmerInhabituel(ei, si, exercice: exercice), ei, si) }
        case .terminer: if oui { finir(e.terminer(verifie: true)) }
        case .demarrer(let id): if oui { lancer(id) }
        case .oubli(let termine):
            if !oui { e.reprendre() } else if termine { finir(e.terminer()) } else { e.abandonner() }
        case .abandonner: if oui { e.abandonner() }
        case .supprimerSeance(let id): if oui { e.depot.supprimer("seances_musculation", id: id) }
        }
        rafraichir()
    }

    // MARK: Les séries

    private func noter(_ suite: Entrainement.SuiteCoche, _ ei: Int, _ si: Int) {
        switch suite {
        case .rien: break
        case .question(let t, let exercice):
            question = Question(texte: t, ok: "Valider la série", refus: "Corriger", danger: false, suite: .inhabituel(ei: ei, si: si, exercice: exercice))
        case .faite(let record, let suivant):
            if let record { fete = record }
            if let suivant { aMontrer = suivant }
        }
        rafraichir()
    }

    public func valider(_ ei: Int, _ si: Int) { if let e = moteur { noter(e.valider(ei, si), ei, si) } }
    public func basculer(_ ei: Int, _ si: Int) { if let e = moteur { noter(e.basculer(ei, si), ei, si) } }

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
        geste { $0.annuler(a) }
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
    public func ajouterLest(_ ei: Int) { geste { $0.ajouterLest(ei) } }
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
    public func remplacerExercice(_ ei: Int, par id: String) { geste { $0.remplacerExercice(ei, par: id) } }
    public func deplacerExercice(_ ei: Int, _ delta: Int) { geste { $0.deplacerExercice(ei, delta) } }

    // MARK: La bibliothèque

    /// Un exercice de la bibliothèque, tel qu'il se choisit.
    public struct Choix: Identifiable, Equatable, Sendable {
        public let id: String
        public let nom: String
        public let nomEn: String
        /// « Pectoraux · Barre ».
        public let detail: String
        public let groupe: String
        public let materiel: String
        public let perso: Bool
    }

    /// Les exercices proposés, filtrés : par texte (nom français ou anglais, sans tenir compte des accents ni des
    /// majuscules), par groupe musculaire, par matériel. Triés par nom.
    public func exercices(recherche: String = "", groupe: String? = nil, materiel: String? = nil) -> [Choix] {
        guard let e = moteur else { return [] }
        let mots = Calculs.normaliserRecherche(.texte(recherche)).split(separator: " ").map(String.init)
        return e.carnet.biblio.exercices.compactMap { x -> (String, Choix)? in
            if let groupe, x.groupe != groupe { return nil }
            if let materiel, x.materiel != materiel { return nil }
            let cle = Calculs.normaliserRecherche(.texte(x.nom))
            if !mots.isEmpty {
                let foin = cle + " " + Calculs.normaliserRecherche(.texte(x.nomEn))
                if !mots.allSatisfy({ foin.contains($0) }) { return nil }
            }
            return (cle, Choix(id: x.id, nom: x.nom, nomEn: x.nomEn, detail: [Bibliotheque.nomGroupe(x.groupe), Bibliotheque.nomMateriel(x.materiel)].filter { !$0.isEmpty }.joined(separator: " · "),
                               groupe: x.groupe, materiel: x.materiel, perso: x.perso))
        }.sorted { $0.0 < $1.0 }.map(\.1)
    }
}
