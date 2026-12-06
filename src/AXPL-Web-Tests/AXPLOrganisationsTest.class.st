"
M01 — les organisations : création avec un premier administrateur,
paramètres propres (devise, langue, taux), données isolées (dossiers,
documents, comptes, journal), suspension, gestion réservée aux
administrateurs de la plateforme.
"
Class {
	#name : 'AXPLOrganisationsTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLOrganisationsTest >> clinique [
	^ (server createOrganisation: (self viaJson: (Dictionary new
		at: #name put: 'Clinique Avenir';
		at: #currency put: 'EUR';
		at: #language put: 'mg';
		at: #admin put: (Dictionary new
			at: #login put: 'rasoa';
			at: #name put: 'Rasoa';
			at: #password put: 'mot-de-passe-rasoa';
			yourself);
		yourself))) at: #id
]

{ #category : 'helpers' }
AXPLOrganisationsTest >> ids [
	^ (server dossiersJson collect: [ :each | each at: #id ]) asArray
]

{ #category : 'helpers' }
AXPLOrganisationsTest >> request: aMethod path: aPath token: aToken [
	| request |
	request := ZnRequest method: aMethod asUppercase asSymbol url: 'http://127.0.0.1:8080' , aPath.
	request headers at: 'Host' put: '127.0.0.1:8080'.
	aToken ifNotNil: [ request headers at: 'Cookie' put: 'axpl_session=' , aToken ].
	aMethod = 'POST' ifTrue: [ request entity: (ZnEntity with: '{}' type: ZnMimeType applicationJson) ].
	^ request
]

{ #category : 'running' }
AXPLOrganisationsTest >> setUp [
	super setUp.
	AXPLPassword iterations: 3.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'axpl' / 'dossiers';
		yourself
]

{ #category : 'running' }
AXPLOrganisationsTest >> tearDown [
	AXPLPassword iterations: nil.
	AXPLCurrency default: nil.
	AXPLFormula rates: nil.
	super tearDown
]

{ #category : 'helpers' }
AXPLOrganisationsTest >> tokenOf: aLogin [
	(server accounts userNamed: aLogin) mustChange: false.
	^ server accounts login: aLogin password: 'mot-de-passe-' , aLogin agent: 'test'
]

{ #category : 'helpers' }
AXPLOrganisationsTest >> viaJson: aDictionary [
	^ (NeoJSONReader on: (NeoJSONWriter toString: aDictionary) readStream)
		propertyNamesAsSymbols: true;
		next
]

{ #category : 'tests' }
AXPLOrganisationsTest >> testChaqueOrganisationASesPropresDonnees [
	| id |
	id := self clinique.
	self assert: id equals: 'clinique-avenir'.
	self assert: (server dossiersDirectoryOf: id) exists.
	"La principale garde ses données à leur place."
	server createDossier: 'p-1'.
	server withOrganisation: id do: [
		self assert: server dossiersJson isEmpty.
		server createDossier: 'o-1'.
		server dossier: 'o-1' do: [ server saveDossier: 'o-1' ].
		self assert: self ids equals: #( 'o-1' ).
		"Ses paramètres à elle : nom, devise, langue."
		self assert: (server settings at: #organisation) equals: 'Clinique Avenir'.
		self assert: (server settings at: #currency) equals: 'EUR'.
		self assert: (server settings at: #language) equals: 'mg'.
		self assert: AXPLCurrency default equals: 'EUR'.
		"Un domaine créé ici n'existe que pour elle."
		server createSector: 'Consultations'.
		self assert: server sectorsJson size equals: 1 ].
	self assert: self ids equals: #( 'p-1' ).
	self assert: server sectorsJson isEmpty.
	self assert: AXPLCurrency default equals: 'MGA'.
	self deny: ((server dossiersDirectory / 'o-1.ston') exists).
	self assert: (((server dossiersDirectoryOf: id) / 'o-1.ston') exists).
	"Relu par un autre serveur (redémarrage) : l'organisation et ses données."
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		yourself.
	self assert: (server organisationNamed: id) name equals: 'Clinique Avenir'.
	server withOrganisation: id do: [ self assert: self ids equals: #( 'o-1' ) ].
	self deny: (self ids includes: 'o-1')
]

{ #category : 'tests' }
AXPLOrganisationsTest >> testLesComptesSontRattachesASonOrganisation [
	| id rasoa platform |
	server accounts setupLogin: 'admin' name: 'Admin' password: 'un-bon-mot-de-passe'.
	id := self clinique.
	rasoa := server accounts userNamed: 'rasoa'.
	self assert: rasoa organisation equals: id.
	self assert: rasoa isAdministrator.
	self deny: rasoa isPlatformAdministrator.
	self assert: (server accounts userNamed: 'admin') isPlatformAdministrator.
	"Chaque administrateur ne voit et ne gère que les comptes de son organisation."
	self assert: ((server usersJson at: #users) collect: [ :each | each at: #login ]) asArray equals: #( 'admin' ).
	server withOrganisation: id do: [
		self assert: ((server usersJson at: #users) collect: [ :each | each at: #login ]) asArray equals: #( 'rasoa' ).
		self should: [ server resetPasswordOf: 'admin' ] raise: Error.
		server createUserFrom: (Dictionary new at: #login put: 'hery'; at: #name put: 'Hery'; at: #role put: 'agent'; yourself) ].
	self assert: (server accounts userNamed: 'hery') organisation equals: id.
	"Le dernier administrateur actif se compte par organisation."
	self
		should: [ server accounts update: 'rasoa' with: (Dictionary new at: #active put: false; yourself) by: nil ]
		raise: Error.
	platform := server organisationsJson at: #organisations.
	self assert: (platform collect: [ :each | each at: #id ]) asArray equals: { 'principale'. id }.
	self assert: ((platform second at: #admins) collect: [ :each | each at: #login ]) asArray equals: #( 'rasoa' ).
	self assert: (platform second at: #users) equals: 2.
	"Un identifiant déjà pris ou un mot de passe trop faible : rien n'est créé."
	self
		should: [ server createOrganisation: (self viaJson: (Dictionary new
			at: #name put: 'École'; at: #admin put: (Dictionary new at: #login put: 'rasoa'; at: #name put: 'X'; yourself); yourself)) ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: 'L''identifiant « rasoa » est déjà pris.' ].
	self should: [ server createOrganisation: (self viaJson: (Dictionary new
			at: #name put: 'École'; at: #admin put: (Dictionary new at: #login put: 'bema'; at: #name put: 'X'; at: #password put: '123'; yourself); yourself)) ]
		raise: Error.
	self should: [ server createOrganisation: (self viaJson: (Dictionary new at: #name put: 'École'; yourself)) ] raise: Error.
	self assert: server organisations size equals: 1
]

{ #category : 'tests' }
AXPLOrganisationsTest >> testSuspendreUneOrganisationFermeSesSessions [
	| id admin rasoa result |
	server accounts setupLogin: 'admin' name: 'Admin' password: 'mot-de-passe-admin'.
	id := self clinique.
	admin := self tokenOf: 'admin'.
	rasoa := self tokenOf: 'rasoa'.
	"Le serveur sert à chacun les données de son organisation."
	server withOrganisation: id do: [ server createDossier: 'o-1' ].
	result := server guarded: (self request: 'GET' path: '/api/dossiers' token: rasoa) do: [ self ids ].
	self assert: result equals: #( 'o-1' ).
	result := server guarded: (self request: 'GET' path: '/api/dossiers' token: admin) do: [ self ids ].
	self deny: (result includes: 'o-1').
	"Seule la plateforme gère les organisations."
	result := server guarded: (self request: 'GET' path: '/api/organisations' token: rasoa) do: [ self fail ].
	self assert: result code equals: 403.
	self assert: (server guarded: (self request: 'GET' path: '/api/organisations' token: admin) do: [ server ok ]) isDictionary.
	"Suspendue : ses sessions sont fermées, et elle ne se reconnecte plus."
	server updateOrganisation: id with: (Dictionary new at: #state put: 'suspendu'; yourself).
	self assert: (server isSuspendedOrganisation: id).
	result := server guarded: (self request: 'GET' path: '/api/dossiers' token: rasoa) do: [ self fail ].
	self assert: result code equals: 401.
	rasoa := server accounts login: 'rasoa' password: 'mot-de-passe-rasoa' agent: 'test'.
	result := server guarded: (self request: 'GET' path: '/api/dossiers' token: rasoa) do: [ self fail ].
	self assert: result code equals: 403.
	self assert: ((NeoJSONReader fromString: result contents) at: 'error')
		equals: 'L''organisation « Clinique Avenir » est suspendue : adressez-vous à l''administrateur de la plateforme.'.
	"Ses données restent ; réactivée, tout revient."
	server updateOrganisation: id with: (Dictionary new at: #state put: 'actif'; yourself).
	self assert: (server guarded: (self request: 'GET' path: '/api/dossiers' token: rasoa) do: [ self ids ]) equals: #( 'o-1' ).
	"La principale ne se suspend pas ; un état inconnu est refusé."
	self should: [ server updateOrganisation: 'principale' with: (Dictionary new at: #state put: 'suspendu'; yourself) ] raise: Error.
	self should: [ server updateOrganisation: id with: (Dictionary new at: #state put: 'ferme'; yourself) ] raise: Error.
	self assert: (server organisationNamed: id) isActive
]

{ #category : 'tests' }
AXPLOrganisationsTest >> testLesParametresDeLOrganisation [
	| json |
	json := server updateSettings: (self viaJson: (Dictionary new
		at: #phone put: '034 00 000 00';
		at: #email put: 'contact@exemple.mg';
		at: #language put: 'en';
		at: #logo put: 'data:image/png;base64,iVBORw0KGgo=';
		yourself)).
	self assert: (json at: #language) equals: 'en'.
	self assert: (json at: #logo) equals: 'data:image/png;base64,iVBORw0KGgo='.
	self assert: ((json at: #languages) collect: [ :each | each at: #id ]) asArray equals: #( 'fr' 'mg' 'en' ).
	self should: [ server updateSettings: (Dictionary new at: #language put: 'de'; yourself) ] raise: Error.
	self should: [ server updateSettings: (Dictionary new at: #email put: 'pas une adresse'; yourself) ] raise: Error.
	self should: [ server updateSettings: (Dictionary new at: #logo put: 'javascript:alert(1)'; yourself) ] raise: Error.
	self assert: (server settings at: #email) equals: 'contact@exemple.mg'
]
