"
Un champ « Courriel » : une adresse comme nom@domaine.mg. La vérification
est volontairement simple et sans expression régulière : une seule @, une
partie locale, un nom de domaine fait de lettres, chiffres et tirets, avec
au moins un point. Elle refuse les fautes de frappe courantes (espace,
@ oubliée, domaine sans point) sans prétendre savoir si l'adresse existe.

Sous-classe de SRStringDescription : la fenêtre Pharo l'affiche comme un
texte, avec la même vérification.
"
Class {
	#name : 'AXPLEmailDescription',
	#superclass : 'SRStringDescription',
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'testing' }
AXPLEmailDescription class >> isValidAddress: aString [
	| at local domain labels |
	aString isString ifFalse: [ ^ false ].
	(aString size between: 3 and: 254) ifFalse: [ ^ false ].
	(aString anySatisfy: [ :char | char isSeparator or: [ '<>()[]\,;:"' includes: char ] ]) ifTrue: [ ^ false ].
	(aString occurrencesOf: $@) = 1 ifFalse: [ ^ false ].
	at := aString indexOf: $@.
	at > 1 ifFalse: [ ^ false ].
	local := aString first: at - 1.
	domain := aString allButFirst: at.
	local size > 64 ifTrue: [ ^ false ].
	(local first = $. or: [ local last = $. or: [ local includesSubstring: '..' ] ]) ifTrue: [ ^ false ].
	((domain includes: $.) and: [ domain first ~= $. and: [ domain last ~= $. and: [ (domain includesSubstring: '..') not ] ] ])
		ifFalse: [ ^ false ].
	labels := domain substrings: '.'.
	^ (labels allSatisfy: [ :label |
		label notEmpty and: [
		label first ~= $- and: [
		label last ~= $- and: [
		label allSatisfy: [ :char | char isLetter or: [ (char between: $0 and: $9) or: [ char = $- ] ] ] ] ] ] ])
		and: [ labels last size >= 2 ]
]

{ #category : 'visiting' }
AXPLEmailDescription >> acceptAXPLVisitor: aVisitor [
	^ aVisitor visitEmailDescription: self
]

{ #category : 'validating' }
AXPLEmailDescription >> validationMessageFor: aValue [
	(super validationMessageFor: aValue) ifNotNil: [ :message | ^ message ].
	(aValue isString and: [ aValue notEmpty and: [ (self class isValidAddress: aValue) not ] ]) ifTrue: [
		^ 'Adresse de courriel invalide (par exemple : nom@domaine.mg).' ].
	^ nil
]
