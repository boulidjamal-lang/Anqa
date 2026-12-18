import XCTest
@testable import AskesisCoeur

/// Les vidéos de démonstration du cœur Swift sont celles de l'appli web (Tests/generer-videos-sw.js).
final class VideosSWTests: XCTestCase {
    func testChaqueExerciceAsaVideoComme() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "videos-sw", withExtension: "json", subdirectory: "Vecteurs"))
        let v = try JSONValeur(donnees: Data(contentsOf: url))
        let cas = v["cas"]?.liste ?? []
        XCTAssertGreaterThan(cas.count, 1000)
        var avec = 0
        for c in cas {
            let t = c.liste ?? []
            let id = t[0].texte ?? "", attendu = t[1].texte
            XCTAssertEqual(VideosSW.video(id), attendu, "exercice \(id)")
            if attendu != nil { avec += 1 }
        }
        print("Vidéos SmartWorkout : \(cas.count) exercices, \(avec) avec une vidéo")
        // Les fichiers de l'appli web sont ceux de la table : rien ne manque, rien ne traîne.
        let fichiers = Set((v["fichiers"]?.liste ?? []).compactMap { $0.texte })
        XCTAssertEqual(fichiers, VideosSW.identifiants)
    }

    func testUnExerciceFusionneGardeLaVideoDeSaCible() {
        // Un exercice absent de la table mais fusionné dans un exercice qui a sa vidéo.
        let table = VideosSW.table
        guard let (cible, video) = table.first else { return XCTFail("table vide") }
        XCTAssertEqual(VideosSW.video("inconnu-1", redirections: ["inconnu-1": "inconnu-2", "inconnu-2": cible]), video)
        XCTAssertNil(VideosSW.video("inconnu-1", redirections: ["inconnu-1": "inconnu-2"]))
        // Une boucle de renvois ne fait pas tourner le programme.
        XCTAssertNil(VideosSW.video("a", redirections: ["a": "b", "b": "a"]))
    }
}
