# Contrôles automatisés MVP

Le workflow [.github/workflows/mvp.yml](../../.github/workflows/mvp.yml) comporte trois jobs déclenchés sur push, pull request ou lancement manuel. Les actions sont épinglées par commit, les permissions limitées à `contents: read` et les identifiants Git ne sont pas conservés dans le checkout. Le workflow construit et teste ; il ne déploie pas sur un VPS et ne configure aucun fournisseur d’e-mails réel.

| Job | Contrôles |
| --- | --- |
| `server`, Ubuntu 24.04 | Restore verrouillé .NET, build, formatage C#, tests HTTP/PostgreSQL, migrations et Kestrel réels, SMTP capturé par Mailpit |
| `android-and-convergence`, Ubuntu 24.04 | Flutter 3.47.7, dépendances verrouillées, formatage/analyse, tests Flutter, deux parcours Flutter HTTP réels sur Kestrel/PostgreSQL, recette SMTP/Mailpit, APK debug |
| `windows`, Windows 2022 | Présence explicite de Visual Studio C++ ATL, dépendances verrouillées, analyse/tests Flutter, compilation Windows debug |

Les tests Flutter s’exécutent avec `--concurrency=1`, comme les passages locaux finaux validés, pour limiter la concurrence des fixtures de 10 000 entrées. Les timeouts des jobs et l’annulation des anciens runs d’une même branche bornent les exécutions. Les SDK sont épinglés ; les images de runners restent mises à jour par GitHub.

Le script serveur crée PostgreSQL et Mailpit jetables, sur des ports loopback disponibles, avec un mot de passe PostgreSQL aléatoire. Il neutralise la configuration d’envoi héritée et supprime uniquement ses conteneurs/volumes à la fin. Le SMTP est réel jusqu’à Mailpit ; l’API Resend est simulée. Aucun fournisseur, domaine, clé réelle, fichier `.file/` ou bibliothèque utilisateur n’est requis.

Les tests Flutter HTTP utilisent deux SQLite et un coffre mémoire ; ils ne constituent pas un test de deux fenêtres natives ou du coffre de l’OS. Les [recettes natives](ANDROID_RECIPE.md) restent des preuves distinctes.

## Dépôt et premier lancement

Dépôt choisi explicitement par l’utilisateur le 21 octobre 2026 : [Hicha-m/manga-management](https://github.com/Hicha-m/manga-management), public et initialement vide. Le remote local `origin`, qui pointait vers un autre projet, est corrigé vers ce dépôt. L’historique local appartient au projet manga ; aucun fichier `.file`, base privée ou secret n’a été identifié parmi les chemins versionnés contrôlés. Les valeurs de secrets de la machine ne sont pas lues.

La branche de cette étape est `chore/validation-ci-mvp`, créée depuis `ef62a63`. Le premier envoi ne fusionne ni ne renomme la branche principale locale et n’envoie aucune autre branche. Les mutations distantes de cette étape se limitent à publier la branche de travail et aux relances nécessaires de sa CI ; pas de déploiement ou de fusion.

## Preuves de validation

Les derniers passages locaux précédant cette étape avaient réussi : 51 tests serveur PostgreSQL, 55 tests Flutter sous WSL et Windows natif, deux parcours Flutter HTTP, smoke Kestrel/SMTP/Mailpit et builds Windows/Android. Ce sont des preuves locales, consignées dans TASKS ; elles ne sont pas annoncées comme des runs GitHub.

Pour cette préparation : formatage de tous les 26 fichiers Dart du périmètre CI sans changement ; YAML vérifié (trois jobs, événements, permissions, références d’actions épinglées et concurrence Flutter). Les commits référencés de checkout et flutter-action ont été relus sur leurs dépôts officiels. Le statut distant, les liens de runs/jobs, les échecs et leurs corrections seront ajoutés après observation. BAS-004 reste IN_PROGRESS tant que les trois jobs n’ont pas effectivement réussi.

## Reproduire

Depuis la racine, sans GitHub :

```bash
dotnet restore backend/MangaManagement.sln --locked-mode
dotnet build backend/MangaManagement.sln --no-restore
dotnet format backend/MangaManagement.sln --no-restore --verify-no-changes
MANGA_TEST_FLUTTER=1 bash backend/tests/run-integration.sh
```

Puis dans `apps/client` :

```bash
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test test_live tool
flutter analyze
flutter test --concurrency=1
flutter build apk --debug
```

La compilation Windows s’exécute sur Windows avec ATL : `flutter build windows --debug`. Sur GitHub, consulter l’onglet Actions, le run de la branche et chaque job ; un build compilé ne prouve pas qu’une fenêtre native a été ouverte.

## Priorité produit

L’utilisateur reporte le VPS et la configuration/délivrabilité d’e-mails externes après le MVP. Mailpit reste une régression locale existante. Après la CI, poursuivre les contrôles de synchronisation, puis le catalogue/matching et le premier tracker vérifié. Ne pas ajouter de CD, domaine ou secret réel à cette étape.
