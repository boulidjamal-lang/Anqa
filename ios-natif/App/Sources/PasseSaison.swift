import SwiftUI
import AskesisCoeur

/// Une couleur « #rrggbb » (celles des saisons).
private func couleurSaison(_ hexa: String) -> Color {
    Color(uiColor: UIColor(hexa: UInt32(hexa.dropFirst(), radix: 16) ?? 0x6366F1))
}

private func degradeSaison(_ s: Saison) -> LinearGradient {
    LinearGradient(colors: [couleurSaison(s.c1), couleurSaison(s.c2)], startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// Le symbole d'un défi de la semaine (le web en tire l'icône de son jeu).
private func symboleDefi(_ cle: String) -> String {
    switch cle {
    case "muscu": return "dumbbell.fill"
    case "journees": return "book.closed.fill"
    case "cardio": return "figure.run"
    case "eau": return "drop.fill"
    default: return "scalemass.fill"
    }
}

private func nombreFr(_ n: Int) -> String { JSONValeur.nombreFr(Double(n), decimales: 0) }

/// Les trois défis de la semaine et le palier, là où l'on s'entraîne : un toucher ouvre le passe de saison.
struct BandeauSaison: View {
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var modele: ModeleSaison?
    @State private var ouvert = false

    var body: some View {
        Group {
            if let modele {
                Button { ouvert = true } label: { contenu(modele.passe) }
                    .buttonStyle(.plain)
                    .sheet(isPresented: $ouvert) { FeuillePasseSaison(modele: modele) }
            } else {
                // Une vue vide n'apparaît jamais, et sa tâche ne partirait pas : l'emplacement du bandeau, le temps de le calculer.
                Color.clear.frame(height: 96)
            }
        }
        .task {
            guard modele == nil else { return }
            modele = ModeleSaison(application: application)
            if ["saison", "bilan-saison"].contains(demonstration ?? "") { ouvert = true }
        }
        .onChange(of: application.version) { _, _ in modele?.actualiser() }
    }

    private func contenu(_ p: PasseSaison) -> some View {
        let defis = p.semaine ?? []
        let suite = p.palier >= PasseSaisonRegles.paliers ? "dernier palier atteint" : "\(nombreFr(p.xpAvantSuivant)) XP avant le palier \(p.palier + 1)"
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text("\(p.palier)")
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.22), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Défis de la semaine").font(.headline)
                    Text("Saison \(p.saison.nom) · \(suite)").font(.caption).opacity(0.9)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).opacity(0.8)
            }
            if !defis.isEmpty {
                HStack(spacing: 8) {
                    ForEach(defis) { d in AnneauDefi(defi: d) }
                }
            }
        }
        .foregroundStyle(.white)
        .padding(14)
        .background(degradeSaison(p.saison), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Défis de la semaine : \(defis.filter(\.ok).count) sur \(defis.count). Saison \(p.saison.nom), palier \(p.palier), \(suite).")
        .accessibilityHint("Ouvre le passe de saison")
    }
}

private struct AnneauDefi: View {
    let defi: DefiSemaine

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.28), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: defi.but > 0 ? min(1, Double(defi.fait) / Double(defi.but)) : 0)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: defi.ok ? "checkmark" : symboleDefi(defi.cle)).font(.caption.weight(.bold))
            }
            .frame(width: 38, height: 38)
            Text(defi.court).font(.caption2.weight(.semibold)).lineLimit(1)
            Text(defi.ok ? "+\(PasseSaisonRegles.gainDefiSemaine) XP" : "\(defi.fait) / \(defi.but)")
                .font(.caption2).opacity(0.9).monospacedDigit().lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Le passe de saison : le palier, l'XP, la piste des 50 paliers, les défis de la semaine, les bilans.
struct FeuillePasseSaison: View {
    let modele: ModeleSaison
    @Environment(\.dismiss) private var fermer
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var bilan: BilanOuvert?

    private struct BilanOuvert: Identifiable {
        let id = UUID()
        let bilan: BilanSaison
    }

    var body: some View {
        let p = modele.passe
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    entete(p)
                    piste(p)
                    if let defis = p.semaine { defisDeLaSemaine(defis) }
                    bilans
                    Text("+\(PasseSaisonRegles.gainMuscu) XP par séance de muscu, +\(PasseSaisonRegles.gainCardio) par cardio, +\(PasseSaisonRegles.gainRecord) par record, +\(PasseSaisonRegles.gainJournee) par journée notée, +\(PasseSaisonRegles.gainEau) pour l'eau atteinte, +\(PasseSaisonRegles.gainPesee) par pesée, +\(PasseSaisonRegles.gainDefiSemaine) par défi de la semaine. Deux séances par jour comptent au plus, trois records. Chaque saison dure deux mois : les paliers repartent de zéro, les récompenses restent.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)
            }
            .background(Theme.fond)
            .navigationTitle("Passe de saison")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { fermer() }.fontWeight(.semibold) } }
            .sheet(item: $bilan) { o in FeuilleBilanSaison(bilan: o.bilan, nouvelle: false) }
            .task { if demonstration == "bilan-saison", let b = modele.bilan(p.saison) { bilan = BilanOuvert(bilan: b) } }
        }
    }

    private func entete(_ p: PasseSaison) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Palier").font(.caption.weight(.semibold)).opacity(0.85)
                    Text("\(p.palier)").font(.system(size: 52, weight: .heavy, design: .rounded)).monospacedDigit()
                    Text("sur \(PasseSaisonRegles.paliers)").font(.caption).opacity(0.85)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Saison \(p.saison.nom)").font(.headline)
                    Text("\(nombreFr(p.xp)) XP").font(.title3.weight(.bold)).monospacedDigit()
                    Text(p.reste > 1 ? "fin dans \(p.reste) j" : "dernier jour").font(.caption).opacity(0.9)
                }
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.28))
                    Capsule().fill(Color.white).frame(width: max(8, g.size.width * Double(p.pourcentage) / 100))
                }
            }
            .frame(height: 10)
            Text(p.palier >= PasseSaisonRegles.paliers
                 ? "Dernier palier atteint : bravo !"
                 : "Encore \(nombreFr(p.xpAvantSuivant)) XP pour le palier \(p.palier + 1)" + (p.prochaineRecompense.map { " · \($0.nom) au palier \($0.palier)" } ?? ""))
                .font(.footnote)
                .opacity(0.95)
        }
        .foregroundStyle(.white)
        .padding(18)
        .background(degradeSaison(p.saison), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// Les 50 paliers : ceux atteints pleins, le prochain cerclé, les récompenses marquées.
    private func piste(_ p: PasseSaison) -> some View {
        let colonnes = Array(repeating: GridItem(.flexible(), spacing: 5), count: 10)
        return VStack(alignment: .leading, spacing: 8) {
            Text("Les \(PasseSaisonRegles.paliers) paliers").font(.subheadline.weight(.semibold))
            LazyVGrid(columns: colonnes, spacing: 5) {
                ForEach(1...PasseSaisonRegles.paliers, id: \.self) { n in
                    let r = PasseSaisonRegles.recompenses.first { $0.palier == n }
                    ZStack {
                        Circle().fill(n <= p.palier ? couleurSaison(p.saison.c2) : Color.secondary.opacity(0.14))
                        if n == p.palier + 1 { Circle().stroke(couleurSaison(p.saison.c1), lineWidth: 2) }
                        if let r {
                            Image(systemName: r.sorte == .badge ? "trophy.fill" : "circle.hexagongrid.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(n <= p.palier ? Color.white : Color.orange)
                        } else {
                            Text("\(n)").font(.system(size: 10, weight: .semibold)).monospacedDigit()
                                .foregroundStyle(n <= p.palier ? Color.white : Color.secondary)
                        }
                    }
                    .aspectRatio(1, contentMode: .fit)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Palier \(n)\(r.map { " : " + $0.nom } ?? "")\(n <= p.palier ? ", atteint" : "")")
                }
            }
            Text(PasseSaisonRegles.recompenses.map { "\($0.palier) : \($0.nom.replacingOccurrences(of: "Cadre ", with: "cadre ").replacingOccurrences(of: "Badge ", with: "badge "))" }.joined(separator: " · "))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func defisDeLaSemaine(_ defis: [DefiSemaine]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Défis de la semaine").font(.subheadline.weight(.semibold))
                Spacer()
                Text("+\(PasseSaisonRegles.gainDefiSemaine) XP chacun").font(.caption).foregroundStyle(.secondary)
            }
            ForEach(defis) { d in
                HStack(spacing: 12) {
                    Image(systemName: d.ok ? "checkmark" : symboleDefi(d.cle))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(d.ok ? Theme.surAccent : Theme.accent)
                        .frame(width: 34, height: 34)
                        .background(d.ok ? Theme.accent : Theme.accent.opacity(0.14), in: Circle())
                    VStack(alignment: .leading, spacing: 5) {
                        Text(d.nom).font(.subheadline.weight(.semibold))
                        ProgressView(value: Double(d.fait), total: Double(max(1, d.but))).tint(Theme.accent)
                    }
                    Text(d.ok ? "+\(PasseSaisonRegles.gainDefiSemaine) XP" : "\(d.fait) / \(d.but)")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(d.ok ? Theme.accent : .secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(16)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var bilans: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Bilans de saison").font(.subheadline.weight(.semibold))
                Spacer()
                Text(modele.passees.isEmpty ? "ta saison en cours" : "en cours et passées").font(.caption).foregroundStyle(.secondary)
            }
            ForEach(modele.saisonsDuBilan) { x in
                Button {
                    if let b = modele.bilan(x.saison) { bilan = BilanOuvert(bilan: b) }
                } label: {
                    HStack {
                        Text(x.enCours ? x.saison.nom : "\(x.saison.nom) \(x.saison.annee)").font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("\(x.enCours ? "En cours · " : "")palier \(x.palier)").font(.caption).foregroundStyle(.secondary)
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if x.id != modele.saisonsDuBilan.last?.id { Divider() }
            }
        }
        .padding(16)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// Le bilan d'une saison : ce que chaque geste a rapporté, les récompenses. `nouvelle` : celui de la saison qui vient de se
/// terminer, montré une fois à l'ouverture de la suivante.
struct FeuilleBilanSaison: View {
    let bilan: BilanSaison
    let nouvelle: Bool
    @Environment(\.dismiss) private var fermer

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(bilan.enCours ? "Saison en cours" : "Saison terminée") · \(bilan.periode)").font(.caption.weight(.semibold)).opacity(0.9)
                        Text("Saison \(bilan.saison.nom) \(String(bilan.saison.annee))").font(.title2.weight(.bold))
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("\(bilan.palier)").font(.system(size: 48, weight: .heavy, design: .rounded)).monospacedDigit()
                            Text("palier sur \(PasseSaisonRegles.paliers) · \(nombreFr(bilan.xp)) XP").font(.subheadline)
                        }
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                    .background(degradeSaison(bilan.saison), in: RoundedRectangle(cornerRadius: 24, style: .continuous))

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(bilan.chiffres) { c in
                            VStack(alignment: .leading, spacing: 4) {
                                Image(systemName: c.symbole).font(.subheadline).foregroundStyle(Theme.accent)
                                Text(c.valeur).font(.system(size: 24, weight: .bold, design: .rounded)).monospacedDigit()
                                Text(c.libelle).font(.caption).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(Theme.carte, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .accessibilityElement(children: .combine)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Récompenses").font(.subheadline.weight(.semibold))
                        if bilan.recompenses.isEmpty {
                            Text("Aucune encore : la première (\(PasseSaisonRegles.recompenses[0].nom)) arrive au palier \(PasseSaisonRegles.recompenses[0].palier).")
                                .font(.footnote).foregroundStyle(.secondary)
                        } else {
                            ForEach(bilan.recompenses) { r in
                                Label(r.nom, systemImage: r.sorte == .badge ? "trophy.fill" : "circle.hexagongrid.fill").font(.subheadline)
                            }
                        }
                        if let p = bilan.prochaine { Text(p).font(.footnote).foregroundStyle(.secondary) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(Theme.carte, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

                    if nouvelle {
                        Text("La saison \(Saison.de(Jours.jour()).nom) commence : les paliers repartent de zéro, tes récompenses restent.")
                            .font(.footnote).foregroundStyle(.secondary)
                        Button { fermer() } label: { Text("C'est parti").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6) }
                            .buttonStyle(.borderedProminent)
                    }
                }
                .padding(16)
            }
            .background(Theme.fond)
            .navigationTitle("Bilan de saison")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { fermer() }.fontWeight(.semibold) } }
        }
    }
}

/// Dans Profil : le palier en une ligne, qui ouvre le passe de saison.
struct SectionPasseProfil: View {
    @Environment(Application.self) private var application
    @State private var modele: ModeleSaison?
    @State private var ouvert = false

    var body: some View {
        Section {
            if let modele {
                let p = modele.passe
                Button { ouvert = true } label: {
                    HStack(spacing: 14) {
                        Text("\(p.palier)")
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(width: 46, height: 46)
                            .background(degradeSaison(p.saison), in: Circle())
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text("Saison \(p.saison.nom)").font(.headline)
                                Spacer()
                                Text("\(nombreFr(p.xp)) XP").font(.subheadline.weight(.semibold)).monospacedDigit()
                            }
                            ProgressView(value: Double(p.pourcentage), total: 100).tint(couleurSaison(p.saison.c2))
                            Text(p.palier >= PasseSaisonRegles.paliers ? "Dernier palier atteint" : "\(nombreFr(p.xpAvantSuivant)) XP avant le palier \(p.palier + 1) · \(p.reste > 1 ? "fin dans \(p.reste) j" : "dernier jour")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .sheet(isPresented: $ouvert) { FeuillePasseSaison(modele: modele) }
            }
        } header: {
            Text("Passe de saison")
        }
        .task { if modele == nil { modele = ModeleSaison(application: application) } }
        .onChange(of: application.version) { _, _ in modele?.actualiser() }
    }
}

/// Le bilan de la saison qui vient de se terminer, montré une fois (sur Séance ou Profil), jamais pendant une séance.
private struct BilanEnAttente: ViewModifier {
    @Environment(Application.self) private var application
    @State private var modele: ModeleSaison?
    @State private var bilan: BilanSaison?

    func body(content: Content) -> some View {
        content
            .task { if modele == nil { modele = ModeleSaison(application: application); montrer() } }
            .onChange(of: application.version) { _, _ in modele?.actualiser(); montrer() }
            .sheet(item: Binding(get: { bilan.map { BilanAffiche(bilan: $0) } }, set: { if $0 == nil { bilan = nil } }), onDismiss: { modele?.bilanVu() }) { o in
                FeuilleBilanSaison(bilan: o.bilan, nouvelle: true)
            }
    }

    private struct BilanAffiche: Identifiable {
        var id: String { bilan.saison.id }
        let bilan: BilanSaison
    }

    private func montrer() {
        guard bilan == nil, let modele, let s = modele.bilanAMontrer, application.entrainement?.seance == nil, let b = modele.bilan(s) else { return }
        bilan = b
    }
}

extension View {
    func bilanDeSaisonEnAttente() -> some View { modifier(BilanEnAttente()) }
}
