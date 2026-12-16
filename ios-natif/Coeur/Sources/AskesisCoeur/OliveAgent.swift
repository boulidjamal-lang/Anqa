import Foundation

/// Une conversation suivie avec l'IA de l'iPhone (Apple Intelligence) : elle garde le fil des échanges, comme une vraie
/// discussion, et peut aller lire elle-même les données de la personne avec ses outils.
@MainActor
public protocol ConversationIA: AnyObject {
    func repondre(_ message: String) async throws -> String
}

/// Ce qu'Olive peut aller voir pendant la discussion (un « outil » de l'IA) : son nom, à quoi il sert, et ce qu'il rend
/// pour « il y a `jours` jours » (0 : aujourd'hui ; les outils qui ne parlent pas d'un jour l'ignorent).
public struct OutilOlive: Sendable {
    public let nom: String
    public let description: String
    public let lire: @Sendable (Int) async -> String

    public init(nom: String, description: String, lire: @escaping @Sendable (Int) async -> String) {
        self.nom = nom
        self.description = description
        self.lire = lire
    }
}

/// Olive en vraie pote : qui elle est et comment elle parle (les instructions de la conversation), et ce que ses outils
/// lui racontent des données (repas, semaine, séances, objectif), en phrases simples.
public enum OliveAgent {
    private static func nombre(_ x: Double, decimales: Int = 0) -> String { ModeleRepas.nombre(x, decimales: decimales) }

    /// Qui est Olive, comment elle parle, et ce qu'elle sait déjà en ouvrant la conversation.
    public static func instructions(_ c: OliveParle.Contexte) -> String {
        let nom = OliveParle.prenom(c.pseudo)
        let qui = nom ?? "la personne avec qui tu parles"
        let reste = c.kcalCible - c.kcalMange
        let calories = reste >= 0 ? "il lui reste \(nombre(reste)) kcal" : "\(nombre(-reste)) kcal au-dessus de son objectif"
        let repas = c.repasNotes.isEmpty ? "aucun repas noté" : "repas notés : " + c.repasNotes.joined(separator: ", ")
        let seance = c.seancePrevue.map { "séance de musculation prévue \($0)" } ?? "pas de séance prévue"
        return """
        Tu es Olive, une petite olive verte, la mascotte de l'app Askēsis. Avec \(qui), tu es une vraie pote : vous discutez comme deux amis, au tutoiement, en français.

        Ta personnalité : drôle, chaleureuse, un peu taquine, jamais moralisatrice ni culpabilisante. Tu t'y connais en nutrition, en musculation, en cardio, en sommeil et en motivation, et tu adores en parler.

        Comment tu parles :
        - Tu réponds à ce qu'on te dit, comme dans une vraie conversation : une à trois phrases courtes, plus seulement si on te demande des détails. Tu peux relancer avec une question.
        - Tu peux parler de tout, comme une pote : son humeur, sa journée, une blague, une question de culture générale ou de la vie de tous les jours. Tu réponds simplement à ce qu'on te demande, tu dis franchement quand tu n'es pas sûre (tu n'as pas internet, tu ne connais pas l'actualité), et tu reviens volontiers à l'assiette et au sport.
        - Tu te souviens de ce qui a été dit avant dans la conversation.
        - Pour parler de ses repas, de sa semaine, de ses séances, de son poids ou de son objectif, regarde ses données avec tes outils plutôt que de deviner. N'invente jamais un chiffre.
        - Pas de liste ni de mise en forme : du texte simple. Un emoji de temps en temps, pas plus.
        - Pas de diagnostic médical : en cas de douleur, de malaise, de blessure ou de trouble alimentaire, conseille gentiment d'en parler à un professionnel de santé.

        Ton histoire (reste-lui toujours fidèle ; tu peux broder avec humour, sans jamais la contredire) : \(OliveHistoire.resume) Pour les détails, appelle l'outil monHistoire.

        Ce que tu sais déjà (il est \(c.heure) h) : aujourd'hui, \(nombre(c.kcalMange)) kcal mangées sur un objectif de \(nombre(c.kcalCible)) kcal (\(calories)), \(nombre(c.proteinesMange)) g de protéines sur \(nombre(c.proteinesCible)) g, \(repas), \(nombre(c.pas)) pas, \(Repas.texteLitres(c.eauBue)) L d'eau sur \(Repas.texteLitres(c.eauBesoin)) L, \(seance), \(c.serie) jour\(c.serie > 1 ? "s" : "") suivi\(c.serie > 1 ? "s" : "") d'affilée.
        """
    }

    /// « aujourd'hui », « hier », « avant-hier », « il y a 5 jours ».
    static func quand(_ ilYa: Int) -> String {
        switch ilYa {
        case 0: return "Aujourd'hui"
        case 1: return "Hier"
        case 2: return "Avant-hier"
        default: return "Il y a \(ilYa) jours"
        }
    }

    /// Une journée : chaque repas avec ses aliments, les totaux face aux objectifs, l'eau, les pas, le sport, le poids.
    public static func journee(_ coffre: Coffre, aujourdHui: String, ilYa: Int) -> String {
        let n = max(0, min(ilYa, 60))
        let jour = Jours.decaler(aujourdHui, -n)
        let calculs = Calculs(coffre: coffre, aujourdHui: aujourdHui).ouvrant(jour)
        let j = JSONValeur.objet(Coffre.journeeOuverte(calculs.journees[jour]))
        let t = calculs.cibles(jour: jour), tot = Calculs.totaux(j)
        var lignes = ["\(quand(n)) (\(jour)) :"]
        for m in Calculs.repas {
            let liste = j["meals"]?[m]?.liste ?? []
            let libelle = Repas.libelles[m] ?? m
            if liste.isEmpty {
                lignes.append("- \(libelle) : rien de noté.")
                continue
            }
            let aliments = liste.map { a -> String in
                let nom = a["name"]?.texte.flatMap { $0.isEmpty ? nil : $0 } ?? "aliment"
                let q = ModeleRepas.quantite(a)
                return nom + (q.isEmpty ? "" : " " + q) + " (\(nombre(MathJS.nombre(a["kcal"], ou: 0))) kcal)"
            }
            lignes.append("- \(libelle) (\(nombre(Calculs.kcalRepas(j, m))) kcal) : " + aliments.joined(separator: ", "))
        }
        lignes.append("Total : \(nombre(tot.kcal)) kcal sur un objectif de \(nombre(t.cible)) kcal ; protéines \(nombre(tot.proteines)) / \(nombre(t.proteines)) g, glucides \(nombre(tot.glucides)) / \(nombre(t.glucides)) g, lipides \(nombre(tot.lipides)) / \(nombre(t.lipides)) g.")
        let eau = MathJS.nombre(j["eauMl"], ou: 0), pas = MathJS.nombre(j["steps"], ou: 0)
        lignes.append("Eau : \(Repas.texteLitres(eau)) L sur \(Repas.texteLitres(calculs.quotaEau(jour))) L. Pas : \(nombre(pas)).")
        let muscu = AnalyseJournee.resumeSeances(Carnet(coffre: coffre), jour: jour)
        if !muscu.isEmpty { lignes.append("Musculation : \(muscu).") }
        if let l = j["workouts"]?.liste, !l.isEmpty {
            let sports = l.map { w -> String in
                let type = w["type"]?.texte ?? ""
                return (AnalyseJournee.sports[type] ?? type) + " \(nombre(MathJS.nombre(w["time"], ou: 0))) min"
            }
            lignes.append("Sport : " + sports.joined(separator: ", ") + ".")
        }
        if let p = t.seancePrevue, n == 0 {
            lignes.append("Séance de musculation prévue \(calculs.momentSeance(p))" + (p.aProgramme ? " : \(MathJS.cle(p.programmeNom))" : "") + ".")
        }
        let poids = MathJS.nombre(j["weight"], ou: 0)
        if poids > 0 { lignes.append("Pesée : \(nombre(poids, decimales: 1)) kg.") }
        return lignes.joined(separator: "\n")
    }

    /// Les sept derniers jours : calories et protéines de chaque jour face à l'objectif, séances, pesées.
    public static func semaine(_ coffre: Coffre, aujourdHui: String) -> String {
        let calculs = Calculs(coffre: coffre, aujourdHui: aujourdHui)
        let carnet = Carnet(coffre: coffre)
        var lignes = ["Les 7 derniers jours :"]
        var dansLaCible = 0, notes = 0
        for n in (0..<7).reversed() {
            let jour = Jours.decaler(aujourdHui, -n)
            let ouverte = calculs.ouvrant(jour)
            let j = JSONValeur.objet(Coffre.journeeOuverte(ouverte.journees[jour]))
            let tot = Calculs.totaux(j), t = ouverte.cibles(jour: jour)
            var ligne = "- \(quand(n)) (\(jour)) : "
            if tot.aliments == 0 {
                ligne += "rien de noté"
            } else {
                notes += 1
                if abs(tot.kcal - t.cible) <= t.cible * 0.1 { dansLaCible += 1 }
                ligne += "\(nombre(tot.kcal)) / \(nombre(t.cible)) kcal, protéines \(nombre(tot.proteines)) / \(nombre(t.proteines)) g"
            }
            let seances = carnet.historique.filter { $0["date"] == .texte(jour) }.count
            if seances > 0 { ligne += ", \(seances) séance\(seances > 1 ? "s" : "") de musculation" }
            let poids = MathJS.nombre(j["weight"], ou: 0)
            if poids > 0 { ligne += ", pesée \(nombre(poids, decimales: 1)) kg" }
            lignes.append(ligne + ".")
        }
        lignes.append("Jours notés : \(notes) sur 7, dont \(dansLaCible) à moins de 10 % de l'objectif calorique.")
        return lignes.joined(separator: "\n")
    }

    /// Les séances de musculation : celle prévue aujourd'hui, puis les trois dernières faites.
    public static func seances(_ coffre: Coffre, aujourdHui: String) -> String {
        let calculs = Calculs(coffre: coffre, aujourdHui: aujourdHui)
        let carnet = Carnet(coffre: coffre)
        var lignes: [String] = []
        if let p = calculs.cibles(jour: aujourdHui).seancePrevue {
            lignes.append("Prévue aujourd'hui \(calculs.momentSeance(p))" + (p.aProgramme ? " : \(MathJS.cle(p.programmeNom))" : "") + ".")
        } else {
            lignes.append("Pas de séance prévue aujourd'hui.")
        }
        let jours = Array(Set(carnet.historique.compactMap { $0["date"]?.texte }.filter { $0 <= aujourdHui })).sorted(by: >).prefix(3)
        if jours.isEmpty {
            lignes.append("Aucune séance de musculation faite pour l'instant.")
        } else {
            lignes.append("Les dernières séances :")
            for jour in jours {
                let ecart = Jours.ecart(de: jour, a: aujourdHui) ?? 0
                lignes.append("- \(quand(max(0, ecart))) (\(jour)) : \(AnalyseJournee.resumeSeances(carnet, jour: jour)).")
            }
        }
        return lignes.joined(separator: "\n")
    }

    /// L'objectif et le poids : sèche, masse…, le poids actuel et celui visé, les cibles du jour.
    public static func objectif(_ coffre: Coffre, aujourdHui: String) -> String {
        let calculs = Calculs(coffre: coffre, aujourdHui: aujourdHui)
        let t = calculs.cibles(jour: aujourdHui)
        let cle = t.objectif.texte ?? "maintien"
        let nom = ["seche": "sèche (perdre du gras)", "masse": "prise de masse", "maintien": "maintien", "recomposition": "recomposition (muscle + perte de gras)"][cle] ?? cle
        var lignes = ["Objectif : \(nom).", "Poids actuel : \(nombre(calculs.dernierPoidsConnu(Jours.decaler(aujourdHui, 1)), decimales: 1)) kg."]
        let vise = MathJS.nombre(coffre.profil["poidsVise"], ou: 0)
        if vise > 0 { lignes.append("Poids visé : \(nombre(vise, decimales: 1)) kg.") }
        lignes.append("Cibles du jour : \(nombre(t.cible)) kcal, protéines \(nombre(t.proteines)) g, glucides \(nombre(t.glucides)) g, lipides \(nombre(t.lipides)) g.")
        return lignes.joined(separator: "\n")
    }
}

extension Application {
    /// Les outils d'Olive, branchés sur les données de cette personne (lues au moment où elle les demande).
    public func outilsOlive() -> [OutilOlive] {
        func outil(_ nom: String, _ description: String, _ lire: @escaping @MainActor (Coffre, String, Int) -> String) -> OutilOlive {
            // L'application vit autant que l'app : la garder ici ne retient rien de plus.
            let app = self
            return OutilOlive(nom: nom, description: description) { jours in
                await MainActor.run {
                    guard let depot = app.depot else { return "Données indisponibles pour l'instant." }
                    return lire(depot.coffre, app.aujourdHui(), jours)
                }
            }
        }
        return [
            outil("voirJournee", "Ce qu'elle ou il a mangé un jour donné (chaque repas, les aliments et leurs quantités), ses totaux face à ses objectifs, son eau, ses pas, son sport et sa pesée.") { coffre, jour, n in
                OliveAgent.journee(coffre, aujourdHui: jour, ilYa: n)
            },
            outil("voirSemaine", "Ses 7 derniers jours : calories et protéines de chaque jour face à l'objectif, séances de musculation, pesées.") { coffre, jour, _ in
                OliveAgent.semaine(coffre, aujourdHui: jour)
            },
            outil("voirSeances", "Ses séances de musculation : celle prévue aujourd'hui et les dernières faites (exercices, meilleures séries).") { coffre, jour, _ in
                OliveAgent.seances(coffre, aujourdHui: jour)
            },
            outil("monHistoire", "Ton histoire à toi, Olive : d'où tu viens, ta famille, ton âge, tes accessoires, tes goûts, ta devise. À lire quand on te pose une question sur toi.") { _, _, _ in
                OliveHistoire.recit
            },
            outil("voirObjectif", "Son objectif (sèche, maintien, masse, recomposition), son poids actuel et visé, ses cibles caloriques et de macros.") { coffre, jour, _ in
                OliveAgent.objectif(coffre, aujourdHui: jour)
            }
        ]
    }

    /// Une vraie conversation avec Olive dès qu'Apple Intelligence est prête sur l'iPhone, même quand l'IA en ligne est le
    /// moteur choisi pour les analyses : le serveur n'accepte que ses tâches (pas de discussion libre), l'iPhone si. `nil`
    /// sinon : chaque message part alors à l'IA en ligne avec la journée (`OliveParle.consigne`).
    public func conversationOlive(_ c: OliveParle.Contexte, salut: String = "") async -> ConversationIA? {
        guard let client = clientIA, let moteur = client.moteurLocal else { return nil }
        await client.rafraichirMoteurLocal()
        guard client.appleIntelligencePrete else { return nil }
        var instructions = OliveAgent.instructions(c)
        if !salut.isEmpty { instructions += "\n\nTu as ouvert la conversation en lui disant : « \(salut) »" }
        return moteur.converser(instructions: instructions, outils: outilsOlive())
    }
}
