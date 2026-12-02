"
Panneau de droite de la fenêtre AXΨL : ce que le méta-modèle dit du
champ sélectionné.
- ses caractéristiques : obligatoire ou non, type, niveau qui le
  débloque, déclaré ou créé par Ψ ;
- ② « Pourquoi ce champ ? » : son explication aux TROIS niveaux, celui
  de l'utilisateur mis en avant ;
- ses commandes (objectif 3) : les mêmes AXPLFieldCommand que le menu
  Champs, en boutons ; celles de Ψ sont grisées hors du niveau Expert ;
- l'historique Ψ : la dernière modification du modèle, qu'on peut annuler.

Le modèle est { description. niveau } ; le propriétaire est la fenêtre
AXPLFormApp (contexte des commandes).
"
Class {
	#name : 'AXPLFieldInspectorPresenter',
	#superclass : 'SpPresenter',
	#instVars : [
		'field',
		'level',
		'titleLabel',
		'badgesLabel',
		'explanationRows',
		'commandButtons',
		'historyLabel',
		'undoButton'
	],
	#category : 'AXPL-UI',
	#package : 'AXPL-UI'
}

{ #category : 'accessing' }
AXPLFieldInspectorPresenter class >> explanationHeight [
	^ 52
]

{ #category : 'accessing' }
AXPLFieldInspectorPresenter class >> typeNameOf: aDescription [
	"Le type du champ, dit simplement."
	| names |
	names := {
		SRPasswordDescription -> 'Mot de passe'.
		SRStringDescription -> 'Texte'.
		SRNumberDescription -> 'Nombre'.
		SRBooleanDescription -> 'Oui / Non'.
		SRDateDescription -> 'Date'.
		SRSingleOptionDescription -> 'Liste' }.
	names do: [ :each |
		(aDescription isKindOf: each key) ifTrue: [ ^ each value ] ].
	^ aDescription class name asString
]

{ #category : 'accessing' }
AXPLFieldInspectorPresenter >> app [
	"La fenêtre AXPLFormApp : contexte des commandes."
	^ self owner
]

{ #category : 'accessing' }
AXPLFieldInspectorPresenter >> badgesText [
	^ ' · ' join: {
		field isRequired ifTrue: [ 'Obligatoire' ] ifFalse: [ 'Facultatif' ].
		self class typeNameOf: field.
		'dès le niveau ' , (AXPLFormBuilder requiredLevelFor: field) asString capitalized.
		self isPsiCreated ifTrue: [ 'créé par Ψ' ] ifFalse: [ 'déclaré' ] }
]

{ #category : 'accessing' }
AXPLFieldInspectorPresenter >> commandButtons [
	^ commandButtons
]

{ #category : 'accessing' }
AXPLFieldInspectorPresenter >> commands [
	"Les commandes du champ, générées depuis sa description (objectif 3)."
	^ (AXPLFieldCommand commandsFor: field) do: [ :each | each context: self app ]
]

{ #category : 'layout' }
AXPLFieldInspectorPresenter >> defaultLayout [
	| box |
	box := SpBoxLayout newTopToBottom
		borderWidth: 12;
		spacing: 6;
		add: (self overline: 'Champ sélectionné') height: 18;
		add: titleLabel height: 22;
		add: badgesLabel height: 18;
		add: (self overline: 'Pourquoi ce champ ?') height: 26;
		yourself.
	explanationRows do: [ :each |
		box
			add: each key height: 18;
			add: each value height: self class explanationHeight ].
	box add: (self overline: 'Commandes du champ') height: 26.
	commandButtons do: [ :each | box add: each height: 28 ].
	box
		add: (self overline: 'Historique Ψ') height: 26;
		add: historyLabel height: 18;
		add: undoButton height: 28.
	^ box
]

{ #category : 'accessing' }
AXPLFieldInspectorPresenter >> explanationRows [
	"Une paire (niveau -> texte) par niveau, du plus simple au plus expert."
	^ explanationRows
]

{ #category : 'accessing' }
AXPLFieldInspectorPresenter >> explanationTextFor: aLevel [
	| text |
	text := field commentFor: aLevel.
	^ text isEmpty
		ifTrue: [ 'Pas d''explication pour ce niveau.' ]
		ifFalse: [ text ]
]

{ #category : 'accessing' }
AXPLFieldInspectorPresenter >> field [
	^ field
]

{ #category : 'accessing' }
AXPLFieldInspectorPresenter >> historyLabel [
	^ historyLabel
]

{ #category : 'accessing' }
AXPLFieldInspectorPresenter >> historyText [
	| engine |
	engine := self app ifNotNil: [ :app | app psiEngine ].
	^ (engine notNil and: [ engine canUndo ])
		ifTrue: [ 'Dernière : ' , engine lastUndoableChange ]
		ifFalse: [ 'Aucune modification du modèle.' ]
]

{ #category : 'initialization' }
AXPLFieldInspectorPresenter >> initializePresenters [
	titleLabel := self newLabel
		label: field label;
		displayBold: [ true ];
		yourself.
	badgesLabel := self newLabel
		label: self badgesText;
		displayColor: [ Color gray ];
		yourself.
	explanationRows := AXPLFormBuilder levels collect: [ :each |
		| isCurrent |
		isCurrent := each = level.
		(self newLabel
			label: each asString capitalized , (isCurrent ifTrue: [ ' — votre niveau' ] ifFalse: [ '' ]);
			displayBold: [ isCurrent ];
			displayColor: [ isCurrent ifTrue: [ Color blue muchDarker ] ifFalse: [ Color gray ] ];
			yourself)
		-> (self newText
			text: (self explanationTextFor: each);
			beNotEditable;
			beWrapWord;
			yourself) ].
	commandButtons := self commands collect: [ :each |
		self newButton
			label: each name;
			help: each description;
			enabled: each canBeExecuted;
			action: [ each execute ];
			yourself ].
	historyLabel := self newLabel
		label: self historyText;
		displayColor: [ Color gray ];
		yourself.
	undoButton := self newButton
		label: 'Annuler la dernière';
		help: 'Ψ : annuler la dernière modification du modèle';
		enabled: (self app notNil and: [ self app psiEngine canUndo and: [ self app isPsiAvailable ] ]);
		action: [ self app runPsiUndo ];
		yourself
]

{ #category : 'testing' }
AXPLFieldInspectorPresenter >> isPsiCreated [
	^ field axplExplanation notNil and: [ field axplExplanation isPsiCreated ]
]

{ #category : 'accessing' }
AXPLFieldInspectorPresenter >> level [
	^ level
]

{ #category : 'layout' }
AXPLFieldInspectorPresenter >> overline: aString [
	^ self newLabel
		label: aString asUppercase;
		displayColor: [ Color gray ];
		displayBold: [ true ];
		yourself
]

{ #category : 'initialization' }
AXPLFieldInspectorPresenter >> setModelBeforeInitialization: aPair [
	"aPair : { description. niveau de l'utilisateur }"
	field := aPair first.
	level := aPair second
]

{ #category : 'layout' }
AXPLFieldInspectorPresenter >> preferredHeight [
	"Hauteur nécessaire (mêmes hauteurs que defaultLayout) : la fenêtre la
	donne explicitement, le panneau défile s'il ne tient pas."
	| count |
	count := 4 + (2 * explanationRows size) + 1 + commandButtons size + 3.
	^ 24 + 18 + 22 + 18 + 26
		+ (explanationRows size * (18 + self class explanationHeight))
		+ 26 + (commandButtons size * 28)
		+ 26 + 18 + 28
		+ ((count - 1) * 6)
]

{ #category : 'accessing' }
AXPLFieldInspectorPresenter >> titleLabel [
	^ titleLabel
]

{ #category : 'accessing' }
AXPLFieldInspectorPresenter >> undoButton [
	^ undoButton
]
