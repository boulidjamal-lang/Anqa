import Foundation

/// La recherche d'aliments d'un compte connecté : trois sources interrogées en même temps — la base d'aliments, les
/// aliments créés par les utilisateurs, la base publique USDA — puis réunies avec ce qui a déjà été mangé.
///
/// Mêmes demandes et mêmes règles que l'appli web (`rechercherTousAliments`). Ce qui a déjà été demandé n'est pas
/// redemandé : la base et USDA tant que l'app reste ouverte sur ce compte, les aliments des utilisateurs une minute.
@MainActor
public final class RechercheEnLigne {
    public static let table = "aliments_base"
    static let adresseUSDA = URL(string: "https://api.nal.usda.gov")!
    /// La clé publique de démonstration d'USDA, celle de l'appli web (très limitée : quelques recherches par heure).
    static let cleUSDA = "DEMO_KEY"
    /// Pas de recherche qui traîne : 6 s pour USDA, comme l'appli web.
    static let delaiUSDA = 6.0

    weak var application: Application?
    let transport: any Transport
    var maintenant: () -> Double = { Date().timeIntervalSince1970 * 1000 }

    private var schema: SchemaAliments?
    private var cacheBase: [String: [Produit]] = [:]
    private var cachePartages: [String: (t: Double, produits: [Produit])] = [:]
    private var ordrePartages: [String] = []
    private var cacheUSDA: [String: [Produit]] = [:]

    init(application: Application, transport: any Transport) {
        self.application = application
        self.transport = transport
    }

    /// Un aliment vient d'être créé : les recherches gardées ne le connaissent pas (`cacheVider`).
    func oublierPartages() {
        cachePartages = [:]
        ordrePartages = []
    }

    /// Oublie ce qui a déjà été demandé (les colonnes de la base, les réponses gardées).
    func oublier() {
        schema = nil
        cacheBase = [:]
        cachePartages = [:]
        ordrePartages = []
        cacheUSDA = [:]
    }

    /// Cherche partout. Un produit que la base ou les utilisateurs connaissent sous un autre nom que celui des repas
    /// déjà notés (même code-barres) leur donne son nom actuel.
    public func chercher(_ q: String) async -> ResultatRecherche {
        guard let application, let depot = application.depot else { return ResultatRecherche() }
        async let reponseBase = base(q)
        async let reponsePartages = partages(q)
        async let reponseUSDA = usda(q)
        let (laBase, lesPartages, lesUSDA) = await (reponseBase, reponsePartages, reponseUSDA)
        // Le compte a changé pendant l'attente : ces réponses ne sont plus pour lui.
        guard application.depot === depot else { return ResultatRecherche() }

        let connus = Set(Habitudes(coffre: depot.coffre, nomsParCode: application.nomsParCode).aliments.compactMap(\.code))
        for (code, nom) in RechercheAliments.nomsARetenir(codesConnus: connus, partages: lesPartages, base: laBase.produits) {
            application.retenirNom(code: code, nom: nom)
            depot.renommerProduit(code: code, nouveauNom: nom)
        }
        let deja = Habitudes(coffre: depot.coffre, nomsParCode: application.nomsParCode).suggestions(q)
        return ResultatRecherche(deja: deja, suite: RechercheAliments.reunir(deja: deja, partages: lesPartages, base: laBase.produits, usda: lesUSDA), probleme: laBase.probleme)
    }

    /// Les colonnes de la base d'aliments (`detecterSchemaAliments`), demandées une fois.
    func schemaDeLaBase(_ serveur: ServeurSupabase) async throws -> SchemaAliments {
        if let s = schema { return s }
        let s = SchemaAliments(colonnes: try await serveur.colonnes(Self.table))
        schema = s
        return s
    }

    /// La base d'aliments (`chercherAlimentsSupabase`) : ses aliments, ou pourquoi elle n'a rien donné.
    private func base(_ q: String) async -> (produits: [Produit], probleme: String) {
        let t = Calculs.normaliserRecherche(.texte(q))
        if t.utf16.count < 2 { return ([], "") }
        if let garde = cacheBase[t] { return (garde, "") }
        guard let application else { return ([], RechercheAliments.baseMuette) }
        do {
            let serveur = try await application.compte.serveur()
            let s = try await schemaDeLaBase(serveur)
            guard !s.vide, s.nom != nil, let demande = RechercheAliments.demandeBase(q, s) else { return ([], RechercheAliments.baseMuette) }
            let produits = RechercheAliments.produitsBase(try await serveur.chercher(Self.table, colonne: demande.colonne, mots: demande.mots), s)
            if cacheBase.count > 60 { cacheBase.removeAll() }
            cacheBase[t] = produits
            // Sans colonne sans accents, la recherche tient compte des accents : on le dit plutôt que « rien ».
            if produits.isEmpty && s.recherche == nil { return ([], RechercheAliments.sansAccentsRequis) }
            return (produits, "")
        } catch ErreurServeur.reseau {
            return ([], RechercheAliments.horsLigne)
        } catch {
            return ([], RechercheAliments.baseMuette)
        }
    }

    /// Les aliments créés par les utilisateurs (`chercherAlimentsPartages`) ; indisponibles, ils ne bloquent rien.
    private func partages(_ q: String) async -> [Produit] {
        let propre = Repas.rogner(q)
        if propre.utf16.count < 2 { return [] }
        let cle = "q:" + Calculs.normaliserRecherche(.texte(q))
        if let garde = cachePartages[cle] {
            if maintenant() - garde.t <= 60_000 { return garde.produits }
            cachePartages[cle] = nil
            ordrePartages.removeAll { $0 == cle }
        }
        guard let application else { return [] }
        do {
            let reponse = try await application.compte.serveur().appeler("chercher_aliments", ["p_query": .texte(propre), "p_limite": 20])
            let produits = RechercheAliments.produitsPartages(reponse.liste ?? [])
            if cachePartages[cle] == nil { ordrePartages.append(cle) }
            cachePartages[cle] = (maintenant(), produits)
            // Le cache ne grandit pas indéfiniment sur une longue session.
            if ordrePartages.count > 100 { cachePartages[ordrePartages.removeFirst()] = nil }
            return produits
        } catch {
            return []
        }
    }

    /// La base publique USDA (`chercherUSDA`), en dernier recours ; quota dépassé ou service muet : rien.
    private func usda(_ q: String) async -> [Produit] {
        let propre = Repas.rogner(q)
        if propre.utf16.count < 2 { return [] }
        let cle = Calculs.normaliserRecherche(.texte(q))
        if let garde = cacheUSDA[cle] { return garde }
        do {
            let url = try Adresse.url(Self.adresseUSDA, "/fdc/v1/foods/search", [("query", propre), ("pageSize", "8"), ("api_key", Self.cleUSDA)])
            let r = try await transport.envoyer(Demande(methode: "GET", url: url, delai: Self.delaiUSDA))
            if r.statut == 429 {
                cacheUSDA[cle] = []
                return []
            }
            guard (200..<300).contains(r.statut) else { return [] }
            let produits = RechercheAliments.produitsUSDA(try JSONValeur(donnees: r.corps), recherche: q)
            cacheUSDA[cle] = produits
            return produits
        } catch {
            return []
        }
    }
}
