import XCTest
@testable import AskesisCoeur
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(Darwin)
import Darwin
#endif

/// Un petit serveur HTTP sur la boucle locale de la machine : il note chaque demande telle qu'elle arrive par le
/// réseau, et répond ce que le test lui dicte. C'est le seul endroit où le client passe par de vraies connexions.
final class ServeurLocal: @unchecked Sendable {
    struct Recue: Sendable {
        var methode: String
        /// Chemin et paramètres, tels que reçus (encore codés).
        var cible: String
        /// Les en-têtes, noms en minuscules.
        var entetes: [String: String]
        var corps: Data
    }
    typealias Repondeur = @Sendable (Recue) -> (statut: Int, corps: Data, attente: TimeInterval)

    let port: Int
    private let prise: Int32
    private let verrou = NSLock()
    private var notees: [Recue] = []
    private var arrete = false
    private let repondre: Repondeur

    var recues: [Recue] { verrou.withLock { notees } }
    var base: URL { URL(string: "http://127.0.0.1:\(port)")! }

    private static func nouvellePrise() -> Int32 {
        #if canImport(Darwin)
        return socket(AF_INET, SOCK_STREAM, 0)
        #else
        return socket(AF_INET, Int32(SOCK_STREAM.rawValue), 0)
        #endif
    }

    private static func adresse(port: UInt16) -> sockaddr_in {
        var a = sockaddr_in()
        a.sin_family = sa_family_t(AF_INET)
        a.sin_port = port.bigEndian
        a.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
        return a
    }

    init(_ repondre: @escaping Repondeur) throws {
        self.repondre = repondre
        let p = ServeurLocal.nouvellePrise()
        guard p >= 0 else { throw ErreurServeur.reseau("le serveur local ne peut pas ouvrir de prise") }
        var un: Int32 = 1
        setsockopt(p, SOL_SOCKET, SO_REUSEADDR, &un, socklen_t(MemoryLayout<Int32>.size))
        var ici = ServeurLocal.adresse(port: 0)   // 0 : un port libre, choisi par le système
        let taille = socklen_t(MemoryLayout<sockaddr_in>.size)
        let lie = withUnsafePointer(to: &ici) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(p, $0, taille) } }
        guard lie == 0, listen(p, 32) == 0 else {
            close(p)
            throw ErreurServeur.reseau("le serveur local ne peut pas écouter")
        }
        var reelle = sockaddr_in()
        var t = taille
        _ = withUnsafeMutablePointer(to: &reelle) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(p, $0, &t) } }
        prise = p
        port = Int(UInt16(bigEndian: reelle.sin_port))
        Thread.detachNewThread { [self] in servir() }
    }

    /// Ferme le serveur : plus personne n'écoute sur son port.
    func arreter() {
        if verrou.withLock({ let deja = arrete; arrete = true; return deja }) { return }
        // Une connexion à soi-même réveille l'attente en cours.
        let p = ServeurLocal.nouvellePrise()
        var ici = ServeurLocal.adresse(port: UInt16(port))
        _ = withUnsafePointer(to: &ici) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(p, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        close(p)
        for _ in 0..<500 where !verrou.withLock({ ferme }) { Thread.sleep(forTimeInterval: 0.002) }
    }

    private var ferme = false

    private func servir() {
        while true {
            let client = accept(prise, nil, nil)
            if client < 0 { break }
            if verrou.withLock({ arrete }) {
                close(client)
                break
            }
            Thread.detachNewThread { [self] in traiter(client) }
        }
        close(prise)
        verrou.withLock { ferme = true }
    }

    private func traiter(_ client: Int32) {
        defer { close(client) }
        #if canImport(Darwin)
        var un: Int32 = 1
        setsockopt(client, SOL_SOCKET, SO_NOSIGPIPE, &un, socklen_t(MemoryLayout<Int32>.size))
        #endif
        var tampon = [UInt8](repeating: 0, count: 65_536)
        var donnees = Data()
        let separateur = Data("\r\n\r\n".utf8)
        var fin: Range<Data.Index>?
        while fin == nil {
            let n = recv(client, &tampon, tampon.count, 0)
            if n <= 0 { return }
            donnees.append(tampon, count: n)
            fin = donnees.range(of: separateur)
        }
        guard let f = fin, let texte = String(data: donnees[donnees.startIndex..<f.lowerBound], encoding: .utf8) else { return }
        var lignes = texte.components(separatedBy: "\r\n")
        let premiere = lignes.removeFirst().split(separator: " ").map(String.init)
        guard premiere.count >= 2 else { return }
        var entetes: [String: String] = [:]
        for l in lignes {
            guard let p = l.firstIndex(of: ":") else { continue }
            entetes[l[l.startIndex..<p].lowercased()] = l[l.index(after: p)...].trimmingCharacters(in: .whitespaces)
        }
        if (entetes["expect"] ?? "").lowercased() == "100-continue" { ecrire(client, Data("HTTP/1.1 100 Continue\r\n\r\n".utf8)) }
        let longueur = Int(entetes["content-length"] ?? "") ?? 0
        var corps = Data(donnees[f.upperBound...])
        while corps.count < longueur {
            let n = recv(client, &tampon, tampon.count, 0)
            if n <= 0 { return }
            corps.append(tampon, count: n)
        }
        let recue = Recue(methode: premiere[0], cible: premiere[1], entetes: entetes, corps: corps)
        verrou.withLock { notees.append(recue) }
        let r = repondre(recue)
        if r.attente > 0 { Thread.sleep(forTimeInterval: r.attente) }
        // Une réponse « 204 » n'a ni corps ni longueur.
        let longueurDite = r.statut == 204 ? "" : "Content-Length: \(r.corps.count)\r\n"
        var reponse = Data("HTTP/1.1 \(r.statut) Reponse\r\nContent-Type: application/json\r\n\(longueurDite)Connection: close\r\n\r\n".utf8)
        if r.statut != 204 { reponse.append(r.corps) }
        ecrire(client, reponse)
    }

    private func ecrire(_ client: Int32, _ donnees: Data) {
        donnees.withUnsafeBytes { (octets: UnsafeRawBufferPointer) in
            guard let debut = octets.baseAddress else { return }
            var envoyes = 0
            while envoyes < octets.count {
                #if canImport(Darwin)
                let n = send(client, debut + envoyes, octets.count - envoyes, 0)
                #else
                let n = send(client, debut + envoyes, octets.count - envoyes, Int32(MSG_NOSIGNAL))
                #endif
                if n <= 0 { return }
                envoyes += n
            }
        }
    }

    /// Un serveur local qui répond comme le faux serveur des tests : chaque demande reçue par le réseau lui est
    /// remise, et sa réponse repart par le réseau.
    static func devant(_ faux: FauxSupabase) throws -> ServeurLocal {
        try ServeurLocal { recue in
            final class Boite: @unchecked Sendable { var reponse = Reponse(statut: 599) }
            let boite = Boite(), fini = DispatchSemaphore(value: 0)
            var entetes: [String: String] = [:]
            for (nom, valeur) in recue.entetes {
                entetes[nom == "authorization" ? "Authorization" : nom == "prefer" ? "Prefer" : nom] = valeur
            }
            let demande = Demande(methode: recue.methode, url: URL(string: "http://127.0.0.1" + recue.cible)!, entetes: entetes, corps: recue.corps.isEmpty ? nil : recue.corps)
            Task {
                if let r = try? await faux.envoyer(demande) { boite.reponse = r }
                fini.signal()
            }
            fini.wait()
            return (boite.reponse.statut, boite.reponse.corps, 0)
        }
    }
}

/// Le transport de l'app, par de vraies connexions.
final class TransportTests: XCTestCase {

    /// La demande arrive au serveur telle qu'elle a été écrite — adresse au caractère près (rien n'est recodé en
    /// route), en-têtes, corps — et sa réponse revient entière.
    func testLaDemandeArriveTelleQuelle() async throws {
        let serveur = try ServeurLocal { _ in (200, Data(#"{"reçu":true}"#.utf8), 0) }
        defer { serveur.arreter() }
        let url = try Adresse.url(serveur.base, "/rest/v1/journees", [
            ("select", "jour,donnees,maj"), ("or", "(maj.gt.1499,jour.in.(2026-12-07,2026-12-08))"), ("columns", "\"utilisateur\",\"jour\""), ("q", "a+b c&d=é")
        ])
        let corps = Data(#"[{"name":"Pâtes « al dente » 🍝","kcal":352.5}]"#.utf8)

        let r = try await TransportURLSession().envoyer(Demande(methode: "POST", url: url, entetes: [
            "apikey": "cle-publique", "Authorization": "Bearer jeton", "Prefer": "resolution=merge-duplicates", "Content-Type": "application/json"
        ], corps: corps))

        XCTAssertEqual(r, Reponse(statut: 200, corps: Data(#"{"reçu":true}"#.utf8)))
        let recues = serveur.recues
        XCTAssertEqual(recues.count, 1)
        XCTAssertEqual(recues.first?.methode, "POST")
        XCTAssertEqual(recues.first?.cible, "/rest/v1/journees?select=jour%2Cdonnees%2Cmaj&or=%28maj.gt.1499%2Cjour.in.%282026-12-07%2C2026-12-08%29%29"
            + "&columns=%22utilisateur%22%2C%22jour%22&q=a%2Bb%20c%26d%3D%C3%A9")
        XCTAssertEqual(recues.first?.entetes["apikey"], "cle-publique")
        XCTAssertEqual(recues.first?.entetes["authorization"], "Bearer jeton")
        XCTAssertEqual(recues.first?.entetes["prefer"], "resolution=merge-duplicates")
        XCTAssertEqual(recues.first?.entetes["content-type"], "application/json")
        XCTAssertEqual(recues.first?.corps, corps)
    }

    /// Un refus du serveur est une réponse, pas une panne de réseau : son statut et son corps sont rendus.
    func testToutStatutEstRendu() async throws {
        let serveur = try ServeurLocal { recue in
            let statut = Int(recue.cible.dropFirst()) ?? 500
            return (statut, statut == 201 || statut == 204 ? Data() : Data(#"{"code":"PGRST301","message":"JWT expired"}"#.utf8), 0)
        }
        defer { serveur.arreter() }
        let transport = TransportURLSession()
        for statut in [201, 204, 400, 401, 404, 429, 500, 503] {
            let r = try await transport.envoyer(Demande(methode: "GET", url: serveur.base.appendingPathComponent(String(statut))))
            XCTAssertEqual(r.statut, statut)
            XCTAssertEqual(r.corps.isEmpty, statut == 201 || statut == 204, "statut \(statut)")
            if statut >= 400 { XCTAssertEqual(ErreurServeur.deReponse(r), .refus(statut: statut, code: "PGRST301", message: "JWT expired")) }
        }
    }

    /// Une page de 1 000 journées arrive en entier, quelle que soit sa taille.
    func testUneGrosseReponseArriveEnEntier() async throws {
        let page = JSONValeur.liste((0..<1000).map { k in
            ["jour": .texte(Banc.jour(k)), "donnees": ["meals": ["lunch": [["name": .texte(String(repeating: "é", count: 400)), "kcal": .nombre(Double(k) + 0.5)]]]], "maj": .nombre(Double(k))]
        })
        let corps = Data(page.json.utf8)
        XCTAssertGreaterThan(corps.count, 800_000)
        let serveur = try ServeurLocal { _ in (200, corps, 0) }
        defer { serveur.arreter() }

        let r = try await TransportURLSession().envoyer(Demande(methode: "GET", url: serveur.base.appendingPathComponent("rest/v1/journees")))

        XCTAssertEqual(r.statut, 200)
        XCTAssertEqual(r.corps, corps)
        XCTAssertEqual(try JSONValeur(donnees: r.corps), page)
    }

    /// Un serveur qui ne répond pas dans le délai : la demande est abandonnée, l'erreur dit « réseau ».
    func testSansReponseDansLeDelai() async throws {
        let serveur = try ServeurLocal { _ in (200, Data("[]".utf8), 4) }
        defer { serveur.arreter() }
        let debut = Date()

        let e = await Banc.erreur { try await TransportURLSession(delai: 0.6).envoyer(Demande(methode: "GET", url: serveur.base)) }

        guard case .reseau = e else { return XCTFail("attendu : une erreur de réseau ; reçu : \(String(describing: e))") }
        XCTAssertLessThan(Date().timeIntervalSince(debut), 3.5)
    }

    /// Personne au bout du fil (hors ligne, serveur éteint) : l'erreur dit « réseau ».
    func testPersonneAuBoutDuFil() async throws {
        let serveur = try ServeurLocal { _ in (200, Data(), 0) }
        let base = serveur.base
        serveur.arreter()

        let e = await Banc.erreur { try await TransportURLSession(delai: 3).envoyer(Demande(methode: "GET", url: base)) }

        guard case .reseau = e else { return XCTFail("attendu : une erreur de réseau ; reçu : \(String(describing: e))") }
    }

    /// De bout en bout, par de vraies connexions : deux appareils d'un même compte se connectent, notent,
    /// synchronisent — y compris quand le jeton d'accès a expiré entre-temps — et finissent d'accord.
    @MainActor
    func testDeuxAppareilsSeSynchronisentParLeReseau() async throws {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        let serveur = try ServeurLocal.devant(faux)
        defer { serveur.arreter() }
        let transport = TransportURLSession()
        let heure = await faux.maintenant
        func appareil() async throws -> (depot: Depot, serveur: ServeurSupabase) {
            let compte = Compte(base: serveur.base, cle: "cle-publique", transport: transport, maintenant: { heure })
            try await compte.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
            let depot = Depot()
            depot.aujourdHui = { "2026-12-08" }
            return (depot, try await compte.serveur())
        }
        let tel = try await appareil(), tab = try await appareil()
        let riz: JSONValeur = ["name": "Riz « basmati » + 🍛", "kcal": 352.5, "p": 7.25, "c": 78, "f": 0.5, "grams": 100]

        tel.depot.modifierJournee("2026-12-08") { j in j["meals"] = ["breakfast": [], "lunch": [riz], "snack": [], "dinner": []] }
        tel.depot.modifierProfil { p in p["weight"] = 74.5 }
        tel.depot.modifierCollection("programmes_musculation") { l in l.append(["id": "prog-1", "nom": "Haut du corps", "exercices": [], "maj": 1_796_724_000_000]) }
        _ = try await tel.depot.synchroniser(serveur: tel.serveur, raison: .connexion)
        _ = try await tab.depot.synchroniser(serveur: tab.serveur, raison: .connexion)

        XCTAssertEqual(tab.depot.coffre.journees["2026-12-08"]?["meals"]?["lunch"], [riz])
        XCTAssertEqual(tab.depot.coffre.profil["weight"], 74.5)
        XCTAssertEqual(tab.depot.coffre.programmes.map { $0["nom"] }, ["Haut du corps"])

        // Une heure plus tard, les jetons ont expiré : la tablette note, le téléphone reçoit.
        await faux.perimerLesJetons()
        tab.depot.modifierJournee("2026-12-08") { j in j["eauMl"] = 500 }
        _ = try await tab.depot.synchroniser(serveur: tab.serveur)
        _ = try await tel.depot.synchroniser(serveur: tel.serveur)

        XCTAssertEqual(tel.depot.coffre.journees["2026-12-08"]?["eauMl"], 500)
        XCTAssertEqual(tel.depot.coffre.journees["2026-12-08"]?["meals"]?["lunch"], [riz])
        XCTAssertEqual(tel.depot.coffre.journees["2026-12-08"]?.canonique, tab.depot.coffre.journees["2026-12-08"]?.canonique)
        let renouvellements = await faux.compter("grant_type=refresh_token")
        XCTAssertEqual(renouvellements, 2, "un jeton neuf par appareil")
        XCTAssertGreaterThan(serveur.recues.count, 20)
    }
}
