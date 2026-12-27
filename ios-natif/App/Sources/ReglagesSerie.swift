import SwiftUI
import AskesisCoeur

/// Le type d'une série, le RIR, sa suppression : le menu ouvert par son nom.
struct MenuSerie: View {
    let modele: ModeleSeance
    let ei: Int
    let serie: Entrainement.VueSerie

    /// Tout ce que ce menu et son titre montrent d'une série (pour `MenuFixe`) : pas son repos, qui change chaque seconde.
    static func cle(_ ei: Int, _ serie: Entrainement.VueSerie) -> [String] {
        ["\(ei)", "\(serie.rang)", serie.numero, serie.technique ?? "", serie.rir ?? "", "\(serie.faite)"]
    }

    var body: some View {
        Button { modele.choisirTechnique(ei, serie.rang, nil) } label: {
            if serie.technique == nil { Label("Normale", systemImage: "checkmark") } else { Text("Normale") }
        }
        ForEach(Series.techniques.map { $0.cle }, id: \.self) { cle in
            Button { modele.choisirTechnique(ei, serie.rang, cle) } label: {
                if serie.technique == cle { Label(Series.nomTechnique(cle) ?? cle, systemImage: "checkmark") } else { Text(Series.nomTechnique(cle) ?? cle) }
            }
        }
        Divider()
        if serie.faite {
            Button { modele.ouvrirRir(ei, serie.rang) } label: { Label("Reps en réserve", systemImage: "gauge.with.needle") }
        }
        Button(role: .destructive) { withAnimation { modele.retirerSerie(ei, serie.rang) } } label: { Label("Supprimer la série", systemImage: "trash") }
    }
}

/// La série dans le pavé : son type, la dernière fois, la charge et les répétitions au pouce, et ce qui va avec (disques, lest,
/// chronomètre, paliers).
struct ReglagesDeSerie: View {
    let modele: ModeleSeance
    let exercice: Entrainement.VueExercice
    let serie: Entrainement.VueSerie
    let pave: Entrainement.Pave
    let derniereFois: String?
    let saisir: (ValeurASaisir) -> Void
    let montrer: (FeuilleDeSeance) -> Void
    let touche: () -> Void

    private var ei: Int { exercice.rang }
    private var si: Int { serie.rang }

    var body: some View {
        HStack(spacing: 10) {
            MenuFixe(cle: MenuSerie.cle(ei, serie) + [pave.titre]) {
                MenuSerie(modele: modele, ei: ei, serie: serie)
            } bouton: {
                HStack(spacing: 5) {
                    Text(pave.titre).font(.system(size: 18, weight: .heavy, design: .rounded))
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .black))
                    if let rir = serie.rir { Text(rir).font(.caption.weight(.bold)).foregroundStyle(Theme.gris) }
                }
                .foregroundStyle(Theme.encre)
                .lineLimit(1)
                .toucherLarge(8)
            }
            .accessibilityLabel("Série \(si + 1) : changer le type")
            Spacer(minLength: 0)
            if let derniereFois {
                Button { modele.reprendrePrecedente(ei, si); touche() } label: {
                    Text("La dernière fois : \(derniereFois)").font(.footnote.weight(.medium)).monospacedDigit().foregroundStyle(Theme.accent).lineLimit(1).minimumScaleFactor(0.75).toucherLarge(8)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Reprend les valeurs de la dernière fois")
            }
        }
        .padding(.horizontal, 4)
        .frame(minHeight: 26)

        HStack(spacing: 10) {
            if let libelle = pave.libellePoids, let poids = pave.poids {
                Reglage(libelle: libelle, valeur: poids, sous: libelle == "Lest" ? "kg de lest" : "kg") {
                    modele.ajuster(ei, si, .poids, -pave.pasPoids); touche()
                } plus: {
                    modele.ajuster(ei, si, .poids, pave.pasPoids); touche()
                } taper: {
                    saisir(ValeurASaisir(titre: "\(libelle) — série \(si + 1)", depart: poids, aide: "kg", clavier: .decimalPad, cible: .serie(ei: ei, si: si, champ: .poids)))
                }
            }
            Reglage(libelle: pave.libelleReps, valeur: pave.reps, sous: exercice.auTemps ? pave.unite : "reps") {
                modele.ajuster(ei, si, .reps, -pave.pasReps); touche()
            } plus: {
                modele.ajuster(ei, si, .reps, pave.pasReps); touche()
            } taper: {
                saisir(ValeurASaisir(titre: "\(pave.libelleReps) — série \(si + 1)", depart: pave.reps, aide: exercice.auTemps ? "secondes, ou 1:30" : "répétitions",
                                     clavier: exercice.auTemps ? .numbersAndPunctuation : .numberPad, cible: .serie(ei: ei, si: si, champ: .reps)))
            }
        }

        if let disques = pave.disques {
            HStack(spacing: 6) {
                Text(disques.titre).font(.caption).foregroundStyle(Theme.gris)
                ForEach(Array(disques.disques.enumerated()), id: \.offset) { _, disque in
                    Text(disque).font(.caption2.weight(.bold)).monospacedDigit().foregroundStyle(Theme.encre).padding(.horizontal, 7).padding(.vertical, 4).background(Theme.creux, in: Capsule())
                }
                if !disques.reste.isEmpty { Text(disques.reste).font(.caption).foregroundStyle(Theme.gris) }
                Spacer(minLength: 0)
                if let barre = pave.barre { ChoixBarre(modele: modele, ei: ei, kg: barre) }
            }
            .padding(.horizontal, 4)
            .accessibilityElement(children: .contain)
        }
        if pave.chrono != nil { BoutonChrono(modele: modele, ei: ei, si: si) }
        if pave.lest || serie.paliers != nil {
            HStack(spacing: 18) {
                if pave.lest { lien("+ Ajouter un lest") { modele.ajouterLest(ei) } }
                if let paliers = serie.paliers { lien(paliers) { montrer(.paliers(ei, si)) } }
            }
        }
    }

    private func lien(_ texte: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(texte).font(.footnote.weight(.semibold)).foregroundStyle(Theme.accent).toucherLarge(8) }.buttonStyle(.plain)
    }
}

/// Une valeur à régler au pouce : − et + (l'appui long défile), et la valeur elle-même, qui se touche pour la taper.
struct Reglage: View {
    let libelle: String
    let valeur: String
    let sous: String
    let moins: () -> Void
    let plus: () -> Void
    let taper: () -> Void

    var body: some View {
        HStack(spacing: 2) {
            bouton("minus", "\(libelle) : moins", moins)
            Button(action: taper) {
                VStack(spacing: -1) {
                    Text(valeur)
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.encre)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .contentTransition(.numericText())
                    Text(sous).font(.footnote).foregroundStyle(Theme.gris).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(libelle) : \(valeur) \(sous)")
            .accessibilityHint("Touche pour taper la valeur")
            bouton("plus", "\(libelle) : plus", plus)
        }
        .padding(.horizontal, 8)
        .frame(height: 84)
        .background(Theme.creux, in: RoundedRectangle(cornerRadius: 25, style: .continuous))
    }

    private func bouton(_ symbole: String, _ lu: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbole)
                .font(.system(size: 19, weight: .black))
                .foregroundStyle(Theme.encre)
                .frame(width: 48, height: 48)
                .background(Theme.carte, in: Circle())
                .contentShape(Rectangle().inset(by: -8))
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(lu)
    }
}

/// La barre utilisée : 20 kg en salle, 10 pour une barre EZ, 15 parfois. Le choix vaut pour cet exercice, cette fois et les suivantes.
struct ChoixBarre: View {
    let modele: ModeleSeance
    let ei: Int
    let kg: Double

    var body: some View {
        MenuFixe(cle: ["barre", "\(ei)", "\(kg)"]) {
            ForEach(Series.barres, id: \.self) { b in
                Button { modele.choisirBarre(ei, b) } label: {
                    if b == kg { Label("Barre de \(Int(b)) kg", systemImage: "checkmark") } else { Text("Barre de \(Int(b)) kg") }
                }
            }
        } bouton: {
            HStack(spacing: 3) {
                Text("Barre \(JSONValeur.nombreFr(kg, decimales: 1)) kg")
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .bold))
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.gris)
            .toucherLarge(8, cotes: 4)
        }
        .accessibilityLabel("Poids de la barre : \(JSONValeur.nombreFr(kg, decimales: 1)) kilos")
    }
}

/// Le chronomètre d'une tenue. Il se lit dans la séance à chaque seconde, sans refaire l'écran autour de lui.
private struct BoutonChrono: View {
    let modele: ModeleSeance
    let ei: Int
    let si: Int

    var body: some View {
        if let chrono = modele.chronoDeTenue(ei, si) {
            Button { modele.basculerChrono(ei, si) } label: {
                Label(chrono.texte, systemImage: chrono.enMarche ? "stop.circle.fill" : "stopwatch")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(chrono.enMarche ? Theme.alerte : Theme.encre)
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .background(Theme.creux, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: Combien il en restait

/// « Il t'en restait combien ? » pendant le repos : six ronds, de « à fond » à « facile ».
struct QuestionRir: View {
    let choix: [Entrainement.ChoixRir]
    let paliers: String?
    let ouvrirPaliers: () -> Void
    let repondre: (Double?) -> Void

    var body: some View {
        HStack {
            Text("Il t'en restait combien ?").font(.system(size: 18, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre)
            Spacer(minLength: 0)
            if let paliers {
                Button(action: ouvrirPaliers) { Text(paliers).font(.footnote.weight(.semibold)).foregroundStyle(Theme.accent).toucherLarge(8) }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 4)
        .frame(minHeight: 26)
        VStack(spacing: 4) {
            HStack(spacing: 0) {
                ForEach(choix) { c in
                    Button { repondre(c.choisi ? nil : c.valeur) } label: {
                        Text(c.libelle)
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .foregroundStyle(c.choisi ? Theme.fond : Theme.encre)
                            .frame(width: 52, height: 52)
                            .background(c.choisi ? Theme.encre : Theme.creux, in: Circle())
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(c.libelle) en réserve")
                    .accessibilityAddTraits(c.choisi ? .isSelected : [])
                }
            }
            HStack {
                Text("à fond")
                Spacer()
                Text("facile")
            }
            .font(.footnote)
            .foregroundStyle(Theme.gris)
            .padding(.horizontal, 8)
            .accessibilityHidden(true)
        }
        .frame(height: 84, alignment: .top)
        .sensoryFeedback(.selection, trigger: choix)
    }
}

/// La même question en petit, quand le repos n'est plus en grand (il a fini, ou un superset s'enchaîne).
struct PetiteQuestionRir: View {
    let demande: Entrainement.DemandeRir
    let repondre: (Double?) -> Void
    let fermer: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(demande.question).font(.footnote.weight(.semibold)).foregroundStyle(Theme.encre).lineLimit(2)
                Spacer(minLength: 8)
                Button(action: fermer) { Image(systemName: "xmark").font(.footnote.weight(.semibold)).foregroundStyle(Theme.gris).toucherLarge() }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Ne pas répondre")
            }
            HStack(spacing: 6) {
                ForEach(demande.choix) { c in
                    Button { repondre(c.valeur) } label: {
                        Text(c.libelle)
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .foregroundStyle(c.choisi ? Theme.fond : Theme.encre)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background(c.choisi ? Theme.encre : Theme.creux, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(c.libelle) en réserve")
                }
            }
        }
        .padding(12)
        .carteOlive(20)
        .padding(.horizontal, 16)
    }
}

// MARK: Les paliers d'un dégressif

/// Les paliers d'une série dégressive : la charge et les répétitions de chacun.
struct FeuillePaliers: View {
    let modele: ModeleSeance
    let ei: Int
    let si: Int
    @Environment(\.dismiss) private var fermer

    var body: some View {
        let paliers = modele.paliers(ei, si)
        NavigationStack {
            Form {
                Section {
                    ForEach(Array(paliers.enumerated()), id: \.offset) { pi, p in
                        HStack(spacing: 10) {
                            Text("\(pi + 1)").font(.system(size: 15, weight: .heavy, design: .rounded)).foregroundStyle(Theme.gris).frame(width: 22)
                            ChampPalier(depart: p.first ?? "", unite: "kg", lu: "Palier \(pi + 1), charge", clavier: .decimalPad) { modele.modifierPalier(ei, si, pi, .poids, $0) }
                                // Un palier de moins : les champs se refont, ceux du palier retiré ne passent pas au suivant.
                                .id("poids-\(pi)-\(paliers.count)")
                            ChampPalier(depart: p.last ?? "", unite: "reps", lu: "Palier \(pi + 1), répétitions", clavier: .numberPad) { modele.modifierPalier(ei, si, pi, .reps, $0) }
                                .id("reps-\(pi)-\(paliers.count)")
                            Button { withAnimation { modele.retirerPalier(ei, si, pi) } } label: { Image(systemName: "xmark").font(.footnote.weight(.semibold)).foregroundStyle(Theme.gris).toucherLarge() }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Supprimer ce palier")
                        }
                    }
                    Button { withAnimation { modele.ajouterPalier(ei, si) } } label: { Label("Ajouter un palier", systemImage: "plus") }
                } footer: {
                    Text("Chaque fois que tu baisses la charge sans te reposer, c'est un palier.")
                }
            }
            .fondOlive()
            .navigationTitle("Paliers — série \(si + 1)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("OK") { fermerLeClavier(); fermer() }.fontWeight(.semibold) } }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Theme.fond)
    }
}

private struct ChampPalier: View {
    let depart: String
    let unite: String
    let lu: String
    let clavier: UIKeyboardType
    let ecrire: (String) -> Void
    @State private var texte = ""

    var body: some View {
        HStack(spacing: 4) {
            TextField("—", text: $texte)
                .keyboardType(clavier)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .fontWeight(.semibold)
                .accessibilityLabel(lu)
            Text(unite).font(.footnote).foregroundStyle(Theme.gris)
        }
        .padding(.horizontal, 10)
        .frame(height: 40)
        .background(Theme.creux, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onAppear { texte = depart.replacingOccurrences(of: ".", with: ",") }
        .onChange(of: texte) { _, neuf in if neuf.replacingOccurrences(of: ",", with: ".") != depart { ecrire(neuf) } }
    }
}
