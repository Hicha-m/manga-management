# Gestionnaire de mangas

Application Linux, Windows et Android de suivi de lectures, utilisable hors ligne. Priorité au MVP manga/manhwa/manhua. Le suivi des animes est une fonctionnalité future confirmée, hors MVP ; aucun travail anime ne doit retarder le MVP.

La stack Flutter/Dart, SQLite locale, ASP.NET Core/C# et PostgreSQL est confirmée depuis le 20 octobre 2026. Le dépôt contient un premier client Flutter Windows/Android avec bibliothèque SQLite locale et un premier socle serveur ASP.NET Core/PostgreSQL : migrations, comptes de développement et sessions par appareil. Le client peut maintenant se connecter par e-mail au serveur de développement et synchroniser sa bibliothèque privée. Les imports TXT/CSV, Comick et MAL manga disposent d’un aperçu et d’une reprise ; Google natif/réel reste à livrer ; l’envoi SMTP/API est configurable et testé localement avec Mailpit, la délivrabilité réelle reste à valider. Voir le [parcours et les limites des imports](gestionnaire-mangas-docs/docs/CLIENT_IMPORTS.md).

- [Documentation du projet](gestionnaire-mangas-docs/README.md)
- [Suivi AniList automatique et recherche de titres](gestionnaire-mangas-docs/docs/TRACKERS.md)
- [Backlog et état des travaux](gestionnaire-mangas-docs/TASKS.md)
- [Recette sur téléphone Android](gestionnaire-mangas-docs/docs/ANDROID_RECIPE.md)
- [Configurer et tester les comptes e-mail](gestionnaire-mangas-docs/docs/EMAIL_ACCOUNTS.md)
- [Décisions techniques](gestionnaire-mangas-docs/docs/DECISIONS.md)
- [Sauvegarder et restaurer la bibliothèque](gestionnaire-mangas-docs/docs/PRIVATE_BACKUP.md)

Premier incrément : bibliothèque locale, ajout et fiche éditable, type et statut, progression exacte (y compris une baisse de 30 à 20), pagination et [recherche locale tolérante aux accents](gestionnaire-mangas-docs/docs/TITLE_SEARCH.md). Voir le [fonctionnement et les vérifications](gestionnaire-mangas-docs/docs/LOCAL_LIBRARY.md).

## Développement

Outillage : Flutter 3.47.7 / Dart 3.13.5 après mise à niveau (`.flutter-version`), SDK .NET 9.0.122 (`global.json`). Leur mise à niveau et leur support devront être vérifiés avant livraison. Le package Dart sqlite3 3.7.1 est intégré au client ; PostgreSQL 16 est intégré au socle d’identité serveur via Npgsql 9.0.5.

```bash
cd apps/client
flutter pub get
flutter analyze
flutter test
# Depuis Windows avec l’outillage Windows :
flutter run -d windows
# Avec un appareil Android connecté :
flutter devices
flutter run -d <identifiant_android>
```

Depuis la racine :

```bash
dotnet restore backend/MangaManagement.sln --locked-mode
dotnet build backend/MangaManagement.sln --no-restore
# Configurer PostgreSQL et appliquer la migration selon backend/README.md avant lancement.
```

L’API expose désormais les health checks, les capacités, l’authentification et les appareils. Voir le [guide serveur](backend/README.md) pour PostgreSQL, les migrations, les limites et les tests ; le [contrat OpenAPI](contracts/openapi.json) décrit les routes livrées. La bibliothèque lit et écrit SQLite sur l’appareil. Après connexion explicite, le client utilise push/pull et un instantané initial pour synchroniser ; les saisies hors ligne restent dans son journal. Voir le [fonctionnement de la synchronisation client](gestionnaire-mangas-docs/docs/CLIENT_SYNC.md).

Configuration Android : Gradle 9.3.1 / AGP 9.1.0 / Kotlin 2.4.0, selon le modèle de Flutter 3.47.7. Gradle reste limité à 1 Go et un worker même avec le plafond WSL augmenté à environ 8 Go. Voir le [guide d’outillage et les preuves datées](gestionnaire-mangas-docs/docs/DEVELOPMENT_SETUP.md). Les validations du nouveau parcours SQLite sont dans [LOCAL_LIBRARY](gestionnaire-mangas-docs/docs/LOCAL_LIBRARY.md) et [TASKS](gestionnaire-mangas-docs/TASKS.md). Le [workflow CI préparé](gestionnaire-mangas-docs/docs/CONTINUOUS_INTEGRATION.md) vérifie .NET, Android et Windows ; son exécution distante reste à observer. Aucune publication n’est configurée.
