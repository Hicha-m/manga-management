# Suivi AniList et recherche de titres

Ajouté le 23 décembre 2026. Parcours visé : lire sur PC dans le navigateur, sans rien saisir dans l’app.

1. L’extension [MAL-Sync](https://github.com/MALSync/MALSync) reconnaît le chapitre lu (comix.li et d’autres sites) et le note sur AniList.
2. L’app lit la liste AniList et met la bibliothèque à jour.

## Utilisation

Bouton **Suivi AniList** de la bibliothèque, puis pseudo AniList. Le profil doit être public ; aucun mot de passe ni jeton n’est demandé. La liste est relue à l’ouverture, au retour dans l’app et au plus une fois toutes les deux minutes tant qu’elle est ouverte. Le bouton **Synchroniser** force la lecture.

L’app n’écrit jamais sur AniList : une correction faite dans l’app reste dans l’app.

## À quoi sert l’app

- **Reprendre une lecture** : grille des couvertures, lectures récentes en premier, fiche avec résumé et bouton qui cherche le titre sur comix.li.
- **Garder une copie** : la bibliothèque et les couvertures déjà vues restent sur le PC, même si AniList est inaccessible. L’export produit un fichier de sauvegarde.
- **Chercher** : dans sa liste, y compris par titre alternatif, et dans tout le catalogue à l’ajout.

MAL-Sync reste l’outil pour noter les chapitres. Aucun compte n’est nécessaire : la connexion au serveur, qui n’est pas en ligne, n’apparaît que dans les versions de développement.

Les informations publiques (couverture, résumé, genres, total de chapitres) viennent d’AniList à chaque lecture, ou de MangaBaka à l’ajout. Elles sont dans la table locale `entry_details` (migration v5 → v6), hors synchronisation et hors sauvegarde.

## Règles de fusion

- Rapprochement par identifiant MAL ou AniList seulement, jamais par titre. Les imports Comick et MAL portent déjà ces identifiants. Une fiche saisie à la main sans passer par le catalogue n’en a pas : elle peut coexister avec celle d’AniList.
- Première rencontre d’une œuvre : la plus grande progression gagne (ADR-022). Le statut distant n’est repris que si AniList est en avance.
- Ensuite, seul un **changement** distant compte. Il s’applique s’il est plus récent que la dernière saisie locale du même champ, y compris à la baisse. Changer le titre d’une fiche ne bloque pas sa progression.
- Fiche supprimée dans l’app : elle ne revient pas. Œuvre retirée d’AniList : la fiche locale reste.
- Œuvre liée à plusieurs fiches : aucune n’est modifiée, l’écran le signale.
- Changer de pseudo repart de zéro pour la comparaison ; se reconnecter avec le même pseudo conserve les corrections.

L’état observé (`tracker_state`) et le pseudo (`tracker_account`) sont locaux à l’appareil : migration SQLite v4 → v5. Fiches, opérations et état sont écrits dans une seule transaction.

## Catalogue

**Ajouter une œuvre → Chercher dans le catalogue** interroge [MangaBaka](https://mangabaka.org) à la demande. La fiche créée porte les identifiants MAL/AniList, donc AniList la retrouve ensuite.

La copie complète du catalogue (environ 310 000 séries, 200 Mo compressés par jour) a été écartée : lourde sur téléphone, et la recherche en ligne couvre le besoin. Limite documentée : 30 recherches par minute. Données CC BY-NC-SA 4.0, usage non commercial, attribution affichée dans la fenêtre de recherche.

## Linux

`flutter build linux --release` (paquets `libgtk-3-dev` et `libsecret-1-dev`), puis `linux/install.sh` copié à côté du binaire installe l’app dans `~/.local/opt/manga-management` avec une entrée de menu.

Bibliothèque système requise : `libGLESv2.so.2` (paquet `libgles2` sous Ubuntu, `libglvnd-gles` sous Fedora). Sans elle, l’app plante avant d’afficher sa fenêtre ; constaté sous Ubuntu 26.04 le 27 décembre 2026. `install.sh` la vérifie.

Le trousseau système n’est interrogé que si un compte a déjà été utilisé sur l’appareil, et après l’affichage de la fenêtre : un trousseau verrouillé ou muet empêchait toute fenêtre d’apparaître. Messages du dernier lancement : `~/.cache/manga-management.log`.

## Limites

- Les échanges avec AniList et MangaBaka sont testés avec des réponses simulées. **Aucun appel réel n’a encore été vérifié** : les deux sites étaient inaccessibles depuis l’environnement de développement.
- MAL-Sync ne gère pas MangaUpdates et ne reconnaît que ses propres sites.
- AniList ne compte que des chapitres entiers.
