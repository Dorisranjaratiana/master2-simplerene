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
		'fields',
		'checks',
		'hiddenSections',
		'publication'
	],
	#category : 'AXPL-Core',
	#package : 'AXPL-Core'
}

{ #category : 'types' }
AXPLDomain class >> descriptionClassFor: aType [
	"Les mêmes classes de description que Ψ propose sur le web."
	aType = 'string' ifTrue: [ ^ SRStringDescription ].
	aType = 'number' ifTrue: [ ^ SRNumberDescription ].
	"M04 : nombre entier, date et heure, liste multiple."
	aType = 'integer' ifTrue: [ ^ SRNumberDescription ].
	aType = 'datetime' ifTrue: [ ^ AXPLDateTimeDescription ].
	aType = 'multiselect' ifTrue: [ ^ AXPLMultipleChoiceDescription ].
	aType = 'boolean' ifTrue: [ ^ SRBooleanDescription ].
	aType = 'date' ifTrue: [ ^ SRDateDescription ].
	aType = 'select' ifTrue: [ ^ SRSingleOptionDescription ].
	aType = 'table' ifTrue: [ ^ AXPLTableDescription ].
	aType = 'computed' ifTrue: [ ^ AXPLComputedDescription ].
	aType = 'reference' ifTrue: [ ^ AXPLReferenceDescription ].
	"Étape D : les types spécialisés."
	aType = 'longtext' ifTrue: [ ^ SRMemoDescription ].
	aType = 'money' ifTrue: [ ^ AXPLMoneyDescription ].
	aType = 'email' ifTrue: [ ^ AXPLEmailDescription ].
	aType = 'phone' ifTrue: [ ^ AXPLPhoneDescription ].
	aType = 'identifier' ifTrue: [ ^ AXPLIdentifierDescription ].
	(AXPLAttachment kinds includes: aType) ifTrue: [ ^ AXPLAttachmentDescription ].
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
			((each isKindOf: SRSingleOptionDescription) or: [ each isKindOf: AXPLMultipleChoiceDescription ]) ifTrue: [
				field at: #options put: (each options collect: [ :option | option asString ]) asArray ].
			"M04 : identifiant technique, description, largeur, état."
			field
				at: #key put: (each propertyAt: #axplKey ifAbsent: [ each label ]);
				at: #description put: (each propertyAt: #axplDescription ifAbsent: [ nil ]);
				at: #width put: (each propertyAt: #axplWidth ifAbsent: [ 'normal' ]);
				at: #active put: (each propertyAt: #axplFieldActive ifAbsent: [ true ]).
			(each isKindOf: AXPLTableDescription) ifTrue: [
				field at: #columns put: (each columns collect: [ :column |
					| copy |
					copy := column copy.
					copy at: #formula put: ((column at: #formula ifAbsent: [ nil ]) ifNotNil: [ :formula | formula source ]).
					copy at: #type put: ((copy at: #formula) isNil
						ifTrue: [ column at: #type ] ifFalse: [ 'computed' ]).
					copy ]) asArray ].
			(each isKindOf: AXPLComputedDescription) ifTrue: [
				field
					at: #formula put: (each formula ifNotNil: [ :formula | formula source ]);
					at: #currency put: (each propertyAt: #axplCurrency ifAbsent: [ nil ]) ].
			(each isKindOf: AXPLMoneyDescription) ifTrue: [ field at: #currency put: each currency ].
			(each isKindOf: AXPLIdentifierDescription) ifTrue: [ field at: #mask put: each mask ].
			(each isKindOf: AXPLReferenceDescription) ifTrue: [
				field
					at: #reference put: each target;
					at: #display put: each display asArray;
					at: #copies put: (each copies collect: [ :copy | copy copy ]) asArray;
					at: #link put: each link;
					at: #multiple put: each isMultiple ].
			field
				at: #default put: (each propertyAt: #axplDefault ifAbsent: [ nil ]);
				at: #numbering put: (each propertyAt: #axplNumbering ifAbsent: [ nil ]);
				at: #locked put: (each propertyAt: #axplLocked ifAbsent: [ false ]).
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
		setChecks: ((self valueOf: #checks in: aDictionary) ifNil: [ #() ]);
		setHiddenSections: ((self valueOf: #hiddenSections in: aDictionary) ifNil: [ #() ]);
		setPublication: (self valueOf: #publication in: aDictionary);
		validate;
		yourself
]

{ #category : 'versions' }
AXPLDomain class >> canonical: anObject on: aStream [
	"Une écriture unique du contenu, pour son empreinte (EX-08-02) : clés
	triées, une chaîne et un symbole s'écrivent pareil, une liste reste
	une liste quel que soit son type."
	anObject isDictionary ifTrue: [
		aStream nextPut: ${.
		(anObject keys asSortedCollection: [ :a :b | a asString <= b asString ])
			do: [ :key |
				self canonical: key asString on: aStream.
				aStream nextPut: $:.
				self canonical: (anObject at: key) on: aStream ]
			separatedBy: [ aStream nextPut: $, ].
		^ aStream nextPut: $} ].
	anObject isString ifTrue: [ ^ aStream print: anObject asString ].
	(anObject isCollection and: [ anObject isString not ]) ifTrue: [
		aStream nextPut: $[.
		anObject asArray do: [ :each | self canonical: each on: aStream ] separatedBy: [ aStream nextPut: $, ].
		^ aStream nextPut: $] ].
	(anObject isNumber and: [ anObject isInteger not ]) ifTrue: [ ^ aStream print: anObject asFloat ].
	aStream print: anObject
]

{ #category : 'versions' }
AXPLDomain class >> sha256Of: anObject [
	"L'empreinte SHA-256 (hexadécimal) d'un contenu : canonical:on:."
	| stream |
	stream := WriteStream on: String new.
	self canonical: anObject on: stream.
	^ (SHA256 hashMessage: stream contents utf8Encoded) hex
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
AXPLDomain class >> newFieldKey [
	"EX-04-03 : l'identifiant d'un champ nouveau, aléatoire (UUID). Il ne
	change plus, même quand le champ est renommé ou déplacé."
	^ UUID new asString
]

{ #category : 'identifiers' }
AXPLDomain class >> keyed: aDictionary replacing: anAXPLDomainOrNil [
	^ self keyed: aDictionary replacing: anAXPLDomainOrNil restoring: false
]

{ #category : 'identifiers' }
AXPLDomain class >> keyed: aDictionary replacing: anAXPLDomainOrNil restoring: aBoolean [
	"EX-04-03 : la description reçue (Studio, API, modèle de la
	bibliothèque) prête pour fromDictionary:, avec les renommages qu'elle
	contient. Rend { description. ancien libellé -> nouveau }.
	- Un champ qui a un identifiant le garde. En modification
	  (anAXPLDomain), ce doit être celui d'un champ actuel : un identifiant
	  ne se change pas et ne reprend jamais celui d'un champ supprimé ;
	  seule la restauration d'une version (aBoolean) reprend les siens.
	- Un champ sans identifiant reprend celui du champ actuel de même
	  libellé (une description envoyée sans identifiants), sinon il en
	  reçoit un nouveau ; deux champs n'en partagent jamais un.
	- Une règle qui cite encore l'ancien libellé d'un champ renommé
	  (condition, contrôle de cohérence, calcul, recopie d'une référence)
	  cite son nouveau libellé. Un libellé repris par un autre champ
	  désigne ce champ-là : il ne change pas."
	| copy fields described current claimed renames labels stale |
	copy := aDictionary copy.
	"Un champ qui n'est pas un dictionnaire est gardé : fromDictionary: le refusera."
	fields := ((self valueOf: #fields in: aDictionary) ifNil: [ #() ]) asArray collect: [ :each |
		(each isKindOf: Dictionary) ifTrue: [ each copy ] ifFalse: [ each ] ].
	current := Dictionary new.
	anAXPLDomainOrNil ifNotNil: [ :domain |
		domain fields do: [ :each | current at: (each at: #key) put: each ] ].
	claimed := Set new.
	described := fields select: [ :each | each isKindOf: Dictionary ].
	described do: [ :field |
		(self keyOf: field) ifNotNil: [ :key |
			(anAXPLDomainOrNil notNil and: [ aBoolean not and: [ (current includesKey: key) not ] ]) ifTrue: [
				Error signal: 'Identifiant technique inconnu : « ' , key ,
					' ». Un champ nouveau reçoit le sien à l''enregistrement, et l''identifiant d''un champ ne change jamais.' ].
			(claimed includes: key)
				ifTrue: [ self put: nil at: #key in: field ]
				ifFalse: [ claimed add: key ] ] ].
	described do: [ :field |
		(self keyOf: field) ifNil: [
			| same |
			same := current values
				detect: [ :each | (each at: #label) = (self labelOf: field) and: [ (claimed includes: (each at: #key)) not ] ]
				ifNone: [ nil ].
			self put: (same ifNil: [ self newFieldKey ] ifNotNil: [ same at: #key ]) at: #key in: field.
			claimed add: (self keyOf: field) ] ].
	renames := Dictionary new.
	described do: [ :field |
		current at: (self keyOf: field) ifPresent: [ :old |
			(old at: #label) = (self labelOf: field) ifFalse: [
				renames at: (old at: #label) put: (self labelOf: field) ] ] ].
	labels := (described collect: [ :each | self labelOf: each ]) asSet.
	stale := Dictionary new.
	renames keysAndValuesDo: [ :old :new | (labels includes: old) ifFalse: [ stale at: old put: new ] ].
	stale isEmpty ifFalse: [
		described do: [ :field | self rename: stale inRulesOf: field ].
		(self valueOf: #checks in: copy) ifNotNil: [ :checks |
			self
				put: (checks asArray collect: [ :check |
					(check isKindOf: Dictionary)
						ifTrue: [
							| renamed |
							renamed := check copy.
							#( #left #right ) do: [ :side |
								(self valueOf: side in: check) ifNotNil: [ :label |
									stale at: label asString trimBoth ifPresent: [ :new | self put: new at: side in: renamed ] ] ].
							renamed ]
						ifFalse: [ check ] ])
				at: #checks
				in: copy ] ].
	self put: fields at: #fields in: copy.
	^ { copy. stale }
]

{ #category : 'private' }
AXPLDomain class >> keyOf: aField [
	"L'identifiant donné à ce champ, ou nil."
	^ ((self valueOf: #key in: aField) ifNil: [ '' ]) asString trimBoth ifEmpty: [ nil ]
]

{ #category : 'private' }
AXPLDomain class >> labelOf: aField [
	^ ((self valueOf: #label in: aField) ifNil: [ '' ]) asString trimBoth
]

{ #category : 'private' }
AXPLDomain class >> put: aValue at: aKey in: aDictionary [
	"Écrit sous la clé déjà employée (String en JSON, Symbol en STON)."
	(aDictionary includesKey: aKey asString)
		ifTrue: [ aDictionary at: aKey asString put: aValue ]
		ifFalse: [ aDictionary at: aKey asSymbol put: aValue ]
]

{ #category : 'private' }
AXPLDomain class >> rename: aDictionary inRulesOf: aField [
	"Les règles de ce champ qui citent un ancien libellé (aDictionary :
	ancien -> nouveau) citent le nouveau : sa condition, sa formule, ses
	recopies vers ce document."
	(self valueOf: #condition in: aField) ifNotNil: [ :condition |
		(condition isKindOf: Dictionary) ifTrue: [
			(self valueOf: #field in: condition) ifNotNil: [ :label |
				aDictionary at: label asString trimBoth ifPresent: [ :new |
					| renamed |
					renamed := condition copy.
					self put: new at: #field in: renamed.
					self put: renamed at: #condition in: aField ] ] ] ].
	((self valueOf: #type in: aField) = 'computed' and: [ (self valueOf: #formula in: aField) isString ]) ifTrue: [
		self
			put: (AXPLFormula source: (self valueOf: #formula in: aField) renaming: aDictionary)
			at: #formula
			in: aField ].
	(self valueOf: #copies in: aField) ifNotNil: [ :copies |
		self
			put: (copies asArray collect: [ :each |
				(each isKindOf: Dictionary)
					ifTrue: [
						| renamed |
						renamed := each copy.
						(self valueOf: #to in: each) ifNotNil: [ :label |
							aDictionary at: label asString trimBoth ifPresent: [ :new | self put: new at: #to in: renamed ] ].
						renamed ]
					ifFalse: [ each ] ])
			at: #copies
			in: aField ]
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
	(aDescription isKindOf: AXPLMultipleChoiceDescription) ifTrue: [ ^ 'multiselect' ].
	(aDescription isKindOf: AXPLDateTimeDescription) ifTrue: [ ^ 'datetime' ].
	((aDescription isKindOf: SRNumberDescription) and: [ aDescription propertyAt: #axplInteger ifAbsent: [ false ] ])
		ifTrue: [ ^ 'integer' ].
	(aDescription isKindOf: AXPLTableDescription) ifTrue: [ ^ 'table' ].
	(aDescription isKindOf: AXPLComputedDescription) ifTrue: [ ^ 'computed' ].
	(aDescription isKindOf: AXPLReferenceDescription) ifTrue: [ ^ 'reference' ].
	(aDescription isKindOf: AXPLAttachmentDescription) ifTrue: [ ^ aDescription attachmentKind ].
	(aDescription isKindOf: AXPLMoneyDescription) ifTrue: [ ^ 'money' ].
	(aDescription isKindOf: AXPLEmailDescription) ifTrue: [ ^ 'email' ].
	(aDescription isKindOf: AXPLPhoneDescription) ifTrue: [ ^ 'phone' ].
	(aDescription isKindOf: AXPLIdentifierDescription) ifTrue: [ ^ 'identifier' ].
	(aDescription isKindOf: SRMemoDescription) ifTrue: [ ^ 'longtext' ].
	(aDescription isKindOf: SRSingleOptionDescription) ifTrue: [ ^ 'select' ].
	(aDescription isKindOf: SRBooleanDescription) ifTrue: [ ^ 'boolean' ].
	(aDescription isKindOf: SRDateDescription) ifTrue: [ ^ 'date' ].
	(aDescription isKindOf: SRNumberDescription) ifTrue: [ ^ 'number' ].
	^ 'string'
]

{ #category : 'types' }
AXPLDomain class >> types [
	^ #( 'string' 'number' 'integer' 'boolean' 'date' 'datetime' 'select' 'multiselect' 'table' 'computed' 'reference'
		'longtext' 'money' 'email' 'phone' 'identifier' 'file' 'image' 'signature' )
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
		at: #checks put: (self checks collect: [ :each | each copy ]) asArray;
		at: #hiddenSections put: self hiddenSections asArray;
		at: #publication put: (publication ifNotNil: [ :each | each copy ]);
		yourself
]

{ #category : 'versions' }
AXPLDomain >> content [
	"La description sans sa publication : ce que l'empreinte protège."
	^ self asDictionary
		removeKey: #publication;
		yourself
]

{ #category : 'versions' }
AXPLDomain >> contentHash [
	^ self class sha256Of: self content
]

{ #category : 'versions' }
AXPLDomain >> isIntact [
	"EX-08-02 : vrai si le contenu est celui que son empreinte a scellé
	(ou s'il n'a jamais été publié)."
	^ publication isNil or: [ (publication at: #sha256 ifAbsent: [ nil ]) = self contentHash ]
]

{ #category : 'versions' }
AXPLDomain >> publication [
	"EX-08-01 et 08-02 : numéro de version, date, auteur, note et empreinte
	SHA-256, ou nil pour un domaine jamais publié (ou d'avant EX-08)."
	^ publication
]

{ #category : 'versions' }
AXPLDomain >> publish: aNumber at: aTimestampOrNil by: aLoginOrNil name: aNameOrNil note: aNoteOrNil [
	"Scelle cette description comme version aNumber : son empreinte est
	calculée maintenant, sur son contenu (identifiant compris)."
	publication := Dictionary new
		at: #number put: aNumber;
		at: #at put: aTimestampOrNil;
		at: #by put: aLoginOrNil;
		at: #byName put: aNameOrNil;
		at: #note put: ((aNoteOrNil isString and: [ aNoteOrNil trimBoth notEmpty ])
			ifTrue: [ aNoteOrNil trimBoth first: (aNoteOrNil trimBoth size min: 500) ]
			ifFalse: [ nil ]);
		at: #sha256 put: self contentHash;
		yourself
]

{ #category : 'versions' }
AXPLDomain >> setPublication: aDictionaryOrNil [
	"Lue telle quelle : isIntact dira si le contenu lui correspond encore."
	publication := (aDictionaryOrNil isKindOf: Dictionary) ifTrue: [
		| at |
		at := [ :key | self class valueOf: key in: aDictionaryOrNil ].
		Dictionary new
			at: #number put: (at value: #number);
			at: #at put: (at value: #at);
			at: #by put: (at value: #by);
			at: #byName put: (at value: #byName);
			at: #note put: (at value: #note);
			at: #sha256 put: (at value: #sha256);
			yourself ]
]

{ #category : 'versions' }
AXPLDomain >> version [
	"Le numéro de cette version, ou nil."
	^ publication ifNotNil: [ :each | each at: #number ]
]

{ #category : 'building' }
AXPLDomain >> descriptionForAXPL [
	"Les descriptions SimpleRene du domaine, neuves à chaque appel (comme
	celles d'une classe décrite). La valeur d'un champ est rangée dans les
	propriétés de l'AXPLRecord, sous une clé tirée de son libellé : elle
	reste à sa place si l'ordre des champs change."
	| container computed |
	container := SRPriorityContainer new label: title.
	computed := OrderedCollection new.
	fields doWithIndex: [ :field :index |
		| description key |
		description := (self class descriptionClassFor: (field at: #type)) new.
		(field at: #type) = 'select' ifTrue: [ description options: (field at: #options) ].
		(field at: #type) = 'multiselect' ifTrue: [ description options: (field at: #options) ].
		(field at: #type) = 'integer' ifTrue: [
			description
				propertyAt: #axplInteger put: true;
				addCondition: [ :v | v isNil or: [ v isInteger ] ] labelled: 'Un nombre entier est attendu.' ].
		"M04 : identifiant technique stable, description, largeur ; un champ
		inactif, ou dans une section masquée, n'est ni affiché ni vérifié."
		description
			propertyAt: #axplKey put: (field at: #key ifAbsent: [ field at: #label ]);
			propertyAt: #axplWidth put: (field at: #width ifAbsent: [ 'normal' ]);
			propertyAt: #axplFieldActive put: (field at: #active ifAbsent: [ true ]).
		(field at: #description ifAbsent: [ nil ]) ifNotNil: [ :text | description propertyAt: #axplDescription put: text ].
		(((field at: #active ifAbsent: [ true ]) = false) or: [ self hiddenSections includes: (field at: #section) ])
			ifTrue: [ description propertyAt: #axplInactive put: true ].
		"Étape D : devise d'un montant, masque d'un identifiant, sorte de fichier."
		(field at: #type) = 'money' ifTrue: [ description currency: (field at: #currency) ].
		(field at: #type) = 'identifier' ifTrue: [ description mask: (field at: #mask) ].
		(AXPLAttachment kinds includes: (field at: #type)) ifTrue: [ description attachmentKind: (field at: #type) ].
		((field at: #type) = 'computed' and: [ (field at: #currency) notNil ]) ifTrue: [
			description propertyAt: #axplCurrency put: (field at: #currency) ].
		(field at: #type) = 'reference' ifTrue: [
			description
				target: (field at: #reference);
				display: (field at: #display);
				copies: ((field at: #copies) collect: [ :copy | copy copy ]);
				link: (field at: #link ifAbsent: [ 'copie' ]);
				multiple: (field at: #multiple ifAbsent: [ false ]) ].
		(field at: #type) = 'table' ifTrue: [
			description columns: ((field at: #columns) collect: [ :column |
				| copy |
				copy := column copy.
				copy at: #formula put: ((column at: #type) = 'computed'
					ifTrue: [ AXPLFormula parse: (column at: #formula) ]
					ifFalse: [ nil ]).
				copy ]) ].
		key := ('domaine:' , (field at: #label)) asSymbol.
		description
			label: (field at: #label);
			accessor: ((field at: #type) = 'computed'
				ifTrue: [
					computed add: description.
					description formula: (AXPLFormula parse: (field at: #formula)).
					SRPluggableAccessor
						read: [ :model | description valueFor: model ]
						write: [ :model :value | "calculé : rien à écrire" ] ]
				ifFalse: [
					SRPluggableAccessor
						read: [ :model | model properties at: key ifAbsent: [ nil ] ]
						write: [ :model :value | model properties at: key put: value ] ]);
			priority: index * 10;
			level: (field at: #level) asSymbol;
			section: (field at: #section).
		(field at: #required) ifTrue: [ description beRequired ].
		"M08 : longueurs, intervalles ; la condition et l'unicité sont
		vérifiées par le serveur (elles regardent d'autres champs ou
		d'autres dossiers)."
		self addRulesOf: field to: description.
		"Étape C : valeur par défaut, numérotation, verrouillage (lus par le
		serveur à la création d'un dossier et à chaque saisie)."
		(field at: #default ifAbsent: [ nil ]) ifNotNil: [ :value | description propertyAt: #axplDefault put: value ].
		(field at: #numbering ifAbsent: [ nil ]) ifNotNil: [ :format | description propertyAt: #axplNumbering put: format ].
		(field at: #locked ifAbsent: [ false ]) ifTrue: [ description propertyAt: #axplLocked put: true ].
		(field at: #explanations) isEmpty ifFalse: [
			description explanation: (self explanationsWithSymbols: (field at: #explanations)) ].
		container add: description ].
	"Les calculs trouvent les champs qu'ils citent dans le formulaire."
	computed do: [ :each | each container: container ].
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
		at: #columns put: (((at value: #columns) ifNil: [ #() ]) collect: [ :each | self normalizedColumn: each ]) asArray;
		at: #formula put: (((at value: #formula) ifNil: [ '' ]) asString trimBoth ifEmpty: [ nil ]);
		at: #default put: (self normalizedDefault: (at value: #default));
		at: #numbering put: (((at value: #numbering) ifNil: [ '' ]) asString trimBoth ifEmpty: [ nil ]);
		at: #locked put: (at value: #locked) = true;
		at: #reference put: (((at value: #reference) ifNil: [ '' ]) asString trimBoth ifEmpty: [ nil ]);
		at: #display put: ((((at value: #display) ifNil: [ #() ])
			collect: [ :each | each asString trimBoth ]) reject: [ :each | each isEmpty ]) asArray;
		at: #copies put: (self normalizedCopies: (at value: #copies));
		at: #link put: (((at value: #link) ifNil: [ 'copie' ]) asString trimBoth ifEmpty: [ 'copie' ]);
		at: #multiple put: (at value: #multiple) = true;
		at: #currency put: (self normalizedCurrency: (at value: #currency));
		at: #mask put: (((at value: #mask) ifNil: [ '' ]) asString trimBoth ifEmpty: [ nil ]);
		at: #minLength put: (self normalizedBound: (at value: #minLength));
		at: #maxLength put: (self normalizedBound: (at value: #maxLength));
		at: #min put: (self normalizedBound: (at value: #min));
		at: #max put: (self normalizedBound: (at value: #max));
		at: #unique put: (at value: #unique) = true;
		at: #condition put: (self normalizedCondition: (at value: #condition));
		at: #key put: ((((at value: #key) ifNil: [ '' ]) asString trimBoth) ifEmpty: [ label ]);
		at: #description put: ((((at value: #description) ifNil: [ '' ]) asString trimBoth) ifEmpty: [ nil ]);
		at: #width put: ((at value: #width) = 'large' ifTrue: [ 'large' ] ifFalse: [ 'normal' ]);
		at: #active put: (at value: #active) ~= false;
		yourself
]

{ #category : 'private' }
AXPLDomain >> normalizedCurrency: aValue [
	"Un code de devise en majuscules (« mga » -> 'MGA'), ou nil."
	aValue ifNil: [ ^ nil ].
	^ aValue asString trimBoth asUppercase ifEmpty: [ nil ]
]

{ #category : 'private' }
AXPLDomain >> normalizedCopies: aCollection [
	"Les recopies d'une référence : des paires #from (champ de la fiche
	citée) -> #to (champ de ce document) ; une paire incomplète est ignorée."
	^ (((aCollection ifNil: [ #() ]) collect: [ :each |
		Dictionary new
			at: #from put: ((self class valueOf: #from in: each) ifNil: [ '' ]) asString trimBoth;
			at: #to put: ((self class valueOf: #to in: each) ifNil: [ '' ]) asString trimBoth;
			yourself ])
		reject: [ :each | (each at: #from) isEmpty or: [ (each at: #to) isEmpty ] ]) asArray
]

{ #category : 'private' }
AXPLDomain >> normalizedDefault: aValue [
	"Une valeur par défaut reçue du web : texte nettoyé (vide : aucune),
	nombre ou booléen tels quels."
	aValue isString ifTrue: [ ^ aValue trimBoth ifEmpty: [ nil ] ].
	^ aValue
]

{ #category : 'private' }
AXPLDomain >> normalizedColumn: aDictionary [
	| at |
	at := [ :key | self class valueOf: key in: aDictionary ].
	^ Dictionary new
		at: #label put: ((at value: #label) ifNil: [ '' ]) asString trimBoth;
		at: #type put: ((at value: #type) ifNil: [ 'string' ]) asString;
		at: #options put: ((((at value: #options) ifNil: [ #() ])
			collect: [ :each | each asString trimBoth ]) reject: [ :each | each isEmpty ]) asArray;
		at: #formula put: (((at value: #formula) ifNil: [ '' ]) asString trimBoth ifEmpty: [ nil ]);
		at: #currency put: (self normalizedCurrency: (at value: #currency));
		yourself
]

{ #category : 'validating' }
AXPLDomain >> validateColumnsOf: aField [
	"Un tableau : 1 à 12 colonnes nommées, de types connus ; une colonne
	calculée ne cite que des colonnes nombre ou calcul placées avant elle."
	| label columns seen |
	label := aField at: #label.
	columns := aField at: #columns.
	columns isEmpty ifTrue: [ Error signal: 'Le tableau « ' , label , ' » doit avoir au moins une colonne.' ].
	columns size > 12 ifTrue: [ Error signal: 'Le tableau « ' , label , ' » a au plus 12 colonnes.' ].
	seen := OrderedCollection new.
	columns doWithIndex: [ :column :index |
		| name |
		name := column at: #label.
		name isEmpty ifTrue: [
			Error signal: 'La colonne n° ' , index printString , ' du tableau « ' , label , ' » n''a pas de nom.' ].
		(seen anySatisfy: [ :each | (each at: #label) = name ]) ifTrue: [
			Error signal: 'Le tableau « ' , label , ' » a deux colonnes « ' , name , ' ».' ].
		(#( 'string' 'number' 'money' 'date' 'select' 'computed' ) includes: (column at: #type)) ifFalse: [
			Error signal: 'Type inconnu pour la colonne « ' , name , ' » : ' , (column at: #type) , '.' ].
		((column at: #type) = 'select' and: [ (column at: #options) isEmpty ]) ifTrue: [
			Error signal: 'La colonne « ' , name , ' » doit proposer au moins un choix.' ].
		"Étape D : une colonne Montant a une devise (Ariary par défaut) ; une
		colonne calculée peut en avoir une ; les autres, non."
		(column at: #type) = 'money' ifTrue: [
			column at: #currency put: ((column at: #currency) ifNil: [ AXPLCurrency default ]) ].
		(#( 'money' 'computed' ) includes: (column at: #type)) ifFalse: [ column at: #currency put: nil ].
		(column at: #currency) ifNotNil: [ :code |
			(AXPLCurrency isKnown: code) ifFalse: [
				Error signal: 'Devise inconnue pour la colonne « ' , name , ' » : ' , code , '.' ] ].
		(column at: #type) = 'computed' ifTrue: [
			(column at: #formula) ifNil: [
				Error signal: 'La colonne calculée « ' , name , ' » n''a pas de formule.' ].
			(AXPLFormula parse: (column at: #formula)) references do: [ :reference |
				reference isString ifFalse: [
					Error signal: 'La colonne « ' , name , ' » ne peut citer que des colonnes de la même ligne.' ].
				(seen
					detect: [ :each | (each at: #label) = reference ]
					ifNone: [
						Error signal: 'La colonne « ' , name , ' » cite [' , reference ,
							'] : ce doit être une colonne placée avant elle.' ]) ifNotNil: [ :cited |
					(#( 'number' 'integer' 'money' 'computed' ) includes: (cited at: #type)) ifFalse: [
						Error signal: 'La colonne « ' , name , ' » cite [' , reference , '], qui n''est pas un nombre.' ] ] ] ].
		seen add: column ]
]

{ #category : 'validating' }
AXPLDomain >> validateOptionsOf: aField [
	"Valeur par défaut du bon type ; numérotation seulement pour un texte,
	au format valide (AXPLNumbering) ; un numéro ne se modifie plus."
	| label type default |
	label := aField at: #label.
	type := aField at: #type.
	default := aField at: #default.
	default ifNotNil: [
		(#( 'table' 'computed' 'password' 'reference' 'file' 'image' 'signature' ) includes: type) ifTrue: [
			Error signal: 'Le champ « ' , label , ' » ne peut pas avoir de valeur par défaut.' ].
		((#( 'number' 'integer' 'money' ) includes: type) and: [ default isNumber not ]) ifTrue: [
			Error signal: 'La valeur par défaut de « ' , label , ' » doit être un nombre.' ].
		(type = 'integer' and: [ default isInteger not ]) ifTrue: [
			Error signal: 'La valeur par défaut de « ' , label , ' » doit être un nombre entier.' ].
		(#( 'datetime' 'multiselect' ) includes: type) ifTrue: [
			Error signal: 'Le champ « ' , label , ' » ne peut pas avoir de valeur par défaut.' ].
		(type = 'boolean' and: [ (#( true false ) includes: default) not ]) ifTrue: [
			Error signal: 'La valeur par défaut de « ' , label , ' » doit être oui ou non.' ].
		(type = 'select' and: [ ((aField at: #options) includes: default) not ]) ifTrue: [
			Error signal: 'La valeur par défaut de « ' , label , ' » doit être l''un des choix de la liste.' ].
		(type = 'date' and: [ default ~= 'today' and: [ (self class dateFrom: default) isNil ] ]) ifTrue: [
			Error signal: 'La valeur par défaut de « ' , label , ' » doit être la date du jour ou une date AAAA-MM-JJ.' ].
		((#( 'string' 'longtext' 'email' 'phone' 'identifier' ) includes: type) and: [ default isString not ]) ifTrue: [
			Error signal: 'La valeur par défaut de « ' , label , ' » doit être un texte.' ] ].
	(aField at: #numbering) ifNotNil: [ :format |
		type = 'string' ifFalse: [
			Error signal: 'Seul un champ Texte se numérote automatiquement (« ' , label , ' »).' ].
		AXPLNumbering format: format.
		"Un numéro attribué ne se change plus."
		aField at: #locked put: true ].
	((#( 'table' 'computed' ) includes: type) and: [ aField at: #locked ]) ifTrue: [
		aField at: #locked put: false ]
]

{ #category : 'validating' }
AXPLDomain >> validateReference: aField [
	"Une référence nomme le document cité ; elle recopie dans des champs
	de ce document qui se saisissent (ni tableau, ni calcul, ni autre
	référence), chacun une seule fois. Que le document cité existe et
	ait ces champs, seul le serveur peut le vérifier."
	| label targets |
	label := aField at: #label.
	(aField at: #reference) ifNil: [
		Error signal: 'La référence « ' , label , ' » doit nommer le document cité.' ].
	(aField at: #reference) size > 80 ifTrue: [
		Error signal: 'Le document cité par « ' , label , ' » a un nom trop long.' ].
	(aField at: #display) size > 6 ifTrue: [
		Error signal: 'La référence « ' , label , ' » affiche au plus 6 champs.' ].
	(aField at: #copies) size > 20 ifTrue: [
		Error signal: 'La référence « ' , label , ' » recopie au plus 20 champs.' ].
	"M07 : copie historique ou lien dynamique ; une ou plusieurs fiches."
	(#( 'copie' 'dynamique' ) includes: (aField at: #link ifAbsent: [ 'copie' ])) ifFalse: [
		Error signal: 'La référence « ' , label , ' » : lien « ' , (aField at: #link) asString ,
			' » inconnu (copie ou dynamique).' ].
	((aField at: #multiple ifAbsent: [ false ]) and: [ (aField at: #copies) notEmpty ]) ifTrue: [
		Error signal: 'La référence « ' , label , ' » cite plusieurs fiches : elle ne recopie rien (de laquelle ?).' ].
	targets := Set new.
	(aField at: #copies) do: [ :copy |
		| to field |
		to := copy at: #to.
		field := fields
			detect: [ :each | (each at: #label) = to ]
			ifNone: [ Error signal: 'La référence « ' , label , ' » recopie dans « ' , to , ' », qui n''existe pas.' ].
		(#( 'table' 'computed' 'reference' 'file' 'image' 'signature' ) includes: (field at: #type)) ifTrue: [
			Error signal: 'La référence « ' , label , ' » ne peut pas recopier dans « ' , to , ' » (tableau, calcul, référence, fichier, image ou signature).' ].
		(field at: #numbering) ifNotNil: [
			Error signal: 'La référence « ' , label , ' » ne peut pas recopier dans le numéro « ' , to , ' ».' ].
		(targets includes: to) ifTrue: [
			Error signal: 'La référence « ' , label , ' » recopie deux fois dans « ' , to , ' ».' ].
		targets add: to ]
]

{ #category : 'converting' }
AXPLDomain class >> dateFrom: aValue [
	"Une date AAAA-MM-JJ, ou nil."
	| parts |
	aValue isString ifFalse: [ ^ nil ].
	parts := (aValue first: (10 min: aValue size)) substrings: '-'.
	parts size = 3 ifFalse: [ ^ nil ].
	^ [ Date year: parts first asNumber month: parts second asNumber day: parts third asNumber ]
		on: Error
		do: [ nil ]
]

{ #category : 'validating' }
AXPLDomain >> validateFormulas [
	"Chaque calcul cite des champs nombre ou calcul qui existent, ou des
	colonnes nombre ou calcul d'un tableau ; et aucun calcul ne dépend de
	lui-même, même par un détour."
	| byLabel dependencies |
	byLabel := Dictionary new.
	fields do: [ :each | byLabel at: (each at: #label) put: each ].
	dependencies := Dictionary new.
	fields do: [ :field |
		(field at: #type) = 'computed' ifTrue: [
			| label uses |
			label := field at: #label.
			(field at: #formula) ifNil: [ Error signal: 'Le calcul « ' , label , ' » n''a pas de formule.' ].
			uses := OrderedCollection new.
			(AXPLFormula parse: (field at: #formula)) references do: [ :reference |
				reference isString
					ifTrue: [
						| cited |
						cited := byLabel at: reference ifAbsent: [
							Error signal: 'Le calcul « ' , label , ' » cite [' , reference , '] : ce champ n''existe pas.' ].
						(#( 'number' 'integer' 'money' 'computed' ) includes: (cited at: #type)) ifFalse: [
							Error signal: 'Le calcul « ' , label , ' » cite [' , reference , '], qui n''est pas un nombre.' ].
						uses add: reference ]
					ifFalse: [
						| table column |
						table := byLabel at: reference key ifAbsent: [
							Error signal: 'Le calcul « ' , label , ' » cite [' , reference key , '] : ce tableau n''existe pas.' ].
						(table at: #type) = 'table' ifFalse: [
							Error signal: 'Le calcul « ' , label , ' » cite [' , reference key , '].[…], qui n''est pas un tableau.' ].
						column := (table at: #columns)
							detect: [ :each | (each at: #label) = reference value ]
							ifNone: [
								Error signal: 'Le calcul « ' , label , ' » cite [' , reference key , '].[' , reference value ,
									'] : cette colonne n''existe pas.' ].
						(#( 'number' 'integer' 'money' 'computed' ) includes: (column at: #type)) ifFalse: [
							Error signal: 'Le calcul « ' , label , ' » cite la colonne [' , reference value , '], qui n''est pas un nombre.' ] ] ].
			dependencies at: label put: uses ] ].
	dependencies keysDo: [ :label | self checkNoLoopFrom: label in: dependencies path: OrderedCollection new ]
]

{ #category : 'validating' }
AXPLDomain >> checkNoLoopFrom: aLabel in: aDictionary path: aPath [
	(aPath includes: aLabel) ifTrue: [
		Error signal: 'Les calculs forment une boucle : ' , (' → ' join: (aPath copyWith: aLabel)) , '.' ].
	(aDictionary at: aLabel ifAbsent: [ #() ]) do: [ :each |
		self checkNoLoopFrom: each in: aDictionary path: (aPath copyWith: aLabel) ]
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
		((#( 'select' 'multiselect' ) includes: (field at: #type)) and: [ (field at: #options) isEmpty ]) ifTrue: [
			Error signal: 'La liste « ' , label , ' » doit proposer au moins un choix.' ].
		((field at: #description) notNil and: [ (field at: #description) size > 300 ]) ifTrue: [
			Error signal: 'La description de « ' , label , ' » est trop longue (300 caractères au plus).' ].
		(field at: #type) = 'table' ifTrue: [ self validateColumnsOf: field ].
		(field at: #type) = 'reference' ifTrue: [ self validateReference: field ].
		self validateFormatOf: field.
		self validateOptionsOf: field.
		self validateRulesOf: field.
		"Un calcul ne se saisit pas : il n'est jamais obligatoire."
		(field at: #type) = 'computed' ifTrue: [ field at: #required put: false ] ].
	self ensureUniqueKeys.
	self validateFormulas.
	self validateConditions.
	self validateChecks
]

{ #category : 'validating' }
AXPLDomain >> ensureUniqueKeys [
	"M04 et EX-04-03 : chaque champ a un identifiant technique, attribué à
	sa création (aléatoire, voir keyed:replacing:) et gardé quand on le
	renomme ; deux champs n'ont jamais le même. Une description plus
	ancienne, sans identifiant, prend le libellé du champ ; un doublon
	reçoit un suffixe."
	| seen |
	seen := Set new.
	fields do: [ :field |
		| key count |
		key := (field at: #key) truncateTo: 80.
		count := 1.
		[ seen includes: key ] whileTrue: [
			count := count + 1.
			key := ((field at: #key) truncateTo: 74) , ' (' , count printString , ')' ].
		field at: #key put: key.
		seen add: key ]
]

{ #category : 'accessing' }
AXPLDomain >> hiddenSections [
	"M04 : les sections masquées ; leurs champs ne sont ni affichés ni vérifiés."
	^ hiddenSections ifNil: [ #() ]
]

{ #category : 'private' }
AXPLDomain >> setHiddenSections: aCollection [
	hiddenSections := (((aCollection ifNil: [ #() ]) collect: [ :each | each asString trimBoth ])
		reject: [ :each | each isEmpty ]) asSet asSortedCollection asArray.
	hiddenSections size > 50 ifTrue: [ Error signal: 'Au plus 50 sections masquées.' ]
]

{ #category : 'converting' }
AXPLDomain >> renamesTo: anAXPLDomain [
	"M04 : ancien libellé -> nouveau, pour chaque champ renommé (même
	identifiant technique, autre libellé) : les valeurs d'un dossier le
	suivent."
	| renames |
	renames := Dictionary new.
	fields do: [ :old |
		(anAXPLDomain fields detect: [ :new | (new at: #key) = (old at: #key) ] ifNone: [ nil ]) ifNotNil: [ :new |
			(new at: #label) = (old at: #label) ifFalse: [ renames at: (old at: #label) put: (new at: #label) ] ] ].
	^ renames
]

{ #category : 'validating' }
AXPLDomain >> validateFormatOf: aField [
	"Étape D : un montant a une devise connue (l'Ariary par défaut), un
	calcul peut en avoir une ; un identifiant a un masque valide
	(AXPLIdentifierDescription). Ailleurs, devise et masque sont retirés."
	| label type |
	label := aField at: #label.
	type := aField at: #type.
	type = 'money' ifTrue: [
		aField at: #currency put: ((aField at: #currency) ifNil: [ AXPLCurrency default ]) ].
	(#( 'money' 'computed' ) includes: type) ifFalse: [ aField at: #currency put: nil ].
	(aField at: #currency) ifNotNil: [ :code |
		(AXPLCurrency isKnown: code) ifFalse: [
			Error signal: 'Devise inconnue pour « ' , label , ' » : ' , code , '.' ] ].
	type = 'identifier'
		ifTrue: [
			(aField at: #mask) ifNil: [
				Error signal: 'L''identifiant « ' , label , ' » doit avoir un format (par exemple 0000000000).' ].
			(AXPLIdentifierDescription isValidMask: (aField at: #mask)) ifFalse: [
				Error signal: 'Format invalide pour « ' , label , ' » : 0 pour un chiffre, A pour une lettre, * pour l''un ou l''autre, et entre eux des espaces, tirets, points ou / (40 caractères au plus).' ] ]
		ifFalse: [ aField at: #mask put: nil ]
]

{ #category : 'rules' }
AXPLDomain class >> checkOperators [
	"M08 : comparer deux champs (dates, nombres, montants, calculs)."
	^ #( '<' '<=' '=' '!=' '>=' '>' )
]

{ #category : 'rules' }
AXPLDomain class >> conditionOperators [
	^ #( 'rempli' 'vide' 'egal' 'different' )
]

{ #category : 'rules' }
AXPLDomain class >> frenchDate: aDate [
	"JJ/MM/AAAA."
	^ (aDate dayOfMonth printPaddedWith: $0 to: 2) , '/' , (aDate monthIndex printPaddedWith: $0 to: 2) , '/' , aDate year printString
]

{ #category : 'rules' }
AXPLDomain class >> frenchNumber: aNumber [
	^ aNumber isInteger
		ifTrue: [ aNumber printString ]
		ifFalse: [ aNumber printString copyReplaceAll: '.' with: ',' ]
]

{ #category : 'rules' }
AXPLDomain class >> operatorTitleOf: anOperator [
	^ (Dictionary newFrom: {
		'<' -> 'avant ou plus petit que'.
		'<=' -> 'au plus égal à'.
		'=' -> 'égal à'.
		'!=' -> 'différent de'.
		'>=' -> 'au moins égal à'.
		'>' -> 'après ou plus grand que' }) at: anOperator ifAbsent: [ anOperator ]
]

{ #category : 'rules' }
AXPLDomain class >> textTypes [
	^ #( 'string' 'longtext' 'email' 'phone' )
]

{ #category : 'rules' }
AXPLDomain class >> comparableTypes [
	^ #( 'number' 'integer' 'money' 'computed' 'date' )
]

{ #category : 'rules' }
AXPLDomain >> addRulesOf: aField to: aDescription [
	"Des conditions SimpleRene déclaratives (jamais de code fourni par
	l'utilisateur) : longueur d'un texte, intervalle d'un nombre ou d'une
	date. Une valeur vide passe : c'est « obligatoire » qui la refuse."
	| rules |
	rules := Dictionary new.
	(aField at: #minLength) ifNotNil: [ :n |
		rules at: #minLength put: n.
		aDescription
			addCondition: [ :v | (v isString and: [ v notEmpty ]) not or: [ v size >= n ] ]
			labelled: 'Au moins ' , n printString , ' caractère' , (n > 1 ifTrue: [ 's' ] ifFalse: [ '' ]) , '.' ].
	(aField at: #maxLength) ifNotNil: [ :n |
		rules at: #maxLength put: n.
		aDescription
			addCondition: [ :v | v isString not or: [ v size <= n ] ]
			labelled: 'Au plus ' , n printString , ' caractère' , (n > 1 ifTrue: [ 's' ] ifFalse: [ '' ]) , '.' ].
	(aField at: #min) ifNotNil: [ :bound |
		rules at: #min put: bound.
		(aField at: #type) = 'date'
			ifTrue: [
				| date |
				date := self class dateFrom: bound.
				aDescription
					addCondition: [ :v | (v isKindOf: Date) not or: [ v >= date ] ]
					labelled: 'La date doit être le ' , (self class frenchDate: date) , ' ou après.' ]
			ifFalse: [
				aDescription
					addCondition: [ :v | v isNumber not or: [ v >= bound ] ]
					labelled: 'La valeur doit être au moins ' , (self class frenchNumber: bound) , '.' ] ].
	(aField at: #max) ifNotNil: [ :bound |
		rules at: #max put: bound.
		(aField at: #type) = 'date'
			ifTrue: [
				| date |
				date := self class dateFrom: bound.
				aDescription
					addCondition: [ :v | (v isKindOf: Date) not or: [ v <= date ] ]
					labelled: 'La date doit être le ' , (self class frenchDate: date) , ' ou avant.' ]
			ifFalse: [
				aDescription
					addCondition: [ :v | v isNumber not or: [ v <= bound ] ]
					labelled: 'La valeur doit être au plus ' , (self class frenchNumber: bound) , '.' ] ].
	(aField at: #unique) ifTrue: [ rules at: #unique put: true ].
	rules isEmpty ifFalse: [ aDescription propertyAt: #axplRules put: rules ].
	(aField at: #condition) ifNotNil: [ :condition |
		aDescription propertyAt: #axplCondition put: condition copy ]
]

{ #category : 'accessing' }
AXPLDomain >> checks [
	"M08 : les contrôles de cohérence entre champs ({left. op. right.
	message}), par exemple « Date de fin » >= « Date de début »."
	^ checks ifNil: [ #() ]
]

{ #category : 'accessing' }
AXPLDomain >> fieldLabelled: aLabel [
	^ fields detect: [ :each | (each at: #label) = aLabel ] ifNone: [ nil ]
]

{ #category : 'private' }
AXPLDomain >> normalizedBound: aValue [
	"Une borne : un nombre, une date AAAA-MM-JJ (texte), ou nil. Un texte
	qui n'est ni l'un ni l'autre est gardé tel quel, pour être refusé
	clairement par validateRulesOf:."
	| text |
	aValue ifNil: [ ^ nil ].
	aValue isNumber ifTrue: [ ^ aValue ].
	text := aValue asString trimBoth.
	text isEmpty ifTrue: [ ^ nil ].
	(self class dateFrom: text) ifNotNil: [ ^ text ].
	^ [ (text copyReplaceAll: ',' with: '.') asNumber ] on: Error do: [ :err | text ]
]

{ #category : 'private' }
AXPLDomain >> normalizedCondition: aValue [
	"{field. op. value. effect} : afficher (visible) ou rendre obligatoire
	(required) ce champ selon la valeur d'un autre ; nil si incomplète."
	| field |
	(aValue isKindOf: Dictionary) ifFalse: [ ^ nil ].
	field := ((self class valueOf: #field in: aValue) ifNil: [ '' ]) asString trimBoth.
	field isEmpty ifTrue: [ ^ nil ].
	^ Dictionary new
		at: #field put: field;
		at: #op put: (((self class valueOf: #op in: aValue) ifNil: [ 'rempli' ]) asString trimBoth ifEmpty: [ 'rempli' ]);
		at: #value put: ((self class valueOf: #value in: aValue) ifNil: [ '' ]) asString trimBoth;
		at: #effect put: (((self class valueOf: #effect in: aValue) ifNil: [ 'visible' ]) asString trimBoth ifEmpty: [ 'visible' ]);
		yourself
]

{ #category : 'private' }
AXPLDomain >> setChecks: aCollection [
	checks := ((aCollection ifNil: [ #() ]) collect: [ :each |
		| at |
		at := [ :key | ((self class valueOf: key in: each) ifNil: [ '' ]) asString trimBoth ].
		Dictionary new
			at: #left put: (at value: #left);
			at: #op put: (at value: #op);
			at: #right put: (at value: #right);
			at: #message put: ((at value: #message) ifEmpty: [ nil ]);
			yourself ]) asArray
]

{ #category : 'validating' }
AXPLDomain >> validateChecks [
	self checks size > 50 ifTrue: [ Error signal: 'Un document a au plus 50 contrôles de cohérence.' ].
	self checks do: [ :check |
		| left right |
		left := self fieldLabelled: (check at: #left).
		right := self fieldLabelled: (check at: #right).
		(left isNil or: [ right isNil ]) ifTrue: [
			Error signal: 'Contrôle de cohérence : champ inconnu (« ' , (check at: #left) , ' » ou « ' , (check at: #right) , ' »).' ].
		left == right ifTrue: [ Error signal: 'Contrôle de cohérence : « ' , (check at: #left) , ' » est comparé à lui-même.' ].
		(self class checkOperators includes: (check at: #op)) ifFalse: [
			Error signal: 'Contrôle de cohérence : comparaison inconnue « ' , (check at: #op) , ' ».' ].
		((self class comparableTypes includes: (left at: #type)) and: [ self class comparableTypes includes: (right at: #type) ])
			ifFalse: [ Error signal: 'Contrôle de cohérence : on ne compare que des dates, des nombres, des montants ou des calculs (« ' , (check at: #left) , ' », « ' , (check at: #right) , ' »).' ].
		(((left at: #type) = 'date') = ((right at: #type) = 'date')) ifFalse: [
			Error signal: 'Contrôle de cohérence : une date se compare à une date (« ' , (check at: #left) , ' », « ' , (check at: #right) , ' »).' ].
		((check at: #message) ifNil: [ '' ]) size > 200 ifTrue: [
			Error signal: 'Contrôle de cohérence : message trop long (200 caractères au plus).' ] ]
]

{ #category : 'validating' }
AXPLDomain >> validateConditions [
	fields do: [ :field |
		(field at: #condition) ifNotNil: [ :condition |
			| other label |
			label := field at: #label.
			other := self fieldLabelled: (condition at: #field).
			other ifNil: [ Error signal: 'Condition de « ' , label , ' » : champ inconnu « ' , (condition at: #field) , ' ».' ].
			other == field ifTrue: [ Error signal: 'Condition de « ' , label , ' » : un champ ne dépend pas de lui-même.' ].
			(#( 'table' 'signature' 'file' 'image' ) includes: (other at: #type)) ifTrue: [
				Error signal: 'Condition de « ' , label , ' » : « ' , (other at: #label) , ' » ne peut pas servir de condition.' ].
			(self class conditionOperators includes: (condition at: #op)) ifFalse: [
				Error signal: 'Condition de « ' , label , ' » : comparaison inconnue « ' , (condition at: #op) , ' ».' ].
			(#( 'egal' 'different' ) includes: (condition at: #op)) & (condition at: #value) isEmpty ifTrue: [
				Error signal: 'Condition de « ' , label , ' » : indiquez la valeur à comparer.' ].
			(#( 'visible' 'required' ) includes: (condition at: #effect)) ifFalse: [
				Error signal: 'Condition de « ' , label , ' » : effet inconnu « ' , (condition at: #effect) , ' ».' ].
			((field at: #type) = 'computed' and: [ (condition at: #effect) = 'required' ]) ifTrue: [
				Error signal: 'Condition de « ' , label , ' » : un calcul ne peut pas devenir obligatoire.' ] ] ]
]

{ #category : 'validating' }
AXPLDomain >> validateRulesOf: aField [
	"Longueurs pour un texte, bornes pour un nombre, un montant ou une
	date, unicité pour ce qui identifie ; ailleurs, retirées."
	| label type |
	label := aField at: #label.
	type := aField at: #type.
	(self class textTypes includes: type)
		ifTrue: [
			#( #minLength #maxLength ) do: [ :key |
				(aField at: key) ifNotNil: [ :n |
					(n isInteger and: [ n between: 0 and: 10000 ]) ifFalse: [
						Error signal: 'Longueur invalide pour « ' , label , ' » : un nombre entier entre 0 et 10000.' ] ] ].
			((aField at: #minLength) notNil and: [ (aField at: #maxLength) notNil and: [ (aField at: #minLength) > (aField at: #maxLength) ] ])
				ifTrue: [ Error signal: 'Pour « ' , label , ' », la longueur minimale dépasse la longueur maximale.' ] ]
		ifFalse: [ aField at: #minLength put: nil; at: #maxLength put: nil ].
	(#( 'number' 'integer' 'money' 'date' ) includes: type)
		ifTrue: [
			#( #min #max ) do: [ :key |
				(aField at: key) ifNotNil: [ :bound |
					type = 'date'
						ifTrue: [ (self class dateFrom: bound) ifNil: [
							Error signal: 'Borne invalide pour « ' , label , ' » : une date AAAA-MM-JJ.' ] ]
						ifFalse: [ bound isNumber ifFalse: [
							Error signal: 'Borne invalide pour « ' , label , ' » : un nombre.' ] ] ] ].
			((aField at: #min) notNil and: [ (aField at: #max) notNil ]) ifTrue: [
				| low high |
				low := type = 'date' ifTrue: [ self class dateFrom: (aField at: #min) ] ifFalse: [ aField at: #min ].
				high := type = 'date' ifTrue: [ self class dateFrom: (aField at: #max) ] ifFalse: [ aField at: #max ].
				low > high ifTrue: [ Error signal: 'Pour « ' , label , ' », le minimum dépasse le maximum.' ] ] ]
		ifFalse: [ aField at: #min put: nil; at: #max put: nil ].
	(#( 'string' 'email' 'phone' 'identifier' 'number' 'integer' ) includes: type)
		ifFalse: [ aField at: #unique put: false ]
]
