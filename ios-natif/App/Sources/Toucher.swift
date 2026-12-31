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

/// Un doigt qui glisse n'appuie sur rien. iOS annule l'appui quand la page défile ; parti de côté, rien ne l'annulait, et un bouton
/// large sous le doigt répondait au lâcher. Cet observateur, posé sur la fenêtre, regarde seulement : il ne prend, ne retarde et
/// n'empêche aucun toucher.
final class Doigt: UIGestureRecognizer, UIGestureRecognizerDelegate {
    /// Le doigt s'est écarté de là où il s'est posé. Vrai jusqu'au lâcher, le temps que le bouton dessous réponde.
    private(set) static var aGlisse = false
    /// Au-delà, ce n'est plus un appui qui tremble.
    private static let ecart = 24.0
    private weak var premier: UITouch?
    private var depart = CGPoint.zero

    override init(target: Any?, action: Selector?) {
        super.init(target: target, action: action)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    override func canPrevent(_ autre: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by autre: UIGestureRecognizer) -> Bool { false }
    func gestureRecognizer(_ geste: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith autre: UIGestureRecognizer) -> Bool { true }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        // Un deuxième doigt pendant que le premier est là ne change rien.
        if let premier, premier.phase != .ended && premier.phase != .cancelled { return }
        premier = touches.first
        depart = premier?.location(in: nil) ?? .zero
        Self.aGlisse = false
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesMoved(touches, with: event)
        guard !Self.aGlisse, let premier, touches.contains(premier) else { return }
        let ici = premier.location(in: nil)
        if hypot(ici.x - depart.x, ici.y - depart.y) > Self.ecart { Self.aGlisse = true }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesEnded(touches, with: event)
        finir(event)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesCancelled(touches, with: event)
        finir(event)
    }

    /// Plus aucun doigt : le bouton a fini de répondre un instant après (VoiceOver appuie sans toucher l'écran).
    private func finir(_ event: UIEvent) {
        guard (event.allTouches ?? []).allSatisfy({ $0.phase == .ended || $0.phase == .cancelled }) else { return }
        state = .failed
        premier = nil
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            if self?.premier == nil { Self.aGlisse = false }
        }
    }

    /// Le pose sur la fenêtre de l'app (les feuilles s'y ouvrent aussi).
    struct Pose: UIViewRepresentable {
        func makeUIView(context: Context) -> Vue { Vue() }
        func updateUIView(_ vue: Vue, context: Context) {}

        final class Vue: UIView {
            private let doigt = Doigt(target: nil, action: nil)

            override func didMoveToWindow() {
                super.didMoveToWindow()
                isUserInteractionEnabled = false
                doigt.view?.removeGestureRecognizer(doigt)
                window?.addGestureRecognizer(doigt)
            }
        }
    }
}

/// Le style `.plain`, mais un doigt qui a glissé n'appuie pas : pour les grands boutons, où l'on pose le doigt en glissant.
struct StylePose: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role) {
            if !Doigt.aGlisse { configuration.trigger() }
        } label: {
            configuration.label
        }
        .buttonStyle(.plain)
    }
}

extension PrimitiveButtonStyle where Self == StylePose {
    static var pose: StylePose { StylePose() }
}

extension View {
    /// Un simple toucher sur une carte entière ; un doigt qui glisse dessus n'ouvre rien.
    func auToucher(_ action: @escaping () -> Void) -> some View {
        onTapGesture { if !Doigt.aGlisse { action() } }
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
