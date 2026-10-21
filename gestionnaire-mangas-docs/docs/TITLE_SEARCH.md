# Recherche locale de titres — version 1

La bibliothèque et le choix manuel d’une fiche pendant un import utilisent désormais une recherche tolérante aux accents latins. Exemple : `epee du heros` retrouve `Épée du héros`, `oeuvre` retrouve `Œuvre`, et les formes latines pleine largeur sont comparables à l’ASCII.

Le titre affiché et les opérations restent strictement ceux saisis/importés. Le résultat de normalisation est une clé de recherche éphémère : ce n’est jamais une identité d’œuvre ou une preuve permettant de fusionner deux homonymes. Les suffixes `Part 2`, `Part 3`, saisons et chiffres restent présents et distincts.

## Règles v1

Casse réduite, table explicite de variantes latines et ligatures, accents combinants U+0300–U+036F retirés uniquement après une base latine, espaces regroupés, apostrophes et tirets typographiques ramenés à une forme comparable, caractères ASCII pleine largeur rabattus. Le chinois/japonais, les autres écritures et les symboles non concernés sont conservés ; aucune translittération générale, correction orthographique ou conversion NFC Unicode complète n’est prétendue. Les titres alternatifs du futur catalogue ne sont pas encore disponibles.

La requête est limitée à 300 caractères. Les caractères `%`, `_` et `\` sont échappés **après** normalisation, y compris si la saisie contenait leur forme pleine largeur. SQL paramétré, filtre du profil et des suppressions, curseur de pagination et limite de 50/100 résultats préservés.

## Exécution

Fonction SQLite scalaire `manga_search`, déterministe et accessible aux requêtes directes seulement, enregistrée à chaque connexion par le repository. Recherche et comptage s’exécutent dans l’isolate de stockage. Aucune migration ou réécriture des titres/outbox/exports ; aucune dépendance nouvelle. Une liste sans requête conserve son parcours simple, sans normaliser chaque titre.

Une requête filtrée parcourt actuellement les titres locaux : pas d’index de recherche plein texte ajouté à ce stade. Le périmètre est la bibliothèque de 10 000 fiches, pas le retrieval d’un catalogue de centaines de milliers d’œuvres. Le futur index de catalogue et le normalizer de matching restent des tâches séparées.

## Vérifications

Quatre tests supplémentaires : accents composés/décomposés et homonymes conservés ; ligatures, typographie, pleine largeur et suffixes distincts ; wildcards et suppressions ; recherche et pagination sur fixture déterministe de 10 000 fiches. Le test vérifie que les commandes privées restent identiques octet pour octet après recherche. Les anciennes protections contre l’injection SQL restent testées.

Mesure WSL isolée : une requête de préchauffage puis 20 requêtes complètes, chacune avec création d’isolate/connexion, page et comptage ; p95 au rang 19/20 = 140,35 ms, maximum 153,43 ms, RSS du processus observé ensuite 152 256 512 octets. Résultats : 100 fiches trouvées, deux pages de 50 disjointes. Ce n’est ni un engagement de latence, ni une mesure de téléphone, ni un pic de mémoire. Les tests/compilations concurrents peuvent augmenter ces chiffres.

LOC-006 reste IN_PROGRESS : cette tranche livre la recherche sur les titres principaux. Titres alternatifs/projection de catalogue, traitement Unicode complet et recette native interactive restent à réaliser. Les résultats finaux d’analyse/tests/build figurent dans TASKS.

Validation finale : analyse sans problème, 50 tests Flutter réussis sous WSL et Windows natif, 30 tests serveur et scénario HTTP connecté (imports, restauration et convergence) réussis. APK debug compilé en 93,7 s ; build Windows en 56,0 s pendant les contrôles concurrents. Le premier contrôle de fenêtre après cinq secondes était non concluant ; contrôle séparé ensuite concluant après 4 526 ms, fenêtre répondante et fermeture normale code 0. Aucun correctif applicatif déduit de ce seul délai. Mesure Windows dans le jeu de tests avec autres tâches concurrentes : p95 289,91 ms, maximum 291,42 ms, RSS observé après traitement 143 953 920 octets ; ce n’est pas un benchmark comparatif des OS. Avertissements MSB8029 liés à la copie TEMP, pas d’erreur ATL.

Les parcours de sélection de fichiers et la convergence interactive sur deux appareils physiques restent à exercer. Aucun push, run GitHub ou compte de production ajouté à cette recette.
