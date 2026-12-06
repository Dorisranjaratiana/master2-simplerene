"
M14 — les paramètres de l'organisation : son nom et son adresse (repris
dans l'en-tête de l'application et des sauvegardes), le pays et la devise
par défaut des nouveaux montants (AXPLCurrency default).

Un fichier STON à côté des dossiers (<image>/axpl-parametres.ston), des
chaînes seulement. Une valeur invalide est refusée en français et rien
n'est enregistré.

	(AXPLSettings on: FileSystem memory / 'p.ston') update: { #currency -> 'EUR' } asDictionary.
"
Class {
	#name : 'AXPLSettings',
	#superclass : 'Object',
	#instVars : [
		'file',
		'values'
	],
	#category : 'AXPL-Web',
	#package : 'AXPL-Web'
}

{ #category : 'settings' }
AXPLSettings class >> defaults [
	^ Dictionary new
		at: #organisation put: '';
		at: #address put: '';
		at: #country put: 'Madagascar';
		at: #currency put: 'MGA';
		yourself
]

{ #category : 'settings' }
AXPLSettings class >> limits [
	"Le nombre de caractères permis."
	^ Dictionary new
		at: #organisation put: 120;
		at: #address put: 300;
		at: #country put: 60;
		yourself
]

{ #category : 'instance creation' }
AXPLSettings class >> on: aFile [
	^ self new setFile: aFile
]

{ #category : 'settings' }
AXPLSettings class >> titleOf: aKey [
	^ (Dictionary new
		at: #organisation put: 'Nom de l''organisation';
		at: #address put: 'Adresse';
		at: #country put: 'Pays';
		at: #currency put: 'Devise par défaut';
		yourself) at: aKey asSymbol ifAbsent: [ aKey asString ]
]

{ #category : 'applying' }
AXPLSettings >> apply [
	"La devise par défaut des nouveaux montants."
	AXPLCurrency default: (self at: #currency)
]

{ #category : 'converting' }
AXPLSettings >> asJson [
	^ self values copy
		at: #currencies put: AXPLCurrency all;
		yourself
]

{ #category : 'accessing' }
AXPLSettings >> at: aKey [
	^ self values at: aKey asSymbol ifAbsent: [ nil ]
]

{ #category : 'accessing' }
AXPLSettings >> file [
	^ file
]

{ #category : 'private' }
AXPLSettings >> save: aDictionary [
	"Dans un fichier voisin, puis à sa place."
	| temporary |
	file parent ensureCreateDirectory.
	temporary := file parent / (file basename , '.tmp').
	temporary ensureDelete.
	temporary writeStreamDo: [ :stream | stream nextPutAll: (STON toStringPretty: aDictionary) ].
	file ensureDelete.
	temporary renameTo: file basename
]

{ #category : 'private' }
AXPLSettings >> setFile: aFile [
	file := aFile asFileReference
]

{ #category : 'updating' }
AXPLSettings >> update: aDictionary [
	"Change les valeurs données (les autres restent), après les avoir
	toutes vérifiées ; rend les paramètres."
	| next |
	next := self values copy.
	aDictionary keysAndValuesDo: [ :key :value |
		| name text |
		name := key asSymbol.
		(next includesKey: name) ifTrue: [
			value isString ifFalse: [
				Error signal: 'Valeur invalide pour « ' , (self class titleOf: name) , ' ».' ].
			text := value trimBoth.
			name = #currency
				ifTrue: [
					(AXPLCurrency isKnown: text) ifFalse: [
						Error signal: 'Devise inconnue : « ' , text , ' ».' ] ]
				ifFalse: [
					text size > (self class limits at: name) ifTrue: [
						Error signal: '« ' , (self class titleOf: name) , ' » : '
							, (self class limits at: name) printString , ' caractères au plus.' ] ].
			next at: name put: text ] ].
	self save: next.
	values := next.
	self apply.
	^ self asJson
]

{ #category : 'accessing' }
AXPLSettings >> values [
	"Les valeurs par défaut, complétées par celles du fichier."
	^ values ifNil: [
		values := self class defaults.
		[ file exists ifTrue: [
			(STON fromString: file contents) keysAndValuesDo: [ :key :value |
				((values includesKey: key asSymbol) and: [ value isString ])
					ifTrue: [ values at: key asSymbol put: value ] ] ] ]
			on: Error do: [ :err | nil ].
		values ]
]
