# Connexion et synchronisation du client MVP

Le client Windows/Android conserve son parcours local existant. Le bouton compte permet l’inscription/connexion e-mail au serveur configuré ; la confirmation d’adresse et la récupération sont disponibles avec la [boîte locale Development](EMAIL_ACCOUNTS.md), tandis que l’envoi de production reste différé au choix du fournisseur et du domaine. La connexion Google native reste à intégrer ; aucun bouton fictif n’est affiché.

## Isolation et stockage

Chaque couple serveur/compte possède un fichier SQLite distinct, nommé par hash sans e-mail ni jeton. La liaison enregistrée dans ce fichier refuse un autre propriétaire ou serveur. La bibliothèque locale initiale reste séparée ; lors d’une première connexion, l’utilisateur peut explicitement la copier vers un espace de compte vide. La source et ses dates/opérations sont conservées, sans fusion par titre. Aucun transfert automatique entre comptes.

Les jetons sont conservés avec flutter_secure_storage 11.2.0, pas dans SQLite ni un fichier JSON en clair. Une erreur de stockage sécurisé empêche de considérer la connexion comme réussie ; il n’existe pas de fallback en clair. L’UI masque le compte pendant la déconnexion et revient à l’espace local. La révocation distante est tentée, mais une déconnexion hors ligne ne garantit pas sa réception serveur. Les bases de bibliothèque ne sont pas chiffrées par l’application.

## Journal et reprise

Migration SQLite v1 → v2 non destructive : données, identifiants, dates, payloads/hashes et résultats initiaux préservés. Le transport est dérivé dans une enveloppe versionnée et figé avant le premier envoi. Les anciens snapshots sont adaptés en comparant les résultats locaux précédents pour identifier les champs réellement modifiés. Les nouvelles saisies enregistrent ces champs directement. Un retry conserve UUID, séquence, date et enveloppe.

Bootstrap : instantané paginé, checkpoint de page persistant, puis delta. Une erreur intermédiaire reprend le même instantané tant qu’il est valide ; expiration relance le bootstrap en préservant les commandes locales. Projection reçue et checkpoint de feed sont atomiques ; les commandes locales non acquittées sont rejouées pour l’affichage. Un accusé ancien ne fait pas reculer une base serveur plus récente.

Push par lots de 50, maximum 20 lots par cycle. Les changements restants continuent au cycle suivant. Accusés APPLIED/IGNORED_OLDER/REJECTED durables ; RETRY_LATER reste à retransmettre. Les rejets ne sont pas effacés et sont signalés ; une nouvelle édition explicite peut réparer une création rejetée. Une suppression rejetée restaure la projection serveur connue. Le journal acquitté est conservé à ce stade ; sa rétention n’est pas confondue avec les 1 000 événements de l’historique serveur.

Synchronisation après saisie, au retour au premier plan, par bouton et toutes les 30 secondes tant que l’application est ouverte. Retry exponentiel borné avec jitter et respect de Retry-After ; pas de promesse d’exécution lorsque l’OS a arrêté le processus. Refresh sérialisé, jetons renouvelés persistés avant réessai ; une déconnexion concurrente ne peut pas rétablir les anciennes credentials.

## Interface

Recherche et édition locales restent utilisables hors ligne. L’état distingue en attente, synchronisé, serveur indisponible, session expirée et modifications refusées. Le menu d’une lecture donne l’historique paginé ; Réutiliser crée une nouvelle modification datée. Suppression locale conservée comme commande et tombstone côté serveur ; la restauration distante est disponible dans l’API mais l’écran de corbeille reste à prévoir.

## Lancement et vérifications

Préparer le serveur selon [backend/README.md](../../backend/README.md), puis par exemple en développement local :

```bash
cd apps/client
flutter run -d windows --dart-define=MANGA_API_URL=http://127.0.0.1:5080
```

Pour l’émulateur Android : `http://10.0.2.2:5080`. Pour un téléphone physique, configurer un accès HTTPS au serveur ou un forwarding local de développement approprié ; aucun changement réseau/USB n’est effectué automatiquement. HTTP est accepté seulement pour loopback/emulateur en debug, jamais pour un serveur distant ou en release. Redirections HTTP désactivées ; pas de transmission de jetons à une autre origine. Permission INTERNET et stockage sécurisé natif intégrés, Auto Backup Android désactivé selon la configuration du plugin. Aucun vrai secret dans les exemples.

Tests : 21 tests Flutter locaux (SQLite réel, migration, rollback page/checkpoint, accusés, isolation, copie locale, refresh concurrent, erreur du coffre et logout). Test connecté explicite :

```bash
MANGA_TEST_FLUTTER=1 bash backend/tests/run-integration.sh
```

Ce test utilise deux clients Flutter avec fichiers SQLite distincts, de vrais HTTP/Kestrel/PostgreSQL, un coffre mémoire synthétique et une perte de réponse après commit. Il vérifie correction descendante, arrivée inversée des dates, retry sans doublon, réouverture et isolation d’un autre compte. Il ne remplace pas une recette UI PC/téléphone ni un test du coffre natif. Les résultats de builds sont dans TASKS.

Références des dépendances : [HTTP Dart](https://pub.dev/packages/http), [stockage sécurisé et configuration Android](https://pub.dev/packages/flutter_secure_storage).

La [recette sur téléphone Android physique](ANDROID_RECIPE.md) exerce maintenant le coffre natif, la correction hors ligne et la convergence avec un pair HTTP. La recette simultanée de deux applications natives Windows/Android reste distincte.
