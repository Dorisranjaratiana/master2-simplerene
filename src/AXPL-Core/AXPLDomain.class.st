"
Un domaine métier décrit en données, sans classe Pharo écrite à la main :
son titre et ses champs (libellé, type, section, niveau, obligatoire,
choix d'une liste, explications par niveau). C'est une méta-description
pure : descriptionForAXPL en construit les descriptions SimpleRene, et
les valeurs d'un dossier vivent dans les propriétés d'un AXPLRecord,
exactement comme celles d'un champ créé par Ψ.

On crée ainsi un domaine depuis l'application web (« Nouveau domaine »),
on en duplique un autre — y compris une classe décrite : fromContainer:
lit sa description —, on le modifie, sans compiler de code : une
description en données ne peut que décrire, jamais exécuter.

	domain := AXPLDomain fromDictionary: {
		#title -> 'Facture'.
		#fields -> {
			{ #label -> 'Client'. #type -> 'string'. #required -> true } asDictionary.
			{ #label -> 'Montant'. #type -> 'number'. #level -> 'base' } asDictionary } } asDictionary.
	AXPLFramework for: (AXPLRecord domain: domain).

Enregistré en STON (saveTo: / loadFrom:), lisible et modifiable à la main.
"
Class {
	#name : 'AXPLDomain',
	#superclass : 'Object',
	#instVars : [
		'id',
		'title',
		'fields'
	],
	#category : 'AXPL-Core',
	#package : 'AXPL-Core'
}

{ #category : 'types' }
AXPLDomain class >> descriptionClassFor: aType [
	"Les mêmes classes de description que Ψ propose sur le web."
	aType = 'string' ifTrue: [ ^ SRStringDescription ].
	aType = 'number' ifTrue: [ ^ SRNumberDescription ].
	aType = 'boolean' ifTrue: [ ^ SRBooleanDescription ].
	aType = 'date' ifTrue: [ ^ SRDateDescription ].
	aType = 'select' ifTrue: [ ^ SRSingleOptionDescription ].
	^ Error signal: 'Type de champ inconnu : ' , aType printString
]

{ #category : 'instance creation' }
AXPLDomain class >> explanationsOf: aDescription [
	"niveau -> texte, pour les niveaux qui ont une explication."
	| explanations |
	explanations := Dictionary new.
	AXPLFormBuilder levels do: [ :level |
		| text |
		text := aDescription commentFor: level.
		(text notNil and: [ text notEmpty ]) ifTrue: [
			explanations at: level asString put: text asString ] ].
	^ explanations
]

{ #category : 'instance creation' }
AXPLDomain class >> fromContainer: aContainer [
	"Le domaine équivalent à un formulaire existant (une classe décrite,
	avec ses modifications Ψ) : pour le dupliquer puis l'adapter à un autre
	métier. Sans identifiant : il en reçoit un à sa création."
	^ self new
		setId: nil
		title: aContainer label
		fields: (aContainer children asArray collect: [ :each |
			| field |
			field := Dictionary new
				at: #label put: each label;
				at: #type put: (self typeOf: each);
				at: #level put: each level asString;
				at: #required put: each isRequired;
				at: #section put: each section;
				at: #explanations put: (self explanationsOf: each);
				yourself.
			(each isKindOf: SRSingleOptionDescription) ifTrue: [
				field at: #options put: (each options collect: [ :option | option asString ]) asArray ].
			field ]);
		yourself
]

{ #category : 'instance creation' }
AXPLDomain class >> fromDictionary: aDictionary [
	"Un domaine vérifié (voir validate) ; signale une erreur claire, en
	français, si la description est incomplète ou incohérente."
	^ self new
		setId: (self valueOf: #id in: aDictionary)
		title: (self valueOf: #title in: aDictionary)
		fields: ((self valueOf: #fields in: aDictionary) ifNil: [ #() ]);
		validate;
		yourself
]

{ #category : 'identifiers' }
AXPLDomain class >> idFor: aTitle [
	"Un identifiant lisible tiré du titre, utilisable dans une adresse et
	un nom de fichier : « Facture client » -> 'facture-client'."
	| stream separator |
	stream := WriteStream on: String new.
	separator := false.
	(self withoutAccents: aTitle asString asLowercase) do: [ :char |
		((char isLetter and: [ char asInteger < 128 ]) or: [ char isDigit and: [ char asInteger < 128 ] ])
			ifTrue: [
				(separator and: [ stream position > 0 ]) ifTrue: [ stream nextPut: $- ].
				separator := false.
				stream nextPut: char ]
			ifFalse: [ separator := true ] ].
	^ (stream contents first: (stream contents size min: 50)) ifEmpty: [ 'domaine' ]
]

{ #category : 'identifiers' }
AXPLDomain class >> isValidId: aString [
	"Minuscules, chiffres et tirets : jamais un chemin de fichier."
	^ aString notNil
		and: [ aString isString
		and: [ aString notEmpty
		and: [ aString size <= 60
		and: [ aString first ~= $-
		and: [ aString allSatisfy: [ :char |
			(char between: $a and: $z) or: [ (char between: $0 and: $9) or: [ char = $- ] ] ] ] ] ] ] ]
]

{ #category : 'persistence' }
AXPLDomain class >> loadFrom: aFileReference [
	| data |
	data := [ STON fromString: aFileReference asFileReference contents ]
		on: Error
		do: [ :err | Error signal: 'Fichier de domaine illisible : ' , err messageText ].
	^ self fromDictionary: data
]

{ #category : 'types' }
AXPLDomain class >> typeOf: aDescription [
	"Le type d'un champ existant, dit comme sur le web."
	(aDescription isKindOf: SRSingleOptionDescription) ifTrue: [ ^ 'select' ].
	(aDescription isKindOf: SRBooleanDescription) ifTrue: [ ^ 'boolean' ].
	(aDescription isKindOf: SRDateDescription) ifTrue: [ ^ 'date' ].
	(aDescription isKindOf: SRNumberDescription) ifTrue: [ ^ 'number' ].
	^ 'string'
]

{ #category : 'types' }
AXPLDomain class >> types [
	^ #( 'string' 'number' 'boolean' 'date' 'select' )
]

{ #category : 'private' }
AXPLDomain class >> valueOf: aKey in: aDictionary [
	"Une valeur lue en JSON ou en STON : la clé peut être un Symbol ou une
	String."
	(aDictionary isKindOf: Dictionary) ifFalse: [ ^ nil ].
	^ aDictionary at: aKey asSymbol ifAbsent: [ aDictionary at: aKey asString ifAbsent: [ nil ] ]
]

{ #category : 'identifiers' }
AXPLDomain class >> withoutAccents: aString [
	| from to |
	from := 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿœæ'.
	to := 'aaaaaaceeeeiiiinooooouuuuyyoa'.
	^ aString collect: [ :char |
		| index |
		index := from indexOf: char.
		index = 0 ifTrue: [ char ] ifFalse: [ to at: index ] ]
]

{ #category : 'converting' }
AXPLDomain >> asDictionary [
	"Des données pures (chaînes, booléens, tableaux, dictionnaires) : le
	fichier STON et la réponse JSON de l'application web."
	^ Dictionary new
		at: #format put: 'AXPL-domaine';
		at: #version put: 1;
		at: #id put: id;
		at: #title put: title;
		at: #fields put: (fields collect: [ :each | each copy ]) asArray;
		yourself
]

{ #category : 'building' }
AXPLDomain >> descriptionForAXPL [
	"Les descriptions SimpleRene du domaine, neuves à chaque appel (comme
	celles d'une classe décrite). La valeur d'un champ est rangée dans les
	propriétés de l'AXPLRecord, sous une clé tirée de son libellé : elle
	reste à sa place si l'ordre des champs change."
	| container |
	container := SRPriorityContainer new label: title.
	fields doWithIndex: [ :field :index |
		| description key |
		description := (self class descriptionClassFor: (field at: #type)) new.
		(field at: #type) = 'select' ifTrue: [ description options: (field at: #options) ].
		key := ('domaine:' , (field at: #label)) asSymbol.
		description
			label: (field at: #label);
			accessor: (SRPluggableAccessor
				read: [ :model | model properties at: key ifAbsent: [ nil ] ]
				write: [ :model :value | model properties at: key put: value ]);
			priority: index * 10;
			level: (field at: #level) asSymbol;
			section: (field at: #section).
		(field at: #required) ifTrue: [ description beRequired ].
		(field at: #explanations) isEmpty ifFalse: [
			description explanation: (self explanationsWithSymbols: (field at: #explanations)) ].
		container add: description ].
	^ container
]

{ #category : 'private' }
AXPLDomain >> explanationsWithSymbols: aDictionary [
	| explanations |
	explanations := Dictionary new.
	aDictionary keysAndValuesDo: [ :level :text | explanations at: level asSymbol put: text ].
	^ explanations
]

{ #category : 'accessing' }
AXPLDomain >> fieldCount [
	^ fields size
]

{ #category : 'accessing' }
AXPLDomain >> fields [
	^ fields
]

{ #category : 'accessing' }
AXPLDomain >> id [
	^ id
]

{ #category : 'accessing' }
AXPLDomain >> id: aString [
	(self class isValidId: aString) ifFalse: [
		Error signal: 'Identifiant de domaine invalide : ' , aString printString ].
	id := aString
]

{ #category : 'private' }
AXPLDomain >> normalizedField: aDictionary [
	"Un champ complet, aux valeurs nettoyées (espaces, choix vides) : un
	champ reçu du web peut omettre ce qui a une valeur par défaut."
	| at label explanations options section |
	at := [ :key | self class valueOf: key in: aDictionary ].
	label := ((at value: #label) ifNil: [ '' ]) asString trimBoth.
	section := (at value: #section) ifNotNil: [ :value |
		value asString trimBoth ifEmpty: [ nil ] ].
	options := (((at value: #options) ifNil: [ #() ])
		collect: [ :each | each asString trimBoth ])
			reject: [ :each | each isEmpty ].
	explanations := Dictionary new.
	((at value: #explanations) ifNil: [ Dictionary new ]) keysAndValuesDo: [ :level :text |
		(text notNil and: [ text asString trimBoth notEmpty ]) ifTrue: [
			explanations at: level asString put: text asString trimBoth ] ].
	^ Dictionary new
		at: #label put: label;
		at: #type put: ((at value: #type) ifNil: [ 'string' ]) asString;
		at: #level put: ((at value: #level) ifNil: [ AXPLFormBuilder levels first ]) asString;
		at: #required put: (at value: #required) = true;
		at: #section put: section;
		at: #options put: options asArray;
		at: #explanations put: explanations;
		yourself
]

{ #category : 'printing' }
AXPLDomain >> printOn: aStream [
	super printOn: aStream.
	aStream nextPutAll: ' ('; print: id; nextPutAll: ', '; print: title; nextPut: $)
]

{ #category : 'persistence' }
AXPLDomain >> saveTo: aFileReference [
	| file |
	file := aFileReference asFileReference.
	file parent ensureCreateDirectory.
	file ensureDelete.
	file writeStreamDo: [ :stream | stream nextPutAll: (STON toStringPretty: self asDictionary) ].
	^ file
]

{ #category : 'private' }
AXPLDomain >> setId: anIdOrNil title: aTitle fields: aCollection [
	id := anIdOrNil ifNotNil: [ :value | value asString ].
	title := (aTitle ifNil: [ '' ]) asString trimBoth.
	fields := (aCollection collect: [ :each | self normalizedField: each ]) asArray
]

{ #category : 'accessing' }
AXPLDomain >> title [
	^ title
]

{ #category : 'validating' }
AXPLDomain >> validate [
	"Les règles d'un domaine utilisable : un nom, au moins un champ, des
	libellés présents et uniques, des types et des niveaux connus, au
	moins un choix pour une liste."
	| labels levels |
	title isEmpty ifTrue: [ Error signal: 'Le domaine doit avoir un nom.' ].
	title size > 80 ifTrue: [ Error signal: 'Le nom du domaine est trop long (80 caractères au plus).' ].
	fields isEmpty ifTrue: [ Error signal: 'Le domaine doit avoir au moins un champ.' ].
	fields size > 200 ifTrue: [ Error signal: 'Un domaine a au plus 200 champs.' ].
	(id isNil or: [ self class isValidId: id ]) ifFalse: [
		Error signal: 'Identifiant de domaine invalide : ' , id printString ].
	labels := Set new.
	levels := AXPLFormBuilder levels collect: [ :each | each asString ].
	fields doWithIndex: [ :field :index |
		| label |
		label := field at: #label.
		label isEmpty ifTrue: [
			Error signal: 'Le champ n° ' , index printString , ' n''a pas de libellé.' ].
		label size > 80 ifTrue: [
			Error signal: 'Le libellé « ' , label , ' » est trop long (80 caractères au plus).' ].
		(labels includes: label) ifTrue: [
			Error signal: 'Deux champs s''appellent « ' , label , ' ».' ].
		labels add: label.
		(self class types includes: (field at: #type)) ifFalse: [
			Error signal: 'Type inconnu pour « ' , label , ' » : ' , (field at: #type) , '.' ].
		(levels includes: (field at: #level)) ifFalse: [
			Error signal: 'Niveau inconnu pour « ' , label , ' » : ' , (field at: #level) , '.' ].
		((field at: #type) = 'select' and: [ (field at: #options) isEmpty ]) ifTrue: [
			Error signal: 'La liste « ' , label , ' » doit proposer au moins un choix.' ] ]
]
