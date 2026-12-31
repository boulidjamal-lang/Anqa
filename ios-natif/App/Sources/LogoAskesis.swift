import SwiftUI

/// Le logo d'Askēsis au style Olive (version « A ») : la forme d'origine, coins arrondis, sans fondu, à l'encre. Dessiné en
/// vecteur : net à toutes les tailles, clair et sombre.
struct LogoAskesis: View {
    var couleur: Color = Theme.encre

    var body: some View {
        FormeLogo()
            .fill(couleur)
            .aspectRatio(FormeLogo.largeur / FormeLogo.hauteur, contentMode: .fit)
            .accessibilityHidden(true)
    }
}

/// La forme du logo : deux ailes en V au-dessus d'une tige, dans un cadre de 100 × 126, coins arrondis par un trait de 5
/// (à l'échelle du logo) fondu dans la forme.
struct FormeLogo: Shape {
    static let marge: CGFloat = 2.5
    static let largeur: CGFloat = 100 + 2 * marge
    static let hauteur: CGFloat = 126 + 2 * marge

    func path(in rect: CGRect) -> Path {
        let k = min(rect.width / Self.largeur, rect.height / Self.hauteur)
        let ox = rect.midX - Self.largeur * k / 2 + Self.marge * k
        let oy = rect.midY - Self.hauteur * k / 2 + Self.marge * k
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * k, y: oy + y * k) }
        var chemin = Path()
        chemin.move(to: p(0, 0))
        for (x, y) in [(42, 0), (50, 21), (58, 0), (100, 0), (100, 7.5), (61, 23), (61, 126), (39, 126), (39, 23), (0, 7.5)] as [(CGFloat, CGFloat)] {
            chemin.addLine(to: p(x, y))
        }
        chemin.closeSubpath()
        return chemin.union(chemin.strokedPath(StrokeStyle(lineWidth: 2 * Self.marge * k, lineJoin: .round)))
    }
}
