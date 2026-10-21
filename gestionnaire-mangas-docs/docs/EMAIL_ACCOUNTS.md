# Confirmation d’adresse et récupération du mot de passe

Envoi configurable : désactivé, boîte CLI locale, SMTP (dont Mailpit sans clé) ou API Resend. Le VPS et le domaine seront configurés à la fin du projet. Les tests utilisent uniquement des comptes synthétiques, PostgreSQL/Mailpit jetables et une API simulée ; aucune clé réelle nécessaire.

## Activation

Variables du **processus API ASP.NET Core** :

| Variable | Valeur / rôle |
| --- | --- |
| `Identity__EmailEnabled` | `false` interdit émission, consommation et distribution des messages en attente ; `true` active le mode choisi |
| `Identity__EmailDelivery` | `Disabled` (défaut), `LocalMailbox`, `Smtp` ou `Resend` |
| `Identity__AllowUnverifiedEmail` | `false` pour exiger une confirmation ; le raccourci `true` reste exclusivement Development |
| `Identity__EmailTransport__From` | Adresse expéditeur unique, sans nom affiché ; `noreply@test.test` pour Mailpit |
| `Identity__EmailTransport__SmtpHost` / `__SmtpPort` | Serveur SMTP et port (587 par défaut) |
| `Identity__EmailTransport__SmtpSecurity` | `StartTls` (défaut, obligatoire sans repli), `SslOnConnect`, ou `None` uniquement sur loopback en Development |
| `Identity__EmailTransport__SmtpUsername` / `__SmtpPassword` | Ensemble ou tous deux absents ; authentification interdite sans TLS |
| `Identity__EmailTransport__ApiKey` | Clé API Resend ; l’endpoint est fixe `https://api.resend.com/emails`, sans redirection |

Compatibilité : si `EmailEnabled` est absent, le choix historique `EmailDelivery` détermine l’activation. `false` est toujours prioritaire. `true` avec `Disabled` est refusé au démarrage. Une configuration SMTP/API active incomplète est refusée sans afficher ses secrets ; les paramètres du transport désactivé ne sont pas requis. Les changements de configuration s’appliquent après redémarrage du serveur. Le fichier `backend/.env.example` est un exemple, pas un chargement automatique des variables ASP.NET.

## SMTP local avec Mailpit

Depuis la racine, démarrer Mailpit avec le profil Compose optionnel (PostgreSQL selon `backend/README.md`) :

```bash
docker compose --env-file backend/.env -f backend/compose.yaml --profile mail up -d mailpit
```

L’image Mailpit v1.27.8 est épinglée par digest. Interface locale : <http://127.0.0.1:8025> ; SMTP : `127.0.0.1:1025`. Ports liés seulement à loopback, mémoire limitée, 200 messages au maximum, aucun relais configuré. L’option `MP_MAX_MESSAGES` borne le nombre, pas la taille totale de chaque message ; les messages de l’application sont petits. Les messages Mailpit ne survivent pas au remplacement du conteneur dans cette configuration.

Avant migration et lancement de l’API, dans le terminal possédant déjà la chaîne PostgreSQL :

```bash
export DOTNET_ENVIRONMENT=Development
export ASPNETCORE_ENVIRONMENT=Development
export Identity__EmailEnabled=true
export Identity__EmailDelivery=Smtp
export Identity__AllowUnverifiedEmail=false
export Identity__EmailTransport__From=noreply@test.test
export Identity__EmailTransport__SmtpHost=127.0.0.1
export Identity__EmailTransport__SmtpPort=1025
export Identity__EmailTransport__SmtpSecurity=None
unset Identity__EmailTransport__SmtpUsername Identity__EmailTransport__SmtpPassword Identity__EmailTransport__ApiKey
dotnet run --project backend/src/Api --no-launch-profile -- --migrate
dotnet run --project backend/src/Api --no-launch-profile --urls http://127.0.0.1:5080
```

Créer un compte dans l’application, lire le code dans Mailpit et le saisir avec le mot de passe final. Tester ensuite « Mot de passe oublié ». La bibliothèque reste disponible hors ligne. Mailpit capture les messages localement : aucun message n’est envoyé dans une vraie boîte ni dans les spams, aucune usurpation nécessaire. Ne pas activer son relais pour cette recette.

Pour arrêter uniquement Mailpit sans toucher PostgreSQL :

```bash
docker compose --env-file backend/.env -f backend/compose.yaml stop mailpit
```

## SMTP ou API ultérieurement

SMTP : choisir `Smtp`, un expéditeur autorisé, le serveur/port et `StartTls` ou `SslOnConnect`, puis fournir les identifiants hors Git. Un serveur auto-hébergé peut être configuré comme serveur SMTP. L’adresse expéditeur seule ne constitue pas un serveur d’envoi.

API : choisir `Resend`, l’expéditeur autorisé et la clé privée. Resend est le premier adaptateur concret implémenté ; cela n’impose pas le fournisseur final. Un autre fournisseur API nécessitera son adaptateur et ses tests. Aucun compte ou domaine Resend n’a été utilisé pour les tests.

Ne coller aucune clé dans le chat, les fichiers versionnés, l’image du client ou une ligne de commande enregistrée. Renseigner soi-même les variables dans un gestionnaire de secrets ou un environnement privé du serveur après le travail de l’agent. Le code ne lit pas de fichier de secrets du dépôt et ne journalise ni mots de passe SMTP, ni clés API, ni codes, ni corps de messages/réponses fournisseur. Le fichier `.env` de développement est ignoré ; il contient ici la configuration Compose, pas un mécanisme universel d’injection dans l’API. Aucun déploiement/CD n’est nécessaire pour tester localement.

## Boîte CLI historique

Choisir `Identity__EmailEnabled=true` et `Identity__EmailDelivery=LocalMailbox` en Development. Dans un second terminal ayant le même environnement et le même accès aux clés Data Protection :

```bash
dotnet run --project backend/src/Api --no-launch-profile -- --local-mailbox
```

La CLI affiche explicitement les vingt messages récents, codes inclus ; ne pas partager sa sortie. Aucun endpoint HTTP ne lit cette boîte. Elle est refusée hors Development et en mode SMTP/API, même si des messages locaux anciens existent. Le coffre local est limité à vingt messages par compte et aux messages récents de moins de 24 heures.

## Codes et quotas

- Six chiffres ASCII, générés avec le générateur cryptographique système, zéros initiaux conservés, expiration après dix minutes pour confirmation et récupération. Usage unique, lié au compte, au type d’action et à la version des credentials.
- Hash SHA-256 du code **protégé avec ASP.NET Core Data Protection**, sous un contexte propre à chaque preuve. L’identifiant de preuve est aléatoire ; le hash court n’est pas stocké en clair. La clé de protection reste hors PostgreSQL et hors dépôt, dans le profil serveur par défaut. Un hash simple de six chiffres ne protégerait pas contre une recherche exhaustive depuis une copie de la base.
- Cinq essais de codes structurellement valides au maximum ; un essai incorrect incrémente un compteur transactionnel, y compris lorsque HTTP retourne 400. Le cinquième invalide la preuve. Un format autre que six chiffres est refusé et reste soumis au quota IP. Un nouveau code est nécessaire après invalidation.
- Un envoi par minute et cinq par heure pour chaque adresse/type d’action, connue ou inconnue. Réponses génériques 202 ; une demande limitée ne remplace pas le code courant. Une nouvelle émission invalide les anciennes preuves de même type. Plancher de réponse 300 ms, sans promesse de durée constante.
- Quota partagé de vingt requêtes de preuve/inscription par dix minutes et IP/instance ; les autres routes conservent 60/minute. HTTP 429 et `Retry-After`. Les en-têtes IP fournis par le client ne sont pas utilisés. Une configuration future de proxy devra définir les proxies de confiance avant exposition.
- Confirmation : choix du mot de passe final après lecture du code, pas de prise de contrôle par le mot de passe d’une préinscription. Récupération : uniquement compte vérifié avec mot de passe, aucun ajout implicite à Google.
- Preuve, nouveau mot de passe et révocation de toutes les sessions sont atomiques. Aucun login automatique ; avis de changement envoyé sans mot de passe ni nouveau code. La bibliothèque privée reste intacte.

Les clés Data Protection doivent être persistées et accessibles au même utilisateur serveur entre redémarrages. Sous Linux, leur chiffrement au repos n’est pas automatique : permissions du profil et sauvegarde privée des clés sont indispensables. La perte des clés rend les preuves et messages en attente illisibles ; demander un nouveau code après restauration de clés cohérentes. Leur configuration de production sera traitée avant déploiement.

## File d’envoi et migrations

Migration additive `004_email_delivery.sql` : colonnes de vérification/essais et file protégée `account_email_outbox`. Les anciennes preuves à 43 caractères sont invalidées ; les comptes, sessions et bibliothèques sont préservés. Mettre à jour client et serveur ensemble ; un ancien client attendant 43 caractères doit être mis à jour. Aucune migration SQLite. Pas de downgrade automatique : revenir à la version antérieure exige une sauvegarde PostgreSQL préalable et une procédure cohérente.

Inscription ou demande de code et ajout à la file sont dans la même transaction. Le serveur confirme une demande, pas une réception. Le distributeur reprend les lignes persistées après redémarrage ; chaque mode ne lit que sa file, jamais les messages de `LocalMailbox` ou d’un autre transport. Une désactivation suspend l’envoi ; une réactivation reprend uniquement les messages encore valides.

Une ligne verrouillée par distributeur, `SKIP LOCKED`, I/O réseau limité à quinze secondes, dix essais au maximum, délais 5/10/20/40/80/160/300 secondes ensuite plafonnés à 300. Une preuve expirée, consommée ou invalidée n’est pas envoyée lorsqu’elle est reconnue avant l’envoi. Un message déjà accepté par SMTP ne peut pas être retiré ; son code reste soumis aux contrôles serveur. L’expiration borne également les reprises. API Resend : clé d’idempotence stable par message ; SMTP : Message-ID stable, livraison **au moins une fois**, doublon possible si acceptation puis perte de l’accusé. Aucun « exactement une fois » annoncé.

Suppression opportuniste des lignes de file de plus de 24 heures, cent par passage ; pas de purge planifiée garantie lorsque l’envoi est désactivé ou le serveur arrêté. Les limites des anciennes tables de preuves/quota/boîte locale restent bornées par petits lots. Les clés de la file sont celles de Data Protection ; la clé SMTP/API n’est jamais stockée dans les messages.

## Vérifications

```bash
dotnet restore backend/MangaManagement.sln --locked-mode
MANGA_TEST_FLUTTER=1 bash backend/tests/run-integration.sh
```

Docker, .NET, Python 3, curl et Flutter requis pour cette commande complète. Le script crée PostgreSQL et Mailpit sur des ports loopback disponibles et les supprime à la fin. Il neutralise les variables de transport héritées et ne nécessite aucune clé réelle. Tests : codes, expiration, cinq erreurs, quotas adresse/IP, réutilisation, concurrence, rollback, révocation ; SMTP réellement capturé par Mailpit ; API simulée avec authentification/idempotence, erreur et reprise après redémarrage ; activation/désactivation, expiration/invalidation de file et configuration rejetée. Puis Kestrel réel et distributeur en arrière-plan : confirmation, connexion, récupération, avis et révocation des anciens jetons. Les tests Flutter HTTP existants vérifient aussi la synchronisation/restauration et la boîte CLI.

Le smoke relève son temps total et le RSS API observé après parcours, sans les présenter comme pic ou mesure de charge. MailKit 4.17.0 est accompagné de `System.Security.Cryptography.Pkcs` 8.0.2 explicitement épinglé : la borne transitive 8.0.1 de MimeKit est signalée par les avis [GHSA-846f-f764-76mx](https://github.com/advisories/GHSA-846f-f764-76mx) et [GHSA-2fmv-rv2c-59x7](https://github.com/advisories/GHSA-2fmv-rv2c-59x7). Le statut d’audit réellement constaté figure dans TASKS.md.

Les résultats réellement exécutés sont consignés dans TASKS.md. Réception chez un fournisseur, authentification SMTP réelle, classement spam, délivrabilité du domaine et exploitation VPS restent à valider ultérieurement. SYN-002 reste IN_PROGRESS pour ces points, Google natif et la liaison d’identités.

Références : [Mailpit Docker](https://mailpit.axllent.org/docs/install/docker/), [Mailpit API](https://mailpit.axllent.org/docs/api-v1/), [API Resend](https://resend.com/docs/api-reference/emails/send-email), [MailKit](https://www.nuget.org/packages/MailKit/4.17.0), [OWASP récupération](https://cheatsheetseries.owasp.org/cheatsheets/Forgot_Password_Cheat_Sheet.html).
