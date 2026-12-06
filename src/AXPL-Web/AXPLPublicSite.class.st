"
La page publique d'AXΨL Platform : ce qu'un visiteur voit sans compte ni
connexion (présentation, solutions, actualités et annonces, événements
publics, secteurs, appel à l'action, coordonnées, pages À propos, Aide,
Confidentialité).

Comme le portail (dont elle reprend le brouillon, la publication et les
vérifications de textes, de dates et d'adresses), l'administrateur de la
plateforme la modifie en brouillon, la prévisualise puis la publie. Rien
d'interne n'y figure : seul ce qu'il a écrit ici est montré.
"
Class {
	#name : 'AXPLPublicSite',
	#superclass : 'AXPLPortal',
	#category : 'AXPL-Web',
	#package : 'AXPL-Web'
}

{ #category : 'blocks' }
AXPLPublicSite class >> blockTypes [
	"{ type. titre par défaut. ce que montre le bloc }"
	^ {
		{ 'hero'. 'Présentation'. 'Le bandeau du haut : accroche, texte, image et boutons.' }.
		{ 'solutions'. 'Nos solutions'. 'Ce que la plateforme permet de faire.' }.
		{ 'news'. 'Actualités et annonces'. 'Les actualités et les annonces officielles en cours de publication.' }.
		{ 'events'. 'Événements publics'. 'Les événements à venir.' }.
		{ 'sectors'. 'Nos secteurs d''activité'. 'Les secteurs servis par la plateforme.' }.
		{ 'cta'. 'Appel à l''action'. 'L''invitation à se connecter ou à demander un compte.' } }
]

{ #category : 'normalizing' }
AXPLPublicSite class >> checkedUrl: aValue label: aString [
	"Une adresse de l'application (/…) ou du web (https://…), ou nil."
	| url |
	url := (aValue ifNil: [ '' ]) asString trimBoth.
	url isEmpty ifTrue: [ ^ nil ].
	(((url beginsWith: '/') and: [ (url beginsWith: '//') not ])
		or: [ (url beginsWith: 'https://') or: [ url beginsWith: 'http://' ] ]) ifFalse: [
			Error signal: aString , ' : une adresse commençant par / ou https:// est attendue.' ].
	url size > 500 ifTrue: [ Error signal: aString , ' : adresse trop longue.' ].
	^ url
]

{ #category : 'normalizing' }
AXPLPublicSite class >> checkedImage: aValue label: aString [
	"Le nom d'une image envoyée (identifiant hexadécimal et extension), ou nil."
	| name |
	name := (aValue ifNil: [ '' ]) asString trimBoth.
	name isEmpty ifTrue: [ ^ nil ].
	(self isImageName: name) ifFalse: [ Error signal: aString , ' : image inconnue.' ].
	^ name
]

{ #category : 'defaults' }
AXPLPublicSite class >> defaultConfig [
	"La page d'une plateforme dont l'administrateur n'a encore rien écrit."
	^ Dictionary new
		at: #name put: 'AXΨL Platform';
		at: #blocks put: (self blockTypes collect: [ :each |
			Dictionary new
				at: #type put: (each at: 1);
				at: #title put: (each at: 2);
				at: #active put: true;
				yourself ]) asArray;
		at: #hero put: (Dictionary new
			at: #eyebrow put: 'Plateforme Low-Code / No-Code';
			at: #title put: 'Simplifiez la gestion de vos activités.';
			at: #text put: 'Créez, gérez et personnalisez vos documents et applications métier sans avoir besoin de programmer.';
			at: #image put: nil;
			yourself);
		at: #solutions put: {
			self solution: 'Gestion documentaire' text: 'Factures, devis, dossiers et formulaires.'.
			self solution: 'Applications métier' text: 'Organisez vos activités et vos processus.'.
			self solution: 'Gestion des équipes' text: 'Collaboration, validation et suivi des activités.'.
			self solution: 'Suivi et statistiques' text: 'Visualisez vos indicateurs.' };
		at: #news put: {
			Dictionary new
				at: #kind put: 'actualite';
				at: #title put: 'Découvrez les nouveautés AXΨL';
				at: #text put: 'Retrouvez ici les dernières fonctionnalités et améliorations de la plateforme.';
				at: #author put: 'L''administration';
				yourself };
		at: #events put: #();
		at: #sectors put: #( 'Éducation' 'Santé' 'Commerce' 'Administration' 'Finance' 'Transport' );
		at: #cta put: (Dictionary new
			at: #title put: 'Prêt à découvrir AXΨL ?';
			at: #text put: 'Rejoignez votre organisation et retrouvez vos espaces de travail.';
			yourself);
		at: #contact put: (Dictionary new
			at: #email put: nil;
			at: #phone put: nil;
			at: #address put: nil;
			at: #hours put: nil;
			yourself);
		at: #pages put: (Dictionary new
			at: #about put: (self page: 'À propos' text: 'AXΨL Platform permet à chaque organisation de décrire ses documents et ses applications métier, puis de les remplir, de les faire valider et de les imprimer, sans programmer.');
			at: #help put: (self page: 'Aide' text: 'Vous avez déjà un compte : cliquez sur « Se connecter ».

Vous n''avez pas de compte : utilisez « Demander un compte ». L''administrateur étudie votre demande et vous transmet vos identifiants.

Une question : écrivez-nous depuis la page Contact.');
			at: #privacy put: (self page: 'Confidentialité' text: 'Modèle à compléter et à faire valider avant publication.

Données collectées : les informations que vous saisissez dans les formulaires « Contact » et « Demander un compte » (nom, adresse e-mail, téléphone, organisation, message).

Usage : vous répondre et, si votre demande est acceptée, créer votre compte. Elles ne sont ni vendues ni transmises à des tiers.

Conservation : [durée à préciser].

Vos droits : vous pouvez demander l''accès, la rectification ou la suppression de vos données en nous écrivant depuis la page Contact.');
			yourself);
		yourself
]

{ #category : 'normalizing' }
AXPLPublicSite class >> isEmail: aString [
	| at |
	(aString size between: 6 and: 200) ifFalse: [ ^ false ].
	(aString anySatisfy: [ :c | c isSeparator or: [ '<>",;' includes: c ] ]) ifTrue: [ ^ false ].
	at := aString indexOf: $@.
	^ at > 1 and: [ (aString occurrencesOf: $@) = 1 and: [ ((aString allButFirst: at) indexOf: $.) between: 2 and: aString size - at - 1 ] ]
]

{ #category : 'normalizing' }
AXPLPublicSite class >> isImageName: aString [
	| dot |
	dot := aString indexOf: $..
	dot = 33 ifFalse: [ ^ false ].
	^ ((aString first: 32) allSatisfy: [ :c | c isDigit or: [ c between: $a and: $f ] ])
		and: [ #( 'png' 'jpg' 'webp' ) includes: (aString allButFirst: 33) ]
]

{ #category : 'normalizing' }
AXPLPublicSite class >> normalize: aDictionary by: anAuthorName [
	"La configuration vérifiée."
	| config blocks seen today hero cta contact pages sectors |
	aDictionary isDictionary ifFalse: [ Error signal: 'La configuration de la page publique est attendue.' ].
	today := Date today yyyymmdd.
	config := self defaultConfig.
	(self text: (self value: #name in: aDictionary) max: 60 label: 'Nom de la plateforme')
		ifNotNil: [ :name | config at: #name put: name ].
	seen := OrderedCollection new.
	blocks := ((self value: #blocks in: aDictionary) ifNil: [ config at: #blocks ]) collect: [ :each |
		| type entry title |
		type := (self value: #type in: each) asString.
		entry := self blockTypes detect: [ :b | (b at: 1) = type ] ifNone: [ Error signal: 'Bloc inconnu : « ' , type , ' ».' ].
		(seen includes: type) ifTrue: [ Error signal: 'Le bloc « ' , (entry at: 2) , ' » apparaît deux fois.' ].
		seen add: type.
		title := self text: (self value: #title in: each) max: 60 label: 'Titre du bloc « ' , (entry at: 2) , ' »'.
		Dictionary new
			at: #type put: type;
			at: #title put: (title ifNil: [ entry at: 2 ]);
			at: #active put: (self value: #active in: each) ~= false;
			yourself ].
	blocks := blocks asOrderedCollection.
	self blockTypes do: [ :entry |
		(seen includes: (entry at: 1)) ifFalse: [
			blocks add: (Dictionary new
				at: #type put: (entry at: 1);
				at: #title put: (entry at: 2);
				at: #active put: false;
				yourself) ] ].
	config at: #blocks put: blocks asArray.
	(self value: #hero in: aDictionary) ifNotNil: [ :source |
		hero := Dictionary new.
		hero
			at: #eyebrow put: (self text: (self value: #eyebrow in: source) max: 80 label: 'Bandeau (accroche)');
			at: #title put: ((self text: (self value: #title in: source) max: 120 label: 'Bandeau (titre)')
				ifNil: [ Error signal: 'Bandeau : donnez-lui un titre.' ]);
			at: #text put: (self text: (self value: #text in: source) max: 600 label: 'Bandeau (texte)');
			at: #image put: (self checkedImage: (self value: #image in: source) label: 'Bandeau (image)').
		config at: #hero put: hero ].
	(self value: #solutions in: aDictionary) ifNotNil: [ :list |
		list size > 12 ifTrue: [ Error signal: 'Au plus 12 solutions.' ].
		config at: #solutions put: (list asArray withIndexCollect: [ :source :index |
			| label |
			label := 'Solution ' , index printString.
			self
				solution: ((self text: (self value: #title in: source) max: 80 label: label , ' (titre)')
					ifNil: [ Error signal: label , ' : donnez-lui un titre.' ])
				text: (self text: (self value: #text in: source) max: 300 label: label , ' (texte)') ]) ].
	(self value: #news in: aDictionary) ifNotNil: [ :list |
		config at: #news put: (self items: list kind: 'Actualité' by: anAuthorName today: today do: [ :item :source :label |
			| kind |
			kind := (self value: #kind in: source) ifNil: [ 'actualite' ].
			(#( 'actualite' 'annonce' ) includes: kind) ifFalse: [
				Error signal: label , ' : genre « ' , kind asString , ' » inconnu (actualité ou annonce).' ].
			item
				at: #kind put: kind;
				at: #image put: (self checkedImage: (self value: #image in: source) label: label , ' (image)');
				at: #link put: (self checkedUrl: (self value: #link in: source) label: label , ' (lien)') ]) ].
	(self value: #events in: aDictionary) ifNotNil: [ :list |
		config at: #events put: (self items: list kind: 'Événement' by: anAuthorName today: today do: [ :item :source :label |
			| time |
			item at: #day put: ((self date: (self value: #day in: source) label: label , ' (date)')
				ifNil: [ Error signal: label , ' : indiquez sa date.' ]).
			time := (self value: #time in: source) ifNotNil: [ :t | t asString trimBoth ].
			(time notNil and: [ time notEmpty and: [ (self isClock: time) not ] ]) ifTrue: [
				Error signal: label , ' : une heure HH:MM est attendue.' ].
			item at: #time put: ((time isNil or: [ time isEmpty ]) ifTrue: [ nil ] ifFalse: [ time ]).
			item at: #place put: (self text: (self value: #place in: source) max: 120 label: label , ' (lieu)') ]) ].
	(self value: #sectors in: aDictionary) ifNotNil: [ :list |
		sectors := OrderedCollection new.
		list asArray do: [ :each |
			(self text: each max: 60 label: 'Secteur') ifNotNil: [ :name |
				(sectors includes: name) ifFalse: [ sectors add: name ] ] ].
		sectors size > 24 ifTrue: [ Error signal: 'Au plus 24 secteurs.' ].
		config at: #sectors put: sectors asArray ].
	(self value: #cta in: aDictionary) ifNotNil: [ :source |
		cta := Dictionary new.
		cta
			at: #title put: (self text: (self value: #title in: source) max: 120 label: 'Appel à l''action (titre)');
			at: #text put: (self text: (self value: #text in: source) max: 400 label: 'Appel à l''action (texte)').
		config at: #cta put: cta ].
	(self value: #contact in: aDictionary) ifNotNil: [ :source |
		contact := Dictionary new.
		contact
			at: #email put: (self text: (self value: #email in: source) max: 200 label: 'Adresse e-mail');
			at: #phone put: (self text: (self value: #phone in: source) max: 40 label: 'Téléphone');
			at: #address put: (self text: (self value: #address in: source) max: 300 label: 'Adresse');
			at: #hours put: (self text: (self value: #hours in: source) max: 200 label: 'Horaires').
		((contact at: #email) notNil and: [ (self isEmail: (contact at: #email)) not ]) ifTrue: [
			Error signal: 'Adresse e-mail de contact invalide.' ].
		config at: #contact put: contact ].
	(self value: #pages in: aDictionary) ifNotNil: [ :source |
		pages := config at: #pages.
		#( #about #help #privacy ) do: [ :key |
			(self value: key in: source) ifNotNil: [ :page |
				| default |
				default := pages at: key.
				pages at: key put: (self
					page: ((self text: (self value: #title in: page) max: 80 label: 'Titre de la page « ' , (default at: #title) , ' »')
						ifNil: [ default at: #title ])
					text: (self text: (self value: #text in: page) max: 10000 label: 'Page « ' , (default at: #title) , ' »')) ] ] ].
	^ config
]

{ #category : 'defaults' }
AXPLPublicSite class >> page: aTitle text: aText [
	^ Dictionary new
		at: #title put: aTitle;
		at: #text put: aText;
		yourself
]

{ #category : 'defaults' }
AXPLPublicSite class >> solution: aTitle text: aText [
	^ Dictionary new
		at: #title put: aTitle;
		at: #text put: aText;
		yourself
]

{ #category : 'json' }
AXPLPublicSite class >> visibleJsonFrom: aConfig today: aDateString [
	"Ce que voit un visiteur : les blocs actifs dans l'ordre choisi ; les
	actualités en cours de publication (annonces d'abord, puis les plus
	récentes) ; les événements à venir. Jamais l'auteur d'un brouillon ni
	une date de publication."
	| current blocks |
	current := [ :items |
		(items select: [ :each |
			((each at: #from ifAbsent: [ nil ]) isNil or: [ (each at: #from) <= aDateString ])
				and: [ (each at: #until ifAbsent: [ nil ]) isNil or: [ aDateString <= (each at: #until) ] ] ]) asArray ].
	blocks := ((aConfig at: #blocks) select: [ :block | block at: #active ]) collect: [ :block |
		| json type |
		type := block at: #type.
		json := Dictionary new
			at: #type put: type;
			at: #title put: (block at: #title);
			yourself.
		type = 'hero' ifTrue: [ (aConfig at: #hero) keysAndValuesDo: [ :key :value | json at: key put: value ] ].
		type = 'solutions' ifTrue: [ json at: #items put: (aConfig at: #solutions) ].
		type = 'news' ifTrue: [
			json at: #items put: (((current value: (aConfig at: #news)) asSortedCollection: [ :a :b |
				| ka kb |
				ka := (a at: #kind) = 'annonce'.
				kb := (b at: #kind) = 'annonce'.
				ka = kb
					ifTrue: [ ((a at: #date ifAbsent: [ nil ]) ifNil: [ '' ]) >= ((b at: #date ifAbsent: [ nil ]) ifNil: [ '' ]) ]
					ifFalse: [ ka ] ]) asArray first: ((current value: (aConfig at: #news)) size min: 12)) collect: [ :each |
						| out |
						out := Dictionary new.
						#( #kind #title #text #image #link #date #author ) do: [ :key | out at: key put: (each at: key ifAbsent: [ nil ]) ].
						out ] ].
		type = 'events' ifTrue: [
			| upcoming |
			upcoming := ((current value: (aConfig at: #events)) select: [ :each | (each at: #day) >= aDateString ])
				asSortedCollection: [ :a :b | (a at: #day) < (b at: #day) or: [ (a at: #day) = (b at: #day) and: [ ((a at: #time) ifNil: [ '' ]) <= ((b at: #time) ifNil: [ '' ]) ] ] ].
			json at: #items put: ((upcoming asArray first: (upcoming size min: 10)) collect: [ :each |
				| out |
				out := Dictionary new.
				#( #title #text #day #time #place ) do: [ :key | out at: key put: (each at: key ifAbsent: [ nil ]) ].
				out ]) ].
		type = 'sectors' ifTrue: [ json at: #items put: (aConfig at: #sectors) ].
		type = 'cta' ifTrue: [ (aConfig at: #cta) keysAndValuesDo: [ :key :value | json at: key put: value ] ].
		json ].
	^ Dictionary new
		at: #name put: (aConfig at: #name);
		at: #blocks put: blocks asArray;
		at: #contact put: (aConfig at: #contact);
		at: #pages put: (aConfig at: #pages);
		yourself
]
