# Glossaire

| Terme | Sens dans ce projet |
| --- | --- |
| Œuvre / Work | Identité canonique du catalogue ; un type unique |
| Source | Fournisseur de catalogue et/ou tracker, capacités distinctes |
| SourceWork | Enregistrement externe identifié par source + external_id |
| Bibliothèque | Entrées privées d'un utilisateur, pas catalogue global |
| LibraryEntry | Relation privée/provisoire avec progression et statut |
| Entrée provisoire | Titre/progression consultables avant matching canonique |
| Progression | Position personnelle de lecture |
| Sortie / release | Chapitre/volume publié observé ; distinct de progression |
| Scope de numérotation | Convention/édition dans laquelle positions sont comparables |
| Initialisation | Agrégation baseline limitée d'une nouvelle entrée |
| MAX initial | Plus grand chapitre comparable avant fermeture baseline |
| Dernière modification | Changement ordonné après initialisation ; peut réduire valeur |
| Révision | Ordre logique serveur, pas une heure réelle mondiale |
| Causalité | Un changement est construit après connaissance d'un précédent |
| Outbox | Opérations locales durables à envoyer/rejouer |
| Tombstone | Preuve versionnée de suppression pour autres appareils |
| Curseur | Position opaque dans un feed/pagination autorisé |
| Bootstrap | Chargement initial cohérent d'une projection distante |
| Snapshot | Ensemble figé/versionné d'entrées réellement utilisées |
| RAW | Données source utiles immuables, avant transformations |
| Observation | Vérification/fetch dans le temps, même si contenu inchangé |
| Hash | Empreinte d'octets définis ; intégrité/identité, pas vérité |
| Pipeline | Suite de transformations avec versions/config |
| Run | Exécution concrète avec inputs, outputs et environnement |
| Manifest | Description versionnée des éléments nécessaires au replay |
| Processed | Sortie dérivée distincte du RAW |
| Selected | Candidat actuellement utilisé avec règle et raison |
| Provenance | Liens résultat → traitements → entrées → sources |
| Idempotence | Répéter une opération ne double pas son effet publié |
| Déterminisme | Même calcul/environnement donne même résultat selon garantie |
| Reproductibilité | Possibilité de rejouer exactement ou sous tolérance explicite |
| Seed | Paramètre de hasard contrôlé ; insuffisant seul pour tout replay |
| Matching | Proposition/confirmation d'identité entre enregistrements |
| Fusion | Réunion de deux identités canoniques ; différente d'un binding |
| Score | Valeur de ranking technique ; pas forcément probabilité |
| Worker | Exécuteur interchangeable de jobs compatibles |
| Job | Travail durable attribué par serveur |
| Lease | Droit temporaire de travailler/rendre un job |
| Heartbeat | Renouvellement/confirmation périodique de présence |
| Fencing | Invalidation des anciens détenteurs par génération/token |
| Dead-letter | Job non retraité automatiquement après échecs bornés |
| Batch | Lot borné, dimensions temps/éléments/octets à préciser |
| Stale-while-revalidate | Afficher l'existant, rafraîchir en arrière-plan |
| Tier list | Liste avec catégories ordonnées et items ordonnés |
| Top / liste classée | Liste de rangs sans catégories imposées |
| Tag | Descripteur d'œuvre, canonique ou personnel selon propriétaire |
| Note globale | Texte privé libre, sans plage obligatoire |
| Note spécifique | Texte privé situé sur position/plage |
| Frontière de spoiler | Maximum de contenu révélé explicitement documenté |
| Embedding | Représentation vectorielle versionnée d'un contenu |
| RAG | Retrieval de contexte puis réponse générée ancrée dans ces données |
| RPO | Perte de données temporelle maximale visée après incident |
| RTO | Délai de remise en service visé |
| ADR | Enregistrement d'une décision d'architecture |
| MVP | Première livraison utile, pas totalité de vision future |
