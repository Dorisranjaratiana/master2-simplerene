"
Les devises d'un montant (AXPLMoneyDescription, colonne Montant d'un
tableau, calcul affiché comme un montant) : code ISO 4217, nom, symbole
imprimé et nombre de décimales. L'Ariary (MGA) est la devise par défaut.

La liste est courte et volontairement fermée : une devise inconnue est
refusée à l'enregistrement du document plutôt qu'imprimée de travers.
On en ajoute une dans table.

	AXPLCurrency jsonFor: 'MGA'.      ""code, nom, symbole, décimales""
	AXPLCurrency all.                  ""toutes, pour l'éditeur""
"
Class {
	#name : 'AXPLCurrency',
	#superclass : 'Object',
	#classVars : [
		'Default'
	],
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'accessing' }
AXPLCurrency class >> all [
	"Les devises proposées dans l'éditeur, dans l'ordre de table."
	^ (self codes collect: [ :each | self jsonFor: each ]) asArray
]

{ #category : 'accessing' }
AXPLCurrency class >> codes [
	^ (self table collect: [ :each | each first ]) asArray
]

{ #category : 'accessing' }
AXPLCurrency class >> decimalsOf: aCode [
	^ (self entryFor: aCode) fourth
]

{ #category : 'accessing' }
AXPLCurrency class >> default [
	"La devise d'un montant qui n'en précise pas : l'Ariary, sauf si les
	paramètres de l'organisation en choisissent une autre (M14)."
	^ Default ifNil: [ 'MGA' ]
]

{ #category : 'accessing' }
AXPLCurrency class >> default: aCodeOrNil [
	"nil : revient à l'Ariary."
	(aCodeOrNil isNil or: [ self isKnown: aCodeOrNil ])
		ifFalse: [ Error signal: 'Devise inconnue : ' , aCodeOrNil printString , '.' ].
	Default := aCodeOrNil
]

{ #category : 'private' }
AXPLCurrency class >> entryFor: aCode [
	^ self table
		detect: [ :each | each first = aCode ]
		ifNone: [ Error signal: 'Devise inconnue : ' , aCode printString , '.' ]
]

{ #category : 'testing' }
AXPLCurrency class >> hasValidDecimals: aNumber for: aCode [
	"Vrai si aNumber n'a pas plus de décimales que la devise : pas de
	centimes d'Ariary, au plus deux décimales d'Euro."
	| scaled |
	scaled := aNumber * (10 raisedTo: (self decimalsOf: aCode)).
	^ (scaled - scaled rounded) abs < 1e-6
]

{ #category : 'testing' }
AXPLCurrency class >> isKnown: aCode [
	^ aCode isString and: [ self codes includes: aCode ]
]

{ #category : 'accessing' }
AXPLCurrency class >> jsonFor: aCode [
	"Ce que la page web affiche : 12 500 Ar, 1 234,50 €."
	| entry |
	entry := self entryFor: aCode.
	^ Dictionary new
		at: #code put: entry first;
		at: #name put: entry second;
		at: #symbol put: entry third;
		at: #decimals put: entry fourth;
		yourself
]

{ #category : 'accessing' }
AXPLCurrency class >> nameOf: aCode [
	^ (self entryFor: aCode) second
]

{ #category : 'accessing' }
AXPLCurrency class >> symbolOf: aCode [
	^ (self entryFor: aCode) third
]

{ #category : 'accessing' }
AXPLCurrency class >> table [
	"code ISO 4217, nom, symbole imprimé, décimales."
	^ #(
		#( 'MGA' 'Ariary' 'Ar' 0 )
		#( 'EUR' 'Euro' '€' 2 )
		#( 'USD' 'Dollar américain' '$' 2 )
		#( 'XOF' 'Franc CFA (Afrique de l''Ouest)' 'F CFA' 0 )
		#( 'XAF' 'Franc CFA (Afrique centrale)' 'F CFA' 0 )
		#( 'KMF' 'Franc comorien' 'FC' 0 )
		#( 'MUR' 'Roupie mauricienne' 'Rs' 2 )
		#( 'CHF' 'Franc suisse' 'CHF' 2 )
		#( 'CAD' 'Dollar canadien' '$ CA' 2 )
		#( 'GBP' 'Livre sterling' '£' 2 ) )
]
