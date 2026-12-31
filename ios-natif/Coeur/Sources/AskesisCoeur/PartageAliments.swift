import Foundation

/// Un aliment qu'on vient de noter et que la base ne connaissait pas rejoint les aliments partagés, en attente de
/// validation (`valide = false`, imposé côté serveur) — sauf s'il y est déjà : même code-barres ou même nom, dans les
/// aliments partagés ou dans la base d'aliments. Vérifié une seule fois par aliment et par session.
/// Mêmes demandes que l'appli web (`enregistrerAlimentDansBase`).
public struct FicheAlimentPartage: Equatable, Sendable {
    public var nom: String
    public var kcal: Double, prot: Double, gluc: Double, lip: Double
    public var code: String

    /// L'aliment ramené à 100 g (`ficheDepuisItem`) ; `nil` sans nom ou sans poids.
    public init?(_ item: JSONValeur) {
        let g = item["grams"]?.nombreJS ?? .nan
        guard let nom = item["name"], nom.estVraiJS, g > 0 else { return nil }
        let f = 100 / g
        func pour100(_ c: String) -> Double { MathJS.arrondi((item[c]?.nombreOuZero ?? 0) * f * 10) / 10 }
        self.nom = Repas.rogner(nom.chaineJS)
        kcal = pour100("kcal")
        prot = pour100("p")
        gluc = pour100("c")
        lip = pour100("f")
        code = item["code"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? ""
    }

    /// Ce qui rend deux fiches « la même » pour la vérification : le code-barres et le nom.
    var cle: String { code + "|" + Calculs.normaliserRecherche(.texte(nom)) }
}

extension ServeurSupabase {
    /// `echapperIlike` : « % » et « _ » du nom ne sont pas des jokers.
    static func echapperIlike(_ t: String) -> String {
        var s = ""
        for c in t {
            if c == "\\" || c == "%" || c == "_" { s.append("\\") }
            s.append(c)
        }
        return s
    }

    /// Le même aliment est-il déjà connu (`alimentDejaEnBase`) ? Une vérification impossible (réseau, serveur) est une erreur.
    func alimentDejaEnBase(nom: String, code: String, schema: SchemaAliments?, table: String) async throws -> Bool {
        let exact = Self.echapperIlike(nom)
        var requetes: [(String, [(String, String)])] = [("aliments_partages", [("select", "id"), ("nom", "ilike." + exact), ("limit", "1")])]
        if !code.isEmpty { requetes.append(("aliments_partages", [("select", "id"), ("code_barre", "eq." + code), ("limit", "1")])) }
        if let s = schema, !s.vide, let nomCol = s.nom {
            requetes.append((table, [("select", s.cle ?? nomCol), (nomCol, "ilike." + exact), ("limit", "1")]))
            if !code.isEmpty, let codeCol = s.codeBarre { requetes.append((table, [("select", s.cle ?? nomCol), (codeCol, "eq." + code), ("limit", "1")])) }
        }
        // Toutes les demandes partent, dans l'ordre (`Promise.all`) : une qui échoue n'arrête pas les autres.
        var trouve = false, echec: Error?
        for (t, parametres) in requetes {
            do {
                let r = try await demander("GET", "/rest/v1/" + t, parametres)
                guard let lignes = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible(t) }
                if !lignes.isEmpty { trouve = true }
            } catch { echec = echec ?? error }
        }
        if let echec { throw echec }
        return trouve
    }

    /// Crée l'aliment dans les aliments partagés (`enregistrerAlimentPartage`). Déjà créé par ce compte (23505) : ce n'est
    /// pas une erreur. Toute autre erreur est tue : l'aliment reste de toute façon dans le repas.
    func creerAlimentPartage(_ f: FicheAlimentPartage, source: String, email: String) async {
        let ligne: JSONValeur = ["nom": .texte(f.nom), "kcal100": .nombre(f.kcal), "p100": .nombre(f.prot), "c100": .nombre(f.gluc), "f100": .nombre(f.lip),
                                 "code_barre": .texte(f.code), "source": .texte(source), "createur_id": .texte(utilisateur), "createur": .texte(email)]
        _ = try? await demander("POST", "/rest/v1/aliments_partages", [("select", "*")], corps: Data(ligne.json.utf8),
                                plus: ["Prefer": "return=representation", "Accept": "application/vnd.pgrst.object+json"])
    }

    /// Fait rejoindre l'aliment les aliments partagés s'il n'y est pas déjà. Rend `true` s'il a été envoyé, `false` s'il y
    /// était ; une vérification impossible est une erreur (l'aliment sera revérifié au prochain ajout).
    func partager(_ fiche: FicheAlimentPartage, source: String, email: String, schema: () async throws -> SchemaAliments?) async throws -> Bool {
        let colonnes = try? await schema()
        if try await alimentDejaEnBase(nom: fiche.nom, code: fiche.code, schema: colonnes ?? nil, table: RechercheEnLigne.table) { return false }
        await creerAlimentPartage(fiche, source: source, email: email)
        return true
    }
}

extension Application {
    /// L'aliment qu'on vient de noter rejoint les aliments partagés s'il n'y est pas déjà (`enregistrerAlimentDansBase`).
    /// Jamais attendu par l'appelant : un échec réseau ne retarde pas la saisie du repas.
    public func partagerAliment(_ item: JSONValeur, source: String) async {
        // Un aliment issu d'une recette (structure en ingrédients) n'est pas un aliment unique : il ne rejoint jamais la base.
        if let i = item["ingredients"]?.liste, !i.isEmpty { return }
        guard let fiche = FicheAlimentPartage(item), let recherche, depot != nil else { return }
        let cle = fiche.cle
        if alimentsVerifies.contains(cle) { return }
        alimentsVerifies.insert(cle)
        do {
            let serveur = try await compte.serveur()
            if try await serveur.partager(fiche, source: source, email: self.email, schema: { try await recherche.schemaDeLaBase(serveur) }) {
                recherche.oublierPartages()
            }
        } catch {
            // Réessayé au prochain ajout.
            alimentsVerifies.remove(cle)
        }
    }
}
