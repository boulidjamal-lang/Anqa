import Foundation
import Observation

/// Le bilan d'une saison (`bilanSaisonHTML`) : ce que chaque geste a rapporté, les récompenses gagnées, la prochaine.
public struct BilanSaison: Equatable, Sendable {
    public struct Chiffre: Equatable, Sendable, Identifiable {
        public var id: String { libelle }
        public let valeur: String
        public let libelle: String
        /// Un symbole SF (le web en tire l'icône de son jeu).
        public let symbole: String
    }

    public let saison: Saison
    public let palier: Int
    public let xp: Int
    public let enCours: Bool
    public let chiffres: [Chiffre]
    public let recompenses: [PasseSaisonRegles.Recompense]
    /// « Prochaine : Cadre Bronze au palier 5, encore 120 XP » (saison en cours seulement).
    public let prochaine: String?
    /// « 5 janvier → 28 février ».
    public let periode: String
}

extension Application {
    /// Les deux petits fichiers du passe : la saison qu'on a vue en dernier, et le bilan d'une saison terminée qui attend
    /// d'être montré (le web les garde dans `anqaa_trophees` et `anqaa_bilan_saison`).
    var fichierSaisonVue: URL? { dossierDuCompte?.appendingPathComponent("saison-vue") }
    var fichierBilanEnAttente: URL? { dossierDuCompte?.appendingPathComponent("bilan-saison") }

    func lireFichierTexte(_ f: URL?) -> String? {
        guard let f, let t = try? String(contentsOf: f, encoding: .utf8), !t.isEmpty else { return nil }
        return t
    }

    func ecrireFichierTexte(_ texte: String?, _ f: URL?) {
        guard let f else { return }
        if let texte { try? Data(texte.utf8).write(to: f, options: .atomic) } else { try? FileManager.default.removeItem(at: f) }
    }
}

/// Le passe de saison à l'écran : le palier, l'XP, les défis de la semaine, les bilans.
@MainActor
@Observable
public final class ModeleSaison {
    @ObservationIgnored private let application: Application
    @ObservationIgnored private let fuseau: TimeZone

    public private(set) var passe: PasseSaison
    /// Les saisons terminées qui ont rapporté de l'XP, la plus récente d'abord (6 au plus à l'écran).
    public private(set) var passees: [SaisonPassee] = []
    /// Le plus haut palier atteint, toutes saisons confondues.
    public private(set) var palierMax = 0
    /// La saison qui vient de se terminer : son bilan est à montrer une fois.
    public private(set) var bilanAMontrer: Saison?

    public init(application: Application, fuseau: TimeZone = .current) {
        self.application = application
        self.fuseau = fuseau
        self.passe = Calculs(journees: [:], profil: [:], programmes: [], seances: [], aujourdHui: application.aujourdHui(), fuseau: fuseau).passeSaison()
        actualiser()
    }

    private var calculs: Calculs? {
        application.depot.map { Calculs(coffre: $0.coffre, aujourdHui: application.aujourdHui(), fuseau: fuseau) }
    }

    /// Relit les données (à appeler quand `application.version` bouge).
    public func actualiser() {
        guard let c = calculs else { return }
        passe = c.passeSaison()
        passees = c.saisonsPassees()
        palierMax = c.palierMax(passe, passees: passees)
        // Une nouvelle saison s'ouvre : le bilan de celle d'avant s'affichera une fois (sur Séance ou Profil).
        if let vue = application.lireFichierTexte(application.fichierSaisonVue), vue != passe.saison.id, Saison.parId(vue) != nil {
            application.ecrireFichierTexte(vue, application.fichierBilanEnAttente)
        }
        if application.lireFichierTexte(application.fichierSaisonVue) != passe.saison.id { application.ecrireFichierTexte(passe.saison.id, application.fichierSaisonVue) }
        bilanAMontrer = application.lireFichierTexte(application.fichierBilanEnAttente).flatMap(Saison.parId)
    }

    /// Le bilan a été montré : il ne reviendra pas.
    public func bilanVu() {
        application.ecrireFichierTexte(nil, application.fichierBilanEnAttente)
        bilanAMontrer = nil
    }

    public struct LigneBilan: Equatable, Sendable, Identifiable {
        public var id: String { saison.id }
        public let saison: Saison
        public let palier: Int
        public let enCours: Bool
    }

    /// Les saisons dont on peut ouvrir le bilan : celle en cours, puis les passées (6 au plus).
    public var saisonsDuBilan: [LigneBilan] {
        [LigneBilan(saison: passe.saison, palier: passe.palier, enCours: true)] + passees.prefix(6).map { LigneBilan(saison: $0.saison, palier: $0.palier, enCours: false) }
    }

    public func bilan(_ saison: Saison) -> BilanSaison? {
        guard let c = calculs else { return nil }
        let p = c.passeSaison(saison), d = p.detail, auj = application.aujourdHui()
        let enCours = !MathJS.avant(auj, saison.debut) && !MathJS.avant(saison.fin, auj)
        let fin = enCours ? auj : saison.fin
        var semaines = 0, l = Calculs.lundiDe(saison.debut), garde = 0
        while !MathJS.avant(fin, l) && garde < 600 {
            semaines += 1
            garde += 1
            l = Jours.decaler(l, 7)
        }
        func n(_ xp: Int, _ gain: Int) -> Int { Int(MathJS.arrondi(Double(xp) / Double(gain))) }
        func pl(_ v: Int, _ mot: String) -> String { mot + (v > 1 ? "s" : "") }
        let muscu = n(d.muscu, PasseSaisonRegles.gainMuscu), cardio = n(d.cardio, PasseSaisonRegles.gainCardio), record = n(d.record, PasseSaisonRegles.gainRecord)
        let journee = n(d.journee, PasseSaisonRegles.gainJournee), defis = n(d.defiSemaine, PasseSaisonRegles.gainDefiSemaine), pesee = n(d.pesee, PasseSaisonRegles.gainPesee)
        var chiffres: [BilanSaison.Chiffre] = [
            .init(valeur: "\(muscu)", libelle: pl(muscu, "séance") + " de muscu", symbole: "dumbbell.fill"),
            .init(valeur: "\(cardio)", libelle: pl(cardio, "séance") + " de cardio", symbole: "figure.run"),
            .init(valeur: "\(record)", libelle: pl(record, "record"), symbole: "trophy.fill"),
            .init(valeur: "\(journee)", libelle: pl(journee, "journée") + " " + pl(journee, "notée"), symbole: "book.closed.fill"),
            .init(valeur: "\(defis) / \(semaines * 3)", libelle: "défis de la semaine", symbole: "target"),
            .init(valeur: "\(pesee)", libelle: pl(pesee, "pesée"), symbole: "scalemass.fill"),
        ]
        if d.defiGymbro > 0 {
            let g = n(d.defiGymbro, PasseSaisonRegles.gainDefiGymbro)
            chiffres.append(.init(valeur: "\(g)", libelle: pl(g, "défi") + " gymbro " + pl(g, "gagné"), symbole: "person.2.fill"))
        }
        let prochaine = enCours ? p.prochaineRecompense.map { "Prochaine : \($0.nom) au palier \($0.palier), encore \(Carnet.milliersFr(Double($0.palier * PasseSaisonRegles.xpParPalier - p.xp))) XP." } : nil
        return BilanSaison(saison: saison, palier: p.palier, xp: p.xp, enCours: enCours, chiffres: chiffres, recompenses: p.recompensesGagnees, prochaine: prochaine,
                           periode: "\(DatesFr.apresLe(DatesFr.jourEtMois(saison.debut))) → \(DatesFr.apresLe(DatesFr.jourEtMois(saison.fin)))")
    }
}
