"
""Façade d'entrée du framework AXPL. Cache l'assemblage manuel de ① et Ψ
qu'un utilisateur du framework devait jusqu'ici refaire à la main à
chaque point d'intégration (AXPLFormApp, AXPLWebServer, les tests...) :
dériver le metaContainer depuis targetObject class descriptionForAXPL,
construire un AXPLFormBuilder pour filtrer par niveau, et créer UNE
instance d'AXPLReflexivityEngine par cible — jamais recréée entre les
re-rendus, comme le veut le commentaire de classe d'AXPLReflexivityEngine
lui-même (jusqu'ici un vœu pieux : rien ne l'imposait vraiment).

Ne construit PAS le visiteur à la place de l'appelant : tous les
visiteurs se créent par AXPLVisitor class >> on:level:, mais chaque cible
peut demander en plus ce qui lui est propre (AXPLSpecVisitor : un
presenter Spec2 pour ses fabriques de widgets). La façade s'arrête donc
à visibleFieldsAt:, qui renvoie une Collection de descriptions prête à
être passée à visit: sur n'importe quel AXPLVisitor concret.

💾 Sauvegarde STON (saveTo: / loadFrom:, stonString / fromStonString:) :
un dossier = la classe de l'objet, ses valeurs lues PAR LES DESCRIPTIONS
(label → valeur ; les mots de passe ne sont jamais écrits en clair), les
modifications Ψ actives (psiEngine changes) et la trace. Au chargement,
les modifications Ψ sont rejouées sur un metaContainer neuf, puis chaque
valeur est réécrite par sa description — seulement si elle est valide.
Aucun bloc n'est sérialisé : le fichier reste lisible et modifiable à la main.""
"
Class {
	#name : 'AXPLFramework',
	#superclass : 'Object',
	#instVars : [
		'targetObject',
		'metaContainer',
		'psiEngine',
		'notCarried',
		'migrations'
	],
	#category : 'AXPL-Core',
	#package : 'AXPL-Core'
}

{ #category : 'instance creation' }
AXPLFramework class >> for: anObject [
	^ self new targetObject: anObject; yourself
]

{ #category : 'accessing' }
AXPLFramework >> metaContainer [
	^ metaContainer
]

{ #category : 'accessing' }
AXPLFramework >> psiEngine [
	"Ψ — une seule instance par cible, créée une fois dans targetObject:
	et jamais recréée entre deux appels à visibleFieldsAt:."
	^ psiEngine
]

{ #category : 'accessing' }
AXPLFramework >> targetObject [
	^ targetObject
]

{ #category : 'accessing' }
AXPLFramework >> targetObject: anObject [
	targetObject := anObject.
	"Une classe décrite (descriptionForAXPL côté classe) ou un AXPLRecord,
	dont le domaine est décrit en données (AXPLDomain)."
	metaContainer := (anObject respondsTo: #axplDomain)
		ifTrue: [ anObject axplDomain descriptionForAXPL ]
		ifFalse: [ anObject class descriptionForAXPL ].
	psiEngine := AXPLReflexivityEngine new
		metaContainer: metaContainer;
		yourself
]

{ #category : 'private' }
AXPLFramework >> builderAt: aLevelSymbol [
	^ AXPLFormBuilder new
		targetObject: targetObject;
		userLevel: aLevelSymbol;
		metaContainer: metaContainer;
		yourself
]

{ #category : 'building' }
AXPLFramework >> hiddenFieldsAt: aLevelSymbol [
	"② — le complément exact de visibleFieldsAt: : les champs masqués à ce
	niveau, pour pouvoir expliquer à l'utilisateur ce qu'il ne voit pas."
	| builder |
	builder := self builderAt: aLevelSymbol.
	^ metaContainer children reject: [ :d | builder canUserSee: d ]
]

{ #category : 'building' }
AXPLFramework >> visibleFieldsAt: aLevelSymbol [
	"① — la liste filtrée de descriptions visibles à ce niveau, prête à
	être passée à visit: sur n'importe quel AXPLVisitor concret (Spec2,
	JSON, ou un futur visiteur)."
	^ (self builderAt: aLevelSymbol) build
]

{ #category : 'persistence' }
AXPLFramework class >> formatVersion [
	^ 1
]

{ #category : 'persistence' }
AXPLFramework class >> fromStonString: aString [
	"💾 Reconstruit une façade (objet + formulaire modifié par Ψ) depuis
	une sauvegarde produite par #stonString."
	^ self fromStonString: aString domains: nil
]

{ #category : 'persistence' }
AXPLFramework class >> domainOf: data in: aDictionaryOrNil [
	"Le domaine d'un dossier AXPLRecord : sa version actuelle (id ->
	AXPLDomain) s'il existe encore, sinon celle enregistrée dans le dossier."
	| saved |
	saved := AXPLDomain fromDictionary: (data
		at: #domain
		ifAbsent: [ Error signal: 'Ce dossier ne dit pas de quel domaine il est.' ]).
	aDictionaryOrNil ifNil: [ ^ saved ].
	^ aDictionaryOrNil at: saved id ifAbsent: [ saved ]
]

{ #category : 'persistence' }
AXPLFramework class >> fromStonString: aString domains: aDictionaryOrNil [
	"Comme fromStonString:, et un dossier dont le domaine est décrit en
	données (AXPLRecord) prend la version actuelle de ce domaine."
	| data class framework |
	data := [ STON fromString: aString ]
		on: Error
		do: [ :err | Error signal: 'Fichier illisible : ' , err messageText ].
	((data isKindOf: Dictionary) and: [ (data at: #format ifAbsent: [ nil ]) = 'AXPL' ])
		ifFalse: [ Error signal: 'Ce fichier n''est pas une sauvegarde AXPL.' ].
	(data at: #version ifAbsent: [ nil ]) = self formatVersion
		ifFalse: [ Error signal: 'Version de sauvegarde non prise en charge : '
			, (data at: #version ifAbsent: [ nil ]) printString ].
	class := Smalltalk globals at: (data at: #class) asSymbol ifAbsent: [ nil ].
	class == AXPLRecord ifTrue: [
		| domain saved values |
		domain := self domainOf: data in: aDictionaryOrNil.
		"M04 : un champ renommé (même identifiant technique) garde sa valeur.
		Un dossier enregistré avec les identifiants (#keys) n'en a pas besoin :
		restoreFrom: retrouve chaque champ par son identifiant."
		saved := [ AXPLDomain fromDictionary: (data at: #domain) ] on: Error do: [ nil ].
		(saved notNil and: [ saved ~~ domain and: [ (data includesKey: #keys) not ] ]) ifTrue: [
			| renames |
			renames := saved renamesTo: domain.
			renames isEmpty ifFalse: [
				values := Dictionary new.
				(data at: #values) keysAndValuesDo: [ :label :value |
					values at: (renames at: label ifAbsent: [ label ]) put: value ].
				data at: #values put: values ] ].
		framework := self for: (AXPLRecord domain: domain).
		framework restoreFrom: data.
		^ framework ].
	(class isClass and: [ class respondsTo: #descriptionForAXPL ])
		ifFalse: [ Error signal: 'Classe inconnue ou sans descriptionForAXPL : '
			, (data at: #class) printString ].
	framework := self for: class new.
	framework restoreFrom: data.
	^ framework
]

{ #category : 'persistence' }
AXPLFramework class >> loadFrom: aFileReference [
	^ self fromStonString: aFileReference asFileReference contents
]

{ #category : 'persistence' }
AXPLFramework class >> loadFrom: aFileReference domains: aDictionaryOrNil [
	^ self fromStonString: aFileReference asFileReference contents domains: aDictionaryOrNil
]

{ #category : 'accessing' }
AXPLFramework >> modelVersion [
	"EX-08-03 : la version du domaine avec laquelle ce dossier s'affiche
	(nil pour une classe décrite ou un domaine jamais publié)."
	^ (targetObject respondsTo: #axplDomain)
		ifTrue: [ targetObject axplDomain version ]
		ifFalse: [ nil ]
]

{ #category : 'persistence' }
AXPLFramework >> restoreFrom: aDictionary [
	"EX-04-03 : une valeur rangée avec l'identifiant de son champ (#keys :
	libellé -> identifiant) revient à ce champ, même renommé depuis ; elle
	ne va jamais à un autre champ qui aurait pris l'ancien libellé. Sans
	identifiant (champ Ψ, classe décrite, dossier plus ancien), par
	libellé.
	EX-08-09 : une valeur qui ne trouve plus son champ, ou que la
	description actuelle refuse, n'est jamais perdue : elle est mise de
	côté (notCarried). EX-08-08 : un passage à une autre version du
	domaine est noté, champ par champ (migrations)."
	| keys from to refused |
	psiEngine replayChanges: (aDictionary at: #psi).
	psiEngine restoreTrace: (aDictionary at: #trace).
	notCarried := ((aDictionary at: #notCarried ifAbsent: [ #() ]) ifNil: [ #() ]) asOrderedCollection.
	migrations := ((aDictionary at: #migrations ifAbsent: [ #() ]) ifNil: [ #() ]) asOrderedCollection.
	keys := aDictionary at: #keys ifAbsent: [ Dictionary new ].
	from := self savedDomainIn: aDictionary.
	to := (targetObject respondsTo: #axplDomain) ifTrue: [ targetObject axplDomain ] ifFalse: [ nil ].
	refused := Dictionary new.
	(aDictionary at: #values) keysAndValuesDo: [ :label :value |
		| desc message |
		desc := self descriptionLabelled: label key: (keys at: label ifAbsent: [ nil ]).
		message := desc
			ifNil: [ 'Champ retiré du document.' ]
			ifNotNil: [ desc validationMessageFor: value ].
		message
			ifNil: [ desc write: value to: targetObject ]
			ifNotNil: [
				refused at: label put: message.
				self
					putAside: value
					label: label
					key: (keys at: label ifAbsent: [ nil ])
					reason: message
					from: (from ifNotNil: [ :domain | domain version ])
					to: (to ifNotNil: [ :domain | domain version ]) ] ].
	(from notNil and: [ to notNil and: [ self domain: from differsFrom: to ] ]) ifTrue: [
		self putAsideDeactivatedFrom: from to: to values: (aDictionary at: #values) keys: keys.
		self noteMigrationFrom: from to: to values: (aDictionary at: #values) keys: keys refused: refused ]
]

{ #category : 'migrations' }
AXPLFramework >> putAsideDeactivatedFrom: anOldDomain to: aNewDomain values: aValuesDictionary keys: aKeysDictionary [
	"Matrice de compatibilité (désactiver un champ) : la valeur reste dans
	le dossier, et le panneau des valeurs non reprises la montre, une fois,
	au passage à la version qui le désactive."
	| oldByKey labelOfKey |
	oldByKey := Dictionary new.
	anOldDomain fields do: [ :each | oldByKey at: (each at: #key) put: each ].
	labelOfKey := Dictionary new.
	aKeysDictionary keysAndValuesDo: [ :label :key | labelOfKey at: key put: label ].
	aNewDomain fields do: [ :field |
		((field at: #active ifAbsent: [ true ]) not and: [
			(oldByKey at: (field at: #key) ifAbsent: [ nil ])
				ifNil: [ false ]
				ifNotNil: [ :old | old at: #active ifAbsent: [ true ] ] ]) ifTrue: [
			| label |
			label := labelOfKey at: (field at: #key) ifAbsent: [ (oldByKey at: (field at: #key)) at: #label ].
			aValuesDictionary at: label ifPresent: [ :value |
				(AXPLCompatibility isPresent: value) ifTrue: [
					self
						putAside: value
						label: label
						key: (field at: #key)
						reason: 'Champ désactivé : sa valeur reste gardée dans le dossier.'
						from: anOldDomain version
						to: aNewDomain version ] ] ] ]
]

{ #category : 'migrations' }
AXPLFramework >> domain: anOldDomain differsFrom: aNewDomain [
	"Deux versions numérotées se comparent par leur numéro ; sinon (un
	dossier d'avant EX-08), par leur contenu."
	(anOldDomain version notNil and: [ aNewDomain version notNil ]) ifTrue: [
		^ anOldDomain version ~= aNewDomain version ].
	^ anOldDomain contentHash ~= aNewDomain contentHash
]

{ #category : 'migrations' }
AXPLFramework >> savedDomainIn: aDictionary [
	"La description avec laquelle le dossier a été enregistré, ou nil."
	^ (aDictionary at: #domain ifAbsent: [ nil ]) ifNotNil: [ :data |
		[ AXPLDomain fromDictionary: data ] on: Error do: [ nil ] ]
]

{ #category : 'migrations' }
AXPLFramework >> putAside: aValue label: aLabel key: aKeyOrNil reason: aReason from: aFromVersion to: aToVersion [
	"EX-08-09 : une valeur non reprise, gardée telle quelle."
	notCarried add: (Dictionary new
		at: #id put: ((notCarried inject: 0 into: [ :max :each | max max: ((each at: #id ifAbsent: [ 0 ]) ifNil: [ 0 ]) ]) + 1);
		at: #label put: aLabel;
		at: #key put: aKeyOrNil;
		at: #value put: aValue;
		at: #reason put: aReason;
		at: #from put: aFromVersion;
		at: #to put: aToVersion;
		at: #at put: nil;
		at: #ignoredAt put: nil;
		at: #ignoredBy put: nil;
		at: #ignoredByName put: nil;
		yourself)
]

{ #category : 'migrations' }
AXPLFramework >> noteMigrationFrom: anOldDomain to: aNewDomain values: aValuesDictionary keys: aKeysDictionary refused: aRefusedDictionary [
	"EX-08-08 : chaque champ de l'ancienne version est repris (même
	libellé, même type), modifié (repris sous un autre libellé ou un
	autre type) ou non repris (retiré du document, ou valeur refusée).
	La migration reste en attente (#at vide) jusqu'à l'écriture du
	fichier (stampMigrationsAt:by:name:)."
	| byKey labelOfKey fields |
	byKey := Dictionary new.
	aNewDomain fields do: [ :each | byKey at: (each at: #key) put: each ].
	labelOfKey := Dictionary new.
	aKeysDictionary keysAndValuesDo: [ :label :key | labelOfKey at: key put: label ].
	fields := anOldDomain fields collect: [ :old |
		| new label result reason |
		new := byKey at: (old at: #key) ifAbsent: [ nil ].
		label := labelOfKey at: (old at: #key) ifAbsent: [ old at: #label ].
		reason := aRefusedDictionary at: label ifAbsent: [ nil ].
		(new notNil and: [ (new at: #active ifAbsent: [ true ]) not and: [ old at: #active ifAbsent: [ true ] ] ]) ifTrue: [
			reason := 'Champ désactivé : sa valeur reste gardée dans le dossier.' ].
		result := (new isNil or: [ reason notNil ])
			ifTrue: [ 'non repris' ]
			ifFalse: [
				((new at: #label) = (old at: #label) and: [ (new at: #type) = (old at: #type) ])
					ifTrue: [ 'repris' ]
					ifFalse: [ 'modifié' ] ].
		Dictionary new
			at: #key put: (old at: #key);
			at: #label put: (old at: #label);
			at: #newLabel put: (new ifNotNil: [ :each | each at: #label ]);
			at: #type put: (old at: #type);
			at: #newType put: (new ifNotNil: [ :each | each at: #type ]);
			at: #result put: result;
			at: #reason put: (new ifNil: [ 'Champ retiré du document.' ] ifNotNil: [ reason ]);
			at: #hadValue put: (aValuesDictionary includesKey: label);
			yourself ].
	migrations add: (Dictionary new
		at: #from put: anOldDomain version;
		at: #to put: aNewDomain version;
		at: #at put: nil;
		at: #by put: nil;
		at: #byName put: nil;
		at: #fields put: fields asArray;
		yourself)
]

{ #category : 'migrations' }
AXPLFramework >> migrations [
	"EX-08-08 : les passages de ce dossier d'une version à l'autre, les
	plus anciens d'abord ; celui en attente a #at vide."
	^ migrations ifNil: [ migrations := OrderedCollection new ]
]

{ #category : 'migrations' }
AXPLFramework >> notCarried [
	"EX-08-09 : les valeurs non reprises, ignorées comprises."
	^ notCarried ifNil: [ notCarried := OrderedCollection new ]
]

{ #category : 'migrations' }
AXPLFramework >> pendingMigrations [
	^ self migrations select: [ :each | (each at: #at) isNil ]
]

{ #category : 'migrations' }
AXPLFramework >> stampMigrationsAt: aTimestamp by: aLoginOrNil name: aNameOrNil [
	"Le fichier du dossier vient d'être écrit : ses migrations en attente
	et ses valeurs mises de côté sont datées, avec la personne."
	self pendingMigrations do: [ :each |
		each at: #at put: aTimestamp; at: #by put: aLoginOrNil; at: #byName put: aNameOrNil ].
	self notCarried do: [ :each | (each at: #at) ifNil: [ each at: #at put: aTimestamp ] ]
]

{ #category : 'migrations' }
AXPLFramework >> ignoreNotCarried: anId at: aTimestamp by: aLoginOrNil name: aNameOrNil [
	"EX-08-09 : la valeur quitte le panneau, jamais le dossier."
	| entry |
	entry := self notCarried
		detect: [ :each | (each at: #id) = anId ]
		ifNone: [ Error signal: 'Valeur non reprise introuvable : ' , anId printString , '.' ].
	(entry at: #ignoredAt) ifNotNil: [ ^ entry ].
	entry at: #ignoredAt put: aTimestamp; at: #ignoredBy put: aLoginOrNil; at: #ignoredByName put: aNameOrNil.
	^ entry
]

{ #category : 'migrations' }
AXPLFramework >> keepMigrationsOf: anAXPLFramework [
	"Réinitialiser vide le dossier, pas son histoire."
	notCarried := anAXPLFramework notCarried collect: [ :each | each copy ].
	migrations := anAXPLFramework migrations collect: [ :each | each copy ]
]

{ #category : 'persistence' }
AXPLFramework >> descriptionLabelled: aLabel key: aKeyOrNil [
	"Le champ de cet identifiant (nil s'il a été retiré), ou, sans
	identifiant, celui de ce libellé."
	aKeyOrNil ifNil: [ ^ psiEngine readDescription: aLabel ].
	^ metaContainer children
		detect: [ :desc | (desc propertyAt: #axplKey ifAbsent: [ nil ]) = aKeyOrNil ]
		ifNone: [ nil ]
]

{ #category : 'persistence' }
AXPLFramework >> savedKeys [
	"libellé -> identifiant technique, pour chaque champ qui en a un
	(champs d'un domaine décrit en données)."
	| keys |
	keys := Dictionary new.
	metaContainer children do: [ :desc |
		(desc propertyAt: #axplKey ifAbsent: [ nil ]) ifNotNil: [ :key | keys at: desc label put: key ] ].
	^ keys
]

{ #category : 'persistence' }
AXPLFramework >> saveTo: aFileReference [
	"💾 Écrit le dossier (remplace le fichier s'il existe)."
	| file |
	file := aFileReference asFileReference.
	file parent ensureCreateDirectory.
	file ensureDelete.
	file writeStreamDo: [ :stream | stream nextPutAll: self stonString ].
	^ file
]

{ #category : 'persistence' }
AXPLFramework >> savedValues [
	"label → valeur, pour chaque champ décrit ayant une valeur. Passer
	par les descriptions (et pas par les variables d'instance) couvre
	aussi les champs créés par Ψ, rangés dans #properties."
	| values |
	values := Dictionary new.
	metaContainer children do: [ :desc |
		"Ni mot de passe en clair, ni valeur calculée (elle se recalcule)."
		((desc isKindOf: SRPasswordDescription) or: [ desc isKindOf: AXPLComputedDescription ]) ifFalse: [
			(desc read: targetObject) ifNotNil: [ :value | values at: desc label put: value ] ] ].
	^ values
]

{ #category : 'persistence' }
AXPLFramework >> snapshot [
	"Un dossier d'un domaine décrit en données emporte aussi la description
	de son domaine : il se relit même si le domaine a disparu."
	| snapshot |
	snapshot := Dictionary new
		at: #format put: 'AXPL';
		at: #version put: self class formatVersion;
		at: #class put: targetObject class name;
		at: #values put: self savedValues;
		at: #keys put: self savedKeys;
		at: #psi put: psiEngine changes;
		at: #trace put: (psiEngine traceLog collect: [ :each | { each key. each value } ]) asArray;
		at: #notCarried put: (self notCarried collect: [ :each | each copy ]) asArray;
		at: #migrations put: (self migrations collect: [ :each | each copy ]) asArray;
		yourself.
	(targetObject respondsTo: #axplDomain) ifTrue: [
		snapshot at: #domain put: targetObject axplDomain asDictionary ].
	^ snapshot
]

{ #category : 'accessing' }
AXPLFramework >> modelName [
	"Le modèle de ce formulaire : le nom de la classe décrite, ou
	l'identifiant du domaine décrit en données."
	^ (targetObject respondsTo: #axplDomain)
		ifTrue: [ targetObject axplDomain id ]
		ifFalse: [ targetObject class name asString ]
]

{ #category : 'building' }
AXPLFramework >> emptyCopy [
	"Un formulaire neuf du même modèle, sans valeurs ni modifications Ψ
	(Réinitialiser)."
	^ (self class for: ((targetObject respondsTo: #axplDomain)
		ifTrue: [ AXPLRecord domain: targetObject axplDomain ]
		ifFalse: [ targetObject class new ]))
		keepMigrationsOf: self;
		yourself
]

{ #category : 'persistence' }
AXPLFramework >> stonString [
	^ STON toStringPretty: self snapshot
]

{ #category : 'building' }
AXPLFramework >> hiddenFieldsIn: anAXPLContext [
	"② Les champs masqués dans ce contexte (complément de visibleFieldsIn:) ;
	anAXPLContext reasonForHiding: dit pourquoi."
	^ anAXPLContext hidden: metaContainer children
]

{ #category : 'building' }
AXPLFramework >> visibleFieldsIn: anAXPLContext [
	"Objectif 2 : les champs montrés dans ce contexte (AXPLContext et ses
	sous-classes), dans l'ordre du formulaire, champs Ψ compris."
	^ anAXPLContext filter: metaContainer children
]
