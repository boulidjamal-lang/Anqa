import SwiftUI
import UIKit
import AskesisCoeur

/// Un exercice dans la liste compacte qui s'affiche pendant qu'on en déplace un.
struct LigneADeplacer: Identifiable, Equatable {
    let id: Int
    let exerciceId: String?
    let groupe: String
    let nom: String
    let detail: String
}

/// Déplacer un exercice comme dans l'appli web (séance en cours, éditeur de programme) : un appui long sur son en-tête, la
/// liste se réduit aux noms, il suit le doigt, les autres s'écartent ; on lâche pour le poser. Les calculs (la place où il
/// tombe, le défilement au bord de l'écran) sont dans `Reordonnancement`.
@MainActor
@Observable
final class Reordre {
    private(set) var actif = false
    private(set) var etat: Reordonnancement?
    private(set) var lignes: [LigneADeplacer] = []
    /// La partie de l'écran où la liste se voit (`VoileDeplacement` la donne).
    @ObservationIgnored var zone: ClosedRange<Double> = 100...700
    @ObservationIgnored private var fini = Date.distantPast
    @ObservationIgnored private var boucle: Task<Void, Never>?

    /// Le doigt qui se lève après un appui long n'est pas un toucher : rien ne se déplie, rien ne s'ouvre.
    var occupe: Bool { actif || Date().timeIntervalSince(fini) < 0.2 }

    func prendre(_ id: Int, parmi lignes: [LigneADeplacer], y: Double) {
        guard let origine = lignes.firstIndex(where: { $0.id == id }),
              let depart = Reordonnancement(nombre: lignes.count, origine: origine, doigt: y, zone: zone) else { return }
        self.lignes = lignes
        etat = depart
        withAnimation(.easeOut(duration: 0.15)) { actif = true }
        boucle?.cancel()
        boucle = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                guard let self, self.actif, var suite = self.etat else { return }
                suite.defiler(secondes: 0.016)
                if suite != self.etat { self.etat = suite }
            }
        }
    }

    func suivre(_ y: Double) { if actif { etat?.suivre(y) } }

    /// L'en-tête d'un exercice quitte l'écran : si c'était celui qu'on tient (séance finie ailleurs), le déplacement s'arrête.
    func perdre(_ id: Int) {
        if actif, let e = etat, lignes.indices.contains(e.origine), lignes[e.origine].id == id { _ = lacher(poser: false) }
    }

    /// Le doigt se lève (`poser`) ou le geste est interrompu. Rend l'exercice et de combien de places il bouge.
    func lacher(poser: Bool) -> (id: Int, delta: Int)? {
        guard actif, let e = etat else { return nil }
        boucle?.cancel()
        fini = Date()
        withAnimation(.easeOut(duration: 0.2)) { actif = false }
        guard poser, e.cible != e.origine, lignes.indices.contains(e.origine) else { return nil }
        return (lignes[e.origine].id, e.cible - e.origine)
    }
}

/// L'appui long d'UIKit : contrairement à celui de SwiftUI, il laisse la page défiler tant qu'il n'a pas pris.
@available(iOS 18.0, *)
private struct AppuiLong: UIGestureRecognizerRepresentable {
    let debut: (Double) -> Void
    let suite: (Double) -> Void
    let fin: (Bool) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let geste = UILongPressGestureRecognizer()
        geste.minimumPressDuration = 0.4
        geste.allowableMovement = 10
        return geste
    }

    func handleUIGestureRecognizerAction(_ geste: UILongPressGestureRecognizer, context: Context) {
        let y = Double(context.converter.location(in: .global).y)
        switch geste.state {
        case .began: debut(y)
        case .changed: suite(y)
        case .ended: fin(true)
        case .cancelled, .failed: fin(false)
        default: break
        }
    }
}

extension View {
    /// La zone par laquelle un exercice se prend (iOS 18 ; avant, le menu « … » garde « Monter » et « Descendre »).
    @ViewBuilder
    func deplacable(_ reordre: Reordre, id: Int, lignes: @escaping () -> [LigneADeplacer], poser: @escaping (Int, Int) -> Void) -> some View {
        if #available(iOS 18.0, *) {
            contentShape(Rectangle())
                .gesture(AppuiLong { y in
                    reordre.prendre(id, parmi: lignes(), y: y)
                } suite: { y in
                    reordre.suivre(y)
                } fin: { pose in
                    if let d = reordre.lacher(poser: pose) { poser(d.id, d.delta) }
                })
                .onDisappear { reordre.perdre(id) }
        } else {
            self
        }
    }
}

/// La liste compacte, posée sur l'écran le temps du déplacement. Elle ne prend aucun toucher : le doigt est tenu par l'en-tête.
struct VoileDeplacement: View {
    let reordre: Reordre

    var body: some View {
        GeometryReader { geometrie in
            let cadre = geometrie.frame(in: .global)
            ZStack(alignment: .top) {
                if reordre.actif, let e = reordre.etat {
                    Theme.fond.ignoresSafeArea()
                    ForEach(Array(reordre.lignes.enumerated()), id: \.element.id) { k, ligne in
                        LigneCompacte(ligne: ligne, tenue: k == e.origine)
                            .frame(height: e.hauteur)
                            .padding(.horizontal, 16)
                            .offset(y: e.decalage(k))
                            .animation(k == e.origine ? nil : .snappy(duration: 0.22), value: e.decalage(k))
                            .offset(y: e.haut + Double(k) * e.pas - Double(cadre.minY))
                            .zIndex(k == e.origine ? 1 : 0)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .onAppear { noter(cadre) }
            .onChange(of: cadre) { _, nouveau in noter(nouveau) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .sensoryFeedback(.impact(weight: .medium), trigger: reordre.actif) { _, actif in actif }
        .sensoryFeedback(.selection, trigger: reordre.etat?.cible)
    }

    private func noter(_ cadre: CGRect) {
        guard cadre.height > 0 else { return }
        reordre.zone = Double(cadre.minY)...Double(cadre.maxY)
    }
}

private struct LigneCompacte: View {
    let ligne: LigneADeplacer
    let tenue: Bool

    var body: some View {
        HStack(spacing: 12) {
            VignetteExercice(exerciceId: ligne.exerciceId, groupe: ligne.groupe, taille: 40)
            VStack(alignment: .leading, spacing: 1) {
                Text(ligne.nom).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.encre).lineLimit(1)
                Text(ligne.detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Image(systemName: "line.3.horizontal").foregroundStyle(tenue ? Theme.accent : Theme.gris)
        }
        .padding(.horizontal, 12)
        .frame(maxHeight: .infinity)
        .carteOlive(18)
        .overlay {
            if tenue { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Theme.accent, lineWidth: 2) }
        }
        .scaleEffect(tenue ? 1.03 : 1)
        .shadow(color: Color.black.opacity(tenue ? 0.25 : 0), radius: 12, y: 6)
    }
}

/// Un bloc qui s'en va (ou arrive) s'efface sur place, et ne prend plus les touchers pendant qu'il s'efface.
struct Effacement: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .scaleEffect(phase.isIdentity ? 1 : 0.96)
            .allowsHitTesting(phase.isIdentity)
    }
}
