"
M04 — un champ « Date et heure » : la valeur est un texte ISO 8601
AAAA-MM-JJTHH:MM (celui de <input type=datetime-local>), comparable et
lisible tel quel dans un fichier STON. Sous-classe de SRStringDescription :
la fenêtre Pharo l'affiche comme un texte.
"
Class {
	#name : 'AXPLDateTimeDescription',
	#superclass : 'SRStringDescription',
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'testing' }
AXPLDateTimeDescription class >> isValidText: aString [
	"AAAA-MM-JJTHH:MM, une vraie date et une vraie heure."
	| date hour minute |
	(aString isString and: [ aString size = 16 and: [ (aString at: 11) = $T and: [ (aString at: 14) = $: ] ] ]) ifFalse: [ ^ false ].
	date := AXPLDomain dateFrom: (aString first: 10).
	date ifNil: [ ^ false ].
	((aString copyFrom: 12 to: 13) allSatisfy: [ :c | c isDigit ]) ifFalse: [ ^ false ].
	((aString copyFrom: 15 to: 16) allSatisfy: [ :c | c isDigit ]) ifFalse: [ ^ false ].
	hour := (aString copyFrom: 12 to: 13) asNumber.
	minute := (aString copyFrom: 15 to: 16) asNumber.
	^ hour < 24 and: [ minute < 60 ]
]

{ #category : 'visiting' }
AXPLDateTimeDescription >> acceptAXPLVisitor: aVisitor [
	^ aVisitor visitDateTimeDescription: self
]

{ #category : 'validating' }
AXPLDateTimeDescription >> validationMessageFor: aValue [
	((aValue isNil or: [ aValue isString and: [ aValue isEmpty ] ]) and: [ self isRequired ]) ifTrue: [
		^ 'Ce champ est obligatoire.' ].
	(aValue isNil or: [ aValue isString and: [ aValue isEmpty ] ]) ifTrue: [ ^ nil ].
	(self class isValidText: aValue) ifFalse: [ ^ 'Une date et une heure sont attendues (JJ/MM/AAAA HH:MM).' ].
	^ super validationMessageFor: aValue
]
