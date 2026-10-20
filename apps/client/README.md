# Client manga_management

Bibliothèque locale Flutter pour Windows et Android. Ajoutez une entrée personnelle, renseignez son type, son statut et sa progression ; une correction descendante est conservée après redémarrage.

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Sur Windows, depuis une copie locale des sources et avec Flutter 3.47.7 :

```powershell
flutter run -d windows
```

Les données SQLite sont enregistrées dans le dossier privé de support de l’application. La synchronisation, l’authentification et l’import ne sont pas encore implémentés. Ne pas désinstaller l’application pour tester la persistance : les données privées peuvent être supprimées par la désinstallation.

Voir le [guide de bibliothèque locale](../../gestionnaire-mangas-docs/docs/LOCAL_LIBRARY.md), les [décisions](../../gestionnaire-mangas-docs/docs/DECISIONS.md) et le [README racine](../../README.md).
