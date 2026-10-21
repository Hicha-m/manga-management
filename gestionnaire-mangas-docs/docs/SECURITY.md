# Sécurité et confidentialité

## Données et frontières

Catalogue partagé : métadonnées autorisées des œuvres. Privé : comptes, bibliothèque, progressions, imports, notes, listes, historiques, recommandations et queries RAG. Secret : mots de passe, sessions, tokens fournisseurs, worker credentials et clés serveur.

Le nom `/internal` ne protège pas une route. Chaque route impose identité, scope et propriétaire. Les credentials worker sont distincts des sessions utilisateur et révocables. Aucun client ne possède un mot de passe PostgreSQL.

## Identité

Méthodes confirmées le 20 octobre 2026 : e-mail + mot de passe et connexion Google (ADR-021). Récupération par code de six chiffres livrée ; liaison des identités reste à définir. Pour le mot de passe : hash adaptatif via bibliothèque éprouvée, pas SHA-256 simple. Access tokens courts et refresh rotation/révocation ; stockage refresh hashé serveur et sécurisé client. Email/erreurs d'auth ne doivent pas permettre énumération facile. Limiter tentatives et demandes de récupération.

Déconnexion : arrêter sync et isoler profil local. Déconnecter un tracker révoque/supprime credentials correspondants, pas toute la bibliothèque. Changer de compte n'envoie aucune outbox de l'ancien au nouveau.

## Isolation

Propriétaire tiré de session ; filtrage systématique repositories/services. IDs UUID difficiles à deviner ne suffisent pas. FK/composite checks empêchent note appartenant à A liée à entrée de B, item lié à liste/tier d'un autre compte, job privé attaché au mauvais user.

404 possible pour ressources invisibles plutôt que révéler leur existence. RLS PostgreSQL facultatif après prototype, jamais substitut aux tests d'autorisation. Catalogue partagé ne fournit pas les données privées de ses lecteurs.

## Fournisseurs et credentials

Utiliser mécanismes d'auth officiels du provider ; TLS, state/redirect checks et PKCE si flow réellement supporté. Ne pas annoncer OAuth universel. Credentials chiffrés au repos avec clé hors DB et key version pour rotation. Logs/exports/RAW n'incluent pas tokens.

Capacités/scope vérifiés avant écriture ; bind œuvre confirmé ; pas d'export progression sur candidat incertain. Quotas et règles d'usage contrôlés dans l'adaptateur. Ne pas contourner protections avec multiplications de workers/IP.

## Inputs et contenus externes

SQL paramétré, limites champs/fichiers/batches, validation schema et tailles. Texte HTML/Markdown affiché via rendu sûr ; aucune exécution de scripts depuis synopsis. Liens externes ouverts avec politique adaptée, pas exécution du protocole arbitraire envoyé par une source.

CSV : parser robuste, taille bornée, prévention formule lors export tableur. Upload : noms et paths non fiables, pas traversal ni exécution de fichiers. Archives personnelles : vérifier manifest/taille/nombre de fichiers avant extraction.

## Images et SSRF

Si serveur proxy/cache images : hosts/protocoles autorisés, refus des adresses privées/link-local/metadata, vérification après DNS et redirections, taille/temps/mime limites. Une URL provenant du catalogue n'est pas automatiquement sûre. Si chargement direct client, toujours HTTPS et fallback ; le provider peut observer IP et requêtes images.

Ne pas hash l'URL en prétendant mesurer le fichier. Pas de téléchargement illimité de toutes les covers pour « enrichir » un refresh.

## Worker

Identité provisionnée, scope jobs compatibles, révocation et TLS. Un handler reçoit données déclaratives, pas code exécutable livré dans le job. Pas de commandes shell construites à partir de titres/description. Validation côté serveur même pour le PC personnel : provenance, hash, schéma, lease et génération.

Workers catalogue ne voient pas notes privées. Pour futur traitement privé externe, autorisation/périmètre explicites et minimisation inputs. Ne pas conserver des caches privés indéfiniment sur des machines partagées.

## IA et RAG

Le texte source/notes est une donnée non fiable, pas une instruction système. Séparer prompt/role des chunks. Aucun outil d'écriture automatique activé par phrase dans un synopsis. Filtrer propriétaire et frontière de spoilers avant retrieval ; contrôler références à la sortie.

Appels cloud futurs : choisir provider, politique de données/coût et consentement de portée avant envoyer notes. Éviter données privées inutiles et conserver diagnostic selon rétention. Le modèle ne devient pas autorité pour fusion de catalogue ou modification de listes.

## Suppression, export et minimisation

Export personnel authentifié ; liens temporaires limités au propriétaire. Supprimer compte efface données privées actives/versions/conflicts/embeddings/runs associés selon politique ; invalidation cache et queue privée. La suppression du compte ne supprime pas une œuvre globale légalement conservable utilisée par d'autres.

Immutabilité RAW/outputs signifie absence d'édition dans le pipeline, pas impossibilité de suppression légitime. Retention/backups documentées ; ne pas conserver des données privées pour une supposée reproductibilité sans limite.

## Logs et exploitation

Mask tokens, passwords, emails sensibles, queries privées et contenu notes par défaut. Corrélation par IDs internes avec accès protégé. Limiter messages d'erreur et dumps de payloads. Diagnostic exporté volontairement est prévisualisé/redacté.

DB privée, compte applicatif limité, credentials distincts migrations/backup/worker. Dependency lock et mise à jour contrôlée ; vérifier artefacts worker et hashes. Tests d'isolation et crash avant chaque changement sensible.

## Validation minimum

Tests compte A/B sur toutes ressources privées, worker vs USER, input dépassant limites, injection dans CSV/HTML/SQL/LLM, URL SSRF, lease ancien, token révoqué, export sans secret et suppression entraînant invalidation vecteurs. Aucun avertissement générique ne remplace ces contrôles concrets.

## Périmètre livré du socle serveur

ADR-025 : PasswordHasher ASP.NET Core, jetons opaques aléatoires et hashés en base, rotation à usage unique du refresh, révocation immédiate de session/appareil. L’inscription e-mail sans confirmation est uniquement de développement, refusée en production ; confirmation/récupération sont livrées, avec SMTP/API et recette Mailpit sans clé réelle (ADR-032). Google utilise la validation officielle des ID tokens et un nonce serveur à usage unique ; aucun auto-link par adresse. La liaison et le parcours natif Flutter restent à implémenter, aucune recette Google réelle effectuée.

Le serveur exige HTTPS et PostgreSQL TLS vérifié hors Development. Aucune publication effectuée ; compte SQL runtime limité, reverse proxy/TLS, purge des sessions, configuration/délivrabilité e-mail réelle et audit d’exposition restent à préparer. Les limites HTTP actuelles (preuve/inscription : 20/10 min/IP ; autres routes : 60/min/IP/instance) est un premier garde-fou, pas une preuve de résistance sous charge.
