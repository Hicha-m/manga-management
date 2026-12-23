# Registre des décisions

Une ADR est un choix daté avec contexte et conséquences. **Accepté — besoin utilisateur** ne veut pas dire que toutes les modalités d'implémentation sont validées. **Proposé** reste révisable. Ne pas renuméroter/supprimer un ancien choix ; le superseder si nécessaire.

## ADR-001 — Windows et Android, offline-first

Statut : accepté — besoin utilisateur. Même compte PC/téléphone, consultation et éditions locales. Conséquence : SQLite, outbox durable, conflits et migrations locales à traiter comme fonctions centrales. Une simple application connectée sans stockage local ne satisfait pas le besoin.

## ADR-002 — Stack Flutter / ASP.NET Core / PostgreSQL

Date : 20 octobre 2026.

Statut : accepté — validation utilisateur dans cette conversation (« je confirme »), en réponse à la proposition Flutter Windows/Android, SQLite locale, API ASP.NET Core et PostgreSQL serveur.

Choix : Flutter/Dart pour le client, SQLite pour la persistance locale, ASP.NET Core/C# pour l’API et PostgreSQL pour la base serveur. Flutter partage l’UI et la logique entre Windows et Android ; SQLite permet la bibliothèque hors ligne.

Conséquences : versions exactes, accès SQL et gestion d’état restent à sélectionner et à vérifier ; le budget production de 1 Go reste à mesurer. Cette validation ne tranche pas le langage ni la distribution du worker (Q15), l’authentification ou les règles de concurrence.

Suivi : BAS-001 puis BAS-002 ; premier incrément local : ajout → progression 30 → correction 20 → redémarrage → progression 20. Aucun code applicatif ni build n’est encore livré.

## ADR-003 — Monolithe modulaire et queue PostgreSQL

Statut : proposé. Contrainte totale 1 Go RAM/4 vCPU, peu de processus initiaux. Une API, DB et ordonnanceur léger ; traitements lourds worker. Redis/broker/recherche distribuée ajoutés seulement si mesure en démontre le besoin. Coût : requêtes/indices de queue et contention à surveiller.

## ADR-004 — Œuvre canonique et identités externes séparées

Statut : retenu comme principe de conception. Plusieurs catalogues décrivent la même œuvre ; titres ne sont pas des IDs. Conséquence : SourceWork, titres alternatifs, décisions de matching et redirections ; correction possible sans détruire les données personnelles.

## ADR-005 — Type unique R1

Statut : accepté — règle utilisateur. Exactement un type manga/manhwa/manhua/autre ; genres et tags multiples séparés. Conséquence : mapping source versionné et conflits de type conservés avant choix canonique.

## ADR-006 — MAX initial, puis dernière modification R2

Statut : accepté — règle utilisateur. Une correction descendante doit survivre. Conséquence : groupe d'initialisation distinct, journal de progression, anti-écho trackers. Dernière modification gagnante en concurrence confirmée le 20 octobre 2026 ; voir ADR-020 pour l’historique et les modalités proposées. Q10 : MAX unique par entrée et sources ultérieures selon date de modification confirmés ; modalités de clôture du groupe à spécifier.

## ADR-007 — Révisions strictes et ambiguïtés temporelles

Statut : proposé. Révision commit-ordered par utilisateur pour change feed ; causalité avant timestamp non fiable. Concurrence indécidable : ancienne proposition de résolution manuelle supersédée pour la progression par ADR-020 ; arbitrage automatique et historique borné. Conséquence : pas de promesse d'ordre réel entre deux appareils offline ; pas de feed fondé seulement sur timestamp ou séquence SQL pré-commit.

## ADR-008 — Conservation RAW et transformations R3

Statut : accepté — demande de traçabilité utilisateur ; modalités proposées. RAW utile immuable, outputs et manifests versionnés. Hashs de champ évitent de recalculer une description si seul score a changé. Conséquence : stockage historique à mesurer ; exceptions de confidentialité, conditions source et rétention explicitement gérées.

## ADR-009 — Worker = capacité de calcul abstraite

Statut : accepté — demande utilisateur. PC Windows actuel, VM/conteneur/VPS possibles. Serveur distribue jobs ; worker autonome après config initiale, arrêté/redémarré à volonté. Conséquence : HTTP scoped, leases/fencing, inputs/outputs versionnés ; pas de liaison DB directe.

## ADR-010 — Idempotence de publication distincte du déterminisme

Statut : proposé pour corriger une ambiguïté de conception. Clé de calcul déduplique job, soumission stable déduplique écriture ; essais non déterministes distincts archivés. Conséquence : un run unique par attempt, un résultat accepté par job ; seed/config n'effacent pas les tentatives.

## ADR-011 — Catalogue progressif et refresh ciblé

Statut : accepté — besoin et contrainte de ressources. Enrichissement par activité/batches, stale-while-revalidate ; refresh manuel prioritaire. Conséquence : last_checked distinct last_changed, jobs dédupliqués, quota respecté. Pas d'aspiration exhaustive par défaut.

## ADR-012 — Images par références et cache

Statut : référence/métadonnées retenues ; conservation permanente ouverte. Fichiers de covers dominent le stockage ; URL, langue, volume et provenance gardés. Conséquence : image cassée possible, cache borné et fallback. Hash image seulement si contenu réellement récupéré, jamais hash d'URL présenté comme intégrité du fichier.

## ADR-013 — Notes privées libres

Statut : accepté — vision future utilisateur. Note globale évolutive et notes spécifiques facultatives ; pas de commentaires sociaux ni obligation par chapitre. Conséquence : user_note, versions, frontière spoilers explicite ; la date de rédaction ne prouve pas le périmètre du contenu.

## ADR-014 — Listes ordonnées et tiers personnalisables

Statut : accepté — vision future utilisateur. Ordre des tiers et items ; labels libres ; classement partiel ; Top100/contextes multiples. Modèle liste/tier/item proposé. Conséquence : signal ordinal contextualisé, absence d'évaluation inconnue, pas conversion automatique en note /10.

## ADR-015 — IA différée et expérimentations mesurées

Statut : accepté — vision future, technique proposée. Baselines simples puis embeddings/LLM seulement si utiles ; snapshots, versions, outputs et metrics. Conséquence : aucun modèle imposé sur le serveur 1 Go ; qualité/provenance construite dès le catalogue.

## ADR-016 — Anti-spoiler conservateur

Statut : proposé. Filtrer avant retrieval ; contenu sans frontière fiable exclu du mode strict. Notes globales et synopsis sources peuvent spoiler. Conséquence : moins de contexte mais promesse honnête ; absence de garantie absolue sur connaissance interne du LLM.

## ADR-017 — Export et restauration avant exposition

Statut : proposé comme critère de livraison. Export privé distinct d'une sauvegarde serveur ; restore réel testé. Conséquence : backup externalisé, clés récupérables et suppression/rétention documentées.

## ADR-018 — Capacités et conditions par fournisseur

Statut : proposé. Catalogues et trackers différents, quotas variables ; activation après vérification de docs/droits. Conséquence : adaptateur peut être read-only ; pas d'endpoint supposé ou d'aspiration massive non validée. Les références et limites de consultation sont dans SOURCES.

## Modèle pour une nouvelle ADR

```text
ID — Titre
Date :
Statut : proposé / accepté / supersédé
Contexte et besoin :
Choix :
Options réellement examinées :
Raisons et preuves :
Conséquences et limites :
Validation ou décision par :
Liens tâches/tests :
```

## ADR-019 — Premier incrément de bibliothèque SQLite

Date : 20 octobre 2026. Statut : choix d’implémentation par l’agent dans le cadre du premier parcours autorisé, révisable ; aucune validation utilisateur spécifique de bibliothèque ou de précision n’est prétendue.

Choix : package `sqlite3` 3.7.1 (MIT), SQL explicite et repository typé, sans ORM ni génération de modèles. Le SDK Flutter 3.47.7 / Dart 3.13.5 permet les native assets du package sur Android et Windows. `path_provider` 2.1.5 et `path` 1.9.1 (BSD) déterminent un fichier dans le dossier privé de support de l’application ; `uuid` 4.5.2 (MIT) et `crypto` 3.0.7 (BSD) fournissent IDs et SHA-256. Versions directes épinglées, dépendances transitives consignées dans le lockfile. Les licences principales ont été lues dans les packages téléchargés ; les notices transitives restent à inclure lors du packaging.

Le repository ouvre et ferme SQLite dans un isolate de travail pour chaque opération, sans connexion native partagée avec l’UI. Pagination par position locale d’insertion décroissante (50 entrées, maximum 100 par appel), une seule page affichée à la fois. Cette stratégie simple pourra évoluer vers un isolate persistant après mesure.

Une installation possède un profil local et un appareil UUID stables. C’est un espace local de développement de la bibliothèque, pas un compte serveur ni une décision définitive sur le parcours sans compte (Q25). Les entrées restent provisoires et privées ; le type saisi ne crée aucune œuvre canonique. Pas de fusion par titre.

Q06 : le premier schéma représente les chapitres de 0 à 999999999,999 en millièmes entiers exacts, affichés/sérialisés en décimal canonique ; NULL est inconnu, 0 est zéro explicite. Les labels spéciaux et numérotations multiples sont différés, pas transformés en nombres fictifs. Q11 : les cinq statuts proposés sont utilisés pour cet incrément. Q04 : UI avec StatefulWidget et état local ; aucune bibliothèque d’état supplémentaire. Ces choix techniques ne tranchent ni les contrats fournisseurs ni le moteur de convergence.

Écriture atomique : projection, révision locale, opération versionnée, hash et séquence appareil dans une transaction SQLite `BEGIN IMMEDIATE`, WAL et `synchronous=FULL`. Un même operation_id/payload renvoie le résultat initial ; un payload différent est refusé. Une révision locale dépassée est refusée. Toute baisse de progression ordinaire est acceptée ; aucun MAX n’est appliqué à la saisie manuelle. La migration initiale utilise `user_version=1` ; une base plus récente est refusée sans effacement.

Limite : l’outbox contient un journal local versionné de snapshots CREATE_ENTRY/UPDATE_ENTRY, pas encore le contrat réseau de `/sync/push`. Une adaptation et des migrations seront requises avant activation de la sync. Aucun compte, jeton, appel réseau, mapping canonique, suppression, import ou traitement de conflits inter-appareils n’est ajouté. Les données ne sont ni synchronisées ni sauvegardées à distance.

Validation : voir `docs/LOCAL_LIBRARY.md` et preuves datées dans TASKS.

## ADR-020 — Dernière modification gagnante et historique borné

Date : 20 octobre 2026.

Statut : besoin utilisateur confirmé dans cette conversation : « c’est la dernière modification qui l’emporte » et historique de toutes les modifications avec une limite, par exemple 1 000 ou davantage selon le poids. Cette décision remplace la proposition de choix manuel obligatoire en concurrence de progression. Elle ne clôt ni l’authentification ni les conflits futurs de notes/listes.

Choix : après initialisation, dernière modification gagnante, y compris une baisse ; garder un historique privé borné permettant de retrouver les valeurs précédentes et de les reprendre par une nouvelle opération. MAX reste réservé à l’initialisation.

Modalités proposées par l’agent, révisables : la proposition initiale de recours à l’ordre de réception est retirée à la suite de la précision utilisateur. La date de modification détermine le gagnant, jamais la date d’envoi ou de réception. Dates absentes, égales ou incohérentes : politique restant à définir, sans substitution par la réception. Proposition de rétention : 1 000 opérations par compte, toutes entrées confondues, limite configurable, consultation paginée. La fiabilité temporelle et les limites de taille doivent être spécifiées et testées. La limite d’historique ne purge jamais l’outbox en attente ni les garanties d’idempotence et de reprise. Voir SYNC.

Limites : pas de preuve de chronologie réelle entre appareils déconnectés à horloges décalées ; poids réel non mesuré. Aucun changement applicatif ni test de sync livré par cette décision documentaire. SYN-001 reste en cours pour les dates ambiguës et les modalités techniques de clôture du groupe initial ; le principe MAX unique de Q10 est confirmé.

## ADR-021 — Connexion par e-mail/mot de passe et Google

Date : 20 octobre 2026. Statut : accepté — réponse utilisateur « les deux » aux deux méthodes proposées.

Choix : proposer e-mail + mot de passe et connexion Google sur Windows/Android. Q05 est tranchée pour les méthodes ; validation e-mail, récupération, liaison/déliaison des identités et configuration Google restent à définir avant implémentation. Ne pas présumer qu’une adresse identique autorise une fusion automatique de comptes. Aucun parcours, credential Google ou test d’authentification livré par cette décision. Suivi : SYN-002.

## ADR-022 — Initialisation unique et modifications manuelles

Date : 20 octobre 2026. Statut : accepté — confirmation utilisateur « oui et on pourra aussi faire des manuels aussi ».

Choix : MAX des progressions comparables une seule fois lors de l’initialisation de chaque entrée. Une source connectée ultérieurement n’ouvre pas de nouvelle initialisation pour une entrée existante : sa date de modification est comparée selon ADR-020. Les nouvelles entrées peuvent recevoir leur propre initialisation. L’ajout manuel et les corrections manuelles restent disponibles, même à la baisse et hors ligne ; chaque correction est une nouvelle modification datée, conservée dans l’historique borné. Reprendre une valeur historique crée également une nouvelle modification. Aucun privilège permanent de la source manuelle face à une modification ultérieure.

Une correction pendant l’initialisation est conservée séparément puis rejouée après le baseline, comme prévu dans SYNC. Clôture technique du groupe et dates ambiguës restent à spécifier. L’ajout et la correction locaux existent ; import, sync et historique consultable restent à implémenter.

## ADR-023 — Import d’une base sans date de modification

Date : 20 octobre 2026. Statut : accepté — confirmation utilisateur de conserver l’existant et de permettre l’application manuelle des valeurs importées sans date, notamment lors d’un import d’une autre base.

Premier import : initialiser les nouvelles entrées avec MAX des progressions comparables du groupe, sans inventer de date historique. Import ultérieur : conserver les valeurs des entrées existantes ; présenter les différences et laisser l’utilisateur choisir les valeurs à appliquer. Une application explicitement confirmée devient une nouvelle modification datée au moment du choix, avec provenance de l’import, date source absente et trace dans l’historique borné. La date d’import ne devient jamais la date de modification historique de la source. Les nouvelles entrées restent ajoutables selon le mode d’import. Aucun écrasement automatique ni nouveau MAX pour les entrées déjà initialisées.

L’utilisateur pourra fournir ses formats réels. Leur prise en charge sera définie après inspection du schéma, mapping et fixtures synthétiques représentatives ; aucun format supplémentaire ni parser n’est annoncé livré. Dates égales ou incohérentes restent à spécifier séparément. Suivi : IMP-001/002 et SYN-001.

## ADR-024 — Extension du projet au suivi des animes

Date : 20 octobre 2026. Statut : accepté comme fonctionnalité future, hors MVP — réponse utilisateur « oui pour étendre », puis précision explicite « pas pour maintenant […] d’abord on concentre sur le mvp ». Le calendrier immédiat de la première rédaction est corrigé : aucun développement anime pendant le MVP.

Besoin : suivre les animes en plus des mangas/manhwa/manhua sur Windows/Android. Import MAL anime, progression en épisodes et édition manuelle avec les mêmes garanties hors ligne et règles de synchronisation. Anime et manga adapté restent des œuvres distinctes ; aucun rapprochement automatique fondé sur le seul titre ni conversion épisodes/chapitres.

Choix techniques proposés : ajouter ANIME au type unique, porter explicitement l’unité de progression dans les contrats et conserver séparément les formats source et les volumes. Migration, représentation des saisons/spéciaux, statuts internes et version des contrats restent à concevoir et vérifier. Aucune lecture vidéo, diffusion ou récupération d’épisodes n’est demandée par cette extension de suivi.

Livraison actuelle : décision future et backlog différé uniquement. Priorité au MVP manga/manhwa/manhua : aucune migration ni aucun contrat anime requis maintenant, aucune tâche ANI bloquante. SQLite, UI, importeurs et API ne prennent pas encore en charge les animes. Voir ANI-001 à ANI-004 ; ne pas requalifier les tests manga existants en preuves anime.

## ADR-025 — Premier socle d’identité PostgreSQL du MVP

Date : 20 octobre 2026. Statut : choix d’implémentation par l’agent dans le cadre de la demande utilisateur de réaliser la prochaine étape ; aucune validation utilisateur spécifique des bibliothèques ou durées n’est prétendue.

Choix : conserver .NET 9.0.122 ; Npgsql 9.0.5 avec SQL explicite, pool borné à 10 connexions et migrations embarquées versionnées/checksummées, sans ORM ni nouveau service. PostgreSQL 16 de développement/test épinglé par digest. PasswordHasher fourni par ASP.NET Core pour les mots de passe ; jetons d’application opaques 256 bits stockés seulement hashés, accès 15 minutes, refresh 30 jours glissants, session 90 jours maximum. Rotation sous verrou de session ; toute réutilisation d’un refresh consommé révoque la session. En cas de réponse perdue, le client peut devoir se reconnecter. Un appareil nouvellement reconnecté révoque sa précédente session pour ce compte.

Google : Google.Apis.Auth 1.77.0 vérifie signature/issuer/audience/expiration ; le service ajoute e-mail vérifié et nonce serveur à usage unique de cinq minutes. Pas de fusion d’identités par e-mail. Configuration OAuth réelle et parcours Flutter restent à fournir/intégrer. Les tests utilisent une identité synthétique uniquement au niveau du vérificateur injecté dans le host de test ; aucun bypass de validation configurable en production.

La confirmation/récupération e-mail n’étant pas livrée, inscription et login d’un e-mail non vérifié sont réservés à Development ; cette option fait échouer le démarrage hors Development. Aucun message externe envoyé, aucun déploiement. Startup valide les credentials et TLS PostgreSQL en production ; requêtes HTTPS exigées. Compte SQL de développement/migration distinct du futur runtime limité.

Contrats : OpenAPI de la tranche réellement livrée, schéma JSON SET_PROGRESS et fixture synthétique. Push/pull et client Flutter non raccordés ; les questions de dates ambiguës ne sont pas tranchées artificiellement. Les animes restent différés après le MVP. Validation et limites consignées dans TASKS et backend/README.md.

## ADR-026 — Convergence serveur MVP par champ et instantanés

Date : 21 octobre 2026. Choix d’implémentation de l’agent sous l’autorisation de poursuivre le MVP. Date de modification par champ gagnante ; à égalité stricte, séquence du même appareil puis ordre stable des UUID d’opération entre appareils. Aucun recours à l’heure de réception. Dates absentes/antérieures à 1970/en avance de plus de dix minutes : rejet visible, aucune correction silencieuse. Ces détails techniques restent révisables après recette.

Projection, horloges par champ, résultat idempotent, événement et historique dans une transaction sérialisée par compte. Séquences contiguës par appareil, reçus préservés ; un rejet de contenu consomme une séquence avec reçu durable, un trou reste RETRY_LATER. Création manuelle initialisée immédiatement ; imports MAX distincts. Suppressions par tombstone, restauration explicite avec révision courante. Historique des 1 000 dernières opérations valides, candidates perdantes incluses, sans purge du feed/reçus.

Bootstrap par copie SQL d’un instantané privé stable à R, pages de 200 puis pull > R ; expiration une heure, trois actifs maximum par compte. Pas de compaction du feed pour ce premier incrément. Trente tests PostgreSQL passent dont une fixture de 1 004 updates avec purge d’historique ; ce temps de test n’est pas un benchmark de production.

## ADR-027 — Raccordement Flutter et isolation des comptes

Date : 21 octobre 2026. Détails d’implémentation agent dans la poursuite autorisée du MVP : HTTP 1.6.0, flutter_secure_storage 11.2.0, une base par couple compte/serveur, liaison vérifiée, migration v1 → v2 préservant le journal. L’espace local existant reste séparé ; copie initiale uniquement après choix explicite et vers un espace vide. Aucune préférence utilisateur nouvelle sur le guest n’est inventée.

Transport figé avant envoi, date originale conservée, accusés et feed atomiques, projection serveur + replay des commandes non acquittées. Instantané reprenable, retry borné et refresh sérialisé avec stockage sécurisé avant réessai. Déconnexion concurrente protégée. HTTPS distant obligatoire ; HTTP debug limité au loopback/émulateur ; pas de redirections de credentials. Le détail est dans CLIENT_SYNC. Google natif, confirmation e-mail et corbeille UI restent à livrer.

## ADR-028 — Imports privés locaux et confirmation explicite

Date : 21 octobre 2026. Choix d’implémentation agent dans la poursuite autorisée du MVP. Parsers CSV 8.0.0, XML 7.1.0 et sélecteur natif file_picker 13.1.0 ; limites de 20 Mio/20 000 lignes, calcul hors UI et lots SQLite de 100. Pas d’endpoint fournisseur inventé, pas de titre AniList fabriqué ou de mapping numérique Comick présumé.

Prévisualisation et normalisation versionnées ; MAX sur nouvelles identités comparables d’une sélection seulement. Les valeurs sources normalisées restent immuables, baseline séparé. Entrées existantes conservées sauf sélection explicite, puis modification datée à la confirmation ; aucune utilisation de la date d’envoi/import comme date source. Révision locale vérifiée avant application, outbox et marqueur de ligne atomiques, reprise à opérations stables. Association par références ou choix humain, jamais par titre seul.

Journal privé local et hash source, sans archivage intégral des fichiers ni synchronisation des associations à ce stade. Les UUID d’entrée dérivés ne sont pas des œuvres canoniques. Le CSV réversible est un export de bibliothèque active, pas une sauvegarde complète. Voir CLIENT_IMPORTS pour les limites et preuves ; les détails techniques ne sont pas présentés comme une nouvelle décision de l’utilisateur.

## ADR-029 — Sauvegarde portable et restauration comme nouveaux choix

Date : 21 octobre 2026. Détails d’implémentation agent sous l’autorisation de poursuivre le MVP. JSON/JSONL versionné avec manifeste et SHA-256, sans dépendance d’archive supplémentaire ; maximum 20 Mio, 20 000 lectures, 140 000 références et 100 000 lignes de provenance. Instantané SQLite unique de l’espace ouvert ; données privées explicites seulement, aucun credential, curseur ou journal réseau copié.

Restauration via le pipeline d’import confirmé : anciennes dates en provenance, nouvelles opérations et séquences de l’appareil courant, valeurs existantes conservées sauf sélection. Une fiche de sauvegarde sélectionnée rétablit ses champs complets, y compris NULL ; le CSV sans chapitre reste conservateur. Alias de source multiples conservés ; suppressions/ambiguïtés/révisions périmées demandent une revue. Les jobs archivés restent des données et ne sont pas repris comme commandes. Migration SQLite v4 additive pour leur provenance.

Périmètre et exclusions explicites dans PRIVATE_BACKUP : bibliothèque active et provenance locale, sans restauration du serveur ni de son historique distant. Aucun choix utilisateur supplémentaire de rétention/chiffrement/hébergement n’est inventé.

## ADR-030 — Tolérance de recherche locale sans changement d’identité

Date : 21 octobre 2026. Choix d’implémentation agent pour poursuivre le MVP. Fonction de recherche v1 avec table latine explicite, ligatures, espaces et typographie ; titres originaux préservés, suffixes distinctifs conservés. SQLite appelle la fonction déterministe dans l’isolate du repository, sans migration, nouvel index ou dépendance. Requête bornée et wildcards échappés après normalisation.

Le parcours des titres locaux est mesuré sur 10 000 fiches ; il ne remplace pas le normalizer/index du futur catalogue. Ne jamais utiliser cette forme de recherche comme clé d’œuvre ou décision de fusion. Unicode NFC complet, titres alternatifs et translittération restent distincts. Voir TITLE_SEARCH pour le p95 observé, les tests et les limites.

## ADR-031 — Parcours e-mail local avant choix du fournisseur

Date : 21 octobre 2026. L’utilisateur reporte explicitement le choix du service d’envoi et du domaine et autorise le développement local. Choix d’implémentation agent : boîte de messages protégés via Data Protection et lecture CLI explicite, réservée à Development, sans endpoint de lecture ni envoi réseau. Mode désactivé par défaut ; transport externe futur à implémenter, aucune configuration de production inventée.

Confirmation et récupération par codes aléatoires hachés, expirants et à usage unique ; quotas génériques, mot de passe choisi à la confirmation et révocation atomique des sessions. Aucun ajout implicite de mot de passe à Google. L’UI attend la preuve puis propose une connexion manuelle. Détails, limites et procédure dans EMAIL_ACCOUNTS.md ; SYN-002 reste IN_PROGRESS pour le compte de production et Google natif.

## ADR-032 — Envoi configurable et recette Mailpit sans clé réelle

Date : 21 octobre 2026. Besoin confirmé : développement entièrement local, VPS en fin de projet, interrupteur d’envoi, test SMTP avec Mailpit et tests automatisés sans clé réelle. Codes à six chiffres, dix minutes et cinq essais, délai de renvoi, quotas adresse/IP, expiration et invalidation après usage.

Choix d’implémentation agent : `Identity__EmailEnabled` prioritaire sur le mode, SMTP via MailKit 4.17.0, API Resend comme premier adaptateur révisable (pas de fournisseur final imposé), file transactionnelle PostgreSQL protégée avec Data Protection et reprise bornée. Hash de code protégé avec contexte par preuve et clés serveur hors DB/dépôt, plutôt qu’un simple hash de six chiffres. LocalMailbox conservée en Development ; pas de relais Mailpit ni d’envoi externe dans les tests.

Migration 004 additive, anciennes preuves invalidées ; clients et serveur mis à jour ensemble. SMTP au moins une fois, doublon d’accusé perdu possible ; API avec idempotence stable. Clés et domaine réels seront configurés par l’utilisateur, jamais communiqués à l’agent. Voir EMAIL_ACCOUNTS.md pour variables, tests, rétention et limites. Cette décision fait évoluer le périmètre local d’ADR-031 ; l’exposition publique reste différée.

## ADR-033 — AniList en lecture seule, alimenté par MAL-Sync

Date : 23 décembre 2026. Demande utilisateur : lire sur PC sans saisie manuelle, puis accord pour avancer avec l’extension. Choix : MAL-Sync plutôt qu’une extension maison, car elle gère déjà comix.li et détecte la fin de chapitre ; AniList comme premier tracker, lu par pseudo public, donc sans jeton ni OAuth ; MangaBaka interrogé à la demande plutôt que copié.

Écartés pour l’instant : extension maison (à reprendre si trop de sites manquent), écriture vers AniList, copie locale du catalogue. Conséquences et règles de fusion dans TRACKERS.md.
