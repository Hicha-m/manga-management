# Gestionnaire de mangas

Application Windows et Android de suivi de lectures, utilisable hors ligne.

La stack Flutter/Dart, SQLite locale, ASP.NET Core/C# et PostgreSQL est confirmée depuis le 20 octobre 2026. Le dépôt contient la documentation, un client Flutter Windows/Android généré et une API ASP.NET Core minimale. La bibliothèque et la persistance ne sont pas encore implémentées.

- [Documentation du projet](gestionnaire-mangas-docs/README.md)
- [Backlog et état des travaux](gestionnaire-mangas-docs/TASKS.md)
- [Décisions techniques](gestionnaire-mangas-docs/docs/DECISIONS.md)

Premier incrément : ajouter une œuvre, modifier sa progression de 30 à 20 et retrouver 20 après redémarrage, hors ligne.

## Développement

Outillage : Flutter 3.47.7 / Dart 3.13.5 après mise à niveau (`.flutter-version`), SDK .NET 9.0.122 (`global.json`). Leur mise à niveau et leur support devront être vérifiés avant livraison. PostgreSQL et SQLite ne sont pas encore intégrés.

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

L’API expose seulement la route de démonstration `/` ; aucun compte ni aucune donnée privée. Le client est encore le compteur de démonstration généré. Installation, démarrage et compteur 0 → 1 vérifiés sur un Samsung SM-N986B via ADB Windows. Le projet Android utilise maintenant Gradle 9.3.1 / AGP 9.1.0 / Kotlin 2.4.0, selon le modèle de Flutter 3.47.7. Voir le [guide d’outillage et les corrections SDK](gestionnaire-mangas-docs/docs/DEVELOPMENT_SETUP.md). Build debug Windows vérifié sous Windows avec Flutter 3.47.7 et Visual Studio Build Tools 2022. Aucune publication n’est configurée.
