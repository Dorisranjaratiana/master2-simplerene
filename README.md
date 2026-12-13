# Framework AXΨL — Pilotage adaptatif des interfaces

Framework Low-Code pour le pilotage natif des interfaces adaptatives.

## Chargement en une ligne (Pharo 13)

Version de **développement** (branche `integration-simplerene`) : les dernières améliorations, peut changer à tout moment. La version stable figée **v1.0.0** se trouve dans le dépôt `AXPL-Pharo` (voir son README).

Un chargement simple reste **100% côté Pharo** : SimpleRene, les moteurs ①Ψ, l'UI desktop (Spec2, formulaires dessinés par Spec-Form) et l'export JSON, sans toucher à Teapot/NeoJSON ni au serveur HTTP.

```st
Metacello new
    baseline: 'AXPL';
    repository: 'github://Dorisranjaratiana/master2-simplerene:integration-simplerene/src';
    onConflict: [ :ex | ex useIncoming ];
    load.
```

Pour charger en plus la partie web (serveur HTTP `AXPL-Web`, Teapot, NeoJSON) :

```st
Metacello new
    baseline: 'AXPL';
    repository: 'github://Dorisranjaratiana/master2-simplerene:integration-simplerene/src';
    onConflict: [ :ex | ex useIncoming ];
    load: #('web').
```


`onConflict: [ :ex | ex useIncoming ]` : SimpleRene, Teapot et NeoJSON sont épinglés sur un commit précis. Si l'image en contient déjà une autre version (NeoJSON chargé par un autre projet, par exemple), Metacello lève sinon un `MetacelloConflictingProjectError` au lieu de choisir : cette ligne lui dit de prendre la version demandée par AXPL — la même règle que la CI (`.smalltalk.ston`).

## Versions

**En développement** (branche `integration-simplerene`, après v1.0.0) :
- Ψ ② : un champ créé par Ψ reçoit son explication dès la création (facultative) ; *Ψ → Modifier un champ → Modifier l'explication* change l'aide d'un champ, pour un niveau ou pour tous, sans effacer celle des autres niveaux ; chaque changement d'explication est tracé
- Ψ ↶ : *Ψ → Annuler la dernière modification Ψ* défait les intercessions une à une, de la plus récente à la plus ancienne (création, suppression — le champ revient à sa place avec sa valeur et ses explications —, renommage, niveau, explication) ; l'annulation est tracée
- 💾 sauvegarde STON : *Enregistrer* écrit le dossier (valeurs + modifications Ψ + trace) dans un fichier lisible, *Ouvrir…* le recharge ; les modifications Ψ sont rejouées sur un formulaire neuf et restent annulables ; les mots de passe ne sont jamais écrits ; une valeur invalide dans le fichier n'est pas réécrite
- web : `explanation` facultatif dans `POST /psi/create-field`, nouvelles routes `POST /psi/explain` et `POST /psi/undo`
- ② explications rangées dans les propriétés de la description (`propertyAt: #axplExplanation`) par un décorateur `AXPLExplanation`, au lieu du `comment` de SimpleRene (qui reste une aide String, affichable par Spec-Form) ; ancien format toujours lu
- Ψ : API documentée en trois familles (introspection, intercession, histoire), introspection complétée (`fields`, `labels`, `levelOf:`, `typeOf:`, `explanationOf:forLevel:`, `psiCreatedLabels`)
- scénario réflexif exécutable `AXPLReflexiveScenario` (l'épidémie), `AXPLFormApp openOn:level:`
- **Spec-Form** (proposé par S. Ducasse) : dépendance de la baseline ; le formulaire de `AXPLFormApp` est dessiné par Spec-Form (`AXPLSpecFormPresenter`), avec niveaux ①, explications ② et validation de chaque saisie ; quatre manques de Spec-Form sous Pharo 13 comblés (`AXPLSpecFormBuilder`)
- **Contextes** (objectif 2 de S. Ducasse) : hiérarchie `AXPLContext` / `AXPLLevelContext` / `AXPLRequiredOnlyContext` / `AXPLCompositeContext`, `visibleFieldsIn:` / `hiddenFieldsIn:`, raison de chaque masquage ; case « Obligatoires seulement » dans la fenêtre
- **Commandes et menus** (objectif 3 de S. Ducasse) : commandes Commander2 (`AXPLCommand`, `AXPLFieldCommand` générées depuis les descriptions) et barre de menus Dossier / Champs / Ψ construite par Spec
- **Nouvelle présentation** (bureau et web, même design) : niveau en trois boutons, formulaire par sections (`section:` sur les descriptions) sur 3 colonnes avec l'étiquette au-dessus du champ, champs masqués et leur raison sous chaque section, aide écrite sous les champs au niveau Simple, panneau « Pourquoi ce champ ? » (explication aux trois niveaux, commandes du champ, historique Ψ), barre d'état ; **application web servie par Pharo** (`GET /`), sans dépendance
- 182 tests

**v1.0.0** — première version stable :
- dépendance réelle à SimpleRene (extensions, jamais de réimplémentation), Teapot et NeoJSON — toutes épinglées sur un commit
- façade `AXPLFramework`, protocole d'extension `descriptionForAXPL` documenté
- niveaux configurables (`AXPLFormBuilder levels:`), contrat de visiteur commun (`on:level:`)
- Ψ : création, suppression, renommage (explications ② conservées, doublons refusés), changement de niveau validé, traçabilité horodatée
- explication des champs masqués par le niveau qui les débloque (desktop et web)
- types SimpleRene non gérés refusés explicitement ; mots de passe masqués et jamais renvoyés au web
- toute saisie validée par les règles de SimpleRene avant d'être écrite ; une saisie refusée est signalée (infobulle du champ, haut de la fenêtre) et bloque Enregistrer ; le web renvoie le message de SimpleRene
- interface desktop (`AXPLFormApp`) : écran neutre au départ et après Annuler, un niveau choisi s'affiche directement, fenêtre ajustée au nombre de champs et jamais plus haute que l'écran
- serveur web : CORS complet pour un frontend séparé, mode débogage de Zinc désactivé par défaut
- groupes de chargement `core` (100% Pharo) et `web`
- 89 tests (cœur, Ψ, validation, visiteurs, interface desktop dont une vraie fenêtre ouverte, serveur web), exécutés par la CI à chaque push

## Utilisation

```st
"Domaine médical"
AXPLFormApp new
    targetObject: ClientHopital new;
    open.
```

```st
"Domaine académique"
AXPLFormApp new
    targetObject: Etudiant new;
    open.
```

## Façade (AXPLFramework)

Un point d'entrée unique cache l'assemblage manuel de ① et Ψ (dériver le metaContainer, construire un `AXPLFormBuilder`, créer l'engine Ψ) — utile dès qu'on n'a pas besoin d'un `AXPLFormApp` complet (export JSON, script, tests...) :

```st
| framework visible |
framework := AXPLFramework for: ClientHopital new.
visible := framework visibleFieldsAt: #simple.    "① — filtrage par niveau"
framework psiEngine createField: 'Note interne' type: SRStringDescription level: #expert.    "Ψ"
framework psiEngine
    createField: 'Groupe sanguin' type: SRStringDescription level: #base
    explanation: 'Indispensable avant une transfusion.'.    "Ψ ② — avec son aide"
framework psiEngine updateExplanation: 'Nom' forLevel: #expert with: 'Nom d''état civil.'.    "② un niveau"
framework psiEngine updateExplanation: 'Nom' with: 'Nom de famille.'.    "② tous les niveaux"
framework psiEngine lastUndoableChange.    "'Explication : Nom [tous niveaux]'"
framework psiEngine undoLast.    "↶ défait la dernière intercession (canUndo pour savoir s'il en reste)"
framework saveTo: 'patient.ston'.    "💾 valeurs + modifications Ψ + trace, en STON"
framework := AXPLFramework loadFrom: 'patient.ston'.    "💾 objet et formulaire retrouvés"
```

Dans `AXPLFormApp`, *Enregistrer* (si toutes les valeurs sont valides) et *Ouvrir…* utilisent le dossier `axpl-dossiers` à côté de l'image Pharo.

Tous les visiteurs se construisent de la même façon, avec l'objet métier et le niveau — le visiteur Spec2 demande en plus un presenter pour ses widgets :

```st
json := (AXPLJsonVisitor on: client level: #simple) visit: visible.
layout := ((AXPLSpecVisitor on: client level: #simple) presenter: unSpPresenter; yourself) visit: visible.
```

## Réflexivité Ψ — l'API

Le moteur Ψ (`framework psiEngine`, classe `AXPLReflexivityEngine`) permet au formulaire de **s'observer et de se modifier pendant que l'application tourne**, sans toucher au code de la classe métier, sans recompiler ni redémarrer. Il agit sur le méta-modèle (les descriptions SimpleRene du formulaire). Ses méthodes sont rangées en trois familles, qui sont aussi les catégories de méthodes de la classe :

**Introspection ③** — lire le méta-modèle

| Message | Réponse |
|---|---|
| `fields`, `labels` | les champs du formulaire |
| `readDescription: 'Nom'` | la description SimpleRene du champ (ou `nil`) |
| `levelOf: 'Nom'`, `typeOf: 'Nom'` | son niveau, sa classe de description |
| `explanationOf: 'Nom' forLevel: #base` | son explication ② à ce niveau |
| `psiCreatedLabels` | les champs créés à l'exécution par Ψ |

**Intercession ④⑤⑥⑨** — modifier le méta-modèle à l'exécution

| Message | Effet |
|---|---|
| `createField: 'Note' type: SRStringDescription level: #base explanation: '…'` | ⑥ nouveau champ (Texte, Nombre, Booléen, Date…) |
| `createSelectionField: 'Groupe' options: #('A' 'B') level: #base explanation: '…'` | ⑥ nouveau champ à choix |
| `removeField: 'Note'` | ⑥ retire un champ |
| `relabelDescription: 'Allergies' to: 'Risques'` | ④ renomme (les explications sont gardées) |
| `setLevel: #simple ofDescription: 'Allergies'` | ⑨ change le niveau qui voit le champ |
| `updateExplanation: 'Nom' forLevel: #expert with: '…'` / `updateExplanation: 'Nom' with: '…'` | ⑤② change l'explication (un niveau / tous) |

Garanties : niveau inconnu refusé, label en double refusé, champ inconnu sans effet. Un champ créé n'a pas de variable d'instance : sa valeur vit dans le dictionnaire `properties` de l'objet métier.

**Histoire [t] ↶ 💾** — garder la trace, annuler, rejouer

| Message | Rôle |
|---|---|
| `traceLog` | chaque intercession, horodatée |
| `canUndo`, `lastUndoableChange`, `undoLast` | annuler, de la plus récente à la plus ancienne |
| `changes`, `replayChanges:` | les intercessions actives en données (sans bloc) : sauvegarde STON et rejeu |

## Scénario réflexif : l'épidémie

`AXPLReflexiveScenario` (package `AXPL-Scenarios`) est un scénario d'action réflexive exécutable, vérifié par la CI (`AXPLReflexiveScenarioTest`). Le dossier patient `ClientHopital` est en service ; une épidémie se déclare et le médecin-chef adapte le formulaire **pendant que l'application tourne** :

1. **Introspection ③** — l'infirmière (Simple) voit 5 champs ; « Allergies » est réservé au niveau Expert.
2. **Intercession ⑥②** — création de « Statut infectieux » (Simple), avec une explication par niveau.
3. **Intercession ⑨** — « Allergies » devient visible dès le niveau Simple.
4. **Intercession ④⑤** — renommé « Risques allergiques », explication Simple adaptée.
5. **Effet ①** — sans redémarrer, l'infirmière voit 7 champs et saisit les valeurs.
6. **Trace [t]** — 5 intercessions horodatées.
7. **Sauvegarde 💾** — le dossier rechargé a le même formulaire et les mêmes valeurs.
8. **Annulation ↶** — fin de l'épidémie : le formulaire redevient celui du code.

```st
AXPLReflexiveScenario run log.    "exécute les 8 étapes et renvoie le récit"
AXPLReflexiveScenario demo.       "étapes 1 à 7, récit dans le Transcript, fenêtre ouverte au niveau Simple"
```

## Contextes (objectif 2)

Ce qu'affiche le formulaire est décidé par un **contexte** — une petite hiérarchie de classes, comme proposé par S. Ducasse (« créer une petite hiérarchie de contexte ; par exemple un contexte peut enlever les descriptions qui sont optionnelles ») :

```
AXPLContext                    abstrait : accepts:, reasonForHiding:, label
 ├─ AXPLLevelContext           le niveau de l'utilisateur (Simple / Base / Expert)
 ├─ AXPLRequiredOnlyContext    seulement les champs obligatoires
 └─ AXPLCompositeContext       plusieurs contextes à la fois (&)
```

```st
framework visibleFieldsIn: (AXPLContext level: #base).
framework visibleFieldsIn: (AXPLContext level: #simple) & AXPLContext requiredOnly.    "admission en urgence"
framework hiddenFieldsIn: AXPLContext requiredOnly.
(AXPLContext level: #simple) reasonForHiding: allergies.    "'visible à partir du niveau Expert'"
```

Chaque contexte dit **pourquoi** il masque un champ (②). Dans `AXPLFormApp`, la case **« Obligatoires seulement »** combine le niveau choisi et `AXPLRequiredOnlyContext` ; le bouton des champs masqués donne la raison de chaque masquage. Un nouveau contexte est une simple sous-classe d'`AXPLContext` : le framework n'a pas à changer.

## Présentation (bureau et web)

La fenêtre Pharo et l'application web ont la même présentation :

- **barre d'outils** : le niveau en trois boutons *Simple / Base / Expert* (⑨), la case *Obligatoires seulement* (contexte, objectif 2), l'état du dossier ;
- **formulaire par sections** : une carte par section (`section:` sur chaque description de `descriptionForAXPL` ; un champ sans section, créé par Ψ par exemple, va dans *Autres champs*), 3 colonnes, l'étiquette au-dessus du champ ; sous chaque section, les champs que le contexte masque et la raison (« Allergies, Diagnostic — visible à partir du niveau Expert ») ;
- **② explications** : au niveau Simple, l'aide est écrite sous chaque champ ; à tous les niveaux elle est en infobulle, et le panneau de droite montre l'explication du champ sélectionné **aux trois niveaux**, le vôtre mis en avant ;
- **panneau de droite** (`AXPLFieldInspectorPresenter`) : type, obligatoire, niveau requis, origine (déclaré ou créé par Ψ), puis les commandes du champ (les mêmes `AXPLFieldCommand` que le menu *Champs* ; celles de Ψ grisées hors Expert) et l'historique Ψ avec *Annuler la dernière* ;
- **en bas** : l'état de la validation (une saisie refusée est écrite sous le champ et grise *Enregistrer*), *Réinitialiser*, *Enregistrer*, et la barre d'état (contexte, champs affichés et masqués).

```st
"Bureau"
AXPLFormApp openOn: (AXPLFramework for: ClientHopital new) level: #expert.

"Web : puis ouvrir http://localhost:8080/ dans un navigateur (ordinateur ou téléphone)"
AXPLWebServer onPort: 8080.   "toutes les classes qui déclarent descriptionForAXPL"
```

## Commandes et menus (objectif 3)

Les actions de la fenêtre sont des **commandes** [Commander2](https://github.com/pharo-spec/Spec) (`CmCommand`), et **Spec construit la barre de menus avec elles** — comme proposé par S. Ducasse (« créer des commandes avec les descriptions, et créer des menus avec les commandes (Spec fait déjà cela) ») :

```
AXPLCommand                       contexte = la fenêtre AXPLFormApp
 ├─ Ouvrir…, Enregistrer, Réinitialiser                     menu Dossier
 ├─ Créer un champ…, Annuler la dernière modification Ψ, Trace Ψ   menu Ψ
 └─ AXPLFieldCommand              générées depuis chaque description (menu Champs ▸ <champ>)
     ├─ Pourquoi ce champ ?            ② type, obligatoire, niveau requis, origine, explication
     ├─ Renommer… (Ψ)   Changer le niveau… (Ψ)   Modifier l'explication… (Ψ)   Supprimer (Ψ)
```

```st
AXPLFieldCommand commandsFor: (framework psiEngine readDescription: 'Nom').    "une commande de chaque sorte"
```

Le menu **Champs** a un sous-menu par champ affiché (il suit le niveau, le contexte et les modifications Ψ) ; les commandes Ψ ne sont exécutables qu'au niveau le plus privilégié. Ajouter une commande à tous les champs = ajouter une sous-classe d'`AXPLFieldCommand`.

## Niveaux configurables

Les niveaux ne sont pas figés à `#simple #base #expert` : ils se configurent sans toucher au framework, du moins au plus privilégié. Chaque niveau voit ses champs et ceux des niveaux inférieurs ; le dernier voit tout et a accès à Ψ dans `AXPLFormApp`.

```st
AXPLFormBuilder levels: #(#visiteur #simple #base #expert).
AXPLFormBuilder resetLevels.    "retour à #(#simple #base #expert)"
```

Le filtrage ①, la validation Ψ et les listes de l'interface lisent tous `AXPLFormBuilder levels`. Un champ dont le niveau n'est pas dans la liste n'est visible que par le niveau le plus privilégié.

## Étendre AXPL — le protocole `descriptionForAXPL`

C'est l'unique point de branchement entre une classe métier et le framework. `ClientHopital` et `Etudiant` (dans `AXPL-Examples`) ne sont que deux exemples parmi une infinité possible — n'importe quelle classe peut devenir utilisable par AXPL en implémentant une seule méthode **de classe** :

```st
MaClasse class >> descriptionForAXPL [
    ^ SRPriorityContainer new
]
```

### Contrat

| | Obligatoire | Détail |
|---|---|---|
| Retour | **Oui** | Une instance de `SRPriorityContainer` (réel, de SimpleRene) |
| `label:` sur chaque description | **Oui** | Une String, **unique** dans le container — Ψ (`readDescription:`/`relabelDescription:`/`removeField:`) identifie un champ par son label ; un doublon rend le second champ inaccessible à Ψ |
| `accessor:` sur chaque description | **Oui** | Un Symbol correspondant à un getter/setter d'instance sur `MaClasse` (ex: `#nom` requiert `nom`/`nom:`) |
| `priority:` sur chaque description | Recommandé | Un Integer — `SRPriorityContainer` trie ses enfants par priorité ; sans cette valeur, l'ordre d'affichage n'est pas garanti |
| `level:` sur chaque description | Recommandé | Un des niveaux de `AXPLFormBuilder levels` (par défaut `#simple`, `#base`, `#expert`) — sans cette valeur, `#simple` s'applique (valeur de repli dans `SRDescription >> level`, extension AXPL) |
| `explanation:` sur chaque description | Optionnel | ② explicabilité graduée : une String (même explication à tous les niveaux) ou un `Dictionary` clé = niveau (ex: `Dictionary new at: #simple put: '...'; at: #expert put: '...'; yourself`). Rangée dans les **propriétés** de la description (`propertyAt: #axplExplanation`, décorateur `AXPLExplanation`) ; le `comment:` de SimpleRene reste une simple aide (String) et sert de repli. Un ancien `comment:` Dictionary (AXPL v1) reste lu |
| `properties` sur `MaClasse` | Nécessaire **seulement** pour Ψ | `^ properties ifNil: [ properties := Dictionary new ]` — requis uniquement si vous voulez que `AXPLReflexivityEngine>>createField:type:level:` puisse ajouter un champ à l'exécution sans variable d'instance dédiée (voir `SRPluggableAccessor`) |

### Classes de description disponibles

Toutes réelles, de SimpleRene, étendues par `AXPL-Descriptions` (jamais réimplémentées) :

- `SRStringDescription` — texte
- `SRNumberDescription` — nombre (`bePositive` pour valider > 0)
- `SRBooleanDescription` — case à cocher
- `SRDateDescription` — date
- `SRSingleOptionDescription` — liste déroulante (requiert aussi `options: #('A' 'B' ...)`)
- `SRPasswordDescription` — mot de passe : masqué sur le desktop, **jamais renvoyé** dans le JSON du web (il s'écrit, il ne se relit pas)

Types spécialisés (étape D), sous-classes des descriptions SimpleRene :

- `SRMemoDescription` — texte long (zone de plusieurs lignes sur le web)
- `AXPLMoneyDescription` (< `SRNumberDescription`) — montant dans une devise (`AXPLCurrency`, l'Ariary par défaut, sans décimales)
- `AXPLEmailDescription`, `AXPLPhoneDescription` (< `SRStringDescription`) — courriel, téléphone
- `AXPLIdentifierDescription` — identifiant à masque (NIF, STAT, CIN…) : `0` un chiffre, `A` une lettre, `*` l'un ou l'autre ; la saisie est remise au format
- `AXPLAttachmentDescription` — fichier (PDF ou image), image, ou signature ; la valeur est un `AXPLAttachment`

Tout autre type SimpleRene (`SRTimeDescription`, `SRDateAndTimeDescription`, `SRMultipleOptionDescription`, `SRSymbolDescription`, relations, fichiers…) **lève une erreur explicite** au rendu (« Type de description non supporté par AXPL : … ») plutôt que de devenir un champ texte qui n'enregistrerait jamais rien. Pour en ajouter un : une méthode d'extension `acceptAXPLVisitor:` sur la classe SimpleRene, et la méthode `visitXxxDescription:` correspondante dans chaque visiteur.

Validation native de SimpleRene, transparente avec AXPL : `beRequired`, `bePositive`, `addCondition: [ :v | ... ] labelled: 'message'`.

### Exemple minimal

```st
Object subclass: #Produit
    instanceVariableNames: 'nom prix'
    classVariableNames: ''
    package: 'MonAppli'.

Produit class >> descriptionForAXPL [
    | container |
    container := SRPriorityContainer new.
    container add: (SRStringDescription new
        label: 'Nom'; accessor: #nom; priority: 10; level: #simple; beRequired).
    container add: (SRNumberDescription new
        label: 'Prix'; accessor: #prix; priority: 20; level: #simple; bePositive).
    ^ container
]

"accessor: #nom exige un getter/setter d'instance — ici générés par
l'outil 'Create accessors' du navigateur, ou écrits à la main :"
Produit >> nom [ ^ nom ]
Produit >> nom: anObject [ nom := anObject ]
Produit >> prix [ ^ prix ]
Produit >> prix: anObject [ prix := anObject ]
```

Puis, exactement comme avec `ClientHopital` ou `Etudiant` : `AXPLFramework for: Produit new`, ou `AXPLFormApp new targetObject: Produit new; open`. **Aucune ligne du framework à modifier.**

Votre classe métier n'a pas à vivre dans un package AXPL — `AXPL-Examples` n'est qu'une démonstration ; la vôtre vit dans votre propre package, qui ne requiert qu'`AXPL-Descriptions` dans sa baseline.

## Architecture

Le framework intègre nativement quatre dimensions autour d'une méta-description unique :

- **A** — Adaptation contextuelle (AXPLFormBuilder, exposé via AXPLFramework)
- **X** — Explicabilité native (AXPLSpecVisitor)
- **Ψ** — Réflexivité actionnable (AXPLReflexivityEngine, exposé via AXPLFramework)
- **L** — Accessibilité Low-Code (AXPLFormApp)

## Packages

- `AXPL-Descriptions` — Extension du vrai [SimpleRene](https://github.com/pharo-contributions/SimpleRene) (niveau #simple/#base/#expert, explicabilité graduée)
- `AXPL-Core` — Moteurs A et Ψ, et la façade `AXPLFramework`
- `AXPL-Examples` — objets métier de démonstration (`ClientHopital`, `Etudiant`) — **ne fait pas partie du framework** : il ne requiert qu'`AXPL-Descriptions`, jamais l'inverse
- `AXPL-UI` — Interface L (desktop, Spec2) : la fenêtre `AXPLFormApp`, dont le formulaire est dessiné par Spec-Form
- `AXPL-Scenarios` — scénario réflexif exécutable (`AXPLReflexiveScenario`), au-dessus du framework et des exemples
- `AXPL-Json` — Export JSON pur (aucune dépendance Spec2), pour un frontend web séparé
- `AXPL-Web` *(groupe `web` uniquement)* — API HTTP ([Teapot](https://github.com/zeroflag/Teapot) + [NeoJSON](https://github.com/svenvc/NeoJSON)) exposant AXPL-Json et Ψ à un frontend externe (React, etc.)
- `AXPL-Tests` — suite de tests unitaires (①, Ψ, ⑦, généricité, extensions SimpleRene, façade) — groupe `core`
- `AXPL-Web-Tests` *(groupe `web` uniquement)* — tests du serveur HTTP, seul package avec `AXPL-Web` à dépendre de Teapot/NeoJSON
- `AXPL-SpecForm`, `AXPL-SpecForm-Tests` — adaptateur [Spec-Form](https://github.com/pharo-spec/Spec-Form) : formulaires AXΨL dessinés par Spec-Form (utilisé par `AXPL-UI`)

Un chargement par défaut (`load.`) tire le groupe `default` = `core` = tout sauf le groupe optionnel `web`. C'est volontaire : le framework reste utilisable et testable 100% côté Pharo sans jamais toucher à une dépendance web, celle-ci n'étant chargée qu'à la demande (`load: #('web')`).

## Dépendance

AXPL **dépend réellement** de [SimpleRene](https://github.com/pharo-contributions/SimpleRene) (Ducasse et al., MIT License), déclaré comme projet externe dans `BaselineOfAXPL`. Le package `AXPL-Descriptions` n'y ajoute que ce que SimpleRene n'a pas nativement — le niveau `level`/`level:` et l'explicabilité graduée `explanation:`/`commentFor:` — via des méthodes d'extension sur `SRDescription`, rangés dans son dictionnaire de **propriétés** (`propertyAt:`, le mécanisme d'extension de SimpleRene) plutôt qu'en dupliquant sa hiérarchie de classes ou en détournant un de ses champs. L'explication est un décorateur, `AXPLExplanation` (texte par niveau, texte commun, origine : champ déclaré ou créé par Ψ).

**Spec2** est livré avec toute image Pharo : on ne le déclare pas en dépendance de baseline, comme tout projet qui utilise l'interface native de Pharo.

**Spec-Form** : AXΨL **dépend de** [Spec-Form](https://github.com/pharo-spec/Spec-Form) (Esteban Lorenzano, organisation pharo-spec), le générateur de formulaires Spec2 construit sur SimpleRene, et **s'en sert pour dessiner ses formulaires** : la fenêtre `AXPLFormApp` affiche un `AXPLSpecFormPresenter` (sous-classe du `SFContainerPresenter` de Spec-Form). Spec-Form dessine la grille label / champ ; AXΨL lui donne les champs visibles au niveau ① (champs Ψ compris), l'aide de chaque champ ② et valide chaque saisie avec les règles de SimpleRene avant de l'écrire (memento direct `SRStraightMemento` ; une saisie refusée n'est pas écrite et son champ l'indique). Le formulaire Spec-Form s'utilise aussi seul :

```st
((AXPLFramework for: ClientHopital new) specFormPresenterAt: #expert) open.
```

Spec-Form est chargé comme **package** épinglé sur un commit, sans sa baseline : celle-ci demande SimpleRene sans version, ce qui remplacerait la version épinglée par AXΨL. `AXPLSpecVisitor` reste disponible comme générateur Spec2 sans Spec-Form.

Avec Pharo 13, Spec-Form (dernier commit : novembre 2023) a quatre manques, que `AXPLSpecFormBuilder` comble — tous constatés en CI ou dans une vraie image :
- pas de champ **Date** (pas de `visitDateDescription:`) : le champ disparaissait du formulaire ;
- les **mots de passe** s'affichent en clair (traités comme un texte ordinaire) ;
- `SpDatePresenter` ne prend pas d'**infobulle** (`help:` inconnu) ;
- le champ **à choix** (`newDropDown`, `SpDropDownPresenter`) n'a pas d'adaptateur Morphic : « No binding for DropDownAdapter found » à l'ouverture de la fenêtre. AXΨL utilise `newDropList`.

## Portage vers d'autres cibles

`AXPLVisitor` (dans `AXPL-Core`) est le contrat abstrait de génération, indépendant de tout toolkit UI. `AXPL-UI` (Spec2, desktop) et `AXPL-Json` (export JSON, pour un frontend web séparé) en sont deux implémentations concrètes, chacune ne dépendant que d'`AXPL-Core` — jamais l'une de l'autre.

### Serveur web (AXPL-Web)

Charger d'abord le groupe `web` (voir plus haut) — `AXPL-Web` n'est pas chargé par un `load.` par défaut :

```st
AXPLWebServer onPort: 8080 forTargetObject: ClientHopital new.
```

Le mode débogage de Zinc est désactivé par défaut (une erreur renvoie une réponse 500 au lieu d'ouvrir le débogueur Pharo et de bloquer la requête). Pour déboguer en local : `AXPLWebServer new targetObject: ClientHopital new; debugMode: true; start: 8080`. Pour arrêter un serveur dont on a perdu la référence : `Teapot stopAll`.

Routes disponibles (CORS fermé par défaut, voir *Sécurité* plus bas) :

| Route | Description |
|---|---|
| `GET /`, `/app.js`, `/app.css` | **L'application web AXΨL** (HTML, JavaScript, CSS, sans dépendance) servie par Pharo, qui utilise les routes ci-dessous ; s'adapte au téléphone |
| `GET /form?level=simple\|base\|expert[&requiredOnly=true]` | Champs visibles dans ce contexte (`fields`, avec `section`, `required`, `requiredLevel` et `explanations` aux trois niveaux), champs masqués avec leur raison (`hidden: [{label, requiredLevel, reason, section}]`), `sections`, `levels`, `context`, `psi`, `canUndo`, `lastChange` |
| `POST /save` | Vérifie tout le dossier avec les règles de SimpleRene : `{ok, invalid: [{label, message}]}` |
| `POST /reset` | Repart d'un objet et d'un moteur Ψ neufs |
| `POST /field` `{label, value}` | Écrit une valeur validée ; sinon `{error}` contient le message de SimpleRene (champ requis, condition non respectée…) |
| `POST /psi/rename` `{oldLabel, newLabel}` | Ψ — renomme un champ |
| `POST /psi/set-level` `{label, level}` | Ψ — change le niveau d'un champ |
| `POST /psi/create-field` `{label, type, level, options?, explanation?}` | Ψ — crée un champ (`type` : `string`/`number`/`boolean`/`date`/`select`), avec son explication ② facultative |
| `POST /psi/explain` `{label, text, level?}` | Ψ ② — change l'explication d'un champ pour `level`, ou pour tous les niveaux sans `level` |
| `POST /psi/undo` | Ψ ↶ — annule la dernière modification Ψ (`{ok, undone}`), ou `{error}` s'il n'y en a plus |
| `POST /psi/remove-field` `{label}` | Ψ — supprime un champ |
| `GET /psi/trace` | Historique horodaté Ψ |

Les dates sont envoyées au web en ISO 8601 (`AAAA-MM-JJ`, le format de `<input type=date>`). Un champ Date envoyé par le web arrive en String JSON ISO 8601 (`AAAA-MM-JJ`) — `POST /field` la convertit en `Date` Pharo avant validation/écriture, pour ne jamais casser l'affichage desktop du même champ.

Toutes les routes `POST` sont couvertes par des tests qui simulent un vrai corps JSON (`AXPLWebServerTest`), y compris la conversion explicite des clés d'objet JSON en `Symbol` — sans elle, `NeoJSONReader` les parse en `String` par défaut et chaque route échouerait silencieusement (rattrapée en `{error: ...}` par `safely:`, mais jamais fonctionnelle) sur une vraie requête HTTP.

### Mode sombre

La page suit le thème du système (clair ou sombre) ; le sélecteur en haut à droite permet de choisir *Clair* ou *Sombre*, et le choix est gardé dans le navigateur. Toutes les couleurs sont des variables CSS (`web/app.css`), redéfinies pour le mode sombre ; l'audit d'accessibilité passe dans les deux modes.

### En direct : ce qui change dans Pharo apparaît aussitôt

Chaque page ouverte écoute Pharo (`GET /api/live`, classe `AXPLLive`) et se remet à jour **seule, sans clic et sans recharger**, dès que quelque chose change :

- une **modification Ψ** (moteur de réflexivité), d'où qu'elle vienne : la page, la fenêtre Pharo ou le **Playground** ;
- du **code** AXΨL (ou d'une classe qui se décrit pour AXΨL) ajouté, modifié ou supprimé : modification à chaud ;
- une modification faite par **une autre personne** ou **un autre onglet** (l'onglet d'où elle vient ne se recharge pas).

Démonstration, serveur démarré et un dossier ouvert dans le navigateur :

```smalltalk
srv := AXPLWebServer running anyOne.
(srv dossierNamed: 'FAC-2026-014') psiEngine
    createField: 'Remarque' type: SRStringDescription level: #simple.
```

Le champ apparaît dans la page dans la seconde, avec la pastille « Pharo, en direct : Création : Remarque ». Après une modification directe d'un objet (sans passer par Ψ), `AXPLLive changed.` prévient les pages.

Garanties : pendant une saisie (champ actif, fenêtre ouverte, éditeur pas enregistré), la page **attend** la fin de la saisie ; la position de défilement, l'étape ou la question en cours sont gardées ; un événement d'un autre dossier est ignoré ; chaque organisation ne voit que ses propres changements ; l'écoute ne prolonge pas la session ; un onglet caché n'écoute pas et rattrape tout en revenant.

### Chargement et coupure de Pharo

- Pendant chaque échange avec Pharo, une fine barre de progression apparaît en haut de la page (au-delà d'un quart de seconde, pour ne pas clignoter) et la page est marquée occupée (`aria-busy`) ; au premier affichage, des blocs gris tiennent la place du formulaire.
- Si Pharo ne répond pas (serveur arrêté, réseau coupé, plus de 10 secondes), un **bandeau** le dit, avec *Réessayer* ; la page reteste toute seule toutes les 4 secondes. Une saisie faite pendant la coupure est **gardée** (« Pas encore envoyé ») et **envoyée dès que Pharo répond** ; *Enregistrer* attend qu'elle soit partie.
- *Enregistrer* ne part qu'une fois, même sur un double clic.

### Messages en français

SimpleRene écrit ses messages de validation en anglais (« No positive number was entered »…). AXΨL les traduit au moment de les montrer (`AXPLMessages`, appelé par `validationMessageFor:`), dans la fenêtre Pharo comme dans le web, **sans modifier SimpleRene**. Les messages qui contiennent une valeur gardent la valeur (« La valeur doit être comprise entre 1 et 10. »), et un message écrit par l'application elle-même (`addCondition:labelled:`, `requiredErrorMessage:`) n'est pas touché. Le serveur web donne aussi un message clair quand une requête est incomplète ou n'est pas du JSON.

```st
AXPLMessages language: #en.                                 "messages de SimpleRene tels quels"
AXPLMessages at: 'Invalid input given' put: 'Valeur refusée.'.  "compléter ou remplacer une traduction"
AXPLMessages reset.
```

### Générique : on choisit d'abord le domaine métier

Le serveur web ne connaît **aucune classe métier** : chaque classe de l'image qui déclare `descriptionForAXPL` est un **domaine métier** (ClientHopital, Etudiant, et toute nouvelle classe décrite). Le parcours :

0. `http://localhost:8080/` — **la page publique** (sans compte), et `/espace` — **l'espace de travail** de la personne connectée (voir plus bas) ;
1. `http://localhost:8080/domaines` — **Domaines métier** : une carte par classe décrite (titre du formulaire, nom de la classe, nombre de champs et de dossiers) ;
2. `http://localhost:8080/domaines/<Classe>` — **le domaine choisi** : ses dossiers seulement, et *Nouveau dossier*, qui crée un dossier de ce domaine ;
3. `http://localhost:8080/dossiers/<nom>` — **le dossier**, avec le fil d'Ariane « Domaines / domaine / dossier ».

Le domaine est enregistré avec le dossier : un dossier Etudiant se rouvre en Etudiant, quel que soit le serveur.

```st
AXPLWebServer onPort: 8080.                                    "tous les domaines décrits"
(AXPLWebServer new models: { Etudiant }; yourself) start: 8080. "seulement certains"
AXPLWebServer stopAll.
```

Un seul serveur AXΨL par port : en redémarrer un sur le même port arrête l'ancien (avant, l'ancien continuait de répondre avec son ancienne classe). `GET /api/models` donne les domaines (`{model, title, fields}`) ; `POST /api/dossiers` accepte `{name, model}`.

### Domaines d'activité, documents, dossiers

Trois niveaux, comme dans une organisation :

```
Domaines              Hôpital · École · Commerce · …           (AXPLSector)
  └ Hôpital           Fiche patient · Facture · Ordonnance …    documents (classe décrite ou AXPLDomain)
       └ Facture      FAC-001 · FAC-002 · …                     dossiers
```

- **La page Domaines** montre les domaines, puis les documents rangés dans
  aucun domaine ; une carte « + Nouveau domaine » vient toujours en dernier.
- **Dans un domaine**, « + Ajouter un document » propose :
  - un **modèle** de la bibliothèque (voir M05 plus bas) : vierge,
    prédéfini, personnalisé ou partagé. Le document créé se modifie
    ensuite librement ; le modèle ne change pas ;
  - un **document existant** (« Ranger ici ») ;
  - une **page vide** (l'éditeur de document).
- **En-tête et logo du domaine** : imprimé sur l'aperçu A4 de tous ses
  documents ; un document peut avoir le sien, qui passe avant.
- Un document change de domaine (« Changer de domaine… ») ; supprimer un
  domaine garde ses documents et leurs dossiers.
- Le fil d'Ariane suit les trois niveaux : Domaines / Hôpital / Facture / FAC-001.

Enregistré en STON dans `<image>/axpl-domaines/secteurs/<id>.ston`.

### Numérotation automatique, valeurs par défaut, verrouillage

Dans l'éditeur de document, chaque champ a ses **options** :

- **Valeur par défaut** : un texte, un nombre, un choix de la liste,
  oui/non, ou « Date du jour » pour une date ; posée à la création de
  chaque dossier (et de nouveau après « Réinitialiser »).
- **Numérotation automatique** (champ Texte) : `FAC-{AAAA}-{0000}` donne
  FAC-2026-0001, FAC-2026-0002… (`{AAAA}` année, `{AA}`, `{MM}` mois,
  `{JJ}` jour, `{0000}` compteur sur autant de chiffres, `{N}` sans zéros ;
  `AXPLNumbering`). Le compteur est propre à chaque document et repart à 1
  quand la partie datée change (chaque année avec `{AAAA}`). « Nouveau
  dossier » propose le prochain numéro comme nom ; une copie (« Enregistrer
  sous ») reçoit son propre numéro.
- **Ne se modifie plus une fois rempli** : le champ s'affiche en lecture
  seule dès qu'il a une valeur, et Pharo refuse toute modification. Un
  numéro attribué est toujours verrouillé.

Les modèles prêts en profitent : Facture `FAC-…`, Devis `DEV-…`, Reçu
`REC-…`, Bon de commande `BC-…`, datés du jour. Compteurs :
`<image>/axpl-domaines/compteurs/<document>.ston`. API :
`GET /api/models/<document>/next` (le prochain numéro, sans le consommer).

### Types de champ spécialisés : montants, identifiants, fichiers, signature

L'éditeur de document propose, en plus du texte, du nombre, de la date… :

| Type | Saisie web | Vérifié par le serveur |
|---|---|---|
| **Montant** | nombre suivi de la devise (« Ar ») | décimales de la devise : l'Ariary n'en a pas, l'euro 2 |
| **Courriel**, **Téléphone** | clavier adapté sur téléphone | forme de l'adresse ; 6 à 15 chiffres, `+` au début |
| **Identifiant** | format affiché sous la case | masque choisi (NIF 10 chiffres, STAT 17, CIN 12, ou un autre) ; « 86101112020000123 » devient « 86101 11 2020 0 00123 » |
| **Texte long** | zone de plusieurs lignes | — |
| **Fichier**, **Image** | bouton de choix de fichier | type lu dans le **contenu** (PDF, PNG, JPEG, WebP ; jamais SVG ni HTML), 2 Mo au plus |
| **Signature** | cadre où l'on signe à la souris ou au doigt, ou nom tapé au clavier | PNG, 200 Ko au plus |

Les colonnes d'un tableau peuvent être des montants, et un calcul s'affiche
dans une devise (« Total TTC » en Ariary). Les modèles prêts les emploient :
prix et totaux en Ariary, NIF du client, téléphone du patient, signature de
l'attestation.

Le contenu d'un fichier est rangé avec le dossier, mais ne passe jamais dans
le JSON du formulaire : il est servi à part (`GET /api/dossiers/<id>/file?label=…`),
avec son vrai type. La liste des devises : `GET /api/currencies`.

SimpleRene a bien `SRMoneyDescription` et `SRFileDescription`, mais le premier
attend une classe Money absente de la dépendance et le second n'a pas de
widget dans Spec-Form : AXPL les ajoute comme sous-classes des descriptions
SimpleRene existantes, avec leur propre visite (`visitMoneyDescription:`…),
sur le même modèle que les tableaux et les références. Sur le bureau, un
montant est une case nombre et une pièce jointe est affichée sans être
modifiable.

### Liens entre documents : une fiche en cite une autre

Le type de champ **« Référence à une autre fiche »** relie les documents
d'un même métier : la facture de soins cite le patient, le bon de
livraison cite la commande, le devis cite le client.

- **Dans l'éditeur** : on choisit le *document cité* (un document créé sur
  le web ou une classe décrite), les *champs qui nomment ses fiches*
  (Nom + Prénom ; sinon le nom du dossier) et, si l'on veut, des
  **recopies** : « Nom → Client », « Téléphone → Téléphone »…
- **Dans le dossier** : une liste des fiches existantes, par leur nom.
  Choisir une fiche recopie aussitôt ses valeurs dans les cases prévues
  (converties au type de la case : un nombre devient un texte, une date
  AAAA-MM-JJ devient une date…), et un lien « ouvrir » mène à la fiche.
- **Sur la fiche citée** : un bandeau « Lié à : FAC-2026-0001 (Facture de
  soins) » mène aux dossiers qui la citent.
- **Sur l'aperçu A4** : le nom de la fiche, pas son identifiant.

Pharo vérifie tout (`AXPLReferenceDescription`, `AXPLDomain >>
validateReference:`, `AXPLWebServer >> writeReference:to:`) : le document
cité existe et a les champs nommés ; une recopie vise un champ qui se
saisit (ni tableau, ni calcul, ni référence, ni numéro), une seule fois ;
la fiche choisie existe, est du bon document et n'est pas le dossier
lui-même. Un document cité par un autre ne se supprime pas ; une fiche
citée supprimée s'affiche « (fiche supprimée) » dans la facture, qui garde
les valeurs déjà recopiées.

JSON d'un champ : `{"type":"reference", "reference":"fiche-patient",
"display":["Nom","Prénom"], "copies":[{"from":"Nom","to":"Client"}]}`. Le
formulaire d'un dossier ajoute `choices`, `displayValue` et, pour la
fiche, `backlinks`.

#### Relations (M07) : une ou plusieurs fiches, copie ou lien dynamique

Dans l'éditeur, une référence règle aussi :

- **la relation** : *une seule fiche* (la consultation cite un patient)
  ou *plusieurs fiches* (la commande cite des produits, l'employé ses
  congés). Plusieurs fiches se cochent dans une liste ; la valeur est la
  liste de leurs noms (`"multiple": true`), et rien n'est recopié (de
  laquelle ?).
- **les valeurs reprises** : *copie historique* (`"link": "copie"`, par
  défaut) — figées au jour du choix : la facture garde l'adresse du client
  telle qu'elle était quand elle a été faite ; ou *lien dynamique*
  (`"link": "dynamique"`) — elles suivent la fiche citée : relues à chaque
  ouverture du dossier, elles ne se saisissent pas ici (« Suit la fiche
  choisie dans « Patient » : il se modifie sur elle. »). Un dossier
  validé ou archivé garde ses valeurs. Un dossier enregistré et sans
  modification en cours est réécrit avec les nouvelles valeurs (la
  recherche et les exports les voient).

**Recherche** : à partir de six fiches, une case « Rechercher une fiche… »
filtre la liste par nom (ou par nom de dossier).

**Permissions** : on ne choisit que des fiches d'un document que l'on peut
voir (`canChoose`) ; sans accès, le dossier nomme la fiche choisie sans
proposer de choix. « Lié à » ne montre que les documents que la personne
peut voir.

Pour essayer : créez une « Fiche patient » (Nom, Téléphone) puis une
« Consultation » avec une référence au patient, *lien dynamique*, et une
recopie Téléphone → Téléphone. Choisissez le patient dans une
consultation, puis changez son téléphone : la consultation affiche le
nouveau numéro à sa prochaine ouverture, alors qu'une facture en *copie
historique* garde l'ancien.

Tests : `AXPLRelationsTest` (Pharo) et « relations entre documents… (M07) »
(Playwright).

### Documents créés sur le web, sans classe Pharo

Un domaine métier n'a pas besoin d'une classe : sur la page **Domaines**,
« Nouveau domaine » ouvre un éditeur où l'on décrit ses champs (libellé,
type, section, niveau, obligatoire, choix d'une liste, explications par
niveau). Le domaine apparaît aussitôt à côté des classes décrites, et tout
le reste suit sans rien écrire : dossiers, trois niveaux, trois formes,
aperçu A4, Ψ, messages en français.

- **Une méta-description en données** (`AXPLDomain`, package AXPL-Core) :
  `descriptionForAXPL` en construit les descriptions SimpleRene. Les
  valeurs d'un dossier vivent dans les propriétés d'un `AXPLRecord`, comme
  celles d'un champ créé par Ψ. Aucun code n'est compilé depuis le
  navigateur : une description en données ne peut que décrire.
- **Dupliquer** un domaine, y compris une classe décrite (« Dupliquer en
  domaine modifiable » : `AXPLDomain fromContainer:` lit sa description),
  pour l'adapter à un autre métier ; l'original ne change pas.
- **Modifier** un domaine : les dossiers déjà ouverts suivent aussitôt,
  leurs valeurs et leurs modifications Ψ gardées par libellé.
- **Supprimer** un domaine, seulement s'il n'a plus de dossier.
- Enregistré en STON dans `<image>/axpl-domaines/<id>.ston` ; chaque
  dossier emporte aussi la description de son domaine, il se relit seul.

```smalltalk
domain := AXPLDomain fromDictionary: {
	#title -> 'Facture'.
	#fields -> {
		{ #label -> 'Client'. #type -> 'string'. #required -> true } asDictionary.
		{ #label -> 'Montant'. #type -> 'number'. #level -> 'base' } asDictionary } } asDictionary.
(AXPLFramework for: (AXPLRecord domain: domain)) visibleFieldsAt: #simple.
```

API : `POST /api/domains`, `POST /api/domains/<id>`, `DELETE /api/domains/<id>`,
`GET /api/models/<modèle>/definition`, `GET /api/levels`.

### Lignes répétées et calculs : factures, devis, bons de commande

Deux types de champ de plus dans l'éditeur de domaine :

- **Tableau (lignes répétées)** : des colonnes Texte, Nombre, Date, Liste
  ou **Calcul**, et autant de lignes que nécessaire (« + Ajouter une
  ligne »). Une colonne calculée cite les colonnes placées avant elle, sur
  la même ligne : `[Quantité] * [Prix unitaire]`.
- **Calcul** : une valeur jamais saisie, calculée par une formule à partir
  des autres champs, y compris des colonnes d'un tableau :

```
somme([Articles].[Total])          Total HT
arrondi([Total HT] * 0,2; 2)       TVA à 20 %
[Total HT] + [TVA]                 Total TTC
```

Les formules s'écrivent à la française (virgule décimale, `;` entre les
arguments) ; fonctions : somme, moyenne, min, max, nombre, arrondi. Elles
sont analysées par AXΨL (`AXPLFormula`), jamais compilées ni exécutées :
une formule ne peut que calculer. Pharo vérifie chaque formule à
l'enregistrement du domaine (champ cité qui existe, qui est un nombre,
pas de boucle entre calculs) et calcule tout : à chaque saisie, la page
reçoit les nouveaux totaux. L'aperçu A4 imprime le tableau des lignes et,
pour une section de calculs, un bloc de totaux à droite, le dernier en
gras.

Côté Pharo : `AXPLTableDescription` et `AXPLComputedDescription`
(AXPL-Descriptions), visitées par `visitTableDescription:` et
`visitComputedDescription:` ; la fenêtre Pharo les affiche en lecture seule.

### En-tête imprimé : logo et informations de chaque domaine

Sur la page d'un domaine, **« En-tête et logo »** : le logo (PNG, JPEG,
WebP ou SVG, réduit automatiquement), le nom de l'organisation et ses
informations, une par ligne (NIF, STAT, téléphone, adresse, courriel…),
avec un aperçu immédiat. Deux blocs, placés chacun à gauche ou à droite :
le logo, et les informations. L'aperçu A4 de chaque dossier du domaine
les imprime en haut de la feuille, à la place du titre (gardé pour les
lecteurs d'écran) ; la feuille reste sur une page.

Chaque domaine a le sien, classe décrite comme domaine créé sur le web
(`AXPLLetterhead`, `<image>/axpl-domaines/en-tetes/<modèle>.ston`). Le logo
est gardé en données (image en base64) et vérifié : seulement une image,
500 Ko au plus. API : `GET`/`POST /api/models/<modèle>/letterhead`.

### Formes du formulaire : une page, étapes, une question

Le niveau change **quels champs** on voit, et aussi **comment** on les remplit :

| Niveau | Forme par défaut | Ce qu'on voit |
| --- | --- | --- |
| le plus simple (Simple) | **Une question** par écran | grande question, son explication toujours visible, « Question 3 sur 5 », Entrée passe à la suivante |
| du milieu (Base) | **Étapes** | une section par écran, pastilles d'étapes et barre de progression, Précédent / Suivant |
| le plus expert (Expert) | **Une page** | toutes les sections, un sommaire à gauche (grands écrans), le panneau « Pourquoi ? » et les commandes Ψ |

Le sélecteur **Affichage** change la forme pour soi ; le choix reste dans
l'adresse (`/dossiers/<nom>?level=simple&affichage=page`). Une saisie refusée
par SimpleRene garde l'écran : on ne passe pas à la suite avec une valeur
invalide. La dernière étape (ou question) propose « Enregistrer le dossier ».
La forme est choisie par position du niveau dans la liste des niveaux
configurés : elle reste juste avec d'autres noms de niveaux.

### Aperçu A4 : imprimer, enregistrer en PDF

Chaque dossier a un bouton **Aperçu A4** (`/dossiers/<nom>/a4`) : la même description, mise en page sur une feuille A4. *Imprimer / Enregistrer en PDF* ouvre la fenêtre d'impression du navigateur (choisir « Enregistrer au format PDF » pour télécharger le fichier) — aucune bibliothèque PDF dans Pharo.

- **Niveau** Simple, Base ou Expert : une feuille différente par niveau (adaptation sur papier) ;
- **Vierge** : un formulaire à remplir à la main (lignes, cases ☐ pour les choix et les Oui / Non, date à compléter) ;
- **Avec la trace Ψ en annexe** : les modifications du modèle, datées, sur une page à part (piste d'audit) ;
- **Zone de signature** : « Fait à…, le… », signature de la personne concernée et du responsable.

En-tête (domaine, dossier, niveau, état, date), sections en tableau libellé / réponse, « Non renseigné » pour un champ vide, champs masqués à ce niveau signalés, numérotation « Page 1 / 2 », sections jamais coupées en bas de page, toujours noir sur blanc (même en mode sombre). Les explications ne sont pas imprimées (elles restent dans l'application). Les options sont dans l'adresse (`?level=base&vierge=1&trace=1&signature=0`) : un aperçu se partage tel quel. Les tests vérifient le PDF produit (format A4, nombre de pages) et l'accessibilité de l'aperçu, pour chaque domaine.

### Dossiers

L'application web gère **plusieurs dossiers**, chacun à sa propre adresse :

- `http://localhost:8080/` : la liste des dossiers (enregistré, modifié, non enregistré), *Nouveau dossier*, *Supprimer* ;
- `http://localhost:8080/dossiers/<nom>` : le formulaire de ce dossier, avec *Enregistrer* (vérifie tout le dossier, puis écrit son fichier), *Enregistrer sous…* (une copie indépendante, sous un autre nom) et *Réinitialiser*. L'état du dossier est affiché en haut de la page.

Les dossiers sont des fichiers STON (valeurs, modifications Ψ et trace) rangés dans le **même répertoire que la fenêtre Pharo** (`<image>/axpl-dossiers`) : un dossier enregistré d'un côté s'ouvre de l'autre. Un dossier créé mais pas encore enregistré reste en mémoire dans Pharo. Le serveur traite une requête à la fois, pour que deux saisies simultanées ne s'entremêlent pas.

```st
AXPLWebServer new
    targetObject: ClientHopital new;           "la classe des nouveaux dossiers"
    dossiersDirectory: '/chemin/vers/dossiers'; "facultatif"
    start: 8080.
```

| Route | Description |
|---|---|
| `GET /api/dossiers` | La liste : `[{id, saved, unsaved}]` |
| `POST /api/dossiers` `{name}` | Crée un dossier vide (refusé si le nom existe ou contient `/ \ :`) |
| `DELETE /api/dossiers/<id>` | Supprime le dossier et son fichier |
| `GET /api/dossiers/<id>/form?level=…[&requiredOnly=true]` | Comme `/form`, plus `dossier: {id, saved, unsaved}` |
| `POST /api/dossiers/<id>/field`, `/reset`, `/psi/…` | Comme les routes sans dossier |
| `POST /api/dossiers/<id>/save` | Vérifie, puis écrit le fichier : `{saved, invalid}` |
| `POST /api/dossiers/<id>/save-as` `{name}` | Copie sous un autre nom : `{saved, id, invalid}` |

Les routes sans `/api/dossiers` (`/form`, `/field`, `/psi/…`) restent valables : elles agissent sur l'objet donné au démarrage, en mémoire.

### Page publique : AXΨL Public (sans compte)

La page `/` est ouverte à tout le monde, sans inscription ni connexion :
présentation (accroche, texte, image), nos solutions, actualités et
annonces officielles, événements publics, secteurs d'activité, appel à
l'action, et un pied de page (À propos, Contact, Aide, Confidentialité,
coordonnées). Un visiteur y voit « Se connecter » et « Demander un
compte » ; une personne connectée, « Mon espace ».

- **Rien d'interne n'est public** : la page ne montre que ce que
  l'administrateur y a écrit, par des routes à part (`/api/public…`).
  Dossiers, domaines, comptes et journal répondent 401 sans session.
- **Nous contacter** (`/contact`) et **Demander un compte**
  (`/demande-de-compte`) : nom, e-mail, téléphone et organisation
  (facultatifs), message, consentement obligatoire. Contre les abus : un
  champ caché piège les robots (rien n'est gardé), 3 envois par adresse et
  par heure, 30 en tout par heure, 200 demandes en attente au plus.
- **Demandes** (`/demandes`, menu de l'administrateur de la plateforme) :
  accepter une demande de compte (identifiant et rôle choisis, lecteur par
  défaut) crée le compte dans l'organisation principale avec un mot de
  passe temporaire, affiché une fois, à transmettre ; la personne le
  change à sa première connexion. Ou refuser ; un message se marque
  « traité ». **Aucun compte n'est créé automatiquement.**
- **Modifier la page publique** (`/site/modifier`) : rubriques actives et
  ordre, textes du bandeau, solutions, actualités et annonces (image,
  lien vers une vidéo ou un article, dates de début et de fin de
  publication), événements, secteurs, appel à l'action, coordonnées et
  textes des pages. Brouillon, aperçu, puis publication.
- **Images** : PNG, JPEG ou WebP, 500 Ko au plus, reconnues d'après leur
  contenu (pas de SVG) ; servies par `/api/public/images/<nom>`.
- **Langue** : le visiteur choisit français ou anglais (en haut, avant le
  thème) ; voir « Langue de l'interface » plus bas.
- Le texte « Confidentialité » est un **modèle à compléter** et à faire
  valider avant publication.

### Charte graphique

- **Couleurs du logo Pharo** : bleu Pharo `#3d9bd8` (accents, dégradés),
  `#1f6fa8` pour le texte et les boutons (lisible sur blanc), bleu nuit
  `#0e2a47`, lumière du phare `#f5b82e` ; en clair et en sombre
  (variables CSS en tête de `web/app.css`).
- **Logo AXΨL** : Ψ blanc sur dégradé bleu, lumière du phare qui pulse.
- **Page publique** : bandeau avec faisceau de phare, titre en dégradé,
  icônes colorées, cartes qui apparaissent au défilement.
- **Espace de travail** : barre latérale sur grand écran (dès 1100 px), avec
  la rubrique Administration selon les droits ; menu en haut sur téléphone.
- Toutes les animations s'arrêtent si l'appareil demande moins de
  mouvement (`prefers-reduced-motion`).

### Référencement

`GET /robots.txt` ouvre les pages publiques et ferme l'espace de travail et
l'API ; `GET /sitemap.xml` liste les pages publiques. Lighthouse mesure aussi
le référencement (seuil 90) de l'accueil et de la page Contact.

### Langue de l'interface (français ou anglais)

Le choix **FR/EN** est en haut de chaque page, pour tout le monde. Il change
toute l'interface : menus, boutons, formulaires, messages du serveur,
titres d'onglet. Il est **gardé avec le compte** (`POST /api/me/language`,
`{"language": "en"}`) : l'administrateur peut travailler en anglais pendant
qu'un concepteur garde le français, même sur le même ordinateur. Sans compte,
le choix est gardé dans le navigateur.

- Le français est écrit dans le code ; l'anglais vient du dictionnaire
  `web/i18n/en.json`, servi par Pharo (`GET /i18n/en.json`) et chargé
  seulement quand l'anglais est choisi. Le navigateur y traduit chaque texte
  affiché ; une phrase variable y est un modèle (`« {} » ajouté ({}).` →
  `“{}” added ({}).`).
- `npm run i18n` relève tous les textes de l'interface (web/app.js,
  web/app.html et les sources Pharo) dans `web/i18n/strings.json` ;
  `npm run check:i18n` (dans `npm run lint`, donc dans la CI) échoue si un
  texte n'a pas sa traduction dans `en.json`. Après avoir ajouté un texte :
  `npm run i18n`, traduire les nouvelles entrées de `en.json`, puis
  `npm run sync`.
- Restent tels qu'ils ont été écrits : les données (noms des dossiers,
  valeurs saisies) et les textes rédigés par les administrateurs (page
  publique, portail, libellés des documents créés sur le web).

| Route | Rôle |
|---|---|
| `GET /api/public` | La page publiée (tout visiteur) |
| `GET /api/public/images/<nom>` | Une image de la page (tout visiteur) |
| `POST /api/public/contact` `{kind: contact\|compte, name, email, phone?, organisation?, message, consent}` | Un message ou une demande de compte (tout visiteur) |
| `GET`/`POST /api/public-site/draft`, `POST …/preview`, `POST …/publish`, `POST …/images` `{data}` | Brouillon, aperçu, publication, image (administrateur de la plateforme) |
| `GET /api/requests`, `POST /api/requests/<id>/accept` `{login, role}`, `…/refuse`, `…/done` | Les demandes reçues (administrateur de la plateforme) |

Enregistré à part des organisations : `axpl-public/site.ston`,
`axpl-public/images/`, `axpl-public/demandes.ston` (à côté de
`axpl-dossiers`).

### Mon espace : portail de l'organisation

La page `/espace` est le portail de l'organisation (l'accueil après la connexion) : huit blocs prédéfinis
— Bienvenue, Annonces importantes, Accès rapide, Actualités, Événements à
venir, Mes tâches, Indicateurs, Documents. La liste des domaines est
désormais sur `/domaines` (menu « Domaines »).

- **L'administrateur** ouvre « Modifier l'accueil » (`/espace/modifier`) :
  pour chaque bloc, actif ou non, ordre (↑ ↓), titre affiché et rôles qui le
  voient (aucun rôle coché = tout le monde). Il rédige le message de
  bienvenue, les annonces (info ou importante), les actualités, les
  événements (jour, heure, lieu), les liens utiles et choisit les accès
  rapides. Chaque annonce, actualité ou lien peut avoir une date de début et
  de fin de publication.
- **Brouillon, aperçu, publication** : « Enregistrer le brouillon » ne change
  pas l'accueil des autres ; « Aperçu » montre l'accueil tel qu'un rôle
  donné le verra ; « Publier » le rend visible à tous.
- **Chacun voit ce qui le concerne** : les blocs réservés à d'autres rôles
  n'apparaissent pas, les accès rapides sans le droit nécessaire sont
  retirés, « Mes tâches » et « Documents » reprennent ses propres dossiers.
- **Contrôles** : liens commençant par `/` ou `https://` seulement (pas de
  `javascript:`), dates réelles, début avant fin, textes limités en taille.
  Enregistrement, aperçu et publication sont journalisés.

| Route | Rôle |
|---|---|
| `GET /api/portal` | Le portail publié, filtré pour la personne connectée |
| `GET`/`POST /api/portal/draft` | Le brouillon (administrateur) |
| `POST /api/portal/preview` `{config, role}` | L'aperçu pour un rôle (administrateur) |
| `POST /api/portal/publish` | Publie le brouillon (administrateur) |

Enregistré en STON dans `<organisation>/axpl-domaines/portail/portail.ston`.

### Assistant de conception (M15)

Dans le studio, la carte « Assistant » :

- **Proposer un formulaire** : à partir d'une description en quelques mots
  (« Inscription au club : nom, prénom, date de naissance, téléphone,
  langues parlées, signature »), l'assistant propose les champs, leurs
  types, leurs explications, leurs règles et les contrôles (une date de
  fin suit la date de début), et dit pourquoi chaque champ est là ;
- **Vérifier la cohérence** : il relève les incohérences du document
  (champ obligatoire jamais montré, condition ou calcul qui dépend d'un
  champ masqué, liste à un seul choix, montant sans minimum, valeur par
  défaut hors bornes, libellés presque identiques, dates de début et de
  fin sans contrôle, aucun champ obligatoire).

Une proposition n'est **jamais publiée seule** : Pharo la vérifie comme
toute description (`AXPLDomain fromDictionary:`), le studio la montre
(champs et aperçu), et l'enregistrement exige la case « J'ai relu cette
proposition et je l'approuve » — le serveur refuse une proposition non
approuvée, et le journal note qui l'a approuvée.

Par défaut, l'assistant applique des règles (`AXPLAssistant rules`), sans
service extérieur ni donnée envoyée hors du serveur. Un modèle de langage
se branche avec `AXPLAssistant engine: [ :description | ... ]` : sa
réponse passe par la même vérification, le même aperçu et la même
approbation.

### Studio de création (M04)

L'éditeur d'un document (« Nouveau document », « Modifier », « Dupliquer »)
est un studio :

- **palette de composants** : un clic sur un type ajoute le champ à la fin ;
  glissé parmi les champs, il s'insère à l'endroit lâché. Chaque champ se
  déplace aussi par sa poignée ⠿ (ou ↑ ↓ au clavier) ;
- **types** : texte, texte long, nombre entier, nombre décimal, montant,
  oui/non, date, date et heure, liste (un choix), liste à choix multiples
  (cases à cocher), courriel, téléphone, identifiant (NIF, STAT, CIN),
  tableau, calcul, référence, pièce jointe, image, signature ;
- **propriétés d'un champ** : libellé, description (affichée sous le
  libellé), type, valeur par défaut, obligatoire, règles, condition
  d'affichage, explications, niveau, largeur (normale ou toute la ligne),
  actif / inactif ; l'**identifiant technique** (EX-04-03) est un UUID
  attribué à la création, qui ne change plus et ne se fabrique pas (un
  identifiant inconnu est refusé, seule la restauration d'une version
  reprend les siens). Renommer un champ garde les valeurs des dossiers
  (rangées avec l'identifiant de leur champ), et les règles qui le
  citent le suivent : condition, calcul, contrôle de cohérence, recopies
  d'une référence, et l'affichage des documents qui citent celui-ci. Un
  ancien libellé repris par un autre champ désigne ce champ-là. Les
  documents plus anciens gardent leurs identifiants (leur premier
  libellé) ;
- **sections** : renommer (tous leurs champs suivent), monter, descendre,
  masquer (ni affichée, ni vérifiée) ;
- **aperçu du formulaire**, à jour à chaque modification, puis
  enregistrement : Pharo revérifie tout, et le journal garde chaque
  version (M13).

Un champ inactif ou d'une section masquée disparaît des dossiers sans
perdre ses valeurs : réactivé, il revient tel quel.

### Bibliothèque de modèles (M05)

Dans un domaine, « + Ajouter un document » ouvre la bibliothèque, filtrable
par **catégorie** (Commerce, Santé, Éducation, Ressources humaines,
Administration, Gestion de projet, Général : les modèles sectoriels) :

- **vierge** : « Document vierge », un premier champ à renommer ;
- **prédéfinis** (`AXPLTemplates`) : facture, devis, bon de commande, reçu,
  fiche client, fiche de stock (stock actuel calculé), fiche patient,
  fiche d'inscription, fiche étudiant (moyenne de 0 à 20), fiche employé
  (salaire au niveau expert, fin de contrat si ce n'est pas un CDI),
  demande de congé, note de frais, attestation, demande administrative,
  procès-verbal de réunion, rapport, suivi de projet (la fin prévue suit
  le début) ;
- **personnalisés** : sur la page d'un document, « Enregistrer comme
  modèle » l'ajoute à la bibliothèque de l'organisation ;
- **partagés** : le même bouton, « Visible par : toutes les
  organisations » ; seule l'organisation qui l'a partagé (ou un
  administrateur de la plateforme) le retire.

Un modèle contient la structure, les champs, les règles (longueurs,
bornes, unicité, conditions, contrôles), les calculs, les explications,
les niveaux d'accès de chaque champ (les permissions par défaut :
simple, base, expert) et l'apparence (l'en-tête du document). Il ne
contient **jamais** les dossiers, ni les valeurs écrites à la main
(valeurs par défaut d'un texte, d'un nombre…), ni de lien vers les
documents de l'organisation : une référence devient un champ texte.
Retirer un modèle garde les documents déjà créés d'après lui.

Enregistrés en STON : `<organisation>/axpl-domaines/modeles/<id>.ston`
(personnalisés) et `axpl-modeles-partages/<id>.ston` à côté des comptes
(partagés). API : `GET /api/templates`, `POST /api/templates {model,
title, description, category, shared}`, `DELETE /api/templates/<id>`
(permission *publication*, notée au journal).

Tests : `AXPLLibraryTest` (Pharo) et « bibliothèque de modèles… (M05) »
(Playwright).

### Organisations : des espaces de travail isolés (M01)

L'installation est l'**organisation principale** ; ses administrateurs
gèrent la plateforme : menu du compte → **Organisations**.

- **Nouvelle organisation** : son nom, sa devise, sa langue et son premier
  administrateur (mot de passe donné ou tiré au hasard, à changer à la
  première connexion). **Ajouter un administrateur**, **Renommer**.
- **Suspendre** : ses comptes sont déconnectés et ne se reconnectent plus ;
  ses données restent intactes. **Réactiver** les rend.
- Chaque organisation configure elle-même, dans **Paramètres** : nom,
  adresse, pays, téléphone, courriel, langue, devise, logo (affiché en haut
  de chaque page) et taux de taxe.

Isolation : chaque organisation a son répertoire
(`axpl-organisations/<id>/` : dossiers, documents, domaines, en-têtes,
paramètres, journal, sauvegardes). Le serveur sert à chaque compte les
données de son organisation seulement — un administrateur d'organisation
ne voit ni les dossiers, ni les comptes, ni le journal des autres. Les
données d'avant M01 restent à leur place, dans la principale. Les
documents décrits par des classes Pharo sont communs à toutes.

API (administrateurs de la plateforme) : `GET/POST /api/organisations`,
`POST /api/organisations/<id>` {name, state}, `POST
/api/organisations/<id>/admins` {login, name, password?}.

### Domaines d'activité : décrire, catégoriser, désactiver, archiver, dupliquer (M02)

Sur la page d'un domaine, **Modifier** change son nom, sa description, sa
catégorie (Commerce, Santé, Éducation, Ressources humaines…) et son état :

- **Actif** : tout est permis ;
- **Désactivé** : ses dossiers se consultent et se modifient, mais on n'y crée
  plus de dossiers ;
- **Archivé** : de plus, on n'y range plus de documents ; il passe dans
  « Domaines archivés » en bas de l'accueil. Le remettre « Actif » le rouvre.

**Dupliquer** crée un nouveau domaine actif avec une copie modifiable de
chacun de ses documents (les références entre eux suivent les copies) et de
ses en-têtes. Les dossiers ne sont pas copiés.

API : `POST /api/sectors/<id>` {title, description, category, state},
`POST /api/sectors/<id>/duplicate` {title}, `GET /api/sector-categories`.

### Règles de validation et conditions (M08)

Dans l'éditeur d'un document, chaque champ a un bloc **Règles** :

- longueur minimale et maximale d'un texte ;
- minimum et maximum d'un nombre, d'un montant ou d'une date (AAAA-MM-JJ) ;
- **unique** : deux dossiers du document ne peuvent pas avoir la même valeur
  (majuscules ignorées) ;
- **condition** : le champ n'est *visible* que si, ou devient *obligatoire*
  quand, un autre champ est rempli, vide, vaut ou ne vaut pas une valeur.

La carte **Contrôles de cohérence** compare deux champs (dates, nombres,
montants, calculs) : « Fin » ≥ « Début », « Acompte » ≤ « Total TTC »…, avec
un message au choix. Tout est déclaratif (aucun code fourni par
l'utilisateur) ; les longueurs et bornes sont aussi données au navigateur
(`maxlength`, `min`, `max`), mais c'est Pharo qui décide à l'enregistrement.
Un champ masqué par sa condition n'est ni affiché, ni imprimé, ni vérifié.

**Taux de taxe** : les taux ne sont pas écrits en dur dans les formules.
Dans **Paramètres → Taux de taxe**, l'administrateur règle des taux nommés
(TVA 20 % par défaut, IR, taxe de séjour…) ; un calcul les cite entre
accolades : `arrondi([Total HT] * {TVA}; 0)`. Changer un taux change le
calcul de tous les documents sans les modifier ; un taux inconnu donne une
valeur vide. Les modèles prêts (facture, devis) utilisent `{TVA}`. La
fonction `pourcentage(x; p)` calcule p % de x (une remise, par exemple).

### Modèle d'impression distinct du formulaire (M12)

La page **En-tête et logo** d'un document est aussi son modèle d'impression :

- **pied de page** (mentions légales, RIB…), en bas de chaque page imprimée ;
  il se partage, comme le logo, avec le domaine d'activité ;
- **titre imprimé** (« FACTURE », « BON DE COMMANDE ») à la place du nom du
  document ;
- **ne pas imprimer les champs vides** ;
- **champs imprimés** : décocher ceux qui restent dans la saisie mais ne
  s'impriment jamais (notes internes…) ;
- **cases de signature** : une par ligne (4 au plus), sinon les deux cases
  habituelles.

La mise en page reste propre au document, même quand l'identité (nom, logo,
pied de page) vient du domaine. L'aperçu A4 (Imprimer, Enregistrer en PDF)
l'applique ; la pagination « page n / N » était déjà en place.

### Paramètres, sauvegarde et état du serveur (M14)

Page **Paramètres** (`/parametres`, menu de l'administrateur) :

- **Organisation** : nom (affiché dans l'en-tête à côté du logo), adresse,
  pays et **devise par défaut** des nouveaux montants (l'Ariary au départ ;
  un document garde la devise choisie pour chacun de ses champs). Une
  valeur invalide est refusée en français. Tout le monde lit ces
  paramètres ; seul l'administrateur les change (noté au journal).
- **Sauvegarde** : un seul fichier JSON (`axpl-sauvegarde-AAAA-MM-JJ.json`)
  avec les dossiers et leurs statuts, les documents décrits sur le web
  (versions, en-têtes, domaines, compteurs) et les paramètres. Les comptes
  (mots de passe) et le journal n'y sont pas.
- **Restaurer** : choisir un fichier de sauvegarde, confirmer. Tout est
  vérifié avant de toucher à quoi que ce soit (format, chemins : rien ne
  s'écrit hors des répertoires sauvegardés) ; l'état actuel est d'abord
  gardé dans `<image>/axpl-sauvegardes/avant-restauration-….json`. Les
  comptes et le journal ne changent pas ; la restauration y est notée.
- **État du serveur** : démarrage, version de Pharo, nombre de dossiers,
  documents, comptes et événements, date de la dernière sauvegarde, place
  occupée par les dossiers, les documents et le journal.
- API : `GET/POST /api/settings`, `GET /api/backup`,
  `POST /api/backup/restore`, `GET /api/status` (administration, sauf la
  lecture des paramètres).

### Recherche, tableau de bord et export CSV (M11)

- **Tableau de bord** (`/tableau-de-bord`, lien dans l'en-tête) : le nombre
  de dossiers par statut (chaque case mène à la recherche filtrée), les
  dossiers **à valider** (si le rôle valide), **vos dossiers rejetés**, les
  derniers modifiés, le nombre par document et, pour un administrateur,
  l'activité récente du journal. Seuls les dossiers que la personne peut
  voir sont comptés.
- **Recherche** (`/recherche`) : un texte cherché dans le nom du dossier, son
  document et la valeur de ses champs (jamais dans un mot de passe), et des
  filtres : document, statut, personne (créé ou modifié par), période de
  dernière modification ; tri par date, nom, document ou statut. Les
  filtres restent dans l'adresse : une recherche se garde en favori.
- **Exporter en CSV** : les dossiers trouvés, avec les mêmes filtres.
  Fichier UTF-8 avec séparateur `;` qui s'ouvre tel quel dans un tableur
  en français ; avec un document choisi, une colonne par champ. Une valeur
  qui commence par `= + - @` est précédée d'une apostrophe (pas de formule
  exécutée par le tableur). Il faut le droit *exportation* (le lecteur ne
  l'a pas : bouton masqué, et le serveur répond 403), et chaque export est
  noté au journal.
- API : `GET /api/search`, `GET /api/dashboard`, `GET /api/export.csv`
  (paramètres `q model status sector by from to sort`).

### Journal et versions (M13)

**Le journal** note chaque action qui change quelque chose, chaque connexion et chaque refus. Pour chaque événement, il garde :
- la date ;
- la personne : identifiant et nom ;
- l'action et l'objet (dossier, document, domaine, compte, session) ;
- pour une saisie, la valeur **avant** et la valeur **après** ;
- le **résultat** : fait, ou refusé avec la raison (droit insuffisant, dossier verrouillé…).

Les lectures (GET) ne sont pas notées. Les mots de passe n'y entrent jamais : un champ mot de passe est noté « •••• ».

- **Page Journal** (`/journal`, menu de l'administrateur) : recherche libre, filtres par personne, type d'action (connexions, comptes, dossiers, circuit, documents, domaines), résultat et dates. Les filtres restent dans l'adresse.
- **Journal du dossier** : un volet du cadre « Circuit » liste les saisies et les actions sur ce dossier.
- **Stockage** : un fichier par mois, `axpl-journal/journal-AAAA-MM.ston`, à côté des dossiers. Aucune route ne modifie ni n'efface le journal.

**Les versions des documents** (EX-08-01, 08-02, 08-04) : chaque enregistrement d'un document créé sur le web publie une version numérotée (1, 2, 3…, sans trou ni doublon), avec sa date, la personne et une note facultative (champ *Note de version* du Studio). Son contenu est scellé par une empreinte SHA-256, calculée sur une écriture canonique de la description (clés triées). Une version modifiée hors d'AXΨL ne correspond plus à son empreinte : elle est signalée et ne se restaure plus. Les documents et versions d'avant ce suivi reçoivent leur empreinte une fois, au premier chargement, avec une date de publication inconnue.

La page *Versions* (bouton sur la page du document, `/domaines/<id>/versions`) montre la version actuelle et, pour chaque version gardée, ce qui a changé depuis :
- les champs ajoutés et retirés ;
- pour chaque champ modifié, les propriétés qui ont changé : obligatoire, type, niveau, choix…

**Restaurer** publie une nouvelle version identique à l'ancienne (EX-07-09) : rien ne se perd, et les numéros restent croissants.

**Chaque dossier garde sa version** (EX-08-03) :
- un dossier soumis, en validation, validé ou archivé s'affiche, s'imprime et se vérifie avec la version du document qu'il avait à sa soumission, même après d'autres publications ou un redémarrage ;
- un brouillon ou un dossier rejeté passe à la version actuelle, chaque valeur retrouvant son champ par son identifiant technique : seul si la matrice de compatibilité le permet pour lui, sinon à sa demande (voir plus bas) ;
- retirer la soumission, rejeter ou rouvrir fait passer le dossier à la version actuelle ;
- quand le fichier d'un dossier passe d'une version à une autre (à son enregistrement ou à sa soumission), son historique le dit ;
- l'encadré *Circuit* du dossier indique sa version (« Version 3 du modèle ») et, si le document a avancé, la version actuelle.

**Aucune valeur n'est perdue** (EX-08-08, 08-09). Quand un brouillon passe à une nouvelle version et qu'une valeur n'y a plus sa place (champ désactivé, option retirée d'une liste, type qui ne l'accepte plus), elle est mise de côté dans le dossier :
- le panneau *Valeurs non reprises* du dossier la montre, avec la raison et les versions concernées ;
- **Copier** la met dans le presse-papiers (ou la sélectionne), pour la recopier dans un autre champ ;
- **Ignorer** la retire du panneau, avec la date et la personne ; elle reste gardée dans le fichier du dossier ;
- à l'enregistrement, le passage est daté et noté champ par champ (repris, modifié, non repris), et l'historique du dossier le résume : « Le dossier passe de la version 1 à la version 2 de son modèle. Repris : 1 ; non repris (voir « Valeurs non reprises ») : « Ville ». » ;
- plusieurs publications avant un enregistrement donnent autant de passages notés.

**La matrice de compatibilité** (EX-08-06, EX-08-10) est la seule source qui classe une modification d'un document, avant sa publication (`AXPLCompatibility`, publiée par `GET /api/compatibility`). Elle compare l'ancienne et la nouvelle version champ par champ, par identifiant stable, et donne pour chaque modification ce qui arrive aux brouillons ; un dossier soumis, en validation, validé ou archivé garde toujours sa version (CV).

| Modification | Brouillons | Condition |
|---|---|---|
| Ajouter un champ facultatif | MA | Aucune |
| Ajouter un champ obligatoire | MC | L'utilisateur le renseigne avant soumission |
| Renommer un champ | MA | L'identifiant stable ne change pas |
| Changer le niveau d'affichage | MA | |
| Rendre un champ existant obligatoire | MC | Justification (note de version) |
| Assouplir une règle (longueur, borne, masque, unicité, option ajoutée) | MA | |
| Durcir une règle | MC | Justification ; valeurs déjà saisies revérifiées |
| Changer une condition de visibilité | MA avec avertissement | |
| Désactiver un champ | MC | La valeur est gardée (valeurs non reprises) |
| Retirer une option déjà choisie | MC | L'utilisateur choisit une autre option |
| Changer le type d'un champ | RP, sauf conversion définie : MC | Conversions : entre texte, texte long, courriel, téléphone, identifiant ; d'une liste vers un texte ; d'un entier vers un nombre |
| Remplacer un champ par plusieurs | RP | Aucune transformation déclarée n'existe encore |
| Supprimer un champ | RP si des dossiers ont une valeur (désactivez-le), sinon MC | Aucune suppression de données |
| *Précision :* présentation (titre, explication, description, section, largeur, ordre) | MA | |
| *Précision :* calcul ou recopie (formule, valeur par défaut, numérotation, devise, verrouillage, affichage d'une référence) | MA avec avertissement | Les valeurs calculées sont recalculées |
| *Précision :* option qu'aucun dossier n'utilise retirée | MA | |
| *Précision :* type d'un champ sans aucune donnée | MA | Rien à convertir |
| *Précision :* colonnes d'un tableau, document cité ou choix multiple d'une référence | MC | |
| *Précision :* toute autre modification | RP | Absente de la matrice : refusée |

MA : migration automatique ; MC : migration avec confirmation ; RP : publication refusée ; CV : conservation de l'ancienne version. Les lignes « précision » couvrent ce que le Studio sait modifier et que le cahier ne nomme pas.

À la publication :
- un RP refuse la publication (409) avec son explication, et rien ne change ; le Studio l'affiche dans ses erreurs ;
- une modification à risque (champ rendu obligatoire, règle durcie) demande une justification, qui devient la note de la version (422 sans elle) ;
- avant d'enregistrer, le Studio demande au serveur l'analyse d'impact (`POST /api/domains/<id>/check`) : la classe de chaque modification, et combien de brouillons passeront seuls à la nouvelle version, combien attendront leur auteur, combien de dossiers soumis ou clos garderont la leur. Elle s'affiche quand une justification est demandée ou qu'un brouillon attendra.

Dans les dossiers, la décision se prend dossier par dossier : un MC qui dépend des données ne compte que s'il touche ce dossier (une option retirée qu'il n'a pas choisie, une règle durcie que sa valeur respecte encore, un champ désactivé qu'il n'a pas rempli). Un brouillon passe seul à la nouvelle version si rien ne demande sa confirmation et qu'aucune de ses valeurs ne serait mise de côté. Sinon il garde sa version et le bandeau *Nouvelle version du modèle* dit ce qui changerait pour lui ; **Passer à la version n** l'y fait passer (`POST /api/dossiers/<id>/migrate`), avec l'historique de migration et les valeurs non reprises. Un passage automatique est écrit dans le fichier à l'enregistrement suivant : d'ici là, après un redémarrage, le brouillon repart de la version de son fichier.

| Route | Rôle |
|---|---|
| `GET /api/journal?q=&by=&action=&objectType=&object=&result=&from=&to=&limit=` | Le journal, du plus récent au plus ancien (administration ; 200 par défaut, 500 au plus) |
| `GET /api/dossiers/<id>/journal` | Le journal d'un dossier (lecture) |
| `GET /api/domains/<id>/versions` | Les versions et leurs différences avec la description actuelle |
| `GET /api/domains/<id>/versions/<n>` | La description de la version *n* |
| `POST /api/domains/<id>/versions/<n>/restore` | La remet en place (publication) |
| `GET /api/compatibility` | La matrice de compatibilité |
| `POST /api/domains/<id>/check` | L'analyse d'impact d'une modification, sans rien publier (publication) |
| `POST /api/dossiers/<id>/migrate` | Le brouillon passe à la version actuelle de son modèle (modification ; refusé sur un dossier verrouillé) |
| `GET /api/dossiers/<id>/migrations` | Les passages du dossier d'une version à l'autre, champ par champ, et toutes ses valeurs non reprises (lecture) |
| `POST /api/dossiers/<id>/not-carried/<n>/ignore` | Ignore la valeur non reprise *n* (modification ; refusé sur un dossier verrouillé) |

Tests : `AXPLJournalTest` côté Pharo couvre :
- les filtres et la relecture du journal ;
- l'avant et l'après d'une saisie ;
- les connexions et les refus, sans mot de passe ;
- les droits ;
- les versions : différences, restauration, suppression.

Côté web, Playwright vérifie :
- une saisie notée dans le journal du dossier et sur la page Journal, avec les filtres ;
- la comparaison et la restauration d'une version ;
- le panneau *Valeurs non reprises* : copier, ignorer, et le passage noté ;
- la matrice dans le Studio (suppression refusée, analyse d'impact avec justification) et le bandeau *Nouvelle version du modèle* ;
- un document archivé ;
- l'accessibilité.

`AXPLCompatibilityTest` (noyau) vérifie chaque ligne de la matrice, une modification par test, et les conversions ; `AXPLCompatibilityWebTest` (serveur) le refus d'une publication, la justification, l'analyse d'impact et la règle pour chaque état de dossier (brouillon, rejeté, soumis, en validation, validé, archivé). `AXPLNotCarriedTest` (Pharo) couvre la valeur gardée après un redémarrage, le résumé de l'historique, deux publications sans enregistrement, et les refus (404, 409). `AXPLModelArchiveTest` (Pharo) couvre l'archivage d'un document.

**Un document archivé** (EX-08-07) n'accepte plus de nouveaux dossiers : ni création ni « Enregistrer sous ». Sa description ne change plus : une modification est refusée (409) tant qu'il n'est pas désarchivé. Ses dossiers restent lisibles, suivent leur circuit et s'exportent en CSV.

- On l'archive depuis sa page, dans « Plus d'actions », avec « Archiver le document ». Le même menu propose ensuite « Désarchiver le document ».
- L'archivage ne publie pas de version. Il est rangé à part, dans `axpl-domaines/archives/`, donc il est compris dans la sauvegarde et survit à un redémarrage.
- Le journal le note (« Archivage d'un document », « Désarchivage d'un document »).
- La liste des domaines montre un badge *Archivé*.
- Route : `POST /api/domains/<id>/archive {archived}`, avec `archived: false` pour rouvrir. Une classe Pharo décrite ne s'archive pas (404).

### Circuit des dossiers : soumettre, valider, rejeter (M09)

Chaque dossier a un **statut**, affiché dans son cadre « Circuit » et dans la liste des dossiers :

```
Brouillon ─Soumettre─▶ Soumis ─Prendre en charge─▶ En validation ─Valider─▶ Validé ─Archiver─▶ Archivé
                         │ └──────────Rejeter (commentaire)──────────┐            │
                         └─Retirer la soumission─▶ Brouillon   Rejeté ─Soumettre─▶ Soumis
                                                    Validé ─Rouvrir (commentaire)─▶ Brouillon
Soumis, En validation ─Demander une correction (motif)─▶ En correction ─Renvoyer─▶ En validation
```

| Action | Depuis | Permission | Règle |
|---|---|---|---|
| Soumettre | Brouillon, Rejeté | modification | dossier enregistré, sans modification en cours, chaque champ valide |
| Retirer la soumission | Soumis | modification | seulement la personne qui l'a soumis |
| Prendre en charge | Soumis | validation | pas la personne qui l'a soumis |
| Valider | Soumis, En validation | validation | pas la personne qui l'a soumis |
| Rejeter | Soumis, En validation | validation | commentaire obligatoire ; pas la personne qui l'a soumis |
| Demander une correction | Soumis, En validation | validation | motif obligatoire ; pas la personne qui l'a soumis |
| Renvoyer | En correction | modification | seulement la personne qui l'a soumis ; dossier complet, comme pour soumettre |
| Archiver | Validé | validation | — |
| Rouvrir | Validé | validation | commentaire obligatoire |

- **Verrouillage** : un dossier Soumis, En validation, Validé ou Archivé ne se modifie plus. Le serveur refuse avec 409 la saisie, Ψ, Réinitialiser, Enregistrer et la suppression. *Enregistrer sous* en fait une copie, qui repart en Brouillon. Un dossier validé ne change donc jamais en silence : pour le modifier, il faut le **rouvrir**, avec un commentaire qui reste dans l'historique.
- **Historique** : chaque transition et chaque commentaire, avec la date, la personne, le statut avant et après, et le commentaire. Toute personne qui peut modifier ou valider peut aussi **commenter** sans changer de statut.
- **Séparation des tâches** : personne, administrateur compris, ne prend en charge, ne valide ni ne rejette un dossier qu'il a lui-même soumis. Un administrateur peut en revanche retirer la soumission d'une autre personne.
- **En correction** (EX-10-01) : le responsable renvoie le dossier à la personne qui l'a soumis, avec un motif. Le dossier redevient modifiable. Une fois corrigé et enregistré, « Renvoyer » le remet en validation chez le même responsable. Le tableau de bord le range dans « Vos dossiers à reprendre », avec les dossiers rejetés.
- **Un responsable unique** (EX-09-06) : la personne qui prend en charge, celle qui demande une correction, ou celle à qui le dossier est confié.
  - Tant que le dossier est en cours (Soumis, En validation, En correction), lui seul, ou un administrateur, le prend en charge, le valide, le rejette, demande une correction ou le **réaffecte** (« Réaffecter… », avec un motif facultatif).
  - On ne confie jamais un dossier à la personne qui l'a soumis, ni à un compte qui ne valide pas ou ne voit pas son domaine.
  - Chaque affectation reste dans l'historique : ancien et nouveau responsable, auteur, date et motif. Le journal la note aussi (« Affectation ou réaffectation »).
- Le circuit est décrit **en données** (`AXPLWorkflow default` : statuts, transitions, permission, commentaire, règle), pour pouvoir plus tard le modifier par document dans le Studio. Le statut de chaque dossier est rangé à côté de ses données, dans `axpl-dossiers/statuts/<dossier>.ston`.

| Route | Rôle |
|---|---|
| `GET /api/dossiers/<id>/workflow` | `{status, statusTitle, locked, submittedBy, responsible, history, actions, canComment, canAssign, assignees}` ; aussi dans `/form`, sous `workflow` |
| `POST /api/dossiers/<id>/workflow` `{action, comment}` | Une transition ; répond avec le nouveau circuit et `dossier` |
| `POST /api/dossiers/<id>/comments` `{text}` | Un commentaire dans l'historique |
| `POST /api/dossiers/<id>/assign` `{to, comment}` | Confie le dossier en cours à un responsable, ou le réaffecte |

Tests : `AXPLWorkflowTest` côté Pharo. Il couvre le circuit, toutes les paires d'états, les permissions et les règles, la correction, l'affectation et la réaffectation, les commentaires, le fichier relu et le verrouillage par le serveur. Côté web, Playwright vérifie :
- soumettre, valider puis rouvrir depuis la page ;
- les refus du serveur ;
- un agent qui soumet, un valideur qui rejette avec un commentaire, puis l'agent qui corrige ;
- une correction demandée puis renvoyée, et une réaffectation, dans l'historique et le journal ;
- le statut dans la liste des dossiers ;
- l'accessibilité.

### Comptes, rôles et sessions (M10)

AXΨL demande maintenant de se connecter. **Première visite** : l'écran « Installation d'AXΨL » crée le compte administrateur (identifiant, nom, mot de passe d'au moins 12 caractères) ; il n'apparaît qu'une fois, tant qu'aucun compte n'existe. Ensuite, menu en haut à droite (initiales) : *Utilisateurs* (administrateur), *Changer le mot de passe*, *Se déconnecter*.

| Rôle | Peut |
|---|---|
| Administrateur | tout, y compris les comptes et les sessions |
| Concepteur | concevoir et publier les documents (Studio, Ψ), créer, modifier, supprimer et exporter les dossiers |
| Valideur | lire, modifier, valider et exporter les dossiers |
| Agent de saisie | créer, modifier et exporter les dossiers |
| Lecteur | lire, sans rien modifier |

Un compte peut être **limité à certains domaines** : il ne voit alors ni les autres domaines, ni leurs documents, ni leurs dossiers, ni leurs fiches dans les liens entre documents. L'interface cache les boutons que le rôle ne permet pas, mais c'est **le serveur** qui décide : chaque route demande une permission (`requiredPermissionFor:`), et une requête sans session reçoit 401, sans le droit 403 avec un message en français.

- **Mots de passe** : PBKDF2-HMAC-SHA256 (sel aléatoire de 16 octets, 5000 itérations gardées par compte), jamais écrits en clair ; comparaison en temps constant. Le fichier `axpl-utilisateurs/utilisateurs.ston`, à côté des dossiers, ne contient ni mot de passe ni jeton.
- **Sessions** : jeton aléatoire dans un cookie `axpl_session` (`HttpOnly`, `SameSite=Strict`, `Secure` derrière HTTPS) ; le serveur n'en garde que l'empreinte. Fin après 30 minutes sans activité, 12 heures après la connexion ; gardées en mémoire (redémarrer Pharo déconnecte tout le monde). L'administrateur voit les sessions ouvertes et peut en fermer une.
- **Connexion** : même message que l'identifiant existe ou non ; 5 essais faux bloquent le compte 15 minutes.
- **Comptes créés par l'administrateur** : mot de passe temporaire (tiré au hasard ou donné), à changer à la première connexion. Réinitialiser le mot de passe ou désactiver un compte ferme ses sessions. Le dernier administrateur actif ne peut être ni désactivé ni rétrogradé, et personne ne désactive son propre compte.
- **Sans comptes** (démonstration, tests) : `server authentication: false` avant `start:`.

| Route | Rôle |
|---|---|
| `GET /api/session` | `{user, setup, authentication}` : qui est connecté, et s'il faut installer |
| `POST /api/setup` `{login, name, password}` | Crée le premier administrateur (une seule fois) |
| `POST /api/session` `{login, password}` / `DELETE /api/session` | Se connecter / se déconnecter |
| `POST /api/me/password` `{current, password}` | Changer son mot de passe (ferme ses autres sessions) |
| `GET /api/users`, `POST /api/users` | Les comptes et les rôles ; créer un compte |
| `POST /api/users/<login>` `{name, role, active, sectors}` | Modifier un compte |
| `POST /api/users/<login>/password` | Nouveau mot de passe temporaire |
| `GET /api/sessions`, `DELETE /api/sessions/<id>` | Les sessions ouvertes ; en fermer une |
| `GET /connexion`, `/utilisateurs`, `/mot-de-passe` | Les pages |

Tests : `AXPLAccountsTest` (PBKDF2 contre des valeurs de référence, fichier, blocage, expiration, rôles) et `AXPLWebAccessTest` (permission de chaque route, cookie, 401/403, domaines limités) côté Pharo ; côté web, `tests/global-setup.mjs` installe ou connecte le compte `admin-e2e` puis Playwright teste la connexion, la création de compte et le changement forcé de mot de passe, les rôles agent et lecteur, le compte limité à un domaine, la fermeture de session, la réinitialisation et la désactivation.

### Sécurité

- **En-têtes de sécurité** sur chaque réponse : politique de contenu stricte (`Content-Security-Policy` : seuls les fichiers servis par Pharo s'exécutent, aucun script ni style écrit dans la page, aucune ressource d'un autre site), `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY` (pas d'affichage dans le cadre d'un autre site), `Referrer-Policy: no-referrer`, `Permissions-Policy`, `Cross-Origin-Opener-Policy` et `Cross-Origin-Resource-Policy` ; l'API JSON n'est jamais mise en cache (`Cache-Control: no-store`).
- **CORS fermé par défaut** : la page est servie par le même serveur, elle n'en a pas besoin. Un frontend séparé s'autorise explicitement : `server allowedOrigins: #('http://localhost:5173')` (avant `start:`).
- **Requêtes refusées** : venant d'un autre site non autorisé (403), ou `POST` sans corps JSON (415) — un formulaire HTML d'un autre site ne peut donc pas modifier le dossier.
- Pour une mise en ligne : servir derrière HTTPS (proxy inverse) et ajouter alors `Strict-Transport-Security`.

### Vérifications de l'application web

L'application web a trois sources, `web/app.html`, `web/app.js` et `web/app.css` ; Pharo les sert depuis `AXPLWebServer class >> appPage`, `appScript` et `appStyle` (`GET /`, `/app.js`, `/app.css`). Les vérifications sont dans `web/` (Node 22) et tournent dans la CI (job *Application web*) contre le **vrai serveur Pharo** :

| Vérification | Outil | Commande (dans `web/`) |
|---|---|---|
| `appPage`, `appScript` et `appStyle` sont à jour avec `web/` | `tools/sync-page.mjs` | `npm run check:sync` (`npm run sync` pour la mettre à jour) |
| HTML valide | html-validate | `npm run lint:html` |
| JavaScript sans erreur ni variable non déclarée | ESLint | `npm run lint:js` |
| Tests de bout en bout, sur ordinateur et téléphone : dossiers (créer, enregistrer, enregistrer sous, supprimer, nom invalide, dossier inconnu), niveaux, contexte, champs masqués, saisie refusée, écriture dans l'objet, « Pourquoi ? », Ψ par les boîtes de dialogue, Enregistrer, Réinitialiser, pas de défilement horizontal, aucune erreur JavaScript | Playwright (Chromium) | `npm test` |
| Chargement et coupure de Pharo : indicateur, saisie gardée puis envoyée au retour, double clic sur Enregistrer | Playwright | inclus dans `npm test` |
| Accessibilité WCAG 2.1 A et AA (page, saisie refusée, boîte de dialogue ouverte, accueil, bandeau hors ligne), en mode clair et en mode sombre | axe-core | inclus dans `npm test` |
| Performance, accessibilité et bonnes pratiques de l'accueil, d'un document, d'un dossier et des utilisateurs, sur ordinateur (préréglage « desktop » de Lighthouse : processeur non ralenti) et téléphone (processeur ralenti ×4) : seuils 90, 100 et 95 ; sous le seuil de performance, médiane de cinq mesures (rapports HTML gardés 14 jours dans la CI) | Lighthouse | `npm run lighthouse` |
| Sécurité : en-têtes, aucune violation de la politique de contenu, CORS fermé, POST non JSON refusé, API non mise en cache | Playwright | inclus dans `npm test` |

En local : `npm ci`, puis démarrer le serveur dans Pharo (`AXPLWebServer onPort: 8080 forTargetObject: ClientHopital new`) et lancer `npm test`. `web/tools/start-server.st` fait la même chose dans une image neuve (c'est ce qu'utilise la CI).

## Licence

MIT License — voir le fichier LICENSE.

## Auteur

RANJARATIANA Doris Michel — ENI Fianarantsoa — 2026
