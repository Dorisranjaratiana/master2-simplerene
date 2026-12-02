"
Les messages de validation de SimpleRene, dans la langue de l'utilisateur.

SimpleRene écrit ses messages en anglais (« No positive number was
entered », « Input is required but no input given »…). AXΨL ne modifie
pas SimpleRene : il traduit le message au moment de le montrer
(SRDescription >> validationMessageFor:, utilisé par la fenêtre Pharo, le
formulaire Spec-Form et le serveur web).

- Un message connu est traduit, y compris ceux qui contiennent une valeur
  (« Input must be between 1 and 10 » → « La valeur doit être comprise
  entre 1 et 10. ») ;
- un message que l'application a écrit elle-même (requiredErrorMessage:,
  addCondition:labelled:…) n'est pas touché : il est déjà dans sa langue.

	AXPLMessages translate: 'No positive number was entered'.   ""Un nombre positif (ou zéro) est attendu.""
	AXPLMessages language: #en.     ""messages de SimpleRene tels quels""
	AXPLMessages at: 'Mon message' put: 'Ma traduction'.   ""compléter la table""
	AXPLMessages reset.
"
Class {
	#name : 'AXPLMessages',
	#superclass : 'Object',
	#classVars : [
		'Extra',
		'Language'
	],
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'configuring' }
AXPLMessages class >> at: anEnglishMessage put: aTranslation [
	"Ajoute (ou remplace) une traduction exacte."
	self extra at: anEnglishMessage put: aTranslation
]

{ #category : 'private' }
AXPLMessages class >> extra [
	^ Extra ifNil: [ Extra := Dictionary new ]
]

{ #category : 'translations' }
AXPLMessages class >> french [
	"Les messages par défaut de SimpleRene (SRDescription, SRNumberDescription)."
	^ Dictionary new
		at: 'Input is required but no input given' put: 'Ce champ est obligatoire.';
		at: 'Invalid input given' put: 'Cette valeur n''a pas le bon type pour ce champ.';
		at: 'Input is conflicting with concurrent modification' put: 'Ce champ a été modifié ailleurs en même temps.';
		at: 'No integer was entered' put: 'Un nombre entier est attendu.';
		at: 'No negative number was entered' put: 'Un nombre négatif est attendu.';
		at: 'No positive number was entered' put: 'Un nombre positif (ou zéro) est attendu.';
		yourself
]

{ #category : 'translations' }
AXPLMessages class >> frenchPatterns [
	"Messages de SimpleRene qui contiennent une valeur (SRMagnitudeDescription
	>> rangeErrorMessage) : début anglais -> modèle français, {1} et {2}
	étant les bornes. « equeal » est la faute d'orthographe de SimpleRene."
	^ {
		'Input must be between ' -> 'La valeur doit être comprise entre {1} et {2}.'.
		'Input must be above or equeal to ' -> 'La valeur doit être supérieure ou égale à {1}.'.
		'Input must be above or equal to ' -> 'La valeur doit être supérieure ou égale à {1}.'.
		'Input must be below or equal to ' -> 'La valeur doit être inférieure ou égale à {1}.' }
]

{ #category : 'configuring' }
AXPLMessages class >> language [
	"#fr par défaut ; #en garde les messages de SimpleRene."
	^ Language ifNil: [ #fr ]
]

{ #category : 'configuring' }
AXPLMessages class >> language: aSymbol [
	Language := aSymbol
]

{ #category : 'configuring' }
AXPLMessages class >> reset [
	"Retour au français, sans traductions ajoutées."
	Language := nil.
	Extra := nil
]

{ #category : 'translating' }
AXPLMessages class >> textOf: aValidationError [
	"Le texte à montrer pour une erreur de validation de SimpleRene.
	SimpleRene (SRVisitor >> visit:) regroupe les erreurs dans un
	SRMultipleErrors dont le messageText n'est que le label du champ
	(« Âge ») : les vraies raisons sont dans sa collection. Constaté par la
	CI : jusque-là, la fenêtre et le web montraient « Âge » comme raison."
	| inner |
	inner := (aValidationError respondsTo: #collection)
		ifTrue: [ aValidationError collection ifNil: [ #() ] ]
		ifFalse: [ #() ].
	inner isEmpty ifTrue: [ ^ self translate: aValidationError messageText ].
	^ ' ' join: (inner collect: [ :each | self textOf: each ])
]

{ #category : 'translating' }
AXPLMessages class >> translate: aMessage [
	"Le message dans la langue choisie ; tel quel s'il est inconnu."
	| message |
	aMessage ifNil: [ ^ nil ].
	message := aMessage asString.
	self extra at: message ifPresent: [ :translation | ^ translation ].
	self language = #fr ifFalse: [ ^ message ].
	self french at: message ifPresent: [ :translation | ^ translation ].
	self frenchPatterns do: [ :each |
		(message beginsWith: each key) ifTrue: [
			| rest index low high |
			rest := message allButFirst: each key size.
			index := rest indexOfSubCollection: ' and '.
			index = 0
				ifTrue: [ low := rest. high := '' ]
				ifFalse: [ low := rest first: index - 1. high := rest allButFirst: index + 4 ].
			^ each value format: { low trimBoth. high trimBoth } ] ].
	^ message
]
