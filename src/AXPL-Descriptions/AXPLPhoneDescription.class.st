"
Un champ « Téléphone » : des chiffres, avec si l'on veut un + au début
(indicatif : +261 34 12 345 67), des espaces, tirets, points ou
parenthèses ; de 6 à 15 chiffres (la longueur maximale d'un numéro
international, norme E.164). Le numéro est gardé tel qu'il a été tapé.

Sous-classe de SRStringDescription : la fenêtre Pharo l'affiche comme un
texte, avec la même vérification.
"
Class {
	#name : 'AXPLPhoneDescription',
	#superclass : 'SRStringDescription',
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'testing' }
AXPLPhoneDescription class >> isValidNumber: aString [
	| digits |
	aString isString ifFalse: [ ^ false ].
	(aString allSatisfy: [ :char | (char between: $0 and: $9) or: [ ' +-.()' includes: char ] ]) ifFalse: [ ^ false ].
	((aString occurrencesOf: $+) > 1 or: [ (aString indexOf: $+) > 1 ]) ifTrue: [ ^ false ].
	digits := (aString select: [ :char | char between: $0 and: $9 ]) size.
	^ digits between: 6 and: 15
]

{ #category : 'visiting' }
AXPLPhoneDescription >> acceptAXPLVisitor: aVisitor [
	^ aVisitor visitPhoneDescription: self
]

{ #category : 'validating' }
AXPLPhoneDescription >> validationMessageFor: aValue [
	(super validationMessageFor: aValue) ifNotNil: [ :message | ^ message ].
	(aValue isString and: [ aValue notEmpty and: [ (self class isValidNumber: aValue) not ] ]) ifTrue: [
		^ 'Numéro de téléphone invalide : de 6 à 15 chiffres, avec + au début si besoin (par exemple +261 34 12 345 67).' ].
	^ nil
]
