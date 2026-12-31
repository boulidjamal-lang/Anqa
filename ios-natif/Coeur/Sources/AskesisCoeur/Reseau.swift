import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Une demande au serveur, sans rien de plus : ce qui parle au serveur (comptes, lectures, envois) ne dépend pas de
/// la façon dont la demande voyage. L'app la confie à `TransportURLSession` ; les tests, à un faux serveur.
public struct Demande: Equatable, Sendable {
    public var methode: String
    public var url: URL
    public var entetes: [String: String]
    public var corps: Data?
    /// Le temps laissé au serveur pour répondre, en secondes, quand ce n'est pas celui du transport.
    public var delai: Double?

    public init(methode: String, url: URL, entetes: [String: String] = [:], corps: Data? = nil, delai: Double? = nil) {
        self.methode = methode
        self.url = url
        self.entetes = entetes
        self.corps = corps
        self.delai = delai
    }
}

public struct Reponse: Equatable, Sendable {
    public var statut: Int
    public var corps: Data
    /// Les en-têtes de la réponse, noms en minuscules (« content-range » : le nombre de lignes demandé par
    /// `Prefer: count=exact`).
    public var entetes: [String: String]

    public init(statut: Int, corps: Data = Data(), entetes: [String: String] = [:]) {
        self.statut = statut
        self.corps = corps
        self.entetes = entetes
    }

    /// Deux réponses sont les mêmes à statut et corps égaux : les en-têtes ne sont que des précisions.
    public static func == (a: Reponse, b: Reponse) -> Bool { a.statut == b.statut && a.corps == b.corps }
}

public protocol Transport: Sendable {
    /// Envoie la demande et rend la réponse du serveur, quel que soit son statut. Sans réponse (hors ligne, délai
    /// dépassé, connexion coupée), lève `ErreurServeur.reseau`.
    func envoyer(_ demande: Demande) async throws -> Reponse
}

public enum ErreurServeur: Error, Equatable, Sendable {
    /// Pas de réponse : hors ligne, délai dépassé, connexion coupée. Rien n'est perdu, l'envoi reprendra.
    case reseau(String)
    /// Le serveur a répondu non : son statut HTTP, son code (« invalid_credentials », « PGRST116 »…), son message.
    case refus(statut: Int, code: String, message: String)
    /// Une réponse qui n'a pas la forme attendue.
    case illisible(String)

    /// L'erreur d'une réponse refusée, lue dans le corps que rendent les deux services du serveur : les comptes
    /// (`error_code`, `msg`) et les tables (`code`, `message`).
    public static func deReponse(_ r: Reponse) -> ErreurServeur {
        let o = (try? JSONValeur(donnees: r.corps))?.objet ?? [:]
        let code = o["error_code"]?.texte ?? o["code"]?.chaineJS ?? o["error"]?.texte ?? ""
        let message = o["msg"]?.texte ?? o["message"]?.texte ?? o["error_description"]?.texte ?? ""
        return .refus(statut: r.statut, code: code, message: message)
    }
}

/// Les demandes par le réseau de l'appareil. Sans réponse au bout du délai (20 s, comme l'appli web), la demande est
/// abandonnée au lieu de rester en suspens.
public struct TransportURLSession: Transport, @unchecked Sendable {
    private let session: URLSession
    private let delai: TimeInterval

    public init(delai: TimeInterval = 20) {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = delai
        c.timeoutIntervalForResource = delai * 3
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: c)
        self.delai = delai
    }

    public func envoyer(_ demande: Demande) async throws -> Reponse {
        var r = URLRequest(url: demande.url, timeoutInterval: demande.delai ?? delai)
        r.httpMethod = demande.methode
        for (nom, valeur) in demande.entetes { r.setValue(valeur, forHTTPHeaderField: nom) }
        r.httpBody = demande.corps
        let requete = r
        return try await withCheckedThrowingContinuation { suite in
            session.dataTask(with: requete) { donnees, reponse, erreur in
                if let http = reponse as? HTTPURLResponse {
                    var entetes: [String: String] = [:]
                    for (nom, valeur) in http.allHeaderFields { entetes[String(describing: nom).lowercased()] = String(describing: valeur) }
                    suite.resume(returning: Reponse(statut: http.statusCode, corps: donnees ?? Data(), entetes: entetes))
                } else {
                    suite.resume(throwing: ErreurServeur.reseau(erreur?.localizedDescription ?? "pas de réponse du serveur"))
                }
            }.resume()
        }
    }
}

/// Les adresses du serveur : `base` + chemin + paramètres, chaque valeur écrite sans aucun caractère à double sens
/// (« + », « , », « ( »… sont codés : le serveur les relit tels quels).
enum Adresse {
    private static let surs = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    static func coder(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: surs) ?? s
    }

    /// Un morceau d'adresse codé comme `encodeURIComponent` : les caractères sûrs, plus `! * ' ( )`.
    static func coderComposant(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: surs.union(CharacterSet(charactersIn: "!*'()"))) ?? s
    }

    static func url(_ base: URL, _ chemin: String, _ parametres: [(String, String)] = []) throws -> URL {
        var texte = base.absoluteString
        while texte.hasSuffix("/") { texte.removeLast() }
        texte += chemin
        if !parametres.isEmpty {
            texte += "?" + parametres.map { coder($0.0) + "=" + coder($0.1) }.joined(separator: "&")
        }
        guard let url = URL(string: texte) else { throw ErreurServeur.illisible("adresse : " + texte) }
        return url
    }
}
