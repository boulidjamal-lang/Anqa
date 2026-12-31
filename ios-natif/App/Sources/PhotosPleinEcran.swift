import SwiftUI
import UIKit
import AskesisCoeur

/// Les photos de progression déjà lues, gardées tant que l'app est ouverte : de la grille au plein écran, rien ne se recharge.
@MainActor
enum PhotosLues {
    private static let reserve: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 40
        return c
    }()

    /// `cle` : le chemin de la photo (son adresse, elle, change à chaque lecture de la liste).
    static func deja(_ p: PhotoProgression) -> UIImage? { reserve.object(forKey: p.chemin as NSString) }

    static func lire(_ p: PhotoProgression) async -> UIImage? {
        if let i = deja(p) { return i }
        guard let url = p.url, let (d, _) = try? await URLSession.shared.data(from: url), let i = UIImage(data: d) else { return nil }
        reserve.setObject(i, forKey: p.chemin as NSString)
        return i
    }
}

/// Une photo de progression, à la taille de son cadre.
struct ImageProgression: View {
    let photo: PhotoProgression
    var remplir = true
    @State private var image: UIImage?
    @State private var ratee = false

    var body: some View {
        ZStack {
            if let image = image ?? PhotosLues.deja(photo) {
                Image(uiImage: image).resizable().aspectRatio(contentMode: remplir ? .fill : .fit)
            } else if ratee {
                Theme.creux.overlay(Image(systemName: "photo").foregroundStyle(Theme.gris))
            } else {
                Theme.creux.overlay(ProgressView())
            }
        }
        .task(id: photo.chemin) {
            image = PhotosLues.deja(photo)
            guard image == nil else { return }
            image = await PhotosLues.lire(photo)
            ratee = image == nil
        }
    }
}

/// Une photo en grand : on passe de l'une à l'autre en glissant, deux doigts pour zoomer ; la choisir comme « avant » ou « après », ou
/// l'effacer.
struct VisionneusePhotos: View {
    let modele: ModelePhotosProgression
    @State var ouverte: String
    @Environment(\.dismiss) private var fermer
    @State private var asupprimer: PhotoProgression?

    private var actuelle: PhotoProgression? { modele.photos.first { $0.chemin == ouverte } }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            TabView(selection: $ouverte) {
                ForEach(modele.photos) { p in PhotoZoomable(photo: p).tag(p.chemin) }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()
        }
        .safeAreaInset(edge: .top) {
            HStack {
                rond("xmark", "Fermer") { fermer() }
                Spacer()
                if let p = actuelle { Text(modele.dateAffichee(p)).font(.headline).foregroundStyle(.white) }
                Spacer()
                rond("trash", "Supprimer cette photo") { asupprimer = actuelle }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
        }
        .safeAreaInset(edge: .bottom) {
            if modele.photos.count > 1, let p = actuelle {
                HStack(spacing: 12) {
                    bouton("Mettre en « avant »", choisie: modele.avantApres?.avant == p) { modele.choisir(p, avant: true) }
                    bouton("Mettre en « après »", choisie: modele.avantApres?.apres == p) { modele.choisir(p, avant: false) }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
            }
        }
        .preferredColorScheme(.dark)
        .confirmationDialog("Supprimer cette photo ?", isPresented: Binding(get: { asupprimer != nil }, set: { if !$0 { asupprimer = nil } }), titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) {
                guard let p = asupprimer else { return }
                asupprimer = nil
                // La voisine prend sa place ; la dernière ferme l'écran.
                let i = modele.photos.firstIndex(of: p) ?? 0, reste = modele.photos.filter { $0 != p }
                if reste.isEmpty { fermer() } else { ouverte = reste[min(i, reste.count - 1)].chemin }
                Task { await modele.supprimer(p) }
            }
            Button("Annuler", role: .cancel) { asupprimer = nil }
        }
    }

    private func rond(_ symbole: String, _ libelle: String, _ faire: @escaping () -> Void) -> some View {
        Button(action: faire) {
            Image(systemName: symbole).font(.system(size: 17, weight: .bold)).foregroundStyle(.white).frame(width: 44, height: 44).background(.white.opacity(0.16), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(libelle)
    }

    private func bouton(_ titre: String, choisie: Bool, _ faire: @escaping () -> Void) -> some View {
        Button(action: faire) {
            HStack(spacing: 6) {
                if choisie { Image(systemName: "checkmark") }
                Text(titre).lineLimit(1).minimumScaleFactor(0.8)
            }
            .font(.subheadline.weight(.bold))
            .foregroundStyle(choisie ? .black : .white)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(choisie ? Color.white : Color.white.opacity(0.16), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(choisie ? .isSelected : [])
    }
}

/// Une photo qui se zoome à deux doigts ou en touchant deux fois.
private struct PhotoZoomable: View {
    let photo: PhotoProgression
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image = image ?? PhotosLues.deja(photo) { VueZoom(image: image) } else { ProgressView().tint(.white) }
        }
        .task { if image == nil { image = await PhotosLues.lire(photo) } }
        .accessibilityLabel("Photo de progression")
    }

    private struct VueZoom: UIViewRepresentable {
        let image: UIImage

        func makeUIView(context: Context) -> Defilement { Defilement(image: image) }
        func updateUIView(_ vue: Defilement, context: Context) {}

        final class Defilement: UIScrollView, UIScrollViewDelegate {
            private let vue = UIImageView()

            init(image: UIImage) {
                super.init(frame: .zero)
                vue.image = image
                vue.contentMode = .scaleAspectFit
                addSubview(vue)
                delegate = self
                maximumZoomScale = 5
                showsHorizontalScrollIndicator = false
                showsVerticalScrollIndicator = false
                contentInsetAdjustmentBehavior = .never
                let deux = UITapGestureRecognizer(target: self, action: #selector(toucher))
                deux.numberOfTapsRequired = 2
                addGestureRecognizer(deux)
            }

            @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

            override func layoutSubviews() {
                super.layoutSubviews()
                if zoomScale == 1 { vue.frame = bounds; contentSize = bounds.size }
            }

            func viewForZooming(in scrollView: UIScrollView) -> UIView? { vue }

            @objc private func toucher(_ g: UITapGestureRecognizer) {
                if zoomScale > 1 { setZoomScale(1, animated: true); return }
                let p = g.location(in: vue), cote = CGSize(width: bounds.width / 2.5, height: bounds.height / 2.5)
                zoom(to: CGRect(x: p.x - cote.width / 2, y: p.y - cote.height / 2, width: cote.width, height: cote.height), animated: true)
            }
        }
    }
}

/// L'avant et l'après l'un sur l'autre : le curseur découvre l'un ou l'autre.
struct ComparateurPhotos: View {
    let modele: ModelePhotosProgression
    let avant: PhotoProgression
    let apres: PhotoProgression
    @Environment(\.dismiss) private var fermer
    @State private var part = 0.5

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Avant / après").font(.title3.weight(.heavy))
                Spacer()
                Button { fermer() } label: { Image(systemName: "xmark").font(.system(size: 17, weight: .bold)).frame(width: 44, height: 44).background(Theme.creux, in: Circle()) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Fermer")
            }
            GeometryReader { g in
                let x = g.size.width * part
                ZStack(alignment: .leading) {
                    ImageProgression(photo: apres).frame(width: g.size.width, height: g.size.height).clipped()
                    ImageProgression(photo: avant).frame(width: g.size.width, height: g.size.height).clipped()
                        .mask(alignment: .leading) { Rectangle().frame(width: x) }
                    Rectangle().fill(.white).frame(width: 3).offset(x: x - 1.5)
                    Image(systemName: "chevron.left.chevron.right")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundStyle(.black)
                        .frame(width: 44, height: 44)
                        .background(.white, in: Circle())
                        .shadow(color: .black.opacity(0.3), radius: 6, y: 2)
                        .offset(x: x - 22)
                }
                .overlay(alignment: .topLeading) { etiquette("Avant", avant).opacity(part > 0.12 ? 1 : 0) }
                .overlay(alignment: .topTrailing) { etiquette("Après", apres).opacity(part < 0.88 ? 1 : 0) }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { part = min(1, max(0, $0.location.x / g.size.width)) })
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Avant, \(modele.dateAffichee(avant)), et après, \(modele.dateAffichee(apres))")
            .accessibilityValue("\(Int(part * 100)) % d'avant")
            .accessibilityAdjustableAction { sens in part = min(1, max(0, part + (sens == .increment ? 0.1 : -0.1))) }
            Text("Glisse le curseur pour passer de l'une à l'autre.").font(.footnote).foregroundStyle(Theme.gris)
        }
        .padding(16)
        .background(Theme.fond.ignoresSafeArea())
    }

    private func etiquette(_ nom: String, _ p: PhotoProgression) -> some View {
        Text(nom + " · " + modele.dateAffichee(p))
            .font(.caption.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.black.opacity(0.5), in: Capsule())
            .padding(12)
    }
}
