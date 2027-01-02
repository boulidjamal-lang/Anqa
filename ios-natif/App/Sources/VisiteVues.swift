import SwiftUI
import AskesisCoeur

/// La visite guidée en cours : l'étape, et la place du vrai élément dont elle parle.
///
/// L'écran dit lui-même où est chaque élément (`.visite("anneaux")`), et le redit quand il bouge. Le cadre de lumière est donc toujours
/// autour de ce qu'explique la bulle ; un élément qui n'est pas à l'écran fait sauter son étape.
@MainActor
@Observable
final class GuideVisite {
    static let partage = GuideVisite()

    private(set) var ecran: String?
    private(set) var etapes: [Visite.Etape] = []
    private(set) var rang = 0
    /// Autour de l'élément de l'étape, dans les coordonnées de l'écran ; `nil` : on y va.
    private(set) var cadre: CGRect?
    @ObservationIgnored private var cadres: [String: CGRect] = [:]
    @ObservationIgnored private var defiler: (String) -> Void = { _ in }
    @ObservationIgnored private var fini: () -> Void = {}
    @ObservationIgnored private var trajet: Task<Void, Never>?
    /// Au moins une étape a été vue.
    @ObservationIgnored private var montree = false

    var etape: Visite.Etape? { ecran != nil && etapes.indices.contains(rang) ? etapes[rang] : nil }

    /// La place d'un élément (`nil` : il quitte l'écran).
    func noter(_ id: String, _ place: CGRect?) {
        cadres[id] = place
        if cadre != nil, let place, etape?.id == id { cadre = place }
    }

    /// `defiler` : amène un élément à l'écran. `fini` : la visite est vue, ou passée.
    func commencer(_ ecran: String, _ etapes: [Visite.Etape], defiler: @escaping (String) -> Void = { _ in }, fini: @escaping () -> Void) {
        guard self.ecran == nil, !etapes.isEmpty else { return }
        (self.ecran, self.etapes, self.defiler, self.fini, montree) = (ecran, etapes, defiler, fini, false)
        aller(0)
    }

    func suivante() { aller(rang + 1) }

    func terminer() {
        trajet?.cancel()
        let fin = fini
        withAnimation(.easeOut(duration: 0.25)) { ecran = nil; cadre = nil; etapes = []; rang = 0 }
        fin()
    }

    /// L'écran s'en va (fermé, autre onglet) : la visite s'arrête sans être comptée comme vue.
    func quitter(_ ecran: String) {
        guard self.ecran == ecran else { return }
        trajet?.cancel()
        self.ecran = nil
        cadre = nil
        etapes = []
        rang = 0
    }

    private func aller(_ voulu: Int) {
        trajet?.cancel()
        trajet = Task {
            for k in voulu..<max(voulu, etapes.count) {
                let id = etapes[k].id
                defiler(id)
                // Le temps que l'élément arrive et s'arrête de bouger.
                var avant: CGRect?
                for _ in 0..<14 {
                    try? await Task.sleep(for: .milliseconds(90))
                    if Task.isCancelled { return }
                    let la = cadres[id]
                    if let la, la == avant, visible(la) {
                        withAnimation(.snappy(duration: 0.32)) { rang = k; cadre = la }
                        montree = true
                        return
                    }
                    avant = la
                }
            }
            // Aucun de ses éléments à l'écran : elle attendra une autre fois.
            if montree { terminer() } else if let e = ecran { quitter(e) }
        }
    }

    private func visible(_ r: CGRect) -> Bool {
        let e = UIScreen.main.bounds, vu = r.intersection(e)
        return !vu.isNull && r.width > 8 && r.height > 8 && vu.height >= min(r.height, 60) * 0.9 && vu.width >= 30
    }

    /// Rien par-dessus les onglets : une feuille ouverte, une alerte, le questionnaire.
    static var ecranLibre: Bool {
        let fenetre = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        return fenetre?.rootViewController?.presentedViewController == nil && !Demarrage.partage.ouverture
    }
}

extension View {
    /// Cet élément peut être montré par la visite guidée, sous ce nom. Un seul élément : plusieurs lignes se mettent d'abord dans une pile,
    /// sinon elles se posent l'une sur l'autre.
    func visite(_ id: String) -> some View { modifier(ElementDeVisite(id: id)) }
}

extension View {
    /// La visite de cet écran part toute seule la première fois, quand il est prêt et que rien n'est posé par-dessus.
    func visiteGuidee(_ ecran: String, prete: Bool, onglet: Bool = false, defiler: @escaping (String) -> Void = { _ in }, fini: @escaping () -> Void = {},
                      etapes: @escaping () -> [Visite.Etape]) -> some View {
        modifier(DepartDeVisite(ecran: ecran, prete: prete, onglet: onglet, defiler: defiler, fini: fini, etapes: etapes))
    }
}

private struct DepartDeVisite: ViewModifier {
    let ecran: String
    let prete: Bool
    let onglet: Bool
    let defiler: (String) -> Void
    let fini: () -> Void
    let etapes: () -> [Visite.Etape]
    @Environment(Application.self) private var application

    func body(content: Content) -> some View {
        let depart = prete && application.visiteAFaire(ecran)
        content
            .task(id: depart) {
                guard depart else { return }
                try? await Task.sleep(for: .milliseconds(700))
                while onglet && !GuideVisite.ecranLibre && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(400)) }
                guard !Task.isCancelled else { return }
                GuideVisite.partage.commencer(ecran, etapes(), defiler: defiler) {
                    application.finirVisite(ecran)
                    fini()
                }
            }
            .onChange(of: prete) { _, oui in if !oui { GuideVisite.partage.quitter(ecran) } }
            .onDisappear { GuideVisite.partage.quitter(ecran) }
    }
}

private struct ElementDeVisite: ViewModifier {
    let id: String
    @State private var place = CGRect.zero

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                place = $0
                GuideVisite.partage.noter(id, $0)
            }
            .onAppear { if place != .zero { GuideVisite.partage.noter(id, place) } }
            .onDisappear { GuideVisite.partage.noter(id, nil) }
    }
}

/// Le voile de la visite, posé par-dessus un écran entier : sombre partout, sauf l'élément expliqué.
struct VoileVisite: View {
    /// Les visites de cet écran-là : une feuille a son propre voile.
    let ecrans: Set<String>
    @State private var hauteurBulle: CGFloat = 190

    var body: some View {
        let guide = GuideVisite.partage
        ZStack {
            if let e = guide.ecran, ecrans.contains(e), let etape = guide.etape, let cadre = guide.cadre {
                GeometryReader { g in
                    let ici = g.frame(in: .global).origin
                    // De l'air autour ; un bouton rond, lui, a ses voisins tout près.
                    let air = cadre.width < 80 ? CGSize(width: 5, height: 5) : CGSize(width: 10, height: 7)
                    let trou = cadre.offsetBy(dx: -ici.x, dy: -ici.y).insetBy(dx: -air.width, dy: -air.height)
                        .intersection(CGRect(x: 4, y: 4, width: g.size.width - 8, height: g.size.height - 8))
                    let dessous = trou.maxY + 16 + hauteurBulle < g.size.height - 24
                    let dessus = trou.minY - 14 - hauteurBulle >= 50
                    // Un élément plus grand que la place qui reste : la bulle se pose au bas de l'écran, par-dessus sa fin.
                    let y = dessous ? trou.maxY + 14 : dessus ? trou.minY - 14 - hauteurBulle : g.size.height - hauteurBulle - 40
                    Percee(trou: trou).fill(.black.opacity(0.68), style: FillStyle(eoFill: true))
                        .contentShape(Rectangle())
                        .accessibilityHidden(true)
                    RoundedRectangle(cornerRadius: Percee.rayon(trou), style: .continuous)
                        .strokeBorder(Theme.corail, lineWidth: 3)
                        .frame(width: trou.width, height: trou.height)
                        #if DEBUG
                        // Lu par `testLaVisiteMontreLeBonElement`.
                        .accessibilityElement()
                        .accessibilityIdentifier("visite-cadre")
                        #endif
                        .offset(x: trou.minX, y: trou.minY)
                        .allowsHitTesting(false)
                    bulle(etape, guide, pointe: dessous || dessus ? trou.midX - 14 : nil, enHaut: dessous)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { hauteurBulle = $0 }
                        .padding(.horizontal, 14)
                        .offset(y: y)
                }
                .ignoresSafeArea()
                .transition(.opacity)
            }
        }
    }

    private func bulle(_ etape: Visite.Etape, _ guide: GuideVisite, pointe: CGFloat?, enHaut: Bool) -> some View {
        let derniere = guide.rang == guide.etapes.count - 1
        return HStack(alignment: .top, spacing: 11) {
            Olive(humeur: .joyeuse, taille: 56, immobile: true).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(etape.titre).font(.system(size: 19, weight: .black, design: .rounded)).foregroundStyle(Theme.encre)
                    .accessibilityIdentifier("visite-titre")
                Text(etape.texte).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Theme.encre)
                HStack(spacing: 14) {
                    Text("\(guide.rang + 1) sur \(guide.etapes.count)").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.gris)
                    Spacer(minLength: 0)
                    if !derniere {
                        Button { guide.terminer() } label: { Text("Passer").font(.system(size: 15, weight: .heavy, design: .rounded)).foregroundStyle(Theme.accent).toucherLarge(8) }
                            .buttonStyle(.plain)
                    }
                    Button { guide.suivante() } label: { Text(derniere ? "Compris" : "Suivant") }.buttonStyle(BoutonOlivePetit())
                }
                .padding(.top, 6)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(15)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.encre.opacity(0.1), lineWidth: 1) }
        .overlay(alignment: enHaut ? .topLeading : .bottomLeading) {
            if let pointe {
                GeometryReader { g in
                    PointeAstuce(ferme: true).fill(Theme.carte).frame(width: 22, height: 10).rotationEffect(.degrees(enHaut ? 180 : 0))
                        .position(x: min(max(pointe, 34), g.size.width - 34), y: enHaut ? -4 : 4)
                }
                .frame(height: 0)
                .accessibilityHidden(true)
            }
        }
    }

    /// Tout l'écran, moins l'élément.
    private struct Percee: Shape {
        var trou: CGRect
        var animatableData: CGRect.AnimatableData {
            get { trou.animatableData }
            set { trou.animatableData = newValue }
        }

        /// Rond autour d'un rond ; sinon des coins assez petits pour ne pas mordre sur un texte.
        static func rayon(_ r: CGRect) -> CGFloat {
            let petit = min(r.width, r.height)
            return abs(r.width - r.height) < 14 && petit < 170 ? petit / 2 : min(18, petit / 2)
        }

        func path(in r: CGRect) -> Path {
            var p = Path(r)
            p.addRoundedRect(in: trou, cornerSize: CGSize(width: Self.rayon(trou), height: Self.rayon(trou)), style: .continuous)
            return p
        }
    }
}

/// La pointe de la bulle : un triangle tourné vers le bas (fermé pour le fond, ouvert pour le trait des deux côtés).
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
