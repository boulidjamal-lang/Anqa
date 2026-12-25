import SwiftUI
import AskesisCoeur

/// Un exercice de la séance en cours : replié sur une ligne, ou déplié avec ses séries.
struct BlocExercice: View, Equatable {
    let modele: ModeleSeance
    let exercice: Entrainement.VueExercice
    /// Le dernier de la séance : il ne se descend pas.
    let dernier: Bool
    /// Le déplacement par appui long : qui le suit, les exercices de la séance, et poser celui-ci à sa nouvelle place.
    let reordre: Reordre
    let lignes: () -> [LigneADeplacer]
    let poser: (Int, Int) -> Void
    /// Ouvre une fenêtre (la vidéo, l'aide du tempo) : c'est l'écran qui la présente.
    let montrer: (FeuilleDeSeance) -> Void
    let fiche: () -> Void
    let saisir: (ValeurASaisir) -> Void
    let remplacer: () -> Void
    let touche: () -> Void

    /// Un bloc dont rien n'a changé n'est pas refait quand un autre change (un menu ouvert dessus ne bouge pas).
    nonisolated static func == (a: BlocExercice, b: BlocExercice) -> Bool { a.exercice.fige == b.exercice.fige && a.dernier == b.dernier }

    private var ei: Int { exercice.rang }
    /// La vidéo de démonstration de l'exercice, ouverte en grand quand on touche sa vignette.
    private var video: String? { exercice.exerciceId.flatMap { VideosSW.video($0) } }
    private func ouvrirLaVideo() { if let video { montrer(.video(video, nom: exercice.nom)) } }

    /// La vignette de l'exercice : son aperçu, ou le corps ; elle ouvre la vidéo quand l'exercice en a une (`toucherEnTete`).
    private var vignette: some View {
        VignetteExercice(exerciceId: exercice.exerciceId, groupe: exercice.groupe, taille: 46)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Voir la démonstration de \(exercice.nom)")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, ouvrirLaVideo)
            .accessibilityHidden(video == nil)
    }

    /// Un toucher sur l'en-tête : la vignette (46 points, et la moitié de l'écart) ouvre la vidéo, le reste déplie l'exercice.
    private func toucherEnTete(_ point: CGPoint) {
        if point.x < 51 && video != nil {
            ouvrirLaVideo()
        } else if exercice.replie {
            withAnimation { modele.basculerRepli(ei) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if exercice.replie { replie } else { deplie }
            LigneDuo(exerciceId: exercice.exerciceId)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .carteOlive(22)
    }

    /// Replié : un toucher le déplie, un appui long le déplace, « … » le retire ou le remplace.
    private var replie: some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                vignette
                VStack(alignment: .leading, spacing: 3) {
                    Text(exercice.nom).font(.headline).multilineTextAlignment(.leading)
                    HStack(spacing: 5) {
                        if exercice.fini {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.olive)
                        }
                        Text(exercice.progression).foregroundStyle(Theme.gris).monospacedDigit()
                    }
                    .font(.subheadline)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Déplie l'exercice")
                .accessibilityAction { withAnimation { modele.basculerRepli(ei) } }
            }
            .deplacable(reordre, id: exercice.id, lignes: lignes, poser: poser, toucher: toucherEnTete)
            boutonMenu
            Button {
                withAnimation { modele.basculerRepli(ei) }
            } label: {
                Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Theme.gris)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Déplier cet exercice")
        }
        .foregroundStyle(Theme.encre)
    }

    private var boutonMenu: some View {
        MenuFixe(cle: ["\(exercice.id)", "\(ei)", exercice.exerciceId ?? "", "\(dernier)"]) {
            menuExercice
        } bouton: {
            Image(systemName: "ellipsis")
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Options de l'exercice")
    }

    @ViewBuilder
    private var deplie: some View {
        HStack(alignment: .top, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                vignette
                Text(exercice.nom).font(.headline).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
            }
            .deplacable(reordre, id: exercice.id, lignes: lignes, poser: poser, toucher: toucherEnTete)
            HStack(spacing: 0) {
                Button {
                    if exercice.note == nil { modele.basculerNote(ei) }
                    saisir(ValeurASaisir(titre: "Note sur l'exercice", depart: exercice.note?.valeur ?? "", aide: exercice.note?.exemple ?? "Réglage machine, sensations, douleur…", clavier: .default, longue: true, cible: .note(ei: ei)))
                } label: {
                    Image(systemName: (exercice.note?.valeur ?? "").isEmpty ? "note.text" : "note.text.badge.plus")
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Note sur cet exercice")
                boutonMenu
                Button {
                    withAnimation { modele.basculerRepli(ei) }
                } label: {
                    Image(systemName: "chevron.up").font(.footnote.weight(.semibold))
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Replier cet exercice")
            }
        }
        .foregroundStyle(Theme.encre)

        HStack(spacing: 8) {
            Button {
                saisir(ValeurASaisir(titre: exercice.auTemps ? "Durée visée (secondes)" : "Répétitions visées", depart: exercice.objectif.valeur, aide: "Par exemple \(exercice.objectif.exemple)", clavier: .numbersAndPunctuation, cible: .plage(ei: ei)))
            } label: {
                Pastille(icone: "target", texte: exercice.objectif.valeur.isEmpty ? "Objectif" : exercice.objectif.valeur.replacingOccurrences(of: "-", with: "–"), vide: exercice.objectif.valeur.isEmpty)
            }
            .buttonStyle(.plain)
            if let tempo = exercice.tempo {
                Button {
                    saisir(ValeurASaisir(titre: "Tempo", depart: tempo.valeur, aide: "4 caractères : 3010, 20X0…", clavier: .numbersAndPunctuation, cible: .tempo(ei: ei)))
                } label: {
                    Pastille(icone: "metronome", texte: tempo.valeur.isEmpty ? "Tempo" : tempo.valeur, vide: tempo.valeur.isEmpty)
                }
                .buttonStyle(.plain)
                Button { montrer(.aideTempo(exercice.tempo?.valeur ?? "")) } label: { Image(systemName: "questionmark.circle").foregroundStyle(Theme.gris).toucherLarge() }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Tempo : comment ça marche ?")
            }
            Spacer(minLength: 0)
        }
        if let tempo = exercice.tempo, !tempo.resume.isEmpty {
            Text(tempo.resume).font(.caption).foregroundStyle(Theme.gris)
        }
        if let bandeau = exercice.bandeau {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "chart.line.uptrend.xyaxis").foregroundStyle(Theme.oliveTexte)
                Text(bandeau.texte).font(.footnote).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if bandeau.proposition {
                    Button("Appliquer") { modele.appliquerSuggestion(ei) }
                        .buttonStyle(.petit)
                    Button { modele.ignorerSuggestion(ei) } label: { Image(systemName: "xmark").toucherLarge() }
                        .accessibilityLabel("Ignorer la suggestion")
                }
            }
            .padding(12)
            .background(Pastel.olive.fond, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        if let note = exercice.note, !note.valeur.isEmpty {
            Text(note.valeur)
                .font(.footnote)
                .foregroundStyle(Theme.gris)
                .frame(maxWidth: .infinity, alignment: .leading)
        }

        HStack(spacing: 8) {
            Text("Série").frame(width: 46, alignment: .leading)
            Text("Préc.").frame(maxWidth: .infinity, alignment: .leading)
            if exercice.avecCharge { Text(exercice.colonnes.count > 3 ? exercice.colonnes[2] : "Kg").frame(width: 64) }
            Text(exercice.colonnes.last ?? "Reps").frame(width: 64)
            Image(systemName: "checkmark").frame(width: 40)
        }
        .font(.caption)
        .foregroundStyle(Theme.gris)

        ForEach(exercice.series) { serie in
            VStack(alignment: .leading, spacing: 8) {
                if let pave = serie.pave {
                    PaveSerie(modele: modele, ei: ei, serie: serie, pave: pave, auTemps: exercice.auTemps, saisir: saisir, touche: touche)
                } else {
                    LigneSerie(modele: modele, ei: ei, serie: serie, avecCharge: exercice.avecCharge, auTemps: exercice.auTemps, saisir: saisir)
                }
                SuiteSerie(modele: modele, ei: ei, serie: serie, saisir: saisir)
            }
        }
        Button {
            withAnimation { modele.ajouterSerie(ei) }
        } label: {
            Label("Ajouter une série", systemImage: "plus")
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity, minHeight: 40)
        }
        .buttonStyle(.bordered)
    }

    @ViewBuilder
    private var menuExercice: some View {
        if exercice.exerciceId != nil {
            Button(action: fiche) { Label("Voir la fiche", systemImage: "info.circle") }
        }
        Button(action: remplacer) { Label("Remplacer", systemImage: "arrow.triangle.2.circlepath") }
        if ei > 0 {
            Button { poser(exercice.id, -1) } label: { Label("Monter", systemImage: "arrow.up") }
        }
        if !dernier {
            Button { poser(exercice.id, 1) } label: { Label("Descendre", systemImage: "arrow.down") }
        }
        Button(role: .destructive) { withAnimation { modele.retirer(exercice: exercice.id) } } label: { Label("Retirer de la séance", systemImage: "trash") }
    }
}

struct Pastille: View {
    let icone: String
    let texte: String
    let vide: Bool

    var body: some View {
        // Pas un `Label` : dans une liste, il range son symbole dans une colonne et l'écarte du mot.
        HStack(spacing: 6) {
            Image(systemName: icone).accessibilityHidden(true)
            Text(texte)
        }
            .font(.footnote.weight(.medium))
            .foregroundStyle(vide ? Theme.gris : Theme.encre)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Theme.creux, in: Capsule())
            .toucherLarge(8, cotes: 3)
    }
}

/// Le type d'une série, le RIR, sa suppression : le menu ouvert par son numéro.
struct MenuSerie: View {
    let modele: ModeleSeance
    let ei: Int
    let serie: Entrainement.VueSerie

    /// Tout ce que ce menu et son numéro montrent d'une série (pour `MenuFixe`) : pas son repos, qui change chaque seconde.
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

/// Une série qui n'est pas celle à faire : son numéro, la dernière fois, sa charge, ses répétitions, sa coche.
struct LigneSerie: View {
    let modele: ModeleSeance
    let ei: Int
    let serie: Entrainement.VueSerie
    let avecCharge: Bool
    let auTemps: Bool
    let saisir: (ValeurASaisir) -> Void

    var body: some View {
        HStack(spacing: 8) {
            MenuFixe(cle: MenuSerie.cle(ei, serie)) {
                MenuSerie(modele: modele, ei: ei, serie: serie)
            } bouton: {
                HStack(spacing: 3) {
                    Text(serie.numero)
                        .font(.subheadline.weight(.bold))
                        .frame(width: 28, height: 28)
                        .background(serie.technique == nil ? Theme.creux : Theme.brun.opacity(0.34), in: Circle())
                    if let rir = serie.rir {
                        Text(rir).font(.caption2.weight(.semibold)).foregroundStyle(Theme.gris)
                    }
                }
                .frame(width: 46, alignment: .leading)
            }
            .foregroundStyle(Theme.encre)
            .accessibilityLabel("Série \(serie.rang + 1) : changer le type")

            Button {
                modele.reprendrePrecedente(ei, serie.rang)
            } label: {
                Text(serie.prec)
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
                    .monospacedDigit()
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!serie.aPrec)
            .accessibilityHint("Reprend les valeurs de la dernière fois")

            if avecCharge {
                Button {
                    saisir(ValeurASaisir(titre: "Charge — série \(serie.rang + 1)", depart: (serie.poids ?? "").replacingOccurrences(of: ".", with: ","), aide: "kg", clavier: .decimalPad, cible: .serie(ei: ei, si: serie.rang, champ: .poids)))
                } label: {
                    Case(texte: (serie.poids ?? "").isEmpty ? "—" : (serie.poids ?? "").replacingOccurrences(of: ".", with: ","), vide: (serie.poids ?? "").isEmpty)
                }
                .buttonStyle(.plain)
            }
            Button {
                saisir(ValeurASaisir(titre: (auTemps ? "Durée" : "Répétitions") + " — série \(serie.rang + 1)", depart: serie.reps, aide: auTemps ? "secondes, ou 1:30" : "répétitions",
                                     clavier: auTemps ? .numbersAndPunctuation : .numberPad, cible: .serie(ei: ei, si: serie.rang, champ: .reps)))
            } label: {
                Case(texte: serie.reps.isEmpty ? serie.attente : serie.reps, vide: serie.reps.isEmpty)
            }
            .buttonStyle(.plain)

            Button {
                modele.basculer(ei, serie.rang)
            } label: {
                Group {
                    if serie.faite {
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .heavy))
                            .foregroundStyle(Theme.surOlive)
                            .frame(width: 30, height: 30)
                            .background(Theme.olive, in: Circle())
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        Circle().strokeBorder(Theme.gris.opacity(0.45), lineWidth: 2.5).frame(width: 30, height: 30)
                    }
                }
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: serie.faite)
                .frame(width: 40, height: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(serie.faite ? "Série faite : décocher" : "Marquer la série comme faite")
        }
    }
}

struct Case: View {
    let texte: String
    let vide: Bool

    var body: some View {
        Text(texte)
            .font(.subheadline.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(vide ? Theme.gris : Theme.encre)
            .frame(width: 64, height: 36)
            .background(Theme.fond, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// Le pavé de saisie : la série à faire en grand, charge et répétitions au pouce.
struct PaveSerie: View {
    let modele: ModeleSeance
    let ei: Int
    let serie: Entrainement.VueSerie
    let pave: Entrainement.Pave
    let auTemps: Bool
    let saisir: (ValeurASaisir) -> Void
    let touche: () -> Void

    private var si: Int { serie.rang }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                MenuFixe(cle: MenuSerie.cle(ei, serie) + [pave.titre]) {
                    MenuSerie(modele: modele, ei: ei, serie: serie)
                } bouton: {
                    HStack(spacing: 4) {
                        Text(pave.titre).font(.subheadline.weight(.bold))
                        Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                    }
                }
                .foregroundStyle(Theme.encre)
                Spacer()
                if let prec = pave.prec {
                    Button(prec) { modele.reprendrePrecedente(ei, si) }
                        .font(.footnote)
                        .monospacedDigit()
                        .accessibilityHint("Reprend les valeurs de la dernière fois")
                }
            }
            if let libelle = pave.libellePoids, let poids = pave.poids {
                Reglage(libelle: libelle, valeur: poids, sous: "kg") {
                    modele.ajuster(ei, si, .poids, -pave.pasPoids)
                    touche()
                } plus: {
                    modele.ajuster(ei, si, .poids, pave.pasPoids)
                    touche()
                } taper: {
                    saisir(ValeurASaisir(titre: "\(libelle) — série \(si + 1)", depart: poids, aide: "kg", clavier: .decimalPad, cible: .serie(ei: ei, si: si, champ: .poids)))
                }
            }
            Reglage(libelle: pave.libelleReps, valeur: pave.reps, sous: pave.unite) {
                modele.ajuster(ei, si, .reps, -pave.pasReps)
                touche()
            } plus: {
                modele.ajuster(ei, si, .reps, pave.pasReps)
                touche()
            } taper: {
                saisir(ValeurASaisir(titre: "\(pave.libelleReps) — série \(si + 1)", depart: pave.reps, aide: auTemps ? "secondes, ou 1:30" : "répétitions",
                                     clavier: auTemps ? .numbersAndPunctuation : .numberPad, cible: .serie(ei: ei, si: si, champ: .reps)))
            }
            if pave.chrono != nil { BoutonChrono(modele: modele, ei: ei, si: si) }
            if pave.lest {
                Button("+ Ajouter un lest") { modele.ajouterLest(ei) }
                    .font(.footnote.weight(.medium))
            }
            if let disques = pave.disques {
                HStack(spacing: 6) {
                    Text(disques.titre).font(.caption).foregroundStyle(Theme.gris)
                    ForEach(Array(disques.disques.enumerated()), id: \.offset) { _, disque in
                        Text(disque)
                            .font(.caption2.weight(.bold))
                            .monospacedDigit()
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(Theme.creux, in: Capsule())
                    }
                    if !disques.reste.isEmpty {
                        Text(disques.reste).font(.caption).foregroundStyle(Theme.gris)
                    }
                    Spacer(minLength: 0)
                    if let barre = pave.barre { ChoixBarre(modele: modele, ei: ei, kg: barre) }
                }
                .accessibilityElement(children: .contain)
            }
            Button {
                modele.valider(ei, si)
                touche()
            } label: {
                Label(pave.valider, systemImage: "checkmark")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(BoutonOlive())
        }
        .padding(14)
        .tuilePastel(.sable, rayon: 22)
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
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Poids de la barre : \(JSONValeur.nombreFr(kg, decimales: 1)) kilos")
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
        VStack(spacing: 4) {
            Text(libelle).font(.caption).foregroundStyle(Theme.gris)
            HStack(spacing: 12) {
                Button(action: moins) {
                    Image(systemName: "minus")
                        .font(.title3.weight(.semibold))
                        .frame(width: 56, height: 56)
                        .background(Theme.carte, in: Circle())
                }
                .buttonStyle(.plain)
                .buttonRepeatBehavior(.enabled)
                .accessibilityLabel("\(libelle) : moins")
                Button(action: taper) {
                    VStack(spacing: 0) {
                        Text(valeur)
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .contentTransition(.numericText())
                        Text(sous).font(.caption).foregroundStyle(Theme.gris).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(libelle) : \(valeur) \(sous)")
                .accessibilityHint("Touche pour taper la valeur")
                Button(action: plus) {
                    Image(systemName: "plus")
                        .font(.title3.weight(.semibold))
                        .frame(width: 56, height: 56)
                        .background(Theme.carte, in: Circle())
                }
                .buttonStyle(.plain)
                .buttonRepeatBehavior(.enabled)
                .accessibilityLabel("\(libelle) : plus")
            }
        }
    }
}

/// Le chronomètre d'une tenue. Il se lit dans la séance à chaque seconde, sans refaire l'exercice autour de lui.
private struct BoutonChrono: View {
    let modele: ModeleSeance
    let ei: Int
    let si: Int

    var body: some View {
        if let pave = modele.serie(ei, si)?.pave, let chrono = pave.chrono {
            Button {
                modele.basculerChrono(ei, si)
            } label: {
                Label(chrono, systemImage: pave.chronoEnMarche ? "stop.circle.fill" : "stopwatch")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(.bordered)
            .tint(pave.chronoEnMarche ? Theme.alerte : Theme.accent)
        }
    }
}

/// Le repos qui suit une série : son compte à rebours, −15, +15, l'arrêter. Il se lit dans la séance à chaque seconde, sans
/// refaire l'exercice autour de lui.
private struct LigneRepos: View {
    let modele: ModeleSeance
    let ei: Int
    let si: Int

    var body: some View {
        if let repos = modele.serie(ei, si)?.repos {
            HStack(spacing: 10) {
                // Hector se repose avec toi ; il se réveille quand le repos est fini.
                Olive(humeur: repos.fini ? .joyeuse : .contente, salue: repos.fini, taille: 34)
                Button { modele.ajusterRepos(ei, -15) } label: { Text("−15").toucherLarge(cotes: 5) }
                    .accessibilityLabel("Repos 15 secondes de moins")
                ZStack {
                    Circle().stroke(Theme.carte.opacity(0.8), lineWidth: 4)
                    Circle().trim(from: 0, to: max(0.001, repos.part))
                        .stroke(repos.fini ? Theme.olive : Theme.encre, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 24, height: 24)
                Text(repos.libelle).fontWeight(.semibold)
                Text(repos.chrono).monospacedDigit()
                Spacer(minLength: 0)
                Button { modele.ajusterRepos(ei, 15) } label: { Text("+15").toucherLarge(cotes: 5) }
                    .accessibilityLabel("Repos 15 secondes de plus")
                Button { modele.arreterRepos(ei, si) } label: { Image(systemName: "xmark").toucherLarge(12, cotes: 8).padding(.leading, 6) }
                    .accessibilityLabel("Arrêter le minuteur de repos")
            }
            .font(.subheadline)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .tuilePastel(repos.fini ? .olive : .sable, rayon: 18)
        }
    }
}

/// Sous une série : le record, la demande de RIR, la série trop légère, le repos, les paliers d'un dégressif.
struct SuiteSerie: View {
    let modele: ModeleSeance
    let ei: Int
    let serie: Entrainement.VueSerie
    let saisir: (ValeurASaisir) -> Void

    private var si: Int { serie.rang }

    var body: some View {
        if let record = serie.record {
            Label(record, systemImage: "trophy.fill")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.oliveTexte)
        }
        if let choix = serie.choixRir {
            Text("Reps en réserve ?").font(.footnote).foregroundStyle(Theme.gris)
            HStack(spacing: 8) {
                ForEach(choix) { c in
                    Button {
                        modele.choisirRir(ei, si, c.valeur)
                    } label: {
                        Text(c.libelle)
                            .font(.footnote.weight(.semibold))
                            .frame(width: 40, height: 40)
                            .background(c.choisi ? Theme.accent : Theme.creux, in: Circle())
                            .foregroundStyle(c.choisi ? Theme.surAccent : Theme.encre)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(c.libelle) en réserve")
                }
                Spacer(minLength: 4)
                Button { modele.fermerRir() } label: { Image(systemName: "xmark").font(.footnote).toucherLarge(14) }
                    .accessibilityLabel("Ne pas noter le RIR")
            }
        }
        if serie.legere {
            HStack {
                Text("Trop légère pour compter par muscle.").font(.footnote).foregroundStyle(Theme.gris)
                Spacer(minLength: 4)
                Button("C'était dur ?") { modele.ouvrirRir(ei, si) }.font(.footnote.weight(.medium))
            }
        }
        // Le bloc sait seulement qu'il y a un repos ; le compte à rebours se lit à part, chaque seconde.
        if serie.repos != nil { LigneRepos(modele: modele, ei: ei, si: si) }
        if let paliers = serie.paliers {
            Button {
                withAnimation { modele.basculerPaliers(ei, si) }
            } label: {
                Label(paliers, systemImage: serie.paliersOuverts == nil ? "chevron.right" : "chevron.down")
                    .font(.footnote.weight(.medium))
                    .toucherLarge(8)
            }
            if let ouverts = serie.paliersOuverts {
                ForEach(Array(ouverts.enumerated()), id: \.offset) { pi, palier in
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.turn.down.right").font(.caption).foregroundStyle(Theme.gris)
                        Button {
                            saisir(ValeurASaisir(titre: "Palier \(pi + 1) — charge", depart: (palier.first ?? "").replacingOccurrences(of: ".", with: ","), aide: "kg", clavier: .decimalPad,
                                                 cible: .palier(ei: ei, si: si, pi: pi, champ: .poids)))
                        } label: {
                            Case(texte: (palier.first ?? "").isEmpty ? "Poids" : (palier.first ?? "").replacingOccurrences(of: ".", with: ","), vide: (palier.first ?? "").isEmpty)
                        }
                        .buttonStyle(.plain)
                        Button {
                            saisir(ValeurASaisir(titre: "Palier \(pi + 1) — répétitions", depart: palier.last ?? "", aide: "répétitions", clavier: .numberPad,
                                                 cible: .palier(ei: ei, si: si, pi: pi, champ: .reps)))
                        } label: {
                            Case(texte: (palier.last ?? "").isEmpty ? "Reps" : (palier.last ?? ""), vide: (palier.last ?? "").isEmpty)
                        }
                        .buttonStyle(.plain)
                        Spacer(minLength: 0)
                        Button { withAnimation { modele.retirerPalier(ei, si, pi) } } label: { Image(systemName: "xmark").toucherLarge() }
                            .accessibilityLabel("Supprimer ce palier")
                    }
                }
                Button { withAnimation { modele.ajouterPalier(ei, si) } } label: { Text("+ Ajouter un palier").toucherLarge(8) }
                    .font(.footnote.weight(.medium))
            }
        }
    }
}
