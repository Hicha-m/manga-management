# Contribuer

## Préparer une modification

Lire `AGENTS.md` puis prendre une tâche dans `TASKS.md`. Une tâche doit avoir un résultat utilisateur ou technique précis, ses dépendances et ses critères de validation. Les décisions ouvertes se règlent avant de construire un composant qui en dépend ; le travail indépendant peut continuer.

## Git et revue

Workflow obligatoire : appliquer la section « Workflow Git obligatoire » de `AGENTS.md`. Utiliser une branche courte par tâche depuis la base réelle (`main` ou `master`), faire des commits locaux cohérents après vérification et inspecter les fichiers indexés. La création de branches et les commits locaux sont autorisés ; les publications et fusions demandent une instruction correspondante. Ne pas inclure les changements d’un autre auteur sans accord.
Une PR décrit le problème, le comportement final, les tests réalisés et les limites. Pour une sync/migration/matching, préciser idempotence, compatibilité et impacts sur les données. Conserver des PR assez petites pour que leur comportement soit vérifiable.

## Conventions de code

Langue du produit et de la documentation : français initialement ; identifiants techniques anglais cohérents. API et DB en `snake_case` pour les champs contractuels de cette spécification ; modèles internes suivent les conventions de leur langage avec mapping explicite. UTC en stockage, timezone utilisateur à l'affichage. Aucune conversion en flottant pour chapitre/rang exact.

Versions épinglées ; dependances ajoutées seulement avec utilité, licence et coût connus. Réutiliser les composants et schémas. Le style de code suivra les formatters officiels de la stack retenue.

## Tests et CI cibles

Flutter : formatage, analyse statique, tests unitaires/widgets et build de la cible disponible. .NET : formatage/contrôle, build, tests métier/contrat/intégration. PostgreSQL et SQLite réels pour tester les transactions pertinentes ; fixtures synthétiques plutôt qu'API publiques mutables.

Les jobs Windows/Android doivent vérifier ces plateformes dans l'environnement adapté. Un build sur Linux ne valide pas une distribution Windows. Les commandes exactes de CI seront documentées quand leurs projets existent.

## Migrations

Chaque migration a une stratégie d'évolution des données, une fenêtre de compatibilité et une procédure de retour. Privilégier ajouter → backfill par batch → basculer → retirer, plutôt que renommer/supprimer directement un champ consommé par un ancien client offline.

Les bases locales ont leurs propres versions. Une migration échouée ne doit pas effacer l'outbox ni simuler une première installation. Tester avec anciennes bases et opérations non acquittées.

## Contrats et documentation

OpenAPI devient la source des détails HTTP exécutables ; `docs/API.md` explique leur sens. Conserver alignés codes d'erreur, noms d'états et exemples. Les ADR conservent la raison des choix ; ne pas réécrire un ancien choix comme s'il avait toujours été différent.

Mettre `CHANGELOG.md` à jour pour une livraison visible. `TASKS.md` ne contient de case cochée que pour un travail achevé avec contrôle effectué. Les métriques annoncées doivent comporter fixture, machine et version.

## Validation de la contribution

Vérifier règles R1/R2/R3, isolation, limites de volume, erreurs récupérables et état hors ligne. Les tests requis sont ceux du changement : un correctif de conflit doit tester le conflit, un changement de disposition n'a pas besoin de dizaines de tests reproduisant son HTML ou ses widgets.
