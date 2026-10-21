# Sauvegarde privée et restauration v1

Dans **Importer / exporter**, choisir **Sauvegarder en JSON**. Pour restaurer, ouvrir le fichier `.manga-backup.json` avec **Choisir des fichiers**, lire l’aperçu puis confirmer. Une sauvegarde se restaure seule, sans autre fichier dans la sélection.

## Données conservées

L’export prend un instantané SQLite en une transaction de lecture. Il contient les lectures actives, leurs UUID, titres, types, statuts, chapitres exacts (inconnu distinct de zéro), dates conservées comme provenance, ainsi que les associations explicites de sources. Plusieurs identifiants d’un même fournisseur pour une fiche sont préservés. Les journaux d’import normalisés sont archivés et restent présents dans les sauvegardes suivantes, dédupliqués par hash de contenu.

La sauvegarde porte sur l’espace ouvert. Elle indique son origine locale ou compte/serveur et n’exporte aucun autre espace de l’appareil. Elle ne contient ni jetons, mots de passe, sessions, séquences d’appareil, accusés, curseurs ou file d’envoi. Le fichier JSON contient des données privées en clair ; son emplacement est choisi via le sélecteur natif. Il ne s’agit ni d’un chiffrement ni d’une sauvegarde PostgreSQL.

Les suppressions, l’historique distant des opérations et les futurs objets notes/listes/catalogue ne font pas partie de cette version. Un appareil dont certaines données n’ont pas été téléchargées ne peut pas les sauvegarder. Le journal source archivé n’est pas réinséré comme une ancienne tâche à reprendre : il sert de provenance, sans relancer des opérations passées.

## Intégrité et bornes

Le format et son manifeste sont versionnés ; contrat dans [private-backup-v1.schema.json](../../contracts/private-backup-v1.schema.json). Un seul objet JSON contient trois chaînes JSONL nommées `library.jsonl`, `sources.jsonl`, `imports.jsonl`. Ces noms ne sont jamais extraits sur disque. Le manifeste décrit la date UTC, le périmètre et, par composant, son nombre de lignes, sa taille UTF-8 et son SHA-256.

Le client vérifie le format, toutes les tailles/hashes/compteurs, les types/champs/UUID et les associations vers des entrées existantes dans le fichier avant de créer une prévisualisation persistée. Les types futurs (dont anime), les identifiants dupliqués et les versions inconnues sont refusés. Un checksum détecte une altération ; il n’authentifie pas la personne ayant produit le fichier. Le contenu reste une donnée non exécutable.

Bornes : 20 Mio pour le fichier entier, 20 000 lectures actives, 140 000 associations et 100 000 lignes de provenance. Si une borne est dépassée, l’export refuse la sauvegarde au lieu de tronquer des lignes. Les fichiers incomplets/altérés sont refusés au retour. Aucun engagement de résistance à une panne électrique pendant l’enregistrement du fichier externe n’est déduit des transactions SQLite.

## Restauration et synchronisation

Les fiches absentes sont proposées comme nouvelles. Les fiches existantes restent décochées et conservées. Cocher une fiche de sauvegarde restaure **ses champs complets**, y compris un chapitre inconnu, contrairement au CSV générique dont un chapitre vide conserve l’existant. Ce comportement est affiché dans l’aperçu. Des références contradictoires, une fiche supprimée ou une révision changée depuis l’aperçu entraînent une revue, sans écrasement. Aucun rapprochement par titre ni résurrection implicite.

La confirmation produit de nouvelles modifications datées ; les dates d’origine restent consultables dans la provenance et ne sont pas réutilisées comme dates d’envoi ou de modification courante. Une baisse choisie reste permise. Projection, références, séquence courante, outbox et marqueurs sont validés par lots de 100 dans une transaction. Une erreur de stockage annule le lot ; arrêt/reprise et redémarrage conservent les lots déjà validés. Les anciens IDs d’opération et séquences ne sont jamais réutilisés.

L’origine du fichier ne change jamais le compte lié à la base cible. L’aperçu distingue une origine locale, le compte courant ou un autre compte/espace ; le choix d’import ne donne aucun accès au compte source. Sur un nouveau poste destiné à un compte existant, se connecter et synchroniser avant l’aperçu permet de présenter les données déjà présentes sur le serveur. Si elles apparaissent après l’aperçu ou lors de la synchronisation, elles restent protégées et peuvent demander une nouvelle sélection explicite ; la restauration n’est pas un remplacement forcé du serveur.

Migration locale v3 → v4 additive/transactionnelle : provenance restaurée privée, sans modification de la projection ou des commandes existantes. Une ancienne application refuse la version future ; aucun downgrade destructeur n’est proposé.

## Vérifications de cet incrément

Tests SQLite réels : UUID/Unicode/décimales/inconnu/zéro, alias multiples, isolation de l’export, absence des credentials/anciennes séquences, nouveau compte jamais réassigné, choix explicite, fichier altéré, schéma invalide même avec hash recalculé, migration, fiche supprimée/périmée, rollback complet d’un lot et provenance sans rejeu des jobs. Test d’interface de reprise sur une fenêtre de téléphone ; il ne remplace pas le sélecteur natif sur appareil.

Fixture synthétique déterministe de 10 000 fiches, sans données privées : sauvegarde d’environ 1,86 Mo, restauration en 100 lots interrompue puis reprise sur la même base rouverte ; aucune ligne perdue. Mesure isolée WSL : export 1 022 ms, export + staging + restauration 9 980 ms, RSS observé après traitement 232 648 704 octets. Ce n’est ni le pic mémoire, ni un p95, ni une mesure de téléphone ou du budget serveur. Les temps varient sous les compilations/tests concurrents.

Test réel HTTP/Kestrel/PostgreSQL à deux SQLite : une sauvegarde à 20, une édition ultérieure à 12 puis une restauration explicitement choisie donnent 20 sur les deux clients. Les 30 tests serveur passent. Les résultats finaux Windows/Android et le nombre de tests figurent dans TASKS.

Validation finale : analyse sans problème et 46 tests Flutter réussis sous WSL puis Windows natif, dont le test de prévisualisation conservée après réouverture. Fixture JSON v1 synthétique validée par le JSON Schema et par le décodeur Dart. Dernier APK debug compilé en 32,7 s ; build Windows final en 23,8 s dans la copie temporaire déjà préparée (premier passage 92,3 s), fenêtre répondante et fermeture normale code 0. Avertissements MSB8029 liés au dossier TEMP, sans erreur ATL. Le sélecteur natif et l’enregistrement/restauration d’un fichier sur téléphone réel restent à exercer ; aucun compte de production ou CI distante n’a été utilisé.

## Complément de recette native — 21 octobre 2026

La [recette Android](ANDROID_RECIPE.md) vérifie désormais les dialogues DocumentsUI d’enregistrement/réouverture et la restauration explicitement choisie sur Galaxy Note9 : archive à 80, fiche actuelle à 20, case cochée puis confirmation → 80, valeur durable après redémarrage et une seule fiche à 80 côté serveur. APK final installé sans effacement ; bibliothèque locale initiale préservée et ressources synthétiques retirées. Cette observation remplace la limite historique de sélecteur Android non exercé pour ce parcours ; elle ne couvre pas les autres appareils ni une sauvegarde PostgreSQL complète.
