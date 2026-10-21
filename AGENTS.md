# Instructions du dépôt

Projet : gestionnaire de mangas Windows/Android. Priorité au MVP manga/manhwa/manhua ; les animes sont une fonctionnalité future hors MVP, sans dépendance bloquante pour celui-ci. Lire aussi les instructions métier dans [gestionnaire-mangas-docs/AGENTS.md](gestionnaire-mangas-docs/AGENTS.md) et le [backlog](gestionnaire-mangas-docs/TASKS.md) avant de modifier l’application.

## Priorités de livraison

Priorité au MVP local Windows/Android : CI, garanties de synchronisation, catalogue/matching puis premier tracker vérifié. Le déploiement VPS et la configuration/délivrabilité des e-mails externes sont reportés après le MVP par l’utilisateur. Les tests locaux existants (dont Mailpit) restent des contrôles de régression ; ne pas faire de ces travaux de production un prérequis au MVP.

## Workflow Git obligatoire

- Avant toute modification, lire `git status`, la branche courante et le diff existant. Préserver les changements de l’utilisateur ; ne jamais les inclure dans un commit sans attribution certaine ou accord.
- Travailler sur une branche courte par tâche cohérente : `feat/...`, `fix/...`, `docs/...` ou `chore/...`. Créer la branche depuis la branche de référence réelle (`main` ou `master`) ou une base explicitement choisie ; ne pas renommer la branche principale automatiquement. Ne pas développer directement sur la branche principale.
- Avant de changer de branche, vérifier les changements en cours. Ne pas employer automatiquement stash, reset, clean ou checkout pour les effacer. Une branche créée depuis l’état courant peut conserver les modifications autorisées liées à la tâche.
- Faire des commits locaux au fil des incréments cohérents et vérifiés, sans attendre une demande supplémentaire. Utiliser un message explicite, par exemple `docs: confirmer la stack et définir le workflow Git`.
- Avant chaque commit, exécuter les contrôles pertinents, inspecter le diff et indexer explicitement les fichiers concernés ; éviter `git add .`. Vérifier le diff indexé et `git diff --check`. Ne jamais committer de secrets, bases privées, caches, dépendances générées ou artefacts de build.
- Après le commit, contrôler `git status` et communiquer la branche, le hash du commit, les contrôles exécutés et les limites restantes. Ne pas déclarer une vérification non exécutée comme réussie.
- Les commits locaux et la création de branches sont autorisés par ce workflow. Push, publication, fusion et déploiement nécessitent une demande correspondante de l’utilisateur ; ne pas faire de push forcé, réécrire un historique partagé ni supprimer une branche distante sans autorisation explicite.
