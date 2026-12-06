"
Le portail d'accueil d'une organisation : des blocs prédéfinis (bienvenue,
annonces, actualités, accès rapide, événements, tâches, indicateurs,
documents), que l'administrateur active, ordonne, intitule et réserve à
certains rôles, et dont il écrit le contenu (annonces, actualités,
événements, liens), avec des dates de début et de fin de publication.

Deux versions : le brouillon, que l'administrateur modifie et
prévisualise, et la version publiée, que voient les personnes. Publier
copie le brouillon. Tout est vérifié ici (normalize:by:) : types de blocs,
rôles, longueurs, dates, adresses des liens.
"
Class {
	#name : 'AXPLPortal',
	#superclass : 'Object',
	#instVars : [
		'draft',
		'published',
		'publishedAt',
		'publishedBy'
	],
	#category : 'AXPL-Web',
	#package : 'AXPL-Web'
}

{ #category : 'blocks' }
AXPLPortal class >> blockTypes [
	"{ type. titre par défaut. ce que montre le bloc }"
	^ {
		{ 'welcome'. 'Bienvenue'. 'Le message de l''administration.' }.
		{ 'announcements'. 'Annonces importantes'. 'Les alertes en cours (maintenance, rappel…).' }.
		{ 'quick'. 'Accès rapide'. 'Les raccourcis choisis, selon les droits de chacun.' }.
		{ 'news'. 'Actualités'. 'Les nouvelles de l''organisation.' }.
		{ 'events'. 'Événements à venir'. 'Réunions, formations, échéances.' }.
		{ 'tasks'. 'Mes tâches'. 'Les dossiers à valider ou à corriger.' }.
		{ 'statistics'. 'Indicateurs'. 'Les dossiers par statut.' }.
		{ 'documents'. 'Documents'. 'Les dossiers modifiés récemment et les liens utiles.' } }
]

{ #category : 'blocks' }
AXPLPortal class >> blockTypesJson [
	^ (self blockTypes collect: [ :each |
		Dictionary new
			at: #type put: (each at: 1);
			at: #title put: (each at: 2);
			at: #description put: (each at: 3);
			yourself ]) asArray
]

{ #category : 'defaults' }
AXPLPortal class >> defaultConfig [
	"Le portail d'une organisation qui n'a encore rien réglé."
	^ Dictionary new
		at: #blocks put: (self blockTypes collect: [ :each |
			Dictionary new
				at: #type put: (each at: 1);
				at: #title put: (each at: 2);
				at: #active put: true;
				at: #roles put: ((each at: 1) = 'statistics'
					ifTrue: [ #( 'administrateur' 'valideur' ) ]
					ifFalse: [ #() ]);
				yourself ]) asArray;
		at: #welcome put: (Dictionary new
			at: #title put: 'Bienvenue sur votre espace de travail';
			at: #text put: 'Retrouvez ici les annonces, les actualités, les événements et les documents de votre organisation.';
			yourself);
		at: #announcements put: #();
		at: #news put: #();
		at: #events put: #();
		at: #links put: #();
		at: #quick put: #( 'create' 'dossiers' 'tasks' 'search' );
		yourself
]

{ #category : 'instance creation' }
AXPLPortal class >> fromDictionary: aDictionary [
	^ self new
		setDraft: (aDictionary at: #draft ifAbsent: [ nil ])
		published: (aDictionary at: #published ifAbsent: [ nil ])
		at: (aDictionary at: #publishedAt ifAbsent: [ nil ])
		by: (aDictionary at: #publishedBy ifAbsent: [ nil ])
]

{ #category : 'instance creation' }
AXPLPortal class >> loadFrom: aFileReference [
	aFileReference exists ifFalse: [ ^ self new ].
	^ [ self fromDictionary: (STON fromString: aFileReference contents) ]
		on: Error
		do: [ :err | self new ]
]

{ #category : 'normalizing' }
AXPLPortal class >> date: aValue label: aString [
	"AAAA-MM-JJ, ou nil."
	| text |
	(aValue isNil or: [ aValue isString and: [ aValue trimBoth isEmpty ] ]) ifTrue: [ ^ nil ].
	text := aValue asString trimBoth.
	"Une date qui existe : 2026-13-01 ou 2026-02-30 sont refusées."
	((text matchesRegex: '\d\d\d\d-\d\d-\d\d') and: [
		[ (Date year: (text first: 4) asNumber month: (text copyFrom: 6 to: 7) asNumber day: (text last: 2) asNumber) yyyymmdd = text ]
			on: Error do: [ false ] ]) ifFalse: [
				Error signal: aString , ' : une date AAAA-MM-JJ est attendue.' ].
	^ text
]

{ #category : 'normalizing' }
AXPLPortal class >> normalize: aDictionary by: anAuthorName [
	"La configuration vérifiée. Un contenu nouveau (sans date) reçoit la
	date du jour et le nom de son auteur."
	| config blocks seen quick today |
	aDictionary isDictionary ifFalse: [ Error signal: 'La configuration du portail est attendue.' ].
	today := Date today yyyymmdd.
	config := self defaultConfig.
	"Les blocs : chaque type une seule fois ; ceux qui manquent, à la fin, désactivés."
	seen := OrderedCollection new.
	blocks := ((self value: #blocks in: aDictionary) ifNil: [ config at: #blocks ]) collect: [ :each |
		| type entry roles title |
		type := (self value: #type in: each) asString.
		entry := self blockTypes detect: [ :b | (b at: 1) = type ] ifNone: [ Error signal: 'Bloc inconnu : « ' , type , ' ».' ].
		(seen includes: type) ifTrue: [ Error signal: 'Le bloc « ' , (entry at: 2) , ' » apparaît deux fois.' ].
		seen add: type.
		title := self text: (self value: #title in: each) max: 60 label: 'Titre du bloc « ' , (entry at: 2) , ' »'.
		roles := ((self value: #roles in: each) ifNil: [ #() ]) collect: [ :role |
			(AXPLRole isKnown: role asString) ifFalse: [ Error signal: 'Rôle inconnu : ' , role asString , '.' ].
			role asString ].
		Dictionary new
			at: #type put: type;
			at: #title put: (title ifNil: [ entry at: 2 ]);
			at: #active put: (self value: #active in: each) ~= false;
			at: #roles put: roles asSet asSortedCollection asArray;
			yourself ].
	blocks := blocks asOrderedCollection.
	self blockTypes do: [ :entry |
		(seen includes: (entry at: 1)) ifFalse: [
			blocks add: (Dictionary new
				at: #type put: (entry at: 1);
				at: #title put: (entry at: 2);
				at: #active put: false;
				at: #roles put: #();
				yourself) ] ].
	config at: #blocks put: blocks asArray.
	(self value: #welcome in: aDictionary) ifNotNil: [ :welcome |
		config at: #welcome put: (Dictionary new
			at: #title put: (self text: (self value: #title in: welcome) max: 120 label: 'Titre du message de bienvenue');
			at: #text put: (self text: (self value: #text in: welcome) max: 2000 label: 'Message de bienvenue');
			yourself) ].
	config
		at: #announcements put: (self items: (self value: #announcements in: aDictionary) kind: 'Annonce' by: anAuthorName today: today do: [ :item :source :label |
			| level |
			level := (self value: #level in: source) ifNil: [ 'info' ].
			(#( 'info' 'important' ) includes: level) ifFalse: [ Error signal: label , ' : niveau « ' , level asString , ' » inconnu (info ou important).' ].
			item at: #level put: level ]);
		at: #news put: (self items: (self value: #news in: aDictionary) kind: 'Actualité' by: anAuthorName today: today do: [ :item :source :label | ]);
		at: #events put: (self items: (self value: #events in: aDictionary) kind: 'Événement' by: anAuthorName today: today do: [ :item :source :label |
			| time |
			item at: #day put: ((self date: (self value: #day in: source) label: label , ' (date)')
				ifNil: [ Error signal: label , ' : indiquez sa date.' ]).
			time := (self value: #time in: source) ifNotNil: [ :t | t asString trimBoth ].
			(time notNil and: [ time notEmpty and: [ (self isClock: time) not ] ]) ifTrue: [
				Error signal: label , ' : une heure HH:MM est attendue.' ].
			item at: #time put: ((time isNil or: [ time isEmpty ]) ifTrue: [ nil ] ifFalse: [ time ]).
			item at: #place put: (self text: (self value: #place in: source) max: 120 label: label , ' (lieu)') ]);
		at: #links put: (self links: (self value: #links in: aDictionary)).
	quick := ((self value: #quick in: aDictionary) ifNil: [ config at: #quick ]) collect: [ :each |
		(self quickChoices anySatisfy: [ :q | (q at: 1) = each asString ]) ifFalse: [
			Error signal: 'Accès rapide inconnu : ' , each asString , '.' ].
		each asString ].
	config at: #quick put: ((self quickChoices select: [ :q | quick includes: (q at: 1) ]) collect: [ :q | q at: 1 ]) asArray.
	^ config
]

{ #category : 'normalizing' }
AXPLPortal class >> items: aCollection kind: aKind by: anAuthorName today: aDateString do: aBlock [
	"Annonces, actualités, événements : un titre, un texte, des dates de
	publication (du, au) ; aBlock ajoute ce qui est propre au genre."
	| list |
	list := (aCollection ifNil: [ #() ]) asArray.
	list size > 50 ifTrue: [ Error signal: 'Au plus 50 éléments de type ' , aKind asLowercase , '.' ].
	^ (list withIndexCollect: [ :source :index |
		| item label from until |
		label := aKind , ' ' , index printString.
		item := Dictionary new.
		item at: #title put: ((self text: (self value: #title in: source) max: 120 label: label , ' (titre)')
			ifNil: [ Error signal: label , ' : donnez-lui un titre.' ]).
		label := aKind , ' « ' , (item at: #title) , ' »'.
		item at: #text put: (self text: (self value: #text in: source) max: 2000 label: label).
		from := self date: (self value: #from in: source) label: label , ' (publiée du)'.
		until := self date: (self value: #until in: source) label: label , ' (au)'.
		(from notNil and: [ until notNil and: [ from > until ] ]) ifTrue: [
			Error signal: label , ' : la fin de publication précède son début.' ].
		item
			at: #from put: from;
			at: #until put: until;
			at: #date put: ((self value: #date in: source) ifNil: [ aDateString ]);
			at: #author put: ((self value: #author in: source) ifNil: [ anAuthorName ]).
		aBlock value: item value: source value: label.
		item ]) asArray
]

{ #category : 'normalizing' }
AXPLPortal class >> links: aCollection [
	"Les liens utiles : un titre, une adresse de l'application (/…) ou du web
	(https://…). Rien d'autre (pas de javascript:)."
	| list |
	list := (aCollection ifNil: [ #() ]) asArray.
	list size > 30 ifTrue: [ Error signal: 'Au plus 30 liens utiles.' ].
	^ (list withIndexCollect: [ :source :index |
		| title url |
		title := (self text: (self value: #title in: source) max: 120 label: 'Lien ' , index printString)
			ifNil: [ Error signal: 'Lien ' , index printString , ' : donnez-lui un titre.' ].
		url := ((self value: #url in: source) ifNil: [ '' ]) asString trimBoth.
		(((url beginsWith: '/') and: [ (url beginsWith: '//') not ])
			or: [ (url beginsWith: 'https://') or: [ url beginsWith: 'http://' ] ]) ifFalse: [
				Error signal: 'Lien « ' , title , ' » : une adresse commençant par / ou https:// est attendue.' ].
		url size > 500 ifTrue: [ Error signal: 'Lien « ' , title , ' » : adresse trop longue.' ].
		Dictionary new
			at: #title put: title;
			at: #url put: url;
			yourself ]) asArray
]

{ #category : 'blocks' }
AXPLPortal class >> quickChoices [
	"{ id. titre. sous-titre. adresse (#mine : les dossiers de la personne). permission }"
	^ {
		{ 'create'. 'Créer un dossier'. 'Choisir un document et le remplir'. '/domaines'. 'creation' }.
		{ 'dossiers'. 'Mes dossiers'. 'Ceux que j''ai créés ou modifiés'. #mine. 'lecture' }.
		{ 'tasks'. 'Mes tâches'. 'À valider ou à corriger'. '/tableau-de-bord'. 'lecture' }.
		{ 'search'. 'Rechercher'. 'Dans tous les dossiers'. '/recherche'. 'lecture' }.
		{ 'domains'. 'Domaines'. 'Les documents de l''organisation'. '/domaines'. 'lecture' }.
		{ 'studio'. 'Nouveau document'. 'Concevoir un formulaire'. '/nouveau-domaine'. 'publication' }.
		{ 'users'. 'Utilisateurs'. 'Comptes et rôles'. '/utilisateurs'. 'administration' }.
		{ 'settings'. 'Paramètres'. 'Organisation, taxes, sauvegarde'. '/parametres'. 'administration' } }
]

{ #category : 'blocks' }
AXPLPortal class >> quickChoicesJson [
	^ (self quickChoices collect: [ :each |
		Dictionary new
			at: #id put: (each at: 1);
			at: #title put: (each at: 2);
			at: #text put: (each at: 3);
			yourself ]) asArray
]

{ #category : 'normalizing' }
AXPLPortal class >> isClock: aString [
	"HH:MM, de 00:00 à 23:59."

	| hours minutes |
	(aString size = 5 and: [ (aString at: 3) = $: ]) ifFalse: [ ^ false ].
	hours := aString copyFrom: 1 to: 2.
	minutes := aString copyFrom: 4 to: 5.
	((hours , minutes) allSatisfy: [ :c | c isDigit ]) ifFalse: [ ^ false ].
	^ hours asNumber < 24 and: [ minutes asNumber < 60 ]
]

{ #category : 'normalizing' }
AXPLPortal class >> text: aValue max: anInteger label: aString [
	"Un texte sans espaces autour ; vide : nil."
	| text |
	aValue ifNil: [ ^ nil ].
	text := aValue asString trimBoth.
	text isEmpty ifTrue: [ ^ nil ].
	text size > anInteger ifTrue: [ Error signal: aString , ' : au plus ' , anInteger printString , ' caractères.' ].
	^ text
]

{ #category : 'normalizing' }
AXPLPortal class >> value: aKey in: aDictionary [
	aDictionary isDictionary ifFalse: [ ^ nil ].
	^ aDictionary at: aKey asSymbol ifAbsent: [ aDictionary at: aKey asString ifAbsent: [ nil ] ]
]

{ #category : 'converting' }
AXPLPortal >> asDictionary [
	^ Dictionary new
		at: #draft put: self draft;
		at: #published put: published;
		at: #publishedAt put: publishedAt;
		at: #publishedBy put: publishedBy;
		yourself
]

{ #category : 'accessing' }
AXPLPortal >> draft [
	"Le brouillon ; sans brouillon, la version publiée (ou celle par défaut)."
	^ draft ifNil: [ self published ]
]

{ #category : 'accessing' }
AXPLPortal >> draft: aConfig [
	draft := aConfig
]

{ #category : 'testing' }
AXPLPortal >> hasUnpublishedChanges [
	^ draft notNil and: [ draft ~= published ]
]

{ #category : 'actions' }
AXPLPortal >> publishBy: aName [
	published := self draft.
	publishedAt := DateAndTime now asString.
	publishedBy := aName
]

{ #category : 'accessing' }
AXPLPortal >> published [
	^ published ifNil: [ self class defaultConfig ]
]

{ #category : 'accessing' }
AXPLPortal >> publishedAt [
	^ publishedAt
]

{ #category : 'accessing' }
AXPLPortal >> publishedBy [
	^ publishedBy
]

{ #category : 'persistence' }
AXPLPortal >> saveTo: aFileReference [
	aFileReference parent ensureCreateDirectory.
	aFileReference ensureDelete.
	aFileReference writeStreamDo: [ :stream | stream nextPutAll: (STON toStringPretty: self asDictionary) ]
]

{ #category : 'private' }
AXPLPortal >> setDraft: aDraft published: aPublished at: aTimestamp by: aName [
	draft := aDraft.
	published := aPublished.
	publishedAt := aTimestamp.
	publishedBy := aName
]
