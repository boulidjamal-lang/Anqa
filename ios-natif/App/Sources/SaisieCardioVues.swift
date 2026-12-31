import SwiftUI
import AskesisCoeur

/// Noter une séance de cardio : le sport, avec la dernière fois ; puis la séance, avec les mêmes boutons que la musculation — la durée
/// et la distance au pouce en bas, ce que ça fait au-dessus. Une séance déjà notée s'ouvre directement sur ses valeurs.
struct FeuilleCardio: View {
    let modele: ModeleSeance
    @State var saisie: SaisieCardio
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    @Environment(\.dismiss) private var fermer
    /// Le sport est choisi : on règle la séance.
    @State private var regle = false
    @State private var avis: Avis?
    @State private var depart: SaisieCardio?
    @State private var calendrier = false
    /// La durée, la distance ou l'intensité ont été touchées : changer de sport ne les remplace plus.
    @State private var touchee = false
    @FocusState private var champ: Champ?

    fileprivate enum Champ { case duree, distance, note }

    /// Ce que la fenêtre a à dire : un refus (il manque la durée), ou une question (la vitesse étonne).
    private enum Avis {
        case refus(String)
        case question(String)

        var texte: String {
            switch self {
            case .refus(let t), .question(let t): return t
            }
        }
    }

    private var neuve: Bool { saisie.edition == nil }

    var body: some View {
        NavigationStack {
            Group { if neuve && !regle { choix } else { seance } }
                .background(Theme.fond.ignoresSafeArea())
                .navigationBarTitleDisplayMode(.inline)
                // La journée de la séance s'ouvre quand son jour change, comme dans l'appli web.
                .onChange(of: saisie.jour) { _, _ in modele.preparer(saisie) }
                .onChange(of: saisie.note) { _, note in
                    if note.utf16.count > 80 { saisie.note = String(decoding: Array(note.utf16.prefix(80)), as: UTF16.self) }
                }
                .alert(saisie.titre, isPresented: Binding(get: { avis != nil }, set: { ouverte in if !ouverte { avis = nil } }), presenting: avis) { avis in
                    switch avis {
                    case .refus:
                        Button("OK", role: .cancel) {}
                    case .question:
                        Button(SaisieCardio.quandMeme) { enregistrer(verifie: true) }
                        Button(SaisieCardio.corriger, role: .cancel) {}
                    }
                } message: { avis in
                    Text(avis.texte)
                }
                .sheet(isPresented: $calendrier) { ChoixDuJour(date: date, jusqua: Self.milieu(application.aujourdHui()) ?? Date()) }
        }
        .onAppear {
            if depart == nil { depart = saisie }
            // Pour les captures : le sport déjà choisi.
            if demonstration == "saisiecardio-fin" { regle = true }
        }
        .gardeLaSaisie(touchee || (!neuve && depart.map { $0 != saisie } ?? false) || saisie.note != (depart?.note ?? saisie.note))
        .sensoryFeedback(.selection, trigger: saisie.type)
        .sensoryFeedback(.selection, trigger: saisie.intensite)
        .animation(.snappy(duration: 0.3), value: regle)
    }

    // MARK: Le sport

    private var choix: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Tu as fait quoi ?").font(.system(size: 28, weight: .black, design: .rounded)).foregroundStyle(Theme.encre).accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, 4)
                VStack(spacing: 14) {
                    rangee(Array(Cardio.types.prefix(4)))
                    rangee(Array(Cardio.types.dropFirst(4)))
                }
                LaDerniereFois(sport: saisie.type, sortie: modele.derniereSortie(saisie.type))
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button("Continuer") { regle = true }
                .buttonStyle(BoutonOlive())
                .disabled(saisie.type.isEmpty)
                .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 12)
                .background { SocleDuBas() }
        }
        .navigationTitle("Séance cardio")
        .toolbar { ToolbarItem(placement: .topBarLeading) { BoutonAnnuler() } }
        .transition(.opacity)
    }

    private func rangee(_ types: [String]) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(types, id: \.self) { type in
                let choisi = saisie.type == type
                Button { choisir(type) } label: {
                    VStack(spacing: 7) {
                        Image(systemName: SportsCardio.symbole(type))
                            .font(.system(size: 27, weight: .semibold))
                            .foregroundStyle(choisi ? Theme.fond : Theme.encre)
                            .frame(width: 68, height: 68)
                            .background(choisi ? Theme.encre : Theme.carte, in: Circle())
                            .background(Circle().fill(Theme.ombreCarte).offset(y: 3))
                        Text(Cardio.noms[type] ?? type).font(.footnote.weight(.semibold)).foregroundStyle(choisi ? Theme.encre : Theme.gris).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(width: 78)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Cardio.noms[type] ?? type)
                .accessibilityAddTraits(choisi ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func choisir(_ type: String) {
        guard type != saisie.type else { return }
        saisie.choisir(type: type)
        if !touchee { saisie.partir(de: modele.derniereSortie(type)) }
        modele.preparer(saisie)
    }

    // MARK: La séance

    private var seance: some View {
        let fin = modele.fin(saisie)
        return GeometryReader { g in
            ScrollView {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(neuve ? "Bien joué !" : "Modifier la séance").font(.system(size: 28, weight: .black, design: .rounded)).foregroundStyle(Theme.encre).accessibilityAddTraits(.isHeader)
                        if let semaine = fin?.semaine { Text(semaine).font(.subheadline).foregroundStyle(Theme.gris).contentTransition(.numericText()) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    if champ == nil {
                        Olive(humeur: .joyeuse, pose: .haltere, taille: 168).frame(maxWidth: .infinity, minHeight: 120, maxHeight: .infinity)
                    }
                    if let fin { ChiffresDuCardio(fin: fin) }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("C'était comment ?").font(.system(size: 18, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre).padding(.horizontal, 4)
                        HStack(spacing: 9) { ForEach(1...3, id: \.self) { intensite($0) } }.memeHauteur()
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.top, 4)
                .padding(.bottom, 16)
                .frame(minHeight: g.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bas }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if neuve { Button { champ = nil; regle = false } label: { Image(systemName: "chevron.left").frame(minWidth: 30) }.accessibilityLabel("Changer de sport") } else { BoutonAnnuler() }
            }
            ToolbarItem(placement: .principal) {
                Button { champ = nil; calendrier = true } label: {
                    VStack(spacing: 1) {
                        Text(Cardio.noms[saisie.type] ?? "Séance cardio").font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre)
                        HStack(spacing: 3) {
                            Text(DatesFr.proche(saisie.jour.isEmpty ? application.aujourdHui() : saisie.jour, aujourdHui: application.aujourdHui()))
                            Image(systemName: "chevron.down").font(.system(size: 8.5, weight: .black))
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Change le jour de la séance")
            }
            if !neuve {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button(role: .destructive) { modele.supprimer(saisie); fermer() } label: { Label("Supprimer la séance", systemImage: "trash") }
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .accessibilityLabel("Options de la séance")
                }
            }
        }
        .transition(.opacity)
    }

    private var bas: some View {
        VStack(spacing: 12) {
            HStack(spacing: 9) {
                Image(systemName: "note.text").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.encre).accessibilityHidden(true)
                TextField("Ajouter une note", text: $saisie.note)
                    .font(.subheadline)
                    .focused($champ, equals: .note)
                    .submitLabel(.done)
                    .onSubmit { champ = nil }
                // Le « OK » flottant d'iOS se posait sur « Enregistrer » : le sien est ici, au-dessus des nombres.
                if champ != nil {
                    Button("OK") { champ = nil }
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.accent)
                        .buttonStyle(.plain)
                        .toucherLarge(10)
                }
            }
            .padding(.horizontal, 6)
            .frame(minHeight: 28)
            HStack(spacing: 10) {
                ReglageTape(libelle: "Durée", texte: $saisie.duree, unite: "min", clavier: .numberPad, champ: $champ, lui: .duree) { saisie.reglerDuree($0); touchee = true }
                if let unite = saisie.unite {
                    ReglageTape(libelle: "Distance", texte: $saisie.distance, unite: unite, clavier: .decimalPad, champ: $champ, lui: .distance) { saisie.reglerDistance($0); touchee = true }
                }
            }
            Button("Enregistrer") { enregistrer() }.buttonStyle(BoutonOlive())
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .background { SocleDuBas() }
        .onChange(of: champ) { _, c in if c == .duree || c == .distance { touchee = true } }
    }

    private static let ressentis = ["Tu pouvais parler", "Phrases courtes", "Quelques mots"]

    private func intensite(_ n: Int) -> some View {
        let choisie = saisie.intensite == Double(n), forme = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return Button { saisie.intensite = Double(n); touchee = true } label: {
            VStack(spacing: 5) {
                HStack(spacing: 4) {
                    ForEach(1...3, id: \.self) { k in Circle().fill(k <= n ? Theme.encre : Theme.creuxSurFond).frame(width: 8, height: 8) }
                }
                Text(Cardio.intensites[n - 1]).font(.system(size: 16, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre)
                Text(Self.ressentis[n - 1]).font(.caption).foregroundStyle(Theme.gris).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.carte, in: forme)
            .background(forme.fill(Theme.ombreCarte).offset(y: 3))
            .overlay { if choisie { forme.strokeBorder(Theme.encre, lineWidth: 2.5) } }
            .contentShape(forme)
        }
        .buttonStyle(.pose)
        .accessibilityAddTraits(choisie ? .isSelected : [])
    }

    // MARK: Le jour, enregistrer

    /// Le jour de la séance, pour le calendrier (jamais après aujourd'hui).
    private var date: Binding<Date> {
        Binding(get: { Self.milieu(saisie.jour.isEmpty ? application.aujourdHui() : saisie.jour) ?? Date() }, set: { saisie.jour = Jours.jour($0) })
    }

    /// Le milieu d'un jour écrit AAAA-MM-JJ, au calendrier de l'appareil.
    private static func milieu(_ jour: String) -> Date? {
        let parties = jour.split(separator: "-").compactMap { Int($0) }
        guard parties.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parties[0], month: parties[1], day: parties[2], hour: 12))
    }

    private func enregistrer(verifie: Bool = false) {
        champ = nil
        switch modele.enregistrer(saisie, verifie: verifie) {
        case .faite: fermer()
        case .refus(let texte): avis = .refus(texte)
        case .question(let texte): avis = .question(texte)
        }
    }
}

/// La dernière fois sur ce sport : quand, la distance, la durée et l'allure.
private struct LaDerniereFois: View {
    let sport: String
    let sortie: Depot.DerniereSortie?

    var body: some View {
        HStack(spacing: 28) {
            if sport == "course" || sport == "marche_rapide" {
                VueChaussure(part: 0).aspectRatio(300 / 562, contentMode: .fit).frame(height: 150).accessibilityHidden(true)
            } else {
                Olive(humeur: .contente, pose: .haltere, taille: 140, immobile: true)
            }
            VStack(alignment: .leading, spacing: 3) {
                if let s = sortie {
                    Text("La dernière fois, \(s.quand)").font(.subheadline).foregroundStyle(Theme.gris)
                    Text(s.valeur).font(.system(size: 32, weight: .black, design: .rounded)).foregroundStyle(Theme.encre).monospacedDigit()
                    if !s.detail.isEmpty { Text(s.detail).font(.subheadline).foregroundStyle(Theme.gris).monospacedDigit() }
                } else {
                    Text("Première fois").font(.system(size: 24, weight: .black, design: .rounded)).foregroundStyle(Theme.encre)
                    Text("La prochaine partira de celle-ci.").font(.subheadline).foregroundStyle(Theme.gris)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 160)
    }
}

/// « 573 kcal environ », « 5:29 /km », « +45 min actives ».
private struct ChiffresDuCardio: View {
    let fin: Depot.FinCardio

    var body: some View {
        HStack(spacing: 0) {
            chiffre(fin.kcal, "kcal environ")
            if let allure = fin.allure {
                Trait()
                chiffre(allure, fin.unite)
            }
            Trait()
            chiffre(fin.actives, "min actives")
        }
        .padding(.horizontal, 16)
    }

    private struct Trait: View { var body: some View { Rectangle().fill(Theme.creuxSurFond).frame(width: 1.5, height: 44) } }

    private func chiffre(_ valeur: String, _ unite: String) -> some View {
        VStack(spacing: 1) {
            Text(valeur).font(.system(size: 27, weight: .black, design: .rounded)).monospacedDigit().foregroundStyle(Theme.encre).lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
            Text(unite).font(.footnote).foregroundStyle(Theme.gris).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Un réglage au pouce dont la valeur se tape aussi, sur place.
private struct ReglageTape: View {
    let libelle: String
    @Binding var texte: String
    let unite: String
    let clavier: UIKeyboardType
    let champ: FocusState<FeuilleCardio.Champ?>.Binding
    let lui: FeuilleCardio.Champ
    /// Un cran de moins (−1) ou de plus (+1).
    let regler: (Double) -> Void

    var body: some View {
        HStack(spacing: 2) {
            bouton("minus", "\(libelle) : moins", -1)
            VStack(spacing: -1) {
                TextField("—", text: $texte)
                    .keyboardType(clavier)
                    .multilineTextAlignment(.center)
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.encre)
                    .minimumScaleFactor(0.5)
                    .focused(champ, equals: lui)
                    .accessibilityLabel(libelle)
                Text(unite).font(.footnote).foregroundStyle(Theme.gris)
            }
            .contentShape(Rectangle())
            .onTapGesture { champ.wrappedValue = lui }
            bouton("plus", "\(libelle) : plus", 1)
        }
        .padding(.horizontal, 8)
        .frame(height: 84)
        .background(Theme.creux, in: RoundedRectangle(cornerRadius: 25, style: .continuous))
    }

    private func bouton(_ symbole: String, _ lu: String, _ sens: Double) -> some View {
        Button { regler(sens) } label: {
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

/// Le jour de la séance, au calendrier.
private struct ChoixDuJour: View {
    @Binding var date: Date
    let jusqua: Date
    @Environment(\.dismiss) private var fermer

    var body: some View {
        NavigationStack {
            DatePicker("Jour de la séance", selection: $date, in: ...jusqua, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .padding(.horizontal, 16)
                .navigationTitle("Jour de la séance")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("OK") { fermer() }.fontWeight(.semibold) } }
        }
        .presentationDetents([.height(470)])
        .presentationBackground(Theme.fond)
    }
}
