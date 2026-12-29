/// Les gestes dessinés à l'encre : duquel des exercices est le geste qu'on montre.
public enum GestesDessines {
    /// Le rowing assis de la bibliothèque (e27) se fait à deux mains ; quand l'administration l'appelle « Tirage horizontal à une main », son geste est celui
    /// du rowing assis à un bras. C'est le nom affiché qui décide.
    public static func exercice(_ id: String, nom: @autoclosure () -> String?) -> String {
        if id == "e27", let n = nom()?.lowercased(), n.contains("une main") || n.contains("un bras") { return "sw-rowing-assis-a-un-bras-avec-poulie-basse" }
        return memes[id] ?? id
    }

    /// Les exercices que la bibliothèque a en double (même nom, même matériel) : un seul geste pour les deux.
    /// Fait par `ia-entrainement/videos/ferme/faire_ordre.py` (`memes_gestes.tsv`).
    static let memes: [String: String] = [
        "e1001": "sw-traction-archer",
        "e1002": "sw-pompes-archer",
        "e1007": "sw-traction-assistee-par-bande-elastique",
        "e1008": "sw-ecarte-arriere-avec-bande-elastique",
        "e1032": "sw-coquille-en-decubitus-lateral",
        "e1034": "sw-pompes-avec-claquement",
        "e1036": "sw-traction-en-prise-serree",
        "e1037": "sw-pompes-prise-serree",
        "e1039": "sw-squat-cosaque",
        "e107": "e260",
        "e1081": "sw-montees-de-genoux",
        "e1100": "sw-pompes-sur-les-genoux",
        "e1106": "sw-muscle-up",
        "e1107": "sw-traction-en-prise-neutre",
        "e1113": "sw-developpe-pousse-a-un-bras-avec-kettlebell",
        "e1146": "sw-adduction-de-la-hanche-en-decubitus-lateral",
        "e1154": "e205",
        "e1180": "e122",
        "e1181": "sw-pompes-contre-le-mur",
        "e1230": "sw-etirement-des-flechisseurs-de-la-hanche-a-genoux",
        "e1251": "sw-rotation-du-rachis-en-position-assise",
        "e137": "sw-thruster-avec-halteres",
        "e139": "sw-arrache-a-un-bras-avec-kettlebell",
        "e220": "sw-marche-de-l-ours",
        "e224": "sw-velo-ergometrique-semi-allonge",
        "e232": "sw-good-morning-avec-haltere",
        "e256": "sw-developpe-couche-a-la-barre-vers-le-cou",
        "e267": "sw-montee-sur-banc-avec-barre",
        "e298": "sw-rotation-interne-de-l-epaule-a-la-poulie",
        "e339": "sw-epaule-avec-halteres",
        "e402": "sw-tirage-haut-en-position-sumo-avec-kettlebell",
        "sw-cercle-de-bras": "sw-cercles-d-x27-epaules",
        "sw-elevation-laterale-unilaterale-a-la-poulie": "sw-elevation-laterale-a-un-bras-avec-cable",
        "sw-releve-en-v": "e122",
        "sw-tirage-unilateral-a-la-poulie-en-demi-genou": "sw-tirage-a-la-poulie-unilateral-en-demi-genou",
    ]
}
