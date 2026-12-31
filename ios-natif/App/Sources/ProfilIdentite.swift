import SwiftUI
import PhotosUI
import ImageIO
import AskesisCoeur

/// Le haut de Profil : ma photo (dans le cadre de ma saison), mon nom, mon palier, ma bio, et « Modifier » (`renderVitrineProfil`).
struct CarteIdentite: View {
    @Environment(Application.self) private var application
    let modele: ModeleVitrine
    let modifier: () -> Void

    private var nom: String {
        if let p = application.pseudo { return "@" + p }
        let d = application.email.split(separator: "@").first.map(String.init) ?? ""
        return d.isEmpty ? "Mon profil" : d
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            BulleGymbro(pseudo: application.pseudo ?? nom, taille: 64, avatar: application.profilSocial?.avatar, cadre: modele.cadre)
                .padding(4)
                // Le palier dans sa pastille d'encre, au bas de la photo.
                .overlay(alignment: .bottomTrailing) {
                    Text("\(modele.palier)")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(Theme.fond)
                        .monospacedDigit()
                        .frame(minWidth: 28, minHeight: 28)
                        .background(Theme.encre, in: Circle())
                        .overlay(Circle().strokeBorder(Theme.carte, lineWidth: 3))
                        .accessibilityHidden(true)
                }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(nom).font(.system(size: 22, weight: .black, design: .rounded)).foregroundStyle(Theme.encre).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    Button("Modifier", action: modifier).buttonStyle(.bordered).controlSize(.small)
                }
                Text("Palier \(modele.palier) · Saison \(modele.saisonNom)").font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(Theme.gris)
                if let bio = application.profilSocial?.bio, !bio.isEmpty {
                    Text(bio).font(.callout).fixedSize(horizontal: false, vertical: true).padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
    }
}

/// « Modifier le profil » : le nom d'utilisateur, la photo, la bio, le cadre de l'avatar, le partage des séances.
struct FeuilleProfilPerso: View {
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    let modele: ModeleVitrine
    @State private var bio = ""
    @State private var choix: PhotosPickerItem?
    @State private var message: String?
    @State private var retirer = false
    @State private var feuillePseudo = false
    @State private var enCours = false
    @State private var partage = true

    private var enregistre: ProfilSocial? { application.profilSocial }
    private var cadres: [(cle: String, nom: String, palier: Int)] {
        [("aucun", "Aucun", 0)] + PasseSaisonRegles.recompenses.filter { $0.sorte == .cadre }.map { ($0.cle, $0.nom.replacingOccurrences(of: "Cadre ", with: ""), $0.palier) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button { feuillePseudo = true } label: {
                        LabeledContent("Nom d'utilisateur", value: application.pseudo.map { "@" + $0 } ?? "Pas encore choisi")
                    }
                    .foregroundStyle(Theme.encre)
                    if application.pseudo != nil {
                        Toggle("Partager mes séances avec mes gymbros", isOn: Binding(get: { partage }, set: { v in
                            partage = v
                            Task { if let m = await application.changerPartageSeances(v) { message = m; partage = application.partageSeances } }
                        }))
                        if partage && application.directActif {
                            Toggle("Montrer ma séance en cours", isOn: Binding(get: { application.partageDirect }, set: { application.changerPartageDirect($0) }))
                        }
                    }
                }
                if application.profilSocialIndisponible {
                    Section { Text(Messages.sqlAbsent).font(.callout).foregroundStyle(Theme.gris) }
                } else if let enregistre {
                    Section {
                        HStack(spacing: 16) {
                            BulleGymbro(pseudo: application.pseudo ?? "?", taille: 84, avatar: enregistre.avatar, cadre: modele.cadre).padding(4)
                            VStack(alignment: .leading, spacing: 10) {
                                PhotosPicker(selection: $choix, matching: .images) {
                                    Label(enregistre.avatar == nil ? "Choisir une photo" : "Changer la photo", systemImage: "photo.on.rectangle")
                                }
                                if enregistre.avatar != nil {
                                    Button("Retirer la photo", role: .destructive) { retirer = true }
                                }
                            }
                            if enCours { ProgressView() }
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            TextField("Objectif, programme, salle… (facultatif)", text: $bio, axis: .vertical)
                                .lineLimit(2...5)
                                .onChange(of: bio) { _, v in if v.count > Application.longueurBio { bio = String(v.prefix(Application.longueurBio)) } }
                            Text("\(bio.count)/\(Application.longueurBio)").font(.caption).foregroundStyle(Theme.gris).monospacedDigit()
                        }
                    } header: { Text("Photo et bio") } footer: { Text("Ta photo et ta bio ne sont visibles que par tes gymbros acceptés.") }
                    Section {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 14) {
                                ForEach(cadres, id: \.cle) { c in
                                    let ouvert = c.palier <= modele.palierMax
                                    let actif = (modele.cadre ?? "aucun") == c.cle
                                    Button { application.choisirCadre(c.cle) } label: {
                                        VStack(spacing: 6) {
                                            ZStack {
                                                Circle().fill(Theme.gris.opacity(0.15)).frame(width: 44, height: 44)
                                                if c.cle != "aucun" { Circle().strokeBorder(CadreAvatar.couleur(c.cle), lineWidth: 3).frame(width: 50, height: 50) }
                                                if !ouvert { Image(systemName: "lock.fill").font(.system(size: 14)).foregroundStyle(Theme.gris) }
                                            }
                                            Text(c.nom).font(.caption).foregroundStyle(actif ? Theme.accent : Theme.gris).fontWeight(actif ? .bold : .regular)
                                        }
                                        .opacity(ouvert ? 1 : 0.5)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(!ouvert)
                                    .accessibilityLabel("Cadre \(c.nom)" + (ouvert ? "" : ", débloqué au palier \(c.palier)"))
                                    .accessibilityAddTraits(actif ? .isSelected : [])
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    } header: { Text("Cadre de l'avatar") } footer: { Text("Les cadres se débloquent avec les paliers du passe de saison.") }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Modifier le profil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Terminé") { Task { await terminer() } } } }
        }
        .task { bio = application.profilSocial?.bio ?? ""; partage = application.partageSeances }
        .onChange(of: choix) { _, nouveau in
            guard let nouveau else { return }
            Task {
                enCours = true
                defer { enCours = false; choix = nil }
                if let d = try? await nouveau.loadTransferable(type: Data.self), let url = AvatarJpeg.fabriquer(d) {
                    message = await application.enregistrerProfilSocial(bio: enregistre?.bio ?? "", avatar: url)
                } else {
                    message = "Cette image n'a pas pu être utilisée. Essaie avec une autre photo."
                }
            }
        }
        .confirmationDialog("Retirer ta photo de profil ?", isPresented: $retirer, titleVisibility: .visible) {
            Button("Retirer", role: .destructive) { Task { message = await application.enregistrerProfilSocial(bio: enregistre?.bio ?? "", avatar: nil) } }
            Button("Annuler", role: .cancel) {}
        }
        .alert("Profil", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(message ?? "") }
        .sheet(isPresented: $feuillePseudo) { FeuillePseudo() }
        .gardeLaSaisie(enregistre.map { bio.trimmingCharacters(in: .whitespacesAndNewlines) != $0.bio } ?? false, question: "Abandonner ta bio ?", detail: "Touche « Terminé » pour l'enregistrer.")
    }

    /// La bio est enregistrée en quittant (comme le site, quand on sort du champ).
    private func terminer() async {
        if let e = enregistre, bio.trimmingCharacters(in: .whitespacesAndNewlines) != e.bio {
            if let m = await application.enregistrerProfilSocial(bio: bio, avatar: e.avatar) { message = m; return }
        }
        fermer()
    }
}

/// Une photo de profil : recadrée au centre en carré de 192 px, en JPEG dont la qualité baisse jusqu'à tenir en 38 000 signes
/// (`imageCarreeJpeg`).
enum AvatarJpeg {
    static func fabriquer(_ donnees: Data, cote: Int = 192) -> String? {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 800]
        guard let source = CGImageSourceCreateWithData(donnees as CFData, nil),
              let mini = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let k = min(mini.width, mini.height)
        guard k > 0, let carre = mini.cropping(to: CGRect(x: (mini.width - k) / 2, y: (mini.height - k) / 2, width: k, height: k)) else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let rendu = UIGraphicsImageRenderer(size: CGSize(width: cote, height: cote), format: format).image { _ in
            UIImage(cgImage: carre).draw(in: CGRect(x: 0, y: 0, width: cote, height: cote))
        }
        var q: CGFloat = 0.85
        while true {
            guard let jpeg = rendu.jpegData(compressionQuality: q) else { return nil }
            let url = "data:image/jpeg;base64," + jpeg.base64EncodedString()
            if url.count <= 38000 || q <= 0.35 { return Gymbro.avatarValide(.texte(url)) }
            q -= 0.1
        }
    }
}
