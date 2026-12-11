import SwiftUI
import UIKit
import AskesisCoeur

/// « Repas du jour » : l'objectif, ce qui a été mangé, les quatre repas.
struct EcranRepas: View {
    @Environment(Application.self) private var application
    @Environment(\.scenePhase) private var phase
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var modele: ModeleRepas?
    /// La feuille d'ajout, ouverte sur un repas.
    @State private var ajout: ModeleAjout?
    /// La quantité d'un aliment noté, en cours de modification.
    @State private var quantite: EditionQuantite?
    /// Les ingrédients d'un aliment venu d'une recette, à régler.
    @State private var ingredients: IngredientsOuverts?
    @State private var icone: IconeOuverte?
    /// La pesée, les pas ou une quantité d'eau, en cours de saisie.
    @State private var saisie: SaisieRapide?
    /// « Ta journée » : d'où vient l'objectif.
    @State private var journee = false
    @State private var touches = 0
    /// Ce que dit le coach du jour, et le dernier message écrit à l'écran.
    @State private var constats: [ConstatCoach] = []
    @State private var coachEcrit = ""
    /// La fiche d'une recette ouverte depuis le coach.
    @State private var recetteCoach: RecetteDuCoach?

    var body: some View {
        NavigationStack {
            Group {
                if let modele {
                    contenu(modele)
                } else {
                    ProgressView()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .task {
            if modele == nil {
                let ecran = ModeleRepas(application: application)
                modele = ecran
                // Pour les captures : la feuille d'ajout ouverte sur le dîner.
                if ["ajout", "portion", "manuel", "recherche", "trouve", "code", "recettes", "idees", "fiche-recette", "editeur-recette", "analyse", "analyse-saisie"].contains(demonstration ?? "") {
                    ajout = ModeleAjout(application: application, jour: ecran.jour, repas: "dinner")
                }
                // … ou la quantité du premier aliment du déjeuner.
                if demonstration == "quantite" { quantite = ecran.edition(repas: "lunch", rang: 0) }
                // … ou la pesée du jour.
                if demonstration == "pesee" { saisie = ecran.saisie(.poids) }
                if demonstration == "journee" || demonstration == "analyse-journee" { journee = true }
                // … ou la carte « Premiers pas », au début.
                if demonstration == "premiers-pas" {
                    application.depot?.enregistrerPremiersPas(interets: PremiersPas.interets, masque: false)
                    ecran.rafraichir()
                }
                // … ou les ingrédients d'une portion de recette, notée au dîner.
                if demonstration == "ingredients" {
                    application.noterPortion(recette: "demo-porridge", jour: ecran.jour, repas: "dinner")
                    ecran.rafraichir()
                    let n = ecran.sections.first { $0.id == "dinner" }?.aliments.count ?? 1
                    ingredients = IngredientsOuverts(repas: "dinner", rang: n - 1)
                }
            }
        }
        .onChange(of: application.version) { _, _ in modele?.rafraichir() }
        .onChange(of: phase) { _, nouvelle in
            if nouvelle == .active { modele?.rafraichir() }
        }
    }

    @ViewBuilder
    private func contenu(_ modele: ModeleRepas) -> some View {
        ScrollViewReader { defilement in
            liste(modele)
                .task {
                    // Pour les captures : le bas de l'écran (l'eau, les pas, la pesée).
                    guard demonstration == "suivi" || demonstration == "coach" else { return }
                    try? await Task.sleep(for: .milliseconds(demonstration == "coach" ? 900 : 400))
                    if demonstration == "coach" { defilement.scrollTo("coach", anchor: .top) } else { defilement.scrollTo("suivi", anchor: .bottom) }
                }
        }
    }

    @ViewBuilder
    private func liste(_ modele: ModeleRepas) -> some View {
        List {
            // Les premiers pas, tant qu'ils ne sont pas masqués : des étapes qui se cochent toutes seules.
            if let premiersPas = modele.premiersPas {
                Section {
                    CartePremiersPas(premiersPas: premiersPas, masquer: { withAnimation { modele.masquerPremiersPas() } }, faire: { fairePremierPas($0, modele) })
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }
            // La semaine du jour affiché (un anneau par jour), puis le résumé du jour : anneaux, ce qu'il reste, les macros.
            Section {
                SemaineRepas(modele: modele)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            Section {
                ResumeRepas(modele: modele, detail: { journee = true }, macro: { application.progresDemande = "repas" }, profil: { application.rappelTouche = "profil" })
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            // Le coach du jour : un conseil d'après la journée, la semaine, les séances et le poids.
            if !constats.isEmpty {
                Section {
                    CarteCoach(constats: constats, dejaEcrit: $coachEcrit) { agirCoach($0, modele) }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .id("coach")
                }
            }
            // Pas, hydratation (la gourde) et poids, en roulette.
            Section {
                RouletteCartesRepas(modele: modele) { mode in
                    // La pesée est toujours celle d'aujourd'hui : elle ne se propose pas sur un autre jour.
                    if mode != .poids || modele.estAujourdHui { saisie = modele.saisie(mode) }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .id("suivi")
            }
            ForEach(modele.sections) { section in
                Section {
                    if let donnees = section.photo, let image = UIImage(data: donnees) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity, minHeight: 120, maxHeight: 140)
                            .clipped()
                            .listRowInsets(EdgeInsets())
                            .accessibilityLabel("Photo du repas")
                    }
                    ForEach(section.aliments) { aliment in
                        ligne(aliment, modele)
                    }
                    Button {
                        ajout = ModeleAjout(application: application, jour: modele.jour, repas: section.id)
                    } label: {
                        Label("Ajouter", systemImage: "plus")
                    }
                } header: {
                    HStack {
                        Text(section.titre)
                        Spacer()
                        if section.kcal > 0 {
                            Text("\(ModeleRepas.nombre(section.kcal)) kcal").monospacedDigit()
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, 8, for: .scrollContent)
        .toolbar {
            ToolbarItem(placement: .principal) {
                HStack(spacing: 14) {
                    Button { modele.reculer() } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel("Jour précédent")
                    VStack(spacing: 1) {
                        Text(modele.titre).font(.headline)
                        if !modele.sousTitre.isEmpty {
                            Text(modele.sousTitre).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .frame(minWidth: 150)
                    .accessibilityElement(children: .combine)
                    Button { modele.avancer() } label: { Image(systemName: "chevron.right") }
                        .accessibilityLabel("Jour suivant")
                }
            }
            ToolbarItem(placement: .topBarLeading) {
                if !modele.estAujourdHui {
                    Button("Aujourd'hui") { modele.revenirAujourdHui() }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                TemoinSynchro(synchro: application.synchro)
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let annulation = modele.annulation {
                HStack(spacing: 12) {
                    Text(annulation.texte).font(.subheadline).lineLimit(1)
                    Spacer()
                    Button("Annuler") {
                        withAnimation { modele.annuler() }
                    }
                    .fontWeight(.semibold)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(.regularMaterial, in: Capsule())
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: annulation) {
                    // L'annulation reste proposée quelques secondes, puis s'efface.
                    try? await Task.sleep(for: .seconds(6))
                    if !Task.isCancelled { withAnimation { modele.oublierAnnulation() } }
                }
            }
        }
        .animation(.default, value: modele.annulation)
        .sheet(item: $ajout) { feuille in
            FeuilleAjout(modele: feuille, ecran: modele)
        }
        .sheet(item: $icone) { o in FeuilleIconeAliment(ouverte: o) }
        .sheet(item: $quantite) { fiche in
            FicheQuantite(fiche: fiche, modele: modele)
        }
        .sheet(item: $ingredients) { ouvert in
            FicheIngredients(repas: ouvert.repas, rang: ouvert.rang, modele: modele)
        }
        .sheet(item: $saisie) { rapide in
            FeuilleSaisieRapide(saisie: rapide, modele: modele)
        }
        .sheet(item: $recetteCoach) { r in
            FicheRecette(modele: r.modele) { recetteCoach = nil }
        }
        // Le conseil se recalcule quand les données bougent, et chaque minute (il dépend de l'heure : petit-déjeuner avant 11 h, eau dès 16 h…).
        .task(id: modele.donnees) { constats = modele.constatsCoach() }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                if !Task.isCancelled { constats = modele.constatsCoach() }
            }
        }
        .sheet(isPresented: $journee) {
            FeuilleJournee(modele: modele)
        }
        .alert("Hydratation", isPresented: Binding(get: { modele.message != nil }, set: { _ in })) {
            Button("OK", role: .cancel) { modele.oublierMessage() }
        } message: {
            Text(modele.message ?? "")
        }
        .sensoryFeedback(.impact(weight: .light), trigger: touches)
    }

    /// Le bouton « Faire › » d'une étape des premiers pas.
    private func fairePremierPas(_ cle: String, _ modele: ModeleRepas) {
        switch cle {
        case "repas":
            let heure = Calendar.current.component(.hour, from: Date(timeIntervalSince1970: application.horloge()))
            ajout = ModeleAjout(application: application, jour: modele.jour, repas: Calculs.repasDuMoment(heure: heure))
        case "pas":
            saisie = modele.saisie(.pas)
        case "muscu":
            application.seanceDemandee = "muscu"
        case "cardio":
            application.seanceDemandee = "cardio"
        default:
            break
        }
    }

    /// Ce que fait chaque bouton du coach.
    private func agirCoach(_ action: ActionCoach, _ modele: ModeleRepas) {
        switch action.geste {
        case .ajouterAuRepas(let repas):
            ajout = ModeleAjout(application: application, jour: modele.jour, repas: repas)
        case .recette(let id, let repas):
            let recettes = ModeleRecettes(application: application, jour: modele.jour, repas: repas)
            recettes.ouvrirFiche(id.chaineJS)
            if recettes.fiche != nil { recetteCoach = RecetteDuCoach(modele: recettes) }
        case .boireEau(let ml):
            modele.ajouterEau(Double(ml))
            touches += 1
        case .apercuProgramme(let id):
            application.seanceDemandee = "programme:" + id.chaineJS
        case .retirerSeanceDuJour:
            ModeleSeancesPrevues(application: application).definirSeanceDuJour(false)
            modele.rafraichir()
        case .voirMuscles:
            application.progresDemande = "muscu"
        case .noterCardio:
            application.seanceDemandee = "cardio"
        case .peser:
            if modele.estAujourdHui { saisie = modele.saisie(.poids) }
        }
    }

    /// Un aliment noté. Le toucher : sa quantité. Glisser : le dupliquer (vers la droite), le retirer (vers la gauche).
    /// Un appui long montre les trois.
    private func ligne(_ aliment: ModeleRepas.Aliment, _ modele: ModeleRepas) -> some View {
        Button {
            // Un aliment venu d'une recette : son poids découle de ses ingrédients, qu'on règle un à un.
            if aliment.ingredients.isEmpty {
                quantite = modele.edition(repas: aliment.repas, rang: aliment.rang)
            } else {
                ingredients = IngredientsOuverts(repas: aliment.repas, rang: aliment.rang)
            }
        } label: {
            LigneAliment(aliment: aliment).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(aliment.ingredients.isEmpty ? "Modifie la quantité" : "Règle le poids des ingrédients")
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                withAnimation { modele.retirer(repas: aliment.repas, rang: aliment.rang) }
            } label: {
                Label("Retirer", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                dupliquer(aliment, modele)
            } label: {
                Label("Dupliquer", systemImage: "plus.square.on.square")
            }
            .tint(Theme.accent)
        }
        .contextMenu {
            if aliment.ingredients.isEmpty {
                Button {
                    quantite = modele.edition(repas: aliment.repas, rang: aliment.rang)
                } label: {
                    Label("Modifier la quantité", systemImage: "scalemass")
                }
            } else {
                Button {
                    ingredients = IngredientsOuverts(repas: aliment.repas, rang: aliment.rang)
                } label: {
                    Label("Régler les ingrédients", systemImage: "list.bullet")
                }
            }
            Button {
                dupliquer(aliment, modele)
            } label: {
                Label("Dupliquer", systemImage: "plus.square.on.square")
            }
            Button {
                icone = IconeOuverte(nom: aliment.nom)
            } label: {
                Label("Changer l'icône", systemImage: "face.smiling")
            }
            Button(role: .destructive) {
                withAnimation { modele.retirer(repas: aliment.repas, rang: aliment.rang) }
            } label: {
                Label("Retirer", systemImage: "trash")
            }
        }
    }

    private func dupliquer(_ aliment: ModeleRepas.Aliment, _ modele: ModeleRepas) {
        withAnimation { modele.dupliquer(repas: aliment.repas, rang: aliment.rang) }
        touches += 1
    }
}

/// L'état de la synchronisation, en un symbole.
struct TemoinSynchro: View {
    let synchro: Application.Synchro

    var body: some View {
        switch synchro {
        case .aJour:
            Image(systemName: "checkmark.icloud").foregroundStyle(.secondary).accessibilityLabel("Tout est enregistré")
        case .enCours:
            ProgressView().accessibilityLabel("Synchronisation en cours")
        case .enAttente:
            Image(systemName: "icloud.slash").foregroundStyle(.secondary).accessibilityLabel("Hors ligne : en attente d'envoi")
        case .erreur:
            Image(systemName: "exclamationmark.icloud").foregroundStyle(Theme.alerte).accessibilityLabel("La synchronisation a échoué")
        }
    }
}

/// Ce qu'il reste à manger, ce qui a été mangé, et les protéines, glucides et lipides face à leur objectif.
struct Resume: View {
    let modele: ModeleRepas
    /// Ouvre « Ta journée » : d'où vient l'objectif.
    let detail: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(modele.reste >= 0 ? "Reste" : "Dépassé de")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(ModeleRepas.nombre(abs(modele.reste)))
                            .font(.system(size: 46, weight: .bold, design: .rounded))
                            .contentTransition(.numericText())
                            .foregroundStyle(modele.reste >= 0 ? Color.primary : Theme.alerte)
                        Text("kcal")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    Text("\(ModeleRepas.nombre(modele.totaux.kcal)) mangées sur \(ModeleRepas.nombre(modele.cibles.cible))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer(minLength: 12)
                Anneau(avancement: modele.avancement, depasse: modele.reste < 0)
                    .frame(width: 72, height: 72)
            }
            .accessibilityElement(children: .combine)

            HStack(spacing: 14) {
                BarreMacro(nom: "Protéines", mange: modele.totaux.proteines, objectif: modele.cibles.proteines, couleur: Theme.proteines)
                BarreMacro(nom: "Glucides", mange: modele.totaux.glucides, objectif: modele.cibles.glucides, couleur: Theme.glucides)
                BarreMacro(nom: "Lipides", mange: modele.totaux.lipides, objectif: modele.cibles.lipides, couleur: Theme.lipides)
            }

            if let prevue = modele.cibles.seancePrevue, modele.cibles.prevueObjectif > 0 {
                Label("Séance prévue\(prevue.programmeNom?.texte.map { " (\($0))" } ?? "") : \(ModeleRepas.nombre(modele.cibles.prevueObjectif)) kcal déjà comptées dans l'objectif.", systemImage: "dumbbell.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Button(action: detail) {
                HStack(spacing: 4) {
                    Text(modele.depense).monospacedDigit()
                    Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.accent)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Montre d'où vient l'objectif du jour")
        }
        .padding(18)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct Anneau: View {
    let avancement: Double
    let depasse: Bool

    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.08), lineWidth: 9)
            Circle()
                .trim(from: 0, to: max(0.001, avancement))
                .stroke(depasse ? Theme.alerte : Theme.accent, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.5), value: avancement)
            Text("\(Int((avancement * 100).rounded()))\u{a0}%")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
        }
        .accessibilityHidden(true)
    }
}

struct BarreMacro: View {
    let nom: String
    let mange: Double
    let objectif: Double
    let couleur: Color

    private var part: Double { objectif > 0 ? min(1, max(0, mange / objectif)) : 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(nom).font(.caption).foregroundStyle(.secondary)
            GeometryReader { geometrie in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.08))
                    Capsule().fill(couleur).frame(width: max(4, geometrie.size.width * part))
                }
            }
            .frame(height: 6)
            Text("\(ModeleRepas.nombre(mange)) / \(ModeleRepas.nombre(objectif))\u{a0}g")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(nom) : \(ModeleRepas.nombre(mange)) grammes sur \(ModeleRepas.nombre(objectif))")
    }
}

/// L'aliment d'une recette dont on règle les ingrédients : son repas et son rang.
struct IngredientsOuverts: Identifiable {
    let repas: String
    let rang: Int
    var id: String { "\(repas)-\(rang)" }
}

struct LigneAliment: View {
    let aliment: ModeleRepas.Aliment

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            PuceAliment(nom: aliment.nom)
            VStack(alignment: .leading, spacing: 2) {
                Text(aliment.nom)
                if !aliment.quantite.isEmpty {
                    Text(aliment.quantite).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 12)
            Text("\(ModeleRepas.nombre(aliment.kcal)) kcal")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
