import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Le doigt sur l'en-tête d'un exercice : levé vite, c'est un toucher ; tenu presque sans bouger, l'exercice se prend et suit ;
/// parti ailleurs avant, la page défile. Un seul geste pour les trois : un bouton posé là gardait le doigt pour lui, et
/// l'appui long ne venait jamais.
final class ToucherOuTenir: UIGestureRecognizer {
    /// Le geste qui vient de finir était un simple toucher.
    private(set) var touche = false
    private weak var doigt: UITouch?
    private var depart = CGPoint.zero
    /// Où est le doigt, dans la fenêtre.
    private var ici = CGPoint.zero
    private var attente: Task<Void, Never>?

    /// Le temps à tenir avant que l'exercice se prenne, et ce que le doigt peut trembler d'ici là.
    private let duree = Duration.milliseconds(400), tremblement = 10.0

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        guard state == .possible else {
            // Déjà pris : un deuxième doigt ne change rien.
            for t in touches { ignore(t, for: event) }
            return
        }
        guard doigt == nil, touches.count == 1, let t = touches.first else {
            state = .failed
            return
        }
        doigt = t
        touche = false
        depart = t.location(in: nil)
        ici = depart
        attente?.cancel()
        attente = Task { @MainActor [weak self, duree] in
            try? await Task.sleep(for: duree)
            guard !Task.isCancelled, let self, self.state == .possible, self.doigt != nil else { return }
            self.state = .began
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesMoved(touches, with: event)
        guard let doigt, touches.contains(doigt) else { return }
        ici = doigt.location(in: nil)
        switch state {
        case .possible: if hypot(ici.x - depart.x, ici.y - depart.y) > tremblement { state = .failed }
        case .began, .changed: state = .changed
        default: break
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesEnded(touches, with: event)
        guard let doigt, touches.contains(doigt) else { return }
        ici = doigt.location(in: nil)
        touche = state == .possible
        state = .ended
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesCancelled(touches, with: event)
        state = state == .possible ? .failed : .cancelled
    }

    override func reset() {
        super.reset()
        attente?.cancel()
        attente = nil
        doigt = nil
    }

    override func location(in vue: UIView?) -> CGPoint {
        guard let vue else { return ici }
        return vue.convert(ici, from: nil)
    }
}

/// `ToucherOuTenir` dans SwiftUI (iOS 18).
@available(iOS 18.0, *)
struct GestePrise: UIGestureRecognizerRepresentable {
    let toucher: ((CGPoint) -> Void)?
    let debut: (Double) -> Void
    let suite: (Double) -> Void
    let fin: (Bool) -> Void

    func makeUIGestureRecognizer(context: Context) -> ToucherOuTenir { ToucherOuTenir() }

    func handleUIGestureRecognizerAction(_ geste: ToucherOuTenir, context: Context) {
        let y = Double(context.converter.location(in: .global).y)
        switch geste.state {
        case .began: debut(y)
        case .changed: suite(y)
        case .ended:
            if geste.touche { toucher?(context.converter.location(in: .local)) } else { fin(true) }
        case .cancelled, .failed: fin(false)
        default: break
        }
    }
}

/// Un glissement de côté qui laisse la page défiler : parti de haut en bas, il n'est pas pour lui.
@available(iOS 18.0, *)
private struct GesteDeCote: UIGestureRecognizerRepresentable {
    let bouge: (CGFloat, CGFloat) -> Void
    let fin: (CGFloat) -> Void

    final class Arbitre: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ geste: UIGestureRecognizer) -> Bool {
            guard let g = geste as? UIPanGestureRecognizer else { return true }
            let v = g.velocity(in: g.view)
            return abs(v.x) > abs(v.y)
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Arbitre { Arbitre() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let geste = UIPanGestureRecognizer()
        geste.maximumNumberOfTouches = 1
        geste.delegate = context.coordinator
        return geste
    }

    func handleUIGestureRecognizerAction(_ geste: UIPanGestureRecognizer, context: Context) {
        switch geste.state {
        case .began, .changed: bouge(context.converter.location(in: .local).x, geste.translation(in: geste.view).x)
        case .ended: fin(geste.velocity(in: geste.view).x)
        case .cancelled, .failed: fin(0)
        default: break
        }
    }
}

extension View {
    /// Suit un glissement de côté (`bouge` : où est le doigt, de combien il a bougé ; `fin` : sa vitesse au lâcher) sans jamais
    /// bloquer le défilement de la page.
    @ViewBuilder
    func glisserDeCote(_ bouge: @escaping (CGFloat, CGFloat) -> Void, fin: @escaping (CGFloat) -> Void = { _ in }) -> some View {
        if #available(iOS 18.0, *) {
            gesture(GesteDeCote(bouge: bouge, fin: fin))
        } else {
            simultaneousGesture(DragGesture(minimumDistance: 14)
                .onChanged { v in if abs(v.translation.width) > abs(v.translation.height) { bouge(v.location.x, v.translation.width) } }
                .onEnded { fin(abs($0.translation.width) > abs($0.translation.height) ? $0.velocity.width : 0) })
        }
    }
}
