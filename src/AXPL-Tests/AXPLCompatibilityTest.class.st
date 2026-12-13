"
EX-08-10 — la matrice de compatibilité : une modification par cas de
test (critère de recette d'EX-07-01), le résultat pour un brouillon (MA,
MC, RP), et la décision dossier par dossier (EX-08-06).
"
Class {
	#name : 'AXPLCompatibilityTest',
	#superclass : 'TestCase',
	#category : 'AXPL-Tests',
	#package : 'AXPL-Tests'
}

{ #category : 'helpers' }
AXPLCompatibilityTest >> changesFrom: anOldFields to: aNewFields [
	^ self changesFrom: anOldFields to: aNewFields usage: Dictionary new
]

{ #category : 'helpers' }
AXPLCompatibilityTest >> changesFrom: anOldFields to: aNewFields usage: aDictionary [
	^ AXPLCompatibility changesFrom: (self domain: anOldFields) to: (self domain: aNewFields) usage: aDictionary
]

{ #category : 'helpers' }
AXPLCompatibilityTest >> domain: aCollectionOfFields [
	^ (AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Fiche';
		at: #fields put: aCollectionOfFields asArray;
		yourself)) id: 'fiche'; yourself
]

{ #category : 'helpers' }
AXPLCompatibilityTest >> field: aLabel [
	^ Dictionary new at: #label put: aLabel; at: #key put: 'k-' , aLabel asLowercase; yourself
]

{ #category : 'helpers' }
AXPLCompatibilityTest >> field: aLabel with: anArrayOfAssociations [
	| field |
	field := self field: aLabel.
	anArrayOfAssociations do: [ :each | field at: each key put: each value ].
	^ field
]

{ #category : 'helpers' }
AXPLCompatibilityTest >> rowsOf: aCollectionOfChanges [
	^ (aCollectionOfChanges collect: [ :each | each at: #row ]) asArray
]

{ #category : 'helpers' }
AXPLCompatibilityTest >> usage: aLabel is: aValue [
	^ Dictionary new at: 'k-' , aLabel asLowercase put: (OrderedCollection with: aValue); yourself
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testLaMatriceEstLaSeuleSource [
	| ids |
	ids := AXPLCompatibility matrix collect: [ :each | each at: #id ].
	self assert: ids asSet size equals: ids size.
	self assert: (AXPLCompatibility matrix allSatisfy: [ :each |
		(AXPLCompatibility results includes: (each at: #draft)) and: [ (each at: #closed) = 'CV' ] ]).
	"Les treize lignes du cahier ; le changement de type et la suppression en font chacun deux."
	self assert: (AXPLCompatibility matrix count: [ :each | (each at: #source) = 'cahier' ]) equals: 15.
	self assert: ((AXPLCompatibility rowNamed: 'remplacer') at: #draft) equals: 'RP'.
	self should: [ AXPLCompatibility rowNamed: 'inconnue' ] raise: Error
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testRienNeChange [
	| changes |
	changes := self changesFrom: { self field: 'Nom' } to: { self field: 'Nom' }.
	self assert: changes isEmpty.
	self assert: (AXPLCompatibility worst: changes) isNil.
	self assert: (AXPLCompatibility isAutomatic: changes)
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testAjouterUnChampFacultatif [
	| changes |
	changes := self changesFrom: { self field: 'Nom' } to: { self field: 'Nom'. self field: 'Ville' }.
	self assert: (self rowsOf: changes) equals: #( 'ajout-facultatif' ).
	self assert: (AXPLCompatibility worst: changes) equals: 'MA'.
	self assert: (AXPLCompatibility isAutomatic: changes)
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testAjouterUnChampObligatoire [
	| changes |
	changes := self changesFrom: { self field: 'Nom' } to: { self field: 'Nom'. self field: 'Ville' with: { #required -> true } }.
	self assert: (self rowsOf: changes) equals: #( 'ajout-obligatoire' ).
	self assert: (AXPLCompatibility worst: changes) equals: 'MC'.
	"Le brouillon doit le renseigner : jamais automatique."
	self deny: (AXPLCompatibility isAutomatic: changes).
	self deny: (AXPLCompatibility needsJustification: changes)
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testRenommerUnChamp [
	| changes |
	changes := self
		changesFrom: { self field: 'Nom' }
		to: { (self field: 'Nom') at: #label put: 'Nom complet'; yourself }
		usage: (self usage: 'Nom' is: 'Rabe').
	self assert: (self rowsOf: changes) equals: #( 'renommage' ).
	self assert: (AXPLCompatibility isAutomatic: changes)
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testChangerLeNiveau [
	| changes |
	changes := self changesFrom: { self field: 'Nom' } to: { self field: 'Nom' with: { #level -> 'expert' } }.
	self assert: (self rowsOf: changes) equals: #( 'niveau' ).
	self assert: (AXPLCompatibility worst: changes) equals: 'MA'
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testRendreUnChampObligatoire [
	"MC avec justification ; un dossier où le champ est déjà rempli n'est
	pas gêné (EX-08-06)."
	| empty filled |
	empty := self changesFrom: { self field: 'Ville' } to: { self field: 'Ville' with: { #required -> true } }.
	self assert: (self rowsOf: empty) equals: #( 'rendre-obligatoire' ).
	self assert: (AXPLCompatibility worst: empty) equals: 'MC'.
	self assert: (AXPLCompatibility needsJustification: empty).
	self deny: (AXPLCompatibility isAutomatic: empty).
	filled := self changesFrom: { self field: 'Ville' } to: { self field: 'Ville' with: { #required -> true } } usage: (self usage: 'Ville' is: 'Antsirabe').
	self assert: (AXPLCompatibility isAutomatic: filled)
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testAssouplirUneRegle [
	| changes |
	changes := self
		changesFrom: { self field: 'Code' with: { #maxLength -> 5. #required -> true } }
		to: { self field: 'Code' with: { #maxLength -> 20 } }.
	self assert: (self rowsOf: changes) equals: #( 'assouplir-regle' 'assouplir-regle' ).
	self assert: (AXPLCompatibility worst: changes) equals: 'MA'.
	self assert: (AXPLCompatibility isAutomatic: changes)
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testDurcirUneRegle [
	"Les valeurs déjà saisies sont revérifiées : seul un dossier dont la
	valeur ne passe plus demande une confirmation."
	| old new tooLong short |
	old := { self field: 'Ville' with: { #maxLength -> 20 } }.
	new := { self field: 'Ville' with: { #maxLength -> 5 } }.
	tooLong := self changesFrom: old to: new usage: (self usage: 'Ville' is: 'Antsirabe').
	self assert: (self rowsOf: tooLong) equals: #( 'durcir-regle' ).
	self assert: (AXPLCompatibility worst: tooLong) equals: 'MC'.
	self assert: (AXPLCompatibility needsJustification: tooLong).
	self deny: (AXPLCompatibility isAutomatic: tooLong).
	short := self changesFrom: old to: new usage: (self usage: 'Ville' is: 'Tana').
	self assert: (AXPLCompatibility isAutomatic: short).
	self assert: (self rowsOf: (self changesFrom: { self field: 'Âge' with: { #type -> 'integer' } } to: { self field: 'Âge' with: { #type -> 'integer'. #min -> 18 } }))
		equals: #( 'durcir-regle' ).
	self assert: (self rowsOf: (self changesFrom: { self field: 'Code' } to: { self field: 'Code' with: { #unique -> true } }))
		equals: #( 'durcir-regle' )
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testChangerUneConditionDeVisibilite [
	| changes |
	changes := self
		changesFrom: { self field: 'Pays'. self field: 'Ville' }
		to: { self field: 'Pays'. self field: 'Ville' with: { #condition -> (Dictionary new at: #field put: 'Pays'; at: #op put: 'rempli'; yourself) } }
		usage: (self usage: 'Ville' is: 'Antsirabe').
	self assert: (self rowsOf: changes) equals: #( 'visibilite' ).
	self assert: (AXPLCompatibility worst: changes) equals: 'MA-avert'.
	self assert: (AXPLCompatibility isAutomatic: changes)
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testDesactiverUnChamp [
	| old new |
	old := { self field: 'Nom'. self field: 'Ville' }.
	new := { self field: 'Nom'. self field: 'Ville' with: { #active -> false } }.
	self assert: (self rowsOf: (self changesFrom: old to: new)) equals: #( 'desactiver' ).
	self assert: (AXPLCompatibility worst: (self changesFrom: old to: new)) equals: 'MC'.
	"Sans valeur, rien ne gêne ce dossier ; avec une valeur, il confirme."
	self assert: (AXPLCompatibility isAutomatic: (self changesFrom: old to: new)).
	self deny: (AXPLCompatibility isAutomatic: (self changesFrom: old to: new usage: (self usage: 'Ville' is: 'Antsirabe'))).
	"Réactivé : comme un ajout."
	self assert: (self rowsOf: (self changesFrom: new to: old)) equals: #( 'ajout-facultatif' )
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testRetirerUneOptionDejaUtilisee [
	| old new used unused |
	old := { self field: 'Choix' with: { #type -> 'select'. #options -> #( 'A' 'B' ) } }.
	new := { self field: 'Choix' with: { #type -> 'select'. #options -> #( 'A' 'C' ) } }.
	used := self changesFrom: old to: new usage: (self usage: 'Choix' is: 'B').
	self assert: (self rowsOf: used) equals: #( 'assouplir-regle' 'retirer-option' ).
	self assert: (AXPLCompatibility worst: used) equals: 'MC'.
	self deny: (AXPLCompatibility isAutomatic: used).
	unused := self changesFrom: old to: new usage: (self usage: 'Choix' is: 'A').
	self assert: (self rowsOf: unused) equals: #( 'assouplir-regle' 'retirer-option-inutilisee' ).
	self assert: (AXPLCompatibility isAutomatic: unused).
	"Une liste à choix multiple : une des valeurs choisies suffit."
	self
		assert: (self rowsOf: (self
			changesFrom: { self field: 'Langues' with: { #type -> 'multiselect'. #options -> #( 'FR' 'MG' ) } }
			to: { self field: 'Langues' with: { #type -> 'multiselect'. #options -> #( 'FR' ) } }
			usage: (self usage: 'Langues' is: #( 'FR' 'MG' ))))
		equals: #( 'retirer-option' )
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testChangerLeType [
	"RP sauf conversion définie (alors MC) ; sans aucune donnée, rien à
	convertir."
	| refused converted empty |
	refused := self changesFrom: { self field: 'Code' } to: { self field: 'Code' with: { #type -> 'number' } } usage: (self usage: 'Code' is: 'ABC').
	self assert: (self rowsOf: refused) equals: #( 'type-sans-conversion' ).
	self assert: (AXPLCompatibility worst: refused) equals: 'RP'.
	self assert: (AXPLCompatibility refusals: refused) size equals: 1.
	converted := self changesFrom: { self field: 'Code' } to: { self field: 'Code' with: { #type -> 'longtext' } } usage: (self usage: 'Code' is: 'ABC').
	self assert: (self rowsOf: converted) equals: #( 'type-avec-conversion' ).
	self assert: (AXPLCompatibility worst: converted) equals: 'MC'.
	self deny: (AXPLCompatibility isAutomatic: converted).
	empty := self changesFrom: { self field: 'Code' } to: { self field: 'Code' with: { #type -> 'number' } }.
	self assert: (self rowsOf: empty) equals: #( 'type-sans-donnees' ).
	self assert: (AXPLCompatibility worst: empty) equals: 'MA'.
	self assert: (AXPLCompatibility canConvert: 'integer' to: 'number').
	self assert: (AXPLCompatibility canConvert: 'select' to: 'string').
	self deny: (AXPLCompatibility canConvert: 'number' to: 'integer').
	self deny: (AXPLCompatibility canConvert: 'string' to: 'select')
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testUneConversionGardeLaValeur [
	"Conversion explicite et testée : la valeur passe au nouveau type ; une
	valeur que le nouveau type refuse est mise de côté, jamais perdue."
	| v1 v2 framework reloaded |
	v1 := (self domain: { self field: 'Code'. self field: 'Âge' with: { #type -> 'integer' }. self field: 'Contact' }) publish: 1 at: nil by: nil name: nil note: nil; yourself.
	v2 := (self domain: {
		self field: 'Code' with: { #type -> 'longtext' }.
		self field: 'Âge' with: { #type -> 'number' }.
		self field: 'Contact' with: { #type -> 'email' } }) publish: 2 at: nil by: nil name: nil note: nil; yourself.
	framework := AXPLFramework for: (AXPLRecord domain: v1).
	(framework psiEngine readDescription: 'Code') write: 'ABC' to: framework targetObject.
	(framework psiEngine readDescription: 'Âge') write: 42 to: framework targetObject.
	(framework psiEngine readDescription: 'Contact') write: 'pas un courriel' to: framework targetObject.
	reloaded := AXPLFramework fromStonString: framework stonString domains: (Dictionary new at: 'fiche' put: v2; yourself).
	self assert: ((reloaded psiEngine readDescription: 'Code') read: reloaded targetObject) equals: 'ABC'.
	self assert: ((reloaded psiEngine readDescription: 'Âge') read: reloaded targetObject) equals: 42.
	self assert: (reloaded notCarried collect: [ :each | each at: #label ]) asArray equals: #( 'Contact' ).
	self assert: (reloaded notCarried first at: #value) equals: 'pas un courriel'
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testSupprimerUnChamp [
	"RP si des données existent ; sinon traité comme une désactivation."
	| withData withoutData |
	withData := self changesFrom: { self field: 'Nom'. self field: 'Ville' } to: { self field: 'Nom' } usage: (self usage: 'Ville' is: 'Antsirabe').
	self assert: (self rowsOf: withData) equals: #( 'supprimer-avec-donnees' ).
	self assert: (AXPLCompatibility worst: withData) equals: 'RP'.
	withoutData := self changesFrom: { self field: 'Nom'. self field: 'Ville' } to: { self field: 'Nom' }.
	self assert: (self rowsOf: withoutData) equals: #( 'supprimer-sans-donnees' ).
	self assert: (AXPLCompatibility worst: withoutData) equals: 'MC'.
	self assert: (AXPLCompatibility isAutomatic: withoutData)
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testPresentationEtCalcul [
	"Précisions de la matrice : la présentation migre seule ; un calcul
	aussi, avec un avertissement."
	| changes |
	changes := self
		changesFrom: { self field: 'Nom'. self field: 'Prix' with: { #type -> 'number' }. self field: 'Total' with: { #type -> 'computed'. #formula -> '[Prix] * 2' } }
		to: { self field: 'Prix' with: { #type -> 'number' }. self field: 'Nom' with: { #description -> 'Tel qu''écrit.'. #width -> 'large' }. self field: 'Total' with: { #type -> 'computed'. #formula -> '[Prix] * 3' } }.
	self assert: (self rowsOf: changes) asSet equals: #( 'presentation' 'calcul' ) asSet.
	self assert: (changes count: [ :each | (each at: #row) = 'presentation' ]) equals: 2.
	self assert: (AXPLCompatibility worst: changes) equals: 'MA-avert'.
	self assert: (AXPLCompatibility isAutomatic: changes).
	self assert: (self rowsOf: (AXPLCompatibility
		changesFrom: (self domain: { self field: 'Nom' })
		to: ((self domain: { self field: 'Nom' }) setId: 'fiche' title: 'Autre titre' fields: { self field: 'Nom' }; yourself)
		usage: Dictionary new)) equals: #( 'presentation' )
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testUneModificationHorsMatriceEstRefusee [
	| changes |
	changes := AXPLCompatibility
		changesOf: ((self field: 'Nom') at: #type put: 'string'; at: #inconnue put: 1; yourself)
		to: ((self field: 'Nom') at: #type put: 'string'; at: #inconnue put: 2; yourself)
		usage: #()
		description: nil.
	self assert: (self rowsOf: changes) equals: #( 'hors-matrice' ).
	self assert: (AXPLCompatibility worst: changes) equals: 'RP'
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testLUsageDUnDossier [
	"Les valeurs d'un dossier par identifiant ; un dossier plus ancien, sans
	identifiants, par les libellés de sa description."
	| usage |
	usage := AXPLCompatibility usageIn: (Dictionary new
		at: #values put: (Dictionary new at: 'Nom' put: 'Rabe'; at: 'Ville' put: ''; at: 'Âge' put: 42; yourself);
		at: #keys put: (Dictionary new at: 'Nom' put: 'k-nom'; yourself);
		at: #domain put: (Dictionary new at: #fields put: { Dictionary new at: #label put: 'Âge'; at: #key put: 'k-age'; yourself }; yourself);
		yourself).
	self assert: (usage at: 'k-nom') asArray equals: #( 'Rabe' ).
	self assert: (usage at: 'k-age') asArray equals: #( 42 ).
	self deny: (usage includesKey: 'Ville').
	self assert: ((AXPLCompatibility merge: { usage. usage }) at: 'k-nom') size equals: 2
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testUnChampDesactiveGardeSaValeur [
	"La valeur d'un champ désactivé reste dans le dossier, et le panneau
	des valeurs non reprises la montre une fois."
	| v1 v2 framework reloaded again |
	v1 := (self domain: { self field: 'Nom'. self field: 'Ville' }) publish: 1 at: nil by: nil name: nil note: nil; yourself.
	v2 := (self domain: { self field: 'Nom'. self field: 'Ville' with: { #active -> false } }) publish: 2 at: nil by: nil name: nil note: nil; yourself.
	framework := AXPLFramework for: (AXPLRecord domain: v1).
	(framework psiEngine readDescription: 'Ville') write: 'Antsirabe' to: framework targetObject.
	reloaded := AXPLFramework fromStonString: framework stonString domains: (Dictionary new at: 'fiche' put: v2; yourself).
	self assert: (reloaded notCarried collect: [ :each | each at: #label ]) asArray equals: #( 'Ville' ).
	self assert: (reloaded notCarried first at: #reason) equals: 'Champ désactivé : sa valeur reste gardée dans le dossier.'.
	self assert: (((reloaded migrations first at: #fields) detect: [ :each | (each at: #label) = 'Ville' ]) at: #result) equals: 'non repris'.
	again := AXPLFramework fromStonString: reloaded stonString domains: (Dictionary new at: 'fiche' put: v2; yourself).
	self assert: again notCarried size equals: 1
]

{ #category : 'tests' }
AXPLCompatibilityTest >> testUnRenommageNeChangePasLesRegles [
	"Les règles qui citent un champ renommé le citent sous son nouveau
	libellé : ce n'est ni un durcissement ni un calcul modifié."
	| old new changes |
	old := AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Commande';
		at: #fields put: {
			self field: 'Type' with: { #type -> 'select'. #options -> #( 'Simple' 'Urgent' ) }.
			self field: 'Motif' with: { #condition -> (Dictionary new at: #field put: 'Type'; at: #op put: 'egal'; at: #value put: 'Urgent'; at: #effect put: 'required'; yourself) }.
			self field: 'Prix' with: { #type -> 'number' }.
			self field: 'Total' with: { #type -> 'computed'. #formula -> '[Prix] * 2' }.
			self field: 'Début' with: { #type -> 'date' }.
			self field: 'Fin' with: { #type -> 'date' } };
		at: #checks put: { Dictionary new at: #left put: 'Début'; at: #op put: '<='; at: #right put: 'Fin'; yourself };
		yourself).
	new := AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Commande';
		at: #fields put: {
			(self field: 'Type' with: { #type -> 'select'. #options -> #( 'Simple' 'Urgent' ) }) at: #label put: 'Catégorie'; yourself.
			self field: 'Motif' with: { #condition -> (Dictionary new at: #field put: 'Catégorie'; at: #op put: 'egal'; at: #value put: 'Urgent'; at: #effect put: 'required'; yourself) }.
			(self field: 'Prix' with: { #type -> 'number' }) at: #label put: 'Prix unitaire'; yourself.
			self field: 'Total' with: { #type -> 'computed'. #formula -> '[Prix unitaire] * 2' }.
			self field: 'Début' with: { #type -> 'date' }.
			(self field: 'Fin' with: { #type -> 'date' }) at: #label put: 'Fin du contrat'; yourself };
		at: #checks put: { Dictionary new at: #left put: 'Début'; at: #op put: '<='; at: #right put: 'Fin du contrat'; yourself };
		yourself).
	changes := AXPLCompatibility changesFrom: old to: new usage: Dictionary new.
	self assert: (self rowsOf: changes) equals: #( 'renommage' 'renommage' 'renommage' ).
	self assert: (AXPLCompatibility worst: changes) equals: 'MA'
]
