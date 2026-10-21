# Socle serveur MVP

API ASP.NET Core .NET 9.0.122, PostgreSQL 16, Npgsql 9.0.5 et Google.Apis.Auth 1.77.0. Les versions NuGet transitives sont verrouillées. SQL paramétré explicite, sans ORM ; monolithe initial dans un seul projet, séparé par fonctions. Le client Flutter peut maintenant utiliser cette API pour le compte e-mail de développement et la bibliothèque synchronisée ; voir ../gestionnaire-mangas-docs/docs/CLIENT_SYNC.md.

## Démarrage local

Depuis la racine du dépôt, avec Docker et le SDK .NET épinglé :

```bash
cp backend/.env.example backend/.env
# Renseigner POSTGRES_PASSWORD dans backend/.env.
docker compose --env-file backend/.env -f backend/compose.yaml up -d db
```

Configurer le processus .NET avec le même mot de passe (le fichier Compose `.env` n’est pas chargé automatiquement par .NET) :

```bash
export ConnectionStrings__Database='Host=127.0.0.1;Port=54329;Database=manga_management;Username=manga_dev;Password=<mot-de-passe-local>;SSL Mode=Disable'
export DOTNET_ENVIRONMENT=Development
export ASPNETCORE_ENVIRONMENT=Development
dotnet restore backend/MangaManagement.sln --locked-mode
dotnet run --project backend/src/Api --no-launch-profile -- --migrate
dotnet run --project backend/src/Api --no-launch-profile --urls http://127.0.0.1:5080
```

`--migrate` applique les ressources SQL embarquées dans une transaction, sous verrou de migration PostgreSQL. Un checksum interdit la modification silencieuse d’une migration déjà appliquée ; ajouter une nouvelle version. Le processus normal n’applique jamais les migrations et `/health/ready` retourne 503 avant migration. Aucun effacement automatique ni migration descendante destructive. Pour arrêter la base sans effacer ses données : `docker compose --env-file backend/.env -f backend/compose.yaml stop db`.

La base de développement n’écoute que sur loopback. Le compte propriétaire utilisé par Compose sert au développement et aux migrations ; avant exposition, fournir des comptes distincts et limités pour runtime/migrations/backups. Le plafond de conteneur ne constitue pas une mesure du budget total de production de 1 Go.

## Parcours livré

- `GET /health/live` et `/health/ready` : processus et base migrée.
- `GET /v1/capabilities` : capacités réelles, avec `sync_enabled=true`.
- `POST /v1/auth/register`, puis `/login` : e-mail/mot de passe, appareil fourni par le client ; plateforme WINDOWS ou ANDROID. Réponse d’inscription 202 identique si l’adresse existe déjà ; aucun changement du mot de passe existant.
- `/email/confirmation-request`, `/email/confirm`, `/password/reset-request`, `/password/reset` : codes de confirmation et récupération à six chiffres, dix minutes, cinq essais ; boîte locale, SMTP/Mailpit ou API Resend ; connexion manuelle après preuve, toutes les anciennes sessions révoquées. Voir le [guide e-mail local](../gestionnaire-mangas-docs/docs/EMAIL_ACCOUNTS.md) pour configurer le transport et tester sans clé réelle.
- `/refresh` : rotation des deux jetons ; accès 15 minutes, refresh 30 jours glissants, session 90 jours maximum. Sérialiser les renouvellements côté client : réutiliser un refresh consommé révoque toute sa session, y compris lors de deux appels concurrents. Si une réponse de refresh est perdue, une reconnexion peut être nécessaire.
- `/logout` : session courante révoquée immédiatement.
- `/me`, `/devices` et `DELETE /devices/{id}` : données du compte authentifié uniquement ; appareils paginés par 50, révocation des sessions associées. Une reconnexion explicite peut réactiver l’appareil. Un seul compte/appareil peut avoir une session active à la fois ; le même identifiant d’appareil dans deux comptes ne partage aucune session.

Les jetons d’application sont opaques, aléatoires (256 bits) ; seuls leurs SHA-256 sont stockés. Le mot de passe utilise PasswordHasher d’ASP.NET Core Identity. Cinq échecs verrouillent l’authentification par mot de passe 15 minutes. Limite HTTP : vingt requêtes de preuve/inscription par dix minutes/IP/instance, autres routes 60 appels API/minute/IP/instance, corps 128 Kio, aucune confiance accordée à un en-tête client de propriétaire/IP. Les erreurs ont une enveloppe `error` et un `request_id`, sans SQL ni secret.

Contrat exact : [OpenAPI](../contracts/openapi.json) et [push v1](../contracts/sync-push-v1.schema.json). Push/pull, instantanés et historique sont maintenant livrés côté serveur. Les dates de modification déterminent les champs gagnants, jamais la réception ; à égalité stricte, séquence du même appareil puis UUID stable entre appareils. Les dates absentes, avant 1970 ou supérieures à maintenant + 10 minutes sont refusées sans réécriture. Les opérations rejetées sont acquittées durablement et doivent être corrigées par une nouvelle opération ; un trou de séquence reste à retransmettre. Historique limité aux 1 000 dernières opérations valides du compte, sans purger reçus, feed ni tombstones. Le feed n’est pas encore compacté automatiquement.

Le bootstrap crée un instantané en base, stable à révision R, paginé et valable une heure, puis le client récupère les changements > R. Trois instantanés vivants maximum par compte. Les curseurs de feed sont opaques et liés au propriétaire ; leur contenu n’est pas une autorisation et toutes les requêtes restent filtrées par session. Le journal SQLite doit être adapté avant envoi.

## Connexion Google

Configurer `Identity__GoogleClientIds__0` (puis `__1`, etc.) avec les audiences OAuth autorisées. Sans configuration, Google est désactivé et retourne 503. Aucun secret Google fictif n’est fourni.

1. `POST /v1/auth/google/challenge` donne `challenge_id`, `nonce`, expiration de cinq minutes.
2. Le futur client obtient un ID token Google via un parcours OIDC compatible, en y incluant ce nonce. Le parcours natif Windows/Android, les redirections et PKCE restent à intégrer ; aucun écran Flutter Google n’est livré.
3. `POST /v1/auth/google` reçoit le jeton, le challenge et l’appareil. La bibliothèque Google vérifie signature, émetteur, audience et expiration ; le service exige aussi un e-mail vérifié et le nonce à usage unique.
4. Le compte est identifié par `sub`. Une adresse déjà utilisée par un compte distinct retourne `ACCOUNT_LINK_REQUIRED` ; aucune fusion automatique d’identités. La liaison explicite reste à développer.

## Limites avant exposition

Le raccourci de connexion e-mail non vérifié et la boîte CLI restent réservés à Development. L’envoi est activable avec `Identity__EmailEnabled`, le mode avec `Identity__EmailDelivery` (`Smtp` ou `Resend`). File d’envoi transactionnelle protégée, reprise bornée et clés hors dépôt ; voir le [guide e-mail](../gestionnaire-mangas-docs/docs/EMAIL_ACCOUNTS.md). Le profil Docker `mail` lance Mailpit localement sans clé ni relais. SMTP sans TLS n’est autorisé que sur loopback en Development. Les essais sont entièrement locaux ; aucun fournisseur/domaine réel ni VPS déployé.

La migration 004 invalide les anciennes preuves de 43 caractères sans supprimer comptes, sessions ou bibliothèque. Le client attend maintenant six chiffres : mettre à jour client et serveur ensemble.

Hors Development : chaîne PostgreSQL et mot de passe requis, TLS PostgreSQL `SSL Mode=VerifyFull`, HTTPS requis sur les requêtes. La terminaison TLS et les proxies de confiance ne sont pas configurés ici. Pas de publication, provisioning Google, compte de production, sauvegarde restaurée, purge planifiée des sessions expirées ni mesure de charge/RAM. Les reçus de refresh consommés restent nécessaires jusqu’à expiration de la session ; ne pas les supprimer au titre de la limite d’historique de bibliothèque.

## Vérification

```bash
dotnet restore backend/MangaManagement.sln --locked-mode
dotnet build backend/MangaManagement.sln --no-restore
dotnet format backend/MangaManagement.sln --no-restore --verify-no-changes
bash backend/tests/run-integration.sh
```

Le script lance PostgreSQL et Mailpit jetables sur des ports loopback disponibles, avec un mot de passe PostgreSQL généré ; il supprime uniquement ses conteneurs/volumes à la fin. Les tests xUnit utilisent de vrais SQL et des requêtes HTTP via le serveur de test ASP.NET Core. L’image PostgreSQL est épinglée par digest ; `MANGA_TEST_POSTGRES_IMAGE` permet un autre digest explicitement choisi. Le script requiert Docker, .NET, curl et Python 3 ; pas de catalogue distant, credentials réels ni fichiers `.file/`.

La validation Google est remplacée uniquement dans le host de tests pour vérifier le provisioning, l’anti-rejeu et l’absence de liaison automatique. Le validateur Google réel est testé avec un jeton malformé et une configuration désactivée. La connexion avec un vrai compte Google n’est pas testée. Avec `MANGA_TEST_FLUTTER=1`, les parcours Flutter HTTP de sync/restauration et e-mail local sont exécutés. La recette native Windows/Android est documentée séparément. Le parcours SMTP/Mailpit avec Kestrel réel est toujours exécuté ; l’API fournisseur est simulée.

Références : [Npgsql, datasource et transactions](https://www.npgsql.org/doc/basic-usage.html), [PasswordHasher ASP.NET Core](https://learn.microsoft.com/en-us/dotnet/api/microsoft.aspnetcore.identity.passwordhasher-1?view=aspnetcore-9.0), [vérification Google côté serveur](https://developers.google.com/identity/sign-in/web/backend-auth).
