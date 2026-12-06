"
Le portail d'accueil : des blocs prédéfinis, réglés par l'administrateur
(brouillon, aperçu par rôle, publication), montrés à chacun selon son rôle
et ses droits, avec des contenus datés.
"
Class {
	#name : 'AXPLPortalTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLPortalTest >> block: aType of: aJson [
	^ (aJson at: #blocks) detect: [ :each | (each at: #type) = aType ] ifNone: [ nil ]
]

{ #category : 'helpers' }
AXPLPortalTest >> day: anInteger [
	^ (Date today addDays: anInteger) yyyymmdd
]

{ #category : 'helpers' }
AXPLPortalTest >> json: aString [
	^ server jsonBodyOf: (AXPLFakeWebRequest withJson: aString)
]

{ #category : 'helpers' }
AXPLPortalTest >> config [
	"Une annonce en cours, une expirée, une à venir ; un événement passé,
	un à venir ; un lien ; les statistiques aux administrateurs."
	^ self json: '{"blocks":[
		{"type":"welcome","title":"Bienvenue","active":true},
		{"type":"announcements","title":"À savoir","active":true},
		{"type":"events","title":"Agenda","active":true},
		{"type":"quick","title":"Raccourcis","active":true},
		{"type":"statistics","title":"Chiffres","active":true,"roles":["administrateur"]},
		{"type":"news","title":"Actualités","active":false}],
	 "welcome":{"title":"Bienvenue à la clinique","text":"Bonne journée."},
	 "announcements":[
		{"title":"Maintenance","text":"Samedi matin.","level":"important","from":"' , (self day: -1) , '","until":"' , (self day: 1) , '"},
		{"title":"Ancienne","until":"' , (self day: -2) , '"},
		{"title":"Plus tard","from":"' , (self day: 3) , '"},
		{"title":"Rappel","level":"info"}],
	 "events":[
		{"title":"Réunion passée","day":"' , (self day: -5) , '"},
		{"title":"Réunion du personnel","day":"' , (self day: 6) , '","time":"09:00","place":"Salle de conférence"}],
	 "links":[{"title":"Règlement intérieur","url":"/domaines"}],
	 "quick":["search","create","users"]}'
]

{ #category : 'running' }
AXPLPortalTest >> setUp [
	super setUp.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'axpl' / 'dossiers';
		yourself
]

{ #category : 'tests' }
AXPLPortalTest >> testLAccueilParDefaut [
	| json |
	json := server portalJson.
	self assert: ((json at: #blocks) collect: [ :each | each at: #type ]) asArray
		equals: #( 'welcome' 'announcements' 'quick' 'news' 'events' 'tasks' 'statistics' 'documents' ).
	self assert: ((self block: 'welcome' of: json) at: #heading) equals: 'Bienvenue sur votre espace de travail'.
	self assert: (json at: #canEdit).
	"Un agent ne voit pas les indicateurs, ni les raccourcis qu'il ne peut pas suivre."
	AXPLCurrentUser value: (AXPLUser new login: 'rabe'; name: 'Rabe'; role: 'lecteur'; yourself) during: [
		json := server portalJson.
		self assert: (json at: #userName) equals: 'Rabe'.
		self deny: (json at: #canEdit).
		self assert: (self block: 'statistics' of: json) isNil.
		self assert: (((self block: 'quick' of: json) at: #items) collect: [ :each | each at: #id ]) asArray
			equals: #( 'dossiers' 'tasks' 'search' ).
		self assert: (((self block: 'quick' of: json) at: #items) second at: #url) equals: '/tableau-de-bord'.
		self assert: (((self block: 'quick' of: json) at: #items) first at: #url) equals: '/recherche?by=rabe' ]
]

{ #category : 'tests' }
AXPLPortalTest >> testBrouillonApercuPublication [
	| result json preview announcements |
	result := server savePortalDraft: self config.
	self assert: (result at: #unpublished).
	"Le brouillon ne change rien à l'accueil de tous."
	self assert: ((self block: 'announcements' of: server portalJson) at: #items) isEmpty.
	"Les blocs absents du brouillon y sont ajoutés, désactivés."
	self assert: (((result at: #draft) at: #blocks) collect: [ :each | each at: #type ]) asArray
		equals: #( 'welcome' 'announcements' 'events' 'quick' 'statistics' 'news' 'tasks' 'documents' ).
	self deny: ((((result at: #draft) at: #blocks) detect: [ :each | (each at: #type) = 'tasks' ]) at: #active).
	"Un contenu nouveau reçoit sa date et son auteur."
	self assert: ((((result at: #draft) at: #announcements) first) at: #date) equals: Date today yyyymmdd.
	"L'aperçu, vu par un agent : pas d'indicateurs, pas de raccourci réservé."
	preview := server portalPreview: (Dictionary new at: #config put: self config; at: #role put: 'agent'; yourself).
	self assert: ((preview at: #blocks) collect: [ :each | each at: #type ]) asArray equals: #( 'welcome' 'announcements' 'events' 'quick' ).
	self assert: (((self block: 'quick' of: preview) at: #items) collect: [ :each | each at: #id ]) asArray equals: #( 'create' 'search' ).
	self should: [ server portalPreview: (Dictionary new at: #role put: 'chef'; yourself) ] raise: Error.
	"Publié : chacun le voit ; seules les annonces en cours, l'importante d'abord ; les événements à venir."
	server publishPortal.
	json := server portalJson.
	self assert: ((self block: 'welcome' of: json) at: #heading) equals: 'Bienvenue à la clinique'.
	self assert: ((self block: 'announcements' of: json) at: #title) equals: 'À savoir'.
	announcements := ((self block: 'announcements' of: json) at: #items) collect: [ :each | each at: #title ].
	self assert: announcements asArray equals: #( 'Maintenance' 'Rappel' ).
	self assert: (((self block: 'events' of: json) at: #items) collect: [ :each | each at: #title ]) asArray equals: #( 'Réunion du personnel' ).
	self assert: (self block: 'news' of: json) isNil.
	"Relu depuis le fichier par un autre serveur."
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		yourself.
	self deny: (server portalDraftJson at: #unpublished).
	self assert: ((self block: 'welcome' of: server portalJson) at: #heading) equals: 'Bienvenue à la clinique'
]

{ #category : 'tests' }
AXPLPortalTest >> testLaConfigurationEstVerifiee [
	#( '{"blocks":[{"type":"meteo"}]}'
	   '{"blocks":[{"type":"news"},{"type":"news"}]}'
	   '{"blocks":[{"type":"news","roles":["chef"]}]}'
	   '{"announcements":[{"title":"A","from":"2026-13-01"}]}'
	   '{"announcements":[{"title":"A","from":"2026-12-10","until":"2026-12-01"}]}'
	   '{"announcements":[{"text":"sans titre"}]}'
	   '{"announcements":[{"title":"A","level":"rouge"}]}'
	   '{"events":[{"title":"Sans date"}]}'
	   '{"events":[{"title":"A","day":"2026-12-10","time":"9h"}]}'
	   '{"links":[{"title":"Piège","url":"javascript:alert(1)"}]}'
	   '{"links":[{"title":"Ailleurs","url":"//exemple.org"}]}'
	   '{"quick":["fusee"]}' ) do: [ :each |
		self should: [ server savePortalDraft: (self json: each) ] raise: Error description: each ].
	"Rien n'a été enregistré."
	self deny: server portalFile exists.
	self
		should: [ server savePortalDraft: (self json: '{"links":[{"title":"Piège","url":"javascript:alert(1)"}]}') ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: 'Lien « Piège » : une adresse commençant par / ou https:// est attendue.' ]
]

{ #category : 'tests' }
AXPLPortalTest >> testLesDroitsDuPortail [
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/portal')) equals: 'lecture'.
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/portal/draft')) equals: 'administration'.
	self assert: (server requiredPermissionFor: (ZnRequest post: 'http://127.0.0.1/api/portal/draft')) equals: 'administration'.
	self assert: (server requiredPermissionFor: (ZnRequest post: 'http://127.0.0.1/api/portal/preview')) equals: 'administration'.
	self assert: (server requiredPermissionFor: (ZnRequest post: 'http://127.0.0.1/api/portal/publish')) equals: 'administration'.
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/accueil/modifier')) equals: #public
]
