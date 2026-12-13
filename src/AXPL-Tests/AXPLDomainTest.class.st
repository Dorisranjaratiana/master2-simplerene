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
	"La TVA cite le taux {TVA} réglé dans les paramètres (M08)."
	[ AXPLFormula rates: { 'TVA' -> 20 }.
	  self assert: ((framework psiEngine readDescription: 'Total TTC') read: record) equals: 96000.
	  AXPLFormula rates: { 'TVA' -> 10 }.
	  self assert: ((framework psiEngine readDescription: 'Total TTC') read: record) equals: 88000 ]
		ensure: [ AXPLFormula rates: nil ]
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

{ #category : 'tests - types spécialisés' }
AXPLDomainTest >> testLesModelesPretsEmploientLesTypesSpecialises [
	| facture articles patient |
	facture := AXPLDomain fromDictionary: (AXPLTemplates named: 'facture').
	articles := facture fields detect: [ :f | (f at: #label) = 'Articles' ].
	self
		assert: ((articles at: #columns) collect: [ :c | c at: #type ]) asArray
		equals: #( 'string' 'number' 'money' 'computed' ).
	self assert: ((facture fields detect: [ :f | (f at: #label) = 'Total TTC' ]) at: #currency) equals: 'MGA'.
	self assert: ((facture fields detect: [ :f | (f at: #label) = 'NIF du client' ]) at: #type) equals: 'identifier'.
	patient := AXPLDomain fromDictionary: (AXPLTemplates named: 'fiche-patient').
	self assert: ((patient fields detect: [ :f | (f at: #label) = 'Téléphone' ]) at: #type) equals: 'phone'.
	self assert: ((patient fields detect: [ :f | (f at: #label) = 'Antécédents' ]) at: #type) equals: 'longtext'.
	self assert: (((AXPLDomain fromDictionary: (AXPLTemplates named: 'attestation')) fields
		collect: [ :f | f at: #type ]) includes: 'signature')
]

{ #category : 'tests - types spécialisés' }
AXPLDomainTest >> testLesTypesSpecialisesConstruisentLeursDescriptions [
	| domain container at copy |
	domain := AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Fiche fournisseur';
		at: #fields put: {
			Dictionary new at: #label put: 'Plafond'; at: #type put: 'money'; at: #currency put: ' eur '; yourself.
			Dictionary new at: #label put: 'Acompte'; at: #type put: 'money'; yourself.
			Dictionary new at: #label put: 'Courriel'; at: #type put: 'email'; yourself.
			Dictionary new at: #label put: 'Téléphone'; at: #type put: 'phone'; yourself.
			Dictionary new at: #label put: 'STAT'; at: #type put: 'identifier'; at: #mask put: '00000 00 0000 0 00000'; yourself.
			Dictionary new at: #label put: 'Remarques'; at: #type put: 'longtext'; yourself.
			Dictionary new at: #label put: 'Contrat'; at: #type put: 'file'; yourself.
			Dictionary new at: #label put: 'Logo'; at: #type put: 'image'; yourself.
			Dictionary new at: #label put: 'Signature'; at: #type put: 'signature'; yourself.
			Dictionary new at: #label put: 'Total'; at: #type put: 'computed'; at: #formula put: '[Plafond] + [Acompte]'; at: #currency put: 'EUR'; yourself };
		yourself).
	container := domain descriptionForAXPL.
	at := [ :label | container children detect: [ :each | each label = label ] ].
	self assert: ((at value: 'Plafond') isKindOf: AXPLMoneyDescription).
	self assert: (at value: 'Plafond') currency equals: 'EUR'.
	self assert: (at value: 'Acompte') currency equals: 'MGA'.
	self assert: ((at value: 'Courriel') isKindOf: AXPLEmailDescription).
	self assert: ((at value: 'Téléphone') isKindOf: AXPLPhoneDescription).
	self assert: (at value: 'STAT') mask equals: '00000 00 0000 0 00000'.
	self assert: ((at value: 'Remarques') isKindOf: SRMemoDescription).
	self assert: (at value: 'Contrat') attachmentKind equals: 'file'.
	self assert: (at value: 'Logo') attachmentKind equals: 'image'.
	self assert: (at value: 'Signature') attachmentKind equals: 'signature'.
	self assert: ((at value: 'Total') propertyAt: #axplCurrency) equals: 'EUR'.
	"Relu depuis ses descriptions (pour le dupliquer), le document garde ses types."
	copy := AXPLDomain fromContainer: container.
	self
		assert: (copy fields collect: [ :f | f at: #type ]) asArray
		equals: #( 'money' 'money' 'email' 'phone' 'identifier' 'longtext' 'file' 'image' 'signature' 'computed' ).
	self assert: ((copy fields detect: [ :f | (f at: #label) = 'STAT' ]) at: #mask) equals: '00000 00 0000 0 00000'.
	self assert: ((copy fields detect: [ :f | (f at: #label) = 'Total' ]) at: #currency) equals: 'EUR'
]

{ #category : 'tests - types spécialisés' }
AXPLDomainTest >> testLesTypesSpecialisesVerifientLeursValeurs [
	| money email phone stat |
	money := AXPLMoneyDescription new currency: 'MGA'; yourself.
	self assert: (money validationMessageFor: 12500) isNil.
	self assert: (money validationMessageFor: 12500.5) equals: 'Un montant en Ariary s''écrit sans décimales.'.
	money currency: 'EUR'.
	self assert: (money validationMessageFor: 12.5) isNil.
	self assert: (money validationMessageFor: 12.555) notNil.
	email := AXPLEmailDescription new.
	#( 'rakoto@intia.mg' 'a.b-c@sous.domaine.org' ) do: [ :each |
		self assert: (email validationMessageFor: each) isNil ].
	#( 'rakoto' 'rakoto@intia' 'ra koto@intia.mg' 'a@@b.mg' '@intia.mg' 'a@intia..mg' 'a@-intia.mg' ) do: [ :each |
		self assert: (email validationMessageFor: each) notNil ].
	phone := AXPLPhoneDescription new.
	#( '034 12 345 67' '+261 34 12 345 67' '(020) 22-123.45' ) do: [ :each |
		self assert: (phone validationMessageFor: each) isNil ].
	#( '12345' '034 12 abc' '34+12345678' '+1 234 567 890 123 456' ) do: [ :each |
		self assert: (phone validationMessageFor: each) notNil ].
	stat := AXPLIdentifierDescription new mask: '00000 00 0000 0 00000'; yourself.
	self assert: (stat normalize: '12345671234512345') equals: '12345 67 1234 5 12345'.
	self assert: (stat normalize: '12345-67-1234-5-12345') equals: '12345 67 1234 5 12345'.
	self assert: (stat normalize: '1234567123451234') isNil.
	self assert: (stat normalize: '1234567123451234A') isNil.
	self assert: (stat validationMessageFor: '12345 67 1234 5 12345') isNil.
	self assert: (stat validationMessageFor: '12345671234512345') equals: 'Format attendu : 00000 00 0000 0 00000 (17 chiffres).'.
	self assert: ((AXPLIdentifierDescription new mask: 'AA-000'; yourself) normalize: 'ab123') equals: 'AB-123'.
	self assert: (AXPLIdentifierDescription isValidMask: '0000000000').
	self deny: (AXPLIdentifierDescription isValidMask: '---').
	self deny: (AXPLIdentifierDescription isValidMask: '00#00')
]

{ #category : 'tests - types spécialisés' }
AXPLDomainTest >> testUnDocumentRefuseDesTypesMalDecrits [
	| make domain |
	make := [ :fields | AXPLDomain fromDictionary: (Dictionary new at: #title put: 'X'; at: #fields put: fields; yourself) ].
	self should: [ make value: { Dictionary new at: #label put: 'P'; at: #type put: 'money'; at: #currency put: 'ZZZ'; yourself } ] raise: Error.
	self should: [ make value: { Dictionary new at: #label put: 'N'; at: #type put: 'identifier'; yourself } ] raise: Error.
	self should: [ make value: { Dictionary new at: #label put: 'N'; at: #type put: 'identifier'; at: #mask put: 'abc'; yourself } ] raise: Error.
	self should: [ make value: { Dictionary new at: #label put: 'S'; at: #type put: 'signature'; at: #default put: 'x'; yourself } ] raise: Error.
	"Une recopie ne va jamais dans une signature."
	self
		should: [ make value: {
			Dictionary new at: #label put: 'R'; at: #type put: 'reference'; at: #reference put: 'patient';
				at: #copies put: { Dictionary new at: #from put: 'Signature'; at: #to put: 'S'; yourself }; yourself.
			Dictionary new at: #label put: 'S'; at: #type put: 'signature'; yourself } ]
		raise: Error.
	"Une devise ou un masque sans objet est retiré."
	domain := make value: { Dictionary new at: #label put: 'T'; at: #type put: 'string'; at: #currency put: 'EUR'; at: #mask put: '000'; yourself }.
	self assert: (domain fields first at: #currency) isNil.
	self assert: (domain fields first at: #mask) isNil.
	"Un calcul cite un montant ; une colonne Montant est en Ariary par défaut."
	domain := make value: {
		Dictionary new at: #label put: 'Lignes'; at: #type put: 'table'; at: #columns put: {
			Dictionary new at: #label put: 'Prix'; at: #type put: 'money'; yourself.
			Dictionary new at: #label put: 'Double'; at: #type put: 'computed'; at: #formula put: '[Prix] * 2'; yourself }; yourself.
		Dictionary new at: #label put: 'Acompte'; at: #type put: 'money'; yourself.
		Dictionary new at: #label put: 'Total'; at: #type put: 'computed'; at: #formula put: 'somme([Lignes].[Prix]) + [Acompte]'; yourself }.
	self assert: ((domain fields first at: #columns) first at: #currency) equals: 'MGA'.
	self assert: ((domain fields first at: #columns) second at: #currency) isNil
]

{ #category : 'tests - types spécialisés' }
AXPLDomainTest >> testUnePieceJointeEstVerifieeDApresSonContenu [
	| bytes png pdf attachment description |
	bytes := #[ 137 80 78 71 13 10 26 10 0 0 0 13 73 72 68 82 ].
	png := bytes base64Encoded.
	attachment := AXPLAttachment
		fromJson: (Dictionary new at: #name put: '../../photo.png'; at: #data put: 'data:image/png;base64,' , png; yourself)
		kind: 'image'.
	self assert: attachment mimeType equals: 'image/png'.
	self assert: attachment name equals: 'photo.png'.
	self assert: attachment byteSize equals: 16.
	self assert: attachment bytes equals: bytes.
	self assert: attachment printString equals: 'photo.png (16 o)'.
	"Le type vient du contenu : un texte nommé .png est refusé, un SVG aussi."
	self
		should: [ AXPLAttachment fromJson: (Dictionary new at: #name put: 'x.png'; at: #data put: 'bonjour' asByteArray base64Encoded; yourself) kind: 'image' ]
		raise: Error.
	self
		should: [ AXPLAttachment fromJson: (Dictionary new at: #name put: 'x.svg'; at: #data put: '<svg xmlns="http://www.w3.org/2000/svg"/>' asByteArray base64Encoded; yourself) kind: 'file' ]
		raise: Error.
	pdf := '%PDF-1.4 test' asByteArray base64Encoded.
	self assert: (AXPLAttachment fromJson: (Dictionary new at: #name put: 'devis.pdf'; at: #data put: pdf; yourself) kind: 'file') mimeType equals: 'application/pdf'.
	self should: [ AXPLAttachment fromJson: (Dictionary new at: #data put: pdf; yourself) kind: 'image' ] raise: Error.
	"Taille limitée : 200 Ko pour une signature."
	self
		should: [ AXPLAttachment fromJson: (Dictionary new at: #data put: (bytes , (ByteArray new: 210 * 1024)) base64Encoded; yourself) kind: 'signature' ]
		raise: Error.
	"Un nom vide ou dangereux est remplacé."
	self assert: (AXPLAttachment fromJson: (Dictionary new at: #name put: '"<>'; at: #data put: pdf; yourself) kind: 'file') name equals: 'fichier.pdf'.
	self assert: (AXPLAttachment sizeText: 1536 * 1024) equals: '1,5 Mo'.
	self assert: (AXPLAttachment sizeText: 2 * 1024 * 1024) equals: '2 Mo'.
	"Le champ vérifie aussi une valeur relue."
	description := AXPLAttachmentDescription new attachmentKind: 'signature'; yourself.
	self assert: (description validationMessageFor: attachment) isNil.
	self assert: (description validationMessageFor: 'texte') notNil.
	self assert: (description validationMessageFor: nil) isNil.
	description beRequired.
	self assert: (description validationMessageFor: nil) equals: 'La signature est obligatoire.'
]

{ #category : 'tests' }
AXPLDomainTest >> testUneFormuleSuitLeRenommageDUnChamp [
	"EX-04-03 : [ancien libellé] devient [nouveau] ; une colonne de tableau
	([Tableau].[colonne]) n'est pas un champ du document et reste telle quelle."
	| renames |
	renames := Dictionary new
		at: 'Quantité' put: 'Nombre';
		at: 'Articles' put: 'Lignes';
		yourself.
	self
		assert: (AXPLFormula source: '[Quantité] * [Prix] + somme([Articles].[Quantité])' renaming: renames)
		equals: '[Nombre] * [Prix] + somme([Lignes].[Quantité])'.
	self
		assert: (AXPLFormula source: 'somme([Articles] . [Quantité]) - [ Quantité ]' renaming: renames)
		equals: 'somme([Lignes] . [Quantité]) - [Nombre]'.
	self assert: (AXPLFormula source: 'arrondi([Prix] * 0,2; 2)' renaming: renames) equals: 'arrondi([Prix] * 0,2; 2)'
]

{ #category : 'tests' }
AXPLDomainTest >> testUnChampNouveauRecoitUnIdentifiantAleatoire [
	"EX-04-03 : l'identifiant d'un champ nouveau n'est plus tiré de son
	libellé ; un identifiant donné est gardé, jamais partagé."
	| data prepared keys |
	data := Dictionary new
		at: #title put: 'Contrat';
		at: #fields put: {
			Dictionary new at: #label put: 'Nom'; yourself.
			Dictionary new at: #label put: 'Ville'; at: #key put: 'ville-1'; yourself.
			Dictionary new at: #label put: 'Pays'; at: #key put: 'ville-1'; yourself };
		yourself.
	prepared := AXPLDomain keyed: data replacing: nil.
	keys := ((AXPLDomain fromDictionary: prepared first) fields collect: [ :each | each at: #key ]) asArray.
	self deny: keys first equals: 'Nom'.
	self assert: keys first size >= 32.
	self assert: keys second equals: 'ville-1'.
	self deny: keys third equals: 'ville-1'.
	self assert: keys asSet size equals: 3.
	self assert: prepared second isEmpty.
	"La description reçue n'est pas modifiée."
	self assert: ((data at: #fields) first at: #key ifAbsent: [ nil ]) isNil.
	"Deux champs nouveaux n'ont jamais le même identifiant."
	self deny: AXPLDomain newFieldKey equals: AXPLDomain newFieldKey
]

{ #category : 'tests' }
AXPLDomainTest >> testUnIdentifiantNeSeChangePas [
	"EX-04-03 : en modification, un champ sans identifiant reprend celui
	du champ actuel de même libellé ; un identifiant inconnu (inventé, ou
	celui d'un champ supprimé) est refusé."
	| current prepared |
	current := AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Contrat';
		at: #fields put: {
			Dictionary new at: #label put: 'Nom'; at: #key put: 'k-nom'; yourself.
			Dictionary new at: #label put: 'Ville'; at: #key put: 'k-ville'; yourself };
		yourself).
	prepared := AXPLDomain
		keyed: (Dictionary new
			at: #title put: 'Contrat';
			at: #fields put: {
				Dictionary new at: #label put: 'Nom'; yourself.
				Dictionary new at: #label put: 'Commune'; at: #key put: 'k-ville'; yourself.
				Dictionary new at: #label put: 'Ville'; yourself };
			yourself)
		replacing: current.
	self
		assert: (((AXPLDomain fromDictionary: prepared first) fields collect: [ :each | each at: #key ]) asArray first: 2)
		equals: #( 'k-nom' 'k-ville' ).
	self deny: ((AXPLDomain fromDictionary: prepared first) fields third at: #key) equals: 'k-ville'.
	"« Ville » est repris par un champ nouveau : ce n'est pas un ancien libellé à remplacer."
	self assert: prepared second isEmpty.
	self
		should: [
			AXPLDomain
				keyed: (Dictionary new
					at: #title put: 'Contrat';
					at: #fields put: { Dictionary new at: #label put: 'Nom'; at: #key put: 'k-invente'; yourself };
					yourself)
				replacing: current ]
		raise: Error
]

{ #category : 'tests' }
AXPLDomainTest >> testLesReglesSuiventUnChampRenomme [
	"EX-04-03 : renommer un champ ne casse ni la condition, ni le calcul,
	ni le contrôle de cohérence qui le citent."
	| current prepared domain fields check |
	current := AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Commande';
		at: #fields put: {
			Dictionary new at: #label put: 'Type'; at: #key put: 'k-type'; at: #type put: 'select'; at: #options put: #( 'Simple' 'Urgent' ); yourself.
			Dictionary new at: #label put: 'Motif'; at: #key put: 'k-motif';
				at: #condition put: (Dictionary new at: #field put: 'Type'; at: #op put: 'egal'; at: #value put: 'Urgent'; yourself); yourself.
			Dictionary new at: #label put: 'Quantité'; at: #key put: 'k-qte'; at: #type put: 'number'; yourself.
			Dictionary new at: #label put: 'Prix'; at: #key put: 'k-prix'; at: #type put: 'number'; yourself.
			Dictionary new at: #label put: 'Total'; at: #key put: 'k-total'; at: #type put: 'computed'; at: #formula put: '[Quantité] * [Prix]'; yourself.
			Dictionary new at: #label put: 'Début'; at: #key put: 'k-debut'; at: #type put: 'date'; yourself.
			Dictionary new at: #label put: 'Fin'; at: #key put: 'k-fin'; at: #type put: 'date'; yourself };
		at: #checks put: { Dictionary new at: #left put: 'Début'; at: #op put: '<='; at: #right put: 'Fin'; yourself };
		yourself).
	"La description envoyée par un client qui n'a renommé que les champs."
	prepared := AXPLDomain keyed: (current asDictionary
		in: [ :data |
			(data at: #fields) do: [ :field |
				(field at: #key) = 'k-type' ifTrue: [ field at: #label put: 'Catégorie' ].
				(field at: #key) = 'k-qte' ifTrue: [ field at: #label put: 'Nombre' ].
				(field at: #key) = 'k-fin' ifTrue: [ field at: #label put: 'Fin du contrat' ] ].
			data ])
		replacing: current.
	self
		assert: prepared second
		equals: (Dictionary new at: 'Type' put: 'Catégorie'; at: 'Quantité' put: 'Nombre'; at: 'Fin' put: 'Fin du contrat'; yourself).
	domain := AXPLDomain fromDictionary: prepared first.
	fields := domain fields.
	self assert: (((fields detect: [ :each | (each at: #key) = 'k-motif' ]) at: #condition) at: #field) equals: 'Catégorie'.
	self assert: ((fields detect: [ :each | (each at: #key) = 'k-total' ]) at: #formula) equals: '[Nombre] * [Prix]'.
	check := domain checks first.
	self assert: (check at: #left) equals: 'Début'.
	self assert: (check at: #right) equals: 'Fin du contrat'
]

{ #category : 'tests' }
AXPLDomainTest >> testUneValeurSuitSonChampParSonIdentifiant [
	"EX-04-03 : la valeur d'un dossier revient au champ de son identifiant,
	renommé depuis ; un champ nouveau qui a pris l'ancien libellé reste vide."
	| before after framework reloaded |
	before := (AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Inscription';
		at: #fields put: { Dictionary new at: #label put: 'Nom'; at: #key put: 'k-nom'; yourself };
		yourself)) id: 'inscription'; yourself.
	after := (AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Inscription';
		at: #fields put: {
			Dictionary new at: #label put: 'Nom de famille'; at: #key put: 'k-nom'; yourself.
			Dictionary new at: #label put: 'Nom'; at: #key put: 'k-autre'; yourself };
		yourself)) id: 'inscription'; yourself.
	framework := AXPLFramework for: (AXPLRecord domain: before).
	(framework psiEngine readDescription: 'Nom') write: 'Rabe' to: framework targetObject.
	reloaded := AXPLFramework
		fromStonString: framework stonString
		domains: (Dictionary new at: 'inscription' put: after; yourself).
	self assert: ((reloaded psiEngine readDescription: 'Nom de famille') read: reloaded targetObject) equals: 'Rabe'.
	self assert: ((reloaded psiEngine readDescription: 'Nom') read: reloaded targetObject) isNil
]

{ #category : 'tests' }
AXPLDomainTest >> testUnDossierSansIdentifiantsSeRelitToujours [
	"Un dossier enregistré avant EX-04-03 (sans #keys) suit encore les
	renommages par la description qu'il emporte."
	| before after framework data reloaded |
	before := (AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Inscription';
		at: #fields put: { Dictionary new at: #label put: 'Nom'; at: #key put: 'k-nom'; yourself };
		yourself)) id: 'inscription'; yourself.
	after := (AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Inscription';
		at: #fields put: { Dictionary new at: #label put: 'Nom de famille'; at: #key put: 'k-nom'; yourself };
		yourself)) id: 'inscription'; yourself.
	framework := AXPLFramework for: (AXPLRecord domain: before).
	(framework psiEngine readDescription: 'Nom') write: 'Rabe' to: framework targetObject.
	data := STON fromString: framework stonString.
	data removeKey: #keys.
	reloaded := AXPLFramework
		fromStonString: (STON toString: data)
		domains: (Dictionary new at: 'inscription' put: after; yourself).
	self assert: ((reloaded psiEngine readDescription: 'Nom de famille') read: reloaded targetObject) equals: 'Rabe'
]

{ #category : 'tests' }
AXPLDomainTest >> testUneVersionPublieeGardeSonEmpreinte [
	"EX-08-02 : l'empreinte SHA-256 ne dépend que du contenu ; elle survit
	au fichier STON, et toute modification du contenu la contredit."
	| domain reloaded file altered |
	domain := self facture id: 'facture-client'; yourself.
	self assert: domain version isNil.
	self assert: domain isIntact.
	domain publish: 3 at: '2026-12-11T10:00:00+03:00' by: 'rabe' name: 'Marie Rabe' note: '  Ajout du montant.  '.
	self assert: domain version equals: 3.
	self assert: (domain publication at: #note) equals: 'Ajout du montant.'.
	self assert: (domain publication at: #sha256) size equals: 64.
	self assert: domain isIntact.
	"Même contenu, même empreinte, quel que soit l'ordre des clés."
	self
		assert: (AXPLDomain sha256Of: (Dictionary new at: #a put: 1; at: #b put: #( 'x' #y ); yourself))
		equals: (AXPLDomain sha256Of: (Dictionary new at: 'b' put: #( #x 'y' ) asOrderedCollection; at: 'a' put: 1; yourself)).
	file := FileSystem memory / 'facture-client.ston'.
	domain saveTo: file.
	reloaded := AXPLDomain loadFrom: file.
	self assert: reloaded version equals: 3.
	self assert: reloaded isIntact.
	self assert: (reloaded publication at: #sha256) equals: (domain publication at: #sha256).
	altered := AXPLDomain fromDictionary: (reloaded asDictionary at: #title put: 'Facture modifiée'; yourself).
	self deny: altered isIntact
]

{ #category : 'tests' }
AXPLDomainTest >> testUnDossierSeRelitAvecSaPropreVersion [
	"EX-08-03 : sans liste de domaines (dossier verrouillé), le dossier
	se relit avec la version qu'il a gardée, pas avec l'actuelle."
	| v1 v2 framework reloaded |
	v1 := (AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Demande';
		at: #fields put: { Dictionary new at: #label put: 'Nom'; at: #key put: 'k-nom'; yourself };
		yourself)) id: 'demande'; yourself.
	v1 publish: 1 at: nil by: nil name: nil note: nil.
	v2 := (AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Demande';
		at: #fields put: {
			Dictionary new at: #label put: 'Nom'; at: #key put: 'k-nom'; yourself.
			Dictionary new at: #label put: 'Ville'; at: #key put: 'k-ville'; yourself };
		yourself)) id: 'demande'; yourself.
	v2 publish: 2 at: nil by: nil name: nil note: nil.
	framework := AXPLFramework for: (AXPLRecord domain: v1).
	(framework psiEngine readDescription: 'Nom') write: 'Rabe' to: framework targetObject.
	self assert: framework modelVersion equals: 1.
	reloaded := AXPLFramework fromStonString: framework stonString domains: nil.
	self assert: reloaded modelVersion equals: 1.
	self assert: (reloaded metaContainer children collect: [ :each | each label ]) asArray equals: #( 'Nom' ).
	reloaded := AXPLFramework fromStonString: framework stonString domains: (Dictionary new at: 'demande' put: v2; yourself).
	self assert: reloaded modelVersion equals: 2.
	self assert: ((reloaded psiEngine readDescription: 'Nom') read: reloaded targetObject) equals: 'Rabe'
]

{ #category : 'tests' }
AXPLDomainTest >> testUneValeurNonRepriseEstMiseDeCote [
	"EX-08-09 : une valeur que la nouvelle version refuse (type changé,
	option retirée) ou dont le champ est retiré n'est jamais perdue.
	EX-08-08 : la migration note chaque champ."
	| v1 v2 framework reloaded again results |
	v1 := (AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Fiche';
		at: #fields put: {
			Dictionary new at: #label put: 'Nom'; at: #key put: 'k-nom'; yourself.
			Dictionary new at: #label put: 'Code'; at: #key put: 'k-code'; yourself.
			Dictionary new at: #label put: 'Choix'; at: #key put: 'k-choix'; at: #type put: 'select'; at: #options put: #( 'A' 'B' ); yourself.
			Dictionary new at: #label put: 'Ville'; at: #key put: 'k-ville'; yourself.
			Dictionary new at: #label put: 'Note'; at: #key put: 'k-note'; yourself };
		yourself)) id: 'fiche'; yourself.
	v1 publish: 1 at: nil by: nil name: nil note: nil.
	v2 := (AXPLDomain fromDictionary: (Dictionary new
		at: #title put: 'Fiche';
		at: #fields put: {
			Dictionary new at: #label put: 'Nom complet'; at: #key put: 'k-nom'; yourself.
			Dictionary new at: #label put: 'Code'; at: #key put: 'k-code'; at: #type put: 'number'; yourself.
			Dictionary new at: #label put: 'Choix'; at: #key put: 'k-choix'; at: #type put: 'select'; at: #options put: #( 'A' ); yourself.
			Dictionary new at: #label put: 'Note'; at: #key put: 'k-note'; yourself };
		yourself)) id: 'fiche'; yourself.
	v2 publish: 2 at: nil by: nil name: nil note: nil.
	framework := AXPLFramework for: (AXPLRecord domain: v1).
	#( #( 'Nom' 'Rabe' ) #( 'Code' 'ABC' ) #( 'Choix' 'B' ) #( 'Ville' 'Antsirabe' ) ) do: [ :pair |
		(framework psiEngine readDescription: pair first) write: pair second to: framework targetObject ].
	reloaded := AXPLFramework fromStonString: framework stonString domains: (Dictionary new at: 'fiche' put: v2; yourself).
	self assert: ((reloaded psiEngine readDescription: 'Nom complet') read: reloaded targetObject) equals: 'Rabe'.
	self
		assert: (reloaded notCarried collect: [ :each | each at: #label ]) asSortedCollection asArray
		equals: #( 'Choix' 'Code' 'Ville' ).
	self assert: (reloaded notCarried allSatisfy: [ :each | (each at: #reason) notNil and: [ (each at: #from) = 1 and: [ (each at: #to) = 2 ] ] ]).
	self assert: ((reloaded notCarried detect: [ :each | (each at: #label) = 'Ville' ]) at: #reason) equals: 'Champ retiré du document.'.
	self assert: ((reloaded notCarried detect: [ :each | (each at: #label) = 'Choix' ]) at: #value) equals: 'B'.
	self assert: reloaded pendingMigrations size equals: 1.
	results := Dictionary new.
	(reloaded migrations first at: #fields) do: [ :each | results at: (each at: #label) put: (each at: #result) ].
	self assert: (results at: 'Nom') equals: 'modifié'.
	self assert: (results at: 'Code') equals: 'non repris'.
	self assert: (results at: 'Choix') equals: 'non repris'.
	self assert: (results at: 'Ville') equals: 'non repris'.
	self assert: (results at: 'Note') equals: 'repris'.
	"Relu encore avec la même version : rien n'est mis de côté deux fois."
	again := AXPLFramework fromStonString: reloaded stonString domains: (Dictionary new at: 'fiche' put: v2; yourself).
	self assert: again notCarried size equals: 3.
	self assert: again migrations size equals: 1.
	"Écrit : daté ; réinitialisé : le dossier garde son histoire."
	again stampMigrationsAt: '2026-12-13T10:00:00+03:00' by: 'rabe' name: 'Marie Rabe'.
	self assert: again pendingMigrations isEmpty.
	self assert: (again migrations first at: #byName) equals: 'Marie Rabe'.
	self assert: (again notCarried allSatisfy: [ :each | (each at: #at) notNil ]).
	self assert: again emptyCopy notCarried size equals: 3.
	"Ignorée : elle reste dans le dossier."
	again ignoreNotCarried: (again notCarried first at: #id) at: 'maintenant' by: 'rabe' name: 'Marie Rabe'.
	reloaded := AXPLFramework fromStonString: again stonString domains: (Dictionary new at: 'fiche' put: v2; yourself).
	self assert: reloaded notCarried size equals: 3.
	self assert: (reloaded notCarried first at: #ignoredByName) equals: 'Marie Rabe'.
	self should: [ reloaded ignoreNotCarried: 99 at: nil by: nil name: nil ] raise: Error
]
