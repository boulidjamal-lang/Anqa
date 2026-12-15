import SwiftUI
import AskesisCoeur

/// La première connexion : quelques questions pour calculer les besoins en calories (sexe, âge, taille, poids, activité, objectif),
/// puis l'objectif qui en découle. Tout reste modifiable ensuite dans le Profil (`modal-bienvenue`).
struct FeuilleBilanInitial: View {
    @Environment(Application.self) private var application
    @State private var modele: ModeleBilanInitial?
    @FocusState private var champ: Champ?

    private enum Champ { case age, taille, poids }

    var body: some View {
        NavigationStack {
            Group {
                if let modele { contenu(modele) } else { ProgressView() }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .interactiveDismissDisabled()
        .task { if modele == nil { modele = ModeleBilanInitial(application: application) } }
    }

    @ViewBuilder
    private func contenu(_ modele: ModeleBilanInitial) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: modele.avancement)
                        .tint(Theme.accent)
                        .animation(.easeOut(duration: 0.3), value: modele.avancement)
                    Text(modele.libelleEtape).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                }
                switch modele.etape {
                case 1: identite(modele)
                case 2: activite(modele)
                case 3: objectif(modele)
                default: resultat(modele)
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.fond)
    }

    /// L'en-tête d'une étape : Olive à gauche, qui pose la question.
    private func entete(_ titre: String, _ symbole: String, _ aide: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Olive(humeur: symbole == "sparkles" ? .joyeuse : .contente, salue: symbole == "sparkles", taille: 84)
            VStack(alignment: .leading, spacing: 6) {
                Text(titre).font(.system(size: 26, weight: .black, design: .rounded)).foregroundStyle(Theme.encre)
                    .fixedSize(horizontal: false, vertical: true)
                Text(aide).font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundStyle(Theme.gris)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func option(_ titre: String, _ sous: String?, _ symbole: String, _ teinte: Color, choisi: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbole)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(teinte)
                    .frame(width: 42, height: 42)
                    .background(teinte.opacity(0.16), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(titre).font(.headline).foregroundStyle(Color.primary)
                    if let sous { Text(sous).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                }
                Spacer(minLength: 4)
                if choisi { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent) }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .carteOlive(18)
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(choisi ? Theme.accent : Color.clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(choisi ? .isSelected : [])
    }

    private func erreur(_ modele: ModeleBilanInitial) -> some View {
        Text(modele.erreur).font(.footnote).foregroundStyle(Theme.alerte).frame(maxWidth: .infinity, alignment: .leading).opacity(modele.erreur.isEmpty ? 0 : 1)
    }

    @ViewBuilder
    private func bouton(_ titre: String, principal: Bool = true, _ action: @escaping () -> Void) -> some View {
        let libelle = Text(titre).font(.headline).frame(maxWidth: .infinity, minHeight: 50)
        if principal {
            Button(action: action) { libelle }.buttonStyle(BoutonOlive())
        } else {
            Button(action: action) { libelle }.buttonStyle(BoutonOlive.blanc)
        }
    }

    // MARK: Étape 1 : identité

    @ViewBuilder
    private func identite(_ modele: ModeleBilanInitial) -> some View {
        @Bindable var m = modele
        entete("Bienvenue sur Askēsis", "sparkles", "Quelques questions pour calculer tes besoins caloriques. Tout reste modifiable ensuite.")
        VStack(alignment: .leading, spacing: 8) {
            Text("Sexe").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            HStack(spacing: 12) {
                option("Homme", nil, "figure.stand", Color(uiColor: UIColor(hexa: 0x6366F1)), choisi: modele.genre == "m") { modele.genre = "m" }
                option("Femme", nil, "figure.stand.dress", Color(uiColor: UIColor(hexa: 0xA855F7)), choisi: modele.genre == "f") { modele.genre = "f" }
            }
            Text("Le métabolisme de base se calcule différemment.").font(.caption).foregroundStyle(.secondary)
        }
        HStack(spacing: 12) {
            saisie("Âge", "ans", $m.age, .numberPad, .age)
            saisie("Taille", "cm", $m.taille, .numberPad, .taille)
        }
        saisie("Poids actuel", "kg", $m.poids, .decimalPad, .poids)
        erreur(modele)
        bouton("Continuer") { champ = nil; modele.aller(2) }
    }

    private func saisie(_ titre: String, _ unite: String, _ texte: Binding<String>, _ clavier: UIKeyboardType, _ id: Champ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(titre).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            HStack {
                TextField(unite, text: texte)
                    .keyboardType(clavier)
                    .focused($champ, equals: id)
                    .font(.title3.weight(.semibold))
                Text(unite).foregroundStyle(.secondary)
            }
            .champDeSaisie()
        }
    }

    // MARK: Étape 2 : activité

    @ViewBuilder
    private func activite(_ modele: ModeleBilanInitial) -> some View {
        entete("Ton quotidien", "figure.walk", "Elle sert à estimer ta dépense les jours où tes pas ne sont pas notés.")
        let teintes: [UInt32] = [0x64748B, 0x10B981, 0x0EA5E9, 0xF97316]
        let symboles = ["chair.lounge", "figure.walk", "figure.run", "hammer"]
        VStack(spacing: 10) {
            ForEach(Array(BilanInitial.activites.enumerated()), id: \.offset) { i, a in
                option(a.titre, a.sous, symboles[i], Color(uiColor: UIColor(hexa: teintes[i])), choisi: modele.pas == a.pas) { modele.pas = a.pas }
            }
        }
        erreur(modele)
        HStack(spacing: 10) {
            bouton("Retour", principal: false) { modele.aller(1) }
            bouton("Continuer") { modele.aller(3) }
        }
    }

    // MARK: Étape 3 : objectif

    @ViewBuilder
    private func objectif(_ modele: ModeleBilanInitial) -> some View {
        entete("Ton objectif", "target", "Modifiable à tout moment dans ton Profil, sans toucher à tes journées passées.")
        let teintes: [UInt32] = [0x0EA5E9, 0x10B981, 0xF97316, 0x6366F1]
        let symboles = ["arrow.down", "equal", "arrow.up", "arrow.triangle.2.circlepath"]
        VStack(spacing: 10) {
            ForEach(Array(BilanInitial.objectifs.enumerated()), id: \.offset) { i, o in
                option(o.titre, o.sous, symboles[i], Color(uiColor: UIColor(hexa: teintes[i])), choisi: modele.objectif == o.cle) { modele.objectif = o.cle }
            }
        }
        erreur(modele)
        HStack(spacing: 10) {
            bouton("Retour", principal: false) { modele.aller(2) }
            bouton("Voir mon objectif") { modele.aller(4) }
        }
    }

    // MARK: Étape 4 : c'est prêt

    @ViewBuilder
    private func resultat(_ modele: ModeleBilanInitial) -> some View {
        entete("C'est prêt", "checkmark.seal.fill", "")
        if let a = modele.apercu {
            VStack(spacing: 2) {
                Text(a.cible).font(.system(size: 64, weight: .heavy, design: .rounded)).foregroundStyle(Theme.accent).monospacedDigit()
                Text("kcal par jour").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            VStack(spacing: 0) {
                ForEach(Array(a.lignes.enumerated()), id: \.offset) { i, l in
                    HStack {
                        Text(l.libelle)
                        Spacer()
                        Text(l.valeur).fontWeight(.semibold).monospacedDigit()
                    }
                    .padding(.vertical, 11)
                    if i < a.lignes.count - 1 { Divider() }
                }
            }
            .padding(.horizontal, 16)
            .carteOlive(18)
            if let plancher = a.plancher {
                Text(plancher).font(.footnote).foregroundStyle(.secondary)
            }
        }
        Text("Ce chiffre s'ajuste chaque jour selon tes pas et tes séances. Il n'est pas figé.").font(.footnote).foregroundStyle(.secondary)
        HStack(spacing: 10) {
            bouton("Retour", principal: false) { modele.aller(3) }
            bouton("Commencer") { modele.terminer() }
        }
    }
}
