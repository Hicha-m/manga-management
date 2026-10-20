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

Statut : accepté — règle utilisateur. Une correction descendante doit survivre. Conséquence : groupe d'initialisation distinct, journal de progression, anti-écho trackers. Stratégie précise de concurrence/timestamps proposée dans SYNC, à acter Q09/Q10.

## ADR-007 — Révisions strictes et ambiguïtés temporelles

Statut : proposé. Révision commit-ordered par utilisateur pour change feed ; causalité avant timestamp non fiable. Concurrence indécidable → variantes et résolution. Conséquence : pas de promesse d'ordre réel entre deux appareils offline ; pas de feed fondé seulement sur timestamp ou séquence SQL pré-commit.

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
