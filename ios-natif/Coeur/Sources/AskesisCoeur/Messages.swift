import Foundation

/// Ce que le serveur répond, dit en français avec quoi faire — les phrases de l'appli web (`messageAuth`).
public enum Messages {
    public static let panneReseau = "pas de réponse du serveur (réseau lent ou coupé). Réessaie dans un instant."

    private static func contient(_ texte: String, _ motif: String) -> Bool {
        texte.range(of: motif, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Ce que le serveur dit quand une table ou une fonction n'est pas installée (le SQL n'a pas été exécuté).
    public static let sqlAbsent = "Cette fonction n'est pas encore activée sur le serveur : l'administrateur doit exécuter le SQL « Nom d'utilisateur, Gymbro et photos » (Administration › Serveur et SQL)."

    /// La table ou la fonction demandée n'existe pas sur le serveur (`estErreurSqlManquant`).
    public static func sqlManquant(_ erreur: Error) -> Bool {
        guard case .refus(_, let code, let message)? = erreur as? ErreurServeur else { return false }
        return contient(message + " " + code, "42P01|PGRST20[0-9]|42883|does not exist|could not find|schema cache|bucket not found")
    }

    /// Le message d'une erreur du compte (connexion, renouvellement).
    public static func compte(_ erreur: Error) -> String {
        switch erreur as? ErreurServeur {
        case .reseau: return "Connexion impossible : " + panneReseau
        case .refus(let statut, let code, let message): return compte(code: code, message: message, statut: statut)
        default: return "Une erreur est survenue, réessaie."
        }
    }

    /// Reconnu par son code quand le serveur en donne un, sinon par son texte.
    public static func compte(code: String, message m: String, statut: Int = 0) -> String {
        func est(_ c: String, _ motif: String) -> Bool { code == c || contient(m, motif) }
        if contient(m, "Failed to fetch|NetworkError|Load failed|network connection|connexion au serveur|pas de réponse du serveur|hors ligne|offline|Internet connection") {
            return "Connexion impossible : " + panneReseau
        }
        if est("invalid_credentials", "invalid login credentials") { return "Email ou mot de passe incorrect." }
        if est("email_not_confirmed", "email not confirmed") {
            return "Ton adresse n'est pas encore confirmée : ouvre le lien reçu par email (regarde aussi dans les indésirables), puis reviens te connecter."
        }
        if est("user_already_exists", "user already registered") || code == "email_exists" { return "Un compte existe déjà avec cette adresse : connecte-toi plutôt." }
        if contient(m, "password should be at least") { return "Mot de passe trop court (6 caractères minimum)." }
        if est("weak_password", "password (is too weak|should contain)") { return "Mot de passe trop simple : choisis-en un plus long ou plus varié." }
        if est("same_password", "different from the old password") { return "Ce mot de passe est déjà le tien : choisis-en un autre." }
        if est("email_address_invalid", "email address .* is invalid") || (contient(m, "email") && contient(m, "invalid") && !contient(m, "link")) { return "Adresse email invalide." }
        if let attente = m.range(of: "after [0-9]+ seconds?", options: [.regularExpression, .caseInsensitive]) {
            let secondes = m[attente].filter { $0.isASCII && $0.isNumber }
            return "Trop de demandes à la suite : patiente \(secondes) secondes, puis réessaie."
        }
        if est("over_email_send_rate_limit", "email rate limit") { return "Trop d'emails demandés à la suite : patiente quelques minutes, puis réessaie." }
        if est("over_request_rate_limit", "rate limit") || statut == 429 { return "Trop d'essais à la suite : patiente une minute, puis réessaie." }
        if est("otp_expired", "link is invalid or has expired|token has expired or is invalid") || est("session_not_found", "auth session missing") || code == "session_missing" {
            return "Ce lien n'est plus valable (déjà utilisé, ou trop ancien) : redemande un email avec « Mot de passe oublié ? »."
        }
        if est("signup_disabled", "signups? not allowed") { return "La création de compte est fermée pour l'instant." }
        if est("user_banned", "user is banned") { return "Ce compte a été suspendu. Contacte l'administrateur." }
        return m.isEmpty ? "Une erreur est survenue, réessaie." : "Le serveur a refusé la demande : " + m
    }
}
