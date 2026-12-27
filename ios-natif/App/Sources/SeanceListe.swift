import SwiftUI
import AskesisCoeur

/// Toute la séance : ses exercices (en toucher un pour y aller, le garder sous le doigt pour le déplacer), en ajouter, le corps de la
/// semaine, la note, le gymbro, et terminer.
struct PageDeToutLaSeance: View {
    let modele: ModeleSeance
    let retour: () -> Void
    let montrer: (FeuilleDeSeance) -> Void
    let fiche: (String) -> Void
    let saisir: (ValeurASaisir) -> Void
    let choisir: (ChoixDExercice) -> Void
    @Environment(Application.self) private var application
    @State private var reordre = Reordre()

    var body: some View {
        let lignes = modele.lignesDeSeance
        let astuce = application.astuce(ecran: "seance", partie: "session", presentes: Set(
            (modele.corpsEnCours != nil ? ["session-volume"] : []) + (lignes.isEmpty ? [] : ["session-glisser"]) + ["session-terminer"]))
        ScrollViewReader { defilement in
            let defiler = { defilement.montrerAstuce() }
            ScrollView {
                VStack(spacing: 14) {
                    BandeauNotifications()
                    if application.duoEnCours != nil { ZoneDuo { montrer(.inviter) } }
                    EmplacementAstuce(affichee: astuce, id: "session-glisser", defiler: defiler)
                    liste(lignes)
                    if let corps = modele.corpsEnCours {
                        EmplacementAstuce(affichee: astuce, id: "session-volume", defiler: defiler)
                        CorpsDeLaSeance(corps: corps, femme: modele.femme)
                    }
                    HStack(spacing: 10) {
                        Bouton(symbole: "note.text", titre: (modele.ecran?.notes ?? "").isEmpty ? "Note" : "Ta note", action: ecrireLaNote)
                        if application.directActif && application.duoEnCours == nil && application.gymbroAmis > 0 {
                            Bouton(symbole: "person.badge.plus", titre: "Avec un gymbro") { montrer(.inviter) }
                        }
                    }
                    if let note = modele.ecran?.notes, !note.isEmpty {
                        Text(note).font(.subheadline).foregroundStyle(Theme.gris).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 6)
                    }
                    EmplacementAstuce(affichee: astuce, id: "session-terminer", defiler: defiler)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .scrollDisabled(reordre.actif)
            .animation(.snappy, value: astuce?.astuce.id)
        }
        .overlay { VoileDeplacement(reordre: reordre) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 10) {
                BandeauAnnuler(modele: modele)
                Button { modele.terminer() } label: { Text("Terminer la séance") }
                    .buttonStyle(BoutonOlive(couleur: Theme.encre, ombre: Theme.ombreCarte, texte: Theme.fond))
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 12)
                    .background { SocleDuBas() }
            }
        }
        .background(Theme.fond.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: retour) { Image(systemName: "chevron.up") }
                    .accessibilityLabel("Revenir à l'exercice")
            }
            ToolbarItem(placement: .principal) { TitreDeSeance(modele: modele) }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(role: .destructive) { modele.demanderAbandon() } label: { Label("Abandonner la séance", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .accessibilityLabel("Options de la séance")
            }
        }
    }

    private func ecrireLaNote() {
        saisir(ValeurASaisir(titre: "Note de séance", depart: modele.vue?.notes ?? "", aide: "Sensations, forme du jour…", clavier: .default, longue: true, cible: .notesSeance))
    }

    // MARK: Les exercices

    private func liste(_ lignes: [Entrainement.LigneDeSeance]) -> some View {
        VStack(spacing: 0) {
            ForEach(lignes) { ligne in
                LigneDExercice(ligne: ligne, premiere: ligne.rang == 0, derniere: ligne.rang == lignes.count - 1, reordre: reordre, toutes: aDeplacer, poser: poser) {
                    modele.allerA(exercice: ligne.id)
                    retour()
                } fiche: {
                    if let id = ligne.exerciceId { fiche(id) }
                } remplacer: {
                    choisir(ChoixDExercice(remplace: ligne.rang, ancien: ligne.exerciceId))
                } retirer: {
                    withAnimation { modele.retirer(exercice: ligne.id) }
                }
                .id("exercice-\(ligne.id)")
            }
            Button { choisir(ChoixDExercice(remplace: nil)) } label: {
                Label("Ajouter un exercice", systemImage: "plus")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.accent)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pose)
            .overlay(alignment: .top) { if !lignes.isEmpty { Divider().padding(.leading, 68) } }
        }
        .padding(.vertical, 4)
        .carteOlive(26)
    }

    /// Les exercices, réduits à leur nom : ce qui s'affiche pendant qu'on en déplace un.
    private func aDeplacer() -> [LigneADeplacer] {
        modele.lignesDeSeance.map { l in
            LigneADeplacer(id: l.id, exerciceId: l.exerciceId, groupe: l.groupe, nom: l.nom, detail: (l.lie ? "Superset · " : "") + "\(l.faites)/\(l.nombre) série\(l.nombre > 1 ? "s" : "")")
        }
    }

    private func poser(_ id: Int, _ delta: Int) { withAnimation { modele.deplacer(exercice: id, de: delta) } }

    /// « Note », « Avec un gymbro ».
    private struct Bouton: View {
        let symbole: String
        let titre: String
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                Label(titre, systemImage: symbole)
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.encre)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .carteOlive(23)
            }
            .buttonStyle(.pose)
        }
    }
}

/// Le nom de la séance, son chrono et ses séries, dans la barre : à part, pour que la barre ne se refasse pas chaque seconde.
private struct TitreDeSeance: View {
    let modele: ModeleSeance

    var body: some View {
        VStack(spacing: 1) {
            Text(modele.vue?.titre ?? "").font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre).lineLimit(1)
            Text([modele.vue?.chrono ?? "", modele.vue?.progression.components(separatedBy: " · ").first ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.caption).foregroundStyle(Theme.gris).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

/// Un exercice de la liste : ses séries en points, et ce qu'on y a fait ou ce qui est prévu.
private struct LigneDExercice: View {
    let ligne: Entrainement.LigneDeSeance
    let premiere: Bool
    let derniere: Bool
    let reordre: Reordre
    let toutes: () -> [LigneADeplacer]
    let poser: (Int, Int) -> Void
    let toucher: () -> Void
    let fiche: () -> Void
    let remplacer: () -> Void
    let retirer: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            HStack(spacing: 12) {
                VignetteExercice(exerciceId: ligne.exerciceId, groupe: ligne.groupe, taille: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text(ligne.nom).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.encre).lineLimit(2).multilineTextAlignment(.leading)
                    HStack(spacing: 7) {
                        if ligne.nombre > 0 && ligne.nombre <= 8 {
                            HStack(spacing: 3.5) {
                                ForEach(0..<ligne.nombre, id: \.self) { k in Circle().fill(k < ligne.faites ? Theme.olive : Theme.creuxSurFond).frame(width: 8, height: 8) }
                            }
                        } else if ligne.nombre > 0 {
                            Text("\(ligne.faites)/\(ligne.nombre)").fontWeight(.semibold)
                        }
                        Text(ligne.detail).monospacedDigit().lineLimit(1)
                    }
                    .font(.footnote)
                    .foregroundStyle(Theme.gris)
                }
                Spacer(minLength: 4)
                if ligne.fini {
                    Image(systemName: "checkmark").font(.system(size: 15, weight: .black)).foregroundStyle(Theme.olive)
                } else {
                    Image(systemName: "line.3.horizontal").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.gris.opacity(0.6))
                }
            }
            .padding(.vertical, 8)
            .padding(.leading, 14)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(ligne.nom), \(ligne.faites) série\(ligne.faites > 1 ? "s" : "") sur \(ligne.nombre)\(ligne.enCours ? ", en cours" : "")\(ligne.lie ? ", enchaîné avec le précédent" : "")")
            .accessibilityHint("Va à cet exercice")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, toucher)
            .deplacable(reordre, id: ligne.id, lignes: toutes, poser: poser) { _ in toucher() }
            MenuFixe(cle: ["\(ligne.id)", "\(ligne.rang)", ligne.exerciceId ?? "", "\(derniere)"]) {
                if ligne.exerciceId != nil { Button(action: fiche) { Label("Voir la fiche", systemImage: "info.circle") } }
                Button(action: remplacer) { Label("Remplacer", systemImage: "arrow.triangle.2.circlepath") }
                if !premiere { Button { poser(ligne.id, -1) } label: { Label("Monter", systemImage: "arrow.up") } }
                if !derniere { Button { poser(ligne.id, 1) } label: { Label("Descendre", systemImage: "arrow.down") } }
                Button(role: .destructive, action: retirer) { Label("Retirer de la séance", systemImage: "trash") }
            } bouton: {
                Image(systemName: "ellipsis").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.gris).frame(width: 40, height: 48).contentShape(Rectangle())
            }
            .accessibilityLabel("Options de l'exercice")
        }
        .background { if ligne.enCours { Theme.fond.opacity(0.55) } }
        .overlay(alignment: .leading) { if ligne.enCours { UnevenRoundedRectangle(bottomTrailingRadius: 3, topTrailingRadius: 3).fill(Theme.corail).frame(width: 4).padding(.vertical, 12) } }
        .overlay(alignment: .top) { if !premiere { Divider().padding(.leading, 72) } }
        .overlay(alignment: .topLeading) {
            if ligne.lie {
                Image(systemName: "link").font(.system(size: 10, weight: .black)).foregroundStyle(Theme.fond).frame(width: 22, height: 22).background(Theme.encre, in: Circle())
                    .padding(3).background(Theme.carte, in: Circle()).offset(x: 23, y: -14).allowsHitTesting(false).accessibilityHidden(true)
            }
        }
    }
}
