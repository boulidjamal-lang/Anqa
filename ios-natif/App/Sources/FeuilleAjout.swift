import SwiftUI
import AskesisCoeur

/// La saisie détaillée ouverte par-dessus la feuille : vide, au nom cherché, ou remplie d'un aliment connu.
struct SaisieOuverte: Identifiable, Hashable {
    let id = UUID()
    var saisie: Repas.Saisie
}

/// « Ajouter » à un repas : ses aliments habituels en tuiles, un toucher les ajoute à la quantité de la dernière fois ; au-dessus, les
/// repas déjà pris, repris d'un toucher. Tout ce qu'on touche ensuite est en bas, sous le pouce (`socle`) : le dernier ajout à ajuster, la
/// recherche, le scanner, la photo, les recettes, où en est le repas, « Terminé ». Le repas se change en touchant son nom, en haut. Dès
/// qu'on tape, les résultats prennent la place des tuiles. La feuille reste ouverte : on enchaîne.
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
    /// Le clavier : la portion d'un aliment trouvé, la recherche, ou la quantité du dernier ajout.
    @FocusState private var quantiteActive: Bool
    @FocusState private var rechercheActive: Bool
    @FocusState private var dernierActif: Bool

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
            // Une pile, pas un `Group` : il poserait le bloc du bas sur chacune des deux pages, et le champ de recherche, refait en passant de
            // l'une à l'autre, perdait son clavier à la deuxième lettre.
            ZStack {
                if modele.enRecherche {
                    // Le réglage d'une portion, ouvert en bas de l'écran, remonte à la vue : sinon le toucher semble sans effet.
                    ScrollViewReader { defilement in
                        resultats
                            .onChange(of: portion?.cle) { _, cle in
                                guard cle != nil else { return }
                                Task { @MainActor in
                                    try? await Task.sleep(for: .milliseconds(300))
                                    withAnimation { defilement.scrollTo("portion") }
                                }
                            }
                    }
                } else {
                    accueil
                }
            }
                .safeAreaInset(edge: .top, spacing: 0) { entete }
                // La portion d'un aliment trouvé se tape sous sa ligne : le clavier lui laisse la place.
                .safeAreaInset(edge: .bottom, spacing: 0) { if !quantiteActive { socle } }
                .background { Theme.fond.ignoresSafeArea() }
                .toolbar(.hidden, for: .navigationBar)
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        if quantiteActive {
                            Spacer()
                            Button("OK") { quantiteActive = false }
                        }
                    }
                }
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
        .visiteGuidee("ajout", prete: !rechercheActive && !codeBarres && analyse == nil && recettes == nil && saisie == nil && modele.dernier == nil && !modele.gestion) {
            Visite.ajout(reprise: !modele.reprises.isEmpty, tuiles: modele.titre != nil && !modele.lignes.isEmpty, photo: application.iaPourRepas)
        }
        .overlay { VoileVisite(ecrans: ["ajout"]) }
        .presentationDragIndicator(.visible)
        .accessibilityAction(.escape) { fermer() }
        .onChange(of: application.version) { _, _ in modele.rafraichir() }
        .onDisappear { modele.finirLaSaisie() }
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
            // Pour les captures : le premier aliment ajouté, une recherche, ou la saisie à la main remplie.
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
                if let premiere = modele.lignes.first { modele.basculer(premiere.id) }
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

    // MARK: En haut, le repas

    /// Le repas où l'on ajoute, en grand : le toucher en propose un autre.
    private var entete: some View {
        HStack(spacing: 0) {
            Menu {
                Picker("Repas", selection: repasChoisi) {
                    ForEach(Repas.ordre, id: \.self) { Text(Repas.libelles[$0] ?? $0).tag($0) }
                }
            } label: {
                HStack(spacing: 9) {
                    Text(Repas.libelles[modele.repas] ?? "Repas")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .heavy))
                        .frame(width: 28, height: 28)
                        .background(Theme.creuxSurFond, in: Circle())
                }
                .foregroundStyle(Theme.encre)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Repas : \(Repas.libelles[modele.repas] ?? "")")
            .accessibilityHint("Propose un autre repas")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 5)
        .background(Theme.fond)
    }

    // MARK: Au milieu, les tuiles

    private var accueil: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if modele.vide {
                    Text("Cherche ton premier aliment juste en dessous, ou scanne-le. Ce que tu notes ici revient ensuite en tuile, prêt à être ajouté d'un toucher.")
                        .font(.callout)
                        .foregroundStyle(Theme.gris)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .carteOlive(20)
                }
                if !modele.reprises.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 9) {
                            ForEach(modele.reprises) { reprise in
                                CarteReprise(reprise: reprise) {
                                    ecran.proposer(modele.reprendre(reprise.id))
                                    fermer()
                                }
                            }
                        }
                        .visite("reprises")
                        .padding(.horizontal, 16)
                        .padding(.bottom, 5)
                    }
                    .padding(.horizontal, -16)
                }
                if let titre = modele.titre {
                    HStack(alignment: .firstTextBaseline) {
                        Text(titre)
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.encre)
                            .accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 8)
                        Button {
                            withAnimation(.snappy(duration: 0.25)) { modele.gerer(!modele.gestion) }
                        } label: {
                            Text(modele.gestion ? "OK" : "Modifier").toucherLarge()
                        }
                        .font(.footnote.weight(modele.gestion ? .semibold : .regular))
                        .foregroundStyle(Theme.accent)
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 9)], spacing: 11) {
                        ForEach(modele.lignes) { ligne in
                            TuileAliment(ligne: ligne, gestion: modele.gestion) {
                                rangerLeClavier()
                                withAnimation(.snappy(duration: 0.25)) { modele.basculer(ligne.id) }
                                touches += 1
                            } favori: {
                                withAnimation { modele.basculerFavori(ligne.id) }
                            } masquer: {
                                withAnimation { modele.masquer(ligne.id) }
                            } corriger: {
                                if let p = modele.portion(ligne.id) { saisie = SaisieOuverte(saisie: p.saisie) }
                            }
                        }
                    }
                    .visite("tuiles")
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 2)
            .padding(.bottom, 16)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    // MARK: Au milieu, les résultats d'une recherche

    private var resultats: some View {
        List {
            // Que des chiffres (8 à 14) : sans doute un code-barres, cherché d'un toucher (s'il était complet, il l'a déjà été).
            if let chiffres = CodeBarre.ressemble(modele.recherche) {
                Section {
                    Button { ouvrirCode(chiffres) } label: {
                        LigneVers(symbole: "barcode", titre: "Chercher le code-barres \(chiffres)",
                                  precision: CodeBarre.complet(chiffres) != nil ? "Produit dans OpenFoodFacts et tes aliments" : "Le code semble incomplet : vérifie-le")
                    }
                }
            }

            if let titre = modele.titre {
                Section(titre) {
                    ForEach(modele.lignes) { ligne in
                        LigneAjout(ligne: ligne, ouverte: portion?.cle == ligne.id) {
                            rangerLeClavier()
                            withAnimation { portion = portion?.cle == ligne.id ? nil : modele.portion(ligne.id) }
                        } basculer: {
                            // Portion en cours de réglage sous cette ligne : le « + » ajoute la quantité réglée.
                            if let reglee = portion, reglee.cle == ligne.id, !ligne.ajoute {
                                ajouter(reglee)
                            } else {
                                modele.basculer(ligne.id)
                                touches += 1
                            }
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

            // Ce que la recherche en ligne a trouvé de plus : les aliments des utilisateurs, la base, USDA.
            ForEach(modele.groupes) { groupe in
                Section(groupe.titre) {
                    ForEach(groupe.lignes) { ligne in
                        LigneTrouvee(ligne: ligne, ouverte: portion?.cle == ligne.id) {
                            rangerLeClavier()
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

            // Après les résultats : l'aliment cherché, saisi à la main.
            Section {
                Button(action: saisirALaMain) {
                    LigneVers(symbole: "square.and.pencil", titre: "Saisir « \(modele.recherche.trimmingCharacters(in: .whitespacesAndNewlines)) » à la main")
                }
            } footer: {
                Text("Les calories et les macros de l'étiquette, pour 100 g.")
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, 4, for: .scrollContent)
        .scrollDismissesKeyboard(.immediately)
    }

    private func rangerLeClavier() {
        rechercheActive = false
        quantiteActive = false
        dernierActif = false
    }

    /// Un code-barres de la recherche : l'écran du code-barres le cherche tout de suite, sans caméra.
    private func ouvrirCode(_ code: String) {
        dernierCode = code
        rangerLeClavier()
        codeDepart = code
        codeBarres = true
    }

    /// La saisie à la main : vide, ou au nom cherché.
    private func saisirALaMain() {
        rangerLeClavier()
        var vide = Repas.Saisie()
        if modele.enRecherche { vide.nom = modele.recherche.trimmingCharacters(in: .whitespacesAndNewlines) }
        vide.quantite = "100"
        saisie = SaisieOuverte(saisie: vide)
    }

    private func ajouter(_ reglee: Portion) {
        guard reglee.possible else { return }
        rangerLeClavier()
        modele.ajouter(reglee)
        touches += 1
        withAnimation { portion = nil }
    }

    // MARK: En bas, sous le pouce

    /// Le dernier ajout à ajuster, la recherche, les autres façons d'ajouter, où en est le repas. Le clavier ouvert, il ne garde que le
    /// champ qui sert.
    private var socle: some View {
        VStack(spacing: 0) {
            if let dernier = modele.dernier, !rechercheActive {
                BandeDernier(modele: modele, dernier: dernier, actif: $dernierActif) { touches += 1 }
                    .padding(.bottom, dernierActif ? 0 : 11)
                    .transition(.opacity)
            }
            if !dernierActif {
                champDeRecherche.visite("chercher")
                if !rechercheActive {
                    if !modele.enRecherche {
                        facons.visite("facons").padding(.top, 9)
                    }
                    resume.visite("total").padding(.top, 13)
                }
            }
        }
        // Chaque étage à sa hauteur : sinon ils se partagent celle du bloc, et les textes qui savent rétrécir le font sans raison.
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
                .fill(Theme.carte)
                .shadow(color: .black.opacity(0.1), radius: 10, y: -2)
                .ignoresSafeArea(edges: .bottom)
        }
        .animation(.snappy(duration: 0.25), value: modele.dernier == nil)
    }

    private var champDeRecherche: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.encre)
                TextField("Chercher un aliment", text: recherche, prompt: Text("Chercher un aliment").foregroundStyle(Theme.gris))
                    .focused($rechercheActive)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                if !modele.recherche.isEmpty {
                    Button { recherche.wrappedValue = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.gris).toucherLarge()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Effacer la recherche")
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .background(Theme.creux, in: Capsule())
            .contentShape(Capsule())
            .onTapGesture { rechercheActive = true }
            if rechercheActive {
                Button {
                    recherche.wrappedValue = ""
                    rechercheActive = false
                } label: {
                    Text("Annuler").toucherLarge()
                }
                .foregroundStyle(Theme.accent)
            }
        }
    }

    /// Les autres façons d'ajouter, nommées. (Pas de « À la main » : on tape le nom, et « Saisir … à la main » suit les résultats.)
    private var facons: some View {
        HStack(spacing: 8) {
            FaconAjout(symbole: "barcode.viewfinder", titre: "Scanner") {
                codeDepart = nil
                codeBarres = true
            }
            .accessibilityLabel("Lire un code-barres")
            if application.iaPourRepas {
                FaconAjout(symbole: "camera.fill", titre: "Photo IA") {
                    analyse = AnalyseOuverte(modele: ModeleAnalyseIA(application: application, jour: modele.jour, repas: modele.repas))
                }
                .accessibilityLabel("Photo ou description : l'IA reconnaît les aliments")
            }
            FaconAjout(symbole: "book.closed.fill", titre: "Recette") {
                recettes = RecettesOuvertes(modele: ModeleRecettes(application: application, jour: modele.jour, repas: modele.repas))
            }
            .accessibilityLabel("Choisir une recette")
        }
    }

    /// Ce que vaut le repas, ce qu'il reste pour la journée, et « Terminé ».
    private var resume: some View {
        HStack(spacing: 12) {
            HStack(spacing: 12) {
                if !modele.pied.icones.isEmpty { PileAliments(icones: modele.pied.icones) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(modele.pied.kcal)
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundStyle(Theme.encre)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(modele.pied.reste)
                        .font(.system(size: 12.5))
                        .foregroundStyle(modele.pied.depasse ? Theme.alerte : Theme.gris)
                        .monospacedDigit()
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(modele.pied.titre + ", " + modele.pied.detail)
            Spacer(minLength: 4)
            Button("Terminé") { fermer() }
                .buttonStyle(BoutonOlive(hauteur: 44))
                .frame(width: 124)
                .padding(.bottom, 5)
        }
    }
}

/// Un repas déjà pris, repris d'un toucher : son jour, ce qu'il vaut, les dessins de ses aliments.
struct CarteReprise: View {
    let reprise: ModeleAjout.Reprise
    let reprendre: () -> Void

    var body: some View {
        Button { if !Doigt.aGlisse { reprendre() } } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(reprise.comme)
                            .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.encre)
                        Text(reprise.kcal).font(.system(size: 12)).foregroundStyle(Theme.gris).monospacedDigit()
                    }
                    Text(reprise.icones.joined(separator: " ")).font(.system(size: 16))
                }
                .lineLimit(1)
                PlusOlive(taille: 28)
            }
            .padding(.leading, 14)
            .padding(.trailing, 11)
            .frame(height: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(AppuiDeTuile(rayon: 19))
        .accessibilityLabel("Reprendre le repas : \(reprise.titre), \(reprise.meta), \(reprise.noms)")
    }
}

/// Un aliment habituel en tuile. Un toucher l'ajoute tel qu'il a été noté la dernière fois, et la tuile passe à l'olive ; un autre le
/// retire. L'appui long corrige ses valeurs, l'épingle ou le retire de la liste, comme « Modifier ».
struct TuileAliment: View {
    let ligne: ModeleAjout.Ligne
    let gestion: Bool
    let toucher: () -> Void
    let favori: () -> Void
    let masquer: () -> Void
    let corriger: () -> Void

    var body: some View {
        Button { if !Doigt.aGlisse { toucher() } } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(ligne.icone).font(.system(size: 26))
                    if ligne.favori && !gestion { Image(systemName: "star.fill").font(.system(size: 11)).foregroundStyle(Theme.accent) }
                    Spacer(minLength: 0)
                    if !gestion { marque }
                }
                .frame(height: 31)
                Text(ligne.nom)
                    .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.encre)
                    .lineLimit(2, reservesSpace: true)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(ligne.meta)
                    .font(.system(size: 11.5))
                    .foregroundStyle(ligne.ajoute ? Theme.oliveTexte : Theme.gris)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(EdgeInsets(top: 8, leading: 11, bottom: 9, trailing: 7))
        }
        .buttonStyle(AppuiDeTuile(rayon: 20, fini: ligne.ajoute))
        .disabled(gestion)
        .accessibilityLabel(ligne.ajoute ? "Ajouté : \(ligne.nom), \(ligne.meta). Toucher pour le retirer" : "Ajouter : \(ligne.nom), \(ligne.meta)")
        .overlay(alignment: .topTrailing) { if gestion { gerer } }
        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 20, style: .continuous))
        .contextMenu {
            if !gestion {
                Button(action: corriger) { Label("Modifier les valeurs", systemImage: "square.and.pencil") }
                Button(action: favori) { Label(ligne.favori ? "Ne plus épingler" : "Épingler en tête", systemImage: ligne.favori ? "star.slash" : "star") }
                Button(role: .destructive, action: masquer) { Label("Retirer de la liste", systemImage: "xmark.circle") }
            }
        }
    }

    @ViewBuilder private var marque: some View {
        if ligne.ajoute {
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .black))
                .foregroundStyle(Theme.surOlive)
                .frame(width: 26, height: 26)
                .background(Theme.olive, in: Circle())
                .transition(.scale.combined(with: .opacity))
        } else {
            PlusOlive(taille: 26).transition(.scale.combined(with: .opacity))
        }
    }

    /// « Modifier » : l'étoile l'épingle en tête, la croix le retire de la liste.
    private var gerer: some View {
        HStack(spacing: 0) {
            Button(action: favori) {
                Image(systemName: ligne.favori ? "star.fill" : "star")
                    .foregroundStyle(ligne.favori ? Theme.accent : Theme.gris)
                    .frame(width: 36, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(ligne.favori ? "Retirer « \(ligne.nom) » des favoris" : "Favori, en tête de liste : « \(ligne.nom) »")
            Button(action: masquer) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(Theme.gris)
                    .frame(width: 36, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Retirer « \(ligne.nom) » de la liste (il revient s'il est remangé)")
        }
        .font(.system(size: 18))
        .buttonStyle(.plain)
        .padding(.trailing, 3)
    }
}

/// Une tuile en relief, qui s'enfonce sous le doigt ; à l'olive quand ce qu'elle porte est fait.
struct AppuiDeTuile: ButtonStyle {
    var rayon: CGFloat = 20
    var fini = false

    func makeBody(configuration: Configuration) -> some View {
        let forme = RoundedRectangle(cornerRadius: rayon, style: .continuous)
        return configuration.label
            .background(fini ? Pastel.olive.fond : Theme.carte, in: forme)
            .offset(y: configuration.isPressed ? 3 : 0)
            .background(forme.fill(fini ? Pastel.olive.ombre : Theme.ombreCarte).offset(y: 3))
            .contentShape(forme)
            .animation(.snappy(duration: 0.12), value: configuration.isPressed)
    }
}

/// Une autre façon d'ajouter (scanner, photo IA, recette) : son icône et son nom, dans une pastille.
struct FaconAjout: View {
    let symbole: String
    let titre: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: symbole).font(.system(size: 16, weight: .bold))
                Text(titre)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(Theme.encre)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(Theme.creux, in: Capsule())
            .contentShape(Rectangle().inset(by: -3))
        }
        .buttonStyle(.plain)
    }
}

/// Les derniers aliments du repas, empilés comme des jetons.
private struct PileAliments: View {
    let icones: [String]

    var body: some View {
        HStack(spacing: -11) {
            ForEach(Array(icones.enumerated()), id: \.offset) { _, icone in
                Text(icone)
                    .font(.system(size: 17))
                    .frame(width: 36, height: 36)
                    .background(Theme.creux, in: Circle())
                    .overlay(Circle().stroke(Theme.carte, lineWidth: 2.5))
            }
        }
    }
}

/// Le dernier aliment ajouté, à ajuster sans chercher où : « − », « + », ou la quantité tapée (quelques-unes toutes prêtes au-dessus du
/// clavier). La flèche l'annule. Tout suit : la tuile, les calories du repas, ce qu'il reste.
private struct BandeDernier: View {
    let modele: ModeleAjout
    let dernier: ModeleAjout.Dernier
    var actif: FocusState<Bool>.Binding
    let change: () -> Void
    /// Ce qu'on tape ; hors de la frappe, la quantité notée.
    @State private var champ = ""

    private var saisie: Binding<String> {
        Binding(get: { champ }, set: { texte in
            guard texte != champ else { return }
            champ = texte
            modele.reglerDernier(Repas.nombreSaisi(texte), termine: false)
        })
    }

    var body: some View {
        VStack(spacing: 9) {
            HStack(spacing: 8) {
                Text(dernier.icone)
                    .font(.system(size: 19))
                    .frame(width: 36, height: 36)
                    .background(Theme.carte, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(dernier.nom)
                        .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.encre)
                        .minimumScaleFactor(0.85)
                    // Les macros se serrent, puis s'effacent : jamais un texte trop petit pour être lu.
                    ViewThatFits(in: .horizontal) {
                        Text(dernier.meta)
                        Text(dernier.court)
                        Text(dernier.court).font(.system(size: 10.5))
                        Text(dernier.kcal)
                    }
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.oliveTexte)
                    .monospacedDigit()
                    .accessibilityLabel(dernier.meta)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                quantite
                if actif.wrappedValue {
                    // Son « OK » à elle : celui du clavier flotte au-dessus de lui, et cachait la dernière des quantités toutes prêtes.
                    Button("OK") { actif.wrappedValue = false }.buttonStyle(.petit)
                } else {
                    Button {
                        withAnimation(.snappy(duration: 0.25)) { modele.annulerDernier() }
                        change()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Theme.encre)
                            .frame(width: 32, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Annuler le dernier")
                }
            }
            if actif.wrappedValue && !dernier.choix.isEmpty {
                HStack(spacing: 7) {
                    ForEach(dernier.choix, id: \.self) { q in
                        Button {
                            modele.reglerDernier(q)
                            champ = modele.dernier?.champ ?? champ
                            actif.wrappedValue = false
                        } label: {
                            Text(dernier.libelle(q))
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(q == dernier.quantite ? Theme.fond : Theme.encre)
                                .frame(maxWidth: .infinity, minHeight: 34)
                                .background(q == dernier.quantite ? Theme.encre : Theme.carte, in: Capsule())
                                .contentShape(Rectangle().inset(by: -4))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding([.vertical, .leading], 8)
        .padding(.trailing, actif.wrappedValue ? 8 : 4)
        .tuilePastel(.olive, rayon: 20)
        .padding(.bottom, 4)
        .onAppear { champ = dernier.champ }
        .onChange(of: dernier) { _, nouveau in if !actif.wrappedValue { champ = nouveau.champ } }
        .onChange(of: actif.wrappedValue) { _, tape in
            guard !tape else { return }
            // Fini de taper : la quantité est jugée, le champ montre celle qui est notée.
            modele.finirLaSaisie()
            champ = modele.dernier?.champ ?? ""
            change()
        }
    }

    private var quantite: some View {
        HStack(spacing: 0) {
            pas(-1, "minus", "Moins")
            HStack(spacing: 2) {
                TextField("0", text: saisie)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.center)
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundStyle(Theme.encre)
                    .monospacedDigit()
                    .frame(minWidth: 30)
                    .focused(actif)
                    .accessibilityLabel("Quantité")
                Text(dernier.unite).font(.system(size: 13)).foregroundStyle(Theme.gris).accessibilityHidden(true)
            }
            .contentShape(Rectangle().inset(by: -8))
            .onTapGesture { actif.wrappedValue = true }
            pas(1, "plus", "Plus")
        }
        // Toujours à sa largeur : c'est le texte d'à côté qui se serre (le nombre et son unité se touchaient sur un iPhone moins large).
        .fixedSize()
        .background(Theme.carte, in: Capsule())
    }

    private func pas(_ sens: Int, _ symbole: String, _ nom: String) -> some View {
        Button {
            modele.pasDuDernier(sens)
            champ = modele.dernier?.champ ?? champ
            change()
        } label: {
            Image(systemName: symbole)
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(Theme.encre)
                .frame(width: 36, height: 42)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(nom)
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

/// Un aliment déjà mangé, trouvé par la recherche : le toucher ouvre le réglage de la portion ; « + » l'ajoute tel qu'il a été noté la
/// dernière fois, et devient une coche qui le retire.
struct LigneAjout: View {
    let ligne: ModeleAjout.Ligne
    let ouverte: Bool
    let ouvrir: () -> Void
    let basculer: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            PuceAliment(nom: ligne.nom)
            Button(action: ouvrir) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        if ligne.favori {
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
            .accessibilityHint(ouverte ? "Referme le réglage de la portion" : "Ouvre le réglage de la portion")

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
