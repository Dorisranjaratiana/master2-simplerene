"
Formulaire AXΨL dessiné par Spec-Form : un SFContainerPresenter de
Spec-Form (pharo-spec/Spec-Form, E. Lorenzano), alimenté par AXΨL. C'est
lui qui dessine le formulaire de la fenêtre AXPLFormApp.
- ① il ne reçoit que les champs visibles au niveau demandé
  (AXPLFramework >> visibleFieldsAt:), y compris ceux créés par Ψ ;
- les champs sont rangés par sections (sections, AXPLFormSection) ; créé
  sur un contexte (on:context:…), chaque section dit aussi quels champs
  ce contexte masque, et pourquoi (objectif 2) ;
- ② chaque champ montre l'explication de ce niveau (AXPLSpecFormBuilder) ;
- cliquer sur l'étiquette d'un champ (ou entrer dans le champ) le
  sélectionne : whenFieldSelectedDo: prévient la fenêtre ;
- la saisie passe par un memento SimpleRene direct (SRStraightMemento) :
  chaque valeur est validée par les règles de SimpleRene puis écrite tout
  de suite dans l'objet ; une valeur refusée n'est pas écrite, le champ
  l'indique (⚠ dans son infobulle) et validationHandler est prévenu
  (comme AXPLVisitor >> commit:for:).

	((AXPLFramework for: ClientHopital new) specFormPresenterAt: #base) open.
"
Class {
	#name : 'AXPLSpecFormPresenter',
	#superclass : 'SFContainerPresenter',
	#instVars : [
		'level',
		'validationHandler',
		'builder',
		'allFields',
		'hiddenFields',
		'selectionHandler'
	],
	#category : 'AXPL-SpecForm',
	#package : 'AXPL-SpecForm'
}

{ #category : 'private' }
AXPLSpecFormPresenter class >> defaultPresenterBuilder [
	^ AXPLSpecFormBuilder
]

{ #category : 'instance creation' }
AXPLSpecFormPresenter class >> on: anAXPLFramework level: aLevel [
	^ self on: anAXPLFramework level: aLevel owner: nil validationHandler: nil
]

{ #category : 'instance creation' }
AXPLSpecFormPresenter class >> on: anAXPLFramework level: aLevel owner: aPresenterOrNil validationHandler: aBlockOrNil [
	"aBlockOrNil : [ :description :messageOrNil | ... ], appelé après chaque
	saisie (message de SimpleRene si elle est refusée, nil sinon)."
	^ self
		on: anAXPLFramework
		level: aLevel
		fields: (anAXPLFramework visibleFieldsAt: aLevel)
		owner: aPresenterOrNil
		validationHandler: aBlockOrNil
]

{ #category : 'instance creation' }
AXPLSpecFormPresenter class >> on: anAXPLFramework level: aLevel fields: aCollectionOfDescriptions owner: aPresenterOrNil validationHandler: aBlockOrNil [
	"aCollectionOfDescriptions : les champs à montrer (choisis par un
	contexte, cf. AXPLFramework >> visibleFieldsIn:) ; aLevel : le niveau
	dont on montre les explications ②."
	^ self
		on: anAXPLFramework
		level: aLevel
		fields: aCollectionOfDescriptions
		hidden: #()
		owner: aPresenterOrNil
		validationHandler: aBlockOrNil
]

{ #category : 'instance creation' }
AXPLSpecFormPresenter class >> on: anAXPLFramework context: anAXPLContext owner: aPresenterOrNil validationHandler: aBlockOrNil [
	"Objectif 2 : les champs montrés par ce contexte, et sous chaque
	section, ceux qu'il masque avec sa raison (reasonForHiding:)."
	| hidden |
	hidden := (anAXPLFramework hiddenFieldsIn: anAXPLContext) collect: [ :each |
		each -> (anAXPLContext reasonForHiding: each) ].
	^ self
		on: anAXPLFramework
		level: (anAXPLContext explanationLevel ifNil: [ AXPLFormBuilder levels first ])
		fields: (anAXPLFramework visibleFieldsIn: anAXPLContext)
		hidden: hidden
		owner: aPresenterOrNil
		validationHandler: aBlockOrNil
]

{ #category : 'instance creation' }
AXPLSpecFormPresenter class >> on: anAXPLFramework level: aLevel fields: aCollectionOfDescriptions hidden: aCollectionOfAssociations owner: aPresenterOrNil validationHandler: aBlockOrNil [
	"aCollectionOfAssociations : description masquée -> raison."
	| container memento form |
	container := SRPriorityContainer new.
	container label: anAXPLFramework metaContainer label.
	container initialExtent: 520 @ 640.
	aCollectionOfDescriptions do: [ :each | container add: each ].
	memento := SRStraightMemento
		model: anAXPLFramework targetObject
		description: container.
	form := self basicNew.
	aPresenterOrNil ifNotNil: [ form owner: aPresenterOrNil ].
	^ form
		setLevel: aLevel validationHandler: aBlockOrNil;
		setAllFields: anAXPLFramework metaContainer children hidden: aCollectionOfAssociations;
		initializeMemento: memento description: container parent: nil;
		yourself
]

{ #category : 'building' }
AXPLSpecFormPresenter >> build [
	builder := self presenterBuilderClass new
		presenter: self;
		level: level;
		yourself.
	builder visit: self description
]

{ #category : 'accessing' }
AXPLSpecFormPresenter >> level [
	^ level
]

{ #category : 'private' }
AXPLSpecFormPresenter >> notifyValidationOf: aDescription message: aMessageOrNil [
	validationHandler ifNotNil: [ :handler |
		handler value: aDescription value: aMessageOrNil ]
]

{ #category : 'actions' }
AXPLSpecFormPresenter >> save [
	"Vérifie tout le formulaire avec les règles de SimpleRene (les valeurs
	sont déjà dans l'objet). Renvoie nil, ou le message d'erreur."
	[ self memento validate ]
		on: SRValidationError
		do: [ :error | ^ error messageText ].
	^ nil
]

{ #category : 'private' }
AXPLSpecFormPresenter >> setLevel: aLevel validationHandler: aBlockOrNil [
	level := aLevel.
	validationHandler := aBlockOrNil
]

{ #category : 'accessing' }
AXPLSpecFormPresenter >> labelFor: aLabel [
	"Le label (avec son infobulle ②) du champ de ce label, ou nil."
	^ builder labelFor: aLabel
]

{ #category : 'accessing' }
AXPLSpecFormPresenter >> widgetFor: aLabel [
	"Le widget de saisie du champ de ce label (nil s'il n'est pas affiché)."
	^ builder widgetFor: aLabel
]

{ #category : 'accessing' }
AXPLSpecFormPresenter >> fieldCount [
	"Nombre de champs affichés."
	^ builder fieldCount
]

{ #category : 'accessing' }
AXPLSpecFormPresenter >> helpFor: aLabel [
	"L'aide écrite sous le champ (niveau le plus simple seulement), ou nil."
	^ builder helpFor: aLabel
]

{ #category : 'private' }
AXPLSpecFormPresenter >> notifyFieldSelected: aDescription [
	selectionHandler ifNotNil: [ :handler | handler value: aDescription ]
]

{ #category : 'accessing' }
AXPLSpecFormPresenter >> preferredHeight [
	"Hauteur nécessaire pour montrer toutes les sections."
	^ builder preferredHeight
]

{ #category : 'accessing' }
AXPLSpecFormPresenter >> sectionTitles [
	"Titres des sections dessinées, dans l'ordre."
	^ builder sectionHeaders collect: [ :each | each label ]
]

{ #category : 'accessing' }
AXPLSpecFormPresenter >> sections [
	"Les sections du formulaire, dans l'ordre où leur premier champ
	apparaît dans le méta-modèle. Un champ sans section (créé par Ψ, par
	exemple) va dans « Autres champs » ; si aucun champ n'en a, une seule
	section « Champs »."
	| defaultTitle sections titleOf |
	defaultTitle := (allFields anySatisfy: [ :each | each section notNil ])
		ifTrue: [ 'Autres champs' ]
		ifFalse: [ 'Champs' ].
	titleOf := [ :description | description section ifNil: [ defaultTitle ] ].
	sections := OrderedDictionary new.
	allFields do: [ :each |
		sections at: (titleOf value: each) ifAbsentPut: [ AXPLFormSection titled: (titleOf value: each) ] ].
	self description children do: [ :each |
		(sections at: (titleOf value: each) ifAbsentPut: [ AXPLFormSection titled: (titleOf value: each) ])
			addField: each ].
	hiddenFields do: [ :each |
		(sections at: (titleOf value: each key) ifAbsentPut: [ AXPLFormSection titled: (titleOf value: each key) ])
			addHidden: each key reason: each value ].
	^ sections values reject: [ :each | each isEmpty ]
]

{ #category : 'private' }
AXPLSpecFormPresenter >> setAllFields: aCollectionOfDescriptions hidden: aCollectionOfAssociations [
	allFields := aCollectionOfDescriptions.
	hiddenFields := aCollectionOfAssociations
]

{ #category : 'events' }
AXPLSpecFormPresenter >> whenFieldSelectedDo: aBlock [
	"aBlock : [ :description | ... ], quand l'utilisateur clique sur
	l'étiquette d'un champ ou entre dans le champ."
	selectionHandler := aBlock
]

{ #category : 'accessing' }
AXPLSpecFormPresenter >> widgets [
	"Les widgets de saisie, un par champ affiché."
	^ builder widgets values
]
