import SwiftUI
import Combine
import PhotosUI
import UIKit
import AskesisCoeur

/// La fenêtre d'analyse ouverte dans la feuille « Ajouter ».
struct AnalyseOuverte: Identifiable, Hashable {
    let id = UUID()
    let modele: ModeleAnalyseIA
    static func == (a: AnalyseOuverte, b: AnalyseOuverte) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// La photo d'un repas, réduite pour l'IA : 1 536 px de côté au plus, en JPEG (une photo d'iPhone pèse plusieurs Mo, et son
/// envoi était la plus grosse part de l'attente), et en vignette pour la carte du repas.
enum PhotoRepas {
    static func preparer(_ image: UIImage) -> PhotoPourIA? {
        let plusGrand = max(image.size.width, image.size.height)
        guard plusGrand > 0 else { return nil }
        let k = min(1, 1536 / plusGrand)
        let taille = CGSize(width: (image.size.width * k).rounded(), height: (image.size.height * k).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let rendu = UIGraphicsImageRenderer(size: taille, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: taille)) }
        guard let donnees = rendu.jpegData(compressionQuality: 0.82), donnees.count > 1000 else { return nil }
        return PhotoPourIA(jpeg: donnees, vignette: vignette(image))
    }

    /// La vignette gardée avec le repas : 480 px de côté au plus, en JPEG (`garderPhotoRepas`).
    static func vignette(_ image: UIImage) -> Data? { reduite(image, cote: 480, qualite: 0.72) }

    /// La photo réduite à `cote` px au plus, en JPEG (`compresserImage` : 1 280 px pour les photos de progression).
    static func reduite(_ image: UIImage, cote: CGFloat, qualite: CGFloat) -> Data? {
        let plusGrand = max(image.size.width, image.size.height)
        guard plusGrand > 0 else { return nil }
        let k = min(1, cote / plusGrand)
        let taille = CGSize(width: (image.size.width * k).rounded(), height: (image.size.height * k).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let rendu = UIGraphicsImageRenderer(size: taille, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: taille)) }
        return rendu.jpegData(compressionQuality: qualite)
    }
}

/// L'appareil photo, pour photographier un repas.
struct SelecteurAppareil: UIViewControllerRepresentable {
    let choisie: (UIImage) -> Void
    let fermer: () -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        p.delegate = context.coordinator
        return p
    }

    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinateur { Coordinateur(self) }

    final class Coordinateur: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: SelecteurAppareil
        init(_ parent: SelecteurAppareil) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.choisie(image) }
            parent.fermer()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.fermer() }
    }
}

/// « Analyser un repas » : une photo, une description, ou les deux ; l'IA reconnaît les aliments et estime leurs quantités ;
/// chacun est ensuite associé à une entrée de ta base (ou créé), et se règle avant d'être ajouté au repas. Même parcours que le site.
struct FeuilleAnalyseIA: View {
    @Bindable var modele: ModeleAnalyseIA
    /// Referme toute la feuille « Ajouter » : le repas est noté.
    let termine: () -> Void
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var galerie: PhotosPickerItem?
    @State private var appareil = false
    @State private var apercu: UIImage?
    @State private var aliment = ""
    @State private var refus: String?
    @State private var touches = 0
    @FocusState private var champActif: Bool
    /// Le clavier est à l'écran.
    @State private var clavier = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch modele.etat {
                case .saisie: saisie
                case .analyse: analyse
                case .resultat: resultat
                }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.fond)
        .navigationTitle("Analyser un repas")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if modele.etat == .resultat { pied }
        }
        .toolbar {
            // Avec le résultat, le « OK » est dans la barre du bas : celui d'iOS, flottant, s'y posait sur le gros bouton.
            ToolbarItemGroup(placement: .keyboard) {
                if modele.etat != .resultat {
                    Spacer()
                    Button("OK") {
                        champActif = false
                        fermerLeClavier()
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in clavier = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in clavier = false }
        .onAppear {
            modele.rouvrir()
            switch demonstration {
            case "analyse", "analyse-apple":
                modele.description = "Bol de riz poulet curry, 400 g"
                lancer()
            case "analyse-saisie":
                modele.description = "Bol de riz poulet curry, 400 g"
            default:
                break
            }
        }
        .onDisappear { modele.fermer() }
        .onChange(of: galerie) { _, choix in
            guard let choix else { return }
            Task {
                if let donnees = try? await choix.loadTransferable(type: Data.self), let image = UIImage(data: donnees) { poser(image, donnees: donnees) }
                galerie = nil
            }
        }
        .fullScreenCover(isPresented: $appareil) {
            AppareilRepas(choisie: { image, donnees in poser(image, donnees: donnees) }, fermer: { appareil = false })
        }
        .sensoryFeedback(.impact(weight: .light), trigger: touches)
        .accordIA()
        .alert("Beaucoup de calories", isPresented: Binding(get: { modele.question != nil }, set: { _ in })) {
            Button("Garder") { modele.repondre(garder: true); termine() }
            Button("Retirer", role: .destructive) { modele.repondre(garder: false); termine() }
        } message: {
            Text(modele.question ?? "")
        }
        // Des aliments reconnus et pas encore ajoutés : un glissement les perdait, avec l'attente de l'analyse.
        .gardeLaSaisie(modele.etat == .resultat, question: "Quitter sans ajouter ce repas ?", detail: "Les aliments reconnus seront perdus.", abandonner: "Quitter", quitter: termine)
    }

    /// La photo choisie ; son fichier d'origine donne la mesure de l'assiette quand l'iPhone a pris la profondeur.
    private func poser(_ image: UIImage, donnees: Data? = nil) {
        apercu = image
        var photo = PhotoRepas.preparer(image)
        photo?.mesure = donnees.flatMap(MesureProfondeur.depuis)
        modele.choisirPhoto(photo)
    }

    private func lancer() {
        champActif = false
        touches += 1
        // L'analyse continue si l'on quitte l'app ; finie hors de l'écran, une notification le dit (`AnalyseDeFond`).
        Task {
            AnalyseDeFond.partagee.commencer()
            await modele.analyser()
            await AnalyseDeFond.partagee.apres(modele, application: application)
        }
    }

    // MARK: Saisie

    private var saisie: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                if let apercu {
                    ZStack(alignment: .topTrailing) {
                        Image(uiImage: apercu).resizable().scaledToFill().frame(width: 84, height: 84).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        Button {
                            self.apercu = nil
                            modele.retirerPhoto()
                        } label: {
                            Image(systemName: "xmark.circle.fill").font(.title3).symbolRenderingMode(.palette).foregroundStyle(.white, .black.opacity(0.6))
                        }
                        .offset(x: 8, y: -8)
                        .accessibilityLabel("Retirer la photo")
                    }
                    .padding(.top, 6)
                }
                TextField("Décris ton repas : « 2 œufs, une tartine beurrée », « Big Mac et petite frite »…", text: $modele.description, axis: .vertical)
                    .lineLimit(3...8)
                    .focused($champActif)
                    .accessibilityLabel("Ton repas, en quelques mots")
                HStack(spacing: 10) {
                    Button { champActif = false; appareil = true } label: { Label("Photo", systemImage: "camera") }
                        .buttonStyle(.bordered)
                    PhotosPicker(selection: $galerie, matching: .images) { Label("Galerie", systemImage: "photo.on.rectangle") }
                        .buttonStyle(.bordered)
                    Spacer()
                    Button(action: lancer) {
                        Image(systemName: "arrow.up").font(.headline.weight(.bold)).foregroundStyle(Theme.surAccent).frame(width: 42, height: 42)
                            .background(Theme.accent, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Analyser le repas")
                }
                .font(.subheadline.weight(.medium))
            }
            .padding(14)
            .carteOlive(18)

            Text(ModeleAnalyseIA.astucePhoto).font(.footnote).foregroundStyle(Theme.gris)

            VStack(alignment: .leading, spacing: 8) {
                Text("Photo, texte ou les deux").font(.caption.weight(.semibold)).foregroundStyle(Theme.gris).textCase(.uppercase)
                ForEach(ModeleAnalyseIA.idees, id: \.self) { idee in
                    Button { modele.idee(idee); champActif = true } label: {
                        Text(idee).font(.subheadline).padding(.horizontal, 12).padding(.vertical, 8)
                            .background(Theme.carte, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            if let essais = modele.essais {
                Text(essais).font(.caption.weight(.semibold)).foregroundStyle(Theme.gris)
                    .padding(.horizontal, 10).padding(.vertical, 5).background(Theme.creux, in: Capsule())
            }
            if let erreur = modele.erreur {
                Text(erreur).font(.callout).foregroundStyle(Theme.alerte).padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.alerte.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    // MARK: Analyse

    /// Le moteur de l'analyse : Apple Intelligence (sur l'iPhone) ou l'IA en ligne.
    private var puceMoteur: some View {
        modele.moteur == .apple ? Etiquette(application.etatIAIphone?.nom ?? "Apple Intelligence", icone: "sparkles") : Etiquette("IA en ligne", icone: "globe")
    }

    private var analyse: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let apercu {
                Image(uiImage: apercu).resizable().scaledToFill().frame(maxWidth: .infinity).frame(height: 220).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(alignment: .topLeading) { puceMoteur.padding(10) }
            } else {
                puceMoteur
            }
            if !modele.citation.isEmpty {
                Text(modele.citation).font(.callout.italic()).foregroundStyle(Theme.gris)
            }
            // Hector regarde l'assiette pendant l'analyse.
            HStack(spacing: 12) {
                Olive(humeur: .concentree, taille: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Hector regarde ton assiette…")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.gris)
                    HStack(spacing: 8) {
                        ProgressView()
                        Text(modele.texteEtat).font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(Theme.encre)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .tuilePastel(.hector, rayon: 22)
            if let note = modele.noteRelance {
                HStack {
                    Text(note).font(.footnote).foregroundStyle(Theme.gris)
                    Spacer()
                    Button("Arrêter") { modele.arreter() }.font(.footnote.weight(.semibold))
                }
                .padding(12)
                .carteOlive(12)
            }
            if !modele.lignes.isEmpty { liste }
        }
    }

    // MARK: Résultat

    private var resultat: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let apercu {
                Image(uiImage: apercu).resizable().scaledToFill().frame(maxWidth: .infinity).frame(height: 120).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            totalDuRepas
            if modele.detecte.estRecette {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Nom de la recette").font(.caption.weight(.semibold)).foregroundStyle(Theme.gris)
                    TextField("Nom de la recette", text: $modele.nomRecette).champDeSaisie()
                }
            }
            Text(modele.detecte.estRecette ? "Ingrédients de la recette" : "Aliments détectés").font(.headline)
            liste
            if !modele.oublis.isEmpty { oublis }
            HStack(spacing: 8) {
                TextField("Ajouter un aliment", text: $aliment)
                    .submitLabel(.done)
                    .onSubmit(ajouterAliment)
                    .focused($champActif)
                Button(action: ajouterAliment) { Image(systemName: "plus").fontWeight(.bold) }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Ajouter l'aliment")
            }
            .champDeSaisie()
            if !modele.messageAjout.isEmpty { Text(modele.messageAjout).font(.footnote).foregroundStyle(Theme.gris) }
            if !modele.noteMarge.isEmpty { Text(modele.noteMarge).font(.footnote).foregroundStyle(Theme.gris) }
            if let refus { Text(refus).font(.callout).foregroundStyle(Theme.alerte) }
        }
    }

    /// Ce qu'aucune photo ne montre : le gras de cuisson, la sauce, ce qui est à côté de l'assiette. Un toucher l'ajoute.
    private var oublis: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Un oubli ?").font(.headline)
            Text("L'IA ne voit ni l'huile de cuisson, ni ce qui est à côté de l'assiette.").font(.footnote).foregroundStyle(Theme.gris)
            Flux(espace: 8) {
                ForEach(modele.oublis) { o in
                    Button {
                        withAnimation(.snappy) { modele.ajouter(o) }
                        touches += 1
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "plus").font(.caption.weight(.heavy)).foregroundStyle(Theme.accent)
                            Text(o.nom).fontWeight(.semibold).foregroundStyle(Theme.encre)
                            Text(JSONValeur.nombreFr(o.grammes, decimales: 0) + " g").foregroundStyle(Theme.gris)
                        }
                        .font(.subheadline)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Theme.carte, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Ajouter \(o.nom), \(JSONValeur.nombreFr(o.grammes, decimales: 0)) grammes, \(JSONValeur.nombreFr(o.kcal, decimales: 0)) kcal")
                }
            }
        }
    }

    private func ajouterAliment() {
        let nom = aliment
        guard !nom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { champActif = true; return }
        aliment = ""
        Task { await modele.ajouterParNom(nom) }
    }

    private var totalDuRepas: some View {
        let t = modele.total
        let somme = max(1, t.p + t.c + t.f)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(JSONValeur.nombreFr(t.kcal, decimales: 0)).font(.system(size: 40, weight: .bold, design: .rounded))
                Text("kcal").font(.headline).foregroundStyle(Theme.gris)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    macro("prot.", t.p, Theme.proteines)
                    macro("gluc.", t.c, Theme.glucides)
                    macro("lip.", t.f, Theme.lipides)
                }
            }
            GeometryReader { g in
                HStack(spacing: 2) {
                    Capsule().fill(Theme.proteines).frame(width: max(0, g.size.width * t.p / somme))
                    Capsule().fill(Theme.glucides).frame(width: max(0, g.size.width * t.c / somme))
                    Capsule().fill(Theme.lipides).frame(width: max(0, g.size.width * t.f / somme))
                }
            }
            .frame(height: 6)
        }
        .padding(16)
        .carteOlive(18)
    }

    private func macro(_ nom: String, _ v: Double, _ couleur: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(couleur).frame(width: 8, height: 8)
            Text("\(JSONValeur.nombreFr(v, decimales: 0)) g").font(.subheadline.weight(.semibold))
            Text(nom).font(.caption).foregroundStyle(Theme.gris)
        }
    }

    private var liste: some View {
        VStack(spacing: 0) {
            ForEach(Array(modele.lignes.enumerated()), id: \.element.id) { i, ligne in
                if i > 0 { Divider().padding(.leading, 14) }
                LigneAlimentAnalyse(ligne: ligne, rang: i, modele: modele)
            }
        }
        .carteOlive(18)
    }

    private var pied: some View {
        HStack(spacing: 12) {
            if clavier {
                Button(action: fermerLeClavier) {
                    Text("OK").font(.system(size: 17, weight: .heavy, design: .rounded)).frame(width: 50, height: 50)
                        .background(Theme.carte, in: Circle())
                }
            } else {
                Button {
                    refus = nil
                    modele.refaire()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath").font(.headline).frame(width: 50, height: 50)
                        .background(Theme.carte, in: Circle())
                }
                .accessibilityLabel("Refaire l'analyse")
            }
            Button {
                refus = nil
                Task {
                    switch await modele.ajouter() {
                    case .fini: termine()
                    case .question: break
                    case .refus(let texte): refus = texte
                    }
                }
            } label: {
                let kcal = JSONValeur.nombreFr(modele.total.kcal, decimales: 0)
                Text(modele.detecte.estRecette ? modele.bouton : "\(modele.bouton) · \(kcal) kcal")
            }
            .buttonStyle(BoutonOlive(hauteur: 52))
            .disabled(!modele.peutAjouter)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(.bar)
    }
}

/// Une étiquette : l'icône et trois mots.
private struct Etiquette: View {
    let texte: String
    let icone: String
    init(_ texte: String, icone: String) {
        self.texte = texte
        self.icone = icone
    }

    var body: some View {
        Label(texte, systemImage: icone).font(.caption.weight(.semibold))
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(.ultraThinMaterial, in: Capsule())
    }
}

/// Un aliment reconnu : son nom, d'où viennent ses valeurs, son poids et comment l'IA l'a trouvé, sa quantité réglable, ses
/// calories ; dessous, les autres entrées de la base proposées.
private struct LigneAlimentAnalyse: View {
    let ligne: LigneAlimentIA
    let rang: Int
    let modele: ModeleAnalyseIA
    /// Ce qui est en train d'être tapé ; rien : le poids de l'aliment.
    @State private var texte: String?
    /// Le poids d'avant la saisie : il revient si le champ est laissé vide.
    @State private var avant = ""
    @FocusState private var actif: Bool

    private var poids: String { JSONValeur.nombreFr(ligne.grammes, decimales: 0).replacingOccurrences(of: "\u{a0}", with: "").replacingOccurrences(of: "\u{202f}", with: "") }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(ligne.nom).font(.body.weight(.semibold))
                    HStack(spacing: 6) {
                        if ligne.nouveau { Text("Nouvel aliment").font(.caption2.weight(.bold)).foregroundStyle(Theme.encre).padding(.horizontal, 6).padding(.vertical, 2).background(Theme.creux, in: Capsule()) }
                        if !ligne.source.isEmpty {
                            Label(ligne.source, systemImage: ligne.enLigne ? "globe" : "tray").labelStyle(.titleAndIcon).font(.caption).foregroundStyle(Theme.gris)
                        } else if !ligne.verification.isEmpty {
                            Text(ligne.verification).font(.caption).foregroundStyle(ligne.verification.hasPrefix("À vérifier") ? Theme.attention : Theme.gris)
                        }
                    }
                    if !ligne.detail.isEmpty { Text(ligne.detail).font(.caption).foregroundStyle(Theme.gris) }
                }
                Spacer(minLength: 4)
                Button { modele.retirer(rang) } label: { Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(Theme.gris).frame(width: 28, height: 28).toucherLarge(6) }
                    .accessibilityLabel("Retirer \(ligne.nom)")
            }
            HStack(spacing: 8) {
                Button { modele.pas(rang, sens: -1); texte = nil } label: { Image(systemName: "minus").frame(width: 34, height: 34).background(Theme.fond, in: Circle()).toucherLarge(5) }
                    .buttonRepeatBehavior(.enabled)
                    .accessibilityLabel("Moins")
                // Le poids tapé compte à mesure : « Ajouter » touché sans fermer le clavier le garde. Laissé vide, l'ancien revient.
                TextField("0", text: Binding(get: { texte ?? poids }, set: { nouveau in
                    guard nouveau != texte ?? poids else { return }
                    if avant.isEmpty { avant = poids }
                    texte = nouveau
                    modele.regler(rang, nouveau.isEmpty ? avant : nouveau)
                }))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .frame(width: 64, height: 34)
                    .background(Theme.fond, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .focused($actif)
                    .onChange(of: actif) { _, ouvert in
                        if !ouvert { texte = nil }
                        avant = poids
                    }
                    .accessibilityLabel("Quantité de \(ligne.nom), en grammes")
                Text("g").font(.subheadline).foregroundStyle(Theme.gris)
                Button { modele.pas(rang, sens: 1); texte = nil } label: { Image(systemName: "plus").frame(width: 34, height: 34).background(Theme.fond, in: Circle()).toucherLarge(5) }
                    .buttonRepeatBehavior(.enabled)
                    .accessibilityLabel("Plus")
                Spacer()
                Text(JSONValeur.nombreFr(ligne.kcal, decimales: 0)).font(.title3.weight(.semibold)).monospacedDigit()
                Text("kcal").font(.caption).foregroundStyle(Theme.gris)
            }
            .buttonStyle(.plain)
            if !ligne.autres.isEmpty || ligne.creer != nil {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(ligne.autres, id: \.rang) { autre in
                            Button { modele.proposer(rang, autre.rang) } label: {
                                Text("\(autre.nom) \(JSONValeur.nombreFr(autre.kcal, decimales: 0)) kcal").font(.caption).lineLimit(1)
                                    .padding(.horizontal, 10).padding(.vertical, 8).background(Theme.fond, in: Capsule())
                            }
                        }
                        if let creer = ligne.creer {
                            Button { modele.proposer(rang, -1) } label: {
                                Text(creer).font(.caption).lineLimit(1).padding(.horizontal, 10).padding(.vertical, 8).background(Theme.accent.opacity(0.14), in: Capsule())
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
    }
}

/// « Ton analyse de repas est prête » : le résultat d'une analyse restée au serveur, à toucher (ou à ignorer).
struct AnnonceAnalysePrete: View {
    let ouvrir: () -> Void
    let ignorer: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "sparkles").foregroundStyle(Theme.encre)
            Text("Ton analyse de repas est prête.").font(.subheadline.weight(.medium))
            Spacer()
            Button(action: ouvrir) { Text("Voir").toucherLarge(12, cotes: 8) }.font(.subheadline.weight(.semibold))
            Button(action: ignorer) { Image(systemName: "xmark").font(.caption.weight(.bold)).toucherLarge(14, cotes: 10) }
                .padding(.leading, 6)
                .foregroundStyle(Theme.gris)
                .accessibilityLabel("Ne pas la garder")
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
        .padding(.horizontal, 16)
    }
}
