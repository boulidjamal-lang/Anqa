import SwiftUI
import AskesisCoeur

/// Une explication d'Hector, au moment du geste : une bulle qui pointe vers l'élément dessous, montrée une seule fois. Rien ne
/// s'assombrit, rien ne bloque : on continue d'utiliser l'écran.
struct BulleHector: View {
    let astuce: Astuce
    @Environment(Application.self) private var application

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            Olive(humeur: .joyeuse, taille: 52, immobile: true).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(astuce.titre).font(.system(size: 17, weight: .black, design: .rounded)).foregroundStyle(Theme.encre)
                Text(astuce.texte).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.encre).fixedSize(horizontal: false, vertical: true)
                Button {
                    withAnimation(.snappy) { application.noterAstuce(astuce) }
                } label: {
                    Text("Compris")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.surAccent)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 34)
                        .background(Theme.accent, in: Capsule())
                        .toucherLarge(6)
                }
                .buttonStyle(.plain)
                .padding(.top, 7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.encre.opacity(0.1), lineWidth: 1) }
        .overlay(alignment: .bottom) {
            PointeAstuce(ferme: true).fill(Theme.carte).frame(width: 20, height: 10).offset(y: 9).accessibilityHidden(true)
        }
        .shadow(color: .black.opacity(0.2), radius: 16, y: 6)
        .padding(.bottom, 10)
    }
}

/// La pointe d'une astuce : un triangle tourné vers le bas (fermé pour le fond, ouvert pour le trait des deux côtés).
struct PointeAstuce: Shape {
    let ferme: Bool

    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        if ferme { p.closeSubpath() }
        return p
    }
}

/// La bulle dans une pile, juste avant l'élément `id` ; rien si ce n'est pas elle, ou si elle a déjà été lue.
struct EmplacementAstuce: View {
    let affichee: AstuceAffichee?
    let id: String

    var body: some View {
        if let a = affichee, a.astuce.id == id {
            BulleHector(astuce: a.astuce).fixedSize(horizontal: false, vertical: true).transition(.opacity.combined(with: .offset(y: 6)))
        }
    }
}
