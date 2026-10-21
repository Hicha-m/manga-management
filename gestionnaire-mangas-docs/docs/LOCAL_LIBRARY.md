# Bibliothèque locale — premier incrément

## Parcours livré

Client Windows/Android : bibliothèque locale paginée, recherche simple dans les titres saisis, ajout manuel, fiche éditable, type unique saisi, statut, chapitre facultatif, corrections à la hausse ou à la baisse et boutons +1/−1. La saisie accepte point ou virgule et trois décimales maximum. Une valeur vide reste inconnue ; les boutons de progression sont alors désactivés jusqu’à la première saisie. Aucun matching ni titre alternatif n’est implémenté. La recherche utilise maintenant LIKE paramétré sur une forme normalisée pour les accents latins, ligatures et variantes typographiques, avec wildcards échappés. Voir [TITLE_SEARCH](TITLE_SEARCH.md) pour les règles, mesures et limites ; les titres alternatifs de LOC-006 restent à intégrer.

L’interface attend le commit SQLite avant de fermer l’éditeur ou de mettre à jour une valeur. En cas d’échec, le formulaire reste ouvert et garde les saisies. L’ouverture de base échouée propose Réessayer et ne supprime pas les données. Les listes sont construites à la demande et une seule page de 50 entrées est gardée à l’écran. L’ordre est celui de l’ajout, pas celui de la dernière modification ; les curseurs utilisent la position d’insertion pour éviter de déplacer une entrée à chaque correction.

## Persistance

Fichier `library.sqlite` dans `getApplicationSupportDirectory()` ; aucun chemin utilisateur absolu dans les données. Les fichiers SQLite/WAL ne sont pas versionnés. La base n’est pas chiffrée par cette première version et il n’existe pas d’export/restauration. Ne pas désinstaller l’application pour tester sa persistance : cela peut supprimer les données de son espace privé.

Tables v1 :

- `local_profile` : profil d’installation, appareil stable et prochaine séquence.
- `local_library_entry` : entrée privée provisoire, type saisi, statut, progression en millièmes, révision locale, révision serveur NULL.
- `outbox_operation` : identité et séquence stables, payload local v1, SHA-256, résultat initial et date UTC.

Projection et journal sont committés ensemble. Les transactions sont sérialisées par SQLite et la révision locale empêche l’écrasement silencieux d’une fiche déjà modifiée. Les appels SQLite s’exécutent dans un isolate, pas dans le thread de rendu. Aucun succès UI avant persistance. Les détails et les limites de ce journal avant raccordement à l’API sont dans ADR-019.

## Vérifications reproductibles

Depuis `apps/client` :

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
```

Tests sur un véritable fichier SQLite temporaire : correction 30 → 20 et réouverture ; outbox/séquence/hash conservés ; inconnue/0/fractions ; rejet des valeurs hors bornes ; rollback de la projection et de la séquence quand l’insertion outbox échoue (trigger synthétique) ; répétition idempotente ; payload différent/stale revision refusés ; base future refusée sans effacement ; wildcard SQL traité littéralement.

Une fixture déterministe insère 10 000 entrées synthétiques (titres homonymes deux par deux, IDs `fixture-0` à `fixture-9999`) dans une transaction de test. Elle sert à la pagination ; elle ne simule ni un import ni l’outbox de 10 000 actions utilisateur. Le test vérifie deux pages de 50 sans doublon et publie la durée du premier chargement. Ce temps ponctuel n’est ni un p95 ni une garantie de performance sur Android. Aucun accès fournisseur ou credential réel.

Recette fonctionnelle : ajouter `Lecture test` au chapitre 30 ; ouvrir la fiche ; saisir 20 ; enregistrer ; fermer puis rouvrir le processus ; vérifier 20. L’ouverture et la modification doivent fonctionner sans réseau. Ne pas confondre cette recette locale avec une synchronisation entre appareils.

Les résultats de builds et des cibles réelles sont consignés dans TASKS. Les preuves de recette du compteur de l’incrément précédent ne prouvent pas le nouveau parcours SQLite.

## Résultats du 20 octobre 2026

8 tests réussis sous WSL, puis 8 sous Windows ; analyse Flutter sans problème. Lecture d’une page de 50 sur la fixture de 10 000 : 11 ms WSL et 18 ms Windows pour une mesure ponctuelle. Build APK debug : 115,3 s ; build Windows debug : 74,4 s. Fenêtre Windows démarrée et répondante, fermeture normale avec code 0. Le build Windows utilise une copie propre des sources hors des caches WSL ; avertissement MSB8029 lié au dossier temporaire. Les SDK supplémentaires Android Platform 35 et CMake 3.22.1 ont été installés automatiquement pendant le build des dépendances. Ces installations ne changent pas le compileSdk Flutter de l’application.

Recette sur Samsung SM-N986B via ADB Windows : installation réussie, création de l’entrée synthétique `Lecture test locale` au chapitre 30, correction à 20 puis arrêt forcé et relance du processus ; l’interface affiche toujours `Chapitre 20`. Cette entrée test reste visible pour revue. Aucun effacement des données ni modification des réglages réseau du téléphone. L’outbox n’a pas été envoyée. Les preuves unitaires réelles de rollback et d’outbox complètent cette recette UI.
