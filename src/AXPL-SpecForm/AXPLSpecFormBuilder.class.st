"
Constructeur de formulaire Spec-Form (pharo-spec/Spec-Form, E. Lorenzano)
adapté à AXΨL. Spec-Form fabrique un widget par description SimpleRene
(visitStringDescription:, visitNumberDescription:…) ; AXΨL change la
façon de les ranger et ajoute ce qui lui est propre :
- les champs sont rangés par SECTIONS (Identité, Suivi…), une carte par
  section, sur 3 colonnes, l'étiquette AU-DESSUS du champ ;
- sous chaque section, les champs masqués et la raison donnée par le
  contexte (objectif 2) ;
- ② l'aide de chaque champ est l'explication du NIVEAU courant
  (commentFor:), en infobulle ; au niveau le plus simple elle est aussi
  écrite sous le champ ;
- les champs obligatoires sont marqués d'une étoile ;
- deux types que Spec-Form n'affiche pas encore : Date (il n'a pas de
  visitDateDescription:, le champ disparaissait) et mot de passe (affiché
  en clair, comme un texte ordinaire) ;
- un texte nil ne fait pas planter le champ texte ;
- le champ à choix utilise newDropList : le newDropDown de Spec-Form
  (SpDropDownPresenter) n'a pas d'adaptateur Morphic dans Pharo 13
  (« No binding for DropDownAdapter found » à l'ouverture de la fenêtre).
Chaque saisie est validée par SimpleRene avant d'être écrite (write:description:) :
une valeur refusée n'est pas écrite, l'infobulle du champ affiche ⚠ et le
message, et le presenter prévient l'application.
Cliquer sur l'étiquette d'un champ, ou entrer dans le champ, le
sélectionne : la fenêtre montre alors son explication aux trois niveaux.
Toutes les hauteurs sont explicites (preferredHeight) : posé sans hauteur
dans une boîte Spec, un formulaire ne recevait que la hauteur d'une ligne.
"
Class {
	#name : 'AXPLSpecFormBuilder',
	#superclass : 'SFGridPresenterBuilder',
	#instVars : [
		'level',
		'widgets',
		'labels',
		'helps',
		'currentRow',
		'showsHelp',
		'preferredHeight',
		'sectionHeaders'
	],
	#category : 'AXPL-SpecForm',
	#package : 'AXPL-SpecForm'
}

{ #category : 'layout' }
AXPLSpecFormBuilder class >> columns [
	"Champs par ligne."
	^ 3
]

{ #category : 'layout' }
AXPLSpecFormBuilder class >> headerHeight [
	^ 24
]

{ #category : 'layout' }
AXPLSpecFormBuilder class >> helpHeight [
	^ 18
]

{ #category : 'layout' }
AXPLSpecFormBuilder class >> helpMaxSize [
	"Au-delà, l'aide écrite sous le champ est coupée (…) ; le texte entier
	reste dans l'infobulle et dans le panneau d'explication."
	^ 42
]

{ #category : 'layout' }
AXPLSpecFormBuilder class >> labelHeight [
	^ 18
]

{ #category : 'layout' }
AXPLSpecFormBuilder class >> noteHeight [
	^ 20
]

{ #category : 'layout' }
AXPLSpecFormBuilder class >> rowSpacing [
	^ 10
]

{ #category : 'layout' }
AXPLSpecFormBuilder class >> sectionSpacing [
	^ 22
]

{ #category : 'layout' }
AXPLSpecFormBuilder class >> widgetHeight [
	^ 26
]

{ #category : 'private' }
AXPLSpecFormBuilder >> appendWidget: aWidget description: aDescription [
	"Une cellule : l'étiquette au-dessus du champ, puis (au niveau le plus
	simple) l'aide écrite. L'étiquette est un vrai presenter (et non la
	String que Spec-Form met dans sa grille) : c'est elle qui porte
	l'infobulle ② (ou ⚠) — au survol du champ de saisie, Morphic ne
	l'affichait pas (constaté dans une vraie image). SpDatePresenter
	(composite) n'a pas d'infobulle : help: y lève doesNotUnderstand
	(vérifié par la CI)."
	| label cell |
	label := presenter newLabel label: (self labelTextFor: aDescription).
	self labels at: aDescription put: label.
	self widgets at: aDescription put: aWidget.
	self markDescription: aDescription with: nil.
	self watchSelectionOf: aDescription label: label widget: aWidget.
	cell := SpBoxLayout newTopToBottom
		spacing: 4;
		add: label height: self class labelHeight;
		add: aWidget height: self class widgetHeight;
		yourself.
	self showsHelp ifTrue: [
		| help |
		help := presenter newLabel
			label: (self helpTextFor: aDescription);
			displayColor: [ Color gray ];
			yourself.
		self helps at: aDescription put: help.
		cell add: help height: self class helpHeight ].
	currentRow add: cell
]

{ #category : 'layout' }
AXPLSpecFormBuilder >> cellHeight [
	^ self class labelHeight + 4 + self class widgetHeight
		+ (self showsHelp ifTrue: [ 4 + self class helpHeight ] ifFalse: [ 0 ])
]

{ #category : 'accessing' }
AXPLSpecFormBuilder >> fieldCount [
	"Nombre de champs dessinés."
	^ self widgets size
]

{ #category : 'layout' }
AXPLSpecFormBuilder >> headerFor: aSection [
	"Titre de la section en gras, puis son nombre de champs."
	| header |
	header := presenter newLabel
		label: aSection title;
		displayBold: [ true ];
		yourself.
	self sectionHeaders add: header.
	^ SpBoxLayout newLeftToRight
		spacing: 10;
		add: header expand: false;
		add: (presenter newLabel
			label: aSection countText;
			displayColor: [ Color gray ];
			yourself);
		yourself
]

{ #category : 'layout' }
AXPLSpecFormBuilder >> heightOf: aSection [
	| items |
	items := 1 + aSection rows size + aSection hiddenNotes size.
	^ self class headerHeight
		+ (aSection rows size * self cellHeight)
		+ (aSection hiddenNotes size * self class noteHeight)
		+ ((items - 1) * self class rowSpacing)
]

{ #category : 'accessing' }
AXPLSpecFormBuilder >> helpFor: aLabel [
	"L'aide écrite sous le champ de ce label (au niveau le plus simple), ou nil."
	^ self helps keys
		detect: [ :each | each label = aLabel ]
		ifFound: [ :description | self helps at: description ]
		ifNone: [ nil ]
]

{ #category : 'private' }
AXPLSpecFormBuilder >> helpTextFor: aDescription [
	^ (aDescription commentFor: level) truncateWithElipsisTo: self class helpMaxSize
]

{ #category : 'accessing' }
AXPLSpecFormBuilder >> helps [
	"description → aide écrite sous le champ (SpLabelPresenter)"
	^ helps ifNil: [ helps := IdentityDictionary new ]
]

{ #category : 'accessing' }
AXPLSpecFormBuilder >> labelFor: aLabel [
	"Le label (presenter) du champ de ce label, ou nil."
	^ self labels keys
		detect: [ :each | each label = aLabel ]
		ifFound: [ :description | self labels at: description ]
		ifNone: [ nil ]
]

{ #category : 'private' }
AXPLSpecFormBuilder >> labelTextFor: aDescription [
	^ aDescription isRequired
		ifTrue: [ aDescription label , ' *' ]
		ifFalse: [ aDescription label ]
]

{ #category : 'accessing' }
AXPLSpecFormBuilder >> labels [
	"description → label (SpLabelPresenter)"
	^ labels ifNil: [ labels := IdentityDictionary new ]
]

{ #category : 'layout' }
AXPLSpecFormBuilder >> layoutFor: aSection [
	"Une section : son titre, ses champs par lignes de 3, puis ses champs
	masqués avec leur raison."
	| box |
	box := SpBoxLayout newTopToBottom
		spacing: self class rowSpacing;
		add: (self headerFor: aSection) height: self class headerHeight;
		yourself.
	aSection rows do: [ :rowFields |
		box add: (self rowLayoutFor: rowFields) height: self cellHeight ].
	aSection hiddenNotes do: [ :note |
		box
			add: (presenter newLabel
				label: '⊘ ' , note;
				displayColor: [ Color gray ];
				yourself)
			height: self class noteHeight ].
	^ box
]

{ #category : 'accessing' }
AXPLSpecFormBuilder >> level [
	^ level
]

{ #category : 'accessing' }
AXPLSpecFormBuilder >> level: aLevel [
	level := aLevel
]

{ #category : 'private' }
AXPLSpecFormBuilder >> mark: aWidget for: aDescription with: aMessageOrNil [
	"② L'infobulle donne l'explication du niveau ; tant qu'une saisie est
	refusée, elle donne le message de SimpleRene."
	(aWidget respondsTo: #help:) ifFalse: [ ^ self ].
	aWidget help: (aMessageOrNil
		ifNil: [ aDescription commentFor: level ]
		ifNotNil: [ '⚠ ' , aMessageOrNil asString ])
]

{ #category : 'private' }
AXPLSpecFormBuilder >> markDescription: aDescription with: aMessageOrNil [
	"L'explication (ou le refus) sur le label ET sur le champ de saisie ;
	l'aide écrite sous le champ devient le message de refus."
	(self labels at: aDescription ifAbsent: [ nil ]) ifNotNil: [ :label |
		self mark: label for: aDescription with: aMessageOrNil ].
	(self widgets at: aDescription ifAbsent: [ nil ]) ifNotNil: [ :widget |
		self mark: widget for: aDescription with: aMessageOrNil ].
	(self helps at: aDescription ifAbsent: [ nil ]) ifNotNil: [ :help |
		help label: (aMessageOrNil
			ifNil: [ self helpTextFor: aDescription ]
			ifNotNil: [ ('⚠ ' , aMessageOrNil asString) truncateWithElipsisTo: self class helpMaxSize ]) ]
]

{ #category : 'accessing' }
AXPLSpecFormBuilder >> preferredHeight [
	"Hauteur dont le formulaire a besoin pour montrer toutes ses sections."
	^ preferredHeight ifNil: [ 0 ]
]

{ #category : 'layout' }
AXPLSpecFormBuilder >> rowLayoutFor: someDescriptions [
	"Une ligne de 3 cellules de même largeur ; les cases vides gardent
	les colonnes alignées d'une section à l'autre."
	currentRow := SpBoxLayout newLeftToRight
		beHomogeneous;
		spacing: 16;
		yourself.
	someDescriptions do: [ :each | each acceptSimpleReneVisitor: self ].
	someDescriptions size + 1 to: self class columns do: [ :i |
		currentRow add: presenter newLabel ].
	^ currentRow
]

{ #category : 'accessing' }
AXPLSpecFormBuilder >> sectionHeaders [
	"Les titres de section dessinés (SpLabelPresenter), dans l'ordre."
	^ sectionHeaders ifNil: [ sectionHeaders := OrderedCollection new ]
]

{ #category : 'accessing' }
AXPLSpecFormBuilder >> showsHelp [
	"Au niveau le plus simple, l'aide est écrite sous chaque champ ; aux
	autres niveaux elle reste en infobulle et dans le panneau d'explication."
	^ showsHelp ifNil: [ showsHelp := level = AXPLFormBuilder levels first ]
]

{ #category : 'private' }
AXPLSpecFormBuilder >> textRowFor: aDescription password: isPassword [
	| textInput |
	textInput := self newTextInput.
	isPassword ifTrue: [ textInput bePassword ].
	textInput
		text: ((self read: aDescription) ifNil: [ '' ] ifNotNil: [ :value | value asString ]);
		editable: aDescription isReadOnly not;
		whenTextChangedDo: [ :aString | self write: aString description: aDescription ].
	self appendWidget: textInput description: aDescription
]

{ #category : 'visiting' }
AXPLSpecFormBuilder >> visitBooleanDescription: aDescription [
	"Comme Spec-Form, mais une valeur nil est une case décochée."
	| checkbox |
	checkbox := self newCheckBox
		label: 'Oui';
		state: (self read: aDescription) == true;
		enabled: aDescription isReadOnly not;
		whenChangedDo: [ :aValue | self write: aValue description: aDescription ];
		yourself.
	self appendWidget: checkbox description: aDescription
]

{ #category : 'visiting' }
AXPLSpecFormBuilder >> visitContainer: aContainer [
	"Spec-Form range les champs dans une seule grille label | widget ;
	AXΨL les range par sections (AXPLSpecFormPresenter >> sections), une
	carte sous l'autre, chacune avec une hauteur explicite."
	| root |
	root := SpBoxLayout newTopToBottom
		spacing: self class sectionSpacing;
		yourself.
	preferredHeight := 0.
	presenter sections do: [ :section |
		| height |
		height := self heightOf: section.
		root add: (self layoutFor: section) height: height.
		preferredHeight := preferredHeight + height + self class sectionSpacing ].
	preferredHeight := preferredHeight - self class sectionSpacing max: 0.
	presenter layout: root
]

{ #category : 'visiting' }
AXPLSpecFormBuilder >> visitDateDescription: aDescription [
	| input |
	input := self instantiate: SpDatePresenter.
	input date: ((self read: aDescription) ifNil: [ Date today ]).
	input whenDateChanged: [ :aDate | self write: aDate description: aDescription ].
	self appendWidget: input description: aDescription
]

{ #category : 'visiting' }
AXPLSpecFormBuilder >> visitPasswordDescription: aDescription [
	self textRowFor: aDescription password: true
]

{ #category : 'visiting' }
AXPLSpecFormBuilder >> visitSingleOptionDescription: aDescription [
	"newDropList du trait SpTPresenterBuilder passe par #application, que
	ce constructeur n'a pas : on le demande au presenter du formulaire."
	| dropList |
	dropList := self presenter newDropList.
	dropList
		startWithoutSelection;
		items: aDescription options;
		display: [ :each |
			each
				ifNil: [ '' ]
				ifNotNil: [ aDescription reference toString: each ] ].
	(self read: aDescription) ifNotNil: [ :value | dropList selectItem: value ].
	dropList
		enabled: aDescription isReadOnly not;
		whenSelectedItemChangedDo: [ :each | self write: each description: aDescription ].
	self appendWidget: dropList description: aDescription
]

{ #category : 'visiting' }
AXPLSpecFormBuilder >> visitStringDescription: aDescription [
	self textRowFor: aDescription password: false
]

{ #category : 'private' }
AXPLSpecFormBuilder >> watchSelectionOf: aDescription label: aLabel widget: aWidget [
	"Cliquer sur l'étiquette, ou entrer dans le champ, sélectionne le champ."
	aLabel eventHandler whenMouseDownDo: [ :event |
		presenter notifyFieldSelected: aDescription ].
	(aWidget isKindOf: SpDatePresenter) ifFalse: [
		aWidget eventHandler whenFocusReceivedDo: [
			presenter notifyFieldSelected: aDescription ] ]
]

{ #category : 'accessing' }
AXPLSpecFormBuilder >> widgetFor: aLabel [
	^ self widgets keys
		detect: [ :each | each label = aLabel ]
		ifFound: [ :description | self widgets at: description ]
		ifNone: [ nil ]
]

{ #category : 'accessing' }
AXPLSpecFormBuilder >> widgets [
	"description → widget de saisie"
	^ widgets ifNil: [ widgets := IdentityDictionary new ]
]

{ #category : 'private' }
AXPLSpecFormBuilder >> write: anObject description: aDescription [
	"Validée avant d'être écrite (règles de SimpleRene : requis, type,
	conditions) ; une valeur refusée n'est pas écrite."
	| message |
	message := aDescription validationMessageFor: anObject.
	message ifNil: [ super write: anObject description: aDescription ].
	self markDescription: aDescription with: message.
	presenter notifyValidationOf: aDescription message: message.
	^ message
]
