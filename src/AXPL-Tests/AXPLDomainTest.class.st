"
Un domaine métier décrit en données (AXPLDomain), sans classe Pharo :
il se vérifie, construit ses descriptions SimpleRene, sert un AXPLRecord
comme une classe décrite (niveaux, sections, explications, Ψ) et
s'enregistre avec ses dossiers.
"
Class {
	#name : 'AXPLDomainTest',
	#superclass : 'TestCase',
	#category : 'AXPL-Tests',
	#package : 'AXPL-Tests'
}

{ #category : 'private' }
AXPLDomainTest >> facture [
	^ AXPLDomain fromDictionary: self factureData
]

{ #category : 'private' }
AXPLDomainTest >> factureData [
	^ Dictionary new
		at: #title put: ' Facture client ';
		at: #fields put: {
			Dictionary new
				at: #label put: 'Client';
				at: #type put: 'string';
				at: #section put: 'Client';
				at: #required put: true;
				at: #explanations put: (Dictionary new at: 'simple' put: 'Le nom du client.'; at: 'expert' put: 'Raison sociale.'; yourself);
				yourself.
			Dictionary new
				at: #label put: 'Montant';
				at: #type put: 'number';
				at: #section put: 'Paiement';
				at: #level put: 'base';
				yourself.
			Dictionary new
				at: #label put: 'Mode de paiement';
				at: #type put: 'select';
				at: #section put: 'Paiement';
				at: #options put: #( 'Espèces' ' Virement ' '' );
				yourself.
			Dictionary new
				at: #label put: 'Payée';
				at: #type put: 'boolean';
				at: #level put: 'expert';
				yourself };
		yourself
]

{ #category : 'tests' }
AXPLDomainTest >> testLesDescriptionsSuiventLaDefinition [
	| container client montant mode payee |
	container := self facture descriptionForAXPL.
	self assert: container label equals: 'Facture client'.
	self assert: container children size equals: 4.
	client := container children first.
	montant := container children second.
	mode := container children third.
	payee := container children fourth.
	self assert: client label equals: 'Client'.
	self assert: (client isKindOf: SRStringDescription).
	self assert: client isRequired.
	self assert: client section equals: 'Client'.
	self assert: client level equals: #simple.
	self assert: (client commentFor: #simple) equals: 'Le nom du client.'.
	self assert: (client commentFor: #expert) equals: 'Raison sociale.'.
	self assert: (montant isKindOf: SRNumberDescription).
	self assert: montant level equals: #base.
	self deny: montant isRequired.
	self assert: (mode isKindOf: SRSingleOptionDescription).
	"Les choix sont nettoyés : espaces retirés, choix vides ignorés."
	self assert: mode options asArray equals: #( 'Espèces' 'Virement' ).
	self assert: (payee isKindOf: SRBooleanDescription).
	self assert: payee section isNil
]

{ #category : 'tests' }
AXPLDomainTest >> testUnRecordSeRemplitCommeUneClasseDecrite [
	| framework record client |
	record := AXPLRecord domain: self facture.
	framework := AXPLFramework for: record.
	self assert: framework modelName isNil.
	self assert: (framework visibleFieldsAt: #simple) size equals: 2.
	self assert: (framework visibleFieldsAt: #expert) size equals: 4.
	client := framework psiEngine readDescription: 'Client'.
	client write: 'Rakoto' to: record.
	self assert: (client read: record) equals: 'Rakoto'.
	self assert: (record properties includes: 'Rakoto').
	"Ψ crée un champ sur un record comme sur une classe."
	framework psiEngine createField: 'Remarque' type: SRStringDescription level: #simple.
	self assert: (framework visibleFieldsAt: #simple) size equals: 3
]

{ #category : 'tests' }
AXPLDomainTest >> testUnDossierDeDomaineSeRelit [
	| domain framework reloaded |
	domain := self facture id: 'facture-client'; yourself.
	framework := AXPLFramework for: (AXPLRecord domain: domain).
	(framework psiEngine readDescription: 'Client') write: 'Rakoto' to: framework targetObject.
	framework psiEngine createField: 'Remarque' type: SRStringDescription level: #simple.
	"Le dossier emporte la description de son domaine : il se relit seul."
	reloaded := AXPLFramework fromStonString: framework stonString.
	self assert: reloaded modelName equals: 'facture-client'.
	self assert: ((reloaded psiEngine readDescription: 'Client') read: reloaded targetObject) equals: 'Rakoto'.
	self assert: (reloaded psiEngine readDescription: 'Remarque') notNil.
	"Avec la version actuelle du domaine, quand elle existe."
	reloaded := AXPLFramework
		fromStonString: framework stonString
		domains: (Dictionary new
			at: 'facture-client' put: ((AXPLDomain fromDictionary: (self factureData at: #title put: 'Facture 2026'; yourself))
				id: 'facture-client';
				yourself);
			yourself).
	self assert: reloaded metaContainer label equals: 'Facture 2026'.
	self assert: ((reloaded psiEngine readDescription: 'Client') read: reloaded targetObject) equals: 'Rakoto'.
	"Réinitialiser garde le domaine."
	self assert: reloaded emptyCopy modelName equals: 'facture-client'.
	self assert: ((reloaded emptyCopy psiEngine readDescription: 'Client') read: reloaded emptyCopy targetObject) isNil
]

{ #category : 'tests' }
AXPLDomainTest >> testUnDomaineSEnregistreEnSTON [
	| domain file again |
	domain := self facture id: 'facture'; yourself.
	file := domain saveTo: FileSystem memory / 'domaines' / 'facture.ston'.
	again := AXPLDomain loadFrom: file.
	self assert: again id equals: 'facture'.
	self assert: again title equals: 'Facture client'.
	self assert: again fields equals: domain fields
]

{ #category : 'tests' }
AXPLDomainTest >> testUneClasseDecriteSeDupliqueEnDomaine [
	| domain original copy |
	original := ClientHopital descriptionForAXPL.
	domain := AXPLDomain fromContainer: original.
	self assert: domain title equals: original label.
	self assert: domain fieldCount equals: original children size.
	domain validate.
	copy := domain descriptionForAXPL.
	original children with: copy children do: [ :a :b |
		self assert: b label equals: a label.
		self assert: b level equals: a level.
		self assert: b isRequired equals: a isRequired.
		self assert: b section equals: a section.
		self assert: (b commentFor: #base) equals: (a commentFor: #base).
		self assert: (AXPLDomain typeOf: b) equals: (AXPLDomain typeOf: a) ]
]

{ #category : 'tests' }
AXPLDomainTest >> testUnDomaineIncoherentEstRefuse [
	| data |
	#( #title #fields ) do: [ :key |
		data := self factureData.
		data at: key put: (key = #title ifTrue: [ '  ' ] ifFalse: [ #() ]).
		self should: [ AXPLDomain fromDictionary: data ] raise: Error ].
	data := self factureData.
	((data at: #fields) at: 2) at: #label put: 'Client'.
	self should: [ AXPLDomain fromDictionary: data ] raise: Error.
	data := self factureData.
	((data at: #fields) at: 2) at: #type put: 'Classe'.
	self should: [ AXPLDomain fromDictionary: data ] raise: Error.
	data := self factureData.
	((data at: #fields) at: 2) at: #level put: 'administrateur'.
	self should: [ AXPLDomain fromDictionary: data ] raise: Error.
	data := self factureData.
	((data at: #fields) at: 3) at: #options put: #( '' ).
	self should: [ AXPLDomain fromDictionary: data ] raise: Error.
	data := self factureData.
	((data at: #fields) at: 1) at: #label put: ' '.
	self should: [ AXPLDomain fromDictionary: data ] raise: Error.
	data := self factureData.
	data at: #id put: '../etc'.
	self should: [ AXPLDomain fromDictionary: data ] raise: Error
]

{ #category : 'tests' }
AXPLDomainTest >> testLIdentifiantVientDuTitre [
	self assert: (AXPLDomain idFor: 'Facture client') equals: 'facture-client'.
	self assert: (AXPLDomain idFor: '  Fiche d''inscription — École ') equals: 'fiche-d-inscription-ecole'.
	self assert: (AXPLDomain idFor: '***') equals: 'domaine'.
	self assert: (AXPLDomain isValidId: 'facture-2026').
	self deny: (AXPLDomain isValidId: '../x').
	self deny: (AXPLDomain isValidId: 'Facture').
	self deny: (AXPLDomain isValidId: '').
	self deny: (AXPLDomain isValidId: nil)
]

{ #category : 'private - facture' }
AXPLDomainTest >> factureAvecLignes [
	^ AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Facture';
		at: #fields put: {
			Dictionary new at: #label put: 'Client'; at: #type put: 'string'; yourself.
			Dictionary new
				at: #label put: 'Articles';
				at: #type put: 'table';
				at: #required put: true;
				at: #columns put: {
					Dictionary new at: #label put: 'Désignation'; at: #type put: 'string'; yourself.
					Dictionary new at: #label put: 'Quantité'; at: #type put: 'number'; yourself.
					Dictionary new at: #label put: 'Prix unitaire'; at: #type put: 'number'; yourself.
					Dictionary new at: #label put: 'Total'; at: #type put: 'computed'; at: #formula put: '[Quantité] * [Prix unitaire]'; yourself };
				yourself.
			Dictionary new at: #label put: 'Total HT'; at: #type put: 'computed'; at: #formula put: 'somme([Articles].[Total])'; yourself.
			Dictionary new at: #label put: 'TVA'; at: #type put: 'computed'; at: #formula put: 'arrondi([Total HT] * 0,2; 2)'; yourself.
			Dictionary new at: #label put: 'Total TTC'; at: #type put: 'computed'; at: #formula put: '[Total HT] + [TVA]'; yourself };
		yourself)
]

{ #category : 'tests - lignes et calculs' }
AXPLDomainTest >> testUneFactureCalculeSesTotaux [
	| framework record articles ttc json |
	record := AXPLRecord domain: (self factureAvecLignes id: 'facture'; yourself).
	framework := AXPLFramework for: record.
	articles := framework psiEngine readDescription: 'Articles'.
	ttc := framework psiEngine readDescription: 'Total TTC'.
	self assert: (articles isKindOf: AXPLTableDescription).
	self assert: (ttc isKindOf: AXPLComputedDescription).
	"Sans ligne : obligatoire, et les totaux valent 0."
	self assert: (articles validationMessageFor: (articles read: record)) equals: 'Ajoutez au moins une ligne.'.
	self assert: (ttc read: record) equals: 0.
	articles write: (articles rowsFromJson: {
		Dictionary new at: #'Désignation' put: 'Clavier'; at: #'Quantité' put: 2; at: #'Prix unitaire' put: 25.5; yourself.
		Dictionary new at: #'Désignation' put: 'Souris'; at: #'Quantité' put: '3'; at: #'Prix unitaire' put: '9,99'; yourself }) to: record.
	self assert: (articles validationMessageFor: (articles read: record)) isNil.
	self assert: ((articles rowsOf: record) collect: [ :row | AXPLFormula jsonNumber: (row at: 'Total') ]) asArray equals: #( 51 29.97 ).
	self assert: (AXPLFormula jsonNumber: ((framework psiEngine readDescription: 'Total HT') read: record)) equals: 80.97.
	self assert: (AXPLFormula jsonNumber: ((framework psiEngine readDescription: 'TVA') read: record)) equals: 16.19.
	self assert: (AXPLFormula jsonNumber: (ttc read: record)) equals: 97.16.
	"Le JSON du formulaire : colonnes, lignes, totaux."
	json := (AXPLJsonVisitor on: record level: #expert) visit: (framework visibleFieldsAt: #expert).
	self assert: (((json at: #fields) detect: [ :f | (f at: #label) = 'Total TTC' ]) at: #value) equals: 97.16.
	self
		assert: ((((json at: #fields) detect: [ :f | (f at: #label) = 'Articles' ]) at: #columns) collect: [ :c | c at: #type ]) asArray
		equals: #( 'string' 'number' 'number' 'computed' ).
	"Les lignes s'enregistrent avec le dossier ; les totaux se recalculent."
	self
		assert: (AXPLFormula jsonNumber: (((AXPLFramework fromStonString: framework stonString) psiEngine readDescription: 'Total TTC')
			read: (AXPLFramework fromStonString: framework stonString) targetObject))
		equals: 97.16
]

{ #category : 'tests - lignes et calculs' }
AXPLDomainTest >> testUneLigneIncorrecteEstRefusee [
	| articles |
	articles := (self factureAvecLignes descriptionForAXPL children detect: [ :each | each label = 'Articles' ]).
	self
		should: [ articles rowsFromJson: { Dictionary new at: #'Quantité' put: 'beaucoup'; yourself } ]
		raise: Error.
	self
		assert: (articles validationMessageFor: { Dictionary new at: 'Quantité' put: 'x'; yourself })
		equals: 'Ligne 1, « Quantité » : un nombre est attendu.'
]

{ #category : 'tests - lignes et calculs' }
AXPLDomainTest >> testUnCalculIncoherentEstRefuse [
	| data |
	#( '[Inconnu] * 2' '[Client] * 2' 'somme([Articles].[Désignation])' 'somme([Articles].[Absente])' '[Total TTC] + 1' '2 +' ) do: [ :formula |
		data := self factureAvecLignes asDictionary.
		((data at: #fields) at: 3) at: #formula put: formula.
		self should: [ AXPLDomain fromDictionary: data ] raise: Error ].
	"Une colonne calculée ne cite que les colonnes placées avant elle."
	data := self factureAvecLignes asDictionary.
	((((data at: #fields) at: 2) at: #columns) at: 4) at: #formula put: '[Quantité] * [Remise]'.
	self should: [ AXPLDomain fromDictionary: data ] raise: Error.
	"Un tableau sans colonne."
	data := self factureAvecLignes asDictionary.
	((data at: #fields) at: 2) at: #columns put: #().
	self should: [ AXPLDomain fromDictionary: data ] raise: Error
]

{ #category : 'tests - lignes et calculs' }
AXPLDomainTest >> testUneFactureSeDupliqueAvecSesFormules [
	| copy |
	copy := AXPLDomain fromContainer: self factureAvecLignes descriptionForAXPL.
	copy validate.
	self assert: ((copy fields detect: [ :f | (f at: #label) = 'TVA' ]) at: #formula) equals: 'arrondi([Total HT] * 0,2; 2)'.
	self
		assert: ((((copy fields detect: [ :f | (f at: #label) = 'Articles' ]) at: #columns) last) at: #formula)
		equals: '[Quantité] * [Prix unitaire]'
]

{ #category : 'tests - modèles prêts' }
AXPLDomainTest >> testChaqueModelePretEstUnDocumentValide [
	"La bibliothèque : chaque modèle se crée tel quel, et ses formules
	calculent."
	AXPLTemplates all do: [ :template |
		| domain framework |
		domain := AXPLDomain fromDictionary: template.
		self assert: domain title equals: (template at: #title).
		framework := AXPLFramework for: (AXPLRecord domain: (domain id: (template at: #template); yourself)).
		self assert: (framework visibleFieldsAt: #expert) size equals: (template at: #fields) size ].
	self assert: (AXPLTemplates summaries collect: [ :each | each at: #template ]) asSet size equals: AXPLTemplates all size.
	self should: [ AXPLTemplates named: 'inconnu' ] raise: Error
]

{ #category : 'tests - modèles prêts' }
AXPLDomainTest >> testLaFactureDuModeleCalculeSesTotaux [
	| record framework articles |
	record := AXPLRecord domain: ((AXPLDomain fromDictionary: (AXPLTemplates named: 'facture')) id: 'facture'; yourself).
	framework := AXPLFramework for: record.
	articles := framework psiEngine readDescription: 'Articles'.
	articles write: (articles rowsFromJson: {
		Dictionary new at: #'Désignation' put: 'Consultation'; at: #'Quantité' put: 1; at: #'Prix unitaire' put: 50000; yourself.
		Dictionary new at: #'Désignation' put: 'Analyse'; at: #'Quantité' put: 2; at: #'Prix unitaire' put: 15000; yourself }) to: record.
	self assert: ((framework psiEngine readDescription: 'Total HT') read: record) equals: 80000.
	self assert: ((framework psiEngine readDescription: 'Total TTC') read: record) equals: 96000
]

{ #category : 'tests - secteurs' }
AXPLDomainTest >> testUnDomaineDActiviteRegroupeDesDocuments [
	| sector again file |
	sector := AXPLSector fromDictionary: (Dictionary new at: #title put: ' Hôpital '; yourself).
	sector id: 'hopital'.
	sector add: 'facture'; add: 'ClientHopital'; add: 'facture'.
	self assert: sector documents asArray equals: #( 'facture' 'ClientHopital' ).
	self assert: (sector includes: 'ClientHopital').
	sector remove: 'facture'.
	self assert: sector documents asArray equals: #( 'ClientHopital' ).
	file := sector saveTo: FileSystem memory / 'secteurs' / 'hopital.ston'.
	again := AXPLSector loadFrom: file.
	self assert: again title equals: 'Hôpital'.
	self assert: again documents asArray equals: #( 'ClientHopital' ).
	self should: [ AXPLSector fromDictionary: (Dictionary new at: #title put: '  '; yourself) ] raise: Error.
	self should: [ sector id: '../x' ] raise: Error
]

{ #category : 'tests - numérotation' }
AXPLDomainTest >> testLaNumerotationSuitSonFormat [
	| date numbering |
	date := Date year: 2026 month: 12 day: 6.
	numbering := AXPLNumbering format: 'FAC-{AAAA}-{0000}'.
	self assert: (numbering number: 7 on: date) equals: 'FAC-2026-0007'.
	self assert: (numbering number: 12345 on: date) equals: 'FAC-2026-12345'.
	self assert: (numbering keyFor: date) equals: 'FAC-2026-{0000}'.
	"Une autre année : une autre clé, donc un compteur neuf."
	self deny: (numbering keyFor: (Date year: 2027 month: 1 day: 2)) = (numbering keyFor: date).
	self assert: ((AXPLNumbering format: 'DEV{AA}{MM}-{N}') number: 7 on: date) equals: 'DEV2612-7'.
	self assert: ((AXPLNumbering format: '{JJ}/{0}') number: 3 on: date) equals: '06/3'.
	#( '' 'FAC-{AAAA}' 'FAC-{00' ) do: [ :format |
		self should: [ AXPLNumbering format: format ] raise: Error ]
]

{ #category : 'tests - numérotation' }
AXPLDomainTest >> testLesValeursParDefautSontVerifiees [
	| data field |
	data := self factureData.
	((data at: #fields) at: 2) at: #default put: 'beaucoup'.
	self should: [ AXPLDomain fromDictionary: data ] raise: Error.
	data := self factureData.
	((data at: #fields) at: 3) at: #default put: 'Chèque'.
	self should: [ AXPLDomain fromDictionary: data ] raise: Error.
	data := self factureData.
	((data at: #fields) at: 2) at: #numbering put: 'N-{0000}'.
	self should: [ AXPLDomain fromDictionary: data ] raise: Error.
	"Un champ numéroté est verrouillé : un numéro attribué ne se change plus."
	data := self factureData.
	((data at: #fields) at: 1) at: #numbering put: 'CL-{0000}'.
	field := (AXPLDomain fromDictionary: data) descriptionForAXPL children first.
	self assert: (field propertyAt: #axplNumbering ifAbsent: [ nil ]) equals: 'CL-{0000}'.
	self assert: (field propertyAt: #axplLocked ifAbsent: [ false ]).
	"Les modèles prêts numérotent leurs pièces et datent du jour."
	self
		assert: ((((AXPLTemplates named: 'facture') at: #fields) detect: [ :f | (f at: #label) = 'N° de facture' ]) at: #numbering)
		equals: 'FAC-{AAAA}-{0000}'
]

{ #category : 'tests - références' }
AXPLDomainTest >> testUneReferenceCiteUnAutreDocument [
	| data reference field copy |
	data := self factureData.
	reference := Dictionary new
		at: #label put: 'Patient';
		at: #type put: 'reference';
		at: #reference put: ' fiche-patient ';
		at: #display put: #( 'Nom' ' Prénom ' '' );
		at: #copies put: {
			Dictionary new at: #from put: 'Nom'; at: #to put: 'Client'; yourself.
			Dictionary new at: #from put: ''; at: #to put: 'Montant'; yourself };
		yourself.
	data at: #fields put: (data at: #fields) , { reference }.
	field := (AXPLDomain fromDictionary: data) descriptionForAXPL children last.
	self assert: (field isKindOf: AXPLReferenceDescription).
	self assert: field target equals: 'fiche-patient'.
	self assert: field display asArray equals: #( 'Nom' 'Prénom' ).
	"Une paire incomplète est ignorée."
	self assert: field copies size equals: 1.
	copy := field copies first.
	self assert: (copy at: #from) equals: 'Nom'.
	self assert: (copy at: #to) equals: 'Client'.
	self assert: (AXPLDomain typeOf: field) equals: 'reference'.
	"Requise : vide, elle est refusée."
	self assert: (field validationMessageFor: nil) isNil.
	field beRequired.
	self assert: (field validationMessageFor: '') equals: 'Choisissez une fiche.'.
	"Dupliquée depuis le formulaire, elle garde sa cible et ses recopies."
	copy := (AXPLDomain fromContainer: (AXPLDomain fromDictionary: data) descriptionForAXPL) fields last.
	self assert: (copy at: #type) equals: 'reference'.
	self assert: (copy at: #reference) equals: 'fiche-patient'.
	self assert: (copy at: #copies) size equals: 1
]

{ #category : 'tests - références' }
AXPLDomainTest >> testUneReferenceRecopieDansDesChampsQuiSeSaisissent [
	| make |
	make := [ :reference :copies |
		| data |
		data := self factureData.
		data at: #fields put: (data at: #fields) , {
			Dictionary new
				at: #label put: 'Total';
				at: #type put: 'computed';
				at: #formula put: '[Montant] * 2';
				yourself.
			Dictionary new
				at: #label put: 'Patient';
				at: #type put: 'reference';
				at: #reference put: reference;
				at: #copies put: (copies collect: [ :pair |
					Dictionary new at: #from put: pair key; at: #to put: pair value; yourself ]);
				yourself }.
		AXPLDomain fromDictionary: data ].
	self shouldnt: [ make value: 'fiche-patient' value: { 'Nom' -> 'Client'. 'Âge' -> 'Montant' } ] raise: Error.
	"Sans document cité."
	self should: [ make value: '' value: #() ] raise: Error.
	"Vers un champ qui n'existe pas, un calcul, la référence elle-même, ou deux fois le même."
	self should: [ make value: 'fiche-patient' value: { 'Nom' -> 'Inconnu' } ] raise: Error.
	self should: [ make value: 'fiche-patient' value: { 'Nom' -> 'Total' } ] raise: Error.
	self should: [ make value: 'fiche-patient' value: { 'Nom' -> 'Patient' } ] raise: Error.
	self should: [ make value: 'fiche-patient' value: { 'Nom' -> 'Client'. 'Prénom' -> 'Client' } ] raise: Error.
	"Une référence n'a pas de valeur par défaut."
	self should: [
		| data |
		data := self factureData.
		data at: #fields put: (data at: #fields) , {
			Dictionary new
				at: #label put: 'Patient';
				at: #type put: 'reference';
				at: #reference put: 'fiche-patient';
				at: #default put: 'p-1';
				yourself }.
		AXPLDomain fromDictionary: data ] raise: Error
]
