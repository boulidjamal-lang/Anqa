import SwiftUI
import AskesisCoeur

/// La séance, un exercice à la fois : son geste au milieu, ses séries dessous, et en bas, toujours au même endroit, la charge, les
/// répétitions et « Valider la série ». Après une série, le repos prend la place ; « Passer le repos » est là où était « Valider ».
struct PageDeLaSerie: View {
    let modele: ModeleSeance
    let scene: Entrainement.Scene
    let fermer: () -> Void
    let toutVoir: () -> Void
    let montrer: (FeuilleDeSeance) -> Void
    let fiche: (String) -> Void
    let saisir: (ValeurASaisir) -> Void
    let choisir: (ChoixDExercice) -> Void
    let touche: () -> Void
    @Environment(Application.self) private var application
    /// Quand le gros bouton a changé de sens pour la dernière fois : il reste au même endroit, un second appui qui suit de trop près
    /// ferait autre chose que le premier (passer le repos, valider la série d'après).
    @State private var change = Date.distantPast

    private var repos: Entrainement.GrandRepos? { if case .enGrand(let r) = scene.repos { return r } else { return nil } }
    /// Ce que fait le gros bouton en ce moment.
    private var sens: String { repos.map { "repos-\($0.ei)-\($0.si)" } ?? "serie-\(scene.exercice?.id ?? -1)-\(scene.serie ?? -1)-\(scene.faite)" }

    var body: some View {
        GeometryReader { g in
            ScrollView {
                VStack(spacing: 10) {
                    // Les notifications coupées : la fin du repos ne sonnerait pas une fois l'écran éteint.
                    BandeauNotifications().padding(.horizontal, 16)
                    if let r = repos {
                        ReposEnGrand(modele: modele, repos: r)
                    } else if let exercice = scene.exercice {
                        PageExercice(modele: modele, scene: scene, exercice: exercice, montrer: montrer, fiche: fiche, saisir: saisir, choisir: choisir)
                    } else {
                        SeanceVide()
                    }
                    if !scene.pastilles.isEmpty {
                        RangeeDeSeries(scene: scene, enRepos: repos != nil) { modele.choisir(serie: $0) } ajouter: {
                            if let ei = scene.exercice?.rang { withAnimation(.snappy) { modele.ajouterSerie(ei) } }
                        }
                    }
                }
                .padding(.top, 4)
                .padding(.bottom, 12)
                .frame(minHeight: g.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bas }
        .background(Theme.fond.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: fermer) { Image(systemName: "chevron.down") }
                    .accessibilityLabel("Réduire la séance")
            }
            ToolbarItem(placement: .principal) { AvanceeDeSeance(modele: modele, scene: scene) }
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: toutVoir) {
                    VStack(spacing: 1) {
                        Image(systemName: "list.bullet").font(.system(size: 13, weight: .heavy))
                        if !scene.place.isEmpty { Text(scene.place).font(.system(size: 11, weight: .heavy, design: .rounded)).monospacedDigit() }
                    }
                    .frame(minWidth: 30)
                }
                .accessibilityLabel("Toute la séance")
            }
        }
        .onChange(of: sens) { _, _ in change = Date() }
        .animation(.snappy(duration: 0.28), value: sens)
    }

    // MARK: Le bas

    private var bas: some View {
        VStack(spacing: 10) {
            BandeauAnnuler(modele: modele)
            VStack(spacing: 12) {
                if let r = repos {
                    if let choix = r.rir {
                        QuestionRir(choix: choix, paliers: r.paliers, ouvrirPaliers: { montrer(.paliers(r.ei, r.si)) }) { modele.choisirRir(r.ei, r.si, $0); touche() }
                    } else {
                        reglages
                    }
                    gros("Passer le repos", symbole: nil, lu: "Passer le repos") { modele.passerRepos() }
                } else if scene.exercice == nil {
                    Button { choisir(ChoixDExercice(remplace: nil)) } label: { Label("Ajouter un exercice", systemImage: "plus") }
                        .buttonStyle(BoutonOlive())
                } else if scene.serie == nil {
                    finDExercice
                } else {
                    reglages
                    if scene.faite {
                        HStack(spacing: 10) {
                            Button("Décocher") { appuyer { if let (ei, si) = place { modele.basculer(ei, si) } } }
                                .buttonStyle(BoutonOlive(couleur: Theme.creux, ombre: Theme.ombreCarte, texte: Theme.encre))
                                .accessibilityLabel("Décocher la série")
                            Button("OK") { appuyer { modele.reprendreLeFil() } }
                                .buttonStyle(BoutonOlive(couleur: Theme.encre, ombre: Theme.ombreCarte, texte: Theme.fond))
                        }
                    } else {
                        gros("Valider la série", symbole: "checkmark", lu: scene.pave?.valider ?? "Valider la série") {
                            if let (ei, si) = place { modele.valider(ei, si); touche() }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            .background { SocleDuBas() }
            // La première série : la bulle d'Hector pointe sur les réglages.
            .overlay(alignment: .top) {
                EmplacementAstuce(affichee: application.astuce(ecran: "seance", partie: "session", presentes: repos == nil && scene.pave != nil ? ["session-series"] : []), id: "session-series")
                    .padding(.horizontal, 16)
                    .alignmentGuide(.top) { $0[.bottom] - 6 }
            }
        }
    }

    private var place: (Int, Int)? { scene.exercice.flatMap { e in scene.serie.map { (e.rang, $0) } } }

    private func appuyer(_ action: () -> Void) {
        guard Date().timeIntervalSince(change) > 0.6 else { return }
        action()
    }

    private func gros(_ titre: String, symbole: String?, lu: String, action: @escaping () -> Void) -> some View {
        Button { appuyer(action) } label: {
            HStack(spacing: 9) {
                if let symbole { Image(systemName: symbole).font(.system(size: 18, weight: .black)).accessibilityHidden(true) }
                Text(titre)
            }
        }
        .buttonStyle(BoutonOlive())
        .accessibilityLabel(lu)
    }

    @ViewBuilder
    private var reglages: some View {
        if let exercice = scene.exercice, let si = scene.serie, exercice.series.indices.contains(si), let pave = scene.pave {
            ReglagesDeSerie(modele: modele, exercice: exercice, serie: exercice.series[si], pave: pave, derniereFois: scene.derniereFois, saisir: saisir, montrer: montrer, touche: touche)
        }
    }

    /// Un exercice fini, ou toute la séance.
    @ViewBuilder
    private var finDExercice: some View {
        VStack(spacing: 2) {
            Text(scene.resteAFaire ? "Exercice terminé" : "Toutes les séries sont faites").font(.system(size: 19, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre)
            Text(scene.resteAFaire ? "Touche une série pour la corriger." : modele.vue?.progression.components(separatedBy: " · ").first ?? "").font(.subheadline).foregroundStyle(Theme.gris)
        }
        .padding(.vertical, 6)
        if scene.resteAFaire {
            gros("Continuer la séance", symbole: nil, lu: "Continuer la séance") { modele.reprendreLeFil() }
        } else {
            Button { choisir(ChoixDExercice(remplace: nil)) } label: { Text("Ajouter un exercice").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent).toucherLarge(8) }
                .buttonStyle(.plain)
            gros("Terminer la séance", symbole: "flag.checkered", lu: "Terminer la séance") { modele.terminer() }
        }
    }
}

/// Le socle du bas de la séance : une carte aux coins ronds, jusqu'au bord de l'écran.
struct SocleDuBas: View {
    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous)
            .fill(Theme.carte)
            .shadow(color: .black.opacity(0.08), radius: 11, y: -4)
            .ignoresSafeArea(edges: .bottom)
    }
}

/// Ce qu'on vient de retirer, et de quoi le remettre.
struct BandeauAnnuler: View {
    let modele: ModeleSeance

    var body: some View {
        if let annulation = modele.annulation {
            HStack(spacing: 12) {
                Text(annulation.message).font(.subheadline).lineLimit(2)
                Spacer()
                Button("Annuler") { withAnimation { modele.annuler() } }.fontWeight(.semibold)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(.regularMaterial, in: Capsule())
            .padding(.horizontal, 16)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .task(id: annulation) {
                try? await Task.sleep(for: .seconds(6))
                if !Task.isCancelled { withAnimation { modele.oublierAnnulation() } }
            }
        }
    }
}

/// En haut : un trait par exercice, qui se remplit série après série ; le nom de la séance et son chrono dessous.
private struct AvanceeDeSeance: View {
    let modele: ModeleSeance
    let scene: Entrainement.Scene

    var body: some View {
        VStack(spacing: 5) {
            if !scene.segments.isEmpty {
                HStack(spacing: scene.segments.count > 9 ? 3 : 5) {
                    ForEach(scene.segments) { s in
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Theme.creuxSurFond)
                                if s.part > 0 { Capsule().fill(Theme.olive).frame(width: max(7, g.size.width * s.part)) }
                            }
                        }
                        .frame(height: 7)
                    }
                }
                .animation(.easeOut(duration: 0.3), value: scene.segments)
            }
            MorceauVivant {
                Text("\(Text(scene.titre).fontWeight(.semibold).foregroundStyle(Theme.encre)) · \(modele.vue?.chrono ?? "")")
                    .font(.caption)
                    .foregroundStyle(Theme.gris)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .frame(width: 208)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(scene.titre), \(modele.vue?.progression ?? "")")
    }
}

/// Une séance encore sans exercice.
private struct SeanceVide: View {
    var body: some View {
        VStack(spacing: 14) {
            Olive(humeur: .contente, pose: .haltere, taille: 150)
            Text("Ta séance est vide").font(.system(size: 26, weight: .black, design: .rounded)).foregroundStyle(Theme.encre)
            Text("Ajoute un premier exercice pour commencer.").font(.subheadline).foregroundStyle(Theme.gris)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }
}

/// L'exercice : son nom, ce qu'il travaille, son geste au milieu de l'écran et ses voisins au bord. Un glissement de côté passe au
/// voisin.
private struct PageExercice: View {
    let modele: ModeleSeance
    let scene: Entrainement.Scene
    let exercice: Entrainement.VueExercice
    let montrer: (FeuilleDeSeance) -> Void
    let fiche: (String) -> Void
    let saisir: (ValeurASaisir) -> Void
    let choisir: (ChoixDExercice) -> Void
    @State private var glisse: CGFloat = 0

    private var ei: Int { exercice.rang }

    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercice.nom)
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundStyle(Theme.encre)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(scene.sousTitre).font(.subheadline).foregroundStyle(Theme.gris).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    if let note = exercice.note, !note.valeur.isEmpty {
                        Button(action: ecrireLaNote) {
                            Label(note.valeur, systemImage: "note.text").font(.footnote).foregroundStyle(Theme.encre).lineLimit(2).multilineTextAlignment(.leading).toucherLarge(6)
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 2)
                    }
                }
                Spacer(minLength: 0)
                MenuFixe(cle: ["\(exercice.id)", "\(ei)", exercice.exerciceId ?? "", exercice.objectif.valeur, exercice.tempo?.valeur ?? "-", exercice.note?.valeur ?? "", "\(scene.segments.count)"]) {
                    menu
                } bouton: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.encre)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Options de l'exercice")
            }
            .padding(.horizontal, 20)

            LigneDuo(exerciceId: exercice.exerciceId).padding(.horizontal, 16)

            GesteDeLExercice(exerciceId: exercice.exerciceId, nom: exercice.nom, groupe: exercice.groupe, secondaires: scene.secondaires) { video in montrer(.video(video, nom: exercice.nom)) }
                .id(exercice.id)
                // Sa hauteur souhaitée est la plus petite : il prend la place qui reste, et la rend au reste de l'écran quand il en manque.
                .frame(maxWidth: .infinity, minHeight: 84, idealHeight: 84, maxHeight: .infinity)
                .offset(x: glisse)
                .overlay { voisins }
                .overlay(alignment: .topLeading) { PastilleDuRepos(modele: modele, etat: scene.repos).padding(.leading, 16) }
                .glisserDeCote { _, dx in glisse = dx * 0.35 } fin: { vitesse in
                    let part = glisse
                    withAnimation(.snappy) { glisse = 0 }
                    if (part < -26 || vitesse < -500), let v = scene.apres { aller(v) } else if (part > 26 || vitesse > 500), let v = scene.avant { aller(v) }
                }

            if let bandeau = exercice.bandeau { ConseilDeCharge(bandeau: bandeau, appliquer: { withAnimation { modele.appliquerSuggestion(ei) } }, ignorer: { withAnimation { modele.ignorerSuggestion(ei) } }) }
            if let rir = scene.rir { PetiteQuestionRir(demande: rir, repondre: { modele.choisirRir(rir.ei, rir.si, $0) }, fermer: { modele.fermerRir() }) }
        }
    }

    private func aller(_ v: Entrainement.Scene.Voisin) { withAnimation(.snappy) { modele.allerA(exercice: v.id) } }

    private var voisins: some View {
        HStack {
            if let v = scene.avant { RondVoisin(voisin: v, aGauche: true) { aller(v) } }
            Spacer(minLength: 0)
            if let v = scene.apres { RondVoisin(voisin: v, aGauche: false) { aller(v) } }
        }
    }

    private func ecrireLaNote() {
        if exercice.note == nil { modele.basculerNote(ei) }
        saisir(ValeurASaisir(titre: "Note sur l'exercice", depart: exercice.note?.valeur ?? "", aide: exercice.note?.exemple ?? "Réglage machine, sensations, douleur…", clavier: .default, longue: true, cible: .note(ei: ei)))
    }

    @ViewBuilder
    private var menu: some View {
        if let id = exercice.exerciceId {
            Button { fiche(id) } label: { Label("Voir la fiche", systemImage: "info.circle") }
        }
        Button(action: ecrireLaNote) { Label("Note", systemImage: "note.text") }
        Button {
            saisir(ValeurASaisir(titre: exercice.auTemps ? "Durée visée (secondes)" : "Répétitions visées", depart: exercice.objectif.valeur, aide: "Par exemple \(exercice.objectif.exemple)", clavier: .numbersAndPunctuation, cible: .plage(ei: ei)))
        } label: {
            Label(exercice.auTemps ? "Durée visée" : "Répétitions visées", systemImage: "target")
            if !exercice.objectif.valeur.isEmpty { Text(exercice.objectif.valeur.replacingOccurrences(of: "-", with: " à ")) }
        }
        if let tempo = exercice.tempo {
            Button {
                saisir(ValeurASaisir(titre: "Tempo", depart: tempo.valeur, aide: "4 caractères : 3010, 20X0…", clavier: .numbersAndPunctuation, cible: .tempo(ei: ei)))
            } label: {
                Label("Tempo", systemImage: "metronome")
                if !tempo.valeur.isEmpty { Text(tempo.resume) }
            }
            Button { montrer(.aideTempo(tempo.valeur)) } label: { Label("Tempo : comment ça marche ?", systemImage: "questionmark.circle") }
        }
        Divider()
        Button { choisir(ChoixDExercice(remplace: ei, ancien: exercice.exerciceId)) } label: { Label("Remplacer", systemImage: "arrow.triangle.2.circlepath") }
        Button(role: .destructive) { withAnimation { modele.retirer(exercice: exercice.id) } } label: { Label("Retirer de la séance", systemImage: "trash") }
    }
}

/// Un exercice voisin, à moitié caché par le bord de l'écran.
private struct RondVoisin: View {
    let voisin: Entrainement.Scene.Voisin
    let aGauche: Bool
    let toucher: () -> Void

    var body: some View {
        Button(action: toucher) {
            VignetteExercice(exerciceId: voisin.exerciceId, groupe: voisin.groupe, taille: 46)
                .clipShape(Circle())
                .padding(3)
                .background(Theme.carte, in: Circle())
                .background(Circle().fill(Theme.ombreCarte).offset(y: 3))
                .overlay(alignment: aGauche ? .bottomTrailing : .bottomLeading) {
                    if voisin.fini {
                        Image(systemName: "checkmark").font(.system(size: 9, weight: .black)).foregroundStyle(Theme.surOlive).frame(width: 19, height: 19).background(Theme.olive, in: Circle()).accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.pose)
        .offset(x: aGauche ? -17 : 17)
        .accessibilityLabel((aGauche ? "Exercice précédent : " : "Exercice suivant : ") + voisin.nom + (voisin.fini ? ", terminé" : ""))
    }
}

/// Le repos en petit : il tourne encore pendant qu'on regarde ailleurs, ou il vient de finir.
private struct PastilleDuRepos: View {
    let modele: ModeleSeance
    let etat: Entrainement.EtatRepos

    var body: some View {
        switch etat {
        case .reduit:
            Button { withAnimation(.snappy) { modele.reprendreLeFil() } } label: {
                MorceauVivant { Label("Repos \(modele.compteRepos?.chrono ?? "")", systemImage: "timer").monospacedDigit() }
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.fond)
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(Theme.encre, in: Capsule())
                    .toucherLarge(6)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Revient au repos")
        case .fini:
            MorceauVivant { Text("Go ! \(modele.compteRepos?.chrono ?? "")").monospacedDigit() }
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.oliveTexte)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(Pastel.olive.fond, in: Capsule())
                .accessibilityLabel("Repos terminé")
        case .aucun, .enGrand:
            EmptyView()
        }
    }
}

/// La charge proposée d'après la dernière fois, ou la plage tenue sur toutes les séries.
private struct ConseilDeCharge: View {
    let bandeau: Entrainement.Bandeau
    let appliquer: () -> Void
    let ignorer: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "chart.line.uptrend.xyaxis").foregroundStyle(Theme.oliveTexte)
            Text(bandeau.texte).font(.footnote).foregroundStyle(Theme.encre).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if bandeau.proposition {
                Button("Appliquer", action: appliquer).buttonStyle(.petit)
                Button(action: ignorer) { Image(systemName: "xmark").font(.footnote.weight(.semibold)).foregroundStyle(Theme.gris).toucherLarge() }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Ignorer la suggestion")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Pastel.olive.fond, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 16)
    }
}

/// Les séries de l'exercice : celles qui sont faites, celle du pavé, les autres ; et de quoi en ajouter une.
private struct RangeeDeSeries: View {
    let scene: Entrainement.Scene
    /// Pendant le repos, aucune n'est dans le pavé.
    let enRepos: Bool
    let toucher: (Int) -> Void
    let ajouter: () -> Void

    var body: some View {
        if scene.pastilles.count <= 4 {
            HStack(spacing: 8) {
                ForEach(scene.pastilles) { pastille($0).frame(maxWidth: .infinity) }
                plus
            }
            .padding(.horizontal, 16)
        } else {
            ScrollViewReader { defilement in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(scene.pastilles) { pastille($0).frame(width: 76).id($0.rang) }
                        plus
                    }
                    .padding(.horizontal, 16)
                }
                .onAppear { if let si = scene.serie { defilement.scrollTo(si, anchor: .center) } }
                .onChange(of: scene.serie) { _, si in if let si { withAnimation(.snappy) { defilement.scrollTo(si, anchor: .center) } } }
            }
        }
    }

    private func pastille(_ p: Entrainement.Scene.Pastille) -> some View {
        let choisie = p.choisie && !enRepos, forme = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Button { toucher(p.rang) } label: {
            VStack(spacing: 1) {
                HStack(spacing: 3) {
                    // Une coche se lit « sélectionné » : la série faite passerait pour celle qu'on regarde.
                    if p.faite { Image(systemName: p.record ? "trophy.fill" : "checkmark").font(.system(size: 9.5, weight: .black)).accessibilityHidden(true) }
                    Text(p.titre).font(.system(size: 12, weight: .semibold))
                }
                Text(p.valeur).font(.system(size: 15.5, weight: .heavy, design: .rounded)).monospacedDigit()
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(choisie ? Theme.encre : p.faite ? Theme.oliveTexte : Theme.gris)
            .padding(.horizontal, 5)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(choisie ? Theme.carte : p.faite ? Pastel.olive.fond : Theme.creuxSurFond.opacity(0.6), in: forme)
            .overlay { if choisie { forme.strokeBorder(Theme.encre, lineWidth: 2.5) } }
            .contentShape(forme)
        }
        .buttonStyle(.pose)
        .accessibilityLabel("\(p.titre == "Échauf." ? "Échauffement" : p.titre), \(p.valeur)\(p.faite ? ", faite" : "")\(p.record ? ", record" : "")")
        .accessibilityAddTraits(choisie ? .isSelected : [])
    }

    private var plus: some View {
        Button(action: ajouter) {
            Image(systemName: "plus")
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(Theme.gris)
                .frame(width: 46, height: 52)
                .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.gris.opacity(0.5), style: StrokeStyle(lineWidth: 1.6, dash: [5, 4])) }
                .contentShape(Rectangle())
        }
        .buttonStyle(.pose)
        .accessibilityLabel("Ajouter une série")
    }
}
