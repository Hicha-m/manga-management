# Contrôles automatisés MVP

Le workflow [.github/workflows/mvp.yml](../../.github/workflows/mvp.yml) prévoit trois jobs sur push/pull request. Les actions sont épinglées par commit, les permissions limitées à la lecture du dépôt et les identifiants Git ne sont pas conservés dans le checkout. Aucune publication, signature ou opération sur un compte réel n’est configurée.

- Serveur Ubuntu 24.04 : restore verrouillé .NET, build, vérification du formatage puis 30 tests d’intégration PostgreSQL et démarrage réel Kestrel. Le script crée et supprime son seul conteneur/volume jetable, avec mot de passe aléatoire non affiché.
- Android/convergence Ubuntu 24.04 : Flutter 3.47.7, dépendances verrouillées, formatage/analyse/tests, test connecté de deux SQLite sur Kestrel/PostgreSQL, puis APK debug.
- Windows 2022 : vérification explicite du composant Visual Studio C++ ATL, analyse/tests Flutter et build Windows debug. Le stockage sécurisé garde cette dépendance native ; aucun repli en clair.

Les délais et l’annulation d’un ancien run de la même branche bornent les exécutions. Les bibliothèques privées de `.file/` ne sont pas nécessaires aux tests ; les fixtures sont synthétiques. Le coffre est injecté en test : le workflow ne prouve pas le fonctionnement du coffre natif ou des sélecteurs sur appareil réel.

## État vérifié le 21 octobre 2026

Configuration YAML analysée localement : trois jobs et références d’actions épinglées. Les commandes de build/analyse/tests sont exécutées localement au périmètre décrit dans TASKS : 35 tests Flutter, 30 tests serveur, test HTTP connecté et APK debug réussis. Build final APK : 33,2 s après la dernière correction UI. Format .NET vérifié sans changement.

Le workflow n’a pas été envoyé ni déclenché sur GitHub. BAS-004 reste IN_PROGRESS jusqu’à observation de ses résultats distants. Les images de runners et téléchargements des SDK doivent donc encore être vérifiés par un vrai run. Le blocage ATL local initial est désormais levé après installation par l’utilisateur : analyse, 35 tests, compilation Windows debug et lancement/fermeture normale réussis (voir DEVELOPMENT_SETUP). Le code 5007 décrit la tentative d’installation précédente, pas l’état actuel. La vérification Windows du workflow donnera un échec explicite si son runner manque d’ATL.

Pour vérifier sans GitHub : suivre les commandes du README et `MANGA_TEST_FLUTTER=1 bash backend/tests/run-integration.sh` avec Docker, .NET et Flutter accessibles. Les builds Windows doivent être exécutés depuis Windows. Aucun push ou déploiement n’est effectué par la préparation locale de ce workflow.
