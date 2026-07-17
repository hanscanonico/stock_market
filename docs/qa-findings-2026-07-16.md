# QA manuel — trouvailles du 2026-07-16

Session de test manuel dans Chrome (compte `hacanonico@gmail.com`, plan Pro, locale FR), app locale `localhost:3000`.
Pages couvertes : accueil/actifs, fiche actif (AAPL, OR.PA), simulation, articles, alertes, screener + screens sauvegardés, Alpha Arena (classement, fiche agent, création d'agent), favoris, compte, pricing, admin.
Les données de test créées pendant la session (alerte MSFT, screen « Test QA RSI>70 », agent « Test QA Agent ») ont été supprimées après coup.

---

## 🔴 Bugs réels

### 1. Simulation : le graphique contredit le résumé (investissements perdus)
Simulation AAPL, 100 $/mois, 16/07/2021 → 16/07/2026 :
- Résumé : **60 investissements, 6 000 $ investis, valeur finale 10 282,77 $**
- Graphique : la série « Cumulative Invested » se termine à **4 100 $** (41 investissements) et « Portfolio Value » à **7 057,58 $**

**Cause** : `Investments::SimulationCalculatorService` calcule le résumé avec un fallback « dernier close avant la date » (`price_for_date`, ligne ~96), mais le graphique (`process_asset_values`, ligne ~191) ne crédite un achat que si la date d'investissement tombe **exactement** sur un jour de bourse. Tout investissement programmé un week-end/jour férié est silencieusement ignoré dans le graphique (~19 mois sur 60 ici).
Fichier : `app/services/investments/simulation_calculator_service.rb:191`

### 2. Noms d'actifs avec apostrophe tronqués (donnée source corrompue)
Dans `config/symbols/stock.yml`, tous les noms contenant une apostrophe sont coupés à l'apostrophe :
- `OR.PA` → `name: L` (L'Oréal) — la fiche `/instruments/OR.PA` titre littéralement « L »
- `MCD` → `McDonald`, `DPZ` → `Domino`, `LOW` → `Lowe`, `MCO` → `Moody`, `ORLY` → `O`

**Impact utilisateur** : rechercher « oreal » sur la page Actifs ne retourne **aucun résultat**. Les dropdowns (alertes, simulation) affichent « OR.PA — L », « ORLY — O ».
Fichier : `config/symbols/stock.yml` (ex. ligne 1163). Probablement un script d'import qui a mal géré les apostrophes ; à refetcher/corriger, puis vérifier les autres catégories YAML.

### 3. Devise d'affichage : le prix principal n'est pas converti
Sur `/instruments/OR.PA?display_currency=GBP` : le graphique et les variations % passent bien en GBP, mais le **prix en gros titre reste « €381.00 »** (valeur et symbole EUR). Incohérence de conversion entre le header et le reste de la page.

### 4. Titre d'onglet doublé « … | VantageLedger | VantageLedger »
`SeoHelper#set_seo` suffixe toujours `| VantageLedger` (`app/helpers/seo_helper.rb:9`), mais plusieurs titres l'incluent déjà :
- locales : `seo.screener.title` (« Screener d'actifs — VantageLedger »), `seo.alpha_arena.title`, `seo.alerts.title`, `seo.support.title` (`config/locales/fr.yml:49-57`, idem en)
- en dur : `app/views/arena/show.html.erb:1` (`"#{agent.name} — Alpha Arena | VantageLedger"`)

Pages affectées constatées : screener, Alpha Arena (classement + fiches agents). Enlever le brand des titres sources, garder le suffixe du helper.

---

## 🟠 Bizarreries / UX douteuse

### 5. Sélecteur « Afficher en » : apparition imprévisible (couverture FX sur toute la plage)
- Sur AAPL, le sélecteur de devise n'existe pas au chargement, puis **apparaît après un premier « Appliquer »** avec une plage réduite.
- Sur OR.PA, il propose seulement **EUR et GBP — pas d'USD** alors que la paire EURUSD existe.

Cause (par design) : `Currencies::AvailableTargetsService.with_coverage` n'offre que les devises dont la paire FX couvre **100 % de la plage sélectionnée**, et la plage par défaut est tout l'historique (AAPL depuis 1980, OR.PA depuis ~2000). Résultat : sur l'historique complet quasi aucune conversion n'est proposée, et l'option USD disparaît/réapparaît selon les dates choisies, sans explication à l'écran. À reconsidérer (couverture partielle + trous, ou message expliquant pourquoi une devise manque).

### 6. « Sélection rapide » (1M…Tout) ne déclenche pas l'application
Sur la fiche actif et la simulation, cliquer 1Y/5Y remplit seulement les champs de dates ; il faut ensuite cliquer « Appliquer ». Le bouton s'active visuellement (état sélectionné) alors que le graphique montre toujours l'ancienne plage — trompeur. Soit auto-appliquer, soit ne pas marquer le bouton comme actif avant application.

### 7. Défaut de période RSI incohérent (9 vs 14)
- Formulaires alerte + screener : la période RSI présélectionnée est **9** (premier élément de `pro_periods` dans `config/indicators.yml:48`), d'où des alertes « RSI (9) … » créées sans le vouloir.
- Formulaire agent Alpha Arena : défaut **14** (la convention, et le défaut free).
Aligner sur 14 partout.

### 8. Alpha Arena : copy trompeuse après création d'agent
Après « Créer l'agent » (privé), flash « Votre agent est actif et commencera à trader dans un instant » mais la page affiche « **Aucun agent ne participe encore à ce concours. Revenez bientôt.** » — sur la fiche de *son propre* agent, avant le premier trade. Le message parle de « concours » pour un agent privé hors classement.

### 9. Alpha Arena : les agents achètent des paires forex comme des actions
L'agent Mean Reverter de test a acheté `EURGBP=X` (« quantité 23 450,7277 » d'un taux de change à 0,85 $…) au même titre que MLI ou CRWD. Si c'est voulu, l'affichage $ sur un cross EUR/GBP est en plus incorrect ; sinon, exclure forex/indices/taux de l'univers de trading des agents.

### 10. Flash périmé après action Turbo
Sur « Mes alertes », après « Mettre en pause », l'ancien flash « Alerte créée. » reste affiché en haut — l'action ne met pas à jour/n'efface pas le flash. Idem pattern probable ailleurs.

### 11. `%` Variation depuis l'origine peu lisible
Fiche AAPL : « % Variation : **320673.14%** » (depuis 0,10 $ en 1980). Exact mais absurde visuellement — envisager un affichage «×3 207 » ou limiter à la plage affichée.

---

## 🟡 i18n / mélange FR-EN

L'interface est en français mais de nombreux éléments restent en anglais :

| Endroit | Texte anglais |
|---|---|
| Flash Devise (déjà connecté) | « You are already signed in. » |
| Graphiques (fiche actif) | « AAPL Price Chart », « Price ($) », « Date » |
| Graphique simulation | légendes « Cumulative Invested » / « Portfolio Value » (en dur dans `simulation_calculator_service.rb:213-215`) |
| Résultats simulation | « Du **July** 2021 au **July** 2026 » (mois non localisés) |
| Compte : mot de passe | placeholders « New password » / « Confirm new password » |
| Badge alertes | « ACTIVE » (vs « EN PAUSE » traduit) |

---

## ⚪ Cosmétique / mineur

- **Placeholder tronqué** : champ « Personnalisé » de la simulation affiche « Saisir un r » (champ trop étroit).
- **Nombres re-formatés en français dans des inputs number** : après soumission, le montant s'affiche « 100,0 » et le seuil screener « 70,0 » (echo de `70.0` localisé) — étrange dans un `input type=number`.
- **Screener** : le label « **Alerter** quand la valeur » est du vocabulaire d'alerte recopié sur le formulaire screener (on ne crée pas d'alerte ici).
- **Sélecteur de pagination** (« Afficher actifs par page ») stylé différemment du reste (select natif non thémé).
- `/assets/AAPL` renvoie un « Not found » brut du pipeline d'assets (la vraie route est `/instruments/AAPL`) — sans gravité, mais une redirection serait sympa vu la confusion possible.
- Prix screener sans symbole de devise ni décimales fixes (« 82.8 », « 0.1 »).

---

## ℹ️ Environnement local (pas des bugs de code a priori)

- Données de marché figées au **10-12/07/2026** (« dernière sync il y a 5 jours » dans l'admin) : P&L Alpha Arena tous à 0, « prix actuel » = prix d'entrée, round « Day » démarré le 12/07 encore courant, agent créé aujourd'hui backdaté au 12/07. À revérifier après une sync.
- Comportement combobox (Tom Select) : à deux reprises, la première saisie clavier juste après le clic d'ouverture a été perdue (simulation et alerte). Possiblement un artefact de l'automatisation — à re-tester à la main ; si reproductible, c'est un vrai souci de focus.

---

## Ce qui marche bien (testé sans problème)

Connexion/session, navigation, liste d'actifs + filtres par catégorie, fiche actif + ajout d'indicateur SMA (persisté après reload), plage de dates + conversion GBP du graphique, simulation (calcul + comparaison de formulaire), articles, création/pause/réactivation d'alerte, scan screener + sauvegarde + « Lancer maintenant » + renommage, Alpha Arena (classement, fiches, création d'agent privé qui trade immédiatement), favoris (toggle étoile), page compte, redirection pricing pour les abonnés Pro, panneau admin.
