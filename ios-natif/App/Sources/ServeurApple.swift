import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Le modèle des serveurs privés d'Apple (Private Cloud Compute, iOS 27) : plus grand que celui de l'iPhone, gratuit pour les
/// développeurs du Small Business Program qui ont reçu d'Apple l'autorisation « Private Cloud Compute ».
/// - Sans cette autorisation, il n'est jamais appelé : l'app la porte avec `AskesisModeleServeur` (Info.plist), les deux ajoutés
///   ensemble dans project.yml quand Apple l'accorde.
/// - Sur iOS 27.2 et 27.2.1, quand le serveur renvoyait une erreur (l'app n'avait pas encore l'autorisation), FoundationModels
///   s'arrêtait sur une assertion et fermait l'app, sans rien qu'on puisse intercepter. Chaque appel est donc marqué : si l'app
///   s'est fermée pendant un appel, le modèle serveur est coupé au lancement suivant, l'iPhone répond seul, et Profil ›
///   Intelligence artificielle le dit (son interrupteur le rallume).
/// - Sans réseau, à la limite du jour ou quand le serveur échoue, la même demande est refaite sur le modèle de l'iPhone.
enum ServeurApple {
    private static let cleChoix = "mc_ia_serveur_apple"
    private static let cleEnCours = "mc_ia_serveur_apple_en_cours"
    private static let cleNombre = "mc_ia_serveur_apple_appels"
    private static let cleFermeture = "mc_ia_serveur_apple_fermeture"
    private static let cleDerniere = "mc_ia_serveur_apple_derniere"
    private static let verrou = NSLock()

    /// L'app a l'autorisation d'Apple : sans elle, pas de modèle serveur pour Askēsis.
    static var autorise: Bool { Bundle.main.object(forInfoDictionaryKey: "AskesisModeleServeur") as? Bool == true }

    /// L'interrupteur de Profil : allumé tant qu'on ne l'éteint pas, éteint aussi après une fermeture pendant un appel.
    static var choisi: Bool { (UserDefaults.standard.object(forKey: cleChoix) as? Bool ?? true) && fermeture == nil }

    static func choisir(_ oui: Bool) {
        UserDefaults.standard.set(oui, forKey: cleChoix)
        if oui { UserDefaults.standard.removeObject(forKey: cleFermeture) }
    }

    /// Quand l'app s'est fermée pendant une réponse du serveur.
    static var fermeture: Date? {
        (UserDefaults.standard.object(forKey: cleFermeture) as? Double).map { Date(timeIntervalSince1970: $0) }
    }

    /// Au lancement : un appel resté marqué, c'est l'app fermée pendant qu'elle attendait le serveur.
    static func verifierAuLancement() {
        let d = UserDefaults.standard
        d.removeObject(forKey: cleNombre)
        guard let debut = d.object(forKey: cleEnCours) as? Double else { return }
        d.removeObject(forKey: cleEnCours)
        d.set(debut, forKey: cleFermeture)
    }

    /// Un appel part au serveur (plusieurs peuvent attendre en même temps : la marque reste jusqu'au dernier).
    static func debutAppel() {
        verrou.lock(); defer { verrou.unlock() }
        let d = UserDefaults.standard
        let n = d.integer(forKey: cleNombre)
        if n == 0 { d.set(Date().timeIntervalSince1970, forKey: cleEnCours) }
        d.set(n + 1, forKey: cleNombre)
    }

    /// L'appel est revenu : réponse du serveur (`raison` vide), ou pourquoi l'iPhone a pris le relais.
    static func finAppel(raison: String = "") {
        verrou.lock(); defer { verrou.unlock() }
        let d = UserDefaults.standard
        let n = max(0, d.integer(forKey: cleNombre) - 1)
        d.set(n, forKey: cleNombre)
        if n == 0 { d.removeObject(forKey: cleEnCours) }
        d.set(["quand": Date().timeIntervalSince1970, "raison": raison] as [String: Any], forKey: cleDerniere)
    }

    /// La dernière demande partie au serveur : quand, et pourquoi l'iPhone a répondu à sa place (vide : le serveur a répondu).
    static var derniere: (quand: Date, raison: String)? {
        guard let d = UserDefaults.standard.dictionary(forKey: cleDerniere), let t = d["quand"] as? Double else { return nil }
        return (Date(timeIntervalSince1970: t), d["raison"] as? String ?? "")
    }

    /// Pourquoi le serveur n'a pas répondu, en clair.
    static func raison(_ erreur: Error) -> String {
        let brut = String(describing: erreur)
        if brut.contains("quotaLimitReached") || brut.localizedCaseInsensitiveContains("quota") { return "limite du jour atteinte" }
        if (erreur as NSError).domain == NSURLErrorDomain || brut.localizedCaseInsensitiveContains("network")
            || brut.localizedCaseInsensitiveContains("offline") || brut.contains("notConnectedToInternet") {
            return "pas de réseau"
        }
        if brut.contains("guardrailViolation") { return "demande refusée par le serveur" }
        if brut.contains("rateLimited") { return "trop de demandes à la suite" }
        return "le serveur n'a pas répondu"
    }

    /// Refaire la demande sur l'iPhone a un sens : pas pour une demande arrêtée, ni pour une demande trop longue (l'iPhone en
    /// prend moins que le serveur).
    static func repliUtile(_ erreur: Error) -> Bool {
        if erreur is CancellationError { return false }
        return !String(describing: erreur).contains("exceededContextWindowSize")
    }

    /// Ce que le modèle serveur prend : le texte, et les photos s'il les lit. Rien sans l'autorisation, l'interrupteur éteint,
    /// ou le modèle indisponible.
    static func capacites() -> (texte: Bool, vision: Bool) {
        guard autorise, choisi, let d = disponibilite(), d.raison == nil else { return (false, false) }
        return (true, d.vision)
    }

    /// Le modèle serveur sur cet iPhone : `nil` sans lui (avant iOS 27, ou compilé sans son API) ; sinon pourquoi il ne
    /// répond pas (`nil` : il est prêt), et s'il lit les photos. À n'appeler qu'avec l'autorisation d'Apple.
    private static func disponibilite() -> (raison: String?, vision: Bool)? {
        #if compiler(>=6.4) && canImport(FoundationModels)
        if #available(iOS 27.0, *) {
            let modele = PrivateCloudComputeLanguageModel()
            if modele.isAvailable { return (nil, modele.capabilities.contains(.vision)) }
            let brut = String(describing: modele.availability)
            if brut.contains("deviceNotEligible") { return ("cet iPhone n'y a pas accès", false) }
            if brut.contains("appleIntelligenceNotEnabled") { return ("Apple Intelligence est désactivée dans Réglages", false) }
            if brut.contains("NotReady") { return ("Apple Intelligence se prépare encore", false) }
            return ("indisponible", false)
        }
        #endif
        return nil
    }

    /// Ce que Profil montre : l'interrupteur et ce qui est dit dessous.
    struct Etat: Equatable {
        var choisi: Bool
        var texte: String
    }

    #if DEBUG
    /// Les captures d'écran : un état tout fait (un simulateur n'a pas le modèle serveur).
    static var demonstration: Etat?
    #endif

    /// `nil` : pas de modèle serveur dans cette app (sans l'autorisation d'Apple, ou avant iOS 27).
    static func etat() -> Etat? {
        #if DEBUG
        if let demonstration { return demonstration }
        #endif
        guard autorise, let dispo = disponibilite() else { return nil }
        if let f = fermeture {
            return Etat(choisi: false, texte: "Coupés : l'app s'est fermée pendant une de leurs réponses (\(texteDate(f))). Rallume-les pour réessayer.")
        }
        if !choisi { return Etat(choisi: false, texte: "Éteints : ton iPhone répond seul, rien ne part sur internet.") }
        if let raison = dispo.raison { return Etat(choisi: true, texte: "Indisponibles pour l'instant (\(raison)) : ton iPhone répond seul.") }
        var texte = "Plus précis que le modèle de ton iPhone, qui prend le relais sans réseau."
        if let d = derniere {
            texte += d.raison.isEmpty ? " Dernière réponse : \(texteDate(d.quand))."
                : " Dernière demande (\(texteDate(d.quand))) : ton iPhone a répondu seul, \(d.raison)."
        }
        return Etat(choisi: true, texte: texte)
    }

    static func texteDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_FR")
        if Calendar.current.isDateInToday(date) {
            f.dateFormat = "'aujourd''hui à' HH:mm"
        } else if Calendar.current.isDateInYesterday(date) {
            f.dateFormat = "'hier à' HH:mm"
        } else {
            f.dateFormat = "'le' d MMM 'à' HH:mm"
        }
        return f.string(from: date)
    }
}
