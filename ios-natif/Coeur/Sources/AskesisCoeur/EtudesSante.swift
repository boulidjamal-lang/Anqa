import Foundation

/// D'où viennent les calculs de santé : l'étude ou la table dont l'app se sert, ce qu'elle en prend, et son lien (Apple demande
/// qu'une app qui calcule des chiffres de santé cite ses sources). Chaque lien a été vérifié : le DOI mène bien à cet article.
public struct EtudeSante: Identifiable, Equatable, Sendable {
    public var id: String { lien }
    public let sujet: String
    /// Ce que l'app en fait, en une phrase.
    public let usage: String
    /// Les auteurs, la revue, l'année.
    public let reference: String
    public let lien: String

    init(_ sujet: String, _ usage: String, _ reference: String, _ lien: String) {
        self.sujet = sujet
        self.usage = usage
        self.reference = reference
        self.lien = lien
    }
}

public enum EtudesSante {
    public static let avertissement = "Ces calculs sont des estimations, pas un avis médical. Avant un gros changement d'alimentation ou un effort soutenu, surtout avec un problème de santé, une grossesse ou un traitement, parles-en à un médecin."

    public static let sections: [(titre: String, etudes: [EtudeSante])] = [
        ("Calories", [
            EtudeSante("Métabolisme de base", "Formule de Mifflin-St Jeor : poids, taille, âge, sexe.",
                        "Mifflin et coll., American Journal of Clinical Nutrition, 1990", "https://doi.org/10.1093/ajcn/51.2.241"),
            EtudeSante("Métabolisme, masse grasse connue", "370 kcal + 21,6 par kilo de masse maigre (dite de Katch-McArdle).",
                        "Cunningham, American Journal of Clinical Nutrition, 1991", "https://doi.org/10.1093/ajcn/54.6.963"),
            EtudeSante("Séances et marche", "Ce que dépense chaque activité, d'après son intensité (MET) et ton poids.",
                        "Compendium of Physical Activities, Journal of Sport and Health Science, 2024", "https://doi.org/10.1016/j.jshs.2023.10.010"),
            EtudeSante("Un kilo de poids", "Environ 7 700 kcal par kilo pris ou perdu, plus ou moins selon ta masse grasse.",
                        "Hall, International Journal of Obesity, 2008", "https://doi.org/10.1038/sj.ijo.0803720"),
            EtudeSante("Sèche et poids déjà bas", "Le risque pour la santé remonte sous un IMC de 20, nettement sous 18,5 : l'app y réduit le déficit, puis l'arrête.",
                        "Global BMI Mortality Collaboration, The Lancet, 2016", "https://doi.org/10.1016/S0140-6736(16)30175-1"),
            EtudeSante("Sèche avant 18 ans", "À l'adolescence, un régime augmente le risque d'obésité et de troubles alimentaires : l'app n'y met pas de déficit.",
                        "Golden et coll., Pediatrics, 2016", "https://doi.org/10.1542/peds.2016-1649")
        ]),
        ("Nutrition", [
            EtudeSante("Protéines en sèche", "2,3 à 3,1 g par kilo de masse maigre quand on mange moins et qu'on s'entraîne ; l'app vise 2,6.",
                        "Helms et coll., International Journal of Sport Nutrition and Exercise Metabolism, 2014", "https://doi.org/10.1123/ijsnem.2013-0054"),
            EtudeSante("Protéines pour le muscle", "Au-delà de 1,6 g par kilo de poids et par jour, en prendre plus n'apporte presque rien.",
                        "Morton et coll., British Journal of Sports Medicine, 2018", "https://doi.org/10.1136/bjsports-2017-097608"),
            EtudeSante("Lipides et glucides", "15 à 30 % des calories en lipides quand on sèche en s'entraînant, le reste en glucides ; l'app ne dépasse jamais 30 %.",
                        "Helms et coll., Journal of the International Society of Sports Nutrition, 2014", "https://doi.org/10.1186/1550-2783-11-20"),
            EtudeSante("Masse grasse estimée", "D'après la taille, le poids, l'âge et le sexe, quand la balance ne la donne pas.",
                        "Deurenberg et coll., British Journal of Nutrition, 1991", "https://doi.org/10.1079/BJN19910073"),
            EtudeSante("Eau", "2 L par jour pour une femme, 2,5 L pour un homme, aliments compris ; l'app l'ajuste au poids, à l'âge et au sport.",
                        "Autorité européenne de sécurité des aliments (EFSA), 2010", "https://doi.org/10.2903/j.efsa.2010.1459"),
            EtudeSante("Valeurs des aliments", "La table française de composition des aliments.", "Ciqual, Anses", "https://ciqual.anses.fr"),
            EtudeSante("Produits emballés", "Les étiquettes lues par leur code-barres.", "Open Food Facts", "https://fr.openfoodfacts.org"),
            EtudeSante("Autres aliments", "Pour ce que la table française n'a pas.", "FoodData Central, ministère de l'Agriculture des États-Unis", "https://fdc.nal.usda.gov")
        ]),
        ("Activité", [
            EtudeSante("Pas", "Le risque baisse jusqu'à 8 000 à 10 000 pas par jour avant 60 ans, 6 000 à 8 000 après ; l'app prend 7 500 comme repère.",
                        "Paluch et coll., The Lancet Public Health, 2022", "https://doi.org/10.1016/S2468-2667(21)00302-9"),
            EtudeSante("Cardio", "150 à 300 minutes d'activité modérée par semaine ; une minute intense en vaut deux.",
                        "Organisation mondiale de la santé, British Journal of Sports Medicine, 2020", "https://doi.org/10.1136/bjsports-2020-102955"),
            EtudeSante("Séries par muscle", "Plus de séries dans la semaine, plus de muscle pris. Les zones de l'app suivent les repères de Renaissance Periodization.",
                        "Schoenfeld et coll., Journal of Sports Sciences, 2017", "https://doi.org/10.1080/02640414.2016.1210197"),
            EtudeSante("Force", "Ton maximum sur une répétition, estimé d'après une série (formule d'Epley) : fiable jusqu'à dix répétitions environ.",
                        "Reynolds et coll., Journal of Strength and Conditioning Research, 2006", "https://doi.org/10.1519/R-15304.1")
        ])
    ]
}
