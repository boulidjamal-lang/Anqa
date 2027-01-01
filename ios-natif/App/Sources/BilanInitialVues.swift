import SwiftUI
import AskesisCoeur

/// Le profil d'un nouveau compte : ce qu'on veut, soi, son quotidien, ce qu'on veut suivre, puis l'objectif expliqué ligne par ligne.
/// Chaque question dit à quoi elle sert. Tout se change ensuite dans Mon profil (`modal-bienvenue`).
struct FeuilleBilanInitial: View {
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var modele: ModeleBilanInitial?
    @FocusState private var champ: Champ?

    private enum Champ { case age, taille, poids, vise }

    var body: some View {
        Group {
            if let modele { contenu(modele) } else { AttenteDePage() }
        }
        .background(Theme.fond.ignoresSafeArea())
        .interactiveDismissDisabled()
        .task {
            guard modele == nil else { return }
            let m = ModeleBilanInitial(application: application)
            preparerDemonstration(m)
            modele = m
        }
    }

    private func contenu(_ modele: ModeleBilanInitial) -> some View {
        VStack(spacing: 0) {
            avancement(modele)
            ScrollViewReader { page in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        switch modele.etape {
                        case 1: but(modele)
                        case 2: toi(modele)
                        case 3: quotidien(modele)
                        case 4: suivi(modele)
                        default: resultat(modele)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 20)
                    .id("haut")
                }
                .scrollDismissesKeyboard(.interactively)
                // Chaque étape commence par son début.
                .onChange(of: modele.etape) { _, _ in page.scrollTo("haut", anchor: .top) }
            }
            pied(modele)
        }
    }

    /// La barre, l'étape, et le retour à la question d'avant.
    private func avancement(_ modele: ModeleBilanInitial) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            ProgressView(value: modele.avancement)
                .tint(Theme.olive)
                .animation(.easeOut(duration: 0.3), value: modele.avancement)
            HStack {
                Text(modele.libelleEtape).font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.gris)
                Spacer()
                if modele.etape > 1 {
                    Button {
                        champ = nil
                        withAnimation(.snappy) { modele.aller(modele.etape - 1) }
                    } label: {
                        Text("Retour").font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.accent).toucherLarge()
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(minHeight: 24)
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
    }

    private func pied(_ modele: ModeleBilanInitial) -> some View {
        VStack(spacing: 9) {
            if !modele.erreur.isEmpty {
                Text(modele.erreur).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.alerte).frame(maxWidth: .infinity, alignment: .leading)
            }
            Button {
                champ = nil
                if modele.etape == ModeleBilanInitial.derniere { modele.terminer() } else { withAnimation(.snappy) { modele.aller(modele.etape + 1) } }
            } label: {
                Text(modele.etape == ModeleBilanInitial.derniere ? "Commencer" : modele.etape == ModeleBilanInitial.derniere - 1 ? "Voir mon plan" : "Continuer")
                    .frame(maxWidth: .infinity, minHeight: 30)
            }
            .buttonStyle(BoutonOlive())
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    private func titre(_ texte: String, _ sous: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(texte).font(.system(size: 32, weight: .black, design: .rounded)).foregroundStyle(Theme.encre)
            if let sous { Text(sous).font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(Theme.gris) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityAddTraits(.isHeader)
        .padding(.bottom, 4)
    }

    private func option(_ titre: String, _ sous: String?, choisi: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    // « Homme » et « Femme », côte à côte : le mot rapetisse sur un petit iPhone, il ne se coupe pas.
                    Text(titre).font(.system(size: 18, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre).lineLimit(sous == nil ? 1 : nil).minimumScaleFactor(0.6)
                    if let sous { Text(sous).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.gris) }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "checkmark.circle.fill").font(.system(size: 22)).foregroundStyle(Theme.accent).opacity(choisi ? 1 : 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .carteOlive(18)
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(choisi ? Theme.accent : Color.clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(choisi ? .isSelected : [])
    }

    /// Ce qu'Hector fait de la réponse.
    private func aQuoiCaSert(_ texte: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Olive(humeur: .joyeuse, taille: 56, immobile: true).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("À quoi ça sert").font(.system(size: 15, weight: .heavy, design: .rounded)).foregroundStyle(Theme.accent)
                Text(texte).font(.system(size: 16, weight: .medium)).foregroundStyle(Theme.encre).contentTransition(.numericText())
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(13)
        .background(Pastel.hector.fond, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
        .padding(.top, 6)
    }

    // MARK: Les étapes

    @ViewBuilder
    private func but(_ modele: ModeleBilanInitial) -> some View {
        titre("Qu'est-ce que\ntu veux ?")
        ForEach(BilanInitial.buts, id: \.cle) { b in
            option(b.titre, b.sous, choisi: modele.objectif == b.cle) { modele.objectif = b.cle }
        }
        aQuoiCaSert("Ton but règle tes calories et les conseils que je te donne. Il se change quand tu veux.")
    }

    @ViewBuilder
    private func toi(_ modele: ModeleBilanInitial) -> some View {
        @Bindable var m = modele
        titre("Parle-moi\nde toi")
        HStack(spacing: 12) {
            option("Homme", nil, choisi: modele.genre == "m") { modele.genre = "m" }
            option("Femme", nil, choisi: modele.genre == "f") { modele.genre = "f" }
        }
        HStack(spacing: 12) {
            saisie("Âge", "ans", $m.age, .numberPad, .age)
            saisie("Taille", "cm", $m.taille, .numberPad, .taille)
        }
        HStack(spacing: 12) {
            saisie("Combien tu pèses ?", lu: "Poids actuel", "kg", $m.poids, .decimalPad, .poids)
            // Garder son poids : rien à viser.
            if BilanInitial.poidsSeVise(modele.objectif) { saisie("Combien tu vises ?", lu: "Poids visé", "kg", $m.vise, .decimalPad, .vise) }
        }
        aQuoiCaSert(modele.auRepos.map { "Avec ça, je calcule ce que ton corps brûle sans rien faire : environ \($0) kcal par jour pour toi." }
            ?? "Avec ça, je calcule ce que ton corps brûle chaque jour sans rien faire.")
    }

    private func saisie(_ titre: String, lu: String? = nil, _ unite: String, _ texte: Binding<String>, _ clavier: UIKeyboardType, _ id: Champ) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(titre).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.gris).lineLimit(1).minimumScaleFactor(0.7).accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                TextField("–", text: texte)
                    .keyboardType(clavier)
                    .focused($champ, equals: id)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.encre)
                    .fixedSize()
                    .accessibilityLabel("\(lu ?? titre), en \(unite)")
                Text(unite).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.gris)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .carteOlive(18, fond: Theme.champ)
        .contentShape(Rectangle())
        .onTapGesture { champ = id }
    }

    @ViewBuilder
    private func quotidien(_ modele: ModeleBilanInitial) -> some View {
        titre("Ta journée\nhabituelle ?", "Hors séances de sport.")
        ForEach(BilanInitial.activites, id: \.pas) { a in
            option(a.titre, a.sous, choisi: modele.pas == a.pas) { modele.pas = a.pas }
        }
        aQuoiCaSert("Plus tu bouges, plus tu peux manger. Je m'en sers les jours où je ne connais pas tes pas.")
    }

    private static let suivis: [(cle: String, titre: String, sous: String)] = [
        ("nutrition", "Mes repas", "Calories, protéines, eau"), ("muscu", "Ma muscu", "Programmes, charges, records"), ("cardio", "Mon cardio et mes pas", "Course, vélo, marche")
    ]

    @ViewBuilder
    private func suivi(_ modele: ModeleBilanInitial) -> some View {
        titre("Que veux-tu\nsuivre ?", "Choisis-en un ou plusieurs. Je ne t'explique que ceux-là.")
        ForEach(Self.suivis, id: \.cle) { s in
            let choisi = modele.interets.contains(s.cle)
            option(s.titre, s.sous, choisi: choisi) { if choisi { modele.interets.remove(s.cle) } else { modele.interets.insert(s.cle) } }
        }
        aQuoiCaSert("Ta première journée sera faite pour toi. Le reste de l'app reste ouvert.")
    }

    // MARK: C'est prêt

    /// La première journée, d'après ce qu'on veut suivre (dans l'ordre où Hector la propose ensuite).
    private func premiereJournee(_ i: Set<String>) -> [(String, String)] {
        (i.contains("nutrition") ? [("camera", "Noter ton prochain repas")] : [])
            + (i.contains("nutrition") || i.contains("cardio") ? [("heart", "Relier Santé : tes pas arrivent seuls")] : [])
            + (i.contains("muscu") ? [("dumbbell", "Choisir ton programme")] : [])
            + (i.contains("cardio") ? [("figure.run", "Noter une séance de cardio")] : [])
    }

    @ViewBuilder
    private func resultat(_ modele: ModeleBilanInitial) -> some View {
        if let a = modele.apercu {
            VStack(spacing: 0) {
                Text(a.cible).font(.system(size: 68, weight: .black, design: .rounded)).foregroundStyle(Theme.encre).monospacedDigit().minimumScaleFactor(0.6).lineLimit(1)
                Text("kcal par jour").font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(Theme.gris)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .padding(.bottom, 4)
            VStack(spacing: 0) {
                ForEach(Array(a.compte.enumerated()), id: \.offset) { i, l in
                    let total = i == a.compte.count - 1
                    HStack(alignment: .firstTextBaseline) {
                        Text(l.libelle).font(.system(size: total ? 18 : 16, weight: total ? .black : .semibold, design: total ? .rounded : .default))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 12)
                        Text(l.valeur).font(.system(size: total ? 18 : 17, weight: .black, design: .rounded)).monospacedDigit().lineLimit(1).layoutPriority(1)
                    }
                    .foregroundStyle(Theme.encre)
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                    if !total { Divider() }
                }
            }
            .padding(.horizontal, 16)
            .carteOlive(18)
            if let arrivee = a.arrivee {
                HStack(spacing: 11) {
                    Image(systemName: "flag.fill").font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.corail).accessibilityHidden(true)
                    Text(arrivee).font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text("Soit " + a.macros)
                if let plancher = a.plancher { Text(plancher) }
                Text("Il bouge un peu chaque jour, avec tes pas et tes séances.")
            }
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Theme.gris)
            .fixedSize(horizontal: false, vertical: true)
        }
        Text("Ta première journée").font(.system(size: 20, weight: .black, design: .rounded)).foregroundStyle(Theme.encre).padding(.top, 8)
        ForEach(premiereJournee(modele.interets), id: \.1) { LigneDePresentation(symbole: $0.0, texte: $0.1) }
    }

    /// Pour les captures : « bienvenue-3 » ouvre la troisième étape, les précédentes remplies.
    private func preparerDemonstration(_ m: ModeleBilanInitial) {
        #if DEBUG
        guard let nom = demonstration, nom.hasPrefix("bienvenue") else { return }
        m.objectif = "seche"
        guard let etape = nom.split(separator: "-").last.flatMap({ Int($0) }), etape > 1 else { return }
        (m.genre, m.age, m.taille, m.poids, m.vise, m.pas) = ("m", "31", "178", "74", "72", 6000)
        m.interets = ["nutrition", "muscu"]
        for k in 2...min(etape, ModeleBilanInitial.derniere) { m.aller(k) }
        #endif
    }
}
