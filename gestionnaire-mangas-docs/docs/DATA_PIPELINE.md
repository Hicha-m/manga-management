# Pipeline de données et reproductibilité

## Chaîne cible

Source → observation de fetch → RAW immuable → extraction → traitement versionné → résultat validé → sélection → projection catalogue → client. Les transformations peuvent s'exécuter sur une machine externe ; les références/hashes relient toutes les étapes au serveur.

## Exemple complet

1. Le serveur récupère `SourceWork` chez MangaDex, si connecteur activé.
2. Archive les octets utiles de réponse, source/external ID, version schema, fetched_at et SHA-256.
3. Extraction versionnée de `description.fr` et de son hash, distinct de celui de popularité/cover.
4. Crée un job pour `description-cleaner 1.0.0` avec entrée immutable et config identifiée.
5. PC worker prend le lease, vérifie le hash puis traite localement.
6. Rend texte, diagnostic, manifest et hash ; l'API recalcule/valide.
7. Une règle de sélection choisit ou refuse le candidat pour français ; aucune publication automatique aveugle.
8. La fiche expose description actuelle et références de provenance.

Le même procédé marche sur VPS, VM ou conteneur ; aucune identité ne dépend de `C:\Users\...` ou de l'OS.

## RAW et observations

RAW catalogue contient des métadonnées autorisées, pas l'enveloppe d'auth/token. Si l'archivage exact d'une réponse authentifiée expose des secrets, séparer/supprimer l'enveloppe sensible avant constitution du snapshot et enregistrer la règle de redaction. Ne pas promettre que les octets secrets sont archivés « pour reproductibilité ».

`raw_hash` est hash des octets archivés ; `semantic_hash` peut être hash d'une projection stable qui exclut champs volatils. La version de cette projection est enregistrée. Les champs extraits ont leurs propres hashes. Les timeouts, 429 et HTML d'erreur ne deviennent pas des descriptions d'œuvre.

Même contenu refetché : nouvelle observation, `last_checked_at` avance, pas besoin de nouveau snapshot volumineux. Contenu modifié : nouvelle version source. Ancien contenu revenant : observation nouvelle reliée à snapshot identique existant.

## Hashing stable

SHA-256 pour intégrité et déduplication de contenu, pas pour affirmer sa vérité. Définir octets UTF-8, retours ligne, encodage et version de serialization. Pour manifests JSON : adopter un codec canonique documenté et testé, sans dépendre de l'ordre implicite d'un dictionnaire ou du format de float d'un langage.

Éviter les floats dans identités ; decimals en chaînes. Hash d'input composite inclut ordre/rôle des entrées, hashes de contenu, schema/extraction version. Deux descriptions identiques provenant de sources différentes gardent leurs liens de provenance ; le stockage peut être dédupliqué sans confondre les observations.

## Nettoyage à niveaux

### Niveau 1 : déterministe

Parser HTML/Markdown selon format source, normaliser espaces, supprimer balises/scripts et blocs clairement identifiés. `(Source: ...)`, listes de liens et marqueurs `Official English:` sont analysés par règles source, pas une regex supprimant tout après un mot.

Un marqueur peut introduire une vraie description utile ; le supprimer ne signifie pas jeter le texte suivant. Conserver segments et raisons de suppression dans le résultat de nettoyage si cela aide le diagnostic. Test sur synopsis contenant des parenthèses légitimes.

### Niveau 2 : heuristiques

Longueur utile, langue probable, proportion d'URLs, duplications, segments promotionnels et conflits. Retourner composants de qualité et avertissements. Une description courte n'est pas automatiquement mauvaise. Détection de langue incertaine n'autorise pas une traduction non demandée.

### Niveau 3 : LLM facultatif

Seulement pour les cas ambigus/utilement enrichis sur la machine externe ou service choisi. Consigne de nettoyage conservatif sans ajout ; schéma de sortie, trace des segments sources et validation. Une synthèse de plusieurs sources doit gérer leurs contradictions explicitement.

LLM n'est pas obligatoire au pipeline initial. Sur i5 CPU/16 Go, ne pas promettre des milliers de textes générés par heure ; modèle et débit doivent être benchmarkés. Texte nettoyé et texte généré restent des catégories différentes.

## Manifest de run

```json
{
  "manifest_schema_version": 1,
  "pipeline": {"name": "description-cleaner", "version": "1.0.0"},
  "code_commit": "commit-example",
  "config_hash": "sha256-example",
  "inputs": [{"ref": "raw-example", "field": "description.fr", "hash": "sha256-example"}],
  "runtime": {"os": "Windows", "architecture": "x64", "dependencies_lock_hash": "sha256-example"},
  "model": null,
  "prompt_hash": null,
  "parameters": {},
  "seed": null,
  "determinism_level": "EXACT",
  "outputs": [{"kind": "CLEAN_DESCRIPTION", "hash": "sha256-example"}]
}
```

Les valeurs d'exemple ne sont pas des hashes réels. Le manifest final conserve versions du parser/tokenizer/bibliothèques pertinentes, poids du modèle ou ID exact fournisseur, prompt/template complet immuable, paramètres de génération, dimension embeddings, preprocessing, environnement et restrictions connues. Un alias de modèle mutable n'est pas une version exacte.

## Trois niveaux de reproductibilité

| Niveau | Garantie visée | Exemple |
| --- | --- | --- |
| `EXACT` | Mêmes bytes de sortie avec environnement défini | Normalisation déterministe |
| `TOLERANCE` | Résultats proches selon tolérance documentée | Certains calculs float/embeddings |
| `TRACE_ONLY` | Entrée/sortie originales et contexte conservés ; pas de replay exact promis | LLM distant version/infrastructure non figées |

Seed, température 0 et commit ne suffisent pas toujours. Enregistrer la sortie originale donne un diagnostic fidèle même quand l'exécution future diffère. Les seeds de retry réseau servent à tester un scénario, pas à définir le contenu du résultat métier.

## Identité de calcul et essais

`calculation_key` inclut inputs ordonnés, pipeline/version, config, schémas, modèle/prompt/paramètres/seed applicables. Un job réessayé garde cette identité ; chaque tentative a un run distinct. Une seule sortie acceptée est publiée pour ce job. En mode non déterministe, deux essais différents ne violent pas l'idempotence de publication.

Ne pas imposer UNIQUE(input_hash,pipeline_version) à tous les runs : cela effacerait les essais, configs ou seeds distincts. Une expérience volontaire ajoute experiment_id/replicate_index et conserve ses sorties.

## Validation à la réception

Vérifier lease, version attendue, références d'entrée, contenu/hash, longueur, langue annoncée, schéma et contrôles métier. Un worker n'est pas l'autorité canonique et ne peut pas désigner une entrée arbitraire à modifier.

Sortie rejetée : conserver diagnostic/run sous rétention adaptée, aucune projection changée. Une sortie valide techniquement peut rester non sélectionnée si source/qualité/information plus récente la rend moins appropriée.

## Sélection et conflits de métadonnées

Préférer source autorisée, langue demandée, contenu propre, provenance complète et fraîcheur pertinente. Les priorités ne sont pas des vérités universelles ; enregistrer règle, candidats et raisons. Pour descriptions initiales, sélectionner une source nettoyée avant de construire une synthèse coûteuse.

Vérifier que la version RAW utilisée correspond à celle attendue au moment de sélectionner. Résultat calculé sur V1 arrivé après V2 : archive V1, pas d'écrasement automatique. Une décision manuelle peut choisir V1 explicitement avec motif.

## Reprocessing et backfill

Nouvelle règle/code/config → version nouvelle → rechercher entrées dont la transformation correspondante manque ou est invalidée. Ne pas dépendre uniquement de « RAW a changé ». Nouveau modèle embeddings invalide vecteurs correspondants, pas notes sources.

Backfill par batches, progrès persisté, essais bornés, dry-run/rapport avant bascule de sélection. Comparer différences et échantillon qualité sur mêmes snapshots. Bascule version de sélection réversible.

## Rafraîchissement

Scheduler priorise demandes utilisateur, œuvres suivies/consultées, publication en cours et groupes réellement périmés. Les TTL sont config proposée, pas garantie métier ; choisir après mesures et capacités source. Description, covers et sorties peuvent avoir des TTL distincts si le fournisseur permet des appels distincts ; sinon ne pas prétendre économiser l'appel complet.

Pas de polling complet permanent. Dedup job actif, cooldown anti-spam, `Retry-After`, quotas partagés et backoff. Une consultation d'œuvre ancienne déclenche refresh en arrière-plan ; le bouton accélère cette demande sans bypass de limites.

## Artefacts et stockage

Cataloguer manifests, code/config/prompts récupérables, résultats originaux et snapshots utiles. Export d'un paquet de replay possible : manifest, inputs, outputs, lockfile, checksums ; exclure credentials et données privées non autorisées. Préférer hashes et références à dupliquer chaque texte dans dix tables.

## Mesures

Par pipeline/version : nombre traité, erreurs/rejets, changements utiles, duplication évitée, temps CPU/mur, pic RAM, taille input/output et coût externe. Par source : dernier succès, erreur, quota et fraîcheur. Toute métrique de qualité cite fixture et méthode, pas seulement un joli pourcentage.
