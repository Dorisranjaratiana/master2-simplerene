"
Le format d'une numérotation automatique (n° de facture, de devis…) :

	FAC-{AAAA}-{0000}    →  FAC-2026-0007
	DEV{AA}{MM}-{N}      →  DEV2612-7

- {AAAA} l'année, {AA} ses deux derniers chiffres, {MM} le mois, {JJ} le jour ;
- {0000} le compteur, sur autant de chiffres qu'il y a de zéros ; {N} sans zéros.

Le compteur repart à 1 dès que la partie datée change (chaque année pour
{AAAA}, chaque mois avec {MM}…) : il est rangé sous la « clé » du numéro,
le format où seules les dates sont remplacées (keyFor:).
"
Class {
	#name : 'AXPLNumbering',
	#superclass : 'Object',
	#instVars : [
		'format'
	],
	#category : 'AXPL-Core',
	#package : 'AXPL-Core'
}

{ #category : 'instance creation' }
AXPLNumbering class >> format: aString [
	^ self new setFormat: aString
]

{ #category : 'accessing' }
AXPLNumbering >> format [
	^ format
]

{ #category : 'numbering' }
AXPLNumbering >> keyFor: aDate [
	"Le format, dates remplacées, compteur laissé tel quel : deux numéros
	de même clé se suivent ; une nouvelle année donne une nouvelle clé."
	^ self replaceDatesIn: format with: aDate
]

{ #category : 'numbering' }
AXPLNumbering >> number: anInteger on: aDate [
	"Le numéro rendu : FAC-{AAAA}-{0000} -> FAC-2026-0007."
	| text |
	text := self replaceDatesIn: format with: aDate.
	text := text copyReplaceAll: '{N}' with: anInteger printString.
	^ self zeroCounterIn: text do: [ :width | anInteger printPaddedWith: $0 to: width ]
]

{ #category : 'private' }
AXPLNumbering >> zeroCounterIn: aString do: aBlock [
	"Remplace chaque {0…0} par aBlock value: nombre de zéros."
	| in out |
	in := ReadStream on: aString.
	out := WriteStream on: String new.
	[ in atEnd ] whileFalse: [
		| char |
		char := in next.
		(char = ${ and: [ in atEnd not and: [ in peek = $0 ] ])
			ifTrue: [
				| zeros |
				zeros := 0.
				[ in atEnd not and: [ in peek = $0 ] ] whileTrue: [ in next. zeros := zeros + 1 ].
				(in atEnd not and: [ in peek = $} ])
					ifTrue: [ in next. out nextPutAll: (aBlock value: zeros) ]
					ifFalse: [ out nextPut: ${; nextPutAll: (String new: zeros withAll: $0) ] ]
			ifFalse: [ out nextPut: char ] ].
	^ out contents
]

{ #category : 'private' }
AXPLNumbering >> replaceDatesIn: aString with: aDate [
	^ ((((aString
		copyReplaceAll: '{AAAA}' with: aDate year printString)
		copyReplaceAll: '{AA}' with: (aDate year \\ 100 printPaddedWith: $0 to: 2))
		copyReplaceAll: '{MM}' with: (aDate monthIndex printPaddedWith: $0 to: 2))
		copyReplaceAll: '{JJ}' with: (aDate dayOfMonth printPaddedWith: $0 to: 2))
]

{ #category : 'private' }
AXPLNumbering >> setFormat: aString [
	format := (aString ifNil: [ '' ]) asString trimBoth.
	format isEmpty ifTrue: [ Error signal: 'Le format de numérotation est vide.' ].
	format size > 40 ifTrue: [ Error signal: 'Le format de numérotation est trop long (40 caractères au plus).' ].
	((format includesSubstring: '{N}') or: [ (self zeroCounterIn: format do: [ :width | '' ]) ~= format ]) ifFalse: [
		Error signal: 'Le format « ' , format , ' » doit contenir le compteur : {0000} ou {N}.' ]
]
