import Foundation

/// Un lien entre deux comptes (`gymbro_mes_liens`) : le nom de l'autre, qui a demandé, et si c'est accepté.
public struct LienGymbro: Equatable, Sendable, Identifiable {
    public var id: String { pseudo.lowercased() }
    public let pseudo: String
    /// La demande vient de l'autre (à accepter ou refuser), sinon c'est moi qui l'ai envoyée.
    public let recue: Bool
    public let acceptee: Bool
}

/// Une séance d'un gymbro dans le fil d'activité (`gymbro_fil`), avec les respects reçus.
public struct SeanceAmi: Equatable, Sendable, Identifiable {
    public var id: String { pseudo.lowercased() + "/" + seance }
    public let pseudo: String
    public let seance: String
    public let donnees: JSONValeur
    public var respects: Int
    public var monRespect: Bool
}

/// Un respect reçu sur une de mes séances.
public struct RespectRecu: Equatable, Sendable {
    public let pseudo: String
    /// Quand, en millisecondes depuis 1970.
    public let quand: Double
}

/// Ce que dit le profil d'un gymbro : sa bio, sa photo, depuis quand il est là (`gymbro_profils`).
public struct ProfilAmi: Equatable, Sendable {
    public let pseudo: String
    public let bio: String
    /// Une photo JPEG en `data:` (40 000 signes au plus), ou `nil`.
    public let avatar: String?
    public let membreDepuis: Double?
}

/// La saison d'un gymbro, telle qu'il l'a publiée (`gymbro_saisons`).
public struct SaisonAmie: Equatable, Sendable {
    public let pseudo: String
    public let saisonId: String
    public let xp: Int
    public let cadre: String?
}

/// Une ligne d'un classement : moi ou un gymbro, et sa valeur.
public struct ParticipantClassement: Equatable, Sendable, Identifiable {
    public var id: String { moi ? "moi" : pseudo.lowercased() }
    public let pseudo: String
    public let moi: Bool
    public let v: Double
    public let cadre: String?
}

/// Un gymbro dans la rangée de Séance : son nom, sa photo, et s'il s'entraîne.
public struct RondGymbro: Equatable, Sendable, Identifiable {
    public var id: String { pseudo.lowercased() }
    public let pseudo: String
    public let photo: String?
    public let enSeance: Bool
    /// « en séance », sinon le jour de sa dernière séance partagée : « aujourd'hui », « hier », « samedi », « 28 nov. » (vide : aucune
    /// ces 14 derniers jours).
    public let quand: String
}

/// Ce que Gymbro montre en s'ouvrant : un de ses onglets, la recherche d'un nom, la fiche d'un gymbro ou sa séance en direct.
public enum OuvertureGymbro: Hashable, Sendable, Identifiable {
    case activite, classement, amis, ajouter, fiche(String), direct(String)
    public var id: Self { self }
}

public enum Gymbro {
    /// La rangée de Séance : mes gymbros acceptés ; ceux qui s'entraînent d'abord, puis du plus récemment entraîné au plus ancien.
    static func ronds(_ liens: [LienGymbro], photos: [String: String], dernieres: [String: String], enSeance: Set<String>, aujourdHui: String) -> [RondGymbro] {
        func rang(_ l: LienGymbro) -> String { enSeance.contains(l.id) ? "~" : dernieres[l.id] ?? "" }
        return liens.filter(\.acceptee)
            .sorted { rang($0) != rang($1) ? rang($0) > rang($1) : $0.pseudo.localizedCompare($1.pseudo) == .orderedAscending }
            .map { l in
                let direct = enSeance.contains(l.id)
                return RondGymbro(pseudo: l.pseudo, photo: photos[l.id], enSeance: direct, quand: direct ? "en séance" : dernieres[l.id].map { quand($0, aujourdHui: aujourdHui) } ?? "")
            }
    }

    /// Un jour en un mot : « aujourd'hui », « hier », « samedi » (moins d'une semaine), puis « 28 nov. ».
    static func quand(_ jour: String, aujourdHui: String) -> String {
        let n = Jours.ecart(de: jour, a: aujourdHui) ?? 0
        if n <= 0 { return "aujourd'hui" }
        if n == 1 { return "hier" }
        if n < 7, let j = Calculs.jourSemaine(jour) { return Calculs.nomsJours[j] }
        return dateRelative(jour, aujourdHui: aujourdHui)
    }

    /// Les messages du serveur, dans l'ordre de l'appli web : le premier dont le nom est dans l'erreur l'emporte (`ERREURS_GYMBRO`).
    static let erreurs: [(cle: String, texte: String)] = [
        ("pseudo_inconnu", "Ce nom d'utilisateur n'existe plus."),
        ("soi_meme", "Tu ne peux pas t'ajouter toi-même."),
        ("trop_de_demandes", "Tu as déjà 30 demandes en attente : attends qu'elles soient acceptées ou annule-en."),
        ("compte_bloque", "Ton compte est suspendu."),
        ("pas_gymbro", "Vous n'êtes plus gymbros."),
        ("seance_inconnue", "Cette séance n'existe plus."),
        ("non_connecte", "Connecte-toi pour ajouter un gymbro."),
        ("bloque", "Impossible : l'un de vous a bloqué l'autre."),
        ("trop_de_signalements", "Tu as déjà fait beaucoup de signalements aujourd'hui : réessaie demain.")
    ]

    /// Ce qu'on dit d'une erreur (`messageErreurGymbro`).
    public static func message(_ e: Error) -> String {
        var texte = "\(e)"
        if let s = e as? ErreurServeur {
            switch s {
            case .refus(_, let code, let message): texte = message.isEmpty ? code : message
            case .reseau(let m), .illisible(let m): texte = m
            }
        }
        if let trouve = erreurs.first(where: { texte.contains($0.cle) }) { return trouve.texte }
        return "Erreur : " + texte
    }

    /// Les liens lus du serveur : seules les valeurs connues sont gardées (des données venues d'autres comptes).
    static func liens(_ lignes: [JSONValeur]) -> [LienGymbro] {
        lignes.compactMap { r in
            guard let pseudo = r["pseudo"]?.texte, !pseudo.isEmpty else { return nil }
            return LienGymbro(pseudo: pseudo, recue: r["sens"]?.texte == "recue", acceptee: r["statut"]?.texte == "acceptee")
        }
    }

    static func estDateIso(_ v: JSONValeur?) -> Bool {
        guard let t = v?.texte, t.utf8.count == 10 else { return false }
        return Assainir.estJour(t)
    }

    /// Une séance du fil, ou `nil` si elle n'a pas la forme attendue (`nettoyerSeanceFil`).
    static func seanceDuFil(_ r: JSONValeur) -> SeanceAmi? {
        guard let pseudo = r["pseudo"]?.texte, !pseudo.isEmpty, let id = r["seance_id"]?.texte else { return nil }
        guard let d = r["donnees"], estDateIso(d["date"]), d["exercices"]?.liste != nil else { return nil }
        let n = MathJS.nombre(r["respects"], ou: 0)
        return SeanceAmi(pseudo: pseudo, seance: id, donnees: d, respects: Int(MathJS.max(0, n.rounded(.down))), monRespect: r["mon_respect"] == .bool(true))
    }

    public static func avatarValide(_ a: JSONValeur?) -> String? {
        guard let t = a?.texte, t.utf8.count <= 40000, t.hasPrefix("data:image/jpeg;base64,") else { return nil }
        let corps = t.dropFirst("data:image/jpeg;base64,".count)
        guard !corps.isEmpty, corps.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "+" || $0 == "/" || $0 == "=") }) else { return nil }
        return t
    }

    /// `Date.parse` d'une date ISO 8601 du serveur, en millisecondes depuis 1970 (0 si elle est illisible).
    static func millisecondes(iso: String?) -> Double {
        guard let iso else { return 0 }
        let avec = ISO8601DateFormatter(), sans = ISO8601DateFormatter()
        avec.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        sans.formatOptions = [.withInternetDateTime]
        guard let d = avec.date(from: iso) ?? sans.date(from: iso) else { return 0 }
        return (d.timeIntervalSince1970 * 1000).rounded()
    }

    /// La teinte (0 à 359) de la bulle d'un nom : la même pour tout le monde (`teinteAvatar`).
    public static func indiceTeinte(_ pseudo: String, parmi n: Int) -> Int {
        var h: UInt32 = 0
        for u in pseudo.lowercased().unicodeScalars { h = UInt32(truncatingIfNeeded: UInt64(h) &* 31 &+ UInt64(u.value)) }
        return Int(h) % max(1, n)
    }

    // MARK: Le résumé d'une séance

    public struct Meilleure: Equatable, Sendable {
        public let poids: Double
        public let reps: Int
        public let nom: String
    }

    public struct ResumeSeance: Equatable, Sendable {
        public let series: Int
        public let volume: Int
        public let meilleure: Meilleure?
        public let duree: Int
        public let muscles: [String]
        public let titre: String
    }

    /// Ce qu'il faut savoir d'une séance d'un gymbro (`resumeSeanceFil`).
    public static func resume(_ d: JSONValeur, carnet: Carnet) -> ResumeSeance {
        var series = 0, volume = 0.0
        var meilleure: Meilleure?
        var parGroupe: [(groupe: String, n: Int)] = []
        for e in d["exercices"]?.liste ?? [] {
            guard let liste = e["series"]?.liste else { continue }
            let faites = liste.filter { MathJS.vrai($0) && MathJS.vrai($0["fait"]) }
            if faites.isEmpty { continue }
            series += faites.count
            let exo = carnet.trouver(e["exerciceId"])
            if let exo, Bibliotheque.nomsGroupes[exo.groupe] != nil {
                if let i = parGroupe.firstIndex(where: { $0.groupe == exo.groupe }) { parGroupe[i].n += faites.count } else { parGroupe.append((exo.groupe, faites.count)) }
            }
            for x in faites {
                let p = MathJS.nombre(x["poids"]), r = MathJS.nombre(x["reps"])
                guard p > 0 && p < 1000 && r > 0 && r < 1000 else { continue }
                volume += p * r
                if meilleure == nil || p > meilleure!.poids || (p == meilleure!.poids && Int(MathJS.arrondi(r)) > meilleure!.reps) {
                    let nom = exo?.nom ?? ((e["nom"]?.texte).flatMap { $0.isEmpty ? nil : String($0.prefix(60)) } ?? "Exercice")
                    meilleure = Meilleure(poids: p, reps: Int(MathJS.arrondi(r)), nom: nom)
                }
            }
        }
        var duree = MathJS.nombre(d["dureeMin"])
        if !(duree > 0) && MathJS.nombre(d["fin"]) > MathJS.nombre(d["debut"]) { duree = MathJS.arrondi((MathJS.nombre(d["fin"]) - MathJS.nombre(d["debut"])) / 60000) }
        if !(duree > 0 && duree < 600) { duree = 0 }
        let muscles = parGroupe.enumerated().sorted { a, b in a.element.n == b.element.n ? a.offset < b.offset : a.element.n > b.element.n }
            .prefix(3).map { Bibliotheque.nomGroupe($0.element.groupe) }
        let titre = (d["programmeNom"]?.texte).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : String($0.prefix(60)) } ?? "Séance libre"
        return ResumeSeance(series: series, volume: Int(MathJS.arrondi(volume)), meilleure: meilleure, duree: Int(MathJS.arrondi(duree)), muscles: Array(muscles), titre: titre)
    }

    /// Cette séance bat-elle un record de son auteur (`recordSeanceGymbro`) ? Son meilleur 1RM estimé d'un exercice dépasse tout
    /// ce qu'il a partagé avant (`historique`, ses séances sur 90 jours) ; on garde l'exercice qui progresse le plus.
    public static func record(_ d: JSONValeur, historique: [JSONValeur], carnet: Carnet) -> (nom: String, poids: Double, reps: Int)? {
        guard let date = d["date"]?.texte else { return nil }
        let avant = historique.filter { MathJS.avant($0["date"]?.texte ?? "", date) }
        var mieux: (gain: Double, poids: Double, reps: Int, nom: String)?
        for e in d["exercices"]?.liste ?? [] where e["series"]?.liste != nil {
            guard let ici = carnet.meilleur(e["exerciceId"], dans: [d]), let prec = carnet.meilleur(e["exerciceId"], dans: avant) else { continue }
            let p = MathJS.nombre(ici.poids), r = MathJS.nombre(ici.reps)
            guard p > 0 && p < 1000 && r > 0 && r < 1000, ici.valeur > prec.valeur * 1.001 else { continue }
            let gain = ici.valeur / prec.valeur
            if let m = mieux, gain <= m.gain { continue }
            let nom = carnet.trouver(e["exerciceId"])?.nom ?? ((e["nom"]?.texte).flatMap { $0.isEmpty ? nil : String($0.prefix(60)) } ?? "Exercice")
            mieux = (gain, p, Int(MathJS.arrondi(r)), nom)
        }
        return mieux.map { ($0.nom, $0.poids, $0.reps) }
    }

    /// « Aujourd'hui », « Hier », « Il y a 3 jours », « 5 déc. » (`dateRelativeFil`).
    public static func dateRelative(_ iso: String, aujourdHui: String) -> String {
        let n = Jours.ecart(de: iso, a: aujourdHui) ?? 0
        if n <= 0 { return "Aujourd'hui" }
        if n == 1 { return "Hier" }
        if n < 7 { return "Il y a \(n) jours" }
        guard let num = Jours.numero(iso) else { return iso }
        let (_, m, j) = Jours.civil(num)
        return "\(j) \(["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."][m - 1])"
    }

    /// Les semaines d'affilée avec au moins une séance (`semainesDAffilee`).
    public static func semainesDAffilee(_ historique: [JSONValeur], aujourdHui: String) -> Int {
        var semaines = Set<String>()
        for h in historique where estDateIso(h["date"]) { semaines.insert(Calculs.lundiDe(h["date"]?.texte ?? "")) }
        var lundi = Calculs.lundiDe(aujourdHui)
        if !semaines.contains(lundi) { lundi = Jours.decaler(lundi, -7) }
        var n = 0
        while semaines.contains(lundi) { n += 1; lundi = Jours.decaler(lundi, -7) }
        return n
    }

    /// Le classement de la saison (`classementSaison`) : moi et mes gymbros acceptés qui ont publié la saison en cours, par XP.
    public static func classementSaison(moi pseudo: String, xp: Int, cadre: String?, saisonId: String, amies: [SaisonAmie], liens: [LienGymbro]) -> [ParticipantClassement] {
        var liste = [ParticipantClassement(pseudo: pseudo, moi: true, v: Double(xp), cadre: cadre)]
        for r in amies where r.saisonId == saisonId && liens.contains(where: { $0.acceptee && $0.pseudo.lowercased() == r.pseudo.lowercased() }) {
            liste.append(ParticipantClassement(pseudo: r.pseudo, moi: false, v: Double(r.xp), cadre: r.cadre))
        }
        return trier(liste)
    }

    /// Du plus grand au plus petit ; à égalité, moi d'abord, puis par nom.
    static func trier(_ liste: [ParticipantClassement]) -> [ParticipantClassement] {
        liste.sorted { a, b in
            if a.v != b.v { return a.v > b.v }
            if a.moi != b.moi { return a.moi }
            return a.pseudo.localizedCompare(b.pseudo) == .orderedAscending
        }
    }

    /// Ce qu'on écrit à côté d'une valeur du classement (`valeurClassement`) : « 12 séances », « 1,2 t », « 340 XP ».
    public static func valeurClassement(_ v: Double, mesure: String) -> (valeur: String, unite: String) {
        switch mesure {
        case "saison": return (JSONValeur.nombreFr(v, decimales: 0), "XP")
        case "volume": return v >= 1000 ? (JSONValeur.nombreFr(v / 1000, decimales: 1), "t") : (JSONValeur.chaineJS(v), "kg")
        case "seances": return (JSONValeur.chaineJS(v), v > 1 ? "séances" : "séance")
        default: return (JSONValeur.chaineJS(v), "sem.")
        }
    }

    /// La phrase sous le classement : ce qu'il manque pour gagner une place, ou l'avance si on mène (`renderClassementGymbros`).
    /// Le gras est écrit `<b>…</b>`, comme les textes du coach.
    public static func defi(_ liste: [ParticipantClassement], mesure: String) -> String? {
        guard liste.count >= 2, let i = liste.firstIndex(where: \.moi) else { return nil }
        func ecart(_ a: ParticipantClassement, _ b: ParticipantClassement) -> String {
            let e = a.v - b.v
            if mesure == "saison" { return JSONValeur.nombreFr(e, decimales: 0) + " XP" }
            if mesure == "volume" { return e >= 1000 ? { let (v, u) = valeurClassement(e, mesure: "volume"); return v + " " + u }() : JSONValeur.chaineJS(e) + " kg" }
            return JSONValeur.chaineJS(e) + (mesure == "seances" ? " séance" + (e > 1 ? "s" : "") : " semaine" + (e > 1 ? "s" : ""))
        }
        if i > 0 {
            let devant = liste[i - 1]
            if devant.v == liste[i].v { return "<b>À égalité</b> avec @\(devant.pseudo) : encore un effort pour passer devant" }
            if mesure == "regularite" { return "@\(devant.pseudo) a <b>\(ecart(devant, liste[i])) d'affilée</b> d'avance sur toi" }
            return "<b>Plus que \(ecart(devant, liste[i]))</b> pour passer devant @\(devant.pseudo)"
        }
        if liste[1].v == liste[0].v { return "<b>À égalité en tête</b> avec @\(liste[1].pseudo)" }
        return "<b>Tu mènes</b> avec \(ecart(liste[0], liste[1])) d'avance sur @\(liste[1].pseudo)"
    }
}
