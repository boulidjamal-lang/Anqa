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
    /// L'écran du code-barres, par-dessus la feuille.
    @State private var codeBarres = false
    /// Le code tapé dans la recherche qu'il cherche tout de suite (sans caméra) ; `nil` : le scanner.
    @State private var codeDepart: String?
    /// Le dernier code cherché depuis la recherche : il ne se rouvre pas tout seul (`dernierCodeRecherche`).
    @State private var dernierCode = ""
    /// La liste des recettes, qui prend la place de la feuille.
    @State private var recettes: RecettesOuvertes?
    /// L'analyse d'un repas par l'IA, qui prend la place de la feuille.
    @State private var analyse: AnalyseOuverte?
    @State private var touches = 0
    @FocusState private var quantiteActive: Bool

    private static let courts = ["breakfast": "Petit-déj", "lunch": "Déjeuner", "snack": "Collation", "dinner": "Dîner"]

    private var repasChoisi: Binding<String> {
        Binding(get: { modele.repas }, set: { nouveau in
            portion = nil
            modele.choisirRepas(nouveau)
        })
    }

    /// La portion réglée sous une ligne, sans jamais la forcer : quand elle redevient vide (panneau refermé, repas ou recherche
    /// changés, retour dans l'app), le panneau qui s'efface lit encore sa dernière valeur au lieu de faire planter l'app
    /// (`Binding($portion)` déballait une valeur absente), et il ne réécrit jamais la portion d'une autre ligne.
    private func liaison(_ actuelle: Portion) -> Binding<Portion> {
        Binding(get: { portion.flatMap { $0.cle == actuelle.cle ? $0 : nil } ?? actuelle },
                set: { nouvelle in if portion?.cle == nouvelle.cle { portion = nouvelle } })
    }

    private var recherche: Binding<String> {
        Binding(get: { modele.recherche }, set: { nouvelle in
            guard nouvelle != modele.recherche else { return }
            portion = nil
            modele.chercher(nouvelle)
            // Un code-barres complet tapé : cherché tout de suite dans ta base puis OpenFoodFacts, comme au scanner.
            if let code = CodeBarre.aChercherToutDeSuite(nouvelle) {
                if code != dernierCode { ouvrirCode(code) }
            } else if nouvelle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                dernierCode = ""
            }
        })
    }

    var body: some View {
        NavigationStack {
            // Le réglage d'une portion, ouvert en bas de l'écran, remonte à la vue : sinon le toucher semble sans effet.
            ScrollViewReader { defilement in
                liste
                    .onChange(of: portion?.cle) { _, cle in
                        guard cle != nil else { return }
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(300))
                            withAnimation { defilement.scrollTo("portion") }
                        }
                    }
            }
                .navigationTitle("Ajouter")
                .navigationBarTitleDisplayMode(.inline)
                .searchable(text: recherche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Chercher un aliment")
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
                .navigationDestination(isPresented: $codeBarres) {
                    EcranCodeBarres(modele: modele, codeDepart: codeDepart) { remplie in
                        // L'écran du code-barres se referme, puis la saisie à la main s'ouvre à sa place.
                        codeBarres = false
                        Task {
                            try? await Task.sleep(for: .milliseconds(550))
                            saisie = SaisieOuverte(saisie: remplie)
                        }
                    } ajoute: {
                        portion = nil
                        touches += 1
                        codeBarres = false
                    }
                }
                .navigationDestination(item: $recettes) { ouvertes in
                    FeuilleRecettes(modele: ouvertes.modele) { fermer() }
                }
                .navigationDestination(item: $analyse) { ouverte in
                    FeuilleAnalyseIA(modele: ouverte.modele) { fermer() }
                }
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
        // « Scanner un produit » (appui long sur le +, icône de l'app) : le lecteur s'ouvre avec la feuille.
        .onAppear {
            guard ActionsRapides.partage.scanner else { return }
            ActionsRapides.partage.scanner = false
            codeBarres = true
        }
        .sensoryFeedback(.impact(weight: .light), trigger: touches)
        .alert("Valeur inhabituelle", isPresented: Binding(get: { modele.question != nil }, set: { _ in })) {
            Button("Garder") { modele.repondre(garder: true) }
            Button(modele.question?.refus ?? "Retirer", role: .destructive) { modele.repondre(garder: false) }
        } message: {
            Text(modele.question?.texte ?? "")
        }
        .onChange(of: modele.enLigne) { _, etat in
            // Pour les captures : la portion du premier aliment trouvé, avec l'aide « pesé cuit ? ».
            if demonstration == "trouve", etat == .faite, portion == nil, let premier = modele.groupes.last?.lignes.first {
                portion = modele.portion(premier.id)
            }
        }
        // L'IA en ligne qui ne répondait pas au lancement : relue ici, pour que « Photo IA » apparaisse dès qu'elle répond.
        .task { await application.actualiserIA() }
        .onAppear {
            // Pour les captures : la portion du premier aliment ouverte, une recherche, ou la saisie à la main remplie.
            switch demonstration {
            case "code":
                codeBarres = true
            case "recettes", "idees", "fiche-recette", "editeur-recette":
                recettes = RecettesOuvertes(modele: ModeleRecettes(application: application, jour: modele.jour, repas: modele.repas))
            case "analyse", "analyse-apple", "analyse-saisie":
                analyse = AnalyseOuverte(modele: ModeleAnalyseIA(application: application, jour: modele.jour, repas: modele.repas))
            case "recherche", "trouve":
                modele.chercher("riz")
            case "recherche-code":
                // Un code-barres tapé dans la recherche : son produit s'ouvre tout de suite.
                recherche.wrappedValue = "3033490004743"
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
                Pastilles(choix: Repas.ordre.map { ($0, FeuilleAjout.courts[$0] ?? $0) }, selection: repasChoisi, libelle: "Repas")
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            // Les autres façons d'ajouter, nommées, au même endroit, pour le repas choisi juste au-dessus (elles étaient en
            // icônes muettes en haut à gauche, et en bas d'une longue liste). Pendant une recherche, les résultats passent devant.
            // (Pas de tuile « À la main » : on tape le nom dans la recherche, et « Saisir … à la main » suit les résultats.)
            if !modele.enRecherche {
                Section {
                    HStack(spacing: 10) {
                        TuileAjout(symbole: "barcode.viewfinder", titre: "Scanner") {
                            quantiteActive = false
                            codeDepart = nil
                            codeBarres = true
                        }
                        .accessibilityLabel("Lire un code-barres")
                        if application.iaPourRepas {
                            TuileAjout(symbole: "camera.fill", titre: "Photo IA") {
                                quantiteActive = false
                                analyse = AnalyseOuverte(modele: ModeleAnalyseIA(application: application, jour: modele.jour, repas: modele.repas))
                            }
                            .accessibilityLabel("Photo ou description : l'IA reconnaît les aliments")
                        }
                        TuileAjout(symbole: "book.closed.fill", titre: "Recette") {
                            quantiteActive = false
                            recettes = RecettesOuvertes(modele: ModeleRecettes(application: application, jour: modele.jour, repas: modele.repas))
                        }
                        .accessibilityLabel("Choisir une recette")
                    }
                    .ligneDeCartes()
                }
            }

            // Que des chiffres (8 à 14) : sans doute un code-barres, cherché d'un toucher (s'il était complet, il l'a déjà été).
            if modele.enRecherche, let chiffres = CodeBarre.ressemble(modele.recherche) {
                Section {
                    Button { ouvrirCode(chiffres) } label: {
                        LigneVers(symbole: "barcode", titre: "Chercher le code-barres \(chiffres)",
                                  precision: CodeBarre.complet(chiffres) != nil ? "Produit dans OpenFoodFacts et tes aliments" : "Le code semble incomplet : vérifie-le")
                    }
                }
            }

            if modele.vide {
                Section {
                    Text("Ce que tu notes ici revient ensuite en tête de liste, prêt à être ajouté d'un toucher.")
                        .font(.callout)
                        .foregroundStyle(Theme.gris)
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
                        .padding(.bottom, 4)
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
                        if let actuelle = portion, actuelle.cle == ligne.id {
                            let reglage = liaison(actuelle)
                            PanneauPortion(portion: reglage, actif: $quantiteActive) {
                                ajouter(reglage.wrappedValue)
                            } modifier: {
                                quantiteActive = false
                                saisie = SaisieOuverte(saisie: reglage.wrappedValue.saisie)
                            }
                            .id("portion")
                        }
                    }
                } header: {
                    HStack {
                        Text(titre)
                        Spacer()
                        if !modele.enRecherche {
                            Button {
                                portion = nil
                                withAnimation { modele.gerer(!modele.gestion) }
                            } label: {
                                Text(modele.gestion ? "OK" : "Modifier").toucherLarge()
                            }
                            .font(.footnote)
                            // Le titre de section est à l'encre : le bouton garde sa couleur.
                            .foregroundStyle(Theme.accent)
                        }
                    }
                }
            }

            // Ce que la recherche en ligne a trouvé de plus : les aliments des utilisateurs, la base, USDA.
            ForEach(modele.groupes) { groupe in
                Section(groupe.titre) {
                    ForEach(groupe.lignes) { ligne in
                        LigneTrouvee(ligne: ligne, ouverte: portion?.cle == ligne.id) {
                            quantiteActive = false
                            withAnimation { portion = portion?.cle == ligne.id ? nil : modele.portion(ligne.id) }
                        }
                        if let actuelle = portion, actuelle.cle == ligne.id {
                            let reglage = liaison(actuelle)
                            PanneauPortion(portion: reglage, actif: $quantiteActive) {
                                ajouter(reglage.wrappedValue)
                            } modifier: {
                                quantiteActive = false
                                saisie = SaisieOuverte(saisie: reglage.wrappedValue.saisie)
                            }
                            .id("portion")
                        }
                    }
                }
            }

            if modele.enRecherche {
                switch modele.enLigne {
                case .enCours:
                    Section {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("Recherche dans la base d'aliments…").font(.callout).foregroundStyle(Theme.gris)
                        }
                    }
                case .faite:
                    if let probleme = modele.probleme {
                        Section {
                            Text(probleme).font(.callout).foregroundStyle(Theme.gris)
                        }
                    } else if modele.titre == nil && modele.groupes.isEmpty {
                        Section {
                            Text("Aucun aliment trouvé. Tu peux le saisir à la main, ci-dessous.").font(.callout).foregroundStyle(Theme.gris)
                        }
                    }
                case .rien:
                    if modele.titre == nil {
                        Section {
                            Text("Rien de ce nom dans ce que tu as déjà mangé.").font(.callout).foregroundStyle(Theme.gris)
                        }
                    }
                }
            }

            // Pendant une recherche, après les résultats : l'aliment cherché, saisi à la main.
            if modele.enRecherche {
                Section {
                    Button(action: saisirALaMain) {
                        LigneVers(symbole: "square.and.pencil", titre: "Saisir « \(modele.recherche.trimmingCharacters(in: .whitespacesAndNewlines)) » à la main")
                    }
                } footer: {
                    Text("Les calories et les macros de l'étiquette, pour 100 g.")
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, 4, for: .scrollContent)
        .scrollDismissesKeyboard(.immediately)
    }

    /// Un code-barres de la recherche : l'écran du code-barres le cherche tout de suite, sans caméra.
    private func ouvrirCode(_ code: String) {
        dernierCode = code
        quantiteActive = false
        codeDepart = code
        codeBarres = true
    }

    /// La saisie à la main : vide, ou au nom cherché.
    private func saisirALaMain() {
        quantiteActive = false
        var vide = Repas.Saisie()
        if modele.enRecherche { vide.nom = modele.recherche.trimmingCharacters(in: .whitespacesAndNewlines) }
        vide.quantite = "100"
        saisie = SaisieOuverte(saisie: vide)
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
                    Text(modele.pied.detail).font(.caption).foregroundStyle(Theme.gris).monospacedDigit()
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
                .tint(modele.pied.depasse ? Theme.alerte : Theme.olive)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(.bar)
    }
}

/// Un repas déjà pris, à reprendre tel quel.
/// Une façon d'ajouter (scanner, photo IA, recette) : une tuile, son icône et son nom.
struct TuileAjout: View {
    let symbole: String
    let titre: String
    let action: () -> Void

    var body: some View {
        // Une carte d'Olive : l'icône en haut à gauche, le nom en gras dessous.
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: symbole)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Theme.encre)
                Spacer(minLength: 8)
                Text(titre)
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.encre)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
            .carteOlive(22)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct CarteReprise: View {
    let reprise: ModeleAjout.Reprise
    let reprendre: () -> Void

    var body: some View {
        Button(action: reprendre) {
            VStack(alignment: .leading, spacing: 4) {
                Text(reprise.titre).font(.subheadline.weight(.semibold))
                Text(reprise.meta).font(.caption).foregroundStyle(Theme.gris).monospacedDigit()
                Text(reprise.noms).font(.caption).foregroundStyle(Theme.gris).lineLimit(2, reservesSpace: true)
                // Dans une liste, un `Label` écarte trop son symbole.
                HStack(spacing: 5) { Image(systemName: "plus"); Text("Reprendre") }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 2)
            }
            .multilineTextAlignment(.leading)
            .frame(width: 210, alignment: .leading)
            .padding(14)
            .carteOlive(20)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Reprendre le repas : \(reprise.titre), \(reprise.meta)")
    }
}

/// Un aliment trouvé en ligne : le toucher ouvre le réglage de la portion (100 g proposés).
struct LigneTrouvee: View {
    let ligne: ModeleAjout.LigneProduit
    let ouverte: Bool
    let ouvrir: () -> Void

    var body: some View {
        Button(action: ouvrir) {
            HStack(spacing: 12) {
                PuceAliment(nom: ligne.nom)
                VStack(alignment: .leading, spacing: 2) {
                    Text(ligne.nom).foregroundStyle(Theme.encre)
                    Text(ligne.meta).font(.caption).foregroundStyle(Theme.gris).monospacedDigit()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(ouverte ? 90 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(ouverte ? "Referme le réglage de la portion" : "Ouvre le réglage de la portion")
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
            PuceAliment(nom: ligne.nom)
            Button(action: ouvrir) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        if ligne.favori && !gestion {
                            Image(systemName: "star.fill").font(.caption2).foregroundStyle(Theme.accent).accessibilityLabel("Favori")
                        }
                        Text(ligne.nom).foregroundStyle(Theme.encre)
                    }
                    Text(ligne.meta).font(.caption).foregroundStyle(Theme.gris).monospacedDigit()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(gestion)
            .accessibilityHint(ouverte ? "Referme le réglage de la portion" : "Ouvre le réglage de la portion")

            if gestion {
                Button(action: favori) {
                    Image(systemName: ligne.favori ? "star.fill" : "star").font(.title3).foregroundStyle(ligne.favori ? Theme.accent : Theme.gris)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(ligne.favori ? "Retirer « \(ligne.nom) » des favoris" : "Favori, en tête de liste : « \(ligne.nom) »")
                Button(action: masquer) {
                    Image(systemName: "xmark.circle").font(.title3).foregroundStyle(Theme.gris)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Retirer « \(ligne.nom) » de la liste (il revient s'il est remangé)")
            } else {
                Button(action: basculer) {
                    Group {
                        if ligne.ajoute {
                            Image(systemName: "checkmark")
                                .font(.system(size: 15, weight: .heavy))
                                .foregroundStyle(Theme.surOlive)
                                .frame(width: 36, height: 36)
                                .background(Theme.olive, in: Circle())
                                .transition(.scale.combined(with: .opacity))
                        } else {
                            PlusOlive(taille: 36)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .animation(.spring(response: 0.3, dampingFraction: 0.6), value: ligne.ajoute)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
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
                .buttonRepeatBehavior(.enabled)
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
                    Text(portion.unite).foregroundStyle(Theme.gris)
                }
                Button { portion.pas(1) } label: {
                    Image(systemName: "plus.circle.fill").font(.title).symbolRenderingMode(.hierarchical)
                }
                .buttonStyle(.borderless)
                .buttonRepeatBehavior(.enabled)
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
                            .tint(quantite == portion.quantite ? Theme.accent : Theme.gris)
                    }
                }
            }
            Text(portion.macros).font(.footnote).foregroundStyle(Theme.gris).monospacedDigit()
            // Les valeurs des tables valent le plus souvent pour l'aliment cru : l'aide propose, la personne choisit.
            if let note = portion.noteCuit {
                HStack(alignment: .center, spacing: 8) {
                    Text(note.texte).font(.footnote).foregroundStyle(Theme.gris)
                    Spacer(minLength: 4)
                    Button(note.bouton) { portion.basculerCuit() }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .controlSize(.small)
                        .tint(portion.peseCuit ? Theme.accent : Theme.gris)
                }
            }
            HStack {
                Button(action: modifier) { Text("Modifier les valeurs").toucherLarge() }
                    .buttonStyle(.borderless)
                    .font(.footnote)
                Spacer()
                Button(action: ajouter) {
                    Text("Ajouter").padding(.horizontal, 8)
                }
                .buttonStyle(.petit)
                .disabled(!portion.possible)
            }
        }
        .padding(.vertical, 6)
        .animation(.snappy(duration: 0.2), value: portion.quantite)
    }
}
