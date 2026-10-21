# Recette sur téléphone Android physique

Recette exécutée le 21 octobre 2026 sur le Samsung Galaxy Note9 SM-N960F de l’utilisateur, Android 10 / API 29. Application debug 1.0.0+1, minSdk 24 / targetSdk 36. Source applicative : commit `72b0c3a`. SHA-256 de l’APK installé : `e30cc3f7e2b8dfdebdef98ff1b10144f163bb480762305926bebae979689bcc6`.

L’installation et le lancement ont d’abord été confirmés par Android puis par l’utilisateur. La recette suivante pilote ensuite les vrais champs et boutons avec ADB/UI Automator, contrôle leurs états accessibles et confronte les résultats à l’API réelle. Le rendu de l’historique a également été inspecté sur une capture du téléphone. Ce sont des actions sur l’application installée, sans injection de repository ou de coffre simulé dans celle-ci.

## Environnement isolé

ADB côté Windows détecte le téléphone USB ; Flutter dans WSL ne le voit pas directement. Le serveur Kestrel est lancé localement avec PostgreSQL dans un conteneur jetable dédié, migration 003 appliquée. Seule la boîte locale Development est activée, avec confirmation obligatoire ; aucun fournisseur d’e-mail ou compte externe n’est utilisé. Le téléphone joint le serveur par le tunnel USB `adb reverse tcp:5088 tcp:5088` et l’adresse debug `http://127.0.0.1:5088`.

Un compte synthétique et une lecture de recette distincts sont créés dans cet environnement. Un second client HTTP authentifié, identifié comme appareil de test, vérifie les résultats serveur et produit le conflit. Ce second client n’est pas l’application Windows native. La bibliothèque locale initiale du téléphone est vide et reste séparée : aucune copie vers le compte de test, aucune suppression globale de données applicatives.

## Résultats constatés

| Parcours | Vérification réelle | Résultat |
| --- | --- | --- |
| Inscription et confirmation | Formulaire Android, code lu par CLI locale, retour à la connexion sans connexion automatique | Réussi |
| Connexion | Saisie dans l’application et ouverture de la bibliothèque du compte | Réussi |
| Validation de progression | Chapitre négatif refusé sans enregistrement | Réussi |
| Ajout | Lecture saisie au chapitre 80, lue ensuite par le second client depuis le serveur | Réussi |
| Hors ligne | Tunnel USB retiré, correction de 80 à 20 enregistrée dans l’application | Réussi |
| Arrêt et reprise | Arrêt forcé du processus puis relance sans serveur accessible ; compte et chapitre 20 retrouvés | Réussi |
| Reconnexion réseau | Tunnel rétabli ; modification en attente envoyée et valeur 20 constatée côté serveur | Réussi |
| Conflit par date de modification | Modification du second client datée avant la correction, valeur 90, envoyée après celle-ci : résultat 20 conservé côté serveur puis sur le téléphone | Réussi |
| Historique | Valeur 90 affichée comme non retenue, 20 et création à 80 visibles | Réussi |
| Reprise manuelle | Bouton Réutiliser sur l’ancienne valeur 90 : nouvelle modification explicite appliquée ; correction ultérieure à 20 acceptée | Réussi |
| Contrôles de progression | +1 donne 21, −1 redonne 20 | Réussi |
| Déconnexion | Retour à la bibliothèque locale initiale vide, distincte du compte | Réussi |
| Validation de récupération | Mots de passe différents refusés ; code incorrect refusé en conservant l’écran de saisie | Réussi |
| Récupération | Code local valide, retour à la connexion ; ancien accès et ancien refresh du second client répondent 401 | Réussi |
| Nouveau mot de passe | Ancien mot de passe refusé dans l’application ; nouveau accepté, bibliothèque à 20 conservée | Réussi |
| Recherche | Requête sans résultat puis recherche en majuscules retrouvant la lecture, effacement du filtre | Réussi |
| Suppression | Confirmation native, disparition de la lecture et tombstone constaté sur le serveur | Réussi |
| Deuxième reprise | Suppression et session récupérée conservées après arrêt forcé et relance | Réussi |
| Nettoyage et déconnexion | Cache du seul compte synthétique retiré ; tunnel supprimé ; bibliothèque initiale et état déconnecté retrouvés après relance | Réussi |

Le stockage natif via flutter_secure_storage est réellement exercé par la connexion et la récupération de session après arrêt forcé, ainsi que SQLite et l’outbox par la reprise hors ligne. Cette observation vérifie le fonctionnement du plugin sur ce téléphone ; elle ne constitue pas un audit du chiffrement ou du Keystore.

## Refaire le parcours

1. Préparer un serveur et une base de recette dédiés selon le guide backend ; activer la [boîte locale](EMAIL_ACCOUNTS.md), appliquer les migrations puis lancer l’API sur le port choisi. Ne pas utiliser une base de production pour cette recette.
2. Détecter le téléphone avec `adb devices -l`, installer l’APK debug avec `adb install -r`, puis ouvrir `com.example.manga_management/.MainActivity`. L’installation conserve les données existantes ; ne pas utiliser `pm clear` ou une désinstallation.
3. Créer le tunnel `adb reverse tcp:5088 tcp:5088`, puis saisir l’adresse locale dans la connexion de l’application. Créer une adresse synthétique unique ; lire le code dans la CLI locale, sans publier sa sortie.
4. Effectuer les étapes du tableau. La coupure de recette retire uniquement le tunnel avec `adb reverse --remove tcp:5088` ; elle ne modifie pas les réglages réseau du téléphone. Le rétablir pour la reprise, attendre le délai de retry si nécessaire, puis synchroniser.
5. Pour le conflit, conserver la date du changement du second client avant de modifier la progression sur le téléphone, mais envoyer ce changement après la synchronisation de la correction. Ne jamais remplacer cette date par celle de l’envoi.
6. Terminer par la déconnexion, retirer le tunnel et arrêter uniquement les ressources jetables créées pour cette recette. Conserver intacte la bibliothèque locale de départ.

## Fin de recette

Le conteneur/base et l’API de recette sont arrêtés puis supprimés. Le cache SQLite du seul compte synthétique a été ciblé par son hash compte/serveur après déconnexion ; aucun effacement global de l’application ou de sa bibliothèque locale. Le tunnel USB est retiré. L’application reste ouverte sur sa bibliothèque locale initiale. Aucun correctif applicatif n’a été nécessaire sur ces parcours. Le journal du dernier processus lancé ne contient pas d’exception fatale ou non gérée ; ce contrôle est limité à ce processus.

## Portée de la première recette

Les imports et la sélection native de fichiers, les sauvegardes/restaurations via les dialogues Android, Google natif/réel, l’envoi d’e-mails externes, les autres versions Android et la convergence simultanée de deux applications natives Windows/Android restent à tester séparément. SYN-010 reste IN_PROGRESS : un téléphone physique et un pair HTTP ont été vérifiés ici. Aucun nouveau build, nouvelle série de tests unitaires ou run CI distant n’est revendiqué pour cette tranche documentaire.

## Complément — deux applications natives et fichiers — 21 octobre 2026

Branche `chore/recette-windows-android`, base explicite `60cbafe`. Même Galaxy Note9 et APK existant ; client Windows recompilé depuis les sources courantes dans une copie temporaire sans caches WSL. Build debug Windows réussi en 143,3 s (avertissements MSB8029 seulement). API Kestrel et PostgreSQL jetables, nouveau compte synthétique confirmé via la CLI locale. Connexions réalisées dans les deux interfaces natives ; aucun repository/coffre simulé dans les applications.

- Création Android à 80 : apparition à 80 dans Windows. Modification Windows à 90 : réception à 90 sur Android.
- Retrait du tunnel USB, correction Android à 20, arrêt forcé et relance : session, lecture à 20 et modifications en attente conservées. Une première inspection trop tôt après le démarrage ne permettait pas encore de lire la bibliothèque ; contrôle ultérieur concluant.
- Rétablissement du tunnel : Windows reçoit 20. Import CSV synthétique par DocumentsUI Android : une nouvelle lecture à 12 apparaît ensuite aussi dans Windows. Les deux applications montrent les mêmes deux lectures à 20 et 12.
- Sauvegarde JSON via DocumentsUI dans Téléchargements : fichier réellement créé, JSON relu et parsé hors de l’application. Réouverture par le sélecteur natif : aperçu reconnu comme compte courant, valeur sauvegardée 80 et existante 90 correctement distinguées. Confirmation sans sélection effective : ligne conservée, aucune restauration forcée annoncée. La restauration explicitement cochée reste à exercer dans cette recette native.
- Export CSV via DocumentsUI : fichier réellement créé et présence des deux titres synthétiques vérifiée. Aucun fichier privé sélectionné ou importé.

La limite API 60/minute a été atteinte pendant le pilotage ; la reprise après renouvellement de la fenêtre a permis la convergence, sans changement des quotas. Une première tentative de saisie Windows par Ctrl+A ne sélectionnait pas le champ dans ce pilotage ; saisie corrigée avec effacement clavier, aucune anomalie applicative démontrée.

Ce complément valide la convergence observée de deux applications natives Windows/Android et les dialogues de fichiers sur ce téléphone. Il ne valide pas toutes les combinaisons de conflits/horloges, les autres versions Android, Google ou les e-mails externes. Aucun nouveau test unitaire exécuté pour cet incrément documentaire.

## Restauration explicitement choisie — 21 octobre 2026

Branche `docs/recette-restauration-android` depuis `7b6a95e`. Même Galaxy Note9 Android 10 ; APK final de l’envoi configurable installé avec `adb install -r` sans effacement, lancement vérifié. SHA-256 : `2bbe91f3b887250669758d1a3f76053a789850008ddd46473af55086bdcccf08`. Aucun nouveau build nécessaire pour cette tranche de recette.

Après déverrouillage du téléphone par l’utilisateur : API/PostgreSQL jetables recréés, migration 004, nouveau compte synthétique confirmé par HTTP/CLI locale puis connecté dans l’application native. La sauvegarde JSON synthétique de la recette précédente est copiée dans Téléchargements et choisie par DocumentsUI. L’aperçu indique correctement « autre espace ou compte » : il restaure des lectures sans changer le propriétaire du compte cible.

1. Restauration initiale de la fiche absente : chapitre 80 affiché dans la bibliothèque.
2. Édition native à 20 ; arrêt forcé/reprise : chapitre 20 conservé.
3. Réouverture du même JSON via DocumentsUI : aperçu « existant : chapitre 20 ; import : 80 », fiche conservée par défaut. Le sélecteur avait gardé une ancienne requête ; le pilotage a été corrigé pour vider le champ avant recherche.
4. Défilement du contenu de l’aperçu : case de remplacement rendue visible, état natif `checked=false` constaté, appui sur cette case puis `checked=true` constaté avant confirmation. La case se trouvait sous la partie initialement visible de la ligne ; un appui sur le texte seul n’est pas une preuve de sélection.
5. Confirmation : chapitre 80 affiché. Nouvelle synchronisation, arrêt forcé/reprise : 80 conservé. Instantané serveur lu par un pair HTTP : exactement une entrée à 80, aucun doublon.
6. Déconnexion : bibliothèque locale initiale toujours vide. Seuls le JSON synthétique, les captures temporaires du téléphone et le tunnel USB sont retirés ; API et PostgreSQL de recette arrêtés/supprimés. Aucun effacement global, fichier privé importé, fournisseur réel ou publication.

La limite précédente « restauration explicitement cochée non vérifiée » est levée pour ce téléphone et ce parcours. Le blocage par verrouillage décrit dans TASKS était antérieur à cette reprise réussie. Le compte d’archive source est synthétique ; aucun contenu privé de l’utilisateur n’a servi de fixture. Le cache isolé du compte de recette n’est pas une bibliothèque utilisateur et n’a pas été envoyé vers un autre compte.

Aucun correctif applicatif ni nouvelle série unitaire exécuté pour cette recette documentaire. Les 51 tests serveur, 55 tests Flutter WSL/Windows et builds vérifiés dans l’incrément e-mail précédent restent leurs résultats propres. Google réel, autres versions Android, horloges/concurrences étendues et restauration du serveur complet restent hors de ce contrôle.
