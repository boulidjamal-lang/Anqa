import UIKit
import WebKit
import Capacitor

/* Barre d'onglets native d'Askēsis (iOS 26 et plus).
   La page web (index.html du dépôt mon-coach) reste l'appli ; seule la barre du
   bas devient la vraie barre d'iOS : verre liquide, bulle de sélection qui
   glisse d'un onglet à l'autre, réduction quand on fait défiler, « + » à
   part dans son cercle de verre, et la séance en cours posée au-dessus comme
   le mini-lecteur de Musique. La page masque alors sa propre barre (classe
   « onglets-natifs ») et pilote celle-ci par le module « Onglets » :
   - etat()                         → { actif } : la barre native est-elle là ?
   - selectionner({ nom })          : l'onglet de l'écran affiché
   - afficher({ visible, anime })   : cachée pendant les fenêtres, le plein écran…
   - plus({ visible, libelle })     : le « + » (caché sur Progrès)
   - accessoire({ titre, detail, depuis } | { cacher: true }) : séance en cours
   - apparence({ style })           : clair, sombre ou comme le téléphone
   Elle prévient la page par les évènements « onglet » ({ nom }), « retouche »
   (onglet déjà choisi, touché à nouveau), « plus » et « accessoire ».
   Avant iOS 26, rien de tout ça : la page garde sa barre. */

private let ORDRE_ONGLETS = ["repas", "seance", "stats", "reglages"]

/// Le rose des muscles, couleur d'accent de l'appli (clair / sombre).
let ACCENT_ASKESIS = UIColor { trait in
    trait.userInterfaceStyle == .dark
        ? UIColor(red: 1.0, green: 0.416, blue: 0.663, alpha: 1)
        : UIColor(red: 0.839, green: 0.141, blue: 0.431, alpha: 1)
}

/// Le pont Capacitor de l'appli : enregistre les modules propres à Askēsis.
class PontAskesis: CAPBridgeViewController {
    static weak var courant: PontAskesis?

    override func capacitorDidLoad() {
        PontAskesis.courant = self
        bridge?.registerPluginInstance(OngletsNatifs())
        bridge?.registerPluginInstance(ActiviteSeancePlugin())
        bridge?.registerPluginInstance(ScannerCodes())
        bridge?.registerPluginInstance(ResumePlugin())
        bridge?.registerPluginInstance(EntrainementsPlugin())
        bridge?.registerPluginInstance(ConnexionWebPlugin())
        bridge?.registerPluginInstance(IAApplePlugin())
        bridge?.registerPluginInstance(IALocalePlugin())
        demarrerGardien()
        surveillerDefilement()
    }

    // MARK: - Page gelée sous une fenêtre

    /// Au toucher d'un champ, l'iPhone fait défiler la vue web pour le montrer
    /// au-dessus du clavier, même quand il l'est déjà : la fenêtre ouverte
    /// sautait vers le haut puis revenait (la page ne pouvait annuler ce
    /// défilement qu'après coup). Tant qu'une fenêtre est ouverte, tout
    /// décalage qui ne vient pas du doigt est annulé ici, avant d'être dessiné.
    /// On observe la position (KVO) sans jamais remplacer le délégué de la vue
    /// défilante : le remplacer cassait tous les touchers de l'appli.
    private var positionGelee: CGPoint?
    private var observationDefilement: NSKeyValueObservation?
    private var enCorrection = false

    private func surveillerDefilement() {
        observationDefilement = webView?.scrollView.observe(\.contentOffset, options: [.new]) { [weak self] vue, _ in
            self?.corrigerDefilement(vue)
        }
    }

    /// `enHaut` : la page s'est figée elle-même (corps fixe) et a remis la vue
    /// tout en haut ; c'est là qu'elle doit rester. La position n'est alors pas
    /// lue dans la vue : ce message arrive souvent avant que la vue web n'ait
    /// appliqué ce retour en haut, et l'ancienne position (page défilée) était
    /// retenue puis imposée, la fenêtre partant hors de l'écran.
    func gelerDefilement(_ actif: Bool, enHaut: Bool = false) {
        guard actif, let vue = webView?.scrollView else { positionGelee = nil; return }
        let marges = vue.adjustedContentInset
        positionGelee = enHaut ? CGPoint(x: -marges.left, y: -marges.top) : vue.contentOffset
    }

    private func corrigerDefilement(_ vue: UIScrollView) {
        guard let cible = positionGelee, !enCorrection, !vue.isTracking, !vue.isDragging, !vue.isDecelerating else { return }
        let decalage = vue.contentOffset
        guard abs(decalage.y - cible.y) > 0.5 || abs(decalage.x - cible.x) > 0.5 else { return }
        enCorrection = true
        vue.contentOffset = cible
        enCorrection = false
        recalerCurseurBientot()
    }

    /// Le défilement annulé, l'iPhone laisse son curseur là où le champ aurait
    /// été (au-dessus de lui). La page le remet dans son champ, une fois les
    /// corrections de ce geste passées.
    private var curseurPrevu = false
    private func recalerCurseurBientot() {
        guard !curseurPrevu else { return }
        curseurPrevu = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            self?.curseurPrevu = false
            self?.webView?.evaluateJavaScript("typeof recalerCurseurActif === 'function' && recalerCurseurActif()", completionHandler: nil)
        }
    }

    // MARK: - Gardien : la page qui ne répond plus est rechargée

    /// Toutes les 2 s (appli au premier plan), la page doit répondre à un
    /// « 1 » évalué. Sans réponse depuis 10 s, son JavaScript est bloqué :
    /// l'écran ne réagissait plus et il fallait quitter l'appli. La page est
    /// alors rechargée (au plus une fois par minute) ; elle note elle-même,
    /// à son redémarrage, où elle s'était arrêtée (pouls « anqa_pouls »).
    private var gardien: Timer?
    private var pingEnvoye: Date?
    private var actifDepuis = Date()
    private var dernierRechargement: Date?

    private func demarrerGardien() {
        let centre = NotificationCenter.default
        centre.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.pingEnvoye = nil
            self?.actifDepuis = Date()
        }
        centre.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.pingEnvoye = nil
        }
        gardien = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.surveiller() }
    }

    private func surveiller() {
        guard UIApplication.shared.applicationState == .active, let vue = webView else { pingEnvoye = nil; return }
        let maintenant = Date()
        if let envoye = pingEnvoye {
            guard maintenant.timeIntervalSince(envoye) > 10, maintenant.timeIntervalSince(actifDepuis) > 12 else { return }
            pingEnvoye = nil
            let defauts = UserDefaults.standard
            defauts.set(defauts.integer(forKey: "askesis.gels") + 1, forKey: "askesis.gels")
            defauts.set(maintenant.timeIntervalSince1970, forKey: "askesis.dernierGel")
            if let r = dernierRechargement, maintenant.timeIntervalSince(r) < 60 { return }
            dernierRechargement = maintenant
            vue.reload()
            return
        }
        pingEnvoye = maintenant
        vue.evaluateJavaScript("1") { [weak self] _, _ in self?.pingEnvoye = nil }
    }
}

/// Le contrôleur racine : un onglet par écran, et la page web qui passe dans
/// l'onglet choisi (une seule page, déplacée d'un onglet à l'autre).
@available(iOS 26.0, *)
final class OngletsControleur: UITabBarController, UITabBarControllerDelegate {
    static weak var courant: OngletsControleur?

    let pont: PontAskesis
    /// Le module « Onglets », pour prévenir la page. Cherché à chaque fois :
    /// UITabBarController charge sa vue PENDANT super.init, donc le module
    /// (chargé avec la page dans viewDidLoad) l'était avant que `courant`
    /// existe, et une référence posée à ce moment-là restait vide : la barre
    /// bougeait, mais la page n'en savait rien.
    private var module: OngletsNatifs? { OngletsNatifs.instance }
    private var conteneurs: [String: ConteneurOnglet] = [:]
    private var ongletsEcrans: [UITab] = []
    private var ongletPlus: UISearchTab?
    /// Sur Progrès et Profil, le « + » n'a rien à faire : sa place reste dans la
    /// barre (même taille partout, la bulle ne saute plus), mais vide et inerte.
    private var plusMasque = false
    private let imagePlus = UIImage(systemName: "plus")
    private let imageVide = UIGraphicsImageRenderer(size: CGSize(width: 24, height: 24)).image { _ in }
    private var accessoireVue: AccessoireSeance?

    init(pont: PontAskesis) {
        self.pont = pont
        super.init(nibName: nil, bundle: nil)
        OngletsControleur.courant = self
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non utilisé") }

    override func viewDidLoad() {
        super.viewDidLoad()
        // viewDidLoad tourne pendant super.init : `courant` n'y est pas encore posé.
        OngletsControleur.courant = self
        delegate = self
        let definitions: [(String, String, String)] = [
            ("repas", "Repas", "fork.knife"),
            ("seance", "Activité", "dumbbell.fill"),
            ("stats", "Progrès", "chart.line.uptrend.xyaxis"),
            ("reglages", "Profil", "person.crop.circle.fill")
        ]
        ongletsEcrans = definitions.map { definition in
            let (id, titre, symbole) = definition
            return UITab(title: titre, image: UIImage(systemName: symbole), identifier: id) { [weak self] _ in
                self?.conteneur(id) ?? UIViewController()
            }
        }
        let plus = UISearchTab { [weak self] _ in self?.conteneur("plus") ?? UIViewController() }
        plus.title = "Ajouter"
        plus.image = imagePlus
        ongletPlus = plus
        tabs = ongletsEcrans + [plus]
        // Toujours dépliée : elle ne se replie plus en bouton au défilement.
        tabBarMinimizeBehavior = .never
        tabBar.tintColor = ACCENT_ASKESIS
        installerPage(dans: "repas")
        // Cachée jusqu'à ce que la page soit prête (écran de démarrage, connexion).
        isTabBarHidden = true
    }

    // MARK: - Onglets

    private func conteneur(_ id: String) -> ConteneurOnglet {
        if let c = conteneurs[id] { return c }
        let c = ConteneurOnglet()
        conteneurs[id] = c
        return c
    }

    /// La page web passe dans le conteneur de l'onglet choisi.
    private func installerPage(dans id: String) {
        let c = conteneur(id)
        guard pont.parent !== c else { return }
        if pont.parent != nil {
            pont.willMove(toParent: nil)
            pont.view.removeFromSuperview()
            pont.removeFromParent()
        }
        c.loadViewIfNeeded()
        c.addChild(pont)
        pont.view.frame = c.view.bounds
        pont.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        c.view.addSubview(pont.view)
        pont.didMove(toParent: c)
        if let defilement = pont.webView?.scrollView {
            c.setContentScrollView(defilement, for: .bottom)
        }
        setNeedsStatusBarAppearanceUpdate()
    }

    /// Choisi depuis la page (allerA) : sans renvoyer d'évènement. La page est
    /// notée au courant AVANT de déplacer la sélection : les délégués appelés
    /// au passage (iOS 26 les appelle aussi pour un choix fait par le code)
    /// ne lui renvoient donc pas d'écho.
    func selectionner(_ nom: String) {
        guard let onglet = ongletsEcrans.first(where: { $0.identifier == nom }) else { return }
        dernierSignale = nom
        if selectedTab !== onglet { selectedTab = onglet }
        installerPage(dans: nom)
    }

    /// Pour la vérification dans le simulateur : l'onglet choisi dans la barre
    /// et celui où se trouve la page (les deux doivent être les mêmes).
    var etatPourVerification: [String: Any] {
        ["onglet": selectedTab?.identifier ?? "", "page": ongletDeLaPage ?? ""]
    }

    /// Le même chemin qu'un vrai appui : sélection, page déplacée, page prévenue.
    func simulerToucher(_ nom: String) {
        guard let onglet = ongletsEcrans.first(where: { $0.identifier == nom }) else { return }
        selectedTab = onglet
        suivreSelection()
    }

    /// Le « + » garde toujours sa place : retirer l'onglet recomposait la barre
    /// (autre largeur, bulle qui sautait en allant sur Progrès ou Profil). Là
    /// où il n'a pas d'usage, il est seulement vidé (ni icône, ni nom, ni action).
    func montrerPlus(_ visible: Bool, libelle: String?) {
        guard let plus = ongletPlus else { return }
        // La barre n'est jamais recomposée : le « + » se vide au lieu de partir.
        plusMasque = !visible
        let titre = visible ? (libelle?.isEmpty == false ? libelle! : "Ajouter") : ""
        if plus.title != titre { plus.title = titre }
        let image = visible ? imagePlus : imageVide
        if plus.image !== image { plus.image = image }
    }

    /// L'onglet où se trouve la page en ce moment (celui de son conteneur).
    private var ongletDeLaPage: String? {
        conteneurs.first(where: { $0.value === pont.parent })?.key
    }

    func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        if tab is UISearchTab {
            if !plusMasque { module?.signaler("plus") }
            return false
        }
        // Un onglet d'écran est toujours accepté. (Sur iOS 26, la barre a déjà
        // déplacé sa sélection quand elle pose la question : comparer à
        // selectedTab faisait tout refuser.) L'onglet où est déjà la page,
        // touché à nouveau : la page remonte, ou revient à son écran.
        if tab.identifier == ongletDeLaPage {
            module?.signaler("retouche", ["nom": tab.identifier])
        }
        return true
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelectTab selectedTab: UITab, previousTab: UITab?) {
        suivreSelection()
    }

    // Les mêmes, par contrôleur (selon la version d'iOS, l'un ou l'autre est appelé).
    func tabBarController(_ tabBarController: UITabBarController, shouldSelect viewController: UIViewController) -> Bool {
        if viewController === conteneurs["plus"] {
            module?.signaler("plus")
            return false
        }
        return true
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController) {
        suivreSelection()
    }

    /// La page suit l'onglet choisi, et elle en est prévenue une fois, et
    /// seulement si elle ne le sait pas déjà. Jamais en écho d'un
    /// `selectionner` venu d'elle : quand la page changeait deux fois d'écran
    /// coup sur coup, les deux échos croisés la renvoyaient à l'écran
    /// d'avant, puis encore, sans fin (page vide ou figée).
    private func suivreSelection() {
        guard let id = selectedTab?.identifier, ORDRE_ONGLETS.contains(id) else { return }
        installerPage(dans: id)
        if dernierSignale != id {
            dernierSignale = id
            module?.signaler("onglet", ["nom": id])
        }
    }
    /// L'onglet que la page sait être le sien (posé par elle, ou annoncé à elle).
    private var dernierSignale = "repas"

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Filet : si l'onglet a changé sans que les délégués soient appelés.
        if let id = selectedTab?.identifier, ORDRE_ONGLETS.contains(id), pont.parent !== conteneurs[id] {
            suivreSelection()
        }
    }

    // MARK: - Séance en cours, au-dessus de la barre

    func montrerAccessoire(titre: String, detail: String, depuis: Date?) {
        let vue = accessoireVue ?? AccessoireSeance()
        if accessoireVue == nil {
            vue.auToucher = { [weak self] in self?.module?.signaler("accessoire") }
            accessoireVue = vue
        }
        vue.maj(titre: titre, detail: detail, depuis: depuis)
        if bottomAccessory == nil {
            setBottomAccessory(UITabAccessory(contentView: vue), animated: true)
        }
    }

    func cacherAccessoire() {
        accessoireVue?.arreter()
        if bottomAccessory != nil { setBottomAccessory(nil, animated: true) }
    }

    // MARK: - Barre d'état et orientation : celles de la page

    override var childForStatusBarStyle: UIViewController? { pont }
    override var childForStatusBarHidden: UIViewController? { pont }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { pont.supportedInterfaceOrientations }
}

/// Un onglet : une vue vide, du fond de l'appli, qui accueille la page web.
final class ConteneurOnglet: UIViewController {
    override func loadView() {
        let v = UIView()
        v.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.047, green: 0.055, blue: 0.075, alpha: 1) : UIColor(red: 0.949, green: 0.949, blue: 0.969, alpha: 1) }
        view = v
    }
    override var childForStatusBarStyle: UIViewController? { children.first }
    override var childForStatusBarHidden: UIViewController? { children.first }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        children.first?.supportedInterfaceOrientations ?? .portrait
    }
}

/// La séance en cours, comme le mini-lecteur de Musique : nom du programme,
/// séries cochées et chrono. Un appui rouvre la séance.
@available(iOS 26.0, *)
final class AccessoireSeance: UIView {
    var auToucher: (() -> Void)?
    private let icone = UIImageView(image: UIImage(systemName: "figure.strengthtraining.traditional"))
    private let titre = UILabel()
    private let detail = UILabel()
    private let chrono = UILabel()
    private var depuis: Date?
    private var minuteur: Timer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        icone.tintColor = ACCENT_ASKESIS
        icone.contentMode = .scaleAspectFit
        icone.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
        titre.font = .systemFont(ofSize: 15, weight: .semibold)
        titre.lineBreakMode = .byTruncatingTail
        detail.font = .systemFont(ofSize: 12, weight: .regular)
        detail.textColor = .secondaryLabel
        detail.lineBreakMode = .byTruncatingTail
        chrono.font = UIFont.monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
        chrono.setContentCompressionResistancePriority(.required, for: .horizontal)
        let textes = UIStackView(arrangedSubviews: [titre, detail])
        textes.axis = .vertical
        textes.spacing = 0
        // Les textes prennent la place libre : le chrono reste calé à droite.
        textes.setContentHuggingPriority(.defaultLow, for: .horizontal)
        textes.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        chrono.setContentHuggingPriority(.required, for: .horizontal)
        chrono.textAlignment = .right
        let ligne = UIStackView(arrangedSubviews: [icone, textes, chrono])
        ligne.axis = .horizontal
        ligne.alignment = .center
        ligne.spacing = 10
        ligne.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ligne)
        NSLayoutConstraint.activate([
            icone.widthAnchor.constraint(equalToConstant: 26),
            ligne.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            ligne.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            ligne.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        isAccessibilityElement = true
        accessibilityTraits = .button
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(touche)))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non utilisé") }

    @objc private func touche() { auToucher?() }

    func maj(titre texte: String, detail sousTexte: String, depuis debut: Date?) {
        titre.text = texte
        detail.text = sousTexte
        detail.isHidden = sousTexte.isEmpty
        depuis = debut
        accessibilityLabel = "Séance en cours : \(texte)"
        accessibilityHint = "Rouvre la séance"
        majChrono()
        if minuteur == nil && debut != nil {
            let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.majChrono() }
            RunLoop.main.add(t, forMode: .common)
            minuteur = t
        }
    }

    func arreter() {
        minuteur?.invalidate()
        minuteur = nil
    }

    private func majChrono() {
        guard let debut = depuis else { chrono.text = nil; return }
        let s = max(0, Int(Date().timeIntervalSince(debut)))
        chrono.text = s >= 3600
            ? String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
            : String(format: "%d:%02d", s / 60, s % 60)
        accessibilityValue = chrono.text
    }
}

/// Le module « Onglets » vu par la page web.
@objc(OngletsNatifs)
public class OngletsNatifs: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "OngletsNatifs"
    public let jsName = "Onglets"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "etat", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "selectionner", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "afficher", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "plus", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "accessoire", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "apparence", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "simulerToucher", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "gelerDefilement", returnType: CAPPluginReturnPromise)
    ]

    /// L'instance chargée par le pont (voir PontAskesis.capacitorDidLoad).
    static weak var instance: OngletsNatifs?

    override public func load() {
        OngletsNatifs.instance = self
    }

    func signaler(_ evenement: String, _ donnees: [String: Any] = [:]) {
        notifyListeners(evenement, data: donnees)
    }

    @objc func etat(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            var reponse: [String: Any] = ["actif": false]
            if #available(iOS 26.0, *), let barre = OngletsControleur.courant {
                reponse = barre.etatPourVerification
                reponse["actif"] = true
                // La marge sûre du bas de l'écran lui-même, sans la barre d'onglets : les fenêtres de la page s'en
                // servent (la barre se cache quand elles s'ouvrent, et la marge de la vue change alors en route).
                if let fenetre = barre.view.window {
                    reponse["basFenetre"] = Double(fenetre.safeAreaInsets.bottom)
                }
            }
            call.resolve(reponse)
        }
    }

    @objc func selectionner(_ call: CAPPluginCall) {
        let nom = call.getString("nom") ?? ""
        DispatchQueue.main.async {
            if #available(iOS 26.0, *) { OngletsControleur.courant?.selectionner(nom) }
            call.resolve()
        }
    }

    /// Fenêtre ouverte dans la page : la page derrière ne doit plus bouger
    /// (voir PontAskesis.gelerDefilement).
    @objc func gelerDefilement(_ call: CAPPluginCall) {
        let actif = call.getBool("actif") ?? false
        let enHaut = call.getBool("haut") ?? false
        DispatchQueue.main.async {
            PontAskesis.courant?.gelerDefilement(actif, enHaut: enHaut)
            call.resolve()
        }
    }

    @objc func afficher(_ call: CAPPluginCall) {
        let visible = call.getBool("visible") ?? true
        let anime = call.getBool("anime") ?? true
        DispatchQueue.main.async {
            if #available(iOS 26.0, *) { OngletsControleur.courant?.setTabBarHidden(!visible, animated: anime) }
            call.resolve()
        }
    }

    @objc func plus(_ call: CAPPluginCall) {
        let visible = call.getBool("visible") ?? true
        let libelle = call.getString("libelle")
        DispatchQueue.main.async {
            if #available(iOS 26.0, *) { OngletsControleur.courant?.montrerPlus(visible, libelle: libelle) }
            call.resolve()
        }
    }

    @objc func accessoire(_ call: CAPPluginCall) {
        let cacher = call.getBool("cacher") ?? false
        let titre = call.getString("titre") ?? ""
        let detail = call.getString("detail") ?? ""
        let depuis = call.getDouble("depuis").map { Date(timeIntervalSince1970: $0 / 1000) }
        DispatchQueue.main.async {
            if #available(iOS 26.0, *) {
                if cacher || titre.isEmpty { OngletsControleur.courant?.cacherAccessoire() }
                else { OngletsControleur.courant?.montrerAccessoire(titre: titre, detail: detail, depuis: depuis) }
            }
            call.resolve()
        }
    }

    /// Vérification (captures du simulateur) : comme si l'on touchait l'onglet
    /// `nom` dans la barre, la page doit changer d'écran.
    @objc func simulerToucher(_ call: CAPPluginCall) {
        let nom = call.getString("nom") ?? ""
        DispatchQueue.main.async {
            if #available(iOS 26.0, *) { OngletsControleur.courant?.simulerToucher(nom) }
            call.resolve()
        }
    }

    @objc func apparence(_ call: CAPPluginCall) {
        let style = call.getString("style") ?? "auto"
        DispatchQueue.main.async {
            let choix: UIUserInterfaceStyle = style == "dark" ? .dark : (style == "light" ? .light : .unspecified)
            self.bridge?.viewController?.view.window?.overrideUserInterfaceStyle = choix
            call.resolve()
        }
    }
}
