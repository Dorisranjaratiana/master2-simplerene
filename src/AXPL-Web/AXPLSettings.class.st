"
M14 — les paramètres de l'organisation : son nom et son adresse (repris
dans l'en-tête de l'application et des sauvegardes), le pays et la devise
par défaut des nouveaux montants (AXPLCurrency default).

M08 : les taux de taxe nommés (TVA 20 %, IR…), que les formules citent
entre accolades : arrondi([Total HT] * {TVA}; 0). Ils ne sont pas écrits
en dur dans les documents : on les change ici, pour toute l'organisation.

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
		at: #language put: 'fr';
		at: #phone put: '';
		at: #email put: '';
		at: #logo put: '';
		at: #taxes put: { self tax: 'TVA' rate: 20 };
		yourself
]

{ #category : 'taxes' }
AXPLSettings class >> normalizedTaxes: aCollection [
	"Une liste de {name. rate} : noms uniques (sans accolades), taux en
	pourcentage entre 0 et 100 ; refusée en français sinon."
	| result seen |
	(aCollection isCollection and: [ aCollection isString not ]) ifFalse: [
		Error signal: 'Liste de taux attendue.' ].
	aCollection size > 20 ifTrue: [ Error signal: 'Au plus 20 taux.' ].
	result := OrderedCollection new.
	seen := Set new.
	aCollection do: [ :each |
		| name rate |
		each isDictionary ifFalse: [ Error signal: 'Taux invalide.' ].
		name := ((AXPLDomain valueOf: #name in: each) ifNil: [ '' ]) asString trimBoth.
		rate := AXPLDomain valueOf: #rate in: each.
		name isEmpty ifTrue: [ Error signal: 'Un taux n''a pas de nom.' ].
		(name size > 30 or: [ name anySatisfy: [ :char | '{}[]' includes: char ] ]) ifTrue: [
			Error signal: 'Nom de taux invalide : « ' , name , ' » (30 caractères au plus, sans accolades ni crochets).' ].
		(seen includes: name asLowercase) ifTrue: [ Error signal: 'Le taux « ' , name , ' » est en double.' ].
		seen add: name asLowercase.
		rate isString ifTrue: [
			rate := [ (rate trimBoth copyReplaceAll: ',' with: '.') asNumber ] on: Error do: [ :err | nil ] ].
		(rate isNumber and: [ rate between: 0 and: 100 ]) ifFalse: [
			Error signal: 'Le taux « ' , name , ' » doit être un pourcentage entre 0 et 100.' ].
		result add: (self tax: name rate: rate) ].
	^ result asArray
]

{ #category : 'taxes' }
AXPLSettings class >> tax: aName rate: aNumber [
	^ Dictionary new
		at: #name put: aName;
		at: #rate put: (aNumber isInteger ifTrue: [ aNumber ] ifFalse: [ aNumber asFloat ]);
		yourself
]

{ #category : 'settings' }
AXPLSettings class >> limits [
	"Le nombre de caractères permis."
	^ Dictionary new
		at: #organisation put: 120;
		at: #address put: 300;
		at: #country put: 60;
		at: #phone put: 40;
		at: #email put: 120;
		yourself
]

{ #category : 'settings' }
AXPLSettings class >> languages [
	"M01 : la langue de l'organisation (documents, messages). L'interface
	est aujourd'hui en français ; le choix est gardé pour la suite."
	^ #( #( 'fr' 'Français' ) #( 'mg' 'Malagasy' ) #( 'en' 'English' ) )
]

{ #category : 'settings' }
AXPLSettings class >> languageIds [
	^ (self languages collect: [ :each | each first ]) asArray
]

{ #category : 'settings' }
AXPLSettings class >> languagesJson [
	^ (self languages collect: [ :each |
		Dictionary new at: #id put: each first; at: #title put: each second; yourself ]) asArray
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
		at: #taxes put: 'Taux de taxe';
		at: #language put: 'Langue';
		at: #phone put: 'Téléphone';
		at: #email put: 'Courriel';
		at: #logo put: 'Logo';
		yourself) at: aKey asSymbol ifAbsent: [ aKey asString ]
]

{ #category : 'applying' }
AXPLSettings >> apply [
	"La devise par défaut des nouveaux montants."
	AXPLCurrency default: (self at: #currency).
	AXPLFormula rates: ((self at: #taxes) collect: [ :each | (each at: #name) -> (each at: #rate) ])
]

{ #category : 'converting' }
AXPLSettings >> asJson [
	^ self values copy
		at: #currencies put: AXPLCurrency all;
		at: #languages put: self class languagesJson;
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
AXPLSettings >> checked: aDictionary [
	"Les valeurs qui résulteraient de ce changement, toutes vérifiées ;
	rien n'est enregistré ni appliqué."
	| next |
	next := self values copy.
	aDictionary keysAndValuesDo: [ :key :value |
		| name text |
		name := key asSymbol.
		name = #taxes ifTrue: [ next at: #taxes put: (self class normalizedTaxes: value) ].
		((next includesKey: name) and: [ name ~= #taxes ]) ifTrue: [
			value isString ifFalse: [
				Error signal: 'Valeur invalide pour « ' , (self class titleOf: name) , ' ».' ].
			text := value trimBoth.
			name = #currency ifTrue: [
				(AXPLCurrency isKnown: text) ifFalse: [
					Error signal: 'Devise inconnue : « ' , text , ' ».' ] ].
			name = #language ifTrue: [
				(self class languageIds includes: text) ifFalse: [
					Error signal: 'Langue inconnue : « ' , text , ' ».' ] ].
			name = #logo ifTrue: [
				(text isEmpty or: [ text size <= AXPLLetterhead maximumLogoSize and: [ AXPLLetterhead isImageDataUrl: text ] ])
					ifFalse: [ Error signal: 'Le logo doit être une image PNG, JPEG, WebP ou SVG (500 Ko au plus).' ] ].
			(name = #email and: [ text notEmpty and: [ (text includes: $@) not or: [ text includes: $  ] ] ]) ifTrue: [
				Error signal: 'Adresse électronique invalide : « ' , text , ' ».' ].
			(self class limits at: name ifAbsent: [ nil ]) ifNotNil: [ :limit |
				text size > limit ifTrue: [
					Error signal: '« ' , (self class titleOf: name) , ' » : ' , limit printString , ' caractères au plus.' ] ].
			next at: name put: text ] ].
	^ next
]

{ #category : 'updating' }
AXPLSettings >> update: aDictionary [
	"Change les valeurs données (les autres restent), après les avoir
	toutes vérifiées ; rend les paramètres."
	| next |
	next := self checked: aDictionary.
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
					ifTrue: [ values at: key asSymbol put: value ].
				key asSymbol = #taxes ifTrue: [
					[ values at: #taxes put: (self class normalizedTaxes: value) ] on: Error do: [ :err | nil ] ] ] ] ]
			on: Error do: [ :err | nil ].
		values ]
]
