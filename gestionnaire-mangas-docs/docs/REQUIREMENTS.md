# Besoins et critères d'acceptation

## Lecture de cette spécification

`C` = confirmé par la discussion ; `P` = proposition pour rendre le comportement implémentable ; `F` = vision future. Les critères techniques chiffrés sont des objectifs proposés à mesurer, pas des résultats déjà obtenus. Les IDs permettent de relier besoin, tâche et test.

## Acteur et périmètre

Un seul acteur produit, `USER`, propriétaire de sa bibliothèque. Plusieurs utilisateurs peuvent avoir le même titre dans leurs bibliothèques ; cela ne crée pas plusieurs œuvres dans le catalogue. Le catalogue est partagé ; progression, notes, tiers et tops sont privés par défaut. Le worker et l'exploitation sont des identités techniques distinctes, sans tableau de bord superviseur imposé.

### REQ-001 — Plateformes et compte — C

Windows et Android, même compte sur PC et téléphone. Le profil local doit être isolé par compte. Méthodes de connexion confirmées le 20 octobre 2026 : e-mail + mot de passe et Google (ADR-021). Aucun de ces parcours n’est encore implémenté.

Acceptation : connexion sur deux appareils ; récupération de la bibliothèque ; déconnexion n'affichant aucune donnée du précédent utilisateur au suivant. La première connexion peut nécessiter Internet ; la consultation ultérieure fonctionne hors ligne.

### REQ-002 — Hors ligne — C

Afficher bibliothèque, fiches déjà connues, titres, notes présentes et progression sans API. Ajouter/modifier localement et conserver une file durable pour reconnexion.

Acceptation : mode avion, modification, fermeture complète, redémarrage puis reconnexion ; opération conservée, envoyée une fois sémantiquement et convergente. Recherche distante/cover non mise en cache restent indisponibles avec état clair.

### REQ-003 — Bibliothèque volumineuse — C

10 000 œuvres ; listes paginées ou virtualisées, recherches indexées, chargement progressif des images. Ne pas demander de classer toute la bibliothèque.

Acceptation : fixture reproductible ; navigation et saisie restent réactives pendant import/sync ; aucune allocation de 10 000 images ; recherche présente les résultats sans télécharger le catalogue complet.

### REQ-010 — Œuvre et type — C

Chaque œuvre a exactement un type : `MANGA`, `MANHWA`, `MANHUA`, `OTHER` pour le MVP. ANIME est réservé à une extension future hors MVP (ADR-024). Genre et tags sont des classifications multiples distinctes. Les conflits de type sont conservés comme observations sources puis résolus pour le champ canonique.

Acceptation : contrainte DB et validation API ; aucun tableau de types sur `work`. Type `OTHER` possible si indéterminé ; ne pas l'inférer d'une traduction française.

### REQ-011 — Titres et recherche — C

Titre principal, titres alternatifs, langues et formes normalisées. Recherche tolérante aux accents, casse et petites fautes ; accès exact par ID lorsqu'il existe.

Acceptation : chercher un titre alternatif retrouve la même œuvre ; le titre original est préservé ; une normalisation ne fusionne pas deux homonymes. L'algorithme de classement est versionné.

### REQ-012 — Fiche et données multisources — C

Afficher les métadonnées disponibles sans attendre leur complétude : type, statut de publication, description sélectionnée, auteurs, genres/tags, cover si disponible, titres alternatifs et liens aux fournisseurs. Afficher la fraîcheur utile et permettre d'examiner la provenance.

Acceptation : valeurs manquantes distinguées de zéro ; plusieurs descriptions stockées séparément ; aucune supposition de statut « terminé » à partir d'une absence de mises à jour.

### REQ-013 — Actualisation explicite — C

Bouton « Actualiser maintenant » priorisant la récupération au lieu d'attendre le scheduler. Ancienne fiche toujours utilisable pendant le job ; états en attente/en cours/terminé/erreur.

Acceptation : clics répétés réutilisant le job actif ; quotas et disponibilité respectés ; timestamp de vérification avancé même lorsque le contenu reste identique ; aucune donnée personnelle changée.

### REQ-020 — Progression personnelle — C

Saisir chapitre, boutons +/−, valeur absolue et correction vers le bas. Chapitres fractionnaires et spéciaux nécessitent la convention Q06. Statuts personnels proposés : `PLANNED`, `READING`, `PAUSED`, `COMPLETED`, `DROPPED`.

Acceptation : valeur négative refusée ; valeur inconnue distincte de chapitre 0 ; relire n'est pas un abandon ; volume/chapitre pas additionnés sans mapping. Ne pas forcer `COMPLETED` uniquement sur la base d'un nombre de chapitres externe.

### REQ-021 — Fusion initiale — C

Pendant la première intégration d'une entrée, retenir la plus grande progression comparable des sources importées. Une numérotation incompatible n'entre pas dans MAX.

Acceptation : valeurs 30/50/42 → 50 à l'initialisation ; doublon de ligne n'ajoutant pas une œuvre ; trace des valeurs et du groupe d'initialisation. Les sources intégrées ultérieurement ne réinitialisent pas une entrée déjà active. Confirmation du 20 octobre 2026 : MAX une seule fois par entrée, puis comparaison des dates de modification. Ajouts et corrections manuels toujours possibles ; une correction est une nouvelle modification datée, même à la baisse (ADR-022).

### REQ-022 — Modifications ultérieures — C

Après initialisation, la dernière modification remplace l'ancienne, même si elle réduit la progression. Les révisions sont strictement ordonnées. Une horloge de téléphone décalée ne suffit pas à prouver l'ordre de changements concurrents.

Acceptation : passage volontaire 80 → 20 se propage ; ancien écho tracker n’annule pas la correction. Confirmation utilisateur du 20 octobre 2026 : la dernière modification gagne aussi en concurrence, sans choix manuel obligatoire de progression ; historique borné des modifications et valeurs écartées. Limite initiale proposée : 1 000 opérations par compte, ajustable après mesure. La date de modification décide, indépendamment des dates d’envoi/réception. Une modification ancienne reçue tardivement ne gagne pas. Import sans date : conserver l’existant et permettre une application manuelle explicite (ADR-023). Dates égales ou incohérentes : modalités à définir dans `SYNC.md`, sans recours à l’ordre de réception.

### REQ-023 — Synchronisation de trackers — C / portée à vérifier

Connecter des sources pour importer/synchroniser la bibliothèque. Distinguer fournisseurs de catalogue et trackers de progression. Direction autorisée et champs synchronisables configurés par adaptateur.

Acceptation : connecteur n'écrivant que si sa capacité et l'accord de connexion le permettent ; matching vérifié avant écriture ; token expiré signalé ; déconnexion conservant les données personnelles déjà importées. Liste et ordre des trackers restent Q07/Q08.

### REQ-030 — CSV et reprise — C

Importer au minimum titre + chapitre, même sans description ni ID. Preview, mapping, erreurs par ligne, import non bloquant et matching en arrière-plan. Export utile pour conserver la bibliothèque.

Acceptation : 10 000 lignes traitées par batches ; reprise après crash ; bilan exhaustif où chaque ligne a un état ; CSV ambigu jamais forcé sur un candidat arbitraire. Notes/tops nécessitent aussi un export structuré futur, CSV seul insuffisant.

### REQ-031 — Résolution d'identité — C

Comparer plusieurs critères et utiliser IDs/liens externes quand fiables. Une entrée non rapprochée reste visible. Montrer les cas ambigus et permettre une décision personnelle.

Acceptation : titre seul avec deux candidats plausibles → revue ; sequel/adaptation non confondus ; erreur corrigeable sans supprimer progression/notes ; score et version consultables.

### REQ-040 — Catalogue progressif — C

Enrichissement par lots et à la demande ; actualisation ciblée selon usage, ancienneté et statut. Pas de scan permanent de centaines de milliers d'œuvres.

Acceptation : les œuvres actives prioritaires ; absence de worker lourd ne bloquant pas le produit ; jobs dédupliqués ; interdictions/limites des sources prises en compte avant import massif.

### REQ-041 — Provenance et reproductibilité — C

Conserver données brutes pertinentes, versions, hashes, traitements, paramètres, seed si applicable, sorties originales et raisons de sélection. Réexécuter un pipeline depuis des entrées archivées.

Acceptation : une description affichée remonte jusqu'à ses sources et au run ; nouvelle version du nettoyeur retraitable même si RAW inchangé ; reproduction déterministe testée et garantie LLM limitée explicitement.

### REQ-042 — Worker autonome — C

Le programme s'exécute sur PC Windows ou autre machine de calcul ; après configuration initiale il se connecte et traite automatiquement les jobs compatibles. Exemple : i5 quatre cœurs, 16 Go RAM. Peut être arrêté à tout moment.

Acceptation : configuration durable ; credentials dédiés ; aucun accès DB ; budget borné ; lease expiré repris ; résultat tardif refusé ; bilan de session ; reprise sans intervention manuelle.

### REQ-043 — Covers — C / stratégie ouverte

Conserver URL et métadonnées/provenance. Stockage permanent de toutes les images non décidé. Cache local limité possible.

Acceptation : fallback visuel si URL cassée ; pas d'images en BLOB PostgreSQL par défaut ; la suppression d'un cache ne supprime pas l'œuvre ; URLs d'images non considérées comme immuables.

### REQ-050 — Notes personnelles — F, besoin explicitement demandé

Une note globale libre et évolutive pour dire « de quoi parle cette œuvre ? ». Notes ponctuelles ou plages facultatives ; aucune obligation de rédiger un récap après chaque chapitre. Relire reste un usage normal.

Acceptation future : global sans position accepté ; plusieurs notes spécifiques ; historique de modifications utile ; notes privées et synchronisées ; version créée à une progression connue mais périmètre de spoilers non déduit automatiquement de cette seule date.

### REQ-051 — Tier lists personnalisables — F, besoin explicitement demandé

Créer catégories libres, renommables, ordonnées ; ordonner les œuvres dans chaque catégorie. Évaluation facultative ; une œuvre peut être dans plusieurs listes de contextes distincts.

Acceptation future : ordre déterminant, noms sans effet sur le rang ; déplacement inter-tier durable ; liste partielle permise ; affichage compact pour les grands volumes ; classement absent distinct d'une mauvaise note.

### REQ-052 — Tops et contextes — F

Top 100 ou taille personnalisée, tops par genres/tags, listes thématiques. Distinction entre tags descriptifs et listes de préférence. Capacité de liste facultative ; comportement de débordement explicite.

Acceptation future : même œuvre dans Top Fantasy et Top Manhwa ; filtre canonique ne modifiant pas automatiquement la liste manuelle ; pas de rang global calculé en mélangeant des contextes incomparables.

### REQ-060 — Recommandations explicables — F

S'appuyer sur rangs, tags, notes, historique et nouveautés disponibles. Montrer raisons, version, jeux d'entrée et facteurs pertinents. L'utilisateur veut mesurer ce qu'il possède et expliquer les résultats.

Acceptation future : comparaison de versions à snapshot identique ; non classé ≠ négatif ; différence entre score de ranking et probabilité ; scores de matching/recommandation calibrés avant toute présentation probabiliste.

### REQ-061 — RAG personnel — F

Recherche et questions sur catalogue et notes ; contexte de reprise sans spoiler lorsque les entrées le permettent. Filtrage avant récupération et génération, source des réponses et refus d'inventer si données insuffisantes.

Acceptation future : isolation entre comptes ; contenu post-progression exclu ; global sans frontière explicite exclu du mode strict ; métadonnées officielles potentiellement spoilantes traitées avec prudence ; citations vers les notes réellement utilisées.

## Exigences non fonctionnelles proposées

| ID | Objectif de validation | Méthode |
| --- | --- | --- |
| NFR-01 | Réaction UI courante < 100 ms hors traitement lourd | Mesure instrumentée sur PC et Android de référence |
| NFR-02 | Recherche locale 10 000 titres : p95 < 300 ms après indexation | Fixture, requêtes variées, versions et hardware enregistrés |
| NFR-03 | Page serveur courante : p95 < 500 ms hors fournisseurs | Charge modérée définie, résultats consignés |
| NFR-04 | API + DB + OS dans 1 Go total sans OOM | Test prolongé import + sync + jobs légers |
| NFR-05 | Aucune perte d'opération locale acquittée par SQLite | Injection d'arrêts et reprise |
| NFR-06 | Restauration complète vérifiée avant exposition | Restore sur environnement isolé |
| NFR-07 | Résultats déterministes identiques pour pipeline déclaré déterministe | Comparaison hashes et fixtures |

Ces seuils sont négociables selon les mesures. Ils ne fixent pas un nombre d'utilisateurs simultanés encore inconnu.

### REQ-024 — Suivi des animes — F, confirmé pour plus tard, hors MVP

Extension confirmée le 20 octobre 2026 : importer et suivre les animes, notamment l’export MAL anime fourni. Ajouter et corriger manuellement la progression en épisodes, y compris hors ligne et à la baisse. Initialisation MAX uniquement entre épisodes comparables d’une même œuvre ; ensuite date de modification gagnante et historique borné. Les imports sans date suivent ADR-023.

Acceptation future : anime et manga homonymes conservés comme œuvres distinctes ; IDs MAL anime/manga non confondus même si leur nombre est identique ; `my_watched_episodes` importe une progression en épisodes, `series_episodes` un total catalogue ; aucune conversion en chapitres ; UI avec libellé adapté ; migration SQLite préservant données manga et outbox existantes. Aucun support anime applicatif livré à ce stade.
