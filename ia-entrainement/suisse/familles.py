import re, unicodedata
# Les noms varient (« baguette », « toast », « pain complet ») : on compare des familles d'aliments, pas des mots exacts.
# La première règle qui répond donne la famille.
REGLES = [(f, re.compile(r)) for f, r in (l.split("=", 1) for l in r'''
sauce=^sauce|vinaigrette|mayonnaise|ketchup|moutarde|pesto|jus de viande|vinaigre|tzatziki|\bhuile\b(?<!thon a l.huile)|caviar d
tartiner=(?<!fromage a )tartiner|nutella|beurre de cacah|puree d.amande|puree de noisette
the=\bthe\b|tisane|infusion|rooibos
cafe=\bcafe\b|expresso|espresso|ristretto|cappuccino|latte|macchiato
vin=\bvin\b|champagne|prosecco|mousseux|cremant
biere=\bbiere
soda=coca|\bcola\b|soda|limonade|sirop a l|cocktail|spritz
jus=\bjus\b|smoothie
lait coco=lait de coco
lait=\blait\b(?<!pain au lait)(?<!chocolat au lait)|kefir|chocolat chaud
viennoiserie=croissant|pain au chocolat|petit pain au|pain au lait|pate feuilletee|viennoiserie|pain aux raisins
pizza=pizza|flambee
sandwich=burger|sandwich|kebab|croque|panini|hot.?dog|pain a hamburger
quiche=quiche|tarte aux legumes|feuillete sale|cake sale|chausson
crepe=crepe|pancake|gaufre|galette de sarrasin|blini
gateau=gateau|\btarte|brownie|muffin|\bcake\b|crumble|cheesecake|tiramisu|foret.noire|beignets? (sucre|aux pommes)|donut|fondant au|moelleux|madeleine
biscuit=biscuit|cookie|cracker|petit.beurre|gressin|flutes|macaron|galettes? de riz|pain croustillant
soupe=soupe|veloute|bouillon|potage
chips=chips|pop.?corn
glace=^glace|creme glacee|sorbet
dessert=\bmousse|creme dessert|panna cotta|flan|creme brulee|ile flottante
pain=\bpain\b(?! de viande)|baguette|toast|\btartines?\b|brioche|focaccia|naan|tortilla|bagel|crouton|bretzel|chapelure|pita|biscotte|fougasse
yaourt=yaourt|yogourt|fromage blanc|skyr|petit.suisse|cottage
fromage=fromage|gruyere|parmesan|mozzarella|\bfeta|emmental|comte|\bbrie|camembert|chevre|cheddar|tomme|halloumi|tete.de.moine|burrata|ricotta|raclette|roquefort|reblochon
oeuf=\boeufs?\b(?! en choco)|omelette
beurre=beurre|margarine
creme=^creme
confiture=confiture|marmelade|gelee|coulis
miel=\bmiel|sirop
chocolat=chocolat|m&m|cacao
bonbon=bonbon|meringue|glacage
cereales=muesli|granola|cereales|flocons|corn.?flakes|porridge|avoine
riz=\briz\b(?<!vermicelles de riz)(?<!nouilles de riz)|risotto
frites=frites|rissolees|rosti|potatoes
patate douce=patate douce
pomme de terre=pommes? (de terre|sautees|vapeur|dauphine|duchesse|grenaille)|gratin dauphinois|puree
pates=\bpates\b|spaghetti|penne|fusilli|tagliatelle|nouille|coquillette|farfalle|ravioli|tortellini|gnocchi|spatzle|vermicelle|lasagne|macaroni|linguine|conchiglie|torsade
semoule=semoule|couscous|taboule|boulgour|\bble\b|quinoa|polenta|sarrasin|millet|chataigne
haricots verts=haricots? verts?
legumineuse=lentille|pois chiche|haricots?|houmous|falafel|dahl|feve
tofu=tofu|tempeh|seitan|vegetarien
poisson=poisson|saumon|thon|cabillaud|truite|sardine|anchois|perche|maquereau|colin|dorade|sushi|maki|surimi
crevettes=crevette|gambas|crabe|homard|moules|fruits? de mer|calamar
charcuterie=jambon|salami|\blard|bacon|chorizo|charcuterie|saucisson|terrine|\bpate\b|viande sechee|coppa
poulet=poulet|dinde|canard|volaille|nugget|\bnems?\b
saucisse=saucisse|cervelas|merguez|knack|chipolata|boudin
viande=boeuf|steak|porc|agneau|veau|viande|escalope|\broti|cote de|cotelette|emince|\bboulette|tartare|cordon bleu|chili
noix coco=noix de coco
noix=noix|amande|noisette|cacahuete|pistache|\bpignon|fruits secs|fruits a coque
graines=graines(?! germees)
avocat=avocat|guacamole
olives=olive|capres
salade de fruits=salade de fruits|compote|^fruits?$|fruits rouges|fruits frais
salade=salade|laitue|roquette|\bmache\b|mesclun|pousses|coleslaw|endive|epinards crus|germees
tomate=tomate
petits pois=petits pois
carotte=carotte
concombre=concombre|cornichon
poivron=poivron
courgette=courgette
aubergine=aubergine
brocoli=brocoli|romanesco
chou-fleur=chou.fleur
champignons=champignon
oignon=oignon|echalote|poireau|\bail\b
epinards=epinard|blette
courge=courge|potiron|butternut
betterave=betterave
radis=radis|chou-rave
fenouil=fenouil|celeri|artichaut
asperges=asperge
mais=\bmais\b
chou=\bchou|choucroute
legumes=legume|ratatouille|crudite
fraises=fraise
framboises=framboise|\bmures?\b
myrtilles=myrtille
pomme=\bpommes?\b
poire=\bpoires?\b
banane=banane
orange=orange|mandarine|clementine|pamplemousse
citron=citron
raisin=raisin
kiwi=kiwi
melon=melon|pasteque
ananas=ananas
mangue=mangue
peche=peche|nectarine|abricot
prune=prune|quetsche
cerises=cerise
fruit exotique=figue|grenade|kaki|datte|litchi|papaye
herbes=basilic|persil|coriandre|ciboulette|herbes|menthe
curry=curry'''.strip().split("\n"))]
LEGUMES = {"tomate", "carotte", "concombre", "poivron", "courgette", "aubergine", "brocoli", "chou-fleur", "champignons", "oignon", "epinards",
           "courge", "betterave", "radis", "fenouil", "asperges", "petits pois", "mais", "chou", "haricots verts", "legumes", "salade"}
FRUITS = {"fraises", "framboises", "myrtilles", "pomme", "poire", "banane", "orange", "citron", "raisin", "kiwi", "melon", "ananas", "mangue",
          "peche", "prune", "cerises", "fruit exotique", "salade de fruits"}
VIANDES = {"viande", "poulet", "saucisse", "charcuterie"}
GENERIQUES = {"legumes": LEGUMES, "salade de fruits": FRUITS, "viande": VIANDES, "curry": VIANDES | LEGUMES}

def famille(nom):
    t = "".join(c for c in unicodedata.normalize("NFD", str(nom).lower().replace("œ", "oe").replace("æ", "ae")) if unicodedata.category(c) != "Mn")
    for f, r in REGLES:
        if r.search(t):
            return f
    return re.split(r"[^a-z]+", t.strip())[0] or "?"

def pareil(a, b):
    """Deux familles qui désignent la même chose : la même, ou « légumes » et un légume, « viande » et une viande…"""
    return a == b or b in GENERIQUES.get(a, ()) or a in GENERIQUES.get(b, ())
