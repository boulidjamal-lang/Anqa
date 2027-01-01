import SwiftUI
import AskesisCoeur

/// « Réglages musculation » : les jours de séance et leur programme ; le RIR, le repos par défaut et le pas de charge de chaque
/// matériel ; les seuils des zones de volume muscle par muscle.
struct FeuilleReglagesMuscu: View {
    enum Page: String, Identifiable {
        case jours, seance, zones
        var id: String { rawValue }
    }

    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @State private var modele: ModeleReglagesMuscu?
    /// Les jours de séance et le programme de chacun.
    @State private var seances: ModeleSeancesPrevues?
    @State private var page: Page
    @State private var confirmation = false
    @AppStorage(EcranAllume.cle) private var garderAllume = true

    init(page: Page = .zones) { _page = State(initialValue: page) }

    var body: some View {
        NavigationStack {
            Group {
                if let modele {
                    List {
                        Section {
                            Picker("Section", selection: $page) {
                                Text("Jours").tag(Page.jours)
                                Text("Séance").tag(Page.seance)
                                Text("Volume").tag(Page.zones)
                            }
                            .pickerStyle(.segmented)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                        }
                        switch page {
                        case .jours: if let seances { SectionsJoursDeSeance(modele: seances) }
                        case .seance: seance(modele)
                        case .zones: zones(modele)
                        }
                    }
                    .listStyle(.insetGrouped)
                } else {
                    AttenteDePage()
                }
            }
            .navigationTitle("Réglages musculation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fermer") {
                        fermerLeClavier()
                        fermer()
                    }
                    .fontWeight(.semibold)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { fermerLeClavier() }.fontWeight(.semibold)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .task {
            if modele == nil { modele = ModeleReglagesMuscu(application: application) }
            if seances == nil { seances = ModeleSeancesPrevues(application: application) }
        }
        .onChange(of: application.version) { _, _ in seances?.relire() }
    }

    // MARK: Zones

    @ViewBuilder
    private func zones(_ modele: ModeleReglagesMuscu) -> some View {
        Section {
            Text("Séries par semaine où commence chaque zone. Les valeurs par défaut conviennent à la plupart : ne change un muscle que s'il progresse avec moins ou récupère mal avec plus.")
                .font(.footnote)
                .foregroundStyle(Theme.gris)
            HStack(spacing: 6) {
                Text("Muscle").frame(maxWidth: .infinity, alignment: .leading)
                ForEach(ZonesVolume.ordre, id: \.self) { zone in
                    Text(Self.court(zone)).frame(width: 46)
                }
                Color.clear.frame(width: 28, height: 1)
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Theme.gris)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            ForEach(modele.zones) { ligne in
                LigneZoneReglage(ligne: ligne) { zone, valeur in modele.modifierZone(ligne.groupe, zone, valeur) } reinitialiser: { modele.reinitialiserZones(ligne.groupe) }
            }
        } footer: {
            if !modele.erreur.isEmpty { Text(modele.erreur).foregroundStyle(Theme.alerte) }
        }
        Section {
            Button("Revenir aux valeurs par défaut") { confirmation = true }
                .disabled(!modele.zonesPersonnalisees)
        }
        .confirmationDialog("Revenir aux valeurs par défaut pour tous les muscles ?", isPresented: $confirmation, titleVisibility: .visible) {
            Button("Réinitialiser", role: .destructive) { modele.reinitialiserZones() }
            Button("Annuler", role: .cancel) {}
        }
    }

    private static func court(_ zone: String) -> String {
        switch zone {
        case "mv": return "Entret."
        case "mev": return "Progr."
        case "mav": return "Idéal"
        default: return "Trop"
        }
    }

    // MARK: Séance

    @ViewBuilder
    private func seance(_ modele: ModeleReglagesMuscu) -> some View {
        Section {
            Toggle("Demander le RIR après chaque série", isOn: Binding(get: { modele.rirDemande }, set: { modele.demanderRir($0) }))
        } footer: {
            Text("Après chaque série cochée, une bande te demande combien de reps il te restait. Facultatif.")
        }
        Section {
            Picker("Repos par défaut", selection: Binding(get: { modele.reposDefaut }, set: { modele.choisirRepos($0) })) {
                ForEach(ModeleReglagesMuscu.repos, id: \.self) { s in Text(Self.duree(s)).tag(s) }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Repos entre les séries")
        } footer: {
            Text("Par défaut pour chaque exercice. En séance, ajuste un exercice avec −15 / +15 : il garde son repos la fois suivante.")
        }
        Section {
            Toggle("Garder l'écran allumé", isOn: $garderAllume)
        } footer: {
            Text("Pendant la séance, l'iPhone ne se verrouille pas entre deux séries.")
        }
        SectionEcranVerrouille()
        Section {
            ForEach(modele.increments) { ligne in
                LigneIncrementReglage(ligne: ligne) { modele.modifierIncrement(ligne.materiel, $0) }
            }
        } header: {
            Text("Incréments de charge")
        } footer: {
            Text("L'ajout proposé quand tu atteins le haut de ta plage sur toutes les séries. Haltères : le poids d'un haltère. 0 = pas de proposition pour ce matériel.")
        }
    }

    private static func duree(_ s: Int) -> String {
        s % 60 == 0 ? "\(s / 60) min" : "\(s / 60) min \(s % 60)"
    }
}

/// Un muscle : ses quatre seuils, et de quoi revenir aux valeurs par défaut.
private struct LigneZoneReglage: View {
    let ligne: ModeleReglagesMuscu.LigneZone
    let modifier: (String, String) -> Void
    let reinitialiser: () -> Void
    @State private var textes: [String: String] = [:]
    @FocusState private var focus: String?

    var body: some View {
        HStack(spacing: 6) {
            Text(ligne.nom)
                .font(.subheadline.weight(ligne.perso ? .bold : .regular))
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .frame(maxWidth: .infinity, alignment: .leading)
            ForEach(ZonesVolume.ordre, id: \.self) { zone in
                TextField("", text: Binding(get: { textes[zone] ?? String(ligne[zone]) }, set: { textes[zone] = $0 }))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .font(.subheadline.monospacedDigit())
                    .frame(width: 46, height: 34)
                    .background(Theme.champ, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(TeintesZones.fond(zone), lineWidth: 1.5))
                    .focused($focus, equals: zone)
                    .onSubmit { valider(zone) }
                    .accessibilityLabel("\(ligne.nom) : \(libelle(zone))")
            }
            if ligne.perso {
                Button { reinitialiser(); textes = [:] } label: { Image(systemName: "arrow.counterclockwise").toucherLarge(8) }
                    .buttonStyle(.borderless)
                    .frame(width: 28)
                    .accessibilityLabel("Valeurs par défaut pour \(ligne.nom)")
            } else {
                Color.clear.frame(width: 28, height: 1)
            }
        }
        .onChange(of: focus) { ancien, _ in if let ancien { valider(ancien) } }
        .onDisappear { for zone in textes.keys { valider(zone) } }
        .onChange(of: ligne) { _, _ in textes = [:] }
    }

    private func libelle(_ zone: String) -> String { ZonesVolume.infos[zone]?.nom ?? zone }

    private func valider(_ zone: String) {
        guard let t = textes[zone] else { return }
        textes[zone] = nil
        if t != String(ligne[zone]) { modifier(zone, t) }
    }
}

private struct LigneIncrementReglage: View {
    let ligne: ModeleReglagesMuscu.LigneIncrement
    let modifier: (String) -> Void
    @State private var texte: String?
    @FocusState private var focus: Bool

    private var affiche: String { JSONValeur.chaineJS(ligne.valeur).replacingOccurrences(of: ".", with: ",") }

    var body: some View {
        HStack {
            Text(ligne.nom)
            Spacer()
            TextField("", text: Binding(get: { texte ?? affiche }, set: { texte = $0 }))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 70)
                .focused($focus)
                .onSubmit(valider)
                .accessibilityLabel("Incrément \(ligne.nom) en kilos")
            Text("kg").foregroundStyle(Theme.gris)
        }
        .onChange(of: focus) { _, actif in if !actif { valider() } }
        .onDisappear(perform: valider)
        .onChange(of: ligne) { _, _ in texte = nil }
    }

    private func valider() {
        guard let t = texte else { return }
        texte = nil
        if t != affiche { modifier(t) }
    }
}
