import SwiftUI
import AskesisCoeur

/// L'eau bue dans la journée : où on en est face au besoin du jour, et de quoi en ajouter d'un toucher.
struct CarteEau: View {
    let modele: ModeleRepas
    /// Ouvre la saisie d'une autre quantité.
    let autre: () -> Void
    @State private var touches = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: modele.eau.atteint ? "drop.fill" : "drop")
                    .foregroundStyle(Theme.eau)
                    .accessibilityHidden(true)
                Text(modele.eau.texte)
                    .font(.headline)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Spacer(minLength: 8)
                if modele.eau.atteint {
                    Text("Besoin du jour couvert").font(.caption).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Eau bue : \(modele.eau.texte)\(modele.eau.atteint ? ", besoin du jour couvert" : "")")
            ProgressView(value: modele.eau.part)
                .tint(Theme.eau)
                .animation(.easeOut(duration: 0.4), value: modele.eau.part)
                .accessibilityHidden(true)
            HStack(spacing: 8) {
                quantite("+250 ml", 250)
                quantite("+500 ml", 500)
                quantite("+1 L", 1000)
                Button(action: autre) {
                    Image(systemName: "ellipsis").frame(minHeight: 20)
                }
                .accessibilityLabel("Autre quantité d'eau")
                Button {
                    withAnimation { modele.retirerEau() }
                    touches += 1
                } label: {
                    Image(systemName: "minus").frame(minHeight: 20)
                }
                .disabled(modele.eau.bu <= 0)
                .accessibilityLabel("Retirer 250 ml")
            }
            .buttonStyle(.bordered)
            .tint(Theme.eau)
        }
        .padding(.vertical, 4)
        .sensoryFeedback(.impact(weight: .light), trigger: touches)
    }

    private func quantite(_ titre: String, _ ml: Double) -> some View {
        Button {
            withAnimation { modele.ajouterEau(ml) }
            touches += 1
        } label: {
            Text(titre)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 20)
        }
        .accessibilityLabel("Ajouter \(String(titre.dropFirst()))")
    }
}

/// Les pas du jour affiché : leur nombre, où ils mènent face au repère santé, et la zone.
struct LignePas: View {
    let pas: ModeleRepas.Pas

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "figure.walk")
                .foregroundStyle(Theme.accent)
                .frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(pas.nombre > 0 ? "\(ModeleRepas.nombre(pas.nombre)) pas" : "Pas du jour")
                    .foregroundStyle(Color.primary)
                    .monospacedDigit()
                Text(pas.phrase).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if !pas.zone.isEmpty {
                Text(pas.zone).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Modifie les pas du jour")
    }
}

/// La pesée d'aujourd'hui : notée, ou à noter.
struct LignePesee: View {
    let pesee: Double?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "scalemass")
                .foregroundStyle(Theme.accent)
                .frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Pesée du jour").foregroundStyle(Color.primary)
                Text(pesee == nil ? "Idéalement le matin, à jeun." : "Notée aujourd'hui.").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if let pesee {
                Text("\(ModeleRepas.nombre(pesee, decimales: 1))\u{a0}kg").foregroundStyle(.secondary).monospacedDigit()
            } else {
                Text("Noter").foregroundStyle(Theme.accent)
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// La saisie rapide d'un nombre — la pesée, les pas, une quantité d'eau, le poids visé : « − » et « + » règlent la
/// valeur, le clavier fait le reste. Une valeur impossible est refusée ; une valeur qui étonne demande confirmation.
struct FeuilleSaisieRapide: View {
    /// Enregistre la valeur (le second paramètre : elle vient d'être confirmée) et dit ce qu'elle est devenue.
    let valider: (SaisieRapide, Bool) -> Depot.SuiteSaisie
    @State private var saisie: SaisieRapide
    @State private var question: String?
    @State private var refus: String?
    @Environment(\.dismiss) private var fermer
    @FocusState private var actif: Bool

    init(saisie: SaisieRapide, modele: ModeleRepas) {
        self.init(saisie: saisie) { saisie, verifie in modele.valider(saisie, verifie: verifie) }
    }

    init(saisie: SaisieRapide, valider: @escaping (SaisieRapide, Bool) -> Depot.SuiteSaisie) {
        self.valider = valider
        _saisie = State(initialValue: saisie)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                HStack(spacing: 14) {
                    Button {
                        saisie.moins()
                    } label: {
                        Image(systemName: "minus").font(.title2.weight(.semibold)).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Moins")
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        TextField("0", text: $saisie.champ)
                            .keyboardType(saisie.mode == .poids || saisie.mode == .poidsVise ? .decimalPad : .numberPad)
                            .multilineTextAlignment(.center)
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .minimumScaleFactor(0.5)
                            .focused($actif)
                            .fixedSize(horizontal: true, vertical: false)
                            .accessibilityLabel(saisie.titre)
                        Text(saisie.unite).font(.title3.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    Button {
                        saisie.plus()
                    } label: {
                        Image(systemName: "plus").font(.title2.weight(.semibold)).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Plus")
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                Text(saisie.note)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button {
                    enregistrer(verifie: false)
                } label: {
                    Text("Enregistrer").fontWeight(.semibold).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!saisie.valide)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .navigationTitle(saisie.titre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { fermer() }
                }
            }
            .sensoryFeedback(.selection, trigger: saisie.champ)
            .alert("Tu confirmes ?", isPresented: Binding(get: { question != nil }, set: { _ in })) {
                Button("Garder") {
                    question = nil
                    enregistrer(verifie: true)
                }
                Button("Corriger", role: .cancel) {
                    question = nil
                    actif = true
                }
            } message: {
                Text(question ?? "")
            }
            .alert("Valeur impossible", isPresented: Binding(get: { refus != nil }, set: { _ in })) {
                Button("Corriger", role: .cancel) {
                    refus = nil
                    actif = true
                }
            } message: {
                Text(refus ?? "")
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func enregistrer(verifie: Bool) {
        switch valider(saisie, verifie) {
        case .faite: fermer()
        case .invalide: actif = true
        case .refus(let texte): refus = texte
        case .question(let texte): question = texte
        }
    }
}
