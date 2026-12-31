import Foundation

/// Une réponse JSON coupée net parce que la place manquait : ses éléments entiers sont gardés, et elle est refermée.
/// Gemma liste maintenant tous les aliments d'une assiette, environ 85 jetons chacun : au-delà d'une douzaine, la limite
/// de jetons tombe au milieu d'un aliment. Sans cela, toute l'analyse était perdue.
enum JSONCoupe {
    /// `{"type": "repas", "aliments": [{…}, {…}, {"name": "ri` devient `{"type": "repas", "aliments": [{…}, {…}]}`.
    /// `nil` : aucun élément de liste n'est entier, ou ce n'est pas du JSON.
    static func refermer(_ texte: String) -> String? {
        var ouverts: [Character] = [], dansTexte = false, echappe = false
        var fin: String.Index?, aFermer: [Character] = []
        for i in texte.indices {
            let c = texte[i]
            if dansTexte {
                if echappe { echappe = false } else if c == "\\" { echappe = true } else if c == "\"" { dansTexte = false }
                continue
            }
            switch c {
            case "\"": dansTexte = true
            case "{": ouverts.append("}")
            case "[": ouverts.append("]")
            case "}", "]":
                guard ouverts.last == c else { return nil }
                ouverts.removeLast()
                if ouverts.isEmpty { return valide(String(texte[...i])) }          // elle était entière
                if ouverts.last == "]" { fin = texte.index(after: i); aFermer = ouverts }  // un élément de liste se finit
            default: break
            }
        }
        guard let fin else { return nil }
        return valide(String(texte[..<fin]) + String(aFermer.reversed()))
    }

    private static func valide(_ json: String) -> String? {
        json.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) } == nil ? nil : json
    }
}
