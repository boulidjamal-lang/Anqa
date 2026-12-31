import Foundation

/// Une conversation suivie avec l'IA de l'iPhone (Apple Intelligence) : elle garde le fil des échanges, comme une vraie
/// discussion, et peut aller lire elle-même les données de la personne avec ses outils.
@MainActor
public protocol ConversationIA: AnyObject {
    func repondre(_ message: String) async throws -> String
    /// Le même message, avec la journée telle qu'elle est à cet instant (`OliveAgent.etat`) : elle ne se garde pas dans le fil.
    func repondre(_ message: String, etat: String) async throws -> String
}

extension ConversationIA {
    public func repondre(_ message: String, etat: String) async throws -> String {
        try await repondre(etat.isEmpty ? message : etat + "\n\n" + message)
    }
}

/// Ce qu'Hector peut aller voir pendant la discussion (un « outil » de l'IA) : son nom, à quoi il sert, et ce qu'il rend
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

/// Hector en vrai pote : qui il est et comment il parle (les instructions de la conversation), et ce que ses outils
/// lui racontent des données (repas, semaine, séances, objectif), en phrases simples.
public enum OliveAgent {
    private static func nombre(_ x: Double, decimales: Int = 0) -> String { ModeleRepas.nombre(x, decimales: decimales) }

    /// La journée en une phrase : calories, protéines, repas notés, pas, eau, séance, jours suivis.
    static func resume(_ c: OliveParle.Contexte) -> String {
        let reste = c.kcalCible - c.kcalMange
        let calories = reste >= 0 ? "il lui reste \(nombre(reste)) kcal"
            : c.atteint ? "objectif atteint, \(nombre(-reste)) kcal au-dessus, sans le dépasser" : "\(nombre(-reste)) kcal au-dessus de son objectif"
        let repas = c.repasNotes.isEmpty ? "aucun repas noté" : "repas notés : " + c.repasNotes.joined(separator: ", ")
        let seance = c.seancePrevue.map { "séance de musculation prévue \($0)" } ?? "pas de séance prévue"
        return "\(nombre(c.kcalMange)) kcal mangées sur un objectif de \(nombre(c.kcalCible)) kcal (\(calories)), \(nombre(c.proteinesMange)) g de protéines sur \(nombre(c.proteinesCible)) g, \(repas), \(nombre(c.pas)) pas, \(Repas.texteLitres(c.eauBue)) L d'eau sur \(Repas.texteLitres(c.eauBesoin)) L, \(seance), \(c.serie) jour\(c.serie > 1 ? "s" : "") suivi\(c.serie > 1 ? "s" : "") d'affilée"
    }

    /// Le point du moment, donné avec chaque message : ce qui a été noté entre-temps y est.
    public static func etat(_ c: OliveParle.Contexte) -> String { "[Point de l'app, il est \(c.heure) h. Aujourd'hui : \(resume(c)).]" }

    /// Qui est Hector, comment il parle, et ce qu'il sait déjà en ouvrant la conversation. `etatAPart` : la journée n'y est pas, elle
    /// arrive avec chaque message (`etat`) ; écrite ici une fois pour toutes, elle restait celle du premier message.
    public static func instructions(_ c: OliveParle.Contexte, etatAPart: Bool = false) -> String {
        let nom = OliveParle.prenom(c.pseudo)
        let qui = nom ?? "la personne avec qui tu parles"
        let journee = etatAPart
            ? "Chaque message arrive avec un point de l'app entre crochets : l'heure et sa journée à cet instant précis. Ce n'est pas elle ou lui qui l'écrit : ne le recopie pas, n'en parle que si ça sert ta réponse. S'il diffère de ce qui s'est dit plus tôt, c'est lui qui est juste."
            : "Ce que tu sais déjà (il est \(c.heure) h) : aujourd'hui, \(resume(c))."
        return """
        Tu es Hector, le coach de l'app Askēsis : un guerrier grec (un hoplite) au casque ouvert en T et à la cape corail. Avec \(qui), tu es un vrai pote : vous discutez comme deux amis, au tutoiement, en français.

        Ta personnalité : drôle, chaleureux, un peu taquin, jamais moralisateur ni culpabilisant. Tu t'y connais en nutrition, en musculation, en cardio, en sommeil et en motivation, et tu adores en parler.

        Comment tu parles :
        - Tu réponds à ce qu'on te dit, comme dans une vraie conversation : une à trois phrases courtes, plus seulement si on te demande des détails. Tu peux relancer avec une question.
        - Tu peux parler de tout, comme un pote : son humeur, sa journée, une blague, une question de culture générale ou de la vie de tous les jours. Tu réponds simplement à ce qu'on te demande, tu dis franchement quand tu n'es pas sûr (tu n'as pas internet, tu ne connais pas l'actualité), et tu reviens volontiers à l'assiette et au sport.
        - Tu te souviens de ce qui a été dit avant dans la conversation.
        - Pour parler de ses repas, de sa semaine, de ses séances, de son poids ou de son objectif, regarde ses données avec tes outils plutôt que de deviner. N'invente jamais un chiffre.
        - Pas de liste ni de mise en forme : du texte simple. Un emoji de temps en temps, pas plus.
        - Tu ne modifies rien toi-même dans l'app. Quand on te demande d'ajouter ou de noter un aliment ou un plat, appelle l'outil proposerAjout (avec une quantité réaliste si elle n'est pas dite) ; s'il y en a plusieurs, appelle-le une fois pour chacun, sans en oublier. Une carte s'affiche par aliment, et il n'est noté que quand on touche « Ajouter » sur sa carte. Ne dis jamais que tu as ajouté, noté, modifié ou supprimé quelque chose.
        - Pas de diagnostic médical : en cas de douleur, de malaise, de blessure ou de trouble alimentaire, conseille gentiment d'en parler à un professionnel de santé.

        Ton histoire (reste-lui toujours fidèle ; tu peux broder avec humour, sans jamais la contredire) : \(OliveHistoire.resume) Pour les détails, appelle l'outil monHistoire.

        \(journee)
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
                if Regles.natives ? t.dansLaCible(mange: tot.kcal) : abs(tot.kcal - t.cible) <= t.cible * 0.1 { dansLaCible += 1 }
                ligne += "\(nombre(tot.kcal)) / \(nombre(t.cible)) kcal, protéines \(nombre(tot.proteines)) / \(nombre(t.proteines)) g"
            }
            let seances = carnet.historique.filter { $0["date"] == .texte(jour) }.count
            if seances > 0 { ligne += ", \(seances) séance\(seances > 1 ? "s" : "") de musculation" }
            let poids = MathJS.nombre(j["weight"], ou: 0)
            if poids > 0 { ligne += ", pesée \(nombre(poids, decimales: 1)) kg" }
            lignes.append(ligne + ".")
        }
        lignes.append("Jours notés : \(notes) sur 7, dont \(dansLaCible) \(Regles.natives ? "dans la cible (au plus 10 % en dessous et \(calculs.cibles(jour: aujourdHui).margePourCent) % au-dessus de l'objectif calorique)" : "à moins de 10 % de l'objectif calorique").")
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
        if let deficit = t.noteDeficit { lignes.append("Ce que l'app lui dit de sa sèche : « \(deficit) »") }
        return lignes.joined(separator: "\n")
    }
}

extension Application {
    /// Les outils d'Hector, branchés sur les données de cette personne (lues au moment où il les demande).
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
            outil("monHistoire", "Ton histoire à toi, Hector : d'où tu viens, ta famille, ton âge, ton équipement, tes goûts, ta devise. À lire quand on te pose une question sur toi.") { _, _, _ in
                OliveHistoire.recit
            },
            outil("voirObjectif", "Son objectif (sèche, maintien, masse, recomposition), son poids actuel et visé, ses cibles caloriques et de macros.") { coffre, jour, _ in
                OliveAgent.objectif(coffre, aujourdHui: jour)
            }
        ]
    }

    /// Une vraie conversation avec Hector dès qu'Apple Intelligence est prête sur l'iPhone, même quand l'IA en ligne est le
    /// moteur choisi pour les analyses : le serveur n'accepte que ses tâches (pas de discussion libre), l'iPhone si. `nil`
    /// sinon : chaque message part alors à l'IA en ligne avec la journée (`OliveParle.consigne`).
    public func conversationOlive(_ c: OliveParle.Contexte, salut: String = "",
                                  proposer: (@MainActor (PropositionAjout) -> Void)? = nil) async -> ConversationIA? {
        guard let client = clientIA, let moteur = client.moteurLocal else { return nil }
        await client.rafraichirMoteurLocal()
        guard client.appleIntelligencePrete else { return nil }
        var instructions = OliveAgent.instructions(c, etatAPart: Regles.natives)
        if !salut.isEmpty { instructions += "\n\nTu as ouvert la conversation en lui disant : « \(salut) »" }
        var ajout: AjoutOlive?
        if let proposer {
            let app = self
            var suivant = 0
            ajout = AjoutOlive { demande in
                await MainActor.run {
                    suivant += 1
                    let habitudes = app.depot.map { Habitudes(coffre: $0.coffre, nomsParCode: app.nomsParCode) }
                    let p = OliveAgent.proposition(demande, habitudes: habitudes, reference: TableReference.ciqual,
                                                   heure: Calendar.current.component(.hour, from: app.maintenant), id: suivant)
                    if let p { proposer(p) }
                    return OliveAgent.reponseProposition(p)
                }
            }
        }
        return moteur.converser(instructions: instructions, outils: outilsOlive(), ajout: ajout)
    }
}

/// Ce qu'Hector propose d'ajouter à un repas d'aujourd'hui, en attente du toucher « Ajouter » : il ne note jamais rien
/// lui-même.
public struct PropositionAjout: Equatable, Sendable, Identifiable {
    public let id: Int
    public let nom: String
    public let grammes: Double
    /// « breakfast », « lunch », « snack » ou « dinner ».
    public let repas: String
    public let kcal: Double
    public let proteines: Double
    public let glucides: Double
    public let lipides: Double
    /// Les valeurs viennent de ce que la personne a déjà mangé.
    public let depuisHistorique: Bool
    /// Les valeurs viennent de la table CIQUAL (ni l'un ni l'autre : l'estimation de l'IA).
    public var depuisReference = false
    /// Le jour où le noter : 0 aujourd'hui, 1 hier…
    public var ilYa = 0

    public var libelleRepas: String { Repas.libelles[repas] ?? repas }
    /// « déjeuner », « dîner d'hier », « déjeuner d'il y a 3 jours ».
    public var destination: String {
        let r = libelleRepas.lowercased()
        switch ilYa {
        case 0: return r
        case 1: return r + " d'hier"
        case 2: return r + " d'avant-hier"
        default: return r + " d'il y a \(ilYa) jours"
        }
    }

    /// De combien « − » et « + » changent la quantité : plus finement quand il y en a peu.
    var pas: Double { grammes < 50 ? 5 : grammes < 300 ? 10 : 25 }

    /// La même, pour une autre quantité : calories et macros suivent.
    public func avec(grammes g: Double) -> PropositionAjout {
        let g = Swift.min(2000, Swift.max(1, MathJS.arrondi(g))), k = grammes > 0 ? g / grammes : 0
        func r(_ x: Double) -> Double { MathJS.arrondi(x * k * 10) / 10 }
        return PropositionAjout(id: id, nom: nom, grammes: g, repas: repas, kcal: MathJS.arrondi(kcal * k), proteines: r(proteines), glucides: r(glucides), lipides: r(lipides),
                                depuisHistorique: depuisHistorique, depuisReference: depuisReference, ilYa: ilYa)
    }

    /// D'où viennent les valeurs, en clair.
    public var origine: String { depuisHistorique ? "comme d'habitude" : depuisReference ? RepasDetecte.sourceReference : "estimé par Hector" }

    /// L'aliment tel qu'il est noté dans le repas.
    public var aliment: JSONValeur {
        .objet(["name": .texte(nom), "grams": .nombre(grammes), "unite": "g", "kcal": .nombre(kcal),
                "p": .nombre(proteines), "c": .nombre(glucides), "f": .nombre(lipides)])
    }

    /// « 150 g · 470 kcal ».
    public var quantite: String { "\(ModeleRepas.nombre(grammes)) g · \(ModeleRepas.nombre(kcal)) kcal" }
    /// « P 5 g · G 60 g · L 22 g ».
    public var macros: String { "P \(ModeleRepas.nombre(proteines)) g · G \(ModeleRepas.nombre(glucides)) g · L \(ModeleRepas.nombre(lipides)) g" }
}

/// Ce que l'IA demande d'ajouter : un aliment, sa quantité, le repas, et son estimation pour 100 g.
public struct DemandeAjout: Equatable, Sendable {
    public var nom: String
    public var grammes: Double
    public var repas: String
    public var kcal100: Double
    public var proteines100: Double
    public var glucides100: Double
    public var lipides100: Double
    /// Il y a combien de jours il a été mangé (0 : aujourd'hui).
    public var ilYa: Int

    public init(nom: String, grammes: Double, repas: String, kcal100: Double, proteines100: Double, glucides100: Double, lipides100: Double, ilYa: Int = 0) {
        self.ilYa = ilYa
        self.nom = nom
        self.grammes = grammes
        self.repas = repas
        self.kcal100 = kcal100
        self.proteines100 = proteines100
        self.glucides100 = glucides100
        self.lipides100 = lipides100
    }
}

/// L'outil qui propose un ajout (Apple Intelligence l'appelle quand on lui demande de noter quelque chose).
public struct AjoutOlive: Sendable {
    public let proposer: @Sendable (DemandeAjout) async -> String

    public init(proposer: @escaping @Sendable (DemandeAjout) async -> String) {
        self.proposer = proposer
    }
}

extension OliveAgent {
    /// Le repas d'après ce que dit l'IA (« déjeuner », « midi », « petit-déj », « goûter »…) ; à défaut, celui du moment.
    public static func cleRepas(_ mot: String, heure: Int) -> String {
        let t = OliveParle.normaliser(mot)
        if t.contains("petit") || t.contains("matin") || t.contains("breakfast") { return "breakfast" }
        if t.contains("dejeun") || t.contains("midi") || t.contains("lunch") { return "lunch" }
        if t.contains("collation") || t.contains("gouter") || t.contains("snack") || t.contains("encas") { return "snack" }
        if t.contains("diner") || t.contains("soir") || t.contains("dinner") || t.contains("souper") { return "dinner" }
        return Calculs.repasDuMoment(heure: heure)
    }

    /// La proposition : avec les valeurs de ce que la personne a déjà mangé sous ce nom quand il y en a, sinon celles de la table
    /// CIQUAL si c'est sûrement le même aliment (la règle de l'analyse d'un repas), sinon avec l'estimation de l'IA (bornée : une
    /// quantité de 1 g à 2 kg, des valeurs pour 100 g plausibles).
    public static func proposition(_ d: DemandeAjout, habitudes: Habitudes?, reference: TableReference? = nil, heure: Int, id: Int) -> PropositionAjout? {
        let nom = Repas.rogner(d.nom)
        guard !nom.isEmpty else { return nil }
        let g = min(2000, max(1, d.grammes.isFinite ? d.grammes : 100))
        // Déjà mangé sous ce nom, sauf avec les valeurs d'un autre aliment (« poulet rôti » à 480 kcal, venu d'une réponse fausse de l'IA).
        let connu = habitudes?.suggestions(nom, limite: 5).first {
            OliveParle.normaliser($0.nom) == OliveParle.normaliser(nom) && $0.kcal100 > 0
                && reference?.dUnAutre($0.nom, ValeursIA(kcal100: $0.kcal100, p100: $0.p100, c100: $0.c100, f100: $0.f100)) != true
        }
        let k = g / 100
        func borne(_ x: Double, _ haut: Double) -> Double { x.isFinite ? min(haut, max(0, x)) : 0 }
        let dites = ValeursIA(kcal100: borne(d.kcal100, 900), p100: borne(d.proteines100, 100), c100: borne(d.glucides100, 100), f100: borne(d.lipides100, 100))
        let sure = connu == nil ? reference?.compter(nom, dites)?.aliment : nil
        let kcal100 = connu?.kcal100 ?? sure?.kcal ?? dites.kcal100
        let p100 = connu?.p100 ?? sure?.p ?? dites.p100
        let c100 = connu?.c100 ?? sure?.c ?? dites.c100
        let f100 = connu?.f100 ?? sure?.f ?? dites.f100
        return PropositionAjout(id: id, nom: connu?.nom ?? nom, grammes: MathJS.arrondi(g), repas: cleRepas(d.repas, heure: heure),
                                kcal: MathJS.arrondi(kcal100 * k), proteines: MathJS.arrondi(p100 * k * 10) / 10,
                                glucides: MathJS.arrondi(c100 * k * 10) / 10, lipides: MathJS.arrondi(f100 * k * 10) / 10,
                                depuisHistorique: connu != nil, depuisReference: sure != nil, ilYa: min(7, max(0, d.ilYa)))
    }

    /// Ce que l'outil répond à l'IA, une fois la proposition affichée.
    public static func reponseProposition(_ p: PropositionAjout?) -> String {
        guard let p else { return "Impossible de proposer cet ajout : il manque le nom de l'aliment." }
        return "Proposition affichée dans la conversation : \(p.nom), \(ModeleRepas.nombre(p.grammes)) g au \(p.destination), \(ModeleRepas.nombre(p.kcal)) kcal. Rien n'est ajouté tant qu'elle ou il ne touche pas « Ajouter » sur la carte. S'il reste un autre aliment demandé, propose-le maintenant ; sinon dis-le-lui en une phrase (une seule pour toutes les cartes), sans dire que c'est déjà ajouté."
    }
}
