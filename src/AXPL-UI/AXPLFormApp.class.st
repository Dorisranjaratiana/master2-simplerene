"
""Fenêtre principale du framework AXΨL. Orchestre toutes les relations architecturales.
Disposition (cf. la maquette « Fenêtre AXΨL ») :
  - barre de menus : Dossier, Champs, Ψ — construite par Spec depuis les
    commandes Commander2 (objectif 3) ;
  - barre d'outils : le niveau en trois boutons Simple / Base / Expert (⑨),
    la case « Obligatoires seulement » (contexte, objectif 2), l'état du
    dossier ;
  - au centre, le formulaire dessiné par Spec-Form (AXPLSpecFormPresenter) :
    une carte par section, 3 colonnes, l'étiquette au-dessus du champ, les
    champs masqués et leur raison sous chaque section (①②) ;
  - à droite, AXPLFieldInspectorPresenter : le champ sélectionné, son
    explication aux trois niveaux (②), ses commandes et l'historique Ψ ;
  - en bas, l'état de la validation, Réinitialiser et Enregistrer, puis
    une barre d'état avec le contexte.
Slots principaux :
  - framework : la façade AXPLFramework — porte le metaContainer (source
    unique de vérité) et l'unique moteur Ψ, créés une seule fois dans targetObject:
  - selectedLevel / levelButtons : le niveau choisi (nil = écran neutre)
  - selectedField : le champ montré dans le panneau de droite
  - dossiers STON (objet + modifications Ψ) rangés dans dossiersDirectory
    (par défaut <image>/axpl-dossiers)
updateInterface : méthode centrale qui orchestre ①②⑦⑧⑨⑩.
targetObject: : point d'entrée — crée la façade puis déclenche le rendu.""
"
Class {
	#name : 'AXPLFormApp',
	#superclass : 'SpPresenter',
	#instVars : [
		'formContainer',
		'bodyContainer',
		'statusLabel',
		'targetObject',
		'actionBar',
		'framework',
		'pendingErrors',
		'dossiersDirectory',
		'currentDossierName',
		'formPresenter',
		'requiredOnlyCheckBox',
		'menuContainer',
		'menuBar',
		'selectedLevel',
		'levelButtons',
		'syncingLevelButtons',
		'selectedField',
		'inspector',
		'inspectorContainer',
		'validationLabel',
		'saveButton',
		'dossierLabel',
		'contextLabel'
	],
	#category : 'AXPL-UI',
	#package : 'AXPL-UI'
}

{ #category : 'instance creation' }
AXPLFormApp class >> openOn: anAXPLFramework level: aLevel [
	"Ouvre la fenêtre sur ce formulaire, au niveau donné."
	| app |
	app := self new.
	app framework: anAXPLFramework.
	app open.
	app selectLevel: aLevel.
	^ app
]

{ #category : 'accessing' }
AXPLFormApp class >> designExtent [
	"Taille de la fenêtre : formulaire en 3 colonnes et panneau de droite."
	^ 1180 @ 780
]

{ #category : 'accessing' }
AXPLFormApp class >> inspectorWidth [
	^ 330
]

{ #category : 'layout' }
AXPLFormApp >> defaultLayout [
	^ SpBoxLayout newTopToBottom
		spacing: 8;
		borderWidth: 10;
		add: menuContainer height: 25;
		add: self toolbarLayout height: 32;
		add: bodyContainer expand: true;
		add: contextLabel height: 18;
		yourself
]

{ #category : 'layout' }
AXPLFormApp >> toolbarLayout [
	"Niveau en trois boutons, la case du contexte, puis l'état du dossier."
	| bar |
	bar := SpBoxLayout newLeftToRight
		spacing: 6;
		add: (self newLabel label: 'Niveau') width: 50;
		yourself.
	levelButtons do: [ :each | bar add: each width: 80 ].
	bar
		add: (self newLabel label: '') width: 16;
		add: requiredOnlyCheckBox width: 190;
		add: (self newLabel label: '') expand: true;
		add: dossierLabel width: 260.
	^ bar
]

{ #category : 'layout' }
AXPLFormApp >> formBodyLayout [
	"Zone sous la barre d'outils quand un niveau est choisi : le titre, le
	formulaire (défilant) avec le panneau du champ à sa droite, puis la
	barre d'actions. Elle est remplacée d'un bloc (bodyContainer layout:) :
	une barre construite masquée gardait une hauteur nulle une fois
	réaffichée — les boutons n'étaient plus qu'une fine ligne."
	^ SpBoxLayout newTopToBottom
		spacing: 8;
		add: statusLabel height: 24;
		add: (SpBoxLayout newLeftToRight
			spacing: 12;
			add: (SpScrollableLayout with: formContainer) expand: true;
			add: (SpScrollableLayout with: inspectorContainer) width: self class inspectorWidth;
			yourself) expand: true;
		add: actionBar height: 32;
		yourself
]

{ #category : 'initialization' }
AXPLFormApp >> initializePresenters [
	statusLabel := self newLabel
		label: self class neutralMessage;
		displayBold: [ true ];
		yourself.
	"Le niveau : trois boutons à bascule, un seul enfoncé. Aucun au départ
	(écran neutre) : choisir un niveau affiche directement son formulaire."
	levelButtons := OrderedDictionary new.
	AXPLFormBuilder levels do: [ :each |
		| button |
		button := self newToggleButton
			label: each asString capitalized;
			help: 'Afficher le formulaire pour le niveau ' , each asString capitalized;
			yourself.
		button whenChangedDo: [ :isOn | self levelButton: each changedTo: isOn ].
		levelButtons at: each put: button ].
	formContainer := self newPresenter.
	formContainer layout: SpBoxLayout newVertical.
	inspectorContainer := self newPresenter.
	inspectorContainer layout: SpBoxLayout newVertical.
	bodyContainer := self newPresenter.
	menuContainer := self newPresenter.
	menuContainer layout: SpBoxLayout newVertical.
	"Objectif 2 : le contexte AXPLRequiredOnlyContext, combiné au niveau."
	requiredOnlyCheckBox := self newCheckBox
		label: 'Obligatoires seulement';
		help: 'Contexte : ne montrer que les champs obligatoires';
		whenChangedDo: [ self updateInterface ];
		yourself.
	dossierLabel := self newLabel
		label: self dossierText;
		displayColor: [ Color gray ];
		yourself.
	contextLabel := self newLabel
		label: '';
		displayColor: [ Color gray ];
		yourself.
	validationLabel := self newLabel label: ''; yourself.
	saveButton := self newButton
		label: 'Enregistrer';
		icon: (self iconNamed: #smallSave);
		action: [ self save ];
		yourself.
	actionBar := self newPresenter.
	actionBar layout: (SpBoxLayout newLeftToRight
		spacing: 8;
		add: validationLabel expand: true;
		add: (self newButton
			label: 'Réinitialiser';
			icon: (self iconNamed: #smallCancel);
			help: 'Repartir d''un dossier vide, sans les modifications Ψ';
			action: [ self resetInterface ];
			yourself) width: 130;
		add: saveButton width: 130;
		yourself).
	self showNeutralState.
	self refreshMenuBar
]

{ #category : 'initialization' }
AXPLFormApp >> initializeWindow: aWindowPresenter [
	super initializeWindow: aWindowPresenter.
	aWindowPresenter
		title: (targetObject
			ifNil: [ 'Framework {A,X,Ψ,L}' ]
			ifNotNil: [ :obj | obj class name , ' — AXΨL' ]);
		initialExtent: self windowExtent
]

{ #category : 'layout' }
AXPLFormApp >> windowExtent [
	"La taille de la maquette, sans jamais dépasser l'écran Pharo : sinon
	la barre Réinitialiser / Enregistrer passe sous le bord de l'écran.
	Le formulaire et le panneau de droite défilent."
	^ self class designExtent min: self maxWindowExtent
]

{ #category : 'layout' }
AXPLFormApp >> maxWindowExtent [
	^ self currentWorld
		ifNil: [ 1600 @ 950 ]
		ifNotNil: [ :world | world extent - (20 @ 40) ]
]

{ #category : 'layout' }
AXPLFormApp >> maxWindowHeight [
	^ self maxWindowExtent y
]

{ #category : 'level' }
AXPLFormApp >> levelButton: aLevel changedTo: isOn [
	"Un seul bouton enfoncé : enfoncer un niveau choisit ce niveau ;
	relâcher le niveau courant le ré-enfonce. Ce ré-enfoncement est
	différé (defer:) : demandé pendant la notification du même bouton, il
	était ignoré (le changement d'état ne se propage pas récursivement) —
	constaté par la CI."
	syncingLevelButtons == true ifTrue: [ ^ self ].
	isOn
		ifTrue: [ self selectLevel: aLevel ]
		ifFalse: [ aLevel = selectedLevel ifTrue: [ self defer: [ self syncLevelButtons ] ] ]
]

{ #category : 'accessing' }
AXPLFormApp >> levelButtons [
	"niveau → SpToggleButtonPresenter"
	^ levelButtons
]

{ #category : 'level' }
AXPLFormApp >> selectLevel: aLevelOrNil [
	"⑨ Choisit le niveau de l'utilisateur et redessine le formulaire
	(nil : retour à l'écran neutre)."
	selectedLevel := aLevelOrNil.
	self syncLevelButtons.
	self updateInterface
]

{ #category : 'level' }
AXPLFormApp >> selectedLevel [
	"Le niveau choisi, ou nil sur l'écran neutre."
	^ selectedLevel
]

{ #category : 'level' }
AXPLFormApp >> syncLevelButtons [
	syncingLevelButtons := true.
	[ levelButtons keysAndValuesDo: [ :level :button |
		button state: level = selectedLevel ] ]
		ensure: [ syncingLevelButtons := false ]
]

{ #category : 'accessing' }
AXPLFormApp >> displayedFieldCount [
	"Nombre de champs affichés par le formulaire (0 sur l'écran neutre)."
	^ formPresenter ifNil: [ 0 ] ifNotNil: [ :form | form fieldCount ]
]

{ #category : 'updating' }
AXPLFormApp >> currentContext [
	"Objectif 2 : le contexte affiché — le niveau choisi, combiné au
	contexte « obligatoires seulement » si la case est cochée (nil sur
	l'écran neutre)."
	| context |
	selectedLevel ifNil: [ ^ nil ].
	context := AXPLContext level: selectedLevel.
	requiredOnlyCheckBox state ifTrue: [ context := context & AXPLContext requiredOnly ].
	^ context
]

{ #category : 'initialization' }
AXPLFormApp >> resetInterface [
    "Repart d'un objet et d'un moteur Ψ neufs (les saisies ET les
    modifications Ψ sont oubliées) et revient à l'écran neutre de départ :
    aucun niveau choisi, aucun formulaire."
    "emptyCopy : aussi pour un dossier d'un domaine décrit en données
    (AXPLRecord), qui n'a pas de classe propre."
    self framework: framework emptyCopy.
    currentDossierName := nil.
    requiredOnlyCheckBox state: false.
    self selectLevel: nil
]

{ #category : 'updating' }
AXPLFormApp >> showNeutralState [
    formPresenter := nil.
    inspector := nil.
    selectedField := nil.
    formContainer layout: SpBoxLayout newVertical.
    inspectorContainer layout: SpBoxLayout newVertical.
    statusLabel label: (currentDossierName
        ifNil: [ self class neutralMessage ]
        ifNotNil: [ :name | 'Dossier « ' , name , ' » ouvert — choisissez un niveau.' ]).
    bodyContainer layout: (SpBoxLayout newTopToBottom
        add: statusLabel height: 24;
        yourself).
    dossierLabel label: self dossierText.
    contextLabel label: 'Choisissez Simple, Base ou Expert dans la barre d''outils.'.
    self refreshMenuBar
]

{ #category : 'updating' }
AXPLFormApp >> updateInterface [
    | context visibleDescs hidden |
    targetObject ifNil: [ ^ self ].
    selectedLevel ifNil: [ ^ self showNeutralState ].

    "① Filtrage adaptatif (A), par le contexte courant (objectif 2) :
    le niveau, éventuellement combiné à « obligatoires seulement »."
    context := self currentContext.
    visibleDescs := framework visibleFieldsIn: context.
    hidden := framework hiddenFieldsIn: context.

    "Les nouveaux widgets affichent les valeurs de l'objet : aucune saisie
    refusée en attente."
    pendingErrors := Dictionary new.
    statusLabel label: self formTitle.

    "⑦ Génération des widgets (L) par Spec-Form, par sections, avec sous
    chaque section les champs que le contexte masque et pourquoi ②."
    formPresenter := AXPLSpecFormPresenter
        on: framework
        context: context
        owner: self
        validationHandler: [ :desc :message | self validationOf: desc changedTo: message ].
    formPresenter whenFieldSelectedDo: [ :desc | self selectField: desc ].
    "Hauteur explicite : posé sans hauteur, le formulaire Spec-Form ne
    recevait que la hauteur d'UNE ligne — seul le premier champ (Nom) était
    visible (constaté dans une vraie image)."
    formContainer := self newPresenter.
    formContainer layout: (SpBoxLayout newVertical
        add: formPresenter height: formPresenter preferredHeight;
        yourself).

    "Le champ sélectionné reste le même s'il est encore affiché."
    selectedField := (visibleDescs includes: selectedField)
        ifTrue: [ selectedField ]
        ifFalse: [ visibleDescs ifEmpty: [ nil ] ifNotEmpty: [ :descs | descs first ] ].
    inspectorContainer := self newPresenter.
    self refreshInspector.

    bodyContainer layout: self formBodyLayout.
    self refreshValidation.
    dossierLabel label: self dossierText.
    contextLabel label: 'Contexte : ' , context label , ' · '
        , visibleDescs size printString , ' champ(s) affiché(s) · '
        , hidden size printString , ' masqué(s)'.
    self refreshMenuBar
]

{ #category : 'inspector' }
AXPLFormApp >> inspector [
	"Le panneau du champ sélectionné (nil s'il n'y en a pas)."
	^ inspector
]

{ #category : 'inspector' }
AXPLFormApp >> refreshInspector [
	selectedField ifNil: [
		inspector := nil.
		^ inspectorContainer layout: (SpBoxLayout newVertical
			add: (self newLabel label: 'Aucun champ affiché.') height: 24;
			yourself) ].
	inspector := self
		instantiate: AXPLFieldInspectorPresenter
		on: { selectedField. selectedLevel }.
	inspectorContainer layout: (SpBoxLayout newVertical
		add: inspector height: inspector preferredHeight;
		yourself)
]

{ #category : 'inspector' }
AXPLFormApp >> selectField: aDescription [
	"② Montre ce champ dans le panneau de droite."
	selectedField := aDescription.
	self refreshInspector
]

{ #category : 'inspector' }
AXPLFormApp >> selectedField [
	^ selectedField
]

{ #category : 'updating' }
AXPLFormApp >> formTitle [
    "Le titre vient du méta-modèle (label du container de
    descriptionForAXPL), sinon du nom de la classe : aucun domaine métier
    n'est supposé par le framework."
    | label |
    label := self metaContainer label.
    (label isNil or: [ label isEmpty ]) ifTrue: [ label := framework modelName ].
    ^ label
        , (currentDossierName ifNil: [ '' ] ifNotNil: [ :name | ' « ' , name , ' »' ])
        , ' — Niveau ' , selectedLevel asString capitalized
]

{ #category : 'updating' }
AXPLFormApp >> dossierText [
	^ currentDossierName
		ifNil: [ 'Nouveau dossier · non enregistré' ]
		ifNotNil: [ :name | 'Dossier « ' , name , ' »' ]
]

{ #category : 'updating' }
AXPLFormApp >> refreshValidation [
	"En bas de la fenêtre : l'état de la validation ; Enregistrer est
	grisé tant qu'une saisie refusée est affichée."
	validationLabel label: (self pendingErrors
		ifEmpty: [ '✓ Toutes les valeurs sont valides' ]
		ifNotEmpty: [ :errors |
			'⚠ ' , errors size printString , ' saisie(s) refusée(s) ('
				, (', ' join: errors keys asSortedCollection) , ') — corrigez pour enregistrer' ]).
	saveButton enabled: self pendingErrors isEmpty
]

{ #category : 'accessing' }
AXPLFormApp >> contextLabel [
	"Barre d'état : le contexte affiché et le nombre de champs."
	^ contextLabel
]

{ #category : 'accessing' }
AXPLFormApp >> saveButton [
	^ saveButton
]

{ #category : 'accessing' }
AXPLFormApp >> validationLabel [
	^ validationLabel
]

{ #category : 'updating' }
AXPLFormApp >> validationOf: aDescription changedTo: messageOrNil [
    "Appelé par le formulaire à chaque saisie. En haut, un message COURT :
    le message complet de SimpleRene, parfois long, élargissait tout le
    formulaire. Il reste dans l'infobulle du champ, sous le champ au niveau
    Simple, et dans le refus d'Enregistrer. Une saisie corrigée retire
    l'erreur."
    messageOrNil
        ifNil: [ self pendingErrors removeKey: aDescription label ifAbsent: [ ] ]
        ifNotNil: [ self pendingErrors at: aDescription label put: messageOrNil ].
    statusLabel label: (messageOrNil
        ifNil: [
            self pendingErrors
                ifEmpty: [ self formTitle ]
                ifNotEmpty: [ :errors | '⚠ ' , errors size printString , ' saisie(s) refusée(s)' ] ]
        ifNotNil: [ '⚠ ' , aDescription label , ' : saisie refusée — survolez le champ' ]).
    self refreshValidation
]

{ #category : 'dossiers' }
AXPLFormApp >> saveDossierAs: aName [
    "💾 Écrit le dossier courant et s'en souvient comme dossier ouvert."
    | file |
    file := framework saveTo: (self dossierFileNamed: aName).
    currentDossierName := file basenameWithoutExtension.
    dossierLabel label: self dossierText.
    ^ file
]

{ #category : 'dossiers' }
AXPLFormApp >> openDossier: aName [
    "💾 Remplace l'objet et le formulaire par ceux du dossier ; le niveau
    choisi est conservé et le formulaire redessiné."
    | loaded |
    loaded := AXPLFramework loadFrom: (self dossierFileNamed: aName).
    framework := loaded.
    targetObject := loaded targetObject.
    currentDossierName := aName trimBoth.
    self updateInterface
]

{ #category : 'testing' }
AXPLFormApp >> isPsiAvailable [
	"Ψ est réservé au niveau le plus privilégié."
	^ selectedLevel = AXPLFormBuilder mostPrivilegedLevel
]

{ #category : 'accessing' }
AXPLFormApp class >> menuBarHeight [
    "Barre de menus (25) et l'espacement qui la suit (10)."
    ^ 35
]

{ #category : 'accessing' }
AXPLFormApp class >> neutralMessage [
    ^ 'Choisissez un niveau pour afficher le formulaire.'
]

{ #category : 'accessing' }
AXPLFormApp >> actionBar [

	^ actionBar
]

{ #category : 'accessing' }
AXPLFormApp >> actionBar: anObject [

	actionBar := anObject
]

{ #category : 'accessing' }
AXPLFormApp >> bodyContainer [
    ^ bodyContainer
]

{ #category : 'accessing' }
AXPLFormApp >> formContainer [

	^ formContainer
]

{ #category : 'accessing' }
AXPLFormApp >> formContainer: anObject [

	formContainer := anObject
]

{ #category : 'initialization' }
AXPLFormApp >> initialize [
    super initialize.
    targetObject := nil.
]

{ #category : 'accessing' }
AXPLFormApp >> requiredOnlyCheckBox [
	^ requiredOnlyCheckBox
]

{ #category : 'accessing' }
AXPLFormApp >> formPresenter [
	"Le formulaire Spec-Form du niveau affiché (nil sur l'écran neutre)."
	^ formPresenter
]

{ #category : 'accessing' }
AXPLFormApp >> framework [
	^ framework
]

{ #category : 'accessing' }
AXPLFormApp >> framework: anAXPLFramework [
	"Affiche un formulaire déjà préparé (par exemple modifié par Ψ dans
	un script ou un scénario) au lieu d'en créer un neuf."
	framework := anAXPLFramework.
	targetObject := anAXPLFramework targetObject
]

{ #category : 'accessing' }
AXPLFormApp >> metaContainer [
	^ framework metaContainer
]

{ #category : 'accessing' }
AXPLFormApp >> psiEngine [
	^ framework psiEngine
]

{ #category : 'psi' }
AXPLFormApp >> runPsiCreateField [
    "⑥② Ψ crée un champ entièrement nouveau dans le metaContainer, adossé
    au dictionnaire #properties de targetObject plutôt qu'à une variable
    d'instance — avec son explication, facultative, dès la création."
    | types typeChoix label niveaux niveauChoix niveau typeClasses options explication |
    types := #( 'Texte' 'Nombre' 'Booléen' 'Date' 'Choix' ).
    typeChoix := UIManager default
        chooseFrom: types
        title: 'Ψ — Type du nouveau champ'.
    (typeChoix isNil or: [ typeChoix = 0 ]) ifTrue: [ ^ self ].

    label := UIManager default
        request: 'Ψ — Label du nouveau champ :'
        initialAnswer: ''.
    (label isNil or: [ label isEmpty ]) ifTrue: [ ^ self ].

    niveaux := AXPLFormBuilder levels collect: [ :each | each asString ].
    niveauChoix := UIManager default
        chooseFrom: niveaux
        title: 'Ψ — Niveau du nouveau champ "' , label , '"'.
    (niveauChoix isNil or: [ niveauChoix = 0 ]) ifTrue: [ ^ self ].
    niveau := (niveaux at: niveauChoix) asSymbol.

    typeChoix = 5 ifTrue: [
        | optionsText |
        optionsText := UIManager default
            request: 'Ψ — Options séparées par des virgules :'
            initialAnswer: ''.
        (optionsText isNil or: [ optionsText isEmpty ]) ifTrue: [ ^ self ].
        options := self parseOptions: optionsText ].

    "Facultative : laisser vide (ou fermer) crée le champ sans aide ;
    elle reste modifiable ensuite par Ψ → Modifier → l'explication."
    explication := UIManager default
        request: 'Ψ — Explication ② de "' , label , '" (aide affichée au survol, facultative) :'
        initialAnswer: ''.

    [ typeChoix = 5
        ifTrue: [
            self psiEngine
                createSelectionField: label
                options: options
                level: niveau
                explanation: explication ]
        ifFalse: [
            typeClasses := { SRStringDescription. SRNumberDescription. SRBooleanDescription. SRDateDescription }.
            self psiEngine
                createField: label
                type: (typeClasses at: typeChoix)
                level: niveau
                explanation: explication ] ]
        on: Error
        do: [ :err | ^ self inform: 'Ψ refusé : ' , err messageText ].

    self inform:
        'Ψ : champ "' , label , '" créé.'
        , String cr
        , 'Horodatage : ' , DateAndTime now printString.
    self updateInterface.
]

{ #category : 'psi' }
AXPLFormApp >> explanationTargets [
    "Choix proposés pour modifier une explication : un niveau précis, ou
    tous les niveaux à la fois."
    ^ (AXPLFormBuilder levels collect: [ :each | each asString ]) asArray
        , #( 'Tous les niveaux' )
]

{ #category : 'psi' }
AXPLFormApp >> currentExplanationOf: aLabel forTarget: anIndex [
    "Texte proposé dans le dialogue : l'explication actuelle du niveau
    choisi, ou celle du niveau du champ pour 'Tous les niveaux'."
    | desc levels |
    desc := self psiEngine readDescription: aLabel.
    desc ifNil: [ ^ '' ].
    levels := AXPLFormBuilder levels.
    ^ desc commentFor: (anIndex <= levels size
        ifTrue: [ levels at: anIndex ]
        ifFalse: [ desc level ])
]

{ #category : 'psi' }
AXPLFormApp >> applyExplanation: aText to: aLabel forTarget: anIndex [
    "Applique l'explication via le moteur Ψ (donc tracée) au niveau
    choisi dans explanationTargets."
    | levels |
    levels := AXPLFormBuilder levels.
    anIndex <= levels size
        ifTrue: [ self psiEngine updateExplanation: aLabel forLevel: (levels at: anIndex) with: aText ]
        ifFalse: [ self psiEngine updateExplanation: aLabel with: aText ]
]

{ #category : 'psi' }
AXPLFormApp >> runPsiEditExplanation: aLabel [
    "⑤② Ψ modifie l'explication d'un champ, pour un niveau ou pour tous."
    | cibles cible texte |
    cibles := self explanationTargets.
    cible := UIManager default
        chooseFrom: cibles
        title: 'Ψ — Explication de "' , aLabel , '" pour quel niveau ?'.
    (cible isNil or: [ cible = 0 ]) ifTrue: [ ^ self ].
    texte := UIManager default
        request: 'Ψ — Explication ② de "' , aLabel , '" (' , (cibles at: cible) , ') :'
        initialAnswer: (self currentExplanationOf: aLabel forTarget: cible).
    texte ifNil: [ ^ self ].
    [ self applyExplanation: texte to: aLabel forTarget: cible ]
        on: Error
        do: [ :err | ^ self inform: 'Ψ refusé : ' , err messageText ].
    self inform:
        'Ψ : explication de "' , aLabel , '" mise à jour (' , (cibles at: cible) , ').'
        , String cr
        , 'Horodatage : ' , DateAndTime now printString.
    self updateInterface.
]

{ #category : 'psi' }
AXPLFormApp >> runPsiChangeLevel: aLabel [
    "⑨ Ψ change le niveau qui voit ce champ (avec confirmation)."
    | niveauChoix niveaux nouveauNiveau |
    niveaux := AXPLFormBuilder levels collect: [ :each | each asString ].
    niveauChoix := UIManager default
        chooseFrom: niveaux
        title: 'Ψ — Nouveau niveau pour "' , aLabel , '"'.
    (niveauChoix isNil or: [ niveauChoix = 0 ]) ifTrue: [ ^ self ].
    nouveauNiveau := (niveaux at: niveauChoix) asSymbol.
    (UIManager default confirm:
        'Changer le niveau de "' , aLabel , '" en #' , nouveauNiveau , ' ?')
        ifFalse: [ ^ self ].
    self psiEngine setLevel: nouveauNiveau ofDescription: aLabel.
    self inform:
        'Ψ appliqué : "' , aLabel
        , '" → niveau #' , nouveauNiveau
        , String cr
        , 'Horodatage : ' , DateAndTime now printString.
    self updateInterface
]

{ #category : 'psi' }
AXPLFormApp >> runPsiEditField: aLabel [
    "④⑨⑤ Ψ change le niveau, renomme ou réexplique un champ existant."
    | choix |
    choix := UIManager default
        chooseFrom: #( 'Changer le niveau' 'Modifier le label' 'Modifier l''explication' )
        title: 'Ψ — Que voulez-vous modifier sur "' , aLabel , '" ?'.
    choix = 1 ifTrue: [ ^ self runPsiChangeLevel: aLabel ].
    choix = 2 ifTrue: [ ^ self runPsiRelabel: aLabel ].
    choix = 3 ifTrue: [ ^ self runPsiEditExplanation: aLabel ].
]

{ #category : 'psi' }
AXPLFormApp >> runPsiRelabel: aLabel [
    "④ Ψ renomme un champ (avec confirmation)."
    | nouveauLabel |
    nouveauLabel := UIManager default
        request: 'Nouveau label pour "' , aLabel , '" :'
        initialAnswer: aLabel.
    (nouveauLabel isNil or: [ nouveauLabel isEmpty ]) ifTrue: [ ^ self ].
    (UIManager default confirm:
        'Renommer "' , aLabel , '" en "' , nouveauLabel , '" ?')
        ifFalse: [ ^ self ].
    [ self psiEngine relabelDescription: aLabel to: nouveauLabel ]
        on: Error
        do: [ :err | ^ self inform: 'Ψ refusé : ' , err messageText ].
    self inform:
        'Ψ : "' , aLabel , '" → "' , nouveauLabel , '".'
        , String cr
        , 'Horodatage : ' , DateAndTime now printString.
    self updateInterface
]

{ #category : 'psi' }
AXPLFormApp >> runPsiMenu [
    "Point d'entrée du bouton Ψ : créer, modifier ou supprimer un champ,
    ou annuler la dernière modification Ψ."
    | action |
    action := UIManager default
        chooseFrom: #( 'Créer un champ' 'Modifier un champ existant' 'Supprimer un champ' 'Annuler la dernière modification Ψ' )
        title: 'Ψ — Que voulez-vous faire ?'.
    action = 1 ifTrue: [ ^ self runPsiCreateField ].
    action = 2 ifTrue: [ ^ self runPsiSelectFieldThenDo: [ :label | self runPsiEditField: label ] ].
    action = 3 ifTrue: [ ^ self runPsiSelectFieldThenDo: [ :label | self runPsiRemoveField: label ] ].
    action = 4 ifTrue: [ ^ self runPsiUndo ].
]

{ #category : 'psi' }
AXPLFormApp >> runPsiUndo [
    "↶ Montre la modification Ψ qui va être défaite, puis l'annule."
    | change |
    self psiEngine canUndo ifFalse: [
        ^ self inform: 'Aucune modification Ψ à annuler.' ].
    (UIManager default confirm:
        'Annuler la dernière modification Ψ ?' , String cr
        , '« ' , self psiEngine lastUndoableChange , ' »')
        ifFalse: [ ^ self ].
    change := self undoLastPsiChange.
    self inform:
        'Ψ annulé : ' , change
        , String cr
        , 'Horodatage : ' , DateAndTime now printString.
]

{ #category : 'psi' }
AXPLFormApp >> undoLastPsiChange [
    "Annule la dernière intercession Ψ et redessine le formulaire au
    niveau courant. Renvoie le texte de la modification annulée."
    | change |
    change := self psiEngine undoLast.
    self updateInterface.
    ^ change
]

{ #category : 'psi' }
AXPLFormApp >> runPsiRemoveField: aLabel [
    "⑥ Ψ retire un champ entier du metaContainer."
    (UIManager default confirm: 'Supprimer le champ "' , aLabel , '" ?')
        ifFalse: [ ^ self ].
    self psiEngine removeField: aLabel.
    self inform:
        'Ψ : champ "' , aLabel , '" supprimé.'
        , String cr
        , 'Horodatage : ' , DateAndTime now printString.
    self updateInterface.
]

{ #category : 'psi' }
AXPLFormApp >> runPsiSelectFieldThenDo: aBlock [
    "Demande à l'utilisateur de choisir un champ existant, puis exécute
    aBlock avec son label. Ne fait rien si l'utilisateur annule."
    | currentLabels index |
    currentLabels := self metaContainer children collect: [ :d | d label ].
    index := UIManager default
        chooseFrom: currentLabels
        title: 'Ψ — Choisir le champ'.
    (index notNil and: [ index > 0 ])
        ifTrue: [ aBlock value: (currentLabels at: index) ].
]

{ #category : 'updating' }
AXPLFormApp >> save [
    "Valide chaque champ du metaContainer (règles réelles de SimpleRene :
    beRequired, bePositive, conditions personnalisées...) avant de confirmer
    l'enregistrement. Les valeurs sont déjà sur targetObject au fil de la
    saisie (cf. AXPLSpecVisitor) ; si toutes sont valides, le dossier
    (valeurs + modifications Ψ) est écrit dans un fichier STON."
    | invalides |
    self pendingErrors ifNotEmpty: [ :errors |
        ^ self inform:
            'Impossible d''enregistrer : ces champs affichent une saisie refusée'
            , ' (l''objet garde l''ancienne valeur) :'
            , String cr
            , (errors associations
                inject: ''
                into: [ :acc :each | acc , '- ' , each key , ' : ' , each value asString , String cr ]) ].
    invalides := self invalidFields.
    invalides isEmpty
        ifTrue: [ self runSaveDossier ]
        ifFalse: [
            self inform:
                'Impossible d''enregistrer, champs invalides :'
                , String cr
                , ((invalides collect: [ :d | '- ' , d label ]) inject: '' into: [ :acc :line | acc , line , String cr ]) ].
]

{ #category : 'updating' }
AXPLFormApp >> showHiddenFieldsExplanation: aCollectionOfDescriptions [
    "② Explique en un seul écran pourquoi chaque champ masqué ne s'affiche
    pas au niveau courant, au lieu d'un bouton par champ."
    self inform: (self hiddenFieldsExplanationText: aCollectionOfDescriptions)
]

{ #category : 'updating' }
AXPLFormApp >> hiddenFieldsExplanationText: aCollectionOfDescriptions [
    "Pour chaque champ masqué : le niveau qui le débloque (la vraie raison
    du masquage), puis ce qu'il signifie à ce niveau-là. Avant, seule la
    signification au niveau courant était donnée — elle ne disait pas
    pourquoi le champ était caché ni comment le voir."
    "Objectif 2 : la raison vient du contexte qui masque le champ (niveau
    insuffisant, ou champ facultatif en « obligatoires seulement »)."
    | context |
    context := self currentContext.
    ^ aCollectionOfDescriptions
        inject: 'Champs masqués — ' , context label , ' :' , String cr
        into: [ :acc :d |
            | required expl |
            required := AXPLFormBuilder requiredLevelFor: d.
            expl := d commentFor: required.
            acc , '- ' , d label , ' — ' , (context reasonForHiding: d)
                , (expl isEmpty ifTrue: [ '' ] ifFalse: [ ' : ' , expl ])
                , String cr ]
]

{ #category : 'updating' }
AXPLFormApp >> invalidFields [
    "Les champs dont la valeur actuelle ne respecte pas les règles de
    SimpleRene (beRequired, bePositive, conditions personnalisées)."
    ^ self metaContainer children
        reject: [ :d | d isSatisfiedBy: (d read: targetObject) ]
]

{ #category : 'psi' }
AXPLFormApp >> parseOptions: aString [
    "'A, B ,AB' → #('A' 'B' 'AB') : options d'un champ Choix créé par Ψ."
    ^ (((aString substrings: ',') collect: [ :each | each trimBoth ])
        reject: [ :each | each isEmpty ]) asArray
]

{ #category : 'accessing' }
AXPLFormApp >> showTrace [
    "Affiche le log Ψ horodaté et l'exporte aussi vers un fichier texte,
    pour garder une trace consultable en dehors de l'image Pharo."
    | log text path |
    log := self psiEngine traceLog.
    log isEmpty
        ifTrue: [ ^ self inform: 'Aucune intercession enregistrée.' ].
    text := log inject: '' into: [ :acc :each |
        acc , each key printString , ' — ' , each value , String cr ].
    path := FileLocator workingDirectory / ('axpl-trace-' , (DateAndTime now printString copyReplaceAll: ':' with: '-') , '.txt').
    path writeStreamDo: [ :stream | stream nextPutAll: text ].
    self inform: text , String cr , 'Exportée vers : ' , path fullName.
]

{ #category : 'accessing' }
AXPLFormApp >> statusLabel [

	^ statusLabel
]

{ #category : 'accessing' }
AXPLFormApp >> statusLabel: anObject [

	statusLabel := anObject
]

{ #category : 'accessing' }
AXPLFormApp >> targetObject [
	^ targetObject
]

{ #category : 'accessing' }
AXPLFormApp >> targetObject: anObject [
    targetObject := anObject.
    framework := AXPLFramework for: anObject.
]

{ #category : 'accessing' }
AXPLFormApp >> pendingErrors [
    "Champs dont l'écran montre une saisie refusée : label -> message de
    SimpleRene. L'objet garde alors son ancienne valeur ; tant que ce
    dictionnaire n'est pas vide, Enregistrer refuse."
    ^ pendingErrors ifNil: [ pendingErrors := Dictionary new ]
]

{ #category : 'dossiers' }
AXPLFormApp >> dossiersDirectory [
    "💾 Où sont rangés les dossiers ; modifiable (tests : système de
    fichiers en mémoire)."
    ^ dossiersDirectory ifNil: [ FileLocator imageDirectory asFileReference / 'axpl-dossiers' ]
]

{ #category : 'dossiers' }
AXPLFormApp >> dossiersDirectory: aFileReference [
    dossiersDirectory := aFileReference asFileReference
]

{ #category : 'dossiers' }
AXPLFormApp >> currentDossierName [
    ^ currentDossierName
]

{ #category : 'dossiers' }
AXPLFormApp >> dossierNames [
    "Noms des dossiers enregistrés, triés."
    self dossiersDirectory exists ifFalse: [ ^ #() ].
    ^ ((self dossiersDirectory files select: [ :f | f extension = 'ston' ])
        collect: [ :f | f basenameWithoutExtension ]) asSortedCollection asArray
]

{ #category : 'dossiers' }
AXPLFormApp >> dossierFileNamed: aName [
    "Un nom simple, jamais un chemin : le dossier reste dans dossiersDirectory."
    | name |
    name := aName trimBoth.
    (name isEmpty or: [ name includesAny: '/\:' ]) ifTrue: [
        Error signal: 'Nom de dossier invalide : « ' , aName , ' » (pas de / \ : ni nom vide).' ].
    ^ self dossiersDirectory / (name , '.ston')
]

{ #category : 'dossiers' }
AXPLFormApp >> runSaveDossier [
    | name file |
    name := UIManager default
        request: 'Enregistrer le dossier sous le nom :'
        initialAnswer: (currentDossierName ifNil: [ targetObject class name asString ]).
    (name isNil or: [ name trimBoth isEmpty ]) ifTrue: [ ^ self ].
    ((self dossierNames includes: name trimBoth) and: [ name trimBoth ~= currentDossierName ])
        ifTrue: [
            (UIManager default confirm: 'Le dossier « ' , name trimBoth , ' » existe déjà. Le remplacer ?')
                ifFalse: [ ^ self ] ].
    file := [ self saveDossierAs: name ]
        on: Error
        do: [ :err | ^ self inform: 'Enregistrement impossible : ' , err messageText ].
    self inform: 'Enregistré : toutes les valeurs sont valides.' , String cr , file fullName
]

{ #category : 'dossiers' }
AXPLFormApp >> runOpenDossier [
    | names index |
    names := self dossierNames.
    names ifEmpty: [
        ^ self inform: 'Aucun dossier enregistré dans :' , String cr , self dossiersDirectory fullName ].
    index := UIManager default chooseFrom: names title: 'Ouvrir un dossier'.
    (index isNil or: [ index = 0 ]) ifTrue: [ ^ self ].
    [ self openDossier: (names at: index) ]
        on: Error
        do: [ :err | ^ self inform: 'Ouverture impossible : ' , err messageText ].
    self inform: 'Dossier « ' , (names at: index) , ' » ouvert.'
]

{ #category : 'commands' }
AXPLFormApp class >> buildCommandsGroupWith: anAXPLFormApp forRoot: rootCommandGroup [
	"Objectif 3 (S. Ducasse) : « créer des commandes avec les descriptions
	et créer des menus avec les commandes (Spec fait déjà cela) ». Les
	commandes sont des CmCommand (Commander2) ; Spec en fait la barre de
	menus. Le groupe Champs est généré depuis les descriptions affichées."
	rootCommandGroup register: (self buildMenuBarGroupWith: anAXPLFormApp)
]

{ #category : 'commands' }
AXPLFormApp class >> buildFieldsGroupWith: anAXPLFormApp [
	"Un sous-menu par champ affiché, rempli par les commandes que
	AXPLFieldCommand génère pour sa description."
	| group |
	group := (CmCommandGroup named: 'Champs') asSpecGroup.
	group description: 'Commandes générées depuis les descriptions des champs affichés.'.
	anAXPLFormApp displayedFields do: [ :description |
		| fieldGroup |
		fieldGroup := (CmCommandGroup named: description label) asSpecGroup.
		(AXPLFieldCommand commandsFor: description) do: [ :command |
			fieldGroup register: command asSpecCommand ].
		group register: fieldGroup ].
	^ group
]

{ #category : 'commands' }
AXPLFormApp class >> buildMenuBarGroupWith: anAXPLFormApp [
	"beDisplayedAsGroup : sinon Spec affiche ce groupe comme UN menu
	« Menu » contenant Dossier, Champs et Ψ (constaté par la CI)."
	^ (CmCommandGroup named: 'Menu') asSpecGroup
		beDisplayedAsGroup;
		register: ((CmCommandGroup named: 'Dossier') asSpecGroup
			register: AXPLOpenDossierCommand forSpec;
			register: AXPLSaveCommand forSpec;
			register: AXPLResetCommand forSpec;
			yourself);
		register: (self buildFieldsGroupWith: anAXPLFormApp);
		register: ((CmCommandGroup named: 'Ψ') asSpecGroup
			register: AXPLPsiCreateFieldCommand forSpec;
			register: AXPLPsiUndoCommand forSpec;
			register: AXPLTraceCommand forSpec;
			yourself);
		yourself
]

{ #category : 'commands' }
AXPLFormApp >> displayedFields [
	"Les descriptions des champs affichés dans le contexte courant."
	framework ifNil: [ ^ #() ].
	^ self currentContext
		ifNil: [ #() ]
		ifNotNil: [ :context | framework visibleFieldsIn: context ]
]

{ #category : 'accessing' }
AXPLFormApp >> menuBar [
	"La barre de menus (SpMenuBarPresenter), construite depuis les commandes."
	^ menuBar
]

{ #category : 'commands' }
AXPLFormApp >> refreshMenuBar [
	"Les menus suivent le formulaire : ils sont reconstruits depuis les
	commandes à chaque changement (niveau, contexte, Ψ)."
	menuBar := (self rootCommandsGroup / 'Menu') asMenuBarPresenter.
	menuContainer layout: (SpBoxLayout newVertical
		add: menuBar;
		yourself)
]
