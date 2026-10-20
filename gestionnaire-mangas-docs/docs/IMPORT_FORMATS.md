# Formats d’import examinés — 20 octobre 2026

Analyse structurelle des sept fichiers privés fournis dans `.file/`, en lecture seule avec Python standard (csv, json, ElementTree). Aucun import dans l’application, appel fournisseur, fusion d’œuvres ou modification des fichiers sources. Les fichiers privés et leurs contenus ne sont pas à versionner. Les nombres ci-dessous caractérisent ces échantillons, pas tous les exports de leurs fournisseurs.

## Inventaire et mapping proposé

| Échantillon | Structure observée | Volume | Données exploitables / précautions |
| --- | --- | --- | --- |
| `1manga.txt` | Texte délimité par `;`, sans en-tête | 2 lignes | Colonnes titre et chapitre ; ne pas perdre la première ligne en la traitant comme un en-tête. Pas d’ID, statut ni date ; titre seul insuffisant pour fusionner. |
| `comick_list_1754858655523.txt` | Tableau JSON malgré l’extension TXT | 916 objets | Métadonnées `md_comics`, progression candidate `md_chapters.chap`, volume séparé, `type` numérique, score, dates `created_at` et `read_at`. 72 objets sans `md_chapters`. Ne pas utiliser `last_chapter` du catalogue comme progression personnelle. |
| `comick-mylist-2025-09-26.csv` | CSV avec en-tête | 915 lignes | `hid`, `title`, `type`, `rating`, `read`, `last_read`, `synonyms`, `mal`, `anilist`, `mangaupdates`. `read` = progression candidate, vide dans 76 lignes ; `type` porte Reading/Completed/Dropped, donc statut de lecture et non type d’œuvre. |
| `comick-mylist-2025-09-26-mal.xml` | XML `myanimelist/manga` | 716 entrées | `manga_mangadb_id`, `manga_title`, `my_read_chapters`, `my_read_volumes`, `my_status`, score/tags/commentaires privés. Totaux `manga_chapters` et `manga_volumes` tous à zéro dans cet export : ne pas les confondre avec progression ni preuve de publication achevée. |
| `mangalist_1792530088_-_7815313.xml` | XML `myanimelist/manga` | 716 entrées | Même famille MAL, champs additionnels facultatifs. Progression personnelle dans `my_read_chapters`, volumes conservés séparément ; totaux catalogue distincts. |
| `animelist_1792530085_-_7815313.xml` | XML `myanimelist/anime` | 565 entrées | `series_animedb_id`, `series_title`, `my_watched_episodes`, `my_status`. Ce sont des épisodes d’anime : extension future confirmée (ADR-024), différée après le MVP. Le MVP doit reconnaître ce format et signaler qu’il n’est pas pris en charge. Plus tard, importer avec unité épisode et identité anime ; ne jamais convertir les épisodes en chapitres. |
| `gdpr_data anilist.json` | Objet JSON GDPR avec section `lists` | 901 entrées de liste | `series_id`, `series_type`, `status`, `progress`, `progress_volume`, score, notes, `created_at`, `updated_at`. Pas de titre dans les objets `lists` observés : prévoir résolution des IDs ou revue, sans titre inventé. `series_type` vaut 1 dans cet échantillon ; sa signification et les codes de statut sont à vérifier avant mapping, sans déduction arbitraire. |

## Dates et règle de convergence

- TXT minimal : aucune date.
- XML MAL : dates de début/fin de lecture, mais aucune date de dernière modification par entrée observée. `update_on_import` est un indicateur, pas un horodatage. Les dates nulles/zéro ne deviennent pas une date valide.
- Comick CSV : `last_read` contient des dates au jour et manque sur 72 lignes. Cela ne prouve pas la dernière modification ; ne pas inventer d’heure ni de fuseau.
- Comick JSON : `created_at` et `read_at` sont présents dans le schéma ; `read_at` manque sur 72 objets. Création et lecture ne prouvent pas la dernière modification de tous les champs.
- AniList : `updated_at` est renseigné pour 230 entrées et nul pour 671. Champ candidat pour une date de modification, dont la sémantique, la précision et le fuseau restent à vérifier avant usage automatique. La date du profil utilisateur ne remplace jamais celle d’une entrée.

En l’absence de date de modification utilisable, appliquer ADR-023 : initialisation MAX des nouvelles entrées comparables ; pour les entrées existantes, conserver l’état et proposer l’application manuelle après preview. Date du fichier, date d’export, date d’import et ordre d’envoi/réception ne désignent pas le gagnant. Une application manuelle confirmée crée une nouvelle modification datée avec sa provenance.

## Identités et périmètre

Conserver séparément les identifiants Comick, MAL et AniList ; les IDs de liste/personne ne sont pas des IDs d’œuvre. Utiliser les liens intersources explicites comme preuves à valider. Les deux XML manga de 716 entrées ne prouvent ni égalité de contenu ni identité avec toutes les lignes CSV/JSON. Les volumes différents des exports ne justifient aucune suppression des entrées absentes.

Les codes numériques Comick/AniList doivent être vérifiés avant mapping. Statuts de lecture, type d’œuvre et statut de publication sont distincts. Les champs inconnus restent signalés, jamais transformés en une valeur par défaut trompeuse.

Le JSON GDPR contient également des données de compte et d’activité. Le futur importeur doit limiter son extraction aux champs utiles de bibliothèque ; e-mail, IP et autres informations de compte ne rejoignent ni le catalogue partagé ni les fixtures. Notes/commentaires/tags personnels restent privés.

## Suite d’implémentation proposée

1. Fixtures synthétiques pour chacune des structures, dont TXT sans en-tête, champs absents, progression vide distincte de zéro, codes inconnus et dates sans fuseau.
2. Parseurs bornés et détection par contenu/structure, pas seulement par extension ; XML sans résolution d’entités externes.
3. Preview des mappings, des types non pris en charge et des changements proposés ; dates candidates explicitement qualifiées.
4. Tests d’idempotence/reprise et de conservation des valeurs existantes sur imports sans date ; aucun commit de fichiers privés.

IMP-001/002 restent TODO. Cette analyse ne livre ni parser applicatif, ni import UI, ni benchmark. Les formats peuvent être préparés séparément des connecteurs réseau de trackers.
