"
M15 — l'assistant : une proposition à partir d'une description, vérifiée
comme toute description, jamais publiée sans l'approbation d'une
personne ; et le relevé des incohérences d'un document.
"
Class {
	#name : 'AXPLAssistantTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLAssistantTest >> json: aString [
	^ server jsonBodyOf: (AXPLFakeWebRequest withJson: aString)
]

{ #category : 'helpers' }
AXPLAssistantTest >> labelsOf: aResult [
	^ (((aResult at: #proposal) at: #fields) collect: [ :each | each at: #label ]) asArray
]

{ #category : 'running' }
AXPLAssistantTest >> setUp [
	super setUp.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'axpl' / 'dossiers';
		yourself
]

{ #category : 'running' }
AXPLAssistantTest >> tearDown [
	AXPLAssistant engine: nil.
	super tearDown
]

{ #category : 'tests' }
AXPLAssistantTest >> testProposerUnFormulaireDepuisUneDescription [
	| result labels |
	result := AXPLAssistant new propose: 'Inscription au club : nom, prénom, date de naissance, téléphone, courriel,
langues parlées, date de début et date de fin, signature.'.
	self assert: ((result at: #proposal) at: #title) equals: 'Inscription au club'.
	labels := self labelsOf: result.
	self assert: labels equals: #( 'Prénom' 'Nom' 'Date de naissance' 'Téléphone' 'Courriel' 'Date de début' 'Date de fin' 'Langues' 'Signature' ).
	"« date de naissance » ne propose pas aussi une « Date »."
	self deny: (labels includes: 'Date').
	"Les règles et les explications viennent avec les champs."
	self assert: ((((result at: #proposal) at: #fields) detect: [ :f | (f at: #label) = 'Langues' ]) at: #type) equals: 'multiselect'.
	self assert: (((((result at: #proposal) at: #fields) detect: [ :f | (f at: #label) = 'Nom' ]) at: #explanations) at: 'simple') notEmpty.
	self assert: (((result at: #proposal) at: #checks) collect: [ :c | c at: #left ]) asArray equals: #( 'Date de fin' ).
	self assert: (result at: #notes) notEmpty.
	"Une facture : un tableau d'articles et son total, pas de montant à part."
	labels := self labelsOf: (AXPLAssistant new propose: 'Facture : produits, prix et total').
	self assert: (labels includes: 'Articles').
	self assert: (labels includes: 'Total').
	self deny: (labels includes: 'Montant').
	"Rien de reconnu : un point de départ, signalé."
	result := AXPLAssistant new propose: 'Quelque chose de très particulier'.
	self assert: (self labelsOf: result) equals: #( 'Nom' 'Remarques' ).
	self should: [ AXPLAssistant new propose: '   ' ] raise: Error
]

{ #category : 'tests' }
AXPLAssistantTest >> testUnMoteurExterneEstVerifieCommeLesRegles [
	AXPLAssistant engine: [ :text |
		Dictionary new
			at: #title put: 'Proposé ailleurs';
			at: #fields put: { Dictionary new at: #label put: 'Âge'; at: #type put: 'âge en années'; yourself };
			yourself ].
	self
		should: [ AXPLAssistant new propose: 'une fiche' ]
		raise: Error
		withExceptionDo: [ :err | self assert: (err messageText beginsWith: 'La proposition de l''assistant est invalide : ') ].
	AXPLAssistant engine: [ :text | 'pas une description' ].
	self should: [ AXPLAssistant new propose: 'une fiche' ] raise: Error.
	AXPLAssistant engine: [ :text |
		Dictionary new
			at: #title put: 'Proposé ailleurs';
			at: #fields put: { Dictionary new at: #label put: 'Âge'; at: #type put: 'integer'; yourself };
			yourself ].
	self assert: (self labelsOf: (AXPLAssistant new propose: 'une fiche')) equals: #( 'Âge' )
]

{ #category : 'tests' }
AXPLAssistantTest >> testReleveLesIncoherences [
	| warnings |
	warnings := AXPLAssistant new review: (self json: '{"title":"Règlement","fields":[
		{"label":"Début","type":"date","required":true},
		{"label":"Fin","type":"date"},
		{"label":"Ancien code","type":"string","required":true,"active":false},
		{"label":"Mode","type":"select","options":["Espèces"]},
		{"label":"Montant","type":"money"},
		{"label":"Note","type":"string","condition":{"field":"Ancien code","op":"rempli"}}]}').
	#( '« Ancien code » est obligatoire mais jamais montré (inactif ou section masquée) : il ne sera jamais demandé.'
	   '« Mode » ne propose qu''un seul choix.'
	   '« Montant » accepte un montant négatif : donnez-lui un minimum de 0 si ce n''est pas voulu.'
	   '« Note » dépend de « Ancien code », qui n''est jamais montré.'
	   '« Fin » et « Début » : ajoutez un contrôle (la fin après le début).' ) do: [ :each |
		self assert: (warnings includes: each) description: each ].
	self deny: (warnings anySatisfy: [ :each | each beginsWith: 'Aucun champ montré' ]).
	"Une description invalide : la raison du refus."
	self assert: (AXPLAssistant new review: (self json: '{"title":"","fields":[]}')) size equals: 1
]

{ #category : 'tests' }
AXPLAssistantTest >> testUnePropositionNEstPublieeQuApprouvee [
	| proposal body |
	proposal := (server assistantProposal: (self json: '{"description":"Fiche visiteur : nom, téléphone"}')) at: #proposal.
	self assert: (server domains noneSatisfy: [ :each | each title = 'Fiche visiteur' ]).
	body := self json: (NeoJSONWriter toString: proposal).
	body at: #assisted put: true.
	self
		should: [ server createDomain: body ]
		raise: Error
		withExceptionDo: [ :err |
			self assert: err messageText equals: 'Une proposition de l''assistant doit être relue et approuvée par une personne avant l''enregistrement.' ].
	self assert: (server domains noneSatisfy: [ :each | each title = 'Fiche visiteur' ]).
	body at: #approved put: true.
	self assert: ((server createDomain: body) at: #ok).
	self assert: (server domains anySatisfy: [ :each | each title = 'Fiche visiteur' ]).
	"La route demande le droit de publier."
	self assert: (server requiredPermissionFor: (ZnRequest post: 'http://127.0.0.1/api/assistant/propose')) equals: 'publication'
]
