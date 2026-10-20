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

`flutter upgrade` met à jour le SDK Flutter ; il ne garantit pas la migration de la configuration Android existante. Avant migration, le dépôt contenait :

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

## Migration Android du 20 octobre 2026

Configuration reprise d’un projet temporaire généré avec le SDK Flutter 3.47.7 installé (`flutter create --platforms=android --no-pub`). Le projet temporaire n’est pas versionné.

- Gradle 9.3.1, AGP 9.1.0 et Kotlin 2.4.0 : versions du modèle de ce SDK.
- Scripts Gradle convertis en Kotlin DSL (`.gradle.kts`) selon ce modèle.
- Options `android.newDsl=false` et `android.builtInKotlin=false` conservées comme dans le modèle Flutter ; plugin Kotlin non appliqué explicitement dans le module app.
- Cibles Java/Kotlin 17 pour le bytecode, exécution du build avec le JDK 21 fourni par Android Studio. Ces versions ont des rôles distincts.
- Identifiant `com.example.manga_management` conservé, SDK Android/NDK déterminés par Flutter. La valeur `minSdk` reste déléguée à Flutter (24 dans ce SDK).
- Gradle limité à 1024 Mo de heap et 512 Mo de metaspace, un worker, pas de parallélisme, compilation Kotlin dans le processus Gradle, daemon persistant désactivé. Le premier essai avec le plafond initial de 4 Go a perdu son daemon ; le WSL disponible dispose d’environ 4 Go sans swap, ce qui suggère une pression mémoire sans la prouver.
- Lockfile Dart actualisé par Flutter ; exclusions d’analyse des dossiers de build et des plateformes ajoutées automatiquement par son outil de migration.

Aucune signature de publication ni modification fonctionnelle du compteur. Les configurations de release et l’identifiant définitif seront traités avant distribution.

### Mémoire des builds locaux

L’environnement observé dispose d’environ 4 Go de RAM sans swap. VS Code, ses extensions, le serveur de langage Dart et les outils de compilation partagent cette mémoire. Un premier build peut consommer plusieurs Go. La valeur `-Xmx1024m` limite seulement le heap Java de Gradle, pas toute la consommation de Java ni celle des autres processus. Gradle peut encore créer un daemon à usage unique pour respecter les options JVM ; `org.gradle.daemon=false` empêche sa conservation entre builds.

Lancer un seul build à la fois. Ne pas arrêter des processus VS Code ou d’autres projets automatiquement pour libérer la RAM. La contrainte du serveur de production de 1 Go ne s’applique pas à la machine de compilation Android. Une machine de développement plus généreuse réduit ces contraintes, mais aucune configuration WSL globale n’est modifiée par ce dépôt.

### Résultat vérifié

Le 20 octobre 2026 : `flutter analyze` sans problème, `flutter test` réussi (1 test généré), puis `flutter build apk --debug` réussi avec Java 21 et les limites mémoire ci-dessus (247,7 secondes pour cette tentative). APK local : `apps/client/build/app/outputs/flutter-apk/app-debug.apk`, exclu de Git. Les Build Tools 36.0.0 ont été installés automatiquement pendant ce build, après acceptation des licences existantes. La compilation est vérifiée, pas l’exécution sur téléphone ni le build Windows. Aucun nouveau build n’est nécessaire pour les seuls changements documentaires.
