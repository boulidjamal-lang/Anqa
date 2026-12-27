import Foundation
import Observation

/// La photo d'un repas, prête pour l'IA : réduite à 1 536 px de côté au plus, en JPEG (une photo d'iPhone pèse plusieurs Mo :
/// son envoi était la plus grosse part de l'attente) — le dessin la fabrique (`photoPourIA`).
public struct PhotoPourIA: Equatable, Sendable {
    public var jpeg: Data
    /// La même photo en vignette (480 px, JPEG), gardée avec le repas ; `nil` si le dessin n'en a pas fait.
    public var vignette: Data?
    /// Ce que l'iPhone a mesuré à la prise (capteur de profondeur) : la distance de l'assiette et la taille couverte par la
    /// photo (`MesurePhoto.texte`) ; `nil` sans mesure.
    public var mesure: String?
    public init(jpeg: Data, vignette: Data? = nil, mesure: String? = nil) {
        self.jpeg = jpeg
        self.vignette = vignette
        self.mesure = mesure
    }
}

/// La mesure d'une photo de repas : à la distance de l'assiette (lue par le capteur de profondeur de l'iPhone), la taille
/// réelle de ce que couvre la photo. L'IA n'a plus à deviner l'échelle d'après la vaisselle.
public enum MesurePhoto {
    /// `distance` en mètres (au centre de la photo), `focale35` la focale en équivalent 24 × 36 (EXIF), la photo en pixels.
    /// `nil` quand la mesure n'est pas plausible (trop près, trop loin, focale inconnue).
    public static func texte(distance: Double, focale35: Double, largeur: Int, hauteur: Int) -> String? {
        guard (0.12...1.5).contains(distance), (10...200).contains(focale35), largeur > 0, hauteur > 0 else { return nil }
        // L'équivalent 24 × 36 se compare par la diagonale (43,27 mm), quelle que soit la forme de la photo.
        let diagonale = (Double(largeur * largeur + hauteur * hauteur)).squareRoot()
        let cm = distance * 100
        let l = cm * 43.27 * Double(largeur) / diagonale / focale35
        let h = cm * 43.27 * Double(hauteur) / diagonale / focale35
        return "Mesure de l'iPhone (capteur de profondeur) : le centre de la photo est à \(Int(cm.rounded())) cm de l'objectif ; "
            + "à cette distance, la photo couvre environ \(Int(l.rounded())) cm de large sur \(Int(h.rounded())) cm de haut. "
            + "Sers-t'en pour estimer la taille de l'assiette et des portions."
    }
}

/// Une autre entrée de la base proposée pour un aliment : son rang parmi les propositions, son nom, ses calories pour 100 g.
public struct AutreEntreeIA: Identifiable, Equatable, Sendable {
    public let rang: Int
    public let nom: String
    public let kcal: Double
    public var id: Int { rang }
}

/// Un aliment reconnu, tel que la liste le montre (`renderDetectedRows`).
public struct LigneAlimentIA: Identifiable, Equatable, Sendable {
    public let id: Int
    public let nom: String
    /// Le poids retenu, en grammes.
    public let grammes: Double
    public let kcal: Double
    /// « Nouvel aliment » : la base ne le connaît pas, il y sera créé.
    public let nouveau: Bool
    /// D'où viennent ses valeurs : « Ta base », « Aliments partagés », « valeurs estimées par l'IA »… ; vide s'il n'y en a pas.
    public let source: String
    /// La source est sur internet (le globe).
    public let enLigne: Bool
    /// Rien n'est sûr : « À vérifier · estimé » ; ou « recherche… » tant que la base n'a pas répondu.
    public let verification: String
    /// « 2 × 60 g → 120 g · +20 % · médiane de 3 » : comment le poids a été trouvé.
    public let detail: String
    /// Les autres entrées proposées (trois au plus) : leur rang, leur nom, leurs calories pour 100 g.
    public let autres: [AutreEntreeIA]
    /// « Créer « Riz cuit » » : revenir à l'estimation de l'IA.
    public let creer: String?
}

extension RepasDetecte {
    /// Les lignes de la liste (`renderDetectedRows`).
    public var lignes: [LigneAlimentIA] {
        aliments.map { a in
            let detail = a.marge != 0
                ? (a.calcul.isEmpty ? "" : a.calcul + " → ") + "\(JSONValeur.texteJS(a.estime)) g · \(poidsEstimes ? "±" : "+")\(JSONValeur.texteJS(a.marge)) %" + (a.nbEstimations > 1 ? " · médiane de \(a.nbEstimations)" : "")
                : ""
            let source: String, enLigne: Bool, verification: String
            if a.nouveau {
                source = a.source ?? "valeurs estimées par l’IA"
                enLigne = a.source != nil && a.source != RepasDetecte.sourceReference   // CIQUAL est dans l'app
                verification = ""
            } else if let s = a.source {
                source = s
                enLigne = a.enLigne
                verification = ""
            } else {
                source = ""
                enLigne = false
                verification = a.cherche ? "À vérifier · estimé" : "recherche…"
            }
            let autres = a.cherche ? a.propositions.enumerated().filter { $0.element.nom != a.choisi }.prefix(3).map { AutreEntreeIA(rang: $0.offset, nom: $0.element.nom, kcal: $0.element.kcal100) } : []
            let creer = a.choisi != nil && !a.estimeImpossible && a.nomIA?.isEmpty == false ? a.nomIA.map { "Créer « \($0) »" } : nil
            return LigneAlimentIA(id: a.id, nom: a.nom, grammes: a.grammes, kcal: a.kcal100 * a.grammes / 100, nouveau: a.nouveau, source: source, enLigne: enLigne,
                                  verification: verification, detail: detail, autres: Array(autres), creer: creer)
        }
    }

    /// La note sous la liste (`renderDetectedRows`).
    public var noteMarge: String {
        if aliments.isEmpty { return "Aucun aliment : ajoute-en un ci-dessus." }
        if aliments.contains(where: \.ramene) { return "Poids ramenés au total que tu as donné, dans les proportions vues par l'IA." }
        if aliments.contains(where: { $0.marge != 0 }) {
            return poidsEstimes ? "Poids estimés par l'IA, à leur marge d'erreur près. Corrige-les si tu les connais."
                : "Poids comptés au haut de la marge d'erreur de l'IA, pour ne pas sous-estimer tes calories. Corrige-les si tu les connais."
        }
        return ""
    }
}

/// La fenêtre « Analyser un repas » : une photo, une description, ou les deux ; l'attente ; puis les aliments reconnus, à
/// régler et à valider. Mêmes règles que l'appli web (`analyserRepasGemini`, `presenterAnalyseIA`, `confirmerDetectionGemini`).
@MainActor
@Observable
public final class ModeleAnalyseIA {
    public enum Etat: Equatable, Sendable { case saisie, analyse, resultat }

    /// Ce qui suit « Ajouter ».
    public enum SuiteAjout: Equatable, Sendable {
        /// C'est noté : la fenêtre se referme.
        case fini
        /// La photo donne trop de calories : c'est noté, on garde ou on retire.
        case question(String)
        /// Rien n'a été noté : la phrase dit pourquoi.
        case refus(String)
    }

    public let jour: String
    public private(set) var repas: String
    private let application: Application

    public private(set) var etat = Etat.saisie
    public var description = ""
    public private(set) var photo: PhotoPourIA?
    /// Ce que la fenêtre dit pendant l'attente : « Reconnaissance des aliments… », « 3 aliments reconnus · recherche dans ta base… ».
    public private(set) var texteEtat = "Reconnaissance des aliments…"
    /// La ligne sous l'état pendant les relances (« L'analyse se relance toute seule. ») ; `nil` : pas de relance.
    public private(set) var noteRelance: String?
    public private(set) var erreur: String?
    public private(set) var detecte = RepasDetecte()
    /// « Rien trouvé pour « Œuf ». Essaie un autre nom. »
    public private(set) var messageAjout = ""
    public var nomRecette = ""
    /// Ce que la personne a écrit, rappelé pendant l'attente.
    public private(set) var citation = ""
    public private(set) var photoAnalysee = false
    /// Le moteur de l'analyse en cours ou finie (la puce « Apple Intelligence » / « IA en ligne » de la fenêtre).
    public private(set) var moteur = MoteurIA.gemini
    public private(set) var question: String?
    /// La fenêtre est ouverte : sinon l'analyse continue au serveur et son résultat sera annoncé.
    private var ouverte = true
    private var ajoutes: (rang: Int, nombre: Int, nouveaux: [JSONValeur])?

    public init(application: Application, jour: String, repas: String) {
        self.application = application
        self.jour = jour
        self.repas = repas
    }

    /// Une analyse retrouvée au serveur : ses aliments sont à valider, au bon jour et au bon repas (`ouvrirAnalysePrete`).
    public static func reprise(application: Application, prete: AnalysePrete) -> ModeleAnalyseIA {
        let valide = prete.suivi.date.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil
        let m = ModeleAnalyseIA(application: application, jour: valide ? prete.suivi.date : application.aujourdHui(), repas: Repas.ordre.contains(prete.suivi.repas) ? prete.suivi.repas : "lunch")
        m.citation = prete.suivi.desc.isEmpty ? "" : "« \(prete.suivi.desc) »"
        m.etat = .analyse
        Task { await m.presenter(textes: (try? ClientIA.textes(prete.resultat)) ?? [], description: prete.suivi.desc, photo: false) }
        return m
    }

    // MARK: Saisie

    public func choisirPhoto(_ p: PhotoPourIA?) {
        photo = p
        erreur = nil
    }

    public func retirerPhoto() { photo = nil }

    /// Une idée touchée remplit la description.
    public func idee(_ texte: String) { description = texte }

    public static let idees = ["2 œufs, une tartine beurrée", "Big Mac et petite frite", "Bol de riz poulet curry, 400 g"]
    public static let astucePhoto = "Prends la photo un peu de biais, l'assiette entière dans le cadre : la hauteur des aliments compte pour estimer leur poids."

    /// Les essais gratuits qui restent ce mois-ci (la puce sous la saisie).
    public var essais: String? {
        guard application.clientIA?.moteurActif() != .apple, let e = application.clientIA?.etat, !e.pro, let r = e.restant else { return nil }
        return r > 0 ? "\(r) essai\(r > 1 ? "s" : "") IA gratuit\(r > 1 ? "s" : "") ce mois-ci" : "Essais IA du mois utilisés"
    }

    /// La fenêtre se referme : l'analyse en cours continue au serveur (`fenetreIASuit`).
    public func fermer() { ouverte = false }
    public func rouvrir() { ouverte = true }

    // MARK: Analyse

    /// Lance l'analyse (`analyserRepasGemini`).
    public func analyser() async {
        let desc = Repas.rogner(description)
        if let e = AnalyseIA.verifier(description: desc, photo: photo != nil) { erreur = e; return }
        guard let client = application.clientIA, let depot = application.depot else { return }
        await client.rafraichirMoteurLocal()
        let moteurChoisi = client.moteurActif()
        if !client.enLigne && !client.appleIntelligencePrete {
            erreur = (client.etatLocal.map { $0.raison + ". " } ?? "") + ClientIA.iaEnLigneCoupee
            return
        }
        if moteurChoisi == .gemini {
            if client.etat?.pret != true { await client.verifierEtat() }
            guard client.etat?.pret == true else { erreur = "L'IA n'est pas activée sur ton compte."; return }
        }
        // Apple Intelligence sans la photo (avant iOS 27) : la description suffit, sinon on le dit.
        let avecPhoto = photo != nil && (moteurChoisi != .apple || client.etatLocal?.vision == true)
        if photo != nil && !avecPhoto && desc.isEmpty {
            erreur = "Sur cet iPhone, Apple Intelligence lit le texte mais pas encore les photos (iOS 27). Décris ton repas en quelques mots."
            return
        }

        erreur = nil
        moteur = moteurChoisi
        detecte = RepasDetecte()
        messageAjout = ""
        citation = desc.isEmpty ? "" : "« \(desc) »"
        photoAnalysee = avecPhoto
        texteEtat = "Reconnaissance des aliments…"
        noteRelance = nil
        etat = .analyse
        ouverte = true

        // Les aliments habituels ne vont plus dans la consigne des IA de l'iPhone : sur le banc d'essai
        // (`ia-entrainement/liaison/`), Gemma recopiait leurs noms sur des assiettes qui n'en avaient pas (un poisson frit
        // noté « blanc de poulet cuit ») et l'erreur ne baissait pas. Tes aliments restent proposés après l'analyse.
        let connus = moteurChoisi == .apple ? [] : AnalyseIA.nomsConnus(Habitudes(coffre: depot.coffre, nomsParCode: application.nomsParCode))
        client.direRelance = { [weak self] texte, note in
            if let texte { self?.texteEtat = texte }
            self?.noteRelance = note
        }
        client.fenetreSuit = { [weak self] _ in self?.ouverte ?? false }
        defer {
            client.direRelance = { _, _ in }
            client.fenetreSuit = { _ in true }
        }
        do {
            let textes: [String]
            if moteurChoisi == .apple {
                textes = try await client.analyserRepasLocal(description: desc, photo: avecPhoto ? photo?.jpeg : nil, connus: connus,
                                                             mesure: avecPhoto ? photo?.mesure : nil)
            } else {
                var parts: [JSONValeur] = [.objet(["text": .texte(AnalyseIA.consigne(description: desc, photo: photo != nil, connus: connus))])]
                if let photo { parts.append(.objet(["inline_data": .objet(["mime_type": "image/jpeg", "data": .texte(photo.jpeg.base64EncodedString())])])) }
                textes = try await client.analyserRepas(parts: parts, desc: desc, repas: repas, date: jour)
            }
            noteRelance = nil
            await presenter(textes: textes, description: desc, photo: avecPhoto)
        } catch let e as ErreurIA {
            noteRelance = nil
            // Arrêtée par la personne : dit simplement ; fenêtre refermée pendant l'attente : rien à dire.
            if e.arret {
                if e.detachee { return }
                etat = .saisie
                if ouverte { erreur = "Analyse arrêtée." }
                return
            }
            etat = .saisie
            erreur = e.affiche
        } catch {
            noteRelance = nil
            etat = .saisie
            erreur = "Erreur Gemini : \(error)"
        }
    }

    /// « Arrêter » pendant les relances.
    public func arreter() { application.clientIA?.arreter() }

    /// Refaire l'analyse : retour à la saisie, description et photo gardées.
    public func refaire() {
        detecte = RepasDetecte()
        messageAjout = ""
        question = nil
        etat = .saisie
    }

    /// La réponse de l'IA devient la liste des aliments à valider (`presenterAnalyseIA`).
    func presenter(textes: [String], description desc: String, photo avecPhoto: Bool) async {
        guard let repasDetecte = AnalyseIA.presenter(textes: textes, description: desc, photo: avecPhoto, portions: true) else {
            etat = .saisie
            erreur = AnalyseIA.aucunAliment
            return
        }
        detecte = repasDetecte
        nomRecette = repasDetecte.nomRecette
        await chercherValeurs(description: desc)
        etat = .resultat
    }

    /// Les valeurs de chaque aliment (`RepasDetecte.lier`) : ta base au même nom, la table CIQUAL, ou l'estimation de
    /// l'IA ; les entrées trouvées par la recherche (ta base, aliments partagés, déjà mangé, USDA, Open Food Facts)
    /// restent proposées. Plus de second appel à l'IA pour choisir (voir `LiaisonIA.swift`).
    private func chercherValeurs(description desc: String) async {
        let n = detecte.aliments.count
        let reconnus = "\(n) aliment\(n > 1 ? "s" : "") reconnu\(n > 1 ? "s" : "")"
        texteEtat = reconnus + " · recherche dans ta base…"
        etat = .analyse
        let demandes = detecte.aliments.map { ($0.id, $0.nom) }
        let recherche = application.recherche
        var trouvees: [Int: [EntreeIA]] = [:]
        await withTaskGroup(of: (Int, [EntreeIA]).self) { groupe in
            for (id, nom) in demandes { groupe.addTask { @MainActor in (id, await recherche?.candidats(nom) ?? []) } }
            for await (id, liste) in groupe { trouvees[id] = liste }
        }
        detecte.lier(reference: TableReference.ciqual, enLigne: trouvees)
        oublis = detecte.oublis
    }

    // MARK: Résultat

    public var total: RepasDetecte.Totaux { detecte.total }
    public var lignes: [LigneAlimentIA] { detecte.lignes }
    public var noteMarge: String { detecte.noteMarge }
    public var peutAjouter: Bool { !detecte.aliments.isEmpty }

    /// Le texte du bouton (`majTotalIA`) : « Ajouter au déjeuner · 612 kcal », ou « Créer la recette et l'ajouter ».
    public var bouton: String {
        if detecte.estRecette { return "Créer la recette et l'ajouter" }
        return "Ajouter au \((Repas.libelles[repas] ?? "repas").lowercased())"
    }

    public func regler(_ i: Int, _ texte: String) {
        guard detecte.aliments.indices.contains(i) else { return }
        detecte.regler(i, .nombre(Repas.nombreSaisi(texte)))
    }

    public func pas(_ i: Int, sens: Int) { detecte.pas(i, sens: sens) }
    public func retirer(_ i: Int) {
        detecte.retirer(i)
        oublis = detecte.oublis
    }
    public func proposer(_ i: Int, _ k: Int) { detecte.proposer(i, k) }

    /// Ce que la photo ne montre pas, à ajouter d'un toucher (huile, sauce, pain…).
    public private(set) var oublis: [OubliRepas] = []
    public func ajouter(_ o: OubliRepas) {
        detecte.ajouter(o)
        oublis = detecte.oublis
    }

    /// Un oubli s'ajoute par son nom, cherché d'abord dans ta base, puis dans la table CIQUAL (`ajouterAlimentIA`).
    public func ajouterParNom(_ saisi: String) async {
        guard let id = detecte.ajouterAttente(nom: saisi) else { return }
        messageAjout = ""
        let propositions = await application.recherche?.candidats(Repas.rogner(saisi)) ?? []
        messageAjout = detecte.finirAjout(id, propositions: propositions, reference: TableReference.ciqual)
        oublis = detecte.oublis
    }

    // MARK: Ajouter

    /// « Ajouter » : les aliments sont notés au repas, ou la recette est créée et une portion notée (`confirmerDetectionGemini`).
    public func ajouter() async -> SuiteAjout {
        guard let depot = application.depot, peutAjouter else { return .refus("Aucun aliment à ajouter.") }
        // La photo du repas reste avec lui, qu'on garde ou non ce que l'IA y a vu (`garderPhotoRepas`).
        if let vignette = photo?.vignette { application.garderPhotoRepas(vignette, jour: jour, repas: repas) }
        if detecte.estRecette { return await creerLaRecette() }
        let avant = (depot.coffre.journees[jour]?["meals"]?[repas]?.liste ?? []).count
        let notes = detecte.alimentsNotes
        for a in notes { depot.ajouterAliment(a, jour: jour, repas: repas) }
        let nouveaux = detecte.alimentsACreer(recette: false)
        // Une photo mal lue (portion multipliée) se voit au total : on demande.
        let total = notes.reduce(0) { $0 + ($1["kcal"]?.nombreOuZero ?? 0) }
        if total <= AnalyseIA.kcalPhoto {
            partager(nouveaux)
            return .fini
        }
        ajoutes = (avant, notes.count, nouveaux)
        let texte = "La photo donne \(JSONValeur.nombreFr(total, decimales: 0)) kcal en tout : c'est beaucoup pour un repas. Tu gardes ces aliments ?"
        question = texte
        return .question(texte)
    }

    /// La réponse à la question : on garde (les nouveaux aliments rejoignent la base), ou on retire.
    public func repondre(garder: Bool) {
        guard let a = ajoutes, let depot = application.depot else { question = nil; return }
        if garder {
            partager(a.nouveaux)
        } else {
            for k in stride(from: a.rang + a.nombre - 1, through: a.rang, by: -1) { depot.retirerAliment(jour: jour, repas: repas, rang: k) }
        }
        ajoutes = nil
        question = nil
    }

    private func creerLaRecette() async -> SuiteAjout {
        let recette = detecte.recette(id: UUID().uuidString.lowercased(), nom: nomRecette)
        if let refus = await application.enregistrerRecette(recette) { return .refus(refus) }
        partager(detecte.alimentsACreer(recette: true))
        application.noterPortion(recette: Recettes.id(recette), jour: jour, repas: repas)
        return .fini
    }

    /// Les aliments que la base ne connaissait pas y sont créés, sans attendre (`enregistrerAlimentDansBase`).
    private func partager(_ items: [JSONValeur]) {
        if items.isEmpty { return }
        let application = self.application
        Task { for a in items { await application.partagerAliment(a, source: "ia") } }
    }
}
