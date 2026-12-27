# Changelog

Toutes les entrées décrivent une livraison réelle. Les versions documentaires ne représentent pas des versions d'application.

## 0.1.0 — Documentation — 2026-10-07

### Ajouté

- Spécification du gestionnaire Windows/Android offline-first.
- Règles de type unique, progression initiale MAX puis dernière modification.
- Architecture locale/serveur/worker et contrainte totale de production 1 Go/4 vCPU.
- Modèle catalogue multisource, bibliothèque privée, titres, provenance et transformations versionnées.
- Contrats de synchronisation, API, imports, matching et jobs.
- Vision des notes, tier lists personnalisées, tops, recommandations et RAG.
- Roadmap, backlog, conventions, tests, opérations, sécurité et mesures.
- Distinction des besoins confirmés, propositions et questions ouvertes.

### État

Documentation uniquement. Aucun logiciel, connecteur actif ou environnement de production n'est annoncé comme livré.

## 20 octobre 2026 — Socle de développement

- Client Flutter Windows/Android et API ASP.NET Core minimale initialisés.
- Configuration Android migrée vers le modèle Flutter 3.47.7 (Gradle 9.3.1, AGP 9.1.0, Kotlin 2.4.0), avec limites mémoire adaptées au WSL de développement.
- Analyse Flutter, test du compteur et build APK debug vérifiés.
- APK installé et compteur 0 → 1 vérifié sur téléphone Samsung SM-N986B ; build debug et démarrage Windows vérifiés avec Flutter 3.47.7.
- Plafond WSL d’environ 8 Go vérifié ; limites mémoire Gradle conservées. Bibliothèque, SQLite, sync et distribution de production non livrées.

## 20 octobre 2026 — Première bibliothèque locale

- Compteur remplacé par une bibliothèque personnelle SQLite : ajout, fiche, type, statut, recherche simple et pagination.
- Progression décimale exacte, valeur inconnue distincte de zéro et correction descendante conservée à la réouverture.
- Projection et opération locale committées ensemble, avec séquence, hash, idempotence et contrôle de révision locale.
- Huit tests sur de vrais fichiers SQLite réussis sous WSL et Windows ; fixture de pagination à 10 000 entrées ; builds debug Android et Windows vérifiés.
- Synchronisation, compte, import/export et catalogue restent à réaliser. Voir ADR-019, LOCAL_LIBRARY et TASKS pour les preuves et limites.

## 23 décembre 2026 — Suivi AniList

- La bibliothèque se met à jour depuis une liste AniList publique, elle-même remplie par MAL-Sync.
- Recherche de titres dans MangaBaka à l’ajout d’une œuvre.
- Filtres par statut et lectures récentes en premier.
- Application Linux. Migration SQLite v5.

## 27 décembre 2026 — Couvertures et fiches

- Thème noir, grille de couvertures et fiche détaillée avec accès à comix.li et AniList.
- Recherche par titre alternatif. Couvertures conservées hors ligne.
- Connexion au serveur masquée hors développement. Migration SQLite v6.

## À venir

Les prochaines versions devront mentionner les composants réellement développés, migrations, ruptures de contrat et procédures d'upgrade si nécessaires.

## 20 octobre 2026 — Décision documentaire de synchronisation

- Dernière modification gagnante confirmée en concurrence de progression ; historique borné demandé.
- ADR-020 distingue ce besoin des propositions : 1 000 opérations par compte ; le recours initialement proposé à la réception serveur est retiré après précision utilisateur : seule la date de modification détermine le gagnant. Implémentation et mesure restent à réaliser.

- Méthodes de connexion confirmées : e-mail/mot de passe et Google (ADR-021), implémentation à venir.
- Initialisation MAX unique par entrée et modifications manuelles confirmées (ADR-022) ; intégrations ultérieures selon date de modification. Décision documentaire, synchronisation non implémentée.
- Import d’une autre base sans dates : conservation de l’existant et application manuelle explicite confirmées (ADR-023). Formats réels à recevoir ; aucun parser supplémentaire livré.

- Analyse structurelle de sept formats d’import fournis, documentée dans IMPORT_FORMATS ; distinction anime/manga et limites des dates identifiées. Aucun import applicatif livré.

- Extension au suivi des animes confirmée (ADR-024) : progression en épisodes et import MAL anime prévus, identités séparées des mangas. Documentation/backlog uniquement ; support applicatif à développer.

- Priorité corrigée sur demande utilisateur : animes différés après le MVP manga/manhwa/manhua ; aucune tâche anime ne bloque ni ne retarde le MVP.

## 20 octobre 2026 — Socle serveur d’identité du MVP

- Migration PostgreSQL versionnée, Npgsql, configuration validée au démarrage, health checks et guide de lancement local.
- Comptes e-mail de développement, sessions opaques par appareil, rotation/révocation, liste paginée et isolation des comptes. Google côté serveur préparé avec nonce et validation de jeton ; recette Google réelle et client Flutter non livrés.
- OpenAPI identité et premier schéma de progression versionné ; synchronisation explicitement désactivée.
- 20 tests sur PostgreSQL réel et démarrage Kestrel vérifiés. Confirmation/récupération e-mail, liaison de comptes, sync et imports restent à développer. Aucun déploiement.

## 21 octobre 2026 — Synchronisation serveur MVP

- Push idempotent, fusion par champ à date de modification, feed ordonné, instantanés et suppressions/restaurations explicites.
- Historique des 1 000 dernières opérations valides du compte avec valeurs écartées. Trente tests PostgreSQL et démarrage Kestrel vérifiés ; client à raccorder.

## 21 octobre 2026 — Client connecté au MVP

- Connexion e-mail au serveur de développement, jetons dans le coffre plateforme, bibliothèques isolées par compte et serveur.
- Synchronisation hors ligne/reprise, migration conservatrice et historique paginé. Vingt-et-un tests Flutter locaux et un scénario connecté réel avec deux bases SQLite et perte de réponse validés.
- Google natif, confirmation e-mail, imports et recette de deux appareils physiques restent à terminer.

## 21 octobre 2026 — Envoi d’e-mails configurable

- Activation/désactivation par variable, transports SMTP (Mailpit local sans clé) et premier adaptateur API Resend ; aucun fournisseur final ni VPS configuré.
- File protégée transactionnelle avec reprise bornée et idempotence API ; SMTP au moins une fois, doublon possible après perte d’accusé.
- Codes à six chiffres, dix minutes, cinq essais, hash protégé par clé serveur hors DB/dépôt, quotas adresse/IP et invalidation après usage.
- Migration serveur 004 additive invalidant les anciennes preuves ; comptes et bibliothèque conservés. Mettre à jour clients et serveur ensemble.
- Interface Flutter adaptée, profil Compose Mailpit optionnel et recette automatisée Kestrel/SMTP/Mailpit. Résultats, commandes et limites : EMAIL_ACCOUNTS et TASKS.
