/// Les gestes dessinés à l'encre : duquel des exercices est le geste qu'on montre.
public enum GestesDessines {
    /// Le rowing assis de la bibliothèque (e27) se fait à deux mains ; quand l'administration l'appelle « Tirage horizontal à une main », son geste est celui
    /// du rowing assis à un bras. C'est le nom affiché qui décide.
    public static func exercice(_ id: String, nom: @autoclosure () -> String?) -> String {
        guard id == "e27", let n = nom()?.lowercased(), n.contains("une main") || n.contains("un bras") else { return id }
        return "sw-rowing-assis-a-un-bras-avec-poulie-basse"
    }
}
