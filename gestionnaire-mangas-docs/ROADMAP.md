# Roadmap

Statut initial : documentation livrée ; développement non commencé. Les phases sont ordonnées par résultat utilisateur et critères vérifiables, sans calendrier fictif.

## Ordre de travail actuel — 21 octobre 2026

1. CI distante .NET/Android/Windows validée : [premier run réussi](https://github.com/Hicha-m/manga-management/actions/runs/39659596327), BAS-004 DONE. Maintenir ces contrôles pour les incréments suivants.
2. Terminer la matrice de synchronisation : conflits, horloges incohérentes, reprise et convergence ; conserver les preuves séparées entre tests simulés, HTTP réels et applications natives.
3. Avancer le catalogue progressif et le matching explicable, puis un premier tracker dont les capacités sont vérifiées.

Le MVP est développé et testé localement. L’utilisateur reporte le VPS et l’envoi d’e-mails externes après le MVP. Les contrôles Mailpit existants restent des régressions ; compte fournisseur, domaine et délivrabilité ne bloquent pas ce parcours. La version web reste une extension future ; aucune implémentation engagée.

## Phase 0 — Décisions et socle

Acter stack, stratégie temporelle R2, authentification, numérotation des chapitres et premier tracker. Créer dépôt, projets, configuration exemple, fixture synthétique de 10 000 œuvres, pipeline CI et migrations initiales. Implémenter très tôt un test de sync concurrente et une mesure mémoire serveur.

Sortie : client vide lancé sur Windows et Android, API locale reliée à PostgreSQL, contrat versionné, tests automatisés et choix bloquants documentés.

## Phase 1 — Bibliothèque locale utilisable

Bibliothèque, recherche tolérante sur titres, fiches, ajout manuel, état de lecture et progression modifiable par boutons ou saisie. SQLite, transactions, outbox et navigation réactive. Pas d'obligation de compte en ligne pendant chaque session après provisionnement du profil.

Sortie : 10 000 entrées parcourues sans blocage ; édition hors ligne durable ; redémarrage sans perte ; valeurs négatives refusées ; corrections vers le bas acceptées.

## Phase 2 — Compte et convergence multi-appareils

Identité unique, inscription/connexion selon Q05, isolation, enregistrement des appareils, push/pull delta, idempotence, tombstones, reprise et résolution d'ambiguïtés. Initialisation R2/MAX distincte des modifications ordinaires. Bootstrap paginé du deuxième appareil.

Sortie : mêmes résultats sur Windows et Android après reconnexion, scénarios de coupure et doublons validés, suppression ne ressuscitant pas une entrée, horloges incohérentes signalées.

## Phase 3 — Import et premier catalogue progressif

CSV titre + chapitre, mapping de colonnes, preview, erreurs par ligne, reprise et exports. Identité canonique, titres alternatifs, IDs de source, matching explicable et file de résolution. Catalogue utile enrichi à la demande.

Sortie : import synthétique de 10 000 lignes en arrière-plan, aucune ligne perdue, doublons expliqués, entrée ambiguë consultable, export/réimport conservant les informations prévues.

## Phase 4 — Trackers et rafraîchissement

Premier adaptateur vérifié et autorisé, puis autres selon leurs capacités. Import initial MAX, mises à jour ordinaires selon R2, anti-boucle et gestion de jetons expirés. Refresh de métadonnées avec fréquence ciblée, bouton prioritaire, quotas et backoff. Au minimum une intégration bidirectionnelle si la source retenue le permet ; sinon signaler la portée réellement livrée.

Sortie : synchronisation testée avec compte de test ; pas d'écriture sur mauvais titre ; 429/401/indisponibilité gérés ; refresh ne modifiant aucune note ni progression.

## Phase 5 — Pipeline et worker portable

RAW immuable, hashes de champs, manifests et transformations versionnées, queue durable, leases, heartbeats, fencing et validation des résultats. Worker initial autonome Windows avec configuration persistée et limites simples. Les traitements deterministes suffisent ; LLM non nécessaire.

Sortie : démarrer le programme suffit après configuration initiale ; arrêt brutal/reprise sans doublon de publication ; ancien résultat refusé ou archivé sans écrasement ; provenance consultable.

Les primitives de provenance utilisées en phase 3 ne doivent pas attendre cette phase pour exister. Cette phase complète l'automatisation hors serveur.

## Phase 6 — Notes et classement personnel

Note globale évolutive, notes ponctuelles ou plages, historique utile. Tier lists avec catégories nommables, ordre de catégories et ordre des œuvres ; tops simples et listes par contexte/genre/tag. Interface paginée/virtualisée pour grandes listes.

Sortie : mêmes listes après sync, déplacement concurrent explicable, renommage de tiers n'affectant pas le rang, notes privées exportables. Évaluer les lectures reste facultatif.

## Phase 7 — Expériences de recommandations et RAG

Jeu de préférences versionné, baselines non IA, mesures, recommandation expliquée, filtres et snapshots. Recherche sémantique et assistant sur notes avec sources, filtrage propriétaire et frontières de spoilers. Embeddings/LLM hors petit serveur ou via fournisseur choisi.

Sortie : benchmark reproductible, pas de score présenté comme probabilité non calibrée, absence de fuite entre comptes, contenu non positionné exclu du mode strict anti-spoiler, coûts mesurés.

## Jalons transversaux

À chaque phase : tests pertinents, budget mémoire, protection des secrets, documentation et recovery. Avant toute première exposition publique : TLS, isolation, export/suppression de compte, sauvegarde restaurée, migrations vérifiées et observabilité suffisante.

## Hors périmètre initial

Reader de scans, téléchargement de chapitres, commentaires publics, rôles superviseur/admin dans le produit, énorme import exhaustif obligatoire, copie permanente de toutes les covers, Kubernetes, entraînement de grand modèle, agent écrivant librement sans confirmation. Aucune de ces idées n'est nécessaire pour livrer le besoin établi.

## Après le MVP — Suivi des animes

Le 20 octobre 2026, le suivi des animes est confirmé pour plus tard, hors MVP (ADR-024). Priorité au MVP manga : aucune tâche anime ne le bloque et aucun développement anime n’est engagé maintenant. Prévoir modèle/migration, édition locale en épisodes, imports MAL anime et tests d’identité/unité ; appliquer ensuite les mêmes garanties de synchronisation. Suivi dans ANI-001 à ANI-004 ; aucune date de livraison ni lecture vidéo annoncée.

## Après le MVP — Mise en service

Déploiement VPS, configuration des secrets/domaine et vérification de la délivrabilité des e-mails externes sont explicitement différés par l’utilisateur le 21 octobre 2026. Les garanties de sécurité nécessaires avant exposition publique restent obligatoires à ce moment-là ; elles ne transforment pas le développement local en chantier de déploiement.
