import XCTest

/// Le robot : il ouvre chaque écran de démonstration, touche chaque bouton visible — et, quand un petit menu ou une question
/// s'ouvre, chacun de ses choix — et écrit ce que l'écran a gagné et perdu. Il ne juge pas les effets (« EFFET », « AUCUN
/// EFFET », à relire), signale les boutons trop petits pour le doigt (« PETIT ») ; il n'échoue que si l'app se ferme toute seule.
/// Les écrans : la variable ECRANS, noms séparés par des espaces.
final class RobotBoutonsTests: XCTestCase {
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
        app.launch()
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
        attendre(0.9)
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

    /// Les boutons à toucher sur ce qui se voit : loin des bords pour ce qui défile, partout pour les barres (première page).
    private func aToucher(_ e: Ecran, page: Int, vus: inout [String: Int]) -> [Element] {
        let haut: CGFloat = 116, bas = e.taille.height - 116
        return e.boutons.filter { b in
            guard b.cadre.midX > 2, b.cadre.midX < e.taille.width - 2, b.cadre.midY > 50, b.cadre.midY < e.taille.height - 12 else { return false }
            let dansLaPage = b.cadre.midY > haut && b.cadre.midY < bas
            guard dansLaPage || page == 0 else { return false }
            guard !b.etat.contains("éteint") else { return false }
            let n = (vus[b.cle] ?? 0) + 1
            // Le même libellé répété (chaque ligne d'une liste) : deux suffisent.
            guard n <= 2 else { return false }
            vus[b.cle] = n
            return true
        }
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
        var vus: [String: Int] = [:]
        for page in 0..<6 {
            guard var courant = ouvrir(nom, pages: page) else { planter(nom, ["ouverture"]); return }
            if page > 0, let avant = precedente, avant == courant.lecture { break }   // le bas est atteint
            precedente = courant.lecture
            let boutons = aToucher(courant, page: page, vus: &vus)
            if page == 0 { dire("ECRAN", nom, [], "\(courant.boutons.count) boutons") }
            for b in boutons where min(b.cadre.width, b.cadre.height) < 28 {
                dire("PETIT", nom, [b.texte], "\(Int(b.cadre.width)) × \(Int(b.cadre.height))")
            }
            for b in boutons {
                if Date().timeIntervalSince(debut) > limite { dire("ARRET", nom, [b.texte], "plus de temps"); return }
                // L'écran a changé depuis : on repart à neuf.
                if courant.lecture != precedente { 
                    guard let neuf = ouvrir(nom, pages: page) else { planter(nom, [b.texte, "réouverture"]); return }
                    courant = neuf
                }
                toucher(b)
                guard let apres = lire() else { planter(nom, [b.texte]); courant = ouvrir(nom, pages: page) ?? courant; continue }
                let d = difference(courant, apres)
                dire(d.plus.isEmpty && d.moins.isEmpty ? "AUCUN EFFET" : "EFFET", nom, [b.texte], detail(d))
                // Un petit menu, une question : chacun de ses choix.
                var connus = Set(courant.boutons.map(\.cle))
                let choix = apres.boutons.filter { !connus.contains($0.cle) && !$0.etat.contains("éteint") && $0.cadre.midY > 40 && $0.cadre.midY < apres.taille.height - 12 }
                    .filter { connus.insert($0.cle).inserted }
                if !choix.isEmpty && choix.count <= 9 {
                    for (i, c) in choix.enumerated() {
                        if Date().timeIntervalSince(debut) > limite { return }
                        if i > 0 {
                            guard ouvrir(nom, pages: page) != nil else { planter(nom, [b.texte, c.texte, "réouverture"]); return }
                            toucher(b)
                        }
                        guard let menu = i == 0 ? apres : lire(), let cible = menu.boutons.first(where: { $0.cle == c.cle }) else { dire("INTROUVABLE", nom, [b.texte, c.texte]); continue }
                        toucher(cible)
                        guard let fin = lire() else { planter(nom, [b.texte, c.texte]); continue }
                        // Comparé à l'écran d'avant le menu : ce que le choix a vraiment fait.
                        let e = difference(courant, fin), rien = e.plus.isEmpty && e.moins.isEmpty
                        dire(rien ? "SANS TRACE" : "EFFET", nom, [b.texte, c.texte], detail(e))
                    }
                    guard let neuf = ouvrir(nom, pages: page) else { planter(nom, ["réouverture"]); return }
                    courant = neuf
                } else {
                    courant = apres
                }
            }
        }
    }
    private var precedente: [String: Int]?

    private func detail(_ d: (plus: [String], moins: [String])) -> String {
        func liste(_ l: [String], _ signe: String) -> String { l.isEmpty ? "" : signe + "(\(l.count)) " + l.prefix(7).map(court).joined(separator: " ¦ ") }
        return [liste(d.plus, "+"), liste(d.moins, "−")].filter { !$0.isEmpty }.joined(separator: "  ")
    }

    func testChaqueBouton() {
        continueAfterFailure = true
        for nom in (ProcessInfo.processInfo.environment["ECRANS"] ?? "encours").split(separator: " ").map(String.init) {
            precedente = nil
            if Date().timeIntervalSince(debut) > limite { dire("ARRET", nom, [], "plus de temps"); continue }
            explorer(nom)
        }
    }
}
