import SwiftUI
import UIKit

// Une feuille où l'on a tapé quelque chose ne se ferme plus d'un glissement du doigt : elle demande d'abord. Rien de tapé : elle
// glisse et se ferme comme avant.

extension View {
    /// Garde une feuille ouverte tant que `modifiee` est vrai : glissée vers le bas, ou « Annuler » (`BoutonAnnuler`), elle demande.
    /// `quitter` : ce que fait « Abandonner » (sinon, la feuille ou la page se ferme).
    func gardeLaSaisie(_ modifiee: Bool, question: String = "Abandonner ta saisie ?", detail: String = "Ce que tu as tapé ne sera pas gardé.", abandonner: String = "Abandonner",
                       quitter: (() -> Void)? = nil) -> some View {
        modifier(GardeSaisie(modifiee: modifiee, question: question, detail: detail, abandonner: abandonner, quitter: quitter))
    }
}

/// « Annuler » d'une feuille gardée par `gardeLaSaisie` : ferme tout de suite si rien n'a été tapé, demande sinon.
struct BoutonAnnuler: View {
    var titre = "Annuler"
    @Environment(\.annulerSaisie) private var annuler
    @Environment(\.dismiss) private var fermer

    var body: some View {
        Button(titre) { if let annuler { annuler() } else { fermer() } }
    }
}

private struct CleAnnulerSaisie: EnvironmentKey {
    nonisolated(unsafe) static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    var annulerSaisie: (() -> Void)? {
        get { self[CleAnnulerSaisie.self] }
        set { self[CleAnnulerSaisie.self] = newValue }
    }
}

private struct GardeSaisie: ViewModifier {
    let modifiee: Bool
    let question: String
    let detail: String
    let abandonner: String
    let quitter: (() -> Void)?
    @Environment(\.dismiss) private var fermer
    @State private var demande = false

    func body(content: Content) -> some View {
        content
            .environment(\.annulerSaisie) { if modifiee { demande = true } else { partir() } }
            .interactiveDismissDisabled(modifiee)
            .background { SurveilleGlissement(actif: modifiee) { demande = true }.allowsHitTesting(false).accessibilityHidden(true) }
            .alert(question, isPresented: $demande) {
                Button(abandonner, role: .destructive) { partir() }
                Button("Continuer", role: .cancel) {}
            } message: {
                Text(detail)
            }
    }

    private func partir() { if let quitter { quitter() } else { fermer() } }
}

/// Dit quand on a voulu fermer d'un glissement la feuille où il se trouve. SwiftUI sait l'empêcher, pas le dire : sans réponse, la
/// feuille semblait bloquée. iOS prévient le délégué de la présentation ; celui de SwiftUI reste derrière et reçoit tout le reste.
private struct SurveilleGlissement: UIViewControllerRepresentable {
    let actif: Bool
    let tente: () -> Void

    func makeUIViewController(context: Context) -> Sentinelle { Sentinelle() }

    func updateUIViewController(_ sentinelle: Sentinelle, context: Context) {
        sentinelle.tente = tente
        sentinelle.actif = actif
    }

    final class Sentinelle: UIViewController {
        var tente: () -> Void = {}
        var actif = false { didSet { poser() } }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            poser()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            // La page poussée dans la feuille s'en va (« Ajouter à la main ») : la feuille se ferme de nouveau en glissant.
            if let feuille, feuille.isModalInPresentation, actif { feuille.isModalInPresentation = false }
        }

        /// Le contrôleur de la feuille : le plus haut de sa famille, s'il est présenté.
        private var feuille: UIViewController? {
            var haut: UIViewController = self
            while let parent = haut.parent { haut = parent }
            return haut.presentingViewController == nil ? nil : haut
        }

        private func poser() {
            guard viewIfLoaded?.window != nil, let feuille, let presentation = feuille.presentationController else { return }
            if feuille.isModalInPresentation != actif { feuille.isModalInPresentation = actif }
            if let relais = presentation.delegate as? Relais {
                relais.tente = { [weak self] in self?.tente() }
            } else if actif {
                let relais = Relais(origine: presentation.delegate) { [weak self] in self?.tente() }
                // Gardé aussi longtemps que la présentation : le délégué n'y est tenu que faiblement.
                objc_setAssociatedObject(presentation, &Relais.cle, relais, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
                presentation.delegate = relais
            }
        }
    }

    final class Relais: NSObject, UISheetPresentationControllerDelegate {
        nonisolated(unsafe) static var cle = 0
        private weak var origine: UIAdaptivePresentationControllerDelegate?
        var tente: () -> Void

        init(origine: UIAdaptivePresentationControllerDelegate?, tente: @escaping () -> Void) {
            self.origine = origine
            self.tente = tente
        }

        func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
            tente()
            origine?.presentationControllerDidAttemptToDismiss?(presentationController)
        }

        override func responds(to aSelector: Selector!) -> Bool { super.responds(to: aSelector) || origine?.responds(to: aSelector) == true }

        override func forwardingTarget(for aSelector: Selector!) -> Any? {
            origine?.responds(to: aSelector) == true ? origine : super.forwardingTarget(for: aSelector)
        }
    }
}
