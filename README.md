# Gestionnaire de mangas

Application Windows et Android de suivi de lectures, utilisable hors ligne. Le périmètre inclut désormais aussi le suivi des animes ; cette extension est confirmée mais reste à implémenter (type anime, progression en épisodes et import dédié).

La stack Flutter/Dart, SQLite locale, ASP.NET Core/C# et PostgreSQL est confirmée depuis le 20 octobre 2026. Le dépôt contient un premier client Flutter Windows/Android avec bibliothèque SQLite locale et une API ASP.NET Core minimale. Le compte, la synchronisation et les imports restent à développer.

- [Documentation du projet](gestionnaire-mangas-docs/README.md)
- [Backlog et état des travaux](gestionnaire-mangas-docs/TASKS.md)
- [Décisions techniques](gestionnaire-mangas-docs/docs/DECISIONS.md)

Premier incrément : bibliothèque locale, ajout et fiche éditable, type et statut, progression exacte (y compris une baisse de 30 à 20), pagination et recherche simple. Voir le [fonctionnement et les vérifications](gestionnaire-mangas-docs/docs/LOCAL_LIBRARY.md).

## Développement

Outillage : Flutter 3.47.7 / Dart 3.13.5 après mise à niveau (`.flutter-version`), SDK .NET 9.0.122 (`global.json`). Leur mise à niveau et leur support devront être vérifiés avant livraison. Le package Dart sqlite3 3.7.1 est intégré au client ; PostgreSQL reste à intégrer au serveur.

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
dotnet build backend/src/Api/Api.csproj
dotnet run --project backend/src/Api
```

L’API expose seulement la route de démonstration `/`. La bibliothèque lit et écrit SQLite sur l’appareil, sans dépendre de cette API. Chaque modification est enregistrée avec son opération locale dans la même transaction ; aucun envoi réseau n’est actif. Les données restent sur cet appareil.

Configuration Android : Gradle 9.3.1 / AGP 9.1.0 / Kotlin 2.4.0, selon le modèle de Flutter 3.47.7. Gradle reste limité à 1 Go et un worker même avec le plafond WSL augmenté à environ 8 Go. Voir le [guide d’outillage et les preuves datées](gestionnaire-mangas-docs/docs/DEVELOPMENT_SETUP.md). Les validations du nouveau parcours SQLite sont dans [LOCAL_LIBRARY](gestionnaire-mangas-docs/docs/LOCAL_LIBRARY.md) et [TASKS](gestionnaire-mangas-docs/TASKS.md). Aucune publication n’est configurée.
