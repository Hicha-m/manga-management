# Outillage de développement WSL / Android

## Mise à jour du 20 octobre 2026

Le projet a été généré avec Flutter 3.27.0. L’utilisateur a ensuite mis à niveau le SDK :

```bash
flutter upgrade
```

Version vérifiée dans cette session : Flutter 3.47.7 stable, Dart 3.13.5. `.flutter-version` reflète cette version ; ce fichier est une référence de version, il ne sélectionne pas automatiquement le SDK.

Après la mise à niveau, Flutter réclamait Android SDK 36 et Build Tools 28.0.3. L’utilisateur rapporte avoir exécuté :

```bash
~/android-sdk/cmdline-tools/latest/bin/sdkmanager "platforms;android-36" "build-tools;28.0.3" "platform-tools"
flutter doctor --android-licenses
```

Pour l’avertissement Linux concernant `eglinfo` :

```bash
sudo apt update && sudo apt install -y mesa-utils
flutter doctor -v
```

Ces commandes décrivent la correction de cet environnement. Build Tools 28.0.3 correspond au message rapporté, ce n’est pas une version à imposer à tous les futurs projets. Installer les composants effectivement demandés par le SDK et la compilation retenus. `mesa-utils` concerne le diagnostic graphique Linux, pas la compatibilité Gradle Android.

Diagnostic exécuté dans cette session : `flutter doctor -v` termine avec « No issues found! ». Android : plateforme android-36, Build Tools sélectionnés 34.0.0, Java 21.0.3, licences acceptées. Linux : informations OpenGL disponibles via Mesa. Aucun appareil Android connecté.

## Compatibilité du projet existant

`flutter upgrade` met à jour le SDK Flutter ; il ne garantit pas la migration de la configuration Android existante. Le dépôt contient encore :

- Gradle 8.3 dans `apps/client/android/gradle/wrapper/gradle-wrapper.properties`.
- Android Gradle Plugin (AGP) 8.1.0 et Kotlin 1.8.22 dans `apps/client/android/settings.gradle`.

Avec Java 21, Gradle doit être au minimum 8.5 pour son exécution. Compiler avec Android API 36 requiert au minimum AGP 8.9.1, et AGP 8.9 requiert Gradle 8.11.1. Ce sont des minima de compatibilité, pas une sélection complète validée pour Flutter 3.47.7. Migrer ensemble Gradle, AGP et Kotlin selon les contraintes du SDK Flutter retenu ; ne pas changer uniquement le numéro du wrapper au hasard.

Références officielles : [compatibilité Java/Gradle](https://docs.gradle.org/current/userguide/compatibility.html), [compatibilité Android API/AGP/Gradle](https://developer.android.com/build/releases/about-agp).

## Validation du client

Depuis `apps/client` :

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Un diagnostic `flutter doctor` réussi ne remplace pas une compilation APK. La bibliothèque SQLite reste le prochain incrément fonctionnel ; sa mise en œuvre peut avancer indépendamment du build Windows. Un build Windows doit être exécuté sous Windows avec l’outillage correspondant. Les tests précédemment réussis avec Flutter 3.27.0 ne constituent pas une validation avec Flutter 3.47.7.
