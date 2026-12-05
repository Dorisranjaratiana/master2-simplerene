"
L'en-tête imprimé d'un domaine (aperçu A4), en deux blocs placés
chacun à gauche ou à droite de la feuille : le logo, et les informations
(le nom de l'organisation, puis une ligne par information : NIF, STAT,
téléphone, adresse, courriel…). Chaque domaine — classe décrite ou
domaine créé sur le web — a le sien.

Le logo est gardé en données (data URL d'une image PNG, JPEG, WebP ou
SVG, en base64) : il voyage avec l'en-tête, sans fichier à part. Il est
vérifié comme tout ce qui vient du navigateur : seulement une image, et
de taille raisonnable.

	AXPLLetterhead fromDictionary: {
		#name -> 'INTIA'.
		#lines -> #( 'NIF : 1234567890' 'STAT : 12345 11 2020 0 00012' 'Tél. : 034 00 000 00' ).
		#logoPosition -> 'gauche'.
		#infoPosition -> 'droite' } asDictionary.
"
Class {
	#name : 'AXPLLetterhead',
	#superclass : 'Object',
	#instVars : [
		'name',
		'lines',
		'logo',
		'logoPosition',
		'infoPosition'
	],
	#category : 'AXPL-Core',
	#package : 'AXPL-Core'
}

{ #category : 'instance creation' }
AXPLLetterhead class >> fromDictionary: aDictionary [
	"#position (une seule position pour les deux blocs, première version)
	reste lu."
	| both |
	both := AXPLDomain valueOf: #position in: aDictionary.
	^ self new
		setName: (AXPLDomain valueOf: #name in: aDictionary)
		lines: (AXPLDomain valueOf: #lines in: aDictionary)
		logo: (AXPLDomain valueOf: #logo in: aDictionary)
		logoPosition: ((AXPLDomain valueOf: #logoPosition in: aDictionary) ifNil: [ both ])
		infoPosition: ((AXPLDomain valueOf: #infoPosition in: aDictionary) ifNil: [ both ]);
		validate;
		yourself
]

{ #category : 'validating' }
AXPLLetterhead class >> isImageDataUrl: aString [
	"Une image en base64, et rien d'autre (pas de javascript:, pas de
	page HTML)."
	| prefix data |
	prefix := self logoPrefixes
		detect: [ :each | aString beginsWith: each ]
		ifNone: [ ^ false ].
	data := aString allButFirst: prefix size.
	^ data notEmpty and: [ data allSatisfy: [ :char |
		(char between: $A and: $Z)
			or: [ (char between: $a and: $z)
			or: [ (char between: $0 and: $9)
			or: [ '+/=' includes: char ] ] ] ] ]
]

{ #category : 'persistence' }
AXPLLetterhead class >> loadFrom: aFileReference [
	^ self fromDictionary: (STON fromString: aFileReference asFileReference contents)
]

{ #category : 'validating' }
AXPLLetterhead class >> logoPrefixes [
	^ #( 'data:image/png;base64,' 'data:image/jpeg;base64,' 'data:image/webp;base64,' 'data:image/svg+xml;base64,' )
]

{ #category : 'validating' }
AXPLLetterhead class >> maximumLogoSize [
	"En caractères base64 : environ 500 Ko d'image."
	^ 700000
]

{ #category : 'converting' }
AXPLLetterhead >> asDictionary [
	^ Dictionary new
		at: #format put: 'AXPL-en-tete';
		at: #version put: 1;
		at: #name put: name;
		at: #lines put: lines;
		at: #logo put: logo;
		at: #logoPosition put: logoPosition;
		at: #infoPosition put: infoPosition;
		yourself
]

{ #category : 'testing' }
AXPLLetterhead >> isEmpty [
	^ name isEmpty and: [ lines isEmpty and: [ logo isNil ] ]
]

{ #category : 'accessing' }
AXPLLetterhead >> lines [
	^ lines
]

{ #category : 'accessing' }
AXPLLetterhead >> logo [
	^ logo
]

{ #category : 'accessing' }
AXPLLetterhead >> name [
	^ name
]

{ #category : 'accessing' }
AXPLLetterhead >> infoPosition [
	"'droite' ou 'gauche' : le côté de la feuille des informations."
	^ infoPosition
]

{ #category : 'accessing' }
AXPLLetterhead >> logoPosition [
	"'droite' ou 'gauche' : le côté de la feuille du logo."
	^ logoPosition
]

{ #category : 'persistence' }
AXPLLetterhead >> saveTo: aFileReference [
	| file |
	file := aFileReference asFileReference.
	file parent ensureCreateDirectory.
	file ensureDelete.
	file writeStreamDo: [ :stream | stream nextPutAll: (STON toStringPretty: self asDictionary) ].
	^ file
]

{ #category : 'private' }
AXPLLetterhead >> setName: aName lines: aCollectionOrString logo: aLogoOrNil logoPosition: aLogoSide infoPosition: anInfoSide [
	| raw |
	name := (aName ifNil: [ '' ]) asString trimBoth.
	raw := aCollectionOrString ifNil: [ #() ].
	raw isString ifTrue: [ raw := raw lines ].
	lines := ((raw collect: [ :each | each asString trimBoth ]) reject: [ :each | each isEmpty ]) asArray.
	logo := (aLogoOrNil isNil or: [ aLogoOrNil isEmpty ]) ifTrue: [ nil ] ifFalse: [ aLogoOrNil asString ].
	logoPosition := (aLogoSide ifNil: [ 'droite' ]) asString.
	infoPosition := (anInfoSide ifNil: [ 'droite' ]) asString
]

{ #category : 'validating' }
AXPLLetterhead >> validate [
	name size > 120 ifTrue: [ Error signal: 'Le nom de l''en-tête est trop long (120 caractères au plus).' ].
	lines size > 12 ifTrue: [ Error signal: 'L''en-tête a au plus 12 lignes d''informations.' ].
	(lines anySatisfy: [ :each | each size > 150 ]) ifTrue: [
		Error signal: 'Une ligne de l''en-tête est trop longue (150 caractères au plus).' ].
	(#( 'droite' 'gauche' ) includes: logoPosition) ifFalse: [
		Error signal: 'Position du logo inconnue : ' , logoPosition , ' (droite ou gauche).' ].
	(#( 'droite' 'gauche' ) includes: infoPosition) ifFalse: [
		Error signal: 'Position des informations inconnue : ' , infoPosition , ' (droite ou gauche).' ].
	logo ifNotNil: [
		logo size > self class maximumLogoSize ifTrue: [
			Error signal: 'Le logo est trop lourd (500 Ko au plus).' ].
		(self class isImageDataUrl: logo) ifFalse: [
			Error signal: 'Le logo doit être une image PNG, JPEG, WebP ou SVG.' ] ]
]
