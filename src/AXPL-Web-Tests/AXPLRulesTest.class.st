"
M02 (domaines d'activité : description, catégorie, état, duplication),
M08 (règles de validation déclaratives, conditions, unicité, cohérence
entre champs) et M12 (modèle d'impression distinct du modèle de saisie).
"
Class {
	#name : 'AXPLRulesTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLRulesTest >> domain: aJsonString [
	^ (server createDomain: (server jsonBodyOf: (AXPLFakeWebRequest withJson: aJsonString))) at: #id
]

{ #category : 'helpers' }
AXPLRulesTest >> in: anId write: aLabel value: aJsonValue [
	^ server dossier: anId change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"' , aLabel , '","value":' , aJsonValue , '}') ]
]

{ #category : 'helpers' }
AXPLRulesTest >> messagesOf: aSaveResult [
	^ ((aSaveResult at: #invalid) collect: [ :each | (each at: #label) -> (each at: #message) ]) asArray
]

{ #category : 'helpers' }
AXPLRulesTest >> save: anId [
	^ server dossier: anId do: [ server saveDossier: anId ]
]

{ #category : 'running' }
AXPLRulesTest >> setUp [
	super setUp.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'axpl' / 'dossiers';
		yourself
]

{ #category : 'tests - M02' }
AXPLRulesTest >> testUnDomaineSeDecritSeDesactiveEtSArchive [
	| hopital facture json |
	hopital := (server createSector: 'Hôpital') at: #id.
	facture := (server addDocument: (Dictionary new at: #template put: 'facture'; yourself) toSector: hopital) at: #id.
	json := server sectorsJson first.
	self assert: (json at: #category) equals: 'autre'.
	self assert: (json at: #state) equals: 'actif'.
	server updateSector: hopital with: (Dictionary new
		at: #title put: 'CHU Antananarivo';
		at: #description put: '  Factures et dossiers des patients  ';
		at: #category put: 'sante';
		at: #state put: 'inactif';
		yourself).
	json := server sectorsJson first.
	self assert: (json at: #title) equals: 'CHU Antananarivo'.
	self assert: (json at: #description) equals: 'Factures et dossiers des patients'.
	self assert: (json at: #categoryTitle) equals: 'Santé'.
	self assert: (json at: #stateTitle) equals: 'Désactivé'.
	"Désactivé : plus de nouveau dossier."
	self
		should: [ server createDossier: 'f-1' model: facture ]
		raise: Error
		withExceptionDo: [ :err | self assert: (err messageText includesSubstring: 'désactivé') ].
	"Une valeur inconnue est refusée et rien ne change."
	self should: [ server updateSector: hopital with: (Dictionary new at: #category put: 'cuisine'; at: #title put: 'X'; yourself) ] raise: Error.
	self assert: (server sectorNamed: hopital) title equals: 'CHU Antananarivo'.
	self assert: (server sectorNamed: hopital) category equals: 'sante'.
	"Archivé : on n'y range plus de documents."
	server updateSector: hopital with: (Dictionary new at: #state put: 'archive'; yourself).
	self should: [ server move: 'ClientHopital' toSector: hopital ] raise: Error.
	"Relu après un redémarrage."
	self assert: ((AXPLWebServer new dossiersDirectory: server dossiersDirectory; yourself) sectorNamed: hopital) state equals: 'archive'.
	"Réactivé : tout redevient permis."
	server updateSector: hopital with: (Dictionary new at: #state put: 'actif'; yourself).
	self assert: ((server createDossier: 'f-1' model: facture) at: #model) equals: facture.
	self assert: ((server sectorCategoriesJson at: #states) collect: [ :each | each at: #id ]) asArray equals: #( 'actif' 'inactif' 'archive' )
]

{ #category : 'tests - M02' }
AXPLRulesTest >> testDupliquerUnDomaineCopieSesDocumentsEtSonEnTete [
	| hopital facture copy sector |
	hopital := (server createSector: 'Hôpital') at: #id.
	server updateSector: hopital with: (Dictionary new at: #category put: 'sante'; at: #state put: 'inactif'; yourself).
	facture := (server addDocument: (Dictionary new at: #template put: 'facture'; yourself) toSector: hopital) at: #id.
	server saveSectorLetterhead: (Dictionary new at: #name put: 'CHU'; yourself) of: hopital.
	server saveLetterhead: (Dictionary new at: #printTitle put: 'FACTURE'; yourself) of: facture.
	copy := server duplicateSector: hopital title: 'Clinique'.
	self assert: (copy at: #documents) equals: 1.
	sector := server sectorNamed: (copy at: #id).
	self assert: sector title equals: 'Clinique'.
	self assert: sector category equals: 'sante'.
	self assert: sector isActive.
	self assert: sector documents size equals: 1.
	self deny: sector documents first equals: facture.
	"L'original garde son document ; la copie a le sien, modifiable à part."
	self assert: ((server sectorNamed: hopital) includes: facture).
	self assert: ((server printedLetterheadOf: sector documents first) at: #name) equals: 'CHU'.
	self assert: ((server printedLetterheadOf: sector documents first) at: #printTitle) equals: 'FACTURE'.
	"Sans titre : « (copie) »."
	self assert: ((server sectorNamed: ((server duplicateSector: hopital title: nil) at: #id)) title) equals: 'Hôpital (copie)'
]

{ #category : 'tests - M08' }
AXPLRulesTest >> testLongueursEtBornesSontVerifiees [
	| id children code quantite arrivee json |
	id := self domain: '{"title":"Commande","fields":[
		{"label":"Code","type":"string","minLength":3,"maxLength":"5"},
		{"label":"Quantité","type":"number","min":1,"max":"10,5"},
		{"label":"Arrivée","type":"date","min":"2026-01-01"},
		{"label":"Mode","type":"select","options":["A","B"],"minLength":2}]}'.
	children := (server domains at: id) descriptionForAXPL children.
	code := children detect: [ :each | each label = 'Code' ].
	quantite := children detect: [ :each | each label = 'Quantité' ].
	arrivee := children detect: [ :each | each label = 'Arrivée' ].
	self assert: (code validationMessageFor: 'abcd') isNil.
	self assert: (code validationMessageFor: nil) isNil.
	self assert: ((code validationMessageFor: 'ab') includesSubstring: 'Au moins 3 caractères').
	self assert: ((code validationMessageFor: 'abcdef') includesSubstring: 'Au plus 5 caractères').
	self assert: (quantite validationMessageFor: 10.5) isNil.
	self assert: ((quantite validationMessageFor: 0) includesSubstring: 'au moins 1').
	self assert: ((quantite validationMessageFor: 11) includesSubstring: 'au plus 10,5').
	self assert: (arrivee validationMessageFor: (Date year: 2026 month: 3 day: 1)) isNil.
	self assert: ((arrivee validationMessageFor: (Date year: 2025 month: 12 day: 31)) includesSubstring: '01/01/2026').
	"Une règle qui ne va pas avec le type est retirée."
	self assert: (((server domains at: id) fieldLabelled: 'Mode') at: #minLength) isNil.
	"Le formulaire les donne au navigateur (maxlength, min…)."
	server createDossier: 'c-1' model: id.
	json := server dossier: 'c-1' do: [ server formJsonFor: #expert ].
	self assert: ((((json at: #fields) detect: [ :f | (f at: #label) = 'Code' ]) at: #rules) at: #maxLength) equals: 5.
	"Des règles incohérentes sont refusées en français."
	self
		should: [ self domain: '{"title":"X","fields":[{"label":"A","type":"string","minLength":5,"maxLength":2}]}' ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: 'Pour « A », la longueur minimale dépasse la longueur maximale.' ].
	self
		should: [ self domain: '{"title":"X","fields":[{"label":"A","type":"number","min":"beaucoup"}]}' ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: 'Borne invalide pour « A » : un nombre.' ]
]

{ #category : 'tests - M08' }
AXPLRulesTest >> testUnChampDependDUnAutre [
	| id result |
	id := self domain: '{"title":"Paiement","fields":[
		{"label":"Mode","type":"select","options":["Espèces","Chèque"]},
		{"label":"Numéro de chèque","type":"string","condition":{"field":"Mode","op":"egal","value":"Chèque","effect":"required"}},
		{"label":"Remarque","type":"string","required":true,"condition":{"field":"Mode","op":"rempli"}}]}'.
	server createDossier: 'p-1' model: id.
	"Mode vide : « Remarque » est masquée, donc ni affichée ni exigée."
	self assert: ((self save: 'p-1') at: #saved).
	self in: 'p-1' write: 'Mode' value: '"Chèque"'.
	result := self save: 'p-1'.
	self deny: (result at: #saved).
	self assert: ((result at: #invalid) collect: [ :each | each at: #label ]) asSet equals: #( 'Numéro de chèque' 'Remarque' ) asSet.
	self assert: (((self messagesOf: result) detect: [ :each | each key = 'Numéro de chèque' ]) value)
		equals: 'Obligatoire quand « Mode » vaut « Chèque ».'.
	self in: 'p-1' write: 'Numéro de chèque' value: '"0012345"'.
	self in: 'p-1' write: 'Remarque' value: '"Payé au guichet"'.
	self assert: ((self save: 'p-1') at: #saved).
	"Espèces : le numéro de chèque n'est plus exigé."
	self in: 'p-1' write: 'Numéro de chèque' value: '""'.
	self in: 'p-1' write: 'Mode' value: '"Espèces"'.
	self assert: ((self save: 'p-1') at: #saved).
	self
		should: [ self domain: '{"title":"X","fields":[{"label":"A","type":"string","condition":{"field":"Z"}}]}' ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: 'Condition de « A » : champ inconnu « Z ».' ]
]

{ #category : 'tests - M08' }
AXPLRulesTest >> testUneValeurUniqueEtLaCoherenceEntreChamps [
	| id result |
	id := self domain: '{"title":"Contrat","fields":[
		{"label":"Référence","type":"string","unique":true},
		{"label":"Début","type":"date"},
		{"label":"Fin","type":"date"}],
		"checks":[{"left":"Fin","op":">=","right":"Début"}]}'.
	server createDossier: 'c-1' model: id.
	self in: 'c-1' write: 'Référence' value: '"CT-001"'.
	self assert: ((self save: 'c-1') at: #saved).
	"Le dossier lui-même n'est pas un doublon."
	self assert: ((self save: 'c-1') at: #saved).
	server createDossier: 'c-2' model: id.
	self in: 'c-2' write: 'Référence' value: '"ct-001"'.
	self in: 'c-2' write: 'Début' value: '"2026-06-30"'.
	self in: 'c-2' write: 'Fin' value: '"2026-06-01"'.
	result := self save: 'c-2'.
	self deny: (result at: #saved).
	self assert: (self messagesOf: result) equals: {
		'Référence' -> 'Cette valeur est déjà utilisée par le dossier « c-1 ».'.
		'Fin' -> '« Fin » doit être au moins égal à « Début ».' }.
	self in: 'c-2' write: 'Référence' value: '"CT-002"'.
	self in: 'c-2' write: 'Fin' value: '"2026-12-31"'.
	self assert: ((self save: 'c-2') at: #saved).
	"Le contrôle se garde dans la définition."
	self assert: (((server domains at: id) asDictionary at: #checks) first at: #op) equals: '>='.
	self
		should: [ self domain: '{"title":"X","fields":[{"label":"A","type":"date"},{"label":"B","type":"number"}],"checks":[{"left":"A","op":"<","right":"B"}]}' ]
		raise: Error
		withExceptionDo: [ :err | self assert: (err messageText includesSubstring: 'une date se compare à une date') ]
]

{ #category : 'tests - M12' }
AXPLRulesTest >> testLeModeleDImpressionEstDistinctDeLaSaisie [
	| hopital facture printed |
	hopital := (server createSector: 'Hôpital') at: #id.
	facture := (server addDocument: (Dictionary new at: #template put: 'facture'; yourself) toSector: hopital) at: #id.
	server saveSectorLetterhead: (Dictionary new
		at: #name put: 'CHU Antananarivo';
		at: #footer put: 'NIF 1234567890 – RIB BNI 00005';
		yourself) of: hopital.
	"Seulement la mise en page : l'identité vient du domaine."
	server saveLetterhead: (Dictionary new
		at: #printTitle put: ' FACTURE ';
		at: #hideEmpty put: true;
		at: #excluded put: #( 'Notes internes' );
		at: #signatures put: 'Le client
Le caissier';
		yourself) of: facture.
	self assert: (server fileForLetterhead: facture) exists.
	printed := server printedLetterheadOf: facture.
	self assert: (printed at: #name) equals: 'CHU Antananarivo'.
	self assert: (printed at: #footer) equals: 'NIF 1234567890 – RIB BNI 00005'.
	self assert: (printed at: #printTitle) equals: 'FACTURE'.
	self assert: (printed at: #hideEmpty).
	self assert: (printed at: #excluded) equals: #( 'Notes internes' ).
	self assert: (printed at: #signatures) equals: #( 'Le client' 'Le caissier' ).
	"Le domaine ne prend pas la mise en page d'un document."
	self assert: ((server sectorLetterheadJsonOf: hopital) at: #printTitle) equals: ''.
	"Des limites, en français."
	self
		should: [ server saveLetterhead: (Dictionary new at: #signatures put: #( 'a' 'b' 'c' 'd' 'e' ); yourself) of: facture ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: 'Au plus 4 cases de signature.' ].
	self
		should: [ server saveLetterhead: (Dictionary new at: #footer put: 'a
b
c
d'; yourself) of: facture ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: 'Le pied de page a au plus 3 lignes.' ].
	"Rien n'a changé."
	self assert: ((server printedLetterheadOf: facture) at: #printTitle) equals: 'FACTURE'
]
