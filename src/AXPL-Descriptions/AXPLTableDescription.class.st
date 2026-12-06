"
Un champ « Tableau » : des lignes répétées (les articles d'une facture,
les séances d'un cours…), avec des colonnes Texte, Nombre, Montant (#currency : sa devise),
Date, Liste ou Calcul. Chaque colonne est un dictionnaire : #label, #type,
#options (Liste), #formula (une AXPLFormula pour une colonne calculée,
sinon nil). La valeur est une suite de lignes (dictionnaire colonne ->
valeur) ; les colonnes calculées ne sont pas enregistrées, elles sont
recalculées à chaque lecture (rowsOf:).

Une colonne calculée ne cite que des colonnes placées avant elle, de la
même ligne : [Quantité] * [Prix unitaire].

Sous-classe de SRStringDescription pour que la fenêtre Pharo (Spec-Form)
l'affiche sans le connaître, en lecture seule : le tableau se saisit
dans l'application web.
"
Class {
	#name : 'AXPLTableDescription',
	#superclass : 'SRStringDescription',
	#instVars : [
		'columns'
	],
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'visiting' }
AXPLTableDescription >> acceptAXPLVisitor: aVisitor [
	^ aVisitor visitTableDescription: self
]

{ #category : 'accessing' }
AXPLTableDescription >> columnValues: aColumnLabel of: aModel [
	"Les valeurs d'une colonne, ligne par ligne (pour somme(), moyenne()…)."
	^ (self rowsOf: aModel) collect: [ :row | row at: aColumnLabel ifAbsent: [ nil ] ]
]

{ #category : 'accessing' }
AXPLTableDescription >> columns [
	^ columns ifNil: [ #() ]
]

{ #category : 'accessing' }
AXPLTableDescription >> columns: anArray [
	columns := anArray asArray
]

{ #category : 'private' }
AXPLTableDescription >> completeRow: aRow [
	"La ligne enregistrée, plus ses colonnes calculées, dans l'ordre des
	colonnes : un calcul voit les colonnes placées avant lui."
	| full |
	full := Dictionary new.
	self columns do: [ :column |
		| label |
		label := column at: #label.
		full
			at: label
			put: ((column at: #formula ifAbsent: [ nil ])
				ifNil: [ aRow at: label ifAbsent: [ nil ] ]
				ifNotNil: [ :formula |
					formula
						valueWith: [ :name | full at: name ifAbsent: [ nil ] ]
						columns: [ :table :name | nil ] ]) ].
	^ full
]

{ #category : 'testing' }
AXPLTableDescription >> isReadOnly [
	"Dans la fenêtre Pharo : le tableau se saisit dans l'application web."
	^ true
]

{ #category : 'accessing' }
AXPLTableDescription >> rowsFromJson: anArrayOrNil [
	"Les lignes reçues du web, converties : nombre, date (AAAA-MM-JJ),
	choix de la liste, texte ; les colonnes calculées sont ignorées (elles
	se recalculent). Signale une erreur claire si une valeur ne convient
	pas."
	anArrayOrNil ifNil: [ ^ #() ].
	(anArrayOrNil isCollection and: [ anArrayOrNil isString not and: [ anArrayOrNil isDictionary not ] ])
		ifFalse: [ Error signal: 'Un tableau de lignes est attendu.' ].
	anArrayOrNil size > 200 ifTrue: [ Error signal: 'Un tableau a au plus 200 lignes.' ].
	^ (anArrayOrNil asArray withIndexCollect: [ :row :index |
		| stored |
		row isDictionary ifFalse: [ Error signal: 'Ligne ' , index printString , ' : une ligne est attendue.' ].
		stored := Dictionary new.
		self columns do: [ :column |
			(column at: #formula ifAbsent: [ nil ]) ifNil: [
				| label raw |
				label := column at: #label.
				raw := row at: label asSymbol ifAbsent: [ row at: label asString ifAbsent: [ nil ] ].
				stored at: label put: (self value: raw for: column row: index) ] ].
		stored ]) asArray
]

{ #category : 'accessing' }
AXPLTableDescription >> rowsJsonOf: aModel [
	"Les lignes pour le web : dates en AAAA-MM-JJ, nombres arrondis au
	centime."
	^ ((self rowsOf: aModel) collect: [ :row |
		| json |
		json := Dictionary new.
		row keysAndValuesDo: [ :label :value |
			json at: label put: (value isNumber
				ifTrue: [ AXPLFormula jsonNumber: value ]
				ifFalse: [ (value isKindOf: Date) ifTrue: [ value yyyymmdd ] ifFalse: [ value ] ]) ].
		json ]) asArray
]

{ #category : 'accessing' }
AXPLTableDescription >> rowsOf: aModel [
	"Les lignes, colonnes calculées comprises."
	^ ((self read: aModel) ifNil: [ #() ]) collect: [ :row | self completeRow: row ]
]

{ #category : 'validating' }
AXPLTableDescription >> validationMessageFor: aValue [
	(aValue isNil or: [ aValue isEmpty ]) ifTrue: [
		^ self isRequired ifTrue: [ 'Ajoutez au moins une ligne.' ] ifFalse: [ nil ] ].
	(aValue isCollection and: [ aValue isString not ]) ifFalse: [ ^ 'Un tableau de lignes est attendu.' ].
	aValue doWithIndex: [ :row :index |
		row isDictionary ifFalse: [ ^ 'Ligne ' , index printString , ' : une ligne est attendue.' ].
		self columns do: [ :column |
			(column at: #formula ifAbsent: [ nil ]) ifNil: [
				| value type |
				value := row at: (column at: #label) ifAbsent: [ nil ].
				type := column at: #type.
				value ifNotNil: [
					((#( 'number' 'money' ) includes: type) and: [ value isNumber not ]) ifTrue: [
						^ 'Ligne ' , index printString , ', « ' , (column at: #label) , ' » : un nombre est attendu.' ].
					(type = 'money' and: [ value isNumber and: [
						(AXPLCurrency hasValidDecimals: value for: ((column at: #currency ifAbsent: [ nil ]) ifNil: [ AXPLCurrency default ])) not ] ]) ifTrue: [
						^ 'Ligne ' , index printString , ', « ' , (column at: #label) , ' » : trop de chiffres après la virgule pour cette devise.' ].
					(type = 'date' and: [ (value isKindOf: Date) not ]) ifTrue: [
						^ 'Ligne ' , index printString , ', « ' , (column at: #label) , ' » : une date est attendue.' ].
					(type = 'select' and: [ ((column at: #options ifAbsent: [ #() ]) includes: value) not ]) ifTrue: [
						^ 'Ligne ' , index printString , ', « ' , (column at: #label) , ' » : choisissez dans la liste.' ] ] ] ] ].
	^ nil
]

{ #category : 'private' }
AXPLTableDescription >> value: aRawValue for: aColumn row: anIndex [
	| type where |
	type := aColumn at: #type.
	where := 'Ligne ' , anIndex printString , ', « ' , (aColumn at: #label) , ' » : '.
	(aRawValue isNil or: [ aRawValue isString and: [ aRawValue trimBoth isEmpty ] ]) ifTrue: [ ^ nil ].
	(#( 'number' 'money' ) includes: type) ifTrue: [
		| number |
		aRawValue isNumber ifTrue: [ ^ aRawValue ].
		number := [ (aRawValue asString trimBoth copyReplaceAll: ',' with: '.') asNumber ]
			on: Error
			do: [ nil ].
		number isNumber ifFalse: [ Error signal: where , 'un nombre est attendu.' ].
		^ number ].
	type = 'date' ifTrue: [
		| parts |
		parts := (aRawValue asString first: (10 min: aRawValue asString size)) substrings: '-'.
		^ [ Date year: parts first asNumber month: parts second asNumber day: parts third asNumber ]
			on: Error
			do: [ Error signal: where , 'une date AAAA-MM-JJ est attendue.' ] ].
	type = 'select' ifTrue: [
		((aColumn at: #options ifAbsent: [ #() ]) includes: aRawValue asString) ifFalse: [
			Error signal: where , 'choisissez dans la liste.' ].
		^ aRawValue asString ].
	^ aRawValue asString trimBoth
]
