"
M05 — la bibliothèque de modèles : vierge, prédéfinis (par catégorie :
les modèles sectoriels), personnalisés (enregistrés depuis un document de
l'organisation) et partagés (vus de toutes les organisations). Un modèle
garde structure, champs, règles, calculs, apparence et explications ;
jamais les dossiers ni des données personnelles.
"
Class {
	#name : 'AXPLLibraryTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLLibraryTest >> createDomain: aJsonString [
	^ (server createDomain: (server jsonBodyOf: (AXPLFakeWebRequest withJson: aJsonString))) at: #id
]

{ #category : 'helpers' }
AXPLLibraryTest >> kindsOf: aCollection [
	^ (aCollection collect: [ :each | (each at: #template) -> (each at: #kind) ]) asDictionary
]

{ #category : 'running' }
AXPLLibraryTest >> setUp [
	super setUp.
	AXPLPassword iterations: 3.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'axpl' / 'dossiers';
		yourself
]

{ #category : 'running' }
AXPLLibraryTest >> tearDown [
	AXPLPassword iterations: nil.
	AXPLCurrency default: nil.
	AXPLFormula rates: nil.
	super tearDown
]

{ #category : 'helpers' }
AXPLLibraryTest >> viaJson: aDictionary [
	^ (NeoJSONReader on: (NeoJSONWriter toString: aDictionary) readStream)
		propertyNamesAsSymbols: true;
		next
]

{ #category : 'tests' }
AXPLLibraryTest >> testLaBibliothequeFournitLesModelesDuCahierDesCharges [
	| ids kinds sector |
	ids := (AXPLTemplates all collect: [ :each | each at: #template ]) asSet.
	#( 'vierge' 'facture' 'devis' 'bon-de-commande' 'recu' 'fiche-client' 'fiche-patient'
	   'fiche-inscription' 'fiche-etudiant' 'fiche-employe' 'demande-de-conge' 'fiche-stock'
	   'rapport' 'proces-verbal' 'demande-administrative' 'suivi-de-projet' ) do: [ :id |
		self assert: (ids includes: id) description: id ].
	kinds := self kindsOf: server templatesJson.
	self assert: (kinds at: 'vierge') equals: 'vierge'.
	self assert: (kinds at: 'fiche-stock') equals: 'prédéfini'.
	"Chaque modèle donne un document valide, ajouté à un domaine en un clic."
	sector := (server createSector: 'Tout') at: #id.
	AXPLTemplates all do: [ :each |
		self assert: ((server addDocument: (Dictionary new at: #template put: (each at: #template); yourself) toSector: sector) at: #ok) ].
	"Le stock actuel se calcule ; le projet finit après son début."
	self assert: ((((AXPLTemplates named: 'fiche-stock') at: #fields) detect: [ :f | (f at: #label) = 'Stock actuel' ]) at: #formula)
		equals: '[Stock initial] + somme([Mouvements].[Entrée]) - somme([Mouvements].[Sortie])'.
	self assert: ((AXPLTemplates named: 'suivi-de-projet') at: #checks) size equals: 1
]

{ #category : 'tests' }
AXPLLibraryTest >> testEnregistrerUnDocumentCommeModele [
	| client facture result template json sector created fields |
	client := self createDomain: '{"title":"Client","fields":[{"label":"Nom","type":"string"}]}'.
	facture := self createDomain: '{"title":"Facture maison","fields":[
		{"label":"Client","type":"reference","reference":"' , client , '","display":["Nom"]},
		{"label":"Émetteur","type":"string","default":"Rakoto Jean","level":"base"},
		{"label":"Mode","type":"select","options":["Espèces","Chèque"],"default":"Espèces"},
		{"label":"Montant","type":"number","min":0,"explanations":{"simple":"Le total à payer."}},
		{"label":"Montant TTC","type":"computed","formula":"[Montant] * 1.2"}]}'.
	server saveLetterhead: (Dictionary new at: #name put: 'Épicerie Soa'; yourself) of: facture.
	server createDossier: 'f-1' model: facture.
	result := server saveAsTemplate: (self viaJson: (Dictionary new
		at: #model put: facture;
		at: #title put: 'Facture de l''épicerie';
		at: #category put: 'Commerce';
		yourself)).
	self assert: (result at: #kind) equals: 'personnalisé'.
	template := server templateNamed: (result at: #id).
	fields := template at: #fields.
	"Ni valeur saisie à la main, ni lien vers un document de l'organisation."
	self assert: ((fields detect: [ :f | (f at: #label) = 'Émetteur' ]) at: #default) isNil.
	self assert: ((fields detect: [ :f | (f at: #label) = 'Client' ]) at: #type) equals: 'string'.
	"Le reste : règles, calculs, choix, explications, niveaux, apparence."
	self assert: ((fields detect: [ :f | (f at: #label) = 'Mode' ]) at: #default) equals: 'Espèces'.
	self assert: ((fields detect: [ :f | (f at: #label) = 'Émetteur' ]) at: #level) equals: 'base'.
	self assert: ((fields detect: [ :f | (f at: #label) = 'Montant' ]) at: #min) equals: 0.
	self assert: ((fields detect: [ :f | (f at: #label) = 'Montant TTC' ]) at: #formula) equals: '[Montant] * 1.2'.
	self assert: (((fields detect: [ :f | (f at: #label) = 'Montant' ]) at: #explanations) at: 'simple') equals: 'Le total à payer.'.
	self assert: ((template at: #letterhead) at: #name) equals: 'Épicerie Soa'.
	json := server templatesJson detect: [ :each | (each at: #template) = (result at: #id) ].
	self assert: (json at: #category) equals: 'Commerce'.
	self assert: (json at: #appearance).
	self assert: (json at: #canDelete).
	"Un document créé d'après le modèle : ses champs et son en-tête, aucun dossier."
	sector := (server createSector: 'Ventes') at: #id.
	created := (server addDocument: (Dictionary new at: #template put: (result at: #id); at: #title put: 'Facture 2027'; yourself) toSector: sector) at: #id.
	self assert: (((server definitionOf: created) at: #fields) collect: [ :f | f at: #label ]) asArray
		equals: #( 'Client' 'Émetteur' 'Mode' 'Montant' 'Montant TTC' ).
	self assert: ((server letterheadJsonOf: created) at: #name) equals: 'Épicerie Soa'.
	self deny: ((server dossiersJson collect: [ :each | each at: #model ]) includes: created).
	"Retirer le modèle ; un modèle prédéfini ne se retire pas."
	server deleteTemplate: (result at: #id).
	self should: [ server templateNamed: (result at: #id) ] raise: Error.
	self should: [ server deleteTemplate: 'facture' ] raise: Error.
	self should: [ server deleteTemplate: '../x' ] raise: Error.
	self should: [ server saveAsTemplate: (Dictionary new at: #model put: facture; at: #title put: ''; yourself) ] raise: Error
]

{ #category : 'tests' }
AXPLLibraryTest >> testUnModelePartageEstVuDeToutesLesOrganisations [
	| clinique fiche shared mine rasoa kinds |
	server accounts setupLogin: 'admin' name: 'Admin' password: 'un-bon-mot-de-passe'.
	clinique := (server createOrganisation: (self viaJson: (Dictionary new
		at: #name put: 'Clinique Avenir';
		at: #admin put: (Dictionary new at: #login put: 'rasoa'; at: #name put: 'Rasoa'; at: #password put: 'mot-de-passe-rasoa'; yourself);
		yourself))) at: #id.
	fiche := self createDomain: '{"title":"Fiche visiteur","fields":[{"label":"Nom","type":"string"}]}'.
	shared := (server saveAsTemplate: (self viaJson: (Dictionary new
		at: #model put: fiche; at: #title put: 'Visiteur partagé'; at: #shared put: true; yourself))) at: #id.
	mine := (server saveAsTemplate: (self viaJson: (Dictionary new
		at: #model put: fiche; at: #title put: 'Visiteur interne'; yourself))) at: #id.
	kinds := self kindsOf: server templatesJson.
	self assert: (kinds at: shared) equals: 'partagé'.
	self assert: (kinds at: mine) equals: 'personnalisé'.
	rasoa := server accounts userNamed: 'rasoa'.
	AXPLCurrentUser value: rasoa during: [
		server withOrganisation: clinique do: [
			| json |
			kinds := self kindsOf: server templatesJson.
			"Le modèle partagé, oui ; le modèle interne de l'autre organisation, non."
			self assert: (kinds at: shared) equals: 'partagé'.
			self deny: (kinds includesKey: mine).
			json := server templatesJson detect: [ :each | (each at: #template) = shared ].
			self assert: (json at: #organisationName) equals: 'Organisation principale'.
			self deny: (json at: #canDelete).
			self should: [ server deleteTemplate: shared ] raise: Error.
			"Utilisé ici, il crée un document de cette organisation."
			server addDocument: (Dictionary new at: #template put: shared; yourself) toSector: ((server createSector: 'Accueil') at: #id).
			self assert: (server domains anySatisfy: [ :each | each title = 'Visiteur partagé' ]) ] ].
	self deny: (server domains anySatisfy: [ :each | each title = 'Visiteur partagé' ]).
	"Son organisation le retire."
	server deleteTemplate: shared.
	self deny: ((self kindsOf: server templatesJson) includesKey: shared)
]
