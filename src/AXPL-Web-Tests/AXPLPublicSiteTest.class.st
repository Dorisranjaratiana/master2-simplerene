"
La page publique (sans compte ni connexion) : contenu par défaut,
brouillon, aperçu et publication, vérifications, images, messages et
demandes de compte, droits des routes.
"
Class {
	#name : 'AXPLPublicSiteTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLPublicSiteTest >> block: aType of: aJson [
	^ (aJson at: #blocks) detect: [ :each | (each at: #type) = aType ] ifNone: [ nil ]
]

{ #category : 'helpers' }
AXPLPublicSiteTest >> day: anInteger [
	^ (Date today addDays: anInteger) yyyymmdd
]

{ #category : 'helpers' }
AXPLPublicSiteTest >> json: aString [
	^ server jsonBodyOf: (AXPLFakeWebRequest withJson: aString)
]

{ #category : 'helpers' }
AXPLPublicSiteTest >> png [
	^ 'data:image/png;base64,' , #[137 80 78 71 13 10 26 10 0 0 0 13 73 72 68 82] base64Encoded
]

{ #category : 'helpers' }
AXPLPublicSiteTest >> request: aKind email: anEmail [
	^ self json: '{"kind":"' , aKind , '","name":"Rasoa Vola","email":"' , anEmail , '","organisation":"Clinique","message":"Bonjour, je souhaite un compte.","consent":true}'
]

{ #category : 'running' }
AXPLPublicSiteTest >> setUp [
	super setUp.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'axpl' / 'dossiers';
		yourself
]

{ #category : 'tests' }
AXPLPublicSiteTest >> testLaPageParDefaut [
	| json |
	json := server publicJson.
	self assert: (json at: #name) equals: 'AXΨL Platform'.
	self assert: ((json at: #blocks) collect: [ :each | each at: #type ]) asArray
		equals: #( 'hero' 'solutions' 'news' 'events' 'sectors' 'cta' ).
	self assert: ((self block: 'hero' of: json) at: #title) equals: 'Simplifiez la gestion de vos activités.'.
	self assert: ((self block: 'solutions' of: json) at: #items) size equals: 4.
	self assert: ((self block: 'sectors' of: json) at: #items) first equals: 'Éducation'.
	self assert: (((json at: #pages) at: #privacy) at: #title) equals: 'Confidentialité'.
	"Un visiteur : ni connecté, ni administrateur."
	self deny: (json at: #signedIn).
	self deny: (json at: #canEdit)
]

{ #category : 'tests' }
AXPLPublicSiteTest >> testBrouillonApercuPublication [
	| config result preview json titles |
	config := self json: '{"name":"Clinique Ainga","blocks":[
		{"type":"hero","active":true},{"type":"news","title":"À la une","active":true},
		{"type":"events","active":true},{"type":"solutions","active":false}],
	 "hero":{"eyebrow":"Santé","title":"Vos dossiers patients en ligne","text":"Simple et sûr."},
	 "news":[
		{"kind":"actualite","title":"Nouveau service","date":"' , (self day: -1) , '"},
		{"kind":"annonce","title":"Fermeture exceptionnelle","until":"' , (self day: 2) , '"},
		{"kind":"actualite","title":"Expirée","until":"' , (self day: -1) , '"},
		{"kind":"actualite","title":"Vidéo","link":"https://exemple.org/video"}],
	 "events":[{"title":"Portes ouvertes","day":"' , (self day: 5) , '","time":"14:30","place":"Hall"},{"title":"Passé","day":"' , (self day: -3) , '"}],
	 "sectors":["Santé","Santé","Éducation"," "],
	 "contact":{"email":"contact@ainga.mg","phone":"034 00 000 00"},
	 "pages":{"about":{"text":"Notre histoire."}}}'.
	result := server savePublicSiteDraft: config.
	self assert: (result at: #unpublished).
	"Le brouillon ne change pas la page des visiteurs."
	self assert: (server publicJson at: #name) equals: 'AXΨL Platform'.
	preview := server publicSitePreview: (Dictionary new at: #config put: config; yourself).
	self assert: (preview at: #name) equals: 'Clinique Ainga'.
	"L'ordre choisi ; les blocs désactivés ou absents ne sont pas montrés."
	self assert: ((preview at: #blocks) collect: [ :each | each at: #type ]) asArray equals: #( 'hero' 'news' 'events' ).
	server publishPublicSite.
	json := server publicJson.
	self assert: ((self block: 'hero' of: json) at: #eyebrow) equals: 'Santé'.
	self assert: ((self block: 'news' of: json) at: #title) equals: 'À la une'.
	"Les annonces d'abord, puis les plus récentes ; l'expirée n'y est plus."
	titles := ((self block: 'news' of: json) at: #items) collect: [ :each | each at: #title ].
	self assert: titles asArray equals: #( 'Fermeture exceptionnelle' 'Vidéo' 'Nouveau service' ).
	self assert: ((((self block: 'news' of: json) at: #items) second) at: #link) equals: 'https://exemple.org/video'.
	"Jamais les dates de publication."
	self deny: ((((self block: 'news' of: json) at: #items) first) includesKey: #until).
	self assert: (((self block: 'events' of: json) at: #items) collect: [ :each | each at: #title ]) asArray equals: #( 'Portes ouvertes' ).
	self assert: ((json at: #contact) at: #email) equals: 'contact@ainga.mg'.
	self assert: (((json at: #pages) at: #about) at: #title) equals: 'À propos'.
	self assert: (((json at: #pages) at: #about) at: #text) equals: 'Notre histoire.'.
	"Les secteurs : sans doublon ni vide."
	self assert: ((server publicSite published) at: #sectors) asArray equals: #( 'Santé' 'Éducation' ).
	"Relu depuis le fichier."
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		yourself.
	self assert: (server publicJson at: #name) equals: 'Clinique Ainga'
]

{ #category : 'tests' }
AXPLPublicSiteTest >> testLaConfigurationEstVerifiee [
	#( '{"blocks":[{"type":"tasks"}]}'
	   '{"blocks":[{"type":"hero"},{"type":"hero"}]}'
	   '{"hero":{"text":"sans titre"}}'
	   '{"hero":{"title":"A","image":"../../axpl-utilisateurs/comptes.ston"}}'
	   '{"hero":{"title":"A","image":"0123456789abcdef0123456789abcdef.png"}}'
	   '{"news":[{"title":"A","kind":"rumeur"}]}'
	   '{"news":[{"title":"A","link":"javascript:alert(1)"}]}'
	   '{"news":[{"title":"A","from":"2026-02-30"}]}'
	   '{"events":[{"title":"A","day":"2026-12-10","time":"25:00"}]}'
	   '{"solutions":[{"text":"sans titre"}]}'
	   '{"contact":{"email":"pas-une-adresse"}}' ) do: [ :each |
		self should: [ server savePublicSiteDraft: (self json: each) ] raise: Error description: each ].
	self deny: server publicSiteFile exists.
	self
		should: [ server savePublicSiteDraft: (self json: '{"news":[{"title":"Piège","link":"javascript:alert(1)"}]}') ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: 'Actualité « Piège » (lien) : une adresse commençant par / ou https:// est attendue.' ]
]

{ #category : 'tests' }
AXPLPublicSiteTest >> testLesImages [
	| name response |
	name := (server uploadPublicImage: (Dictionary new at: #data put: self png; yourself)) at: #image.
	self assert: (name endsWith: '.png').
	self assert: (AXPLPublicSite isImageName: name).
	response := server publicImageResponse: name.
	self assert: response code equals: 200.
	self assert: (response contentType matches: (ZnMimeType fromString: 'image/png')).
	"Citée dans la page : acceptée."
	server savePublicSiteDraft: (self json: '{"hero":{"title":"A","image":"' , name , '"}}').
	"Une image SVG, un faux PNG (du texte), un autre fichier : refusés."
	self should: [ server uploadPublicImage: (Dictionary new at: #data put: 'data:image/svg+xml;base64,PHN2Zy8+'; yourself) ] raise: Error.
	self should: [ server uploadPublicImage: (Dictionary new at: #data put: 'data:image/png;base64,' , 'Bonjour, je suis du texte.' utf8Encoded base64Encoded; yourself) ] raise: Error.
	self assert: (server publicImageResponse: '../demandes.ston') code equals: 404.
	self assert: (server publicImageResponse: '0123456789abcdef0123456789abcdef.png') code equals: 404
]

{ #category : 'tests' }
AXPLPublicSiteTest >> testLesDemandes [
	| list id result contact |
	server accounts setupLogin: 'admin' name: 'Admin' password: 'un-bon-mot-de-passe'.
	server submitPublicRequest: (self request: 'compte' email: 'rasoa@exemple.mg').
	server submitPublicRequest: (self request: 'contact' email: 'hery@exemple.mg').
	"Un robot (champ caché rempli) : même réponse, rien n'est gardé."
	self assert: ((server submitPublicRequest: (self json: '{"kind":"contact","name":"x","email":"x@x.mg","message":"x","consent":true,"website":"spam"}')) at: #ok).
	"Adresse, consentement, champs obligatoires : vérifiés."
	self should: [ server submitPublicRequest: (self json: '{"name":"A","email":"pas-une-adresse","message":"B","consent":true}') ] raise: Error.
	self should: [ server submitPublicRequest: (self json: '{"name":"A","email":"a@exemple.mg","message":"B"}') ] raise: Error.
	self should: [ server submitPublicRequest: (self json: '{"email":"a@exemple.mg","message":"B","consent":true}') ] raise: Error.
	"Pas plus de 3 envois par adresse et par heure."
	2 timesRepeat: [ server submitPublicRequest: (self request: 'contact' email: 'hery@exemple.mg') ].
	self should: [ server submitPublicRequest: (self request: 'contact' email: 'HERY@exemple.mg') ] raise: Error.
	list := server requestsJson.
	self assert: (list at: #pending) equals: 4.
	self assert: ((list at: #requests) collect: [ :each | each at: #kind ]) asArray equals: #( 'contact' 'contact' 'contact' 'compte' ).
	"Accepter la demande de compte : le compte existe, à mot de passe temporaire."
	id := (list at: #requests) last at: #id.
	result := server acceptRequest: id with: (self json: '{"login":"rasoa","role":"lecteur"}').
	self assert: (result at: #temporaryPassword) notNil.
	self assert: (server accounts userNamed: 'rasoa') role equals: 'lecteur'.
	self assert: (server accounts userNamed: 'rasoa') name equals: 'Rasoa Vola'.
	self assert: (server accounts userNamed: 'rasoa') mustChange.
	self assert: (server accounts userNamed: 'rasoa') isPlatformAdministrator not.
	self should: [ server acceptRequest: id with: (self json: '{"login":"rasoa2"}') ] raise: Error.
	"Un message ne s'accepte pas ; il se marque traité, une seule fois."
	contact := (list at: #requests) first at: #id.
	self should: [ server acceptRequest: contact with: (self json: '{"login":"hery"}') ] raise: Error.
	server closeRequest: contact status: 'traitee'.
	self should: [ server closeRequest: contact status: 'refusee' ] raise: Error.
	list := server requestsJson.
	self assert: (list at: #pending) equals: 2.
	self assert: ((list at: #requests) last at: #statusTitle) equals: 'Acceptée'.
	self assert: ((list at: #requests) last at: #login) equals: 'rasoa'
]

{ #category : 'tests' }
AXPLPublicSiteTest >> testLesDroitsDeLaPagePublique [
	#( 'http://127.0.0.1/api/public' 'http://127.0.0.1/api/public/images/x.png' ) do: [ :url |
		self assert: (server requiredPermissionFor: (ZnRequest get: url)) equals: #public ].
	self assert: (server requiredPermissionFor: (ZnRequest post: 'http://127.0.0.1/api/public/contact')) equals: #public.
	#( '/api/public-site/draft' '/api/public-site/preview' '/api/public-site/publish' '/api/public-site/images' '/api/requests/x/accept' '/api/requests/x/refuse' '/api/requests/x/done' ) do: [ :path |
		self assert: (server requiredPermissionFor: (ZnRequest post: 'http://127.0.0.1' , path)) equals: #platform ].
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/requests')) equals: #platform.
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/public-site/draft')) equals: #platform.
	#( '/' '/a-propos' '/contact' '/demande-de-compte' '/site/modifier' '/demandes' '/espace' ) do: [ :path |
		self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1' , path)) equals: #public ]
]

{ #category : 'tests' }
AXPLPublicSiteTest >> testRobotsEtPlanDuSite [
	| server request robots sitemap |
	server := AXPLWebServer new.
	request := ZnRequest get: 'http://exemple.mg/robots.txt'.
	request headers at: 'Host' put: 'exemple.mg'.
	robots := (server robotsResponseFor: request) contents.
	self assert: (robots includesSubstring: 'Disallow: /api/').
	self assert: (robots includesSubstring: 'Disallow: /espace').
	self assert: (robots includesSubstring: 'Sitemap: http://exemple.mg/sitemap.xml').
	request headers at: 'X-Forwarded-Proto' put: 'https'.
	sitemap := (server sitemapResponseFor: request) contents.
	self assert: (sitemap includesSubstring: '<loc>https://exemple.mg/contact</loc>').
	self assert: (sitemap includesSubstring: '<loc>https://exemple.mg/</loc>').
	"Un hôte inattendu n'entre pas dans les fichiers."
	request headers at: 'Host' put: 'x"><script>'.
	self deny: ((server robotsResponseFor: request) contents includesSubstring: 'script').
	self deny: ((server sitemapResponseFor: request) contents includesSubstring: 'script')
]

{ #category : 'tests' }
AXPLPublicSiteTest >> testLaLandingPageEstServieATousLesVisiteurs [
	"La landing page présente AXΨL Platform : /decouvrir, son script et son
	style, ouverts à tous et dans le plan du site ; la page / reste le
	portail de l'organisation."
	| server page request |
	server := AXPLWebServer new.
	page := server landingResponse.
	self assert: page isSuccess.
	self assert: page contentType main equals: 'text'.
	self assert: page contentType sub equals: 'html'.
	self assert: (page contents includesSubstring: 'src="/landing.js"').
	self assert: (page contents includesSubstring: 'href="/landing.css"').
	self assert: (page contents includesSubstring: 'href="/demande-de-compte"').
	self assert: (server landingScriptResponse contents includesSubstring: 'axpl-lang').
	self assert: (server landingStyleResponse contents includesSubstring: '.lp-hero').
	#( '/decouvrir' '/landing.js' '/landing.css' ) do: [ :path |
		self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1' , path)) equals: #public ].
	request := ZnRequest get: 'http://exemple.mg/sitemap.xml'.
	request headers at: 'Host' put: 'exemple.mg'.
	self assert: ((server sitemapResponseFor: request) contents includesSubstring: '<loc>http://exemple.mg/decouvrir</loc>')
]
