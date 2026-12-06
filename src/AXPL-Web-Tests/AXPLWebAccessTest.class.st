"
M10 — le serveur web et les comptes : chaque route demande une
permission, une requête sans session est refusée (401), un rôle
insuffisant aussi (403), le cookie de session est HttpOnly et
SameSite=Strict, et un compte restreint ne voit que les documents de ses
domaines d'activité. Avec de vraies requêtes Zinc, sans démarrer de
serveur.
"
Class {
	#name : 'AXPLWebAccessTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLWebAccessTest >> cookieOf: aResponse [
	"Le jeton posé par une réponse de connexion."
	| header |
	header := aResponse headers at: 'Set-Cookie'.
	^ ((header substrings: ';') first substrings: '=') second
]

{ #category : 'helpers' }
AXPLWebAccessTest >> jsonOf: aResponse [
	^ NeoJSONReader fromString: aResponse contents
]

{ #category : 'helpers' }
AXPLWebAccessTest >> method: aMethod path: aPath [
	^ self method: aMethod path: aPath json: nil token: nil
]

{ #category : 'helpers' }
AXPLWebAccessTest >> method: aMethod path: aPath json: aStringOrNil token: aTokenOrNil [
	| request |
	request := ZnRequest method: aMethod asUppercase asSymbol url: 'http://127.0.0.1:8080' , aPath.
	request headers at: 'Host' put: '127.0.0.1:8080'.
	aTokenOrNil ifNotNil: [ :token | request headers at: 'Cookie' put: 'theme=sombre; axpl_session=' , token ].
	aStringOrNil ifNotNil: [ request entity: (ZnEntity with: aStringOrNil type: ZnMimeType applicationJson) ].
	^ request
]

{ #category : 'helpers' }
AXPLWebAccessTest >> permissionOf: aMethod path: aPath [
	^ server requiredPermissionFor: (self method: aMethod path: aPath)
]

{ #category : 'running' }
AXPLWebAccessTest >> setUp [
	super setUp.
	AXPLPassword iterations: 3.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'dossiers';
		yourself
]

{ #category : 'running' }
AXPLWebAccessTest >> tearDown [
	AXPLPassword iterations: nil.
	super tearDown
]

{ #category : 'helpers' }
AXPLWebAccessTest >> tokenFor: aLogin role: aRole sectors: aCollection [
	"Un compte de ce rôle, mot de passe déjà changé, connecté."
	| created |
	created := server accounts createLogin: aLogin name: aLogin role: aRole sectors: aCollection password: 'mot-de-passe-' , aLogin.
	created key mustChange: false.
	^ server accounts login: aLogin password: 'mot-de-passe-' , aLogin agent: 'test'
]

{ #category : 'tests' }
AXPLWebAccessTest >> testChaqueRouteDemandeSaPermission [
	self assert: (self permissionOf: 'GET' path: '/') equals: #public.
	self assert: (self permissionOf: 'GET' path: '/dossiers/x') equals: #public.
	self assert: (self permissionOf: 'GET' path: '/app.js') equals: #public.
	self assert: (self permissionOf: 'POST' path: '/api/session') equals: #public.
	self assert: (self permissionOf: 'POST' path: '/api/setup') equals: #public.
	self assert: (self permissionOf: 'POST' path: '/api/me/password') equals: #signedIn.
	self assert: (self permissionOf: 'GET' path: '/api/dossiers') equals: 'lecture'.
	self assert: (self permissionOf: 'GET' path: '/api/dossiers/x/form') equals: 'lecture'.
	self assert: (self permissionOf: 'POST' path: '/api/dossiers') equals: 'creation'.
	self assert: (self permissionOf: 'POST' path: '/api/dossiers/x/save-as') equals: 'creation'.
	self assert: (self permissionOf: 'POST' path: '/api/dossiers/x/field') equals: 'modification'.
	self assert: (self permissionOf: 'POST' path: '/api/dossiers/x/save') equals: 'modification'.
	self assert: (self permissionOf: 'DELETE' path: '/api/dossiers/x') equals: 'suppression'.
	self assert: (self permissionOf: 'POST' path: '/api/dossiers/x/psi/rename') equals: 'publication'.
	self assert: (self permissionOf: 'POST' path: '/api/domains') equals: 'publication'.
	self assert: (self permissionOf: 'DELETE' path: '/api/sectors/s') equals: 'publication'.
	self assert: (self permissionOf: 'POST' path: '/api/models/m/letterhead') equals: 'publication'.
	self assert: (self permissionOf: 'GET' path: '/api/users') equals: 'administration'.
	self assert: (self permissionOf: 'POST' path: '/api/users/x/password') equals: 'administration'.
	self assert: (self permissionOf: 'DELETE' path: '/api/sessions/x') equals: 'administration'.
	"Les routes sans /api (l'objet de démarrage) aussi."
	self assert: (self permissionOf: 'GET' path: '/form') equals: 'lecture'.
	self assert: (self permissionOf: 'POST' path: '/field') equals: 'modification'.
	self assert: (self permissionOf: 'POST' path: '/psi/undo') equals: 'publication'.
	"Une route inconnue est fermée."
	self assert: (self permissionOf: 'POST' path: '/api/inconnue') equals: 'administration'.
	self assert: (self permissionOf: 'POST' path: '/inconnue') equals: 'administration'
]

{ #category : 'tests' }
AXPLWebAccessTest >> testLaConnexionPoseUnCookieProtege [
	| response cookie token json |
	server accounts setupLogin: 'admin' name: 'Doris' password: 'un-bon-mot-de-passe'.
	response := server loginFrom: (self method: 'POST' path: '/api/session'
		json: '{"login":"admin","password":"faux"}' token: nil).
	self assert: response code equals: 401.
	self assert: ((self jsonOf: response) at: 'error') equals: 'Identifiant ou mot de passe incorrect.'.
	response := server loginFrom: (self method: 'POST' path: '/api/session'
		json: '{"login":"admin","password":"un-bon-mot-de-passe"}' token: nil).
	cookie := response headers at: 'Set-Cookie'.
	self assert: (cookie beginsWith: 'axpl_session=').
	self assert: (cookie includesSubstring: 'HttpOnly').
	self assert: (cookie includesSubstring: 'SameSite=Strict').
	self assert: (cookie includesSubstring: 'Path=/').
	json := self jsonOf: response.
	self assert: ((json at: 'user') at: 'login') equals: 'admin'.
	self assert: (((json at: 'user') at: 'permissions') includes: 'administration').
	self deny: ((json at: 'user') includesKey: 'hash').
	token := self cookieOf: response.
	self assert: (server userOf: (self method: 'GET' path: '/api/dossiers' json: nil token: token)) login equals: 'admin'.
	"Déconnexion : le cookie est effacé, la session fermée."
	response := server logoutFrom: (self method: 'DELETE' path: '/api/session' json: nil token: token).
	self assert: ((response headers at: 'Set-Cookie') includesSubstring: 'Max-Age=0').
	self assert: (server userOf: (self method: 'GET' path: '/api/dossiers' json: nil token: token)) isNil
]

{ #category : 'tests' }
AXPLWebAccessTest >> testLaPremiereInstallationPuisPlusJamais [
	| response json |
	self assert: ((server sessionJsonFor: nil) at: #setup).
	response := server setupFrom: (self method: 'POST' path: '/api/setup'
		json: '{"login":"admin","name":"Doris","password":"un-bon-mot-de-passe"}' token: nil).
	json := self jsonOf: response.
	self assert: ((json at: 'user') at: 'role') equals: 'administrateur'.
	self deny: (json at: 'setup').
	self assert: ((response headers at: 'Set-Cookie') beginsWith: 'axpl_session=').
	"Une seconde installation est refusée, même par la route."
	json := server guarded: (self method: 'POST' path: '/api/setup'
		json: '{"login":"pirate","name":"","password":"un-bon-mot-de-passe"}' token: nil)
		do: [ server setupFrom: (self method: 'POST' path: '/api/setup'
			json: '{"login":"pirate","name":"","password":"un-bon-mot-de-passe"}' token: nil) ].
	self assert: (json at: #error) equals: 'AXΨL est déjà installé : connectez-vous.'.
	self assert: (server accounts userNamed: 'pirate') isNil
]

{ #category : 'tests' }
AXPLWebAccessTest >> testSansSessionOuSansDroitLaRequeteEstRefusee [
	| agent lecteur result |
	server accounts setupLogin: 'admin' name: '' password: 'un-bon-mot-de-passe'.
	agent := self tokenFor: 'agent' role: 'agent' sectors: #().
	lecteur := self tokenFor: 'lecteur' role: 'lecteur' sectors: #().
	"Sans session : 401."
	result := server guarded: (self method: 'GET' path: '/api/dossiers') do: [ #() ].
	self assert: result code equals: 401.
	self assert: ((self jsonOf: result) at: 'error') equals: 'Connectez-vous pour continuer.'.
	"Un lecteur lit, mais ne crée pas de dossier (403, avec la raison)."
	self assert: (server guarded: (self method: 'GET' path: '/api/dossiers' json: nil token: lecteur) do: [ #() ]) equals: #().
	result := server guarded: (self method: 'POST' path: '/api/dossiers' json: '{}' token: lecteur) do: [ self fail ].
	self assert: result code equals: 403.
	self assert: ((self jsonOf: result) at: 'error') equals: 'Votre rôle (Lecteur) ne permet pas de créer des dossiers.'.
	"Un agent crée un dossier, mais ne modifie pas la structure (Ψ) ni les comptes."
	self assert: ((server guarded: (self method: 'POST' path: '/api/dossiers' json: '{}' token: agent) do: [ server ok ]) at: #ok).
	self assert: (server guarded: (self method: 'POST' path: '/api/dossiers/x/psi/rename' json: '{}' token: agent) do: [ self fail ]) code equals: 403.
	self assert: (server guarded: (self method: 'GET' path: '/api/users' json: nil token: agent) do: [ self fail ]) code equals: 403.
	"Un compte dont le mot de passe doit changer ne fait rien d'autre."
	(server accounts userNamed: 'agent') mustChange: true.
	result := server guarded: (self method: 'GET' path: '/api/dossiers' json: nil token: agent) do: [ self fail ].
	self assert: ((self jsonOf: result) at: 'error') equals: 'Changez votre mot de passe avant de continuer.'.
	self assert: ((server guarded: (self method: 'GET' path: '/api/session' json: nil token: agent)
		do: [ server sessionJsonFor: (server userOf: (self method: 'GET' path: '/api/session' json: nil token: agent)) ])
		at: #user) notNil
]

{ #category : 'tests' }
AXPLWebAccessTest >> testSansAuthentificationToutEstOuvert [
	"Pour une démonstration locale seulement."
	server authentication: false.
	self assert: (server guarded: (self method: 'POST' path: '/api/domains' json: '{}' token: nil) do: [ 42 ]) equals: 42.
	self deny: ((server sessionJsonFor: nil) at: #setup)
]

{ #category : 'tests' }
AXPLWebAccessTest >> testUnAdministrateurCreeEtGereLesComptes [
	| admin created session |
	server accounts setupLogin: 'admin' name: 'Doris' password: 'un-bon-mot-de-passe'.
	admin := server accounts userNamed: 'admin'.
	created := AXPLCurrentUser value: admin during: [
		server createUserFrom: (server jsonBodyOf: (AXPLFakeWebRequest withJson: '{"login":"Rakoto","name":"Jean Rakoto","role":"agent"}')) ].
	self assert: ((created at: #user) at: #login) equals: 'rakoto'.
	self assert: ((created at: #user) at: #mustChange).
	self assert: (created at: #temporaryPassword) size equals: 12.
	self should: [ server createUserFrom: (server jsonBodyOf: (AXPLFakeWebRequest withJson: '{"login":"x2","role":"agent","sectors":["inconnu"]}')) ] raise: Error.
	AXPLCurrentUser value: admin during: [
		server updateUser: 'rakoto' from: (server jsonBodyOf: (AXPLFakeWebRequest withJson: '{"role":"lecteur","name":"J. Rakoto"}')) ].
	self assert: (server accounts userNamed: 'rakoto') role equals: 'lecteur'.
	self should: [
		AXPLCurrentUser value: admin during: [
			server updateUser: 'admin' from: (server jsonBodyOf: (AXPLFakeWebRequest withJson: '{"active":false}')) ] ] raise: Error.
	self assert: ((server usersJson at: #users) collect: [ :each | each at: #login ]) asArray equals: #( 'admin' 'rakoto' ).
	self assert: (server usersJson at: #roles) size equals: 5.
	"Les sessions ouvertes, et leur révocation."
	server accounts login: 'rakoto' password: ((server resetPasswordOf: 'rakoto') at: #temporaryPassword) agent: 'Firefox'.
	session := (server sessionsJsonFor: (self method: 'GET' path: '/api/sessions')) first.
	self assert: (session at: #login) equals: 'rakoto'.
	self assert: (session at: #agent) equals: 'Firefox'.
	server accounts revokeSession: (session at: #id).
	self assert: (server sessionsJsonFor: (self method: 'GET' path: '/api/sessions')) isEmpty
]

{ #category : 'tests' }
AXPLWebAccessTest >> testUnCompteRestreintNeVoitQueLesDocumentsDeSesDomaines [
	| hopital user models |
	hopital := (server createSector: 'Hôpital') at: #id.
	server addDocument: (Dictionary new at: #model put: 'ClientHopital'; yourself) toSector: hopital.
	server createDossier: 'patient-1' model: 'ClientHopital'.
	server createDossier: 'etudiant-1' model: 'Etudiant'.
	user := AXPLUser new login: 'infirmier'; role: 'agent'; sectors: { hopital }; yourself.
	AXPLCurrentUser value: user during: [
		models := server modelsJson collect: [ :each | each at: #model ].
		self assert: models asArray equals: #( 'ClientHopital' ).
		self assert: (server sectorsJson collect: [ :each | each at: #id ]) asArray equals: { hopital }.
		self assert: (server dossiersJson collect: [ :each | each at: #id ]) asArray equals: #( 'patient-1' ).
		self assert: (server dossier: 'etudiant-1' do: [ self fail ]) code equals: 403.
		self assert: ((server dossier: 'patient-1' do: [ 42 ]) = 42).
		self should: [ server createDossier: 'etudiant-2' model: 'Etudiant' ] raise: Error.
		self should: [ server definitionOf: 'Etudiant' ] raise: Error ].
	"Sans restriction : tout."
	user sectors: #().
	AXPLCurrentUser value: user during: [
		self assert: (server dossiersJson collect: [ :each | each at: #id ]) asArray equals: #( 'etudiant-1' 'patient-1' ) ]
]
