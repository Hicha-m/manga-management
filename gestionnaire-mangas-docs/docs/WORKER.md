# Worker autonome et portable

## Contrat d'usage

Après une configuration initiale — URL serveur, credential dédié, limites — l'utilisateur lance un programme. Le programme s'authentifie, déclare ce qu'il sait traiter, prend des jobs compatibles, télécharge les entrées, calcule, renvoie des résultats traçables et recommence. Aucun tri manuel de fichiers requis à chaque session.

L'exemple de machine est Windows avec i5 quatre cœurs vers 3 GHz et 16 Go RAM. Le rôle logique reste identique sur VPS, VM, conteneur ou machine Linux. Les ressources annoncées ne signifient pas que la machine peut traiter n'importe quel modèle.

## Packaging proposé

Hôte worker .NET autonome, distribution Windows x64 sous forme d'exécutable ou dossier self-contained. Linux en publication distincte ; une unique `.exe` ne s'exécute pas nativement partout. Docker facultatif et non imposé pour un PC Windows. Modules IA lourds peuvent être processus/outils spécialisés avec dépendances et versions explicitement gérées.

Langage et format précis restent Q15. Une option d'installation au démarrage peut venir plus tard ; le MVP demande seulement lancement puis autonomie. Les mises à jour ne téléchargent pas du code arbitraire ordonné par le serveur.

## Configuration proposée

```json
{
  "server_url": "https://api.example.invalid",
  "worker_name": "pc-windows",
  "credential_reference": "secure-store:worker-token",
  "limits": {
    "max_parallel_jobs": 1,
    "max_memory_mb": 4096,
    "target_cpu_percent": 70,
    "max_input_batch_bytes": 4194304
  },
  "polling": {"idle_initial_seconds": 5, "idle_max_seconds": 60},
  "handlers": ["NORMALIZE_METADATA", "CLEAN_DESCRIPTION", "MATCH_WORK"]
}
```

Ce sont des valeurs initiales proposées, pas une promesse de limite CPU dure. Commencer à 4 Go réservables sur une machine 16 Go laisse une marge ; l'utilisateur peut ajuster après mesure. Le CPU est un objectif d'ordonnancement ; imposer un quota strict cross-platform nécessite des mécanismes OS/conteneur adaptés.

Credential hors configuration lisible si possible ; stockage sécurisé plateforme ou secret injection. Logs sans token. Certificat HTTPS vérifié ; pas de mode acceptant tous les certificats en production.

## Déclaration des capacités

Programme/version, plateforme/architecture, versions des handlers et schémas, limites configurées, mémoire actuellement disponible, GPU réellement détecté et modèles installés. Le worker n'annonce `LOCAL_LLM`/`EMBEDDING` que si handler et artefact sont présents et compatibles.

Le serveur peut refuser un job trop lourd, une version incompatible ou une identité révoquée. Une déclaration de 16 Go ne réserve pas ces 16 Go au worker. Une augmentation de batch n'est pas une autorisation à dépasser le budget.

## Cycle normal

1. Charger config, vérifier credentials et handlers.
2. Register/heartbeat machine et compatibilité.
3. Claim POST d'un nombre de jobs ≤ capacité libre.
4. Vérifier manifest et télécharger batch d'entrées borné.
5. Vérifier hash ; démarrer un run/tentative identifié.
6. Exécuter handler avec métriques et checkpoints utiles.
7. Renouveler lease indépendamment du thread de calcul.
8. Envoyer résultat complet et metadata ; attendre reçu idempotent.
9. Libérer ressources, mettre bilan à jour, prendre le job suivant.

Pas de travail : backoff idle plafonné avec jitter. Une attente n'interrompt pas le bouton arrêter. Des clients utilisateurs ne doivent pas obtenir le credential technique du worker.

## Queue et états

```mermaid
stateDiagram-v2
  [*] --> PENDING
  PENDING --> LEASED: claim atomique
  LEASED --> RUNNING: démarrage confirmé
  RUNNING --> SUCCEEDED: sortie validée
  LEASED --> PENDING: lease expiré
  RUNNING --> PENDING: lease expiré
  RUNNING --> FAILED: erreur essai
  FAILED --> PENDING: retry autorisé
  FAILED --> DEAD_LETTER: permanent ou essais épuisés
  PENDING --> CANCELLED: annulation
  SUCCEEDED --> [*]
```

Le run/tentative possède aussi son état ; l'expiration d'un job ne supprime pas la tentative précédente. `FAILED` peut être une transition intermédiaire brève avant disponibilité future, mais reste mesurable.

## Lease et fencing

Claim transactionnel : verrouiller un job éligible (`FOR UPDATE SKIP LOCKED` est une possibilité PostgreSQL), vérifier disponibilité, incrémenter `lease_generation`, créer attempt_id, fixer owner et expires_at puis commit. Deux workers ne possèdent pas la même génération.

Valeurs proposées pour prototype : lease 120 s, heartbeat 30 s ; adaptables selon latence et durée du calcul. L'API utilise l'heure serveur. Heartbeat/result requièrent job_id, attempt_id, génération et token secret. Chaque prolongation vérifie que la tentative est encore propriétaire et non expirée.

Si lease perdu, le worker cesse la publication ; peut conserver un artefact diagnostic local mais ne l'applique pas. Un résultat de génération 2 après nouveau claim génération 3 → `STALE_LEASE`. Le job peut être recalculé ; sa finalisation idempotente évite deux sorties publiées.

## Longs calculs et arrêt du PC

Un calcul sans checkpoint peut être recommencé après arrêt ; la file garantit reprise du job, pas reprise exacte au milieu d'une opération GPU. Pour de gros batches, découper en jobs modestes et/ou checkpoints durables versionnés afin de limiter le travail perdu.

Arrêt gracieux : ne plus réclamer, finir le job dans un délai choisi ou l'abandonner, envoyer release si réseau présent. Arrêt brutal : aucune release nécessaire ; serveur reprend après timeout. Ne pas considérer toutes les lignes d'un batch finies si la réponse n'a pas été reçue.

## Retry et erreurs

Transport, 429 et panne temporaire : retry avec backoff et `Retry-After`. Schéma incompatible, entrée corrompue, permission refusée ou modèle manquant : erreur permanente/compatibilité, pas dix recalculs coûteux identiques. OOM : réduire concurrence/batch, libérer modèle puis reporter ; ne pas faire tomber toute l'API.

Nombre d'essais borné/configuré ; dead-letter avec diagnostic et action de requeue après correction. Le payload du job et sa calculation_key restent inchangés tant que l'essai prétend être le même calcul.

## Idempotence de soumission

Une tentative crée un submission_id stable ; timeout à l'envoi → renvoyer même ID/body. L'API retourne le reçu original si déjà accepté. Elle valide hash et schéma côté serveur. Un autre résultat d'une nouvelle tentative peut être archivé distinctement ; seul le détenteur valide peut finaliser.

Les sorties IA non déterministes ne sont pas forcées à être identiques par la clé d'idempotence. La clé gouverne publication et identity ; le manifest expose le vrai niveau de reproductibilité.

## Gestion des ressources

Commencer avec un job parallèle et batches statiques bornés. Mesurer CPU, RAM RSS, mémoire libre système, durée/élément et taille réelle des entrées. Adaptation future : augmenter progressivement tant que marge suffisante, diminuer rapidement si pressure/latence et ne pas changer les paramètres sémantiques du calcul sans nouvelle config.

Plafonner également téléchargement, taille des sorties et cache disque. Les modèles peuvent prendre toute la RAM même pour un petit batch ; estimation modèle+runtime avant chargement. Ne pas démarrer LLM/embeddings CPU si handler absent ou machine incompatible.

## Limites de sécurité

Pas d'exécution de scripts arbitraires dans les jobs. Catalogue de handlers explicitement installés. Les commandes auxiliaires sont construites sans interpolation de texte source dans shell. URL d'inputs uniquement API/stockage autorisé avec TLS ; références/path sans traversal. Les workers ne reçoivent pas par défaut les credentials trackers d'utilisateurs.

Les jobs privés futurs ont propriétaire et scope dédiés ; le PC externe devient alors un traitement de données privées explicitement autorisé. Les jobs catalogue initiaux ne requièrent aucune note utilisateur.

## Bilan de session

Exposer jobs pris/réussis/rejetés/en échec, temps, version handlers, pic RAM, résultats acceptés, reprises et cas en revue. Un nombre « œuvres enrichies » compte œuvres uniques changées, pas tout run exécuté. Les chiffres d'exemples de conversation ne sont pas des objectifs garantis.

## Validation Windows

Tester lancement autonome sans SDK installé si publication self-contained, config initiale, credentials expirés, firewall/réseau coupé, arrêt du processus, redémarrage PC, chemin contenant espaces, logs rotation, permissions fichiers et mémoire limitée. Les tests unitaires cross-platform ne remplacent pas ce smoke test.
