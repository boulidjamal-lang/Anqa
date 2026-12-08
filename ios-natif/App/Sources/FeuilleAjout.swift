import SwiftUI
import AskesisCoeur

/// La saisie détaillée ouverte par-dessus la feuille : vide, au nom cherché, ou remplie d'un aliment connu.
struct SaisieOuverte: Identifiable, Hashable {
    let id = UUID()
    var saisie: Repas.Saisie
}

/// « Ajouter » : ce qui sert d'abord — les repas déjà pris, repris d'un toucher ; les aliments habituels de ce repas,
/// ajoutés d'un toucher à la quantité de la dernière fois ; dès qu'on tape, ce qu'on a déjà mangé. La feuille reste
/// ouverte : on enchaîne, le pied dit où en est le repas.
struct FeuilleAjout: View {
    let modele: ModeleAjout
    /// L'écran Repas, dessous : il propose d'annuler un repas repris.
    let ecran: ModeleRepas
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var portion: Portion?
    @State private var saisie: SaisieOuverte?
    @State private var touches = 0
    @FocusState private var quantiteActive: Bool

    private static let courts = ["breakfast": "Petit-déj", "lunch": "Déjeuner", "snack": "Collation", "dinner": "Dîner"]

    private var repasChoisi: Binding<String> {
        Binding(get: { modele.repas }, set: { nouveau in
            portion = nil
            modele.choisirRepas(nouveau)
        })
    }

    private var recherche: Binding<String> {
        Binding(get: { modele.recherche }, set: { nouvelle in
            guard nouvelle != modele.recherche else { return }
            portion = nil
            modele.chercher(nouvelle)
        })
    }

    var body: some View {
        NavigationStack {
            liste
                .navigationTitle("Ajouter")
                .navigationBarTitleDisplayMode(.inline)
                .searchable(text: recherche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Chercher dans ce que tu as déjà mangé")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Terminé") { fermer() }.fontWeight(.semibold)
                    }
                    ToolbarItemGroup(placement: .keyboard) {
                        if quantiteActive {
                            Spacer()
                            Button("OK") { quantiteActive = false }
                        }
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { pied }
                .navigationDestination(item: $saisie) { ouverte in
                    AjoutManuel(depart: ouverte.saisie, repas: Repas.libelles[modele.repas] ?? "") { remplie in
                        let refus = modele.noter(remplie)
                        if refus == nil {
                            portion = nil
                            touches += 1
                        }
                        return refus
                    }
                }
        }
        .onChange(of: application.version) { _, _ in modele.rafraichir() }
        .sensoryFeedback(.impact(weight: .light), trigger: touches)
        .alert("Valeur inhabituelle", isPresented: Binding(get: { modele.question != nil }, set: { _ in })) {
            Button("Garder") { modele.repondre(garder: true) }
            Button("Retirer", role: .destructive) { modele.repondre(garder: false) }
        } message: {
            Text(modele.question?.texte ?? "")
        }
        .onAppear {
            // Pour les captures : la portion du premier aliment ouverte, ou la saisie à la main remplie.
            switch demonstration {
            case "portion":
                if let premiere = modele.lignes.first { portion = modele.portion(premiere.id) }
            case "manuel":
                var exemple = Repas.Saisie()
                exemple.nom = "Yaourt à la grecque"
                exemple.quantite = "150"
                exemple.kcal100 = "97"
                exemple.proteines100 = "9"
                exemple.glucides100 = "3,9"
                exemple.lipides100 = "5"
                saisie = SaisieOuverte(saisie: exemple)
            default:
                break
            }
        }
    }

    private var liste: some View {
        List {
            Section {
                Picker("Repas", selection: repasChoisi) {
                    ForEach(Repas.ordre, id: \.self) { id in
                        Text(FeuilleAjout.courts[id] ?? id).tag(id)
                    }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            if modele.vide {
                Section {
                    Text("Ce que tu notes ici revient ensuite en tête de liste, prêt à être ajouté d'un toucher.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }

            if !modele.reprises.isEmpty {
                Section("Reprendre un repas") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(modele.reprises) { reprise in
                                CarteReprise(reprise: reprise) {
                                    ecran.proposer(modele.reprendre(reprise.id))
                                    fermer()
                                }
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }

            if let titre = modele.titre {
                Section {
                    ForEach(modele.lignes) { ligne in
                        LigneAjout(ligne: ligne, gestion: modele.gestion, ouverte: portion?.cle == ligne.id) {
                            quantiteActive = false
                            withAnimation { portion = portion?.cle == ligne.id ? nil : modele.portion(ligne.id) }
                        } basculer: {
                            // Portion en cours de réglage sous cette ligne : le « + » ajoute la quantité réglée.
                            if let reglee = portion, reglee.cle == ligne.id, !ligne.ajoute {
                                ajouter(reglee)
                            } else {
                                modele.basculer(ligne.id)
                                touches += 1
                            }
                        } favori: {
                            withAnimation { modele.basculerFavori(ligne.id) }
                        } masquer: {
                            withAnimation { modele.masquer(ligne.id) }
                        }
                        if portion?.cle == ligne.id, let reglage = Binding($portion) {
                            PanneauPortion(portion: reglage, actif: $quantiteActive) {
                                ajouter(reglage.wrappedValue)
                            } modifier: {
                                quantiteActive = false
                                saisie = SaisieOuverte(saisie: reglage.wrappedValue.saisie)
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text(titre)
                        Spacer()
                        if !modele.enRecherche {
                            Button(modele.gestion ? "OK" : "Modifier") {
                                portion = nil
                                withAnimation { modele.gerer(!modele.gestion) }
                            }
                            .font(.footnote)
                        }
                    }
                }
            } else if modele.enRecherche {
                Section {
                    Text("Rien de ce nom dans ce que tu as déjà mangé.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Button {
                    quantiteActive = false
                    var vide = Repas.Saisie()
                    if modele.enRecherche { vide.nom = modele.recherche.trimmingCharacters(in: .whitespacesAndNewlines) }
                    vide.quantite = "100"
                    saisie = SaisieOuverte(saisie: vide)
                } label: {
                    Label(modele.enRecherche ? "Saisir « \(modele.recherche.trimmingCharacters(in: .whitespacesAndNewlines)) » à la main" : "Saisir à la main", systemImage: "square.and.pencil")
                }
            } footer: {
                Text("Les calories et les macros de l'étiquette, pour 100 g.")
            }
        }
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.immediately)
    }

    private func ajouter(_ reglee: Portion) {
        guard reglee.possible else { return }
        quantiteActive = false
        modele.ajouter(reglee)
        touches += 1
        withAnimation { portion = nil }
    }

    /// Où en est le repas, ce qu'il reste pour la journée, et le dernier ajout, annulable d'un toucher.
    private var pied: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(modele.pied.titre).font(.subheadline.weight(.semibold)).monospacedDigit()
                    Text(modele.pied.detail).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
                Spacer(minLength: 12)
                if modele.pied.annulable {
                    Button("Annuler le dernier") {
                        portion = nil
                        withAnimation { modele.annulerDernier() }
                        touches += 1
                    }
                    .font(.footnote)
                }
            }
            ProgressView(value: modele.pied.part)
                .tint(modele.pied.depasse ? Theme.alerte : Theme.accent)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(.bar)
    }
}

/// Un repas déjà pris, à reprendre tel quel.
struct CarteReprise: View {
    let reprise: ModeleAjout.Reprise
    let reprendre: () -> Void

    var body: some View {
        Button(action: reprendre) {
            VStack(alignment: .leading, spacing: 4) {
                Text(reprise.titre).font(.subheadline.weight(.semibold))
                Text(reprise.meta).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                Text(reprise.noms).font(.caption).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
                Label("Reprendre", systemImage: "plus")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 2)
            }
            .multilineTextAlignment(.leading)
            .frame(width: 210, alignment: .leading)
            .padding(14)
            .background(Theme.carte, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Reprendre le repas : \(reprise.titre), \(reprise.meta)")
    }
}

/// Un aliment habituel : le toucher ouvre le réglage de la portion ; « + » l'ajoute tel qu'il a été noté la dernière
/// fois, et devient une coche qui le retire.
struct LigneAjout: View {
    let ligne: ModeleAjout.Ligne
    let gestion: Bool
    let ouverte: Bool
    let ouvrir: () -> Void
    let basculer: () -> Void
    let favori: () -> Void
    let masquer: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: ouvrir) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        if ligne.favori && !gestion {
                            Image(systemName: "star.fill").font(.caption2).foregroundStyle(.yellow).accessibilityLabel("Favori")
                        }
                        Text(ligne.nom).foregroundStyle(Color.primary)
                    }
                    Text(ligne.meta).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(gestion)
            .accessibilityHint(ouverte ? "Referme le réglage de la portion" : "Ouvre le réglage de la portion")

            if gestion {
                Button(action: favori) {
                    Image(systemName: ligne.favori ? "star.fill" : "star").font(.title3).foregroundStyle(ligne.favori ? Color.yellow : Color.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(ligne.favori ? "Retirer « \(ligne.nom) » des favoris" : "Favori, en tête de liste : « \(ligne.nom) »")
                Button(action: masquer) {
                    Image(systemName: "xmark.circle").font(.title3).foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Retirer « \(ligne.nom) » de la liste (il revient s'il est remangé)")
            } else {
                Button(action: basculer) {
                    Image(systemName: ligne.ajoute ? "checkmark.circle.fill" : "plus.circle")
                        .font(.title2)
                        .foregroundStyle(Theme.accent)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(ligne.ajoute ? "Ajouté : \(ligne.nom). Toucher pour le retirer" : "Ajouter : \(ligne.nom)")
            }
        }
    }
}

/// Le réglage de la portion, sous la ligne de l'aliment : « − » et « + », la quantité à taper, quelques quantités
/// toutes prêtes, les calories et les macros qui suivent.
struct PanneauPortion: View {
    @Binding var portion: Portion
    var actif: FocusState<Bool>.Binding
    let ajouter: () -> Void
    let modifier: () -> Void

    private var champ: Binding<String> {
        Binding(get: { portion.champ }, set: { texte in
            if texte != portion.champ { portion.saisir(texte) }
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Button { portion.pas(-1) } label: {
                    Image(systemName: "minus.circle.fill").font(.title).symbolRenderingMode(.hierarchical)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Moins")
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    TextField("0", text: champ)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                        .frame(width: 76)
                        .focused(actif)
                        .accessibilityLabel("Quantité")
                    Text(portion.unite).foregroundStyle(.secondary)
                }
                Button { portion.pas(1) } label: {
                    Image(systemName: "plus.circle.fill").font(.title).symbolRenderingMode(.hierarchical)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Plus")
                Spacer(minLength: 8)
                Text("\(portion.kcal) kcal")
                    .font(.headline)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(portion.choix, id: \.self) { quantite in
                        Button(portion.libelle(quantite)) { portion.choisir(quantite) }
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.capsule)
                            .controlSize(.small)
                            .tint(quantite == portion.quantite ? Theme.accent : Color.secondary)
                    }
                }
            }
            Text(portion.macros).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
            HStack {
                Button("Modifier les valeurs", action: modifier)
                    .buttonStyle(.borderless)
                    .font(.footnote)
                Spacer()
                Button(action: ajouter) {
                    Text("Ajouter").fontWeight(.semibold).foregroundStyle(Theme.surAccent).padding(.horizontal, 8)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!portion.possible)
            }
        }
        .padding(.vertical, 6)
        .animation(.snappy(duration: 0.2), value: portion.quantite)
    }
}
