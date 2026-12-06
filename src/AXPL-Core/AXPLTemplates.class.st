"
La bibliothèque de modèles prêts : des documents courants (facture,
devis, reçu, fiche patient, fiche d'inscription…) décrits en données,
comme un document créé dans l'éditeur. On en ajoute un à un domaine en
un clic, puis on l'adapte (titre, champs, niveaux, explications) : le
modèle lui-même ne change pas.

	AXPLTemplates all.                 ""les modèles""
	AXPLTemplates named: 'facture'.    ""un modèle (Dictionary, comme AXPLDomain fromDictionary: l'attend)""
"
Class {
	#name : 'AXPLTemplates',
	#superclass : 'Object',
	#category : 'AXPL-Core',
	#package : 'AXPL-Core'
}

{ #category : 'templates' }
AXPLTemplates class >> all [
	^ {
		self facture.
		self devis.
		self recu.
		self bonDeCommande.
		self fichePatient.
		self ficheInscription.
		self attestation.
		self demandeDeConge.
		self noteDeFrais }
]

{ #category : 'templates' }
AXPLTemplates class >> attestation [
	^ self
		id: 'attestation'
		title: 'Attestation'
		category: 'Général'
		description: 'Attestation ou certificat : bénéficiaire, objet, lieu et date.'
		fields: {
			self field: 'Nom du bénéficiaire' type: 'string' section: 'Bénéficiaire' with: { #required -> true }.
			self field: 'Né(e) le' type: 'date' section: 'Bénéficiaire' with: #().
			self field: 'Objet' type: 'string' section: 'Attestation' with: { #required -> true. #help -> 'Ce que le document atteste, en une phrase.' }.
			self field: 'Fait à' type: 'string' section: 'Attestation' with: #().
			self field: 'Date' type: 'date' section: 'Attestation' with: { #required -> true. #default -> 'today' }.
			self field: 'Signature' type: 'signature' section: 'Attestation' with: { #help -> 'La signature de la personne qui atteste, tracée à l''écran.' } }
]

{ #category : 'templates' }
AXPLTemplates class >> bonDeCommande [
	^ self
		id: 'bon-de-commande'
		title: 'Bon de commande'
		category: 'Commerce'
		description: 'Commande à un fournisseur : articles, quantités et montant total.'
		fields: {
			self field: 'Fournisseur' type: 'string' section: 'Commande' with: { #required -> true }.
			self field: 'N° de commande' type: 'string' section: 'Commande' with: { #required -> true. #numbering -> 'BC-{AAAA}-{0000}' }.
			self field: 'Date' type: 'date' section: 'Commande' with: { #required -> true. #default -> 'today' }.
			self field: 'Livraison souhaitée' type: 'date' section: 'Commande' with: { #level -> 'base' }.
			self lines: 'Articles' section: 'Articles' price: 'Prix unitaire' total: 'Montant'.
			self field: 'Montant total' type: 'computed' section: 'Total' with: { #formula -> 'somme([Articles].[Montant])'. #currency -> self currency } }
]

{ #category : 'private' }
AXPLTemplates class >> column: aLabel type: aType [
	^ Dictionary new
		at: #label put: aLabel;
		at: #type put: aType;
		yourself
]

{ #category : 'templates' }
AXPLTemplates class >> demandeDeConge [
	^ self
		id: 'demande-de-conge'
		title: 'Demande de congé'
		category: 'Ressources humaines'
		description: 'Demande d''un employé : type de congé, dates, nombre de jours, avis.'
		fields: {
			self field: 'Nom de l''employé' type: 'string' section: 'Employé' with: { #required -> true }.
			self field: 'Service' type: 'string' section: 'Employé' with: #().
			self field: 'Type de congé' type: 'select' section: 'Congé' with: { #required -> true. #default -> 'Congé annuel'. #options -> #( 'Congé annuel' 'Maladie' 'Maternité' 'Paternité' 'Exceptionnel' ) }.
			self field: 'Du' type: 'date' section: 'Congé' with: { #required -> true }.
			self field: 'Au' type: 'date' section: 'Congé' with: { #required -> true }.
			self field: 'Nombre de jours' type: 'number' section: 'Congé' with: #().
			self field: 'Motif' type: 'longtext' section: 'Congé' with: { #level -> 'base' }.
			self field: 'Avis du responsable' type: 'select' section: 'Décision' with: { #level -> 'expert'. #options -> #( 'Favorable' 'Défavorable' ) } }
]

{ #category : 'templates' }
AXPLTemplates class >> devis [
	^ self
		id: 'devis'
		title: 'Devis'
		category: 'Commerce'
		description: 'Proposition de prix : lignes de prestations, totaux HT, TVA et TTC, durée de validité.'
		fields: {
			self field: 'Nom du client' type: 'string' section: 'Client' with: { #required -> true }.
			self field: 'Adresse du client' type: 'string' section: 'Client' with: #().
			self field: 'N° de devis' type: 'string' section: 'Devis' with: { #required -> true. #numbering -> 'DEV-{AAAA}-{0000}' }.
			self field: 'Date' type: 'date' section: 'Devis' with: { #required -> true. #default -> 'today' }.
			self field: 'Valable jusqu''au' type: 'date' section: 'Devis' with: { #level -> 'base' }.
			self lines: 'Prestations' section: 'Prestations' price: 'Prix unitaire' total: 'Total'.
			self field: 'Total HT' type: 'computed' section: 'Totaux' with: { #formula -> 'somme([Prestations].[Total])'. #currency -> self currency }.
			self field: 'TVA' type: 'computed' section: 'Totaux' with: { #formula -> 'arrondi([Total HT] * {TVA}; 0)'. #help -> 'Total HT × le taux « TVA » réglé dans Paramètres.'. #currency -> self currency }.
			self field: 'Total TTC' type: 'computed' section: 'Totaux' with: { #formula -> '[Total HT] + [TVA]'. #currency -> self currency } }
]

{ #category : 'templates' }
AXPLTemplates class >> facture [
	^ self
		id: 'facture'
		title: 'Facture'
		category: 'Commerce'
		description: 'Facture client : articles, totaux HT, TVA et TTC calculés, mode de paiement.'
		fields: {
			self field: 'Nom du client' type: 'string' section: 'Client' with: { #required -> true. #help -> 'La personne ou l''entreprise facturée.' }.
			self field: 'Adresse du client' type: 'string' section: 'Client' with: #().
			self field: 'NIF du client' type: 'identifier' section: 'Client' with: { #level -> 'base'. #mask -> self nifMask. #help -> 'Numéro d''identification fiscale : 10 chiffres.' }.
			self field: 'N° de facture' type: 'string' section: 'Facture' with: { #required -> true. #numbering -> 'FAC-{AAAA}-{0000}' }.
			self field: 'Date' type: 'date' section: 'Facture' with: { #required -> true. #default -> 'today' }.
			self field: 'Échéance' type: 'date' section: 'Facture' with: { #level -> 'base' }.
			self lines: 'Articles' section: 'Articles' price: 'Prix unitaire' total: 'Total'.
			self field: 'Total HT' type: 'computed' section: 'Totaux' with: { #formula -> 'somme([Articles].[Total])'. #currency -> self currency }.
			self field: 'TVA' type: 'computed' section: 'Totaux' with: { #formula -> 'arrondi([Total HT] * {TVA}; 0)'. #help -> 'Total HT × le taux « TVA » réglé dans Paramètres.'. #currency -> self currency }.
			self field: 'Total TTC' type: 'computed' section: 'Totaux' with: { #formula -> '[Total HT] + [TVA]'. #currency -> self currency }.
			self field: 'Mode de paiement' type: 'select' section: 'Paiement' with: { #level -> 'base'. #options -> #( 'Espèces' 'Virement' 'Chèque' 'Mobile money' ) }.
			self field: 'Payée' type: 'boolean' section: 'Paiement' with: { #level -> 'base' } }
]

{ #category : 'private' }
AXPLTemplates class >> field: aLabel type: aType section: aSection with: anArrayOfAssociations [
	"Un champ du modèle ; #help donne l'explication « Pourquoi ce champ ? »."
	| field |
	field := Dictionary new
		at: #label put: aLabel;
		at: #type put: aType;
		at: #section put: aSection;
		yourself.
	anArrayOfAssociations do: [ :each |
		each key = #help
			ifTrue: [ field at: #explanations put: (Dictionary new at: 'simple' put: each value; at: 'base' put: each value; yourself) ]
			ifFalse: [ field at: each key put: each value ] ].
	^ field
]

{ #category : 'templates' }
AXPLTemplates class >> fichePatient [
	^ self
		id: 'fiche-patient'
		title: 'Fiche patient'
		category: 'Santé'
		description: 'Identité, contact d''urgence et informations médicales, selon le niveau de l''utilisateur.'
		fields: {
			self field: 'Nom' type: 'string' section: 'Identité' with: { #required -> true }.
			self field: 'Prénom' type: 'string' section: 'Identité' with: { #required -> true }.
			self field: 'Date de naissance' type: 'date' section: 'Identité' with: { #required -> true }.
			self field: 'Sexe' type: 'select' section: 'Identité' with: { #options -> #( 'Féminin' 'Masculin' ) }.
			self field: 'Téléphone' type: 'phone' section: 'Identité' with: #().
			self field: 'Contact d''urgence' type: 'string' section: 'Urgence' with: { #help -> 'La personne à prévenir, avec son numéro.' }.
			self field: 'Groupe sanguin' type: 'select' section: 'Informations médicales' with: { #level -> 'base'. #options -> #( 'A+' 'A-' 'B+' 'B-' 'AB+' 'AB-' 'O+' 'O-' ) }.
			self field: 'Allergies' type: 'longtext' section: 'Informations médicales' with: { #level -> 'base' }.
			self field: 'Antécédents' type: 'longtext' section: 'Informations médicales' with: { #level -> 'expert' } }
]

{ #category : 'templates' }
AXPLTemplates class >> ficheInscription [
	^ self
		id: 'fiche-inscription'
		title: 'Fiche d''inscription'
		category: 'Éducation'
		description: 'Inscription d''un élève ou d''un étudiant : identité, formation, responsable, frais.'
		fields: {
			self field: 'Nom' type: 'string' section: 'Élève' with: { #required -> true }.
			self field: 'Prénom' type: 'string' section: 'Élève' with: { #required -> true }.
			self field: 'Date de naissance' type: 'date' section: 'Élève' with: #().
			self field: 'Classe ou filière' type: 'string' section: 'Formation' with: { #required -> true }.
			self field: 'Année scolaire' type: 'string' section: 'Formation' with: #().
			self field: 'Responsable' type: 'string' section: 'Responsable' with: { #help -> 'Le parent ou le tuteur à contacter.' }.
			self field: 'Téléphone du responsable' type: 'phone' section: 'Responsable' with: #().
			self field: 'Frais d''inscription' type: 'money' section: 'Frais' with: { #level -> 'base'. #currency -> self currency }.
			self field: 'Frais payés' type: 'boolean' section: 'Frais' with: { #level -> 'base' } }
]

{ #category : 'private' }
AXPLTemplates class >> id: anId title: aTitle category: aCategory description: aDescription fields: anArray [
	^ Dictionary new
		at: #template put: anId;
		at: #title put: aTitle;
		at: #category put: aCategory;
		at: #description put: aDescription;
		at: #fields put: anArray;
		yourself
]

{ #category : 'private' }
AXPLTemplates class >> lines: aLabel section: aSection price: aPriceLabel total: aTotalLabel [
	"Un tableau de lignes : désignation, quantité, prix, total de la ligne
	(montants dans la devise des modèles)."
	^ self field: aLabel type: 'table' section: aSection with: {
		#required -> true.
		#columns -> {
			self column: 'Désignation' type: 'string'.
			self column: 'Quantité' type: 'number'.
			(self column: aPriceLabel type: 'money')
				at: #currency put: self currency;
				yourself.
			(self column: aTotalLabel type: 'computed')
				at: #formula put: '[Quantité] * [' , aPriceLabel , ']';
				at: #currency put: self currency;
				yourself } }
]

{ #category : 'templates' }
AXPLTemplates class >> named: anId [
	^ self all
		detect: [ :each | (each at: #template) = anId asString ]
		ifNone: [ Error signal: 'Modèle inconnu : ' , anId asString , '.' ]
]

{ #category : 'templates' }
AXPLTemplates class >> noteDeFrais [
	^ self
		id: 'note-de-frais'
		title: 'Note de frais'
		category: 'Ressources humaines'
		description: 'Dépenses d''un employé à rembourser, avec le total calculé.'
		fields: {
			self field: 'Nom de l''employé' type: 'string' section: 'Employé' with: { #required -> true }.
			self field: 'Mois' type: 'string' section: 'Employé' with: #().
			self field: 'Dépenses' type: 'table' section: 'Dépenses' with: {
				#required -> true.
				#columns -> {
					self column: 'Date' type: 'date'.
					(self column: 'Nature' type: 'select') at: #options put: #( 'Transport' 'Repas' 'Hébergement' 'Fournitures' 'Autre' ); yourself.
					(self column: 'Montant' type: 'money') at: #currency put: self currency; yourself } }.
			self field: 'Total à rembourser' type: 'computed' section: 'Total' with: { #formula -> 'somme([Dépenses].[Montant])'. #currency -> self currency } }
]

{ #category : 'templates' }
AXPLTemplates class >> recu [
	^ self
		id: 'recu'
		title: 'Reçu de paiement'
		category: 'Commerce'
		description: 'Reçu remis contre un paiement : qui a payé, combien, pour quoi, comment.'
		fields: {
			self field: 'N° de reçu' type: 'string' section: 'Reçu' with: { #required -> true. #numbering -> 'REC-{AAAA}-{0000}' }.
			self field: 'Date' type: 'date' section: 'Reçu' with: { #required -> true. #default -> 'today' }.
			self field: 'Reçu de' type: 'string' section: 'Paiement' with: { #required -> true }.
			self field: 'Montant' type: 'money' section: 'Paiement' with: { #required -> true. #currency -> self currency }.
			self field: 'Motif' type: 'string' section: 'Paiement' with: #().
			self field: 'Mode de paiement' type: 'select' section: 'Paiement' with: { #options -> #( 'Espèces' 'Virement' 'Chèque' 'Mobile money' ) } }
]

{ #category : 'templates' }
AXPLTemplates class >> summaries [
	"Ce que l'application web montre de chaque modèle."
	^ self all collect: [ :each |
		Dictionary new
			at: #template put: (each at: #template);
			at: #title put: (each at: #title);
			at: #category put: (each at: #category);
			at: #description put: (each at: #description);
			at: #fields put: (each at: #fields) size;
			yourself ]
]

{ #category : 'private' }
AXPLTemplates class >> currency [
	"La devise des montants des modèles : l'Ariary. Un document ajouté au
	domaine se modifie ensuite dans l'éditeur (une autre devise)."
	^ AXPLCurrency default
]

{ #category : 'private' }
AXPLTemplates class >> nifMask [
	"Le NIF malgache : 10 chiffres."
	^ '0000000000'
]
