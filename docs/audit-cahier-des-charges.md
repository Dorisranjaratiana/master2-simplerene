# Audit du dépôt au regard du cahier des charges v2.1

| Information | Valeur |
| --- | --- |
| Document audité | AXΨL Platform – Cahier des charges fonctionnel et technique, v2.1 |
| Dépôt | master2-simplerene, branche `design-pro`, commit `6801c2c` |
| Date | 11 décembre 2026 |
| Livrable | Phase 0, section 4.6 du cahier : rapport d'audit du dépôt existant |
| Auteur | RANJARATIANA Doris Michel |

## 1. Méthode

L'audit compare chaque exigence de priorité M au code de la branche `design-pro`. Il s'appuie sur :
- la lecture des classes Pharo ;
- les routes du serveur ;
- l'application Web ;
- les tests automatisés.

Les tests n'ont pas été relancés pour cet audit : la dernière exécution de la CI sur ce commit est verte (tests Pharo et tests Web).

Chaque élément reçoit un des quatre états demandés par la section 4.6 :

| État | Sens |
| --- | --- |
| Inexistant | Aucun code |
| Partiel | Une partie de l'exigence est faite, ou elle est faite avec d'autres réglages |
| Opérationnel | Fait, sans test automatisé qui le vérifie |
| Testé | Fait et vérifié par un test automatisé exécuté en CI |

« À vérifier » signale un point que la lecture du code n'a pas permis de trancher.

## 2. Synthèse

Le cahier des charges est écrit comme si le projet partait de zéro. Or le dépôt réalise déjà, avec des tests, la plus grande partie des modules du MVP :
- 13 modules sur 15 sont opérationnels ou testés ;
- 1 est partiel : 11 Documents ;
- 1 est inexistant : 12 Notifications.

Les manques qui bloquent le MVP sont peu nombreux mais structurants :
1. ~~Les champs sont identifiés par leur libellé, pas par un identifiant stable (EX-04-03).~~ Fait : voir le module 04.
2. ~~Un dossier ne garde pas la version du modèle qui l'a créé (EX-08-03).~~ Fait : voir le module 08.
3. ~~Le circuit n'a pas d'état « En correction ».~~ Fait : voir le module 10.
4. Il n'y a pas de notifications internes (EX-12-01, EX-12-02).
5. Les modifications Ψ s'appliquent directement, sans brouillon, sans justification ni analyse d'impact (EX-07-02, EX-07-08).

## 3. Corrections à apporter au cahier des charges (v2.2)

| Section | Le cahier dit | Constat | Correction proposée |
| --- | --- | --- | --- |
| 4 et 4.1 | SimpleRene et Spec-Form « non retrouvés » | Les deux sont chargés par `BaselineOfAXPL` et la CI les fait tourner sur Pharo 13 à chaque version | État « Vérifié », preuve : CI du dépôt |
| 4.1 | Commander2 à confirmer | Utilisé par l'interface de bureau (`AXPL-UI`) et testé | État « Vérifié » |
| 4.1 | Teapot et NeoJSON à valider | Ils servent toute l'application Web (environ 140 routes) | État « Vérifié » ; restent à faire : TLS par proxy inverse et test de charge |
| 4.5 | Prototype en 8 démonstrations à produire | Les 8 points sont déjà démontrés par le dépôt (voir 3.1) | Marquer le prototype comme réalisé |
| 14.1 D-02 | Décision ouverte | SimpleRene et Spec-Form sont utilisés | D-02 prise : on les garde |
| 14.1 D-01 | PostgreSQL proposé | Le dépôt enregistre des fichiers STON avec une écriture sûre (fichier temporaire puis remplacement), et non l'image Pharo | Garder les fichiers pour le pilote ; PostgreSQL en 1.0 derrière une couche de dépôts (voir 7) |
| 3.1 | 7 rôles | Le dépôt a 5 rôles, plus l'administrateur de la plateforme | Voir 3.2 |
| 13.5 | 623 jours-personnes depuis zéro | Une grande partie des lots est faite | Recalculer à partir des écarts de la section 5 |
| 10.5 | Argon2id | Argon2id n'existe pas en Pharo ; PBKDF2-HMAC-SHA256 est en place, et EX-01-02 l'accepte | Indiquer PBKDF2 comme choix retenu |

### 3.1. Les huit démonstrations de la section 4.5

| N° | Démonstration | Où dans le dépôt |
| --- | --- | --- |
| 1 | Chargement dans une image Pharo 13 propre | `BaselineOfAXPL`, job Pharo de la CI |
| 2 | Création et description d'un formulaire | Studio Web, `AXPLDomain`, `AXPLStudioTest` |
| 3 | Évaluation d'une règle déclarative | Conditions de champ et contrôles entre champs, `AXPLRulesTest` |
| 4 | Affichage aux niveaux Simple, Base, Expert | `AXPLFramework`, `AXPLFrameworkTest` |
| 5 | Explication produite par la règle active | `AXPLExplanationTest`, route `psi/explain` |
| 6 | Modification d'un modèle sans redémarrage | `AXPLReflexivityEngine`, routes `psi/*` |
| 7 | Persistance et relecture d'une version | `GET /api/domains/<id>/versions/<n>` |
| 8 | Même logique métier depuis l'API Web | `AXPLWebServer` appelle `AXPLFramework`, comme l'interface de bureau |

### 3.2. Correspondance des rôles

| Rôle du cahier | Rôle du dépôt | Écart |
| --- | --- | --- |
| Super administrateur | Administrateur de l'organisation de la plateforme | Pas d'accès exceptionnel justifié et limité dans le temps (AC-04) |
| Administrateur d'organisation | administrateur | — |
| Expert | concepteur | — |
| Gestionnaire | agent | L'agent cumule Gestionnaire et Utilisateur |
| Validateur | valideur | — |
| Utilisateur | agent | Voir Gestionnaire |
| Lecteur | lecteur | — |

Un compte a un seul rôle et appartient à une seule organisation. Le cahier prévoit plusieurs rôles cumulés et plusieurs organisations par compte (section 3).

## 4. Inventaire du dépôt

| Package | Classes | Contenu |
| --- | --- | --- |
| AXPL-Descriptions | 15 | Types de champs propres à AXΨL, au-dessus de SimpleRene |
| AXPL-Core | 19 | Moteur : domaines, niveaux, explications, Ψ, circuits, modèles, assistant |
| AXPL-SpecForm, AXPL-UI | 3 + 16 | Interface de bureau Spec2, commandes Commander2 |
| AXPL-Json | 1 | Sérialisation des descriptions |
| AXPL-Web | 15 | Serveur Teapot, comptes, sessions, organisations, journal, circuits, portail |
| AXPL-Examples, AXPL-Scenarios | 2 + 1 | Exemples et scénario de démonstration |
| AXPL-Tests, AXPL-Web-Tests, AXPL-SpecForm-Tests | 20 + 17 + 1 | Tests SUnit |
| web/ | — | Application Web (HTML, CSS, JavaScript sans framework), tests Playwright |

Qualité mesurée par la CI à chaque version :
- environ 360 tests SUnit (smalltalkCI) ;
- environ 160 tests Playwright, exécutés sur ordinateur (1440 px) et sur téléphone (Pixel 7) ;
- contrôle d'accessibilité axe (WCAG 2.1 et 2.2 AA) ;
- mesures Lighthouse avec seuils ;
- validation HTML, ESLint et contrôle des traductions.

## 5. État par module

### 5.1. Vue d'ensemble

| Module | État | Principal écart pour le MVP |
| --- | --- | --- |
| 01 Authentification | Testé | Lien de réinitialisation par e-mail |
| 02 Organisations | Testé | Un rôle et une organisation par compte ; isolation à tester sur tous les points d'accès |
| 03 Tableau de bord | Testé | Délai moyen de traitement à vérifier |
| 04 Studio | Testé | Brouillon de modèle (un seul actif, conflit d'édition signalé) |
| 05 Adaptation (A) | Testé | Niveau préféré et niveau maximal par compte |
| 06 Explicabilité (X) | Testé | Lien entre l'explication et la règle et sa version |
| 07 Réflexivité (Ψ) | Testé | Brouillon, justification, analyse d'impact, contrôle optimiste |
| 08 Versions | Testé | Versions numérotées et scellées, lien entre le dossier et sa version, matrice de compatibilité, migrations, valeurs non reprises et modèle archivé sont faits |
| 09 Dossiers | Testé | Révision, suppression logique |
| 10 Circuits | Testé (circuit linéaire) | État « En attente de validation » (une étape de transmission au validateur) |
| 11 Documents | Partiel | Documents figés et numérotés (1.0) |
| 12 Notifications | Inexistant | Centre de notifications interne |
| 13 Recherche et export | Testé | Import CSV (S) |
| 14 Audit | Testé | Chaîne d'empreintes (S), pseudonymisation |
| 15 Administration | Opérationnel | Sauvegarde automatique, mode maintenance |

### 5.2. Module 01 – Authentification et comptes

| Exigence | État | Constat |
| --- | --- | --- |
| EX-01-01 Création de compte | Testé | Par l'administrateur ; le premier compte est créé par l'écran d'installation. Identifiant unique, mais c'est un identifiant de connexion et non une adresse e-mail |
| EX-01-02 Mot de passe haché | Testé | PBKDF2-HMAC-SHA256 avec un sel par compte, jamais dans le journal. Minimum de 12 caractères |
| EX-01-03 Session | Testé | Jeton aléatoire de 256 bits, conservé sous forme d'empreinte, cookie HttpOnly et SameSite=Strict. Fin après 30 min d'inactivité et 12 h au total. L'attribut Secure dépend du proxy HTTPS |
| EX-01-04 Blocage | Testé | Blocage de 15 min après 5 échecs, même message que le compte existe ou non |
| EX-01-05 Lien de réinitialisation | Inexistant | L'administrateur réinitialise et le compte doit changer son mot de passe ; pas de lien par e-mail (pas de SMTP) |
| EX-01-06 Désactivation | Testé | Les sessions sont fermées et les données gardées |
| EX-01-07 Profil et sessions | Partiel | Langue, mot de passe, liste et fermeture des sessions ; pas de niveau préféré |

### 5.3. Module 02 – Organisations

| Exigence | État | Constat |
| --- | --- | --- |
| EX-02-01 Création et archivage | Testé | Création, modification et suspension ; la suspension ferme les sessions. Lecture seule après archivage à vérifier |
| EX-02-02 Isolation | Partiel | Chaque organisation a son répertoire de données, de comptes, de paramètres et de journal (`testChaqueOrganisationASesPropresDonnees`). La suite de tests demandée, sur deux organisations et pour tous les points d'accès (export, recherche, journal), reste à écrire |
| EX-02-05 Paramètres par organisation | Testé | `testLesParametresDeLOrganisation` |

### 5.4. Module 04 – Studio

| Exigence | État | Constat |
| --- | --- | --- |
| EX-04-01 Création d'un formulaire | Testé | Studio Web avec sections et champs, bibliothèque de modèles, assistant |
| EX-04-02 Types de champs | Testé | Texte, nombre, montant, date et heure, e-mail, téléphone, liste, choix multiple, case à cocher, pièce jointe, signature, champ calculé, tableau (champ répétable), référence |
| EX-04-03 Identifiant stable | **Testé** | Avant : partiel (une clé technique, mais égale au premier libellé). Désormais, chaque champ nouveau reçoit un UUID qui ne change plus ; un identifiant inconnu est refusé. Les dossiers rangent leurs valeurs avec l'identifiant de leur champ. Un renommage est suivi par les conditions, les calculs, les contrôles, les recopies et les références des autres documents. Les règles citent encore les champs par libellé, réécrit à chaque renommage. Limites : les colonnes d'un tableau et les champs Ψ d'un dossier n'ont pas d'identifiant ; les documents plus anciens gardent leurs clés égales au premier libellé |
| EX-04-04 Édition | Testé | Palette, glisser-déposer, duplication, aperçu. Alternative au clavier, annulation dans le studio et sauvegarde automatique à vérifier |
| EX-04-05 Suppression contrôlée | Testé | Un champ peut être désactivé. Un modèle qui a des dossiers ne peut pas être supprimé. La matrice de compatibilité refuse de supprimer un champ qui a des données, même dans un dossier verrouillé, et propose de le désactiver (`testSupprimerUnChampRempliEstRefuse`) |
| EX-04-06 Brouillon, publié, archivé | Partiel | Publié et archivé (EX-08-07) ; pas de brouillon de modèle : chaque enregistrement crée directement une version en service |
| EX-04-07 Langage de règles | Partiel | Une condition par champ (champ, opérateur, valeur ; effet : visible ou obligatoire), plus des contrôles entre champs (« Date de fin » ≥ « Date de début »). Pas de ET, OU ni NON, pas de détection de cycles. Aucun code évalué |
| EX-04-08 Règles évaluées côté serveur | Testé | Le serveur réévalue les conditions et les contrôles à l'enregistrement (`AXPLRulesTest`) |

### 5.5. Module 05 – Adaptation (A)

| Exigence | État | Constat |
| --- | --- | --- |
| EX-05-01 Niveau et condition | Testé | Niveau minimal du champ et condition de visibilité |
| EX-05-02 Niveau préféré et maximal | Inexistant | Le niveau se choisit dans l'interface ; le compte n'a ni préférence ni maximum |
| EX-05-03 Aucune perte au changement de niveau | Testé | Les valeurs sont gardées indépendamment de l'affichage |
| EX-05-04 et EX-05-09 Obligatoire en Simple | À vérifier | Aucune règle du moteur trouvée qui impose ce niveau à la publication |
| EX-05-06 Pourquoi un champ est masqué | Testé | Explication de la cause : niveau, ou condition |
| EX-05-07 Permissions indépendantes du niveau | Testé | Les droits dépendent du rôle (`AXPLWebAccessTest`) |

### 5.6. Modules 06, 07 et 08 – Explicabilité, Ψ, versions

| Exigence | État | Constat |
| --- | --- | --- |
| EX-06-01 et EX-06-02 Explications tirées du modèle | Testé | Les explications sont calculées à partir des descriptions actives (`AXPLExplanationTest`) |
| EX-06-03 Recalcul après Ψ | Testé | Diffusion en direct aux pages ouvertes (`AXPLLive`) |
| EX-06-08 Identifiant et version de la règle | Inexistant | Dépend de EX-04-03 et du module 08 |
| EX-07-01 Opérations Ψ | Testé | Créer, renommer, changer le niveau, retirer, expliquer, annuler, trace |
| EX-07-02 Brouillon avant publication | Inexistant | Les opérations s'appliquent directement |
| EX-07-03 Trace de chaque opération | Partiel | Trace Ψ et journal (avant, après, auteur, date) ; pas de justification |
| EX-07-05 Annulation tracée | Testé | L'annulation est une opération du journal |
| EX-07-06 Contrôle optimiste | Inexistant | Deux experts ne sont pas avertis |
| EX-07-07 Saisie pendant une publication | À vérifier | La diffusion en direct existe ; il n'y a ni choix de version ni liste des conflits |
| EX-08-01 Versions numérotées | Testé | Chaque enregistrement publie une version numérotée, sans trou ni doublon ; la version actuelle a son numéro (`GET /api/domains/<id>/versions`) |
| EX-08-02 Empreinte SHA-256 | Testé | Chaque version est scellée par l'empreinte SHA-256 de sa description canonique ; une version altérée est signalée et ne se restaure plus |
| EX-08-03 Dossier lié à sa version | **Testé** | Un dossier verrouillé garde la version avec laquelle il a été soumis (test « identique après trois publications ») ; un brouillon suit la version actuelle, et son passage d'une version à l'autre est noté dans son historique |
| EX-08-04 Anciennes versions | Testé | Consultation, différences et restauration, avec auteur, date et note de version |
| EX-08-08 Historique de migration | Testé | Chaque passage d'un dossier d'une version à l'autre est noté champ par champ (repris, modifié, non repris), daté avec la personne à l'enregistrement, et résumé dans l'historique (`GET /api/dossiers/<id>/migrations`) |
| EX-08-09 Valeurs non reprises | Testé | Une valeur sans place dans la nouvelle version est gardée dans le dossier et montrée dans le panneau *Valeurs non reprises* (copier, ignorer) ; ignorée, elle reste dans le fichier |
| EX-08-06 Migration des brouillons | Testé | Un brouillon (ou un dossier rejeté) passe seul à la nouvelle version si la matrice le permet pour lui, sinon à sa demande (bandeau du dossier) ; soumis, en validation, validé ou archivé : jamais migré (test pour chaque état) |
| EX-08-10 Matrice de compatibilité | Testé | `AXPLCompatibility` classe chaque modification avant publication, seule source ; RP refusé avec explication, justification exigée pour une modification à risque, toute modification absente de la matrice refusée ; analyse d'impact dans le Studio |
| EX-08-07 Modèle archivé | Testé | Un document archivé refuse les nouveaux dossiers (création et copie) et toute nouvelle version ; ses dossiers restent lisibles, suivent leur circuit et s'exportent. L'archivage ne publie pas de version, survit au redémarrage, est dans la sauvegarde et au journal ; on peut désarchiver (`AXPLModelArchiveTest`, test de bout en bout) |

### 5.7. Modules 09 et 10 – Dossiers et circuits

| Exigence | État | Constat |
| --- | --- | --- |
| EX-09-01 Brouillon incomplet, soumission complète | Testé | La transition « Soumettre » exige un dossier complet |
| EX-09-02 Données du dossier | Partiel | Organisation, modèle, statut, soumis par, responsable, données ; pas de version de modèle ni de référence au format ORG-AAAA-NNNNNN |
| EX-09-03 Modification selon le statut | Testé | Un dossier verrouillé par son statut refuse toute écriture (409) |
| EX-09-04 Suppression logique | Inexistant | La suppression est définitive, mais refusée quand le statut verrouille le dossier |
| EX-09-06 Réaffectation tracée | Testé | Un responsable unique : celui qui prend en charge, demande une correction, ou à qui le dossier est confié. Il est seul, avec un administrateur, à traiter le dossier et à le réaffecter, jamais à la personne qui l'a soumis ni à un compte qui ne valide pas. Chaque affectation est dans l'historique (ancien et nouveau responsable, auteur, date, motif) et au journal (`testReaffecterUnDossierLaisseUneTrace`, test de bout en bout) |
| EX-09-07 Pièces jointes | Testé | Vrai type vérifié par la signature du fichier (PDF, PNG, JPEG, WebP), taille limitée |
| EX-09-08 Historique | Testé | Journal du dossier : statuts, données, commentaires |
| EX-09-10 Contrôle optimiste par révision | Inexistant | — |
| EX-10-01 Transitions refusées | Testé | Seules les transitions du circuit sont permises ; toutes les paires d'états sont vérifiées (`testToutesLesPairesDEtats`) |
| États du circuit | Partiel | Brouillon, Soumis, En validation, En correction, Validé, Rejeté, Archivé, et retrait d'une soumission. « Demander une correction » (motif obligatoire) rend le dossier modifiable à la personne qui l'a soumis ; « Renvoyer » (dossier complet) le remet en validation chez le même responsable. Il manque « En attente de validation » |
| EX-10-02 Trace de chaque transition | Testé | Auteur, date, commentaire ; commentaire obligatoire quand le circuit l'exige |
| AC-03 Séparation des tâches | Testé | Personne, administrateur compris, ne prend en charge, ne valide ni ne rejette un dossier qu'il a soumis |
| EX-10-03 Circuit configurable par formulaire | Inexistant | Un seul circuit commun |
| EX-10-04 Circuit figé par version | Inexistant | Dépend du module 08 |

### 5.8. Modules 11 à 15

| Exigence | État | Constat |
| --- | --- | --- |
| EX-11-04 Aperçu et impression A4 | Testé | Aperçu A4 avec en-tête et logo ; PDF par l'impression du navigateur |
| EX-11-05 Téléchargement contrôlé | Testé | Toute lecture de fichier passe par une route protégée |
| EX-12-01 et EX-12-02 Notifications internes | **Inexistant** | — |
| EX-13-01 Recherche dans le périmètre | Testé | `AXPLSearchTest` |
| EX-13-03 et EX-13-04 Export CSV sûr | Testé | Formules neutralisées (`testLesCellulesCsvSontSures`), export noté au journal |
| EX-14-01 à EX-14-03 Journal d'audit | Testé | Ajout seul, refus inclus, sans mot de passe, un fichier par mois (`AXPLJournalTest`) |
| EX-14-07 Durée de conservation | Inexistant | Pas de purge |
| EX-15-01 et EX-15-02 Paramètres et droits | Testé | `AXPLSettingsTest`, droits par rôle |
| EX-15-04 et EX-15-05 Sauvegarde et restauration | Partiel | À la demande, testées ; pas de sauvegarde quotidienne automatique, pas de chiffrement |
| EX-15-08 Mode maintenance | Inexistant | — |
| EX-15-09 Migrations versionnées | Partiel | Les fichiers portent un format et un numéro de version ; pas de scripts de migration |

### 5.9. Sécurité et API

| Exigence | État | Constat |
| --- | --- | --- |
| SEC-01 et AC-01 Refus par défaut, contrôle serveur | Testé | Chaque route a une permission (`requiredPermissionFor:`, `AXPLWebAccessTest`) |
| SEC-04 XSS | Testé | Politique CSP stricte (aucun script ni style en ligne), échappement des sorties |
| SEC-05 et EX-API-02 CSRF | Partiel | Cookie SameSite=Strict, et tout POST sans JSON est refusé (415). Pas de jeton anti-CSRF : c'est un choix à documenter |
| SEC-06 Fichiers | Partiel | Vrai type et taille vérifiés, lecture protégée ; pas d'antivirus |
| SEC-08 Secrets | Opérationnel | Aucun secret dans le dépôt |
| SEC-10 et EX-API-06 Limitation de débit | Partiel | Sur la connexion seulement |
| EX-API-01 Préfixe /api/v1 | Inexistant | Les routes sont sous /api |
| EX-API-03 Format d'erreur unique | Partiel | Message d'erreur en JSON et codes HTTP ; pas de code applicatif ni d'identifiant de corrélation |
| EX-API-04 404 pour une autre organisation | À vérifier | — |
| NF-02 Responsive | Testé | Playwright sur ordinateur et téléphone ; les tailles de 360 et 768 px restent à ajouter |
| NF-03 Accessibilité | Testé | axe sur chaque écran, en clair et en sombre |
| NF-09 Navigateurs | Partiel | Chromium seulement ; Firefox et WebKit à ajouter |
| NF-10 Français et anglais | Testé | Contrôle automatique qu'aucun texte n'est sans traduction |

## 6. Écarts de réglage

Ces écarts relevaient de valeurs à changer, pas de fonctions à construire. Ils sont corrigés depuis l'audit, avec leurs tests :

| Réglage | Avant | Cahier, appliqué | Où |
| --- | --- | --- | --- |
| Longueur minimale du mot de passe | 8 | 12 | `AXPLPassword class >> problemWith:login:` |
| Durée du blocage | 5 min | 15 min | `AXPLAccounts class >> lockDuration` |
| Inactivité avant expiration | 2 h | 30 min | `AXPLSession class >> idleTimeout` |
| Séparation des tâches | Exception pour l'administrateur | Aucune exception | `AXPLWorkflowStore >> ruleProblemOf:flow:by:` |

## 7. Recommandations

À ne pas suivre pour le pilote, et à reporter en 1.0 :
- **PostgreSQL (D-01).** Ce serait réécrire le stockage. Pour le pilote, il vaut mieux isoler les fichiers derrière une couche de dépôts. Le changement de base de données pourra ensuite se faire sans toucher au reste.
- **Argon2id.** PBKDF2 est en place et accepté par EX-01-02.
- **Plusieurs images Pharo, OpenAPI, chaîne d'empreintes du journal.** Ce sont des exigences S ou de la version 1.0.

Ordre proposé pour les manques M du MVP :

| Ordre | Chantier | Exigences |
| --- | --- | --- |
| 1 | ~~Identifiant stable (UUID) pour chaque champ~~ fait ; les modèles et dossiers existants restent lisibles sans migration | EX-04-03 |
| 2 | ~~Chaque dossier lié à sa version, version figée avec son empreinte~~ fait | EX-08-02, EX-08-03 |
| 3 | ~~Circuit : « En correction » avec motif, réaffectation tracée~~ fait | EX-10-01, EX-09-06 |
| 4 | Centre de notifications internes | EX-12-01, EX-12-02 |
| 5 | Ψ par brouillon, avec justification, analyse d'impact et contrôle optimiste | EX-07-02, EX-07-06, EX-07-08 |
| 6 | Suite de tests d'isolation sur deux organisations | EX-02-02, SC-06 |

## 8. Points à vérifier

- EX-02-01 : une organisation suspendue est-elle en lecture seule ?
- EX-04-04 : le glisser-déposer du studio a-t-il une alternative au clavier ? Y a-t-il une sauvegarde automatique ?
- EX-05-09 : peut-on publier un champ obligatoire réservé au niveau Base ou Expert ?
- EX-07-07 : que voit un utilisateur en cours de saisie quand un expert retire un champ ?
- EX-API-04 : un objet d'une autre organisation répond-il 404 ou 403 ?
- EX-03-01 : le tableau de bord donne-t-il le délai moyen de traitement ?
