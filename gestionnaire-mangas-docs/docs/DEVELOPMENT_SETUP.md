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

Lors des premiers essais, l’environnement disposait d’environ 4 Go de RAM sans swap. Après augmentation par l’utilisateur, `/proc/meminfo` indique 8 137 488 ko de RAM totale : `free -h` affiche 7,8 Gio, avec environ 5,7 Gio disponibles au contrôle du 20 octobre 2026. Le plafond WSL a donc bien été augmenté à environ 8 Go ; le total physique de la machine Windows n’est pas déduit de cette mesure. Le swap WSL reste à zéro. Les limites Gradle de 1 Go et un worker sont conservées. VS Code, ses extensions, le serveur de langage Dart et les outils de compilation partagent cette mémoire. Un premier build peut consommer plusieurs Go. La valeur `-Xmx1024m` limite seulement le heap Java de Gradle, pas toute la consommation de Java ni celle des autres processus. Gradle peut encore créer un daemon à usage unique pour respecter les options JVM ; `org.gradle.daemon=false` empêche sa conservation entre builds.

Lancer un seul build à la fois. Ne pas arrêter des processus VS Code ou d’autres projets automatiquement pour libérer la RAM. La contrainte du serveur de production de 1 Go ne s’applique pas à la machine de compilation Android. Une machine de développement plus généreuse réduit ces contraintes, mais aucune configuration WSL globale n’est modifiée par ce dépôt.

### Résultat vérifié

Le 20 octobre 2026 : `flutter analyze` sans problème, `flutter test` réussi (1 test généré), puis `flutter build apk --debug` réussi avec Java 21 et les limites mémoire ci-dessus (247,7 secondes pour cette tentative). APK local : `apps/client/build/app/outputs/flutter-apk/app-debug.apk`, exclu de Git. Les Build Tools 36.0.0 ont été installés automatiquement pendant ce build, après acceptation des licences existantes. À cette première étape, seule la compilation APK était vérifiée ; les validations complémentaires sur téléphone et Windows sont consignées ci-dessous. Aucun nouveau build n’est nécessaire pour les seuls changements documentaires.

## Vérifications des cibles du 20 octobre 2026

### Mémoire

WSL expose 7,8 Gio (`MemTotal: 8137488 kB`), soit le plafond d’environ 8 Go configuré par l’utilisateur. Environ 5,7 Gio étaient disponibles au début de cette vérification, sans swap. Gradle reste limité à 1 Go de heap, 512 Mo de metaspace et un worker. Le commentaire de configuration précise que ces limites restent adaptées aux environnements de 4 Go ; elles ne sont pas augmentées avec le plafond WSL.

### Téléphone Android réel

Téléphone Samsung SM-N986B détecté et autorisé par ADB Windows. ADB Linux/WSL ne voyait aucun appareil : l’utilisateur a autorisé l’utilisation d’ADB Windows, sans rattachement USB à WSL ni modification de ses réglages USB.

APK debug précédemment compilé : installation avec `adb install -r` réussie, puis démarrage de `com.example.manga_management/.MainActivity` avec `am start -W` : `Status: ok`. Vérification de l’interface de cette application par UI Automator : compteur à 0, appui sur le bouton `Increment`, compteur à 1. Fichier temporaire UI Automator supprimé après le contrôle. Aucun test de bibliothèque ou de persistance : le client est toujours le compteur de démonstration.

### Windows réel

SDK Windows mis à niveau de Flutter 3.35.4 vers 3.47.7 / Dart 3.13.5, identique au SDK WSL. Outillage détecté : Visual Studio Build Tools 2022 17.14.16, composants C++ et Windows SDK 10.0.26100.0.

Sources `lib`, `windows`, `pubspec.yaml`, `pubspec.lock` et options d’analyse copiées dans un dossier temporaire local Windows pour ne pas mélanger caches Windows et WSL. `flutter build windows --debug` a réussi en 75,9 s. Sortie de cette vérification :

```text
C:\Users\PCH\AppData\Local\Temp\manga-management-verification-d776b5fb4de248989ea742e5f3fa72ba\build\windows\x64\runner\Debug\manga_management.exe
```

L’exécutable dépend des DLL et du dossier `data` voisins : conserver le dossier Debug complet. Il n’est pas versionné. MSBuild a émis l’avertissement MSB8029 sur l’utilisation du dossier temporaire pour les sorties intermédiaires ; il ne bloque pas ce build ponctuel. Pour le travail Windows régulier, utiliser un répertoire de développement local hors TEMP et lancer `flutter build windows --debug` depuis le client. Aucune distribution release ou signature n’est validée par ce build debug.

Contrôle de démarrage Windows : processus actif après 5 secondes, fenêtre `manga_management` présente et répondante ; fermeture normale de cette seule fenêtre, code de sortie 0. Ce contrôle ne remplace pas une recette de toutes les interactions Windows.

## Stockage sécurisé Windows — 21 octobre 2026

Le nouveau plugin flutter_secure_storage exige les bibliothèques C++ ATL de Visual Studio. L’analyse et les 21 tests du client connecté réussissent sous Windows, mais le build de la copie temporaire échoue avec `atlstr.h` introuvable. Le composant `Microsoft.VisualStudio.Component.VC.ATL` n’est pas détecté. Tentative d’ajout via l’installateur existant, sans redémarrage : retour 5007 ; l’installation et le build ne sont donc pas validés.

Dans Visual Studio Installer, modifier Build Tools 2022 et ajouter **C++ ATL pour les derniers outils de build v143 (x86 et x64)**, puis relancer `flutter build windows --debug`. Conserver le SDK Windows/C++ existant ; aucune réinstallation globale ni rétrogradation de la sécurité du stockage n’est proposée. Référence : [configuration Windows du plugin](https://pub.dev/packages/flutter_secure_storage#windows).

Les sources Windows de vérification sont copiées sans `windows/flutter/ephemeral` ni symlinks/cache Linux. Les avertissements MSB8029 liés au dossier TEMP sont distincts de l’erreur ATL. APK Android debug du client connecté compilé sous WSL ; aucune installation sur le téléphone ni recette de connexion sur deux appareils physiques à cette étape.

## Vérification Windows après installation d’ATL — 21 octobre 2026

Le blocage ATL est levé. `vswhere -products * -requires Microsoft.VisualStudio.Component.VC.ATL` détecte Build Tools 2022. Contrôles réellement exécutés avec PowerShell et Flutter Windows 3.47.7 / Dart 3.13.5, depuis une nouvelle copie locale des sources du commit `84f7a9f`, sans caches WSL :

- `flutter pub get --enforce-lockfile` réussi, analyse sans problème.
- 35 tests Flutter réussis sur Windows, dont migrations, outbox, import/reprise et roundtrip CSV. Fixture synthétique de 10 000 lignes : 10 251 ms, SQLite 21 848 064 octets ; RSS du processus après traitement 180 903 936 octets, pas une mesure de pic/p95.
- `flutter build windows --debug` réussi en 86,2 s ; `atlstr.h` est résolu. Les avertissements MSB8029 concernent le dossier temporaire et ne bloquent pas cette compilation.
- Exécutable lancé : fenêtre `manga_management` présente et répondante après cinq secondes, fermeture normale et code de sortie 0. Aucun scénario de connexion réelle, sélecteur natif ou convergence Windows/téléphone ajouté à cette recette.

Sortie locale de vérification :

```text
C:\Users\PCH\AppData\Local\Temp\manga-windows-verification-3d7b3c210d8a4128ba52cc059d214a02\build\windows\x64\runner\Debug\manga_management.exe
```

Conserver les DLL et le dossier `data` voisins pour lancer cette version debug. Cette copie temporaire ne constitue ni un installateur ni une publication. Aucun changement de code applicatif nécessaire ; aucun push ou déclenchement de CI distante. Les échecs ATL décrits plus haut restent les résultats historiques précédant cette vérification.

## Téléphone Android physique — vérification du 21 octobre 2026

APK issu du commit `72b0c3a` installé sans effacement sur Samsung Galaxy Note9 SM-N960F, Android 10 / API 29. Téléphone détecté par ADB Windows, lancement confirmé par Android et par l’utilisateur. Recette UI réelle : inscription/confirmation locale, connexion, coffre natif après redémarrage, correction hors ligne 80 → 20, reprise d’outbox et conflit reçu en retard, historique/reprise manuelle, récupération de mot de passe, recherche et suppression synchronisée. Résultats et limites : [recette Android](ANDROID_RECIPE.md). Le pair distant de recette est un client HTTP synthétique, pas l’application Windows native.

Tunnel USB et cache du seul compte de test retirés ; retour à la bibliothèque locale initiale. Serveur/base de recette jetables supprimés, aucune publication ni e-mail externe. Les imports et les dialogues natifs de fichiers restent à exercer séparément.
