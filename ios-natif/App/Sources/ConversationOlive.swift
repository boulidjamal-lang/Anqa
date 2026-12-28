import SwiftUI
import AskesisCoeur

/// La conversation avec Hector, la même dans toute l'app (sa carte de Jour, l'analyse d'une période dans Progrès), gardée tant que
/// l'app est ouverte sur ce compte.
@MainActor
@Observable
final class DiscussionHector {
    private(set) var modele: ModeleOlive?
    @ObservationIgnored private var commenceeLe = ""
    /// Sa feuille est à l'écran.
    var ouverte = false

    /// Ouvre la conversation ; Hector connaît la journée telle qu'elle est maintenant.
    func ouvrir(_ application: Application, jour: ModeleRepas) {
        _ = conversation(application, jour)
        ouverte = true
    }

    /// Hector analyse la période affichée dans Progrès : la question part toute seule, et on en reparle dans le fil.
    func analyser(_ application: Application, periode: ModeleProgres) {
        guard let demande = periode.demandeAnalyse() else { return }
        let modele = conversation(application, ModeleRepas(application: application))
        ouverte = true
        Task {
            await modele.demander(demande.question, demande.preparation) { try await application.reponseOlive($0, tache: "periode") }
        }
    }

    /// Une question toute prête (le conseil de Progrès) : elle part toute seule, et la réponse arrive dans le fil.
    func demander(_ application: Application, _ question: String) {
        let modele = conversation(application, ModeleRepas(application: application))
        ouverte = true
        Task { await modele.envoyer(question) }
    }

    /// La conversation du jour : le lendemain, une nouvelle commence (celle de la veille parlait d'une autre journée).
    private func conversation(_ application: Application, _ jour: ModeleRepas) -> ModeleOlive {
        let contexte = Self.contexte(application, jour), aujourdHui = application.aujourdHui()
        if let modele, commenceeLe == aujourdHui {
            modele.mettreAJour(contexte)
            return modele
        }
        commenceeLe = aujourdHui
        let nouvelle = ModeleOlive(contexte: contexte, graine: Self.graineDuJour(application),
                                   ouvrirConversation: { salut, proposer in await application.conversationOlive(contexte, salut: salut, proposer: proposer) },
                                   noter: { p in
                                       // Ce qu'Hector a proposé, noté au repas du jour dit quand on touche « Ajouter ».
                                       guard let depot = application.depot else { return false }
                                       depot.ajouterAliment(p.aliment, jour: Jours.decaler(application.aujourdHui(), -p.ilYa), repas: p.repas)
                                       return true
                                   },
                                   relire: { Self.contexte(application, ModeleRepas(application: application)) }) { consigne in
            try await application.reponseOlive(consigne)
        }
        modele = nouvelle
        return nouvelle
    }

    /// Ce qu'Hector sait de la journée : calories, protéines, repas notés, pas, eau, séance prévue, série de jours.
    static func contexte(_ application: Application, _ jour: ModeleRepas) -> OliveParle.Contexte {
        let heure = Calendar.current.component(.hour, from: application.maintenant)
        let serie = application.depot.map { Calculs(coffre: $0.coffre, aujourdHui: application.aujourdHui()).chiffresVitrine().dAffilee } ?? 0
        return OliveParle.Contexte(pseudo: application.pseudo, heure: heure,
                                   kcalMange: jour.totaux.kcal, kcalCible: jour.cibles.cible,
                                   proteinesMange: jour.totaux.proteines, proteinesCible: jour.cibles.proteines,
                                   repasNotes: jour.sections.filter { !$0.aliments.isEmpty }.map(\.titre), repasTotal: jour.sections.count,
                                   pas: jour.pas.nombre, eauBue: jour.eau.bu, eauBesoin: jour.eau.besoin,
                                   seancePrevue: jour.seancePrevueHeros?.moment, serie: serie, marge: jour.cibles.marge)
    }

    /// La tournure du salut d'Hector : le jour de l'année (elle change d'un jour à l'autre, pas à chaque ouverture).
    static func graineDuJour(_ application: Application) -> Int { Calendar.current.ordinality(of: .day, in: .year, for: application.maintenant) ?? 0 }
}

/// Discuter avec Hector : ses bulles à gauche (avec sa tête casquée), les tiennes à droite en corail, des questions toutes prêtes au
/// début, et le champ pour lui écrire en bas. Elle répond par l'IA choisie dans Profil, en connaissant ta journée.
struct FeuilleOlive: View {
    let modele: ModeleOlive
    @Environment(\.dismiss) private var fermer
    @Environment(\.colorScheme) private var schema
    @State private var texte = ""
    @FocusState private var champActif: Bool

    var body: some View {
        NavigationStack {
            ScrollViewReader { defilement in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(modele.messages) { m in
                            BulleMessage(message: m).id(m.id)
                        }
                        if modele.reflechit {
                            OliveEcrit().id("ecrit")
                        }
                        // Une carte par aliment proposé, toujours en dessous : chacune se valide ou s'annule pour elle-même.
                        ForEach(modele.propositions, id: \.cleDeCarte) { p in
                            CarteAjoutOlive(proposition: p, regler: { modele.ajusterProposition(p.id, $0) }, taper: { modele.changerProposition(p.id, grammes: $0) }, ajouter: { withAnimation(.snappy) { modele.confirmerProposition(p.id) } },
                                            annuler: { withAnimation(.snappy) { modele.annulerProposition(p.id) } })
                                .transition(.scale(scale: 0.95).combined(with: .opacity))
                        }
                        if !modele.suggestions.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(modele.suggestions, id: \.self) { s in
                                    Button { envoyer(s) } label: {
                                        Text(s)
                                            .font(.system(size: 15, weight: .bold, design: .rounded))
                                            .foregroundStyle(Theme.accent)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 9)
                                            .background(Theme.carte, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.leading, 46)
                            .transition(.opacity)
                        }
                    }
                    .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)
                .background(Theme.fond.ignoresSafeArea())
                .onChange(of: modele.messages.count) { _, _ in suivre(defilement) }
                .onChange(of: modele.reflechit) { _, oui in
                    if oui { suivre(defilement) }
                }
                .onChange(of: modele.propositions.map(\.id)) { avant, ids in
                    // De nouvelles cartes : le clavier se range, il les cacherait.
                    if ids.contains(where: { !avant.contains($0) }) { champActif = false }
                    suivre(defilement)
                }
            }
            .safeAreaInset(edge: .bottom) { saisie }
            .navigationTitle("Hector")
            .navigationBarTitleDisplayMode(.inline)
            // Une barre pleine : les bulles défilent dessous sans brouiller son nom.
            .toolbarBackground(Theme.fond, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            // En clair, iOS passe la barre en blanc sur noir dès qu'une bulle foncée défile dessous ; ici son fond est plein : elle garde
            // le thème. En sombre, rien à lui dire (et le lui dire blanchirait « Fermer »).
            .toolbarColorScheme(schema == .light ? .light : nil, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 8) {
                        Olive(humeur: .contente, taille: 34, immobile: true)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Hector").font(.system(size: 16, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre)
                            Text(modele.reflechit ? "écrit…" : "ton coach").font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(Theme.gris)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .environment(\.colorScheme, schema)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { fermer() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationBackground(Theme.fond)
    }

    /// Garde la fin de la conversation à l'écran. Quand des cartes attendent, le dernier message se place en haut : elles se
    /// voient dessous, au lieu de passer sous le champ.
    private func suivre(_ defilement: ScrollViewProxy) {
        withAnimation(.snappy) {
            if !modele.propositions.isEmpty {
                defilement.scrollTo(modele.messages.last?.id, anchor: .top)
            } else if modele.reflechit {
                defilement.scrollTo("ecrit", anchor: .bottom)
            } else {
                defilement.scrollTo(modele.messages.last?.id, anchor: .bottom)
            }
        }
    }

    private var saisie: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Écris à Hector…", text: $texte, axis: .vertical)
                .lineLimit(1...5)
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .focused($champActif)
                .submitLabel(.send)
                .onSubmit { envoyer(texte) }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .carteOlive(22)
            Button { envoyer(texte) } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(Theme.corail, in: Circle())
                    .background(Circle().fill(Theme.corailOmbre).offset(y: 3))
            }
            .buttonStyle(.plain)
            .disabled(texte.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || modele.reflechit)
            .opacity(texte.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || modele.reflechit ? 0.45 : 1)
            .accessibilityLabel("Envoyer à Hector")
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(Theme.fond)
    }

    private func envoyer(_ message: String) {
        let t = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !modele.reflechit else { return }
        texte = ""
        Task { await modele.envoyer(t) }
    }
}

private extension PropositionAjout {
    /// Une clé à elle dans la page : les messages sont numérotés aussi, le défilement les confondrait.
    var cleDeCarte: String { "ajout-\(id)" }
}

/// Ce qu'Hector propose d'ajouter : l'aliment, la quantité, le repas, les calories et les macros, et deux boutons. Rien
/// n'est noté sans « Ajouter ».
private struct CarteAjoutOlive: View {
    let proposition: PropositionAjout
    /// − (−1) ou + (+1) sur la quantité ; la quantité tapée au clavier.
    let regler: (Double) -> Void
    let taper: (Double) -> Void
    let ajouter: () -> Void
    let annuler: () -> Void
    @State private var saisie = false
    @State private var texte = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                PlusOlive(taille: 26)
                Text("À ajouter au \(proposition.destination)")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.gris)
            }
            Text(proposition.nom)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.encre)
            HStack(spacing: 8) {
                RondReglage(symbole: "minus", libelle: "Moins de \(proposition.nom)") { regler(-1) }
                Button { texte = ""; saisie = true } label: {
                    Text(proposition.quantite)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.encre)
                        .contentTransition(.numericText())
                        .frame(minHeight: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Touche pour taper la quantité")
                RondReglage(symbole: "plus", libelle: "Plus de \(proposition.nom)") { regler(1) }
            }
            .alert("Quantité en grammes", isPresented: $saisie) {
                TextField("\(ModeleRepas.nombre(proposition.grammes))", text: $texte).keyboardType(.numberPad)
                Button("OK") { if let g = Double(texte.replacingOccurrences(of: ",", with: ".")) { taper(g) } }
                Button("Annuler", role: .cancel) {}
            }
            Text("\(proposition.macros) · \(proposition.origine)")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.gris)
            HStack(spacing: 10) {
                Button("Ajouter", action: ajouter)
                    .buttonStyle(BoutonOlive())
                    .accessibilityLabel("Ajouter " + proposition.nom)
                Button(action: annuler) {
                    Text("Annuler")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.gris)
                        .padding(.horizontal, 18)
                        .frame(height: 50)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Annuler " + proposition.nom)
            }
            .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .carteOlive(22)
        .padding(.leading, 46)
        .accessibilityElement(children: .contain)
    }
}

/// Une bulle de la conversation : Hector à gauche sur son ocre pâle, toi à droite en corail.
private struct BulleMessage: View {
    let message: ModeleOlive.Message

    var body: some View {
        if message.deMoi {
            HStack {
                Spacer(minLength: 48)
                Text(message.texte)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 11)
                    .background(Theme.corail, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .textSelection(.enabled)
            }
        } else {
            HStack(alignment: .bottom, spacing: 8) {
                Olive(humeur: message.erreur ? .concentree : .contente, taille: 38, immobile: true)
                Text(message.texte)
                    .font(.system(size: 16, weight: message.erreur ? .medium : .semibold, design: .rounded))
                    .italic(message.erreur)
                    .foregroundStyle(message.erreur ? Theme.gris : Theme.encre)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 11)
                    .tuilePastel(message.erreur ? .sable : .hector, rayon: 22)
                    .textSelection(.enabled)
                Spacer(minLength: 32)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Hector : " + message.texte)
        }
    }
}

/// Hector écrit : trois points qui sautillent à côté de lui.
private struct OliveEcrit: View {
    @State private var phase = 0
    @Environment(\.accessibilityReduceMotion) private var reduire

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Olive(humeur: .concentree, taille: 38)
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(Theme.encre.opacity(0.6))
                        .frame(width: 8, height: 8)
                        .offset(y: !reduire && phase == i ? -4 : 0)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 15)
            .tuilePastel(.hector, rayon: 22)
            Spacer()
        }
        .accessibilityLabel("Hector écrit")
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(260))
                withAnimation(.easeInOut(duration: 0.22)) { phase = (phase + 1) % 3 }
            }
        }
    }
}

/// Le bouton rond qui ouvre la conversation, dans la carte d'Hector.
struct BoutonDiscuterOlive: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(Theme.corail, in: Circle())
                .background(Circle().fill(Theme.corailOmbre).offset(y: 3))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Discuter avec Hector")
    }
}
