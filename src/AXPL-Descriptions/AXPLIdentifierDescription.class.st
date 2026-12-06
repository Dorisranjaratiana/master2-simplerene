"
Un champ « Identifiant » : un numéro métier au format fixe, décrit par un
masque. Dans le masque, 0 est un chiffre, A une lettre, * une lettre ou un
chiffre ; l'espace, le tiret, la barre et le point sont recopiés tels
quels. Par exemple :
	NIF    0000000000                (10 chiffres)
	STAT   00000 00 0000 0 00000     (17 chiffres)
	CIN    000 000 000 000           (12 chiffres)

On peut taper l'identifiant avec ou sans séparateurs : normalize: le remet
au format du masque (12345671234512345 -> 12345 67 1234 5 12345). C'est
la forme mise en forme qui est enregistrée ; une saisie qui n'entre pas
dans le masque est refusée en rappelant le format.

Le masque est une donnée, pas une expression régulière : il ne peut que
décrire, jamais exécuter (règles déclaratives du cahier des charges).
"
Class {
	#name : 'AXPLIdentifierDescription',
	#superclass : 'SRStringDescription',
	#instVars : [
		'mask'
	],
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'testing' }
AXPLIdentifierDescription class >> isValidMask: aString [
	"1 à 40 caractères : des cases (0, A, *) et des séparateurs, au moins une case."
	^ aString isString
		and: [ (aString size between: 1 and: 40)
		and: [ (aString allSatisfy: [ :char |
				(self slotCharacters includes: char) or: [ self separatorCharacters includes: char ] ])
		and: [ aString anySatisfy: [ :char | self slotCharacters includes: char ] ] ] ]
]

{ #category : 'accessing' }
AXPLIdentifierDescription class >> separatorCharacters [
	^ ' -/.'
]

{ #category : 'testing' }
AXPLIdentifierDescription class >> slot: aMaskCharacter accepts: aCharacter [
	aMaskCharacter = $0 ifTrue: [ ^ aCharacter between: $0 and: $9 ].
	aMaskCharacter = $A ifTrue: [ ^ aCharacter between: $A and: $Z ].
	^ (aCharacter between: $0 and: $9) or: [ aCharacter between: $A and: $Z ]
]

{ #category : 'accessing' }
AXPLIdentifierDescription class >> slotCharacters [
	^ '0A*'
]

{ #category : 'visiting' }
AXPLIdentifierDescription >> acceptAXPLVisitor: aVisitor [
	^ aVisitor visitIdentifierDescription: self
]

{ #category : 'accessing' }
AXPLIdentifierDescription >> formatHint [
	"Ce que le masque demande, en mots : « 17 chiffres »."
	| slots |
	slots := self slots.
	(slots allSatisfy: [ :char | char = $0 ]) ifTrue: [ ^ slots size printString , ' chiffres' ].
	(slots allSatisfy: [ :char | char = $A ]) ifTrue: [ ^ slots size printString , ' lettres' ].
	^ slots size printString , ' lettres ou chiffres'
]

{ #category : 'accessing' }
AXPLIdentifierDescription >> mask [
	^ mask ifNil: [ '' ]
]

{ #category : 'accessing' }
AXPLIdentifierDescription >> mask: aString [
	mask := aString
]

{ #category : 'converting' }
AXPLIdentifierDescription >> normalize: aString [
	"La saisie mise au format du masque (lettres en majuscules,
	séparateurs remis à leur place), ou nil si elle n'y entre pas."
	| characters slots stream index |
	aString isString ifFalse: [ ^ nil ].
	characters := aString asUppercase select: [ :char |
		(char between: $0 and: $9) or: [ char between: $A and: $Z ] ].
	slots := self slots.
	characters size = slots size ifFalse: [ ^ nil ].
	stream := WriteStream on: String new.
	index := 0.
	self mask do: [ :each |
		(self class slotCharacters includes: each)
			ifTrue: [
				index := index + 1.
				(self class slot: each accepts: (characters at: index)) ifFalse: [ ^ nil ].
				stream nextPut: (characters at: index) ]
			ifFalse: [ stream nextPut: each ] ].
	^ stream contents
]

{ #category : 'private' }
AXPLIdentifierDescription >> slots [
	^ self mask select: [ :char | self class slotCharacters includes: char ]
]

{ #category : 'validating' }
AXPLIdentifierDescription >> validationMessageFor: aValue [
	(super validationMessageFor: aValue) ifNotNil: [ :message | ^ message ].
	(aValue isString and: [ aValue notEmpty and: [ (self normalize: aValue) ~= aValue ] ]) ifTrue: [
		^ 'Format attendu : ' , self mask , ' (' , self formatHint , ').' ].
	^ nil
]
