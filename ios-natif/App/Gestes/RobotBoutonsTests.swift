import XCTest

/// Le robot : il ouvre chaque écran de démonstration, touche chaque bouton visible — et, quand un petit menu ou une question
/// s'ouvre, chacun de ses choix — et écrit ce que l'écran a gagné et perdu. Il ne juge pas les effets (« EFFET », « AUCUN
/// EFFET », à relire), signale les boutons trop petits pour le doigt (« PETIT ») ; il n'échoue que si l'app se ferme toute seule.
/// Les écrans : la variable ECRANS, noms séparés par des espaces.
final class RobotBoutonsTests: TestAvecLApp {
    private var app = XCUIApplication()
    private let debut = Date()
    /// Au-delà, le robot s'arrête et dit ce qui reste.
    private var limite: TimeInterval { Double(ProcessInfo.processInfo.environment["MINUTES"] ?? "") .map { $0 * 60 } ?? 2700 }

    /// Un élément de l'écran, lu d'un coup avec tous les autres.
    private struct Element {
        let type: XCUIElement.ElementType
        let texte: String
        let etat: String
        let cadre: CGRect
        var cle: String { "\(type.rawValue)|\(texte)" }
    }

    private struct Ecran {
        let elements: [Element]
        let taille: CGSize
        /// Ce qui se lit, sans les chronos ni ce qui bouge tout seul.
        var lecture: [String: Int] {
            elements.reduce(into: [:]) { d, e in
                guard !e.texte.isEmpty || !e.etat.isEmpty else { return }
                let t = e.texte + (e.etat.isEmpty ? "" : " [" + e.etat + "]")
                if t.range(of: #"^[+−-]?\d+:\d\d"#, options: .regularExpression) != nil { return }
                d[t, default: 0] += 1
            }
        }
        /// Un menu ou une question est ouvert par-dessus.
        var menu: Bool { elements.contains { $0.type == .alert || $0.type == .menu || $0.texte == "fermer le pop-up" || $0.texte == "dismiss popup" } }
        var boutons: [Element] {
            elements.filter { [.button, .switch, .toggle, .menuItem, .link, .slider, .stepper].contains($0.type) && $0.cadre.width > 4 && $0.cadre.height > 4 }
        }
    }

    private func lire() -> Ecran? {
        guard app.state == .runningForeground, let racine = try? app.snapshot() else { return nil }
        var sortie: [Element] = []
        func parcourir(_ e: XCUIElementSnapshot, _ coupe: Bool) {
            if e.elementType == .keyboard || e.elementType == .statusBar { return }
            let v = (e.value as? String) ?? ""
            let etat = [(v == e.label || v.count > 60) ? "" : v, e.isSelected ? "choisi" : "", e.isEnabled ? "" : "éteint"].filter { !$0.isEmpty }.joined(separator: ", ")
            sortie.append(Element(type: e.elementType, texte: e.label.isEmpty ? (e.elementType == .textField ? (e.placeholderValue ?? "") : "") : e.label, etat: etat, cadre: e.frame))
            for x in e.children { parcourir(x, coupe) }
        }
        parcourir(racine, false)
        return Ecran(elements: sortie, taille: racine.frame.size)
    }

    private func attendre(_ s: TimeInterval) { RunLoop.current.run(until: Date().addingTimeInterval(s)) }

    /// L'app relancée à neuf sur un écran, `pages` balayages plus bas.
    private func ouvrir(_ nom: String, pages: Int) -> Ecran? {
        app.terminate()
        app = XCUIApplication()
        app.launchArguments = ["-demo", nom]
        lancer(app)
        attendre(2.6)
        for _ in 0..<pages { descendre() }
        return lire()
    }

    private func descendre() {
        let a = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.72)), b = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.30))
        a.press(forDuration: 0.05, thenDragTo: b, withVelocity: .default, thenHoldForDuration: 0.15)
        attendre(0.5)
    }

    private func toucher(_ e: Element) {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: e.cadre.midX, dy: e.cadre.midY)).tap()
        attendre(1.2)
    }

    private func court(_ s: String) -> String { let t = s.replacingOccurrences(of: "\n", with: " ⏎ "); return t.count > 70 ? String(t.prefix(68)) + "…" : t }

    private func dire(_ quoi: String, _ ecran: String, _ chemin: [String], _ detail: String = "") {
        print("ROBOT|\(quoi)|\(ecran)|\(chemin.map(court).joined(separator: " › "))|\(detail)")
    }

    private func difference(_ a: Ecran, _ b: Ecran) -> (plus: [String], moins: [String]) {
        let x = a.lecture, y = b.lecture
        let plus = y.filter { $0.value > (x[$0.key] ?? 0) }.keys.sorted(), moins = x.filter { $0.value > (y[$0.key] ?? 0) }.keys.sorted()
        return (plus, moins)
    }

    /// Ce qui n'appartient pas à l'app (le clavier, la poignée d'une feuille) ou se juge une fois pour toutes.
    private static let systeme: Set<String> = ["Poignée de feuille", "Clavier suivant", "Dicter", "Effacer le texte", "fermer le pop-up", "Sheet Grabber", "Next keyboard", "Dictate", "Clear text", "dismiss popup"]
    /// Le + de la barre porte le nom de ce qu'il ajoute dans l'onglet ouvert.
    private static let plus: Set<String> = ["Ajouter un repas", "Ajouter une séance", "Ajouter une mesure ou un bilan"]
    private static let onglets: Set<String> = plus.union(["Jour", "Séance", "Progrès", "Admin"])
    /// Les boutons déjà touchés, tous écrans confondus : la barre d'onglets ou « Fermer » se jugent deux fois, pas quarante.
    private var dejaVus: [String: Int] = [:]
    /// Un bouton, sans ses chiffres : les lignes d'une même liste se ressemblent.
    private func famille(_ e: Element) -> String { "\(e.type.rawValue)|" + e.texte.replacingOccurrences(of: #"\d+"#, with: "#", options: .regularExpression) }

    /// Les boutons à toucher sur ce qui se voit : loin des bords pour ce qui défile, partout pour les barres (première page).
    private func aToucher(_ e: Ecran, page: Int, vus: inout Set<String>) -> [Element] {
        let haut: CGFloat = 116, bas = e.taille.height - 116
        let barre = e.boutons.contains { Self.plus.contains($0.texte) }
        return e.boutons.filter { b in
            guard b.cadre.midX > 2, b.cadre.midX < e.taille.width - 2, b.cadre.midY > 50, b.cadre.midY < e.taille.height - 12 else { return false }
            let dansLaPage = b.cadre.midY > haut && b.cadre.midY < bas
            guard dansLaPage || page == 0 else { return false }
            // Ce qui défile sous la barre d'onglets ne se touche pas là : c'est la barre qui répond.
            if barre && b.cadre.midY >= bas && !Self.onglets.contains(b.texte) { return false }
            guard !b.etat.contains("éteint"), !Self.systeme.contains(b.texte) else { return false }
            guard vus.insert(famille(b)).inserted else { return false }
            let n = (dejaVus[famille(b)] ?? 0) + 1
            guard n <= 2 else { return false }
            dejaVus[famille(b)] = n
            return true
        }
    }

    /// Le même bouton sur l'écran rouvert : c'est là qu'il faut toucher. S'il a changé de place, l'écran bouge tout seul.
    private func retrouver(_ b: Element, _ e: Ecran, _ nom: String) -> Element? {
        let memes = e.boutons.filter { $0.cle == b.cle }
        guard let la = memes.min(by: { abs($0.cadre.midY - b.cadre.midY) < abs($1.cadre.midY - b.cadre.midY) }) else { return nil }
        if abs(la.cadre.midY - b.cadre.midY) > 6 { dire("BOUGE", nom, [b.texte], "\(Int(la.cadre.midY - b.cadre.midY)) points") }
        return la
    }

    private func planter(_ nom: String, _ chemin: [String]) {
        // Toujours en marche mais plus devant : un lien ou un réglage a ouvert une autre app.
        if app.state == .runningBackground || app.state == .runningBackgroundSuspended { dire("AUTRE APP", nom, chemin); return }
        dire("PLANTAGE", nom, chemin)
        let photo = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        photo.name = "plantage-\(nom)"
        photo.lifetime = .keepAlways
        add(photo)
        XCTFail("l'app s'est fermée : \(nom) › \(chemin.joined(separator: " › "))")
    }

    private func explorer(_ nom: String) {
        var vus: Set<String> = []
        var precedente: [String: Int]?
        for page in 0..<6 {
            guard let premier = ouvrir(nom, pages: page) else { planter(nom, ["ouverture"]); return }
            if page > 0, precedente == premier.lecture { break }   // le bas est atteint
            precedente = premier.lecture
            let boutons = aToucher(premier, page: page, vus: &vus)
            if page == 0 { dire("ECRAN", nom, [], "\(premier.boutons.count) boutons") }
            for b in boutons where min(b.cadre.width, b.cadre.height) < 28 {
                dire("PETIT", nom, [b.texte], "\(Int(b.cadre.width)) × \(Int(b.cadre.height))")
            }
            var courant = premier, neuf = true
            for b in boutons {
                if Date().timeIntervalSince(debut) > limite { dire("ARRET", nom, [b.texte], "plus de temps"); return }
                // L'écran a changé depuis : on repart à neuf.
                if !neuf {
                    guard let e = ouvrir(nom, pages: page) else { planter(nom, [b.texte, "réouverture"]); return }
                    courant = e
                }
                neuf = false
                guard let ici = retrouver(b, courant, nom) else { dire("INTROUVABLE", nom, [b.texte]); continue }
                toucher(ici)
                guard var apres = lire() else { planter(nom, [b.texte]); continue }
                var d = difference(courant, apres), rien = d.plus.isEmpty && d.moins.isEmpty
                if rien {
                    // Un lien met un moment à ouvrir une autre app.
                    attendre(2)
                    guard let encore = lire() else { planter(nom, [b.texte]); continue }
                    apres = encore
                    d = difference(courant, apres)
                    rien = d.plus.isEmpty && d.moins.isEmpty
                }
                dire(rien ? "AUCUN EFFET" : "EFFET", nom, [b.texte], rien ? "à \(Int(ici.cadre.midX)), \(Int(ici.cadre.midY)) \(ici.etat)" : detail(d))
                if rien { neuf = true; continue }
                // Un petit menu ou une question par-dessus l'écran : chacun de ses choix.
                var connus = Set(courant.boutons.map(\.cle))
                let choix = apres.boutons.filter { !connus.contains($0.cle) && !$0.etat.contains("éteint") && !Self.systeme.contains($0.texte) && $0.cadre.midY > 40 && $0.cadre.midY < apres.taille.height - 12 }
                    .filter { connus.insert($0.cle).inserted }
                guard !choix.isEmpty && choix.count <= 9 && (apres.menu || d.moins.count <= 4) else { continue }
                for (i, c) in choix.enumerated() {
                    if Date().timeIntervalSince(debut) > limite { return }
                    if i > 0 {
                        guard let e = ouvrir(nom, pages: page), let encore = retrouver(b, e, nom) else { dire("INTROUVABLE", nom, [b.texte, c.texte]); continue }
                        toucher(encore)
                    }
                    guard let menu = i == 0 ? apres : lire(), let cible = menu.boutons.first(where: { $0.cle == c.cle }) else { dire("INTROUVABLE", nom, [b.texte, c.texte]); continue }
                    toucher(cible)
                    guard let fin = lire() else { planter(nom, [b.texte, c.texte]); continue }
                    // Comparé à l'écran d'avant le menu : ce que le choix a vraiment fait.
                    let e = difference(courant, fin)
                    dire(e.plus.isEmpty && e.moins.isEmpty ? "SANS TRACE" : "EFFET", nom, [b.texte, c.texte], detail(e))
                }
            }
        }
    }

    private func detail(_ d: (plus: [String], moins: [String])) -> String {
        func liste(_ l: [String], _ signe: String) -> String { l.isEmpty ? "" : signe + "(\(l.count)) " + l.prefix(7).map(court).joined(separator: " ¦ ") }
        return [liste(d.plus, "+"), liste(d.moins, "−")].filter { !$0.isEmpty }.joined(separator: "  ")
    }

    func testChaqueBouton() {
        continueAfterFailure = true
        for nom in (ProcessInfo.processInfo.environment["ECRANS"] ?? "encours").split(separator: " ").map(String.init) {
            if Date().timeIntervalSince(debut) > limite { dire("ARRET", nom, [], "plus de temps"); continue }
            explorer(nom)
        }
    }
}
