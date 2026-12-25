import SwiftUI
import PhotosUI
import UIKit
import AskesisCoeur

/// La fenêtre « Photos de progression » ouverte depuis Progrès › Corps.
struct PhotosOuvertes: Identifiable, Hashable {
    let id = UUID()
    let modele: ModelePhotosProgression
    static func == (a: PhotosOuvertes, b: PhotosOuvertes) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// « Photos de progression » : l'avant / après, la grille, l'ajout à la date choisie, la suppression. Photos privées : stockées
/// dans l'espace du compte, visibles par la personne seule.
struct FeuillePhotos: View {
    let modele: ModelePhotosProgression
    @Environment(\.dismiss) private var fermer
    @State private var choix: [PhotosPickerItem] = []
    @State private var appareil = false
    @State private var asupprimer: PhotoProgression?
    /// Une photo en grand ; l'avant et l'après l'un sur l'autre.
    @State private var ouverte: PhotoProgression?
    @State private var comparer = false
    /// L'avant et l'après choisis, gardés sur l'iPhone.
    @AppStorage("photos_avant") private var avant = ""
    @AppStorage("photos_apres") private var apres = ""

    private var date: Binding<Date> {
        Binding(get: { FeuillePhotos.format.date(from: modele.date) ?? Date() }, set: { modele.date = FeuillePhotos.format.string(from: $0) })
    }

    private static let format: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    DatePicker("Date des photos", selection: date, in: ...Date(), displayedComponents: .date)
                    PhotosPicker(selection: $choix, matching: .images) {
                        Label("Ajouter des photos", systemImage: "photo.on.rectangle")
                    }
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button { appareil = true } label: { Label("Prendre une photo", systemImage: "camera") }
                    }
                    if !modele.note.isEmpty {
                        Text(modele.note).font(.footnote).foregroundStyle(Theme.gris)
                    }
                }
                if let m = modele.message {
                    Section { Text(m).font(.callout).foregroundStyle(Theme.gris) }
                }
                if let ab = modele.avantApres {
                    Section {
                        Button { comparer = true } label: {
                            HStack(alignment: .top, spacing: 10) {
                                vignette(ab.avant, legende: modele.dateAffichee(ab.avant).isEmpty ? "Avant" : modele.dateAffichee(ab.avant), alt: "Avant")
                                vignette(ab.apres, legende: modele.dateAffichee(ab.apres).isEmpty ? "Après" : modele.dateAffichee(ab.apres), alt: "Après")
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Comparer l'avant et l'après")
                        .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                    } header: {
                        Text("Avant / après")
                    } footer: {
                        Text("Touche-les pour les comparer en grand. Pour en choisir d'autres, ouvre une photo.")
                    }
                }
                if !modele.photos.isEmpty {
                    Section("Toutes tes photos") {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(modele.photos) { p in
                                ZStack(alignment: .topTrailing) {
                                    Button { ouverte = p } label: { vignette(p, legende: modele.dateAffichee(p), alt: "Photo du \(p.date)") }
                                        .buttonStyle(.plain)
                                        .accessibilityHint("Ouvre la photo en grand")
                                    Button { asupprimer = p } label: {
                                        Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette).foregroundStyle(.white, .black.opacity(0.55)).font(.title3).toucherLarge(8)
                                    }
                                    .buttonStyle(.borderless)
                                    .padding(4)
                                    .accessibilityLabel("Supprimer cette photo")
                                }
                            }
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                    }
                }
                Section {
                    EmptyView()
                } footer: {
                    Text("Photos privées : stockées dans ton espace, visibles par toi seul.")
                }
            }
            .navigationTitle("Photos de progression")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Terminé") { fermer() }.fontWeight(.semibold) }
            }
            .task {
                (modele.choixAvant, modele.choixApres) = (avant, apres)
                await modele.charger()
            }
            .onChange(of: modele.choixAvant) { _, c in avant = c }
            .onChange(of: modele.choixApres) { _, c in apres = c }
            .fullScreenCover(item: $ouverte) { p in VisionneusePhotos(modele: modele, ouverte: p.chemin) }
            .fullScreenCover(isPresented: $comparer) {
                if let ab = modele.avantApres { ComparateurPhotos(modele: modele, avant: ab.avant, apres: ab.apres) }
            }
            .onChange(of: choix) { _, items in
                guard !items.isEmpty else { return }
                Task {
                    var envoyees: [Data] = []
                    for item in items {
                        if let donnees = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: donnees), let jpeg = PhotoRepas.reduite(image, cote: 1280, qualite: 0.82) { envoyees.append(jpeg) }
                    }
                    choix = []
                    await modele.ajouter(envoyees)
                }
            }
            .fullScreenCover(isPresented: $appareil) {
                SelecteurAppareil(choisie: { image in
                    if let jpeg = PhotoRepas.reduite(image, cote: 1280, qualite: 0.82) { Task { await modele.ajouter([jpeg]) } }
                }, fermer: { appareil = false }).ignoresSafeArea()
            }
            .confirmationDialog("Supprimer cette photo ?", isPresented: Binding(get: { asupprimer != nil }, set: { if !$0 { asupprimer = nil } }), titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) {
                    if let p = asupprimer { Task { await modele.supprimer(p) } }
                    asupprimer = nil
                }
                Button("Annuler", role: .cancel) { asupprimer = nil }
            }
        }
    }

    private func vignette(_ p: PhotoProgression, legende: String, alt: String) -> some View {
        VStack(spacing: 4) {
            // Le cadre d'abord, la photo dedans : une photo plus haute que son cadre ne pousse plus sa voisine.
            Color.clear
                .aspectRatio(3 / 4, contentMode: .fit)
                .overlay { ImageProgression(photo: p) }
                .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityLabel(alt)
            Text(legende).font(.caption2).foregroundStyle(Theme.gris).lineLimit(1)
        }
    }
}

/// « Photos · Avant / après » dans Progrès › Corps.
struct SectionPhotosProgression: View {
    let ouvrir: () -> Void

    var body: some View {
        Section {
            Button(action: ouvrir) {
                HStack(spacing: 12) {
                    Image(systemName: "photo.on.rectangle.angled").font(.title3).foregroundStyle(Theme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Avant / après").font(.headline)
                        Text("Même pose, même lumière, une photo par mois : compare-les côte à côte.").font(.footnote).foregroundStyle(Theme.gris)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } header: {
            Text("Photos")
        }
    }
}
