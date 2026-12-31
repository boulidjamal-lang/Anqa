#if DEBUG && arch(arm64)
import Foundation
import QuartzCore

/// Pour les essais (`-mesurer oui`) : ce que fait le fil principal, regardé toutes les cinq millisecondes depuis un autre fil. Toutes les
/// cinq secondes, les fonctions où il a passé le plus de temps s'ajoutent à `askesis-profil.txt` (`scripts/gestes.sh … profil` le garde).
final class Releve: @unchecked Sendable {
    static let partage = Releve()
    private var fil: thread_act_t = 0
    private var haut: UInt = 0, bas: UInt = 0
    private var noms: [UInt: String] = [:]

    /// À appeler sur le fil principal.
    func commencer() {
        guard fil == 0 else { return }
        fil = pthread_mach_thread_np(pthread_self())
        haut = UInt(bitPattern: pthread_get_stackaddr_np(pthread_self()))
        bas = haut - UInt(pthread_get_stacksize_np(pthread_self()))
        let releveur = Thread { [self] in relever() }
        releveur.qualityOfService = .userInteractive
        releveur.stackSize = 1 << 20
        releveur.start()
    }

    private func relever() {
        let fil = self.fil, haut = self.haut, bas = self.bas, max = 200
        // Tout est prêt avant de suspendre le fil principal : il tient peut-être un verrou dont une allocation aurait besoin.
        let pile = UnsafeMutablePointer<UInt>.allocate(capacity: max), etat = UnsafeMutablePointer<arm_thread_state64_t>.allocate(capacity: 1)
        let brut = UnsafeMutableRawPointer(etat).assumingMemoryBound(to: natural_t.self)
        let mots = mach_msg_type_number_t(MemoryLayout<arm_thread_state64_t>.size / MemoryLayout<natural_t>.size)
        let debut = CACurrentMediaTime()
        var ouverte = debut, vues: [[UInt]] = []
        while true {
            usleep(5000)
            var n = 0, taille = mots
            guard thread_suspend(fil) == KERN_SUCCESS else { continue }
            if thread_get_state(fil, 6, brut, &taille) == KERN_SUCCESS {
                pile[0] = UInt(etat.pointee.__pc)
                pile[1] = UInt(etat.pointee.__lr)
                n = 2
                var cadre = UInt(etat.pointee.__fp)
                while n < max, cadre >= bas, cadre + 16 <= haut, cadre & 7 == 0, let p = UnsafePointer<UInt>(bitPattern: cadre) {
                    let suivant = p[0], retour = p[1]
                    if retour == 0 { break }
                    pile[n] = retour
                    n += 1
                    if suivant <= cadre { break }
                    cadre = suivant
                }
            }
            thread_resume(fil)
            if n > 0 { vues.append(Array(UnsafeBufferPointer(start: pile, count: n))) }
            let maintenant = CACurrentMediaTime()
            if maintenant - ouverte > 5 {
                ecrire(vues, Int((ouverte - debut) * 1000), Int((maintenant - debut) * 1000))
                vues.removeAll(keepingCapacity: true)
                ouverte = CACurrentMediaTime()
            }
        }
    }

    private func nom(_ adresse: UInt) -> String {
        if let deja = noms[adresse] { return deja }
        var info = Dl_info()
        var nom = "?"
        if let p = UnsafeRawPointer(bitPattern: adresse), dladdr(p, &info) != 0 {
            let image = info.dli_fname.map { String(cString: $0).split(separator: "/").last.map(String.init) ?? "?" } ?? "?"
            nom = image + " " + (info.dli_sname.map { String(cString: $0) } ?? "?")
        }
        noms[adresse] = nom
        return nom
    }

    private func ecrire(_ vues: [[UInt]], _ de: Int, _ a: Int) {
        var tout: [String: Int] = [:], feuilles: [String: Int] = [:], occupees = 0, duTest = 0
        for vue in vues {
            let feuille = nom(vue[0])
            if feuille.contains("mach_msg") { continue }
            let chemin = Set(vue.enumerated().filter { $0.offset != 1 }.map { nom($0.offset == 0 ? $0.element : $0.element - 4) })
            // Les questions du test sur ce qu'il y a à l'écran : pas le travail de l'app.
            if chemin.contains(where: { $0.hasPrefix("XCT") }) { duTest += 1; continue }
            occupees += 1
            feuilles[feuille, default: 0] += 1
            for n in chemin { tout[n, default: 0] += 1 }
        }
        var texte = "=== \(de)-\(a) ms : \(vues.count) regards, \(occupees) au travail, \(duTest) pour le test\n"
        for (n, k) in tout.sorted(by: { $0.value > $1.value }).prefix(140) where k * 50 > occupees { texte += "\(k)\t\(n)\n" }
        texte += "--- au bout\n"
        for (n, k) in feuilles.sorted(by: { $0.value > $1.value }).prefix(25) { texte += "\(k)\t\(n)\n" }
        for dossier in ["/tmp", NSTemporaryDirectory()] {
            let chemin = (dossier as NSString).appendingPathComponent("askesis-profil.txt")
            if !FileManager.default.fileExists(atPath: chemin) { FileManager.default.createFile(atPath: chemin, contents: nil) }
            guard let f = FileHandle(forWritingAtPath: chemin) else { continue }
            f.seekToEndOfFile()
            f.write(Data(texte.utf8))
            try? f.close()
        }
    }
}
#endif
