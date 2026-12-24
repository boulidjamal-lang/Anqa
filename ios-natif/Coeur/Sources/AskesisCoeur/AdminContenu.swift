import Foundation
import Observation

// MARK: - Les recettes de tous les comptes

/// Une recette d'un compte, vue de l'Administration (`chargerRecettesAdmin`).
public struct RecetteAdmin: Equatable, Sendable, Identifiable {
    public var id: String { utilisateur + "|" + recetteId }
    public let utilisateur: String
    public let recetteId: String
    /// L'adresse du créateur, sinon le début de son identifiant.
    public let email: String
    /// La recette telle que le serveur la garde, avec son `id`.
    public let donnees: JSONValeur
    public var nom: String { donnees["nom"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? "" }
    public var partagee: Bool { MathJS.vrai(donnees["partagee"]) }
    public var ingredients: [JSONValeur] { donnees["ingredients"]?.liste ?? [] }
    /// « Flocons d'avoine — 80 g », un par ingrédient.
    public var lignesIngredients: [String] {
        ingredients.map { (($0["nom"].map { $0.estNul ? "" : $0.chaineJS }) ?? "") + " — \(Int(MathJS.arrondi(MathJS.nombre($0["grammes"], ou: 0)))) g" }
    }
}

/// Les recettes de tous les comptes (`afficherFeuillRecettesAdmin`) : les rendre accessibles à tous, les modifier, les supprimer.
@MainActor
@Observable
public final class ModeleRecettesAdmin {
    public let admin: ModeleAdmin
    public var nom = ""
    public var createur = ""
    public private(set) var recettes: [RecetteAdmin] = []
    public private(set) var message: String? = "Chargement…"

    public init(admin: ModeleAdmin) { self.admin = admin }

    var application: Application { admin.application }

    public func charger() async {
        guard let s = try? await application.serveurAdmin() else { message = Admin.horsLigne; return }
        do {
            let lignes = try await s.toutesLesLignes("recettes_perso", [("select", "id,utilisateur,donnees,maj"), ("order", "id.asc")])
            recettes = lignes.compactMap { r in
                guard let u = r["utilisateur"]?.chaineJS, let id = r["id"]?.chaineJS else { return nil }
                var d = r["donnees"]?.objet ?? [:]
                d["id"] = r["id"]
                return RecetteAdmin(utilisateur: u, recetteId: id, email: admin.parId[u]?.email ?? String(u.prefix(8)), donnees: .objet(d))
            }
            message = nil
        } catch { message = "Chargement impossible : " + Messages.compte(error) }
    }

    public var affichees: [RecetteAdmin] {
        let n = Calculs.normaliserRecherche(.texte(nom)), c = Calculs.normaliserRecherche(.texte(createur))
        return recettes.filter { r in
            (n.isEmpty || Calculs.normaliserRecherche(.texte(r.nom)).contains(n)) && (c.isEmpty || Calculs.normaliserRecherche(.texte(r.email)).contains(c))
        }
    }

    /// « alex@… · 420 kcal/portion · P 32g · G 48g · L 9g · 2 portion(s) ».
    public func meta(_ r: RecetteAdmin) -> String {
        let t = Recettes.totaux(r.donnees)
        func a(_ x: Double) -> Int { Int(MathJS.arrondi(x)) }
        return r.email + " · \(a(t.parPortionKcal)) kcal/portion · P \(a(t.parPortionP))g · G \(a(t.parPortionC))g · L \(a(t.parPortionF))g · "
            + JSONValeur.chaineJS(Self.portions(r.donnees)) + " portion(s)"
    }

    public func questionPartage(_ r: RecetteAdmin) -> String {
        r.partagee ? "Retirer « \(r.nom) » du partage ? Elle redeviendra privée à \(r.email)." : "Rendre « \(r.nom) » visible et utilisable par tous les comptes ?"
    }

    /// Rend la recette accessible à tous (ou la retire du partage) : un drapeau dans ses données (`basculerPartageRecetteAdmin`).
    public func basculerPartage(_ r: RecetteAdmin) async -> String? {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        let nouveau = !r.partagee
        var d = r.donnees.objet ?? [:]
        d["partagee"] = .bool(nouveau)
        let maj = application.horloge() * 1000
        d["maj"] = .nombre(maj.rounded())
        d["utilisateur"] = nil; d["email"] = nil; d["partageePar"] = nil
        do {
            try await s.modifierAdmin("recettes_perso", ["donnees": .objet(d), "maj": .nombre(maj.rounded())], [("utilisateur", "eq." + r.utilisateur), ("id", "eq." + r.recetteId)])
        } catch { return "Impossible de modifier le partage : " + Messages.compte(error) }
        await s.adminConsigner(nouveau ? "recette_partagee" : "recette_retiree_du_partage", cible: r.recetteId, libelle: r.nom, detail: ["createur": .texte(r.email)])
        await charger()
        await application.chargerRecettesPartagees()
        return nil
    }

    public func questionSupprimer(_ r: RecetteAdmin) -> String {
        "Supprimer « " + (r.nom.isEmpty ? "cette recette" : r.nom) + " » (" + r.email + ") ?\n\nElle disparaît pour son créateur et pour tous ceux qui la voyaient. Les repas déjà notés ne changent pas."
    }

    /// `Number(x.portions) || 1`.
    static func portions(_ x: JSONValeur) -> Double {
        let n = (x["portions"] ?? .nul).nombreJS
        return n.isNaN || n == 0 ? 1 : n
    }

    static func resume(_ x: JSONValeur) -> JSONValeur {
        ["nom": x["nom"] ?? .nul, "portions": .nombre(Self.portions(x)),
         "ingredients": .liste((x["ingredients"]?.liste ?? []).map { ["nom": $0["nom"] ?? .nul, "grammes": .nombre(MathJS.arrondi(MathJS.nombre($0["grammes"], ou: 0)))] })]
    }

    /// Supprime une recette de n'importe quel compte (`supprimerRecetteAdmin`).
    public func supprimer(_ r: RecetteAdmin) async -> String? {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        do { try await s.effacerAdmin("recettes_perso", [("utilisateur", "eq." + r.utilisateur), ("id", "eq." + r.recetteId)]) } catch { return "Suppression impossible : " + Messages.compte(error) }
        await s.adminConsigner("recette_supprimee_admin", cible: r.recetteId, libelle: r.nom.isEmpty ? "cette recette" : r.nom,
                               detail: ["createur": .texte(r.email), "portions": .nombre(Self.portions(r.donnees)),
                                        "ingredients": .liste(r.ingredients.map { ["nom": $0["nom"] ?? .nul, "grammes": .nombre(MathJS.arrondi(MathJS.nombre($0["grammes"], ou: 0)))] })])
        await apres(r.utilisateur)
        return nil
    }

    /// Enregistre une recette modifiée dans l'éditeur (`enregistrerRecetteAdmin`) : le partage reste celui du serveur.
    public func enregistrer(_ r: RecetteAdmin, recette: JSONValeur) async -> String? {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        var d = recette.objet ?? [:]
        let maj = (application.horloge() * 1000).rounded()
        d["maj"] = .nombre(maj)
        d["utilisateur"] = nil; d["email"] = nil; d["partageePar"] = nil
        if r.partagee { d["partagee"] = true } else { d["partagee"] = nil }
        do {
            let touchees = try await s.modifierAdmin("recettes_perso", ["donnees": .objet(d), "maj": .nombre(maj)], [("utilisateur", "eq." + r.utilisateur), ("id", "eq." + r.recetteId)], rendre: "id")
            if touchees.isEmpty { throw MessageAdmin("recette introuvable (déjà supprimée ?)") }
        } catch { return "Modification impossible : " + ((error as? MessageAdmin)?.texte ?? Messages.compte(error)) }
        await s.adminConsigner("recette_modifiee_admin", cible: r.recetteId, libelle: Recettes.nom(recette), detail: ["createur": .texte(r.email), "avant": Self.resume(r.donnees), "apres": Self.resume(recette)])
        await apres(r.utilisateur)
        return nil
    }

    private func apres(_ utilisateur: String) async {
        await charger()
        await application.chargerRecettesPartagees()
        if utilisateur == application.utilisateur { await application.chargerRecettes() }
    }
}

// MARK: - Les exercices

/// Un exercice vu de l'Administration : de la bibliothèque, créé par un compte, ou retiré.
public struct ExerciceAdmin: Equatable, Sendable, Identifiable {
    public let id: String
    public var exercice: Exercice
    /// « Bibliothèque de base », l'adresse du créateur, « Ancien exercice retiré », « Supprimé de la bibliothèque ».
    public let source: String
    public let estBase: Bool
    public let estRetire: Bool
    public let estBaseSupprime: Bool
    public let usages: Int
    /// Les données gardées d'un exercice créé par un compte (pour n'en changer que les champs du formulaire).
    public let donnees: JSONValeur?
    /// Le lien de vidéo posé dans Administration (correction d'un exercice de la base, ou exercice créé).
    public let videoAdmin: String?
    public let imageAdmin: String?
}

/// Les exercices (`afficherFeuillExercicesAdmin`) : la bibliothèque, ceux des comptes, les anciens retirés.
@MainActor
@Observable
public final class ModeleExercicesAdmin {
    public enum Sorte: String, CaseIterable, Identifiable, Sendable {
        case tous = "", base, perso, utilises, retires, supprimes
        public var id: String { rawValue }
        public var nom: String {
            switch self {
            case .tous: return "Bibliothèque et personnalisés"
            case .base: return "Bibliothèque de base"
            case .perso: return "Personnalisés"
            case .utilises: return "Anciens encore utilisés"
            case .retires: return "Anciens retirés"
            case .supprimes: return "Supprimés de la bibliothèque"
            }
        }
    }
    public let admin: ModeleAdmin
    public var nom = ""
    public var createur = ""
    public var groupe = ""
    public var materiel = ""
    public var sorte: Sorte = .tous
    /// « avec », « sans » ou vide.
    public var video = ""
    public private(set) var exercices: [ExerciceAdmin] = []
    public private(set) var message: String? = "Chargement…"
    /// Toute la bibliothèque proposée (cibles d'une fusion).
    public private(set) var cibles: [Exercice] = []
    public static let limiteSansFiltre = 150

    public init(admin: ModeleAdmin) { self.admin = admin }

    var application: Application { admin.application }

    /// L'état de la bibliothèque une fois passées les corrections : la base, et les retirés (avec ceux que
    /// l'administration a supprimés).
    static func bibliotheque(_ corrections: [JSONValeur]) -> (base: [Exercice], retires: [(exercice: Exercice, supprime: Bool)], redirections: [String: String]) {
        var e = Bibliotheque.Etat()
        e.appliquer(corrections)
        return (e.base, e.retires.filter { e.redirections[$0.id] == nil }.map { ($0, e.supprimesParAdmin.contains($0.id)) }, e.redirections)
    }

    /// Combien de fois chaque exercice revient dans les programmes, séances et séance en cours de l'administrateur.
    func usages() -> [String: Int] {
        var n: [String: Int] = [:]
        guard let c = application.depot?.coffre else { return n }
        func compter(_ l: [JSONValeur]?) { for e in l ?? [] { if let id = e["exerciceId"]?.chaineJS { n[id, default: 0] += 1 } } }
        c.programmes.forEach { compter($0["exercices"]?.liste) }
        c.seances.forEach { compter($0["exercices"]?.liste) }
        compter(c.seanceEnCours?["exercices"]?.liste)
        return n
    }

    public func charger() async {
        guard let s = try? await application.serveurAdmin() else { message = Admin.horsLigne; return }
        do {
            let lignes = try await s.toutesLesLignes("exercices_perso_musculation", [("select", "id,utilisateur,donnees,maj"), ("order", "id.asc")])
            let lues: [JSONValeur]? = (try? await s.lireCorrectionsBibliotheque()) ?? nil
            let corrections: [JSONValeur] = lues ?? application.depot?.coffre.corrections ?? []
            let bib = Self.bibliotheque(corrections)
            let u = usages()
            let correctionsParId = corrections.reduce(into: [String: [String: JSONValeur]]()) { $0[MathJS.cle($1["id"])] = $1["donnees"]?.objet ?? [:] }
            func lien(_ v: JSONValeur?) -> String? { v?.texte.flatMap { $0.isEmpty ? nil : $0 } }
            var liste: [ExerciceAdmin] = []
            for r in lignes {
                guard var d = r["donnees"]?.objet, !MathJS.vrai(d["supprime"]), let id = r["id"]?.chaineJS, bib.redirections[id] == nil else { continue }
                d["id"] = .texte(id)
                guard let e = Exercice(perso: .objet(d)) else { continue }
                let u2 = r["utilisateur"]?.chaineJS ?? ""
                liste.append(ExerciceAdmin(id: id, exercice: e, source: admin.parId[u2]?.email ?? String(u2.prefix(8)), estBase: false, estRetire: false, estBaseSupprime: false,
                                           usages: u[id] ?? 0, donnees: .objet(d), videoAdmin: lien(d["video"]), imageAdmin: (d["img"]?.liste?.first).flatMap { lien($0) }))
            }
            for e in bib.base {
                let c = correctionsParId[e.id]
                liste.append(ExerciceAdmin(id: e.id, exercice: e, source: "Bibliothèque de base", estBase: true, estRetire: false, estBaseSupprime: false, usages: u[e.id] ?? 0,
                                           donnees: nil, videoAdmin: lien(c?["video"]), imageAdmin: (c?["img"]?.liste?.first).flatMap { lien($0) }))
            }
            for (e, supprime) in bib.retires {
                liste.append(ExerciceAdmin(id: e.id, exercice: e, source: supprime ? "Supprimé de la bibliothèque" : "Ancien exercice retiré", estBase: false, estRetire: true, estBaseSupprime: supprime,
                                           usages: u[e.id] ?? 0, donnees: nil, videoAdmin: nil, imageAdmin: nil))
            }
            exercices = liste
            cibles = liste.filter { !$0.estRetire }.map(\.exercice)
            message = nil
        } catch { message = "Erreur : " + Messages.compte(error) }
    }

    /// Le lien de vidéo posé dans Administration (pas un lien d'image).
    public func lienVideo(_ e: ExerciceAdmin) -> String? {
        if let v = e.videoAdmin, !Self.estLienImage(v) { return v }
        return nil
    }

    /// Un exercice de la bibliothèque qui a sa vidéo de démonstration, rangée dans l'app.
    public func videoBibliotheque(_ e: ExerciceAdmin) -> Bool { e.estBase && VideosSW.video(e.id) != nil }

    /// A-t-il une vidéo (`videoExercice`) : le lien posé dans Administration, ou la démonstration de la bibliothèque.
    public func aUneVideo(_ e: ExerciceAdmin) -> Bool { lienVideo(e) != nil || videoBibliotheque(e) }

    public static func estLienImage(_ u: String) -> Bool {
        let l = u.lowercased()
        if l.contains("/asset/image/") { return true }
        for ext in ["jpg", "jpeg", "png", "webp", "gif", "avif"] {
            for fin in ["", "?", "#"] {
                if fin.isEmpty ? l.hasSuffix("." + ext) : l.contains("." + ext + fin) { return true }
            }
        }
        return false
    }

    static func urlValide(_ u: String) -> Bool {
        let l = u.lowercased()
        return (l.hasPrefix("http://") || l.hasPrefix("https://")) && u.count > 8 && !u.unicodeScalars.contains { CharacterSet.whitespacesAndNewlines.contains($0) }
    }

    /// Ceux qui passent les filtres (`filtrerExercicesAdmin`) ; sans filtre, 150 au plus. `total` : le nombre réel
    /// quand la liste est coupée.
    public var affiches: (liste: [ExerciceAdmin], total: Int?) {
        let n = Calculs.normaliserRecherche(.texte(nom)), c = Calculs.normaliserRecherche(.texte(createur))
        var r = exercices.filter { e in
            if !video.isEmpty { let avec = !e.estRetire && aUneVideo(e); if (video == "avec") != avec { return false } }
            switch sorte {
            case .tous: if e.estRetire { return false }
            case .base: if !e.estBase { return false }
            case .perso: if e.estBase || e.estRetire { return false }
            case .utilises: if !(e.estRetire && e.usages > 0) { return false }
            case .retires: if !(e.estRetire && !e.estBaseSupprime) { return false }
            case .supprimes: if !e.estBaseSupprime { return false }
            }
            if !n.isEmpty && !Calculs.normaliserRecherche(.texte(e.exercice.nom)).contains(n) { return false }
            if !c.isEmpty && !Calculs.normaliserRecherche(.texte(e.source)).contains(c) { return false }
            if !groupe.isEmpty && e.exercice.groupe != groupe { return false }
            if !materiel.isEmpty && e.exercice.materiel != materiel { return false }
            return true
        }
        if sorte == .utilises || sorte == .retires {
            r = r.enumerated().sorted { a, b in a.element.usages != b.element.usages ? a.element.usages > b.element.usages : a.offset < b.offset }.map(\.element)
        }
        let limiter = n.isEmpty && c.isEmpty && groupe.isEmpty && materiel.isEmpty && sorte == .tous && video.isEmpty && r.count > Self.limiteSansFiltre
        return (limiter ? Array(r.prefix(Self.limiteSansFiltre)) : r, limiter ? r.count : nil)
    }

    public func compteur(_ a: (liste: [ExerciceAdmin], total: Int?)) -> String {
        Admin.accord(a.total ?? a.liste.count, "exercice") + (a.total != nil ? " — affine la recherche pour en voir davantage" : "")
    }

    /// « alex@… · Pectoraux · Haltères ».
    public func meta(_ e: ExerciceAdmin) -> String {
        e.source + " · " + Bibliotheque.nomGroupe(e.exercice.groupe) + " · " + Bibliotheque.nomMateriel(e.exercice.materiel)
    }

    // MARK: Modifier

    /// Ce qu'on modifie d'un exercice (`editerExerciceAdmin`).
    public struct Edition: Equatable, Sendable {
        public var nom: String
        public var groupe: String
        public var secondaires: [String]
        public var materiel: String
        public var image: String
        public var video: String
        /// Le choix fait à la main, par groupe ; un groupe absent suit l'estimation.
        public var faisceaux: [String: [String: Int]]
        let videoInitiale: String
    }

    public func edition(_ e: ExerciceAdmin) -> Edition {
        var choix: [String: [String: Int]] = [:]
        for g in Faisceaux.table.keys { if let n = Faisceaux.manuels(e.exercice, g) { choix[g] = n } }
        let image = e.imageAdmin ?? e.exercice.photos.first ?? ""
        let v = e.videoAdmin.flatMap { Self.estLienImage($0) ? nil : $0 } ?? ""
        return Edition(nom: e.exercice.nom, groupe: e.exercice.groupe.isEmpty ? (Bibliotheque.groupes.first?.cle ?? "") : e.exercice.groupe, secondaires: e.exercice.secondaires,
                       materiel: e.exercice.materiel.isEmpty ? (Bibliotheque.materiels.first?.cle ?? "") : e.exercice.materiel, image: image, video: v, faisceaux: choix, videoInitiale: v)
    }

    /// L'exercice tel que le formulaire le décrit (pour les faisceaux estimés).
    public func apercu(_ e: ExerciceAdmin, _ ed: Edition) -> Exercice {
        var x = Exercice(id: e.id, nom: ed.nom.isEmpty ? e.exercice.nom : ed.nom, nomEn: e.exercice.nomEn, groupe: ed.groupe, secondaires: ed.secondaires, materiel: ed.materiel)
        x.faisceaux = nil
        return x
    }

    /// Les niveaux d'un groupe : le choix fait à la main, sinon l'estimation (`renderFaisceauxAdmin`).
    public func niveaux(_ e: ExerciceAdmin, _ ed: Edition, groupe g: String) -> (niveaux: [String: Int], manuel: Bool) {
        if let n = ed.faisceaux[g] { return (n, true) }
        return (Faisceaux.niveaux(Faisceaux.estimee(apercu(e, ed), g)), false)
    }

    /// Un toucher sur un faisceau : non sollicité → principal → un peu → non sollicité (`basculerFaisceauAdmin`).
    public func basculer(_ e: ExerciceAdmin, _ ed: inout Edition, groupe g: String, faisceau cle: String) {
        var n = niveaux(e, ed, groupe: g).niveaux
        let suivant = [0: 2, 2: 1, 1: 0][n[cle] ?? 0] ?? 0
        if suivant > 0 { n[cle] = suivant } else { n[cle] = nil }
        ed.faisceaux[g] = n
    }

    /// Le choix à enregistrer : les groupes encore concernés et non vides ; `nil` si aucun (`faisceauxAEnregistrer`).
    func faisceauxAEnregistrer(_ e: ExerciceAdmin, _ ed: Edition) -> JSONValeur {
        var r: [String: JSONValeur] = [:]
        for g in Faisceaux.groupes(apercu(e, ed)) {
            if let n = ed.faisceaux[g], !n.isEmpty { r[g] = .objet(n.mapValues { .nombre(Double($0)) }) }
        }
        return r.isEmpty ? .nul : .objet(r)
    }

    /// Enregistre (`sauvegarderEditionExerciceAdmin`) : une correction à part pour un exercice de la bibliothèque,
    /// ses données pour un exercice créé par un compte. Rend ce qu'il faut dire, ou `nil`.
    public func enregistrer(_ e: ExerciceAdmin, _ ed: inout Edition) async -> String? {
        let nom = ed.nom.trimmingCharacters(in: .whitespacesAndNewlines)
        if nom.isEmpty { return "Le nom ne peut pas être vide." }
        var image = ed.image.trimmingCharacters(in: .whitespacesAndNewlines)
        if !image.isEmpty && !Self.urlValide(image) { return "Le lien de la photo doit commencer par http:// ou https://." }
        let video = ed.video.trimmingCharacters(in: .whitespacesAndNewlines)
        if !video.isEmpty && !Self.urlValide(video) { return "Le lien de la vidéo doit commencer par http:// ou https://." }
        if !video.isEmpty && Self.estLienImage(video) {
            if image.isEmpty { ed.image = video }
            ed.video = ""
            return "Ce lien est celui d'une image, pas d'une vidéo : je l'ai placé dans « Image d'aperçu ».\n\nPour la vidéo, colle le lien qui finit par .mp4, puis enregistre."
        }
        image = ed.image.trimmingCharacters(in: .whitespacesAndNewlines)
        let videoModifiee = video != ed.videoInitiale
        let faisceaux = faisceauxAEnregistrer(e, ed)
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        let maj = (application.horloge() * 1000).rounded()
        do {
            if e.estBase {
                var d: [String: JSONValeur] = ["nom": .texte(nom), "groupe": .texte(ed.groupe), "secondaires": .liste(ed.secondaires.map { .texte($0) }), "materiel": .texte(ed.materiel)]
                if !image.isEmpty { d["img"] = [.texte(image)] }
                if videoModifiee { d["video"] = .texte(video) } else if let v = e.videoAdmin { d["video"] = .texte(v) }
                d["faisceaux"] = faisceaux
                try await s.remplacerAdmin("exercices_base_overrides", [["id": .texte(e.id), "donnees": .objet(d), "maj": .nombre(maj), "modifie_par": .texte(application.email)]], conflit: "id")
                await s.adminConsigner("exercice_base_modifie", cible: e.id, libelle: nom)
            } else {
                var d = e.donnees?.objet ?? [:]
                d["id"] = .texte(e.id); d["nom"] = .texte(nom); d["groupe"] = .texte(ed.groupe); d["secondaires"] = .liste(ed.secondaires.map { .texte($0) }); d["materiel"] = .texte(ed.materiel)
                d["maj"] = .nombre(maj)
                d["email"] = nil; d["utilisateur"] = nil; d["estBase"] = nil; d["usages"] = nil
                if !image.isEmpty { d["img"] = [.texte(image)] } else { d["img"] = nil }
                if videoModifiee { d["video"] = .texte(video) }
                if faisceaux.estNul { d["faisceaux"] = nil } else { d["faisceaux"] = faisceaux }
                try await s.modifierAdmin("exercices_perso_musculation", ["donnees": .objet(d), "maj": .nombre(maj)], [("id", "eq." + e.id)])
                await s.adminConsigner("exercice_modifie", cible: e.id, libelle: nom, detail: ["createur": .texte(e.source)])
            }
        } catch { return "Modification impossible : " + Messages.compte(error) }
        await apres()
        return nil
    }

    public func questionSupprimer(_ e: ExerciceAdmin) -> String {
        "Supprimer « " + (e.exercice.nom.isEmpty ? "cet exercice" : e.exercice.nom) + " » de la bibliothèque ?\n\nIl disparaîtra pour tous les utilisateurs. Les séances déjà enregistrées qui l'utilisent restent intactes et continuent de s'afficher."
            + (e.usages > 0 ? "\n\n⚠️ Il est utilisé \(e.usages) fois dans tes programmes/séances : mieux vaut le FUSIONNER vers un autre exercice." : "")
    }

    /// Supprime (`supprimerExerciceAdmin`) : une correction « supprimé » (restaurable) ; pour un exercice créé par un
    /// compte, la correction d'abord, puis sa ligne (sinon le téléphone du créateur le renverrait).
    public func supprimer(_ e: ExerciceAdmin) async -> String? {
        guard !e.estRetire, let s = try? await application.serveurAdmin() else { return e.estRetire ? nil : Admin.horsLigne }
        let maj = (application.horloge() * 1000).rounded()
        do {
            try await s.remplacerAdmin("exercices_base_overrides", [["id": .texte(e.id), "donnees": ["supprime": true], "maj": .nombre(maj), "modifie_par": .texte(application.email)]], conflit: "id")
            if !e.estBase { try await s.effacerAdmin("exercices_perso_musculation", [("id", "eq." + e.id)]) }
            await s.adminConsigner(e.estBase ? "exercice_base_supprime" : "exercice_supprime", cible: e.id, libelle: e.exercice.nom, detail: e.estBase ? nil : ["createur": .texte(e.source)])
        } catch { return "Suppression impossible : " + Messages.compte(error) }
        await apres()
        return nil
    }

    /// Remet dans la bibliothèque un exercice supprimé (`restaurerExerciceBaseAdmin`).
    public func restaurer(_ e: ExerciceAdmin) async -> String? {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        do {
            try await s.remplacerAdmin("exercices_base_overrides", [["id": .texte(e.id), "donnees": [:], "maj": .nombre((application.horloge() * 1000).rounded()), "modifie_par": .texte(application.email)]], conflit: "id")
        } catch { return "Restauration impossible : " + Messages.compte(error) }
        await s.adminConsigner("exercice_base_restaure", cible: e.id, libelle: e.exercice.nom)
        await apres()
        return nil
    }

    /// Le point de départ de la recherche d'une cible de fusion : un mot significatif du nom.
    public func rechercheFusion(_ e: ExerciceAdmin) -> String {
        let mots = e.exercice.nom.components(separatedBy: CharacterSet(charactersIn: " (),'’-")).filter { $0.count > 3 }
        guard var m = mots.first else { return "" }
        if m.lowercased().hasSuffix("s") || m.lowercased().hasSuffix("x") { m.removeLast() }
        return m
    }

    /// Les exercices vers lesquels fusionner (40 au plus), d'après la recherche.
    public func ciblesFusion(_ source: ExerciceAdmin, recherche: String) -> [Exercice] {
        let mots = Calculs.normaliserRecherche(.texte(recherche)).split(separator: " ").map(String.init)
        return Array(cibles.filter { $0.id != source.id }.filter { e in
            let n = Calculs.normaliserRecherche(.texte(e.nom + " " + e.nomEn))
            return mots.allSatisfy { n.contains($0) }
        }.prefix(40))
    }

    public func phraseFusion(_ e: ExerciceAdmin) -> String {
        "« " + (e.exercice.nom.isEmpty ? "Exercice" : e.exercice.nom) + " » sera fusionné vers l'exercice choisi ci-dessous" + (e.usages > 0 ? " (utilisé \(e.usages) fois dans tes programmes et séances)." : ".")
    }

    public func questionFusion(_ source: ExerciceAdmin, vers cible: Exercice) -> String {
        "Fusionner « \(source.exercice.nom) » vers « \(cible.nom) » ?\n\nTous les programmes, séances passées et records (de tous les utilisateurs) passent sur « \(cible.nom) ». Séries, charges et dates sont conservées."
    }

    /// Fusionne (`fusionnerExerciceAdmin`) : la source est remplacée partout par la cible. Rend le message à afficher.
    public func fusionner(_ source: ExerciceAdmin, vers cible: Exercice) async -> String {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        do {
            try await s.remplacerAdmin("exercices_base_overrides", [["id": .texte(source.id), "donnees": ["fusionneVers": .texte(cible.id)], "maj": .nombre((application.horloge() * 1000).rounded()),
                                                                     "modifie_par": .texte(application.email)]], conflit: "id")
            if !source.estBase && !source.estRetire { _ = try? await s.effacerAdmin("exercices_perso_musculation", [("id", "eq." + source.id)]) }
            await s.adminConsigner("exercice_fusionne", cible: source.id, libelle: source.exercice.nom, detail: ["vers": .texte(cible.id), "versNom": .texte(cible.nom)])
        } catch { return "Fusion impossible : " + Messages.compte(error) }
        await apres()
        return "Fusion faite : « \(source.exercice.nom) » → « \(cible.nom) ». Tes programmes et ton historique sont déjà à jour ; ceux des autres utilisateurs le seront à leur prochaine ouverture de l'appli."
    }

    /// Après un changement : la liste, et la bibliothèque de l'app (relue au serveur par une synchronisation).
    private func apres() async {
        await charger()
        await application.synchroniser(.manuel)
    }
}

// MARK: - Le message à tous

/// « Message à tous » (`ouvrirMessageAdmin`) : un bandeau en haut de Repas du jour, chez chacun.
@MainActor
@Observable
public final class ModeleMessageAdmin {
    public let admin: ModeleAdmin
    public var texte = ""
    public var important = false
    /// « maj », « lien » ou vide.
    public var bouton = ""
    public var lien = ""
    public var pourPro = false
    /// Le dernier jour d'affichage (AAAA-MM-JJ) ; vide : sans fin.
    public var jusqua: String
    public private(set) var actuel: Annonce?
    public private(set) var message: String? = "Chargement…"
    public private(set) var publiable = false

    public init(admin: ModeleAdmin) {
        self.admin = admin
        jusqua = Jours.decaler(admin.application.aujourdHui(), 3)
    }

    var application: Application { admin.application }

    /// Le message tel qu'il s'affichera (l'aperçu).
    public var apercu: Annonce {
        Annonce(id: "apercu", texte: texte.isEmpty ? "Ton message apparaîtra ici." : texte, important: important, bouton: bouton.isEmpty ? nil : bouton, lien: bouton == "lien" ? lien : nil, pourPro: pourPro, jusqua: .nul)
    }
    public var compteur: String { "\(texte.count) / 300" }
    public var titrePublier: String { "Publier pour " + (pourPro ? "les comptes Pro" : "tout le monde") }

    public func charger() async {
        guard let s = try? await application.serveurAdmin() else { message = Admin.horsLigne; return }
        do {
            let l = try await s.annonces(limite: 5)
            publiable = true
            actuel = l.compactMap(Annonce.init).first { $0.enCours(maintenantMs: application.horloge() * 1000) }
            message = actuel == nil ? "Aucun message affiché en ce moment." : nil
        } catch {
            actuel = nil
            message = Messages.sqlManquant(error) ? "Le message à tous arrive avec le SQL « Administration » (Serveur et SQL)." : "Message indisponible : " + Messages.compte(error)
            publiable = !Messages.sqlManquant(error)
        }
    }

    public var enLigne: String { actuel.map { Admin.enLigne($0) } ?? "" }

    /// Ce qui empêche de publier (texte vide, lien invalide), ou `nil`.
    public var empechement: String? {
        if texte.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Écris d’abord le message." }
        if bouton == "lien" && !Admin.lienValide(lien.trimmingCharacters(in: .whitespacesAndNewlines)) { return "Le lien doit commencer par https://" }
        return nil
    }

    public var question: String { "Publier ce message pour " + (pourPro ? "les comptes Pro" : "tout le monde") + " ? Il remplace le message en cours." }

    /// Publie (`publierMessageAdmin`) : un seul message à la fois.
    public func publier() async -> String? {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        let t = String(texte.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300))
        var fin: JSONValeur = .nul
        if let n = Jours.numero(jusqua) {
            let (a, m, j) = Jours.civil(n)
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = .current
            if let d = cal.date(from: DateComponents(year: a, month: m, day: j, hour: 23, minute: 59, second: 59)) { fin = .texte(ServeurSupabase.iso(d.timeIntervalSince1970)) }
        }
        let ligne: JSONValeur = ["texte": .texte(t), "ton": .texte(important ? "important" : "info"), "bouton": bouton.isEmpty ? .nul : .texte(bouton),
                                 "lien": bouton == "lien" ? .texte(lien.trimmingCharacters(in: .whitespacesAndNewlines)) : .nul, "pour": .texte(pourPro ? "pro" : "tous"), "jusqua": fin]
        do { try await s.publierAnnonce(ligne) } catch { return "Impossible : " + Messages.compte(error) }
        await s.adminConsigner("annonce_publiee", libelle: String(t.prefix(120)), detail: ["ton": ligne["ton"]!, "pour": ligne["pour"]!, "jusqua": fin])
        texte = ""
        await charger()
        await application.chargerAnnonce(force: true)
        return nil
    }

    /// Retire le message en ligne (`retirerMessageAdmin`).
    public func retirer() async -> String? {
        guard let a = actuel, let s = try? await application.serveurAdmin() else { return nil }
        do { try await s.retirerAnnonce(a.id) } catch { return "Impossible : " + Messages.compte(error) }
        await s.adminConsigner("annonce_retiree", libelle: String(a.texte.prefix(120)))
        await charger()
        await application.chargerAnnonce(force: true)
        return nil
    }
}

// MARK: - La maintenance

/// « Maintenance » : unités g/ml de tous les comptes, copies d'aliments de la base dans les aliments partagés.
@MainActor
@Observable
public final class ModeleMaintenanceAdmin {
    public let admin: ModeleAdmin
    /// Où en est l'opération en cours (« Analyse en cours… », « Code-barres restants 3/12… »).
    public private(set) var avancement: String?
    public private(set) var noteCopies: String?

    public init(admin: ModeleAdmin) { self.admin = admin }

    var application: Application { admin.application }

    public static let questionUnites = "Analyser TOUS les repas de TOUS les comptes pour repérer les boissons encore marquées en grammes et les convertir en ml ?\n\nSeuls les aliments actuellement en g sont revérifiés ; le reste ne change pas."

    /// `corrigerUnitesTousComptes` : d'abord par le nom (hors ligne), puis par OpenFoodFacts pour les codes-barres
    /// restants (un à la fois, avec une courte pause). Rend le message à afficher.
    public func corrigerUnites() async -> String {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        avancement = "Analyse en cours…"
        defer { avancement = nil }
        do {
            let lignes = try await s.toutesLesLignes("journees", [("select", "utilisateur,jour,donnees"), ("order", "utilisateur.asc,jour.asc")], plafond: 1_000_000)
            var donnees: [String: (utilisateur: String, jour: String, j: [String: JSONValeur])] = [:]
            var modifiees: Set<String> = [], comptes: Set<String> = []
            var corriges = 0, examines = 0
            var parCode: [String: [(cle: String, repas: String, i: Int)]] = [:]
            var ordreCodes: [String] = []
            for r in lignes {
                guard let u = r["utilisateur"]?.chaineJS, let jour = r["jour"]?.chaineJS, var j = r["donnees"]?.objet, var meals = j["meals"]?.objet else { continue }
                let cle = u + "_" + jour
                for m in meals.keys.sorted() {
                    guard var liste = meals[m]?.liste else { continue }
                    for i in liste.indices {
                        guard var it = liste[i].objet, liste[i].estVraiJS, it["unite"] != .texte("ml") else { continue }
                        examines += 1
                        if Repas.uniteProbable(it["name"]?.chaineJS ?? "") == "ml" {
                            it["unite"] = "ml"
                            liste[i] = .objet(it)
                            corriges += 1
                            comptes.insert(u)
                            modifiees.insert(cle)
                        } else if let c = it["code"], c.estVraiJS {
                            let code = c.chaineJS
                            if parCode[code] == nil { ordreCodes.append(code) }
                            parCode[code, default: []].append((cle, m, i))
                        }
                    }
                    meals[m] = .liste(liste)
                }
                j["meals"] = .objet(meals)
                donnees[cle] = (u, jour, j)
            }
            for (n, code) in ordreCodes.enumerated() {
                avancement = "Code-barres restants \(n + 1)/\(ordreCodes.count)…"
                if let url = try? Adresse.url(RechercheEnLigne.adresseOFF, "/api/v0/product/" + Adresse.coderComposant(code) + ".json"),
                   let r = try? await application.transport.envoyer(Demande(methode: "GET", url: url, delai: 10)), let j = try? JSONValeur(donnees: r.corps),
                   MathJS.nombre(j["status"], ou: 0) == 1, RechercheAliments.uniteOFF(j["product"]) == "ml" {
                    for p in parCode[code] ?? [] {
                        guard var d = donnees[p.cle], var meals = d.j["meals"]?.objet, var liste = meals[p.repas]?.liste, var it = liste[p.i].objet else { continue }
                        it["unite"] = "ml"
                        liste[p.i] = .objet(it)
                        meals[p.repas] = .liste(liste)
                        d.j["meals"] = .objet(meals)
                        donnees[p.cle] = d
                        corriges += 1
                        comptes.insert(d.utilisateur)
                        modifiees.insert(p.cle)
                    }
                }
                if n < ordreCodes.count - 1 { try? await Task.sleep(nanoseconds: 200_000_000) }
            }
            if !modifiees.isEmpty {
                let maj = (application.horloge() * 1000).rounded()
                let aEnvoyer: [JSONValeur] = modifiees.sorted().compactMap { k in donnees[k].map { ["utilisateur": .texte($0.utilisateur), "jour": .texte($0.jour), "donnees": .objet($0.j), "maj": .nombre(maj)] } }
                var i = 0
                while i < aEnvoyer.count {
                    try await s.remplacerAdmin("journees", Array(aEnvoyer[i..<min(i + 200, aEnvoyer.count)]), conflit: "utilisateur,jour")
                    i += 200
                }
                await s.adminConsigner("unites_corrigees", libelle: "Tous les comptes", detail: .texte(Admin.accord(corriges, "unité corrigée", "unités corrigées") + " sur " + Admin.accord(comptes.count, "compte")))
            }
            if corriges > 0 {
                return Admin.accord(corriges, "aliment corrigé", "aliments corrigés") + " en ml, sur " + Admin.accord(modifiees.count, "journée") + " et " + Admin.accord(comptes.count, "compte")
                    + " (" + Admin.accord(examines, "aliment") + " en grammes examinés au total)."
            }
            return "Rien à corriger : " + (examines > 1 ? "les \(examines) aliments encore en grammes semblent tous être des aliments solides" : examines == 1 ? "l’aliment encore en grammes semble être un aliment solide" : "aucun aliment en grammes") + "."
        } catch { return "Erreur : " + Messages.compte(error) }
    }

    /// Les aliments partagés qui ne sont que des copies d'aliments de la base (`nettoyerDoublonsAlimentsPartages`) :
    /// lus, puis comparés par nom. Rend les copies trouvées (la confirmation est demandée avant de les retirer).
    public func chercherCopies() async -> [JSONValeur]? {
        guard let s = try? await application.serveurAdmin() else { noteCopies = Admin.horsLigne; return nil }
        do {
            noteCopies = "Analyse des aliments partagés…"
            var partages: [JSONValeur] = []
            var decalage = 0
            while decalage < 20_000 {
                let page = try await s.appeler("admin_aliments", ["p_createur": .nul, "p_nom": .nul, "p_date": .nul, "p_offset": .nombre(Double(decalage)), "p_limite": 500]).liste ?? []
                partages += page
                if page.count < 500 { break }
                decalage += 500
            }
            if partages.isEmpty { noteCopies = "Aucun aliment partagé."; return nil }
            let table = RechercheEnLigne.table
            let sc = SchemaAliments(colonnes: try await s.colonnes(table))
            guard let colNom = sc.nom else { throw MessageAdmin("base d'aliments non reconnue") }
            var noms: [String] = []
            for a in partages { if let n = a["nom"], n.estVraiJS, !noms.contains(n.chaineJS) { noms.append(n.chaineJS) } }
            var nomsBase: Set<String> = []
            var i = 0
            while i < noms.count {
                noteCopies = "Comparaison avec la base d'aliments… \(min(i + 100, noms.count)) / \(noms.count)"
                let lot = Array(noms[i..<min(i + 100, noms.count)])
                for r in try await s.lignesAdmin(table, [("select", colNom), (colNom, "in." + ServeurSupabase.listeIn(lot))]) { nomsBase.insert(Calculs.normaliserRecherche(r[colNom])) }
                i += 100
            }
            let copies = partages.filter { nomsBase.contains(Calculs.normaliserRecherche(.texte($0["nom"].flatMap { $0.estNul ? nil : $0.chaineJS } ?? ""))) }
            if copies.isEmpty { noteCopies = "Aucune copie d'un aliment de la base trouvée dans les aliments partagés."; return nil }
            noteCopies = nil
            return copies
        } catch {
            noteCopies = "Nettoyage impossible : " + ((error as? MessageAdmin)?.texte ?? Messages.compte(error))
            return nil
        }
    }

    public func questionCopies(_ copies: [JSONValeur]) -> String {
        (copies.count > 1 ? "\(copies.count) aliments partagés sont des copies exactes" : "Un aliment partagé est une copie exacte")
            + " d'aliments de la base d'aliments (ex. « " + copies.prefix(3).map { $0["nom"]?.chaineJS ?? "" }.joined(separator: " », « ") + " »).\n\nLes retirer des aliments partagés ? Les repas déjà notés ne changent pas."
    }

    /// Retire les copies (comme une suppression d'administrateur : récupérables).
    public func retirerCopies(_ copies: [JSONValeur]) async {
        guard let s = try? await application.serveurAdmin() else { noteCopies = Admin.horsLigne; return }
        let ids = copies.compactMap { $0["id"].map { $0.chaineJS } }
        do {
            var i = 0
            while i < ids.count {
                try await s.modifierAdmin("aliments_partages", ["supprime": true, "supprime_par": .texte(application.email.isEmpty ? "inconnu" : application.email),
                                                                 "supprime_le": .texte(ServeurSupabase.iso(application.horloge()))], [("id", "in." + ServeurSupabase.listeIn(Array(ids[i..<min(i + 200, ids.count)])))])
                i += 200
            }
            application.recherche?.oublier()
            await s.adminConsigner("aliments_copies_ciqual_retires", libelle: "\(copies.count) aliments")
            noteCopies = Admin.accord(copies.count, "copie retirée", "copies retirées") + " des aliments partagés."
        } catch { noteCopies = "Nettoyage impossible : " + Messages.compte(error) }
    }
}
