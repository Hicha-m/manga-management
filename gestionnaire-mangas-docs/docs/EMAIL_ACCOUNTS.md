# Confirmation d’adresse et récupération du mot de passe en local

État au 21 octobre 2026 : parcours serveur et écrans Flutter disponibles pour le développement. L’utilisateur configurera le service d’envoi et le domaine plus tard et préviendra à ce moment-là. Aucun envoi externe, domaine, compte fournisseur ou credential de production n’est nécessaire pour cette tranche. Le transport de production reste à implémenter lorsque ce choix sera connu.

## Activer la boîte locale

Après le lancement de PostgreSQL décrit dans `backend/README.md`, exporter sa chaîne de connexion locale puis exécuter depuis la racine :

```bash
export DOTNET_ENVIRONMENT=Development
export ASPNETCORE_ENVIRONMENT=Development
export Identity__EmailDelivery=LocalMailbox
export Identity__AllowUnverifiedEmail=false
dotnet run --project backend/src/Api -- --migrate
dotnet run --project backend/src/Api -- --urls http://127.0.0.1:5080
```

`EmailDelivery` vaut `Disabled` par défaut. Le raccourci de développement historique `AllowUnverifiedEmail=true` reste présent dans `appsettings.Development.json` ; le remplacer par `false` comme ci-dessus pour réellement exercer la confirmation obligatoire. Hors Development, la boîte locale et le raccourci sont refusés au démarrage. Il n’existe pas encore de mode SMTP ni de simple configuration permettant l’envoi réel.

Dans l’application : ouvrir la connexion, saisir le serveur local autorisé en debug, créer un compte et suivre l’écran de confirmation. Dans un second terminal disposant des mêmes variables, du même utilisateur système et du même accès aux clés locales :

```bash
dotnet run --project backend/src/Api --no-build -- --local-mailbox
```

Cette commande explicite affiche les vingt messages locaux récents, avec leurs codes. Copier le dernier code correspondant à l’adresse et à l’action dans l’application. Ne pas partager cette sortie, l’enregistrer dans Git ou l’inclure dans les journaux CI. La boîte n’est exposée par aucune route HTTP. L’interface indique qu’aucun e-mail réel n’est envoyé ; elle ne lit jamais elle-même les messages.

Pour récupérer un mot de passe : choisir « Mot de passe oublié », demander un code, lire celui-ci dans la même boîte et définir deux fois le nouveau mot de passe. Après confirmation ou récupération, se connecter explicitement. Aucun jeton de session n’est renvoyé par les actions de preuve.

## Règles livrées

- Codes aléatoires de 256 bits, à usage unique, liés à l’adresse, au compte, au type d’action et à la version des credentials ; seule leur empreinte SHA-256 est stockée dans la table de preuves. Confirmation valable 24 heures, récupération 30 minutes.
- La confirmation exige de choisir le mot de passe final après lecture du code. Un mot de passe saisi lors d’une préinscription par une autre personne ne devient donc pas celui du propriétaire confirmé. Une nouvelle inscription sur une adresse existante ne remplace jamais ses credentials.
- La récupération concerne les comptes déjà vérifiés possédant un mot de passe. Un compte en attente doit être confirmé ; un compte Google seul n’acquiert pas implicitement de mot de passe.
- Réponse générique 202 aux demandes éligibles, inconnues ou limitées. Au plus une émission par minute et cinq par heure pour chaque adresse/type d’action, même inconnue. Le dernier code reste utilisable lorsqu’une demande est seulement limitée ; une nouvelle émission invalide les anciens codes du même type. Plancher de réponse de 300 ms sur les demandes dédiées, sans garantie de durée constante sous charge. La limite HTTP existante de 60 appels/minute/IP s’applique aussi.
- Confirmation/récupération, consommation de la preuve, nouveau mot de passe et révocation de toutes les sessions sont atomiques. La récupération ajoute un avis local sans mot de passe. Une erreur d’écriture annule aussi la consommation du code et les révocations.
- Les messages locaux sont protégés avec ASP.NET Core Data Protection ; les clés sont conservées dans le profil de l’opérateur par défaut. Un redémarrage conserve la lecture si les mêmes clés sont disponibles. Cette protection ne remplace pas la sécurité du poste ni une configuration de clés de production ; ne pas effacer les clés pour continuer à lire les anciens messages.
- Au plus vingt messages par compte, lecture limitée aux vingt derniers messages globaux de moins de 24 heures. Nettoyage opportuniste borné lors des émissions : jusqu’à cent anciennes lignes par table, pas de purge planifiée garantie en l’absence d’activité. Les preuves expirées et quotas anciens sont également nettoyés par petits lots.

Migration serveur additive `003_email_actions.sql` ; aucune migration SQLite, bibliothèque ou commande hors ligne modifiée. Les capacités publiques annoncent `email_verification_required`, `email_actions_enabled` et `email_delivery_mode`. Le contrat des quatre actions et de l’inscription est publié dans `contracts/openapi.json`.

Les écrans gardent l’adresse et le serveur liés à la demande pendant la saisie du code. Code et mots de passe sont masqués puis effacés au retour à la connexion ou à la fermeture. Le transport transmet les secrets dans le corps POST, sans redirection ni paramètre d’URL ; HTTPS reste obligatoire à distance.

## Vérification et limites

Les tests serveur couvrent expiration, réutilisation, mauvais destinataire/type d’action, demandes répétées, concurrence, révocation d’accès/refresh et rollback d’un échec de stockage. Les tests Flutter couvrent les écrans sur téléphone, validation, erreurs et absence de connexion automatique. Le script d’intégration lance deux hôtes Kestrel successifs : ancien parcours de synchronisation puis boîte locale obligatoire. Le second test Flutter lit les messages via un processus CLI, puis confirme et récupère un compte synthétique sur HTTP réel ; aucun fournisseur externe n’est contacté.

```bash
MANGA_TEST_FLUTTER=1 bash backend/tests/run-integration.sh
```

Ce script nécessite les dépendances déjà restaurées, Docker/PostgreSQL et les SDK dans PATH. Les résultats finaux de la tranche sont consignés dans TASKS.md. Google natif/réel, liaison des identités, transport d’e-mail de production, domaine et recette interactive sur appareils physiques restent à réaliser. SYN-002 reste IN_PROGRESS.

Références de conception : [OWASP, récupération du mot de passe](https://cheatsheetseries.owasp.org/cheatsheets/Forgot_Password_Cheat_Sheet.html) et [OWASP, validation et vérification des adresses](https://cheatsheetseries.owasp.org/cheatsheets/Email_Validation_and_Verification_Cheat_Sheet.html).
