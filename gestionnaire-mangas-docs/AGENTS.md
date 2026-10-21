# Instructions permanentes pour les agents

## Portée

Ce fichier s'applique à tout le dépôt. Le projet est un gestionnaire de mangas, manhwa et manhua (animes prévus plus tard, hors MVP), distinct des autres projets de son propriétaire. À la création de cette documentation, aucun code applicatif n'est implémenté.

## Ordre de lecture

1. `README.md` pour les contraintes et l'état réel.
2. `TASKS.md` et `ROADMAP.md` pour le travail autorisé et l'ordre de livraison.
3. `docs/DOMAIN.md`, `ARCHITECTURE.md`, puis les contrats du sous-système touché.
4. `docs/DECISIONS.md` et `docs/OPEN_QUESTIONS.md` avant de fixer un choix encore ouvert.

Un besoin utilisateur confirmé prime sur une proposition technique. Ne jamais présenter une proposition comme acceptée. En cas de changement de besoin, corriger les documents concernés plutôt que laisser deux règles incompatibles.

## Stack

Stack confirmée le 20 octobre 2026 : Flutter/Dart, SQLite locale, API ASP.NET Core/C# et PostgreSQL. Le worker et les bibliothèques restent à préciser. Ne pas importer Django/React d'un autre projet. Respecter le choix acté dans une ADR avant d'ajouter un framework.

## Architecture à préserver

- UI → cas d'usage client → repository local ; synchronisation en arrière-plan.
- HTTP → services métier → persistance. Pas de logique de rapprochement ou de conflit dans les contrôleurs.
- Client et worker communiquent avec l'API ; aucun accès direct à la base serveur.
- Production légère ; traitements lourds hors du serveur 1 Go.
- Un monolithe modulaire initial ; pas de services distribués ou de broker ajouté sans besoin mesuré.
- Chaque connecteur expose ses capacités réellement vérifiées ; ne pas inventer d'endpoint fournisseur.

## Invariants obligatoires

1. Une œuvre = un type (MVP manga/manhwa/manhua/autre ; animes différés hors MVP). Une langue ne suffit pas à déterminer ce type. Anime et adaptation manga sont des œuvres distinctes ; épisodes, chapitres et volumes ne sont jamais fusionnés en une progression unique sans convention explicite.
2. MAX uniquement pendant l'initialisation d'une entrée. Ensuite, une modification plus récente peut réduire la progression.
3. Une entrée utilisateur n'est pas une œuvre externe ; les IDs de fournisseurs ne sont pas les IDs canoniques.
4. Aucune suppression de donnée privée lors d'un refresh catalogue ou d'un matching.
5. RAW immuable, transformations versionnées, sélection traçable. Une correction crée une nouvelle version.
6. Idempotence des écritures par `operation_id` ; idempotence de publication des résultats par identité de job. Cela ne prouve pas le déterminisme du calcul.
7. Ne jamais fusionner des œuvres seulement parce que leurs titres se ressemblent.
8. Toute donnée utilisateur est isolée par propriétaire ; aucune note privée ne rejoint le catalogue partagé.
9. Hors ligne, modification + outbox atomiques. Pas de succès UI avant persistance locale.
10. Les secrets, réponses d'authentification et données privées inutiles n'appartiennent pas au RAW partagé.

## Workflow Git obligatoire

- Avant toute modification, lire `git status`, la branche courante et le diff existant. Préserver les changements de l’utilisateur ; ne jamais les inclure dans un commit sans attribution certaine ou accord.
- Travailler sur une branche courte par tâche cohérente : `feat/...`, `fix/...`, `docs/...` ou `chore/...`. Créer la branche depuis la branche de référence réelle (`main` ou `master`) ou une base explicitement choisie ; ne pas renommer la branche principale automatiquement. Ne pas développer directement sur la branche principale.
- Avant de changer de branche, vérifier les changements en cours. Ne pas employer automatiquement stash, reset, clean ou checkout pour les effacer. Une branche créée depuis l’état courant peut conserver les modifications autorisées liées à la tâche.
- Faire des commits locaux au fil des incréments cohérents et vérifiés, sans attendre une demande supplémentaire. Utiliser un message explicite, par exemple `docs: confirmer la stack et définir le workflow Git`.
- Avant chaque commit, exécuter les contrôles pertinents, inspecter le diff et indexer explicitement les fichiers concernés ; éviter `git add .`. Vérifier le diff indexé et `git diff --check`. Ne jamais committer de secrets, bases privées, caches, dépendances générées ou artefacts de build.
- Après le commit, contrôler `git status` et communiquer la branche, le hash du commit, les contrôles exécutés et les limites restantes. Ne pas déclarer une vérification non exécutée comme réussie.
- Les commits locaux et la création de branches sont autorisés par ce workflow. Push, publication, fusion et déploiement nécessitent une demande correspondante de l’utilisateur ; ne pas faire de push forcé, réécrire un historique partagé ni supprimer une branche distante sans autorisation explicite.

## Priorité actualisée — 21 octobre 2026

L’utilisateur confirme la progression documentée, étape par étape : CI distante puis contrôles de synchronisation restants, catalogue/matching et premier tracker vérifié. Déploiement VPS et configuration/délivrabilité des e-mails externes après le MVP, sans dépendance bloquante pour celui-ci. Conserver les contrôles locaux Mailpit déjà livrés sans élargir leur développement de production.

## Travail quotidien

Priorité explicite au MVP manga/manhwa/manhua. Ne pas développer le modèle, les migrations, les imports ou l’UI anime pendant le MVP ; ANI-001 à ANI-004 sont différées et ne sont pas des prérequis à sa livraison.

Prendre une tâche claire, relire ses dépendances, puis implémenter un incrément testable. Réutiliser composants, codecs et schémas existants. Les noms doivent rester identiques dans code, documentation et contrats. Ne pas générer des dizaines de couches vides pour suivre un dessin d'architecture.

Pour une migration : évaluer les données existantes, contraintes, compatibilité de sync et procédure de retour. Pour une API : mettre à jour OpenAPI, exemples et tests de contrat. Pour une nouvelle règle : ajouter un test couvrant un cas qui pourrait réellement régresser. Les changements documentaires ou de style ne nécessitent pas des tests artificiels.

Ne pas exécuter de nettoyage destructeur, fusion globale ou migration de production à partir d'une hypothèse. Préparer un résultat révisable et expliquer son périmètre. Ne jamais prétendre avoir vérifié Windows depuis un environnement Linux ; noter ce qui reste à tester sur l'OS cible.

## Reproductibilité

Les traitements doivent enregistrer entrées et hashes, versions du code/config/prompt/modèle, paramètres, seed quand applicable, versions de runtime pertinentes, sorties et erreurs. Les tests n'utilisent ni catalogue externe mutable ni credentials réels. Un seed seul ou une température nulle n'autorise pas à annoncer une sortie LLM identique.

Les fichiers RAW et manifests ne doivent pas dépendre du chemin absolu de la machine. Le worker doit pouvoir être arrêté et relancé ; le serveur récupère les leases expirés et refuse les anciens détenteurs.

## Contrôle de fin de tâche

- Critères d'acceptation satisfaits et état observable dans le produit.
- Tests pertinents, formatage, analyse et build exécutés sur le périmètre modifié.
- Aucun secret, accès transversal ou pagination non bornée.
- Règles de sync/idempotence/provenance inchangées, ou évolution explicitement testée.
- Mesure mémoire/temps si le changement touche import, jobs, recherche ou gros volumes.
- `TASKS.md` actualisé avec preuves ; documentation et changelog modifiés si utile.
- Échecs et contrôles non exécutables explicitement signalés.

## À ne pas faire

Ne pas marquer une tâche terminée parce qu'un fichier existe. Ne pas cacher les ambiguïtés de rapprochement. Ne pas charger 10 000 covers ou le catalogue complet en RAM. Ne pas transformer les scores techniques en probabilités sans calibration. Ne pas attribuer une préférence négative à toutes les œuvres abandonnées sans tenir compte du contexte. Ne pas construire le RAG avant d'avoir des données fiables.
