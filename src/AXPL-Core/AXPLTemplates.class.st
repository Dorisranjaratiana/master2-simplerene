"
La bibliothèque de modèles prêts (M05) : un modèle vierge et des
documents courants (facture, devis, commande, reçu, client, patient,
inscription, étudiant, employé, congé, stock, rapport, procès-verbal,
demande administrative, suivi de projet…) décrits en données,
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
		self vierge.
		self facture.
		self devis.
		self recu.
		self bonDeCommande.
		self ficheClient.
		self ficheStock.
		self fichePatient.
		self ficheInscription.
		self ficheEtudiant.
		self ficheEmploye.
		self demandeDeConge.
		self noteDeFrais.
		self attestation.
		self demandeAdministrative.
		self procesVerbal.
		self rapport.
		self suiviDeProjet }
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
AXPLTemplates class >> demandeAdministrative [
	^ self
		id: 'demande-administrative'
		title: 'Demande administrative'
		category: 'Administration'
		description: 'Une demande adressée à un service : objet, motif, avis du responsable.'
		fields: {
			self field: 'N° de demande' type: 'string' section: 'Demande' with: { #required -> true. #numbering -> 'DA-{AAAA}-{0000}' }.
			self field: 'Date de la demande' type: 'date' section: 'Demande' with: { #required -> true. #default -> 'today' }.
			self field: 'Demandeur' type: 'string' section: 'Demande' with: { #required -> true }.
			self field: 'Service' type: 'string' section: 'Demande' with: #().
			self field: 'Objet' type: 'select' section: 'Demande' with: { #required -> true. #options -> #( 'Attestation' 'Matériel' 'Autorisation' 'Autre' ) }.
			self field: 'Motif' type: 'longtext' section: 'Demande' with: { #required -> true. #help -> 'Pourquoi cette demande, en quelques lignes.' }.
			self field: 'Avis du responsable' type: 'select' section: 'Décision' with: { #level -> 'expert'. #options -> #( 'Favorable' 'Défavorable' ) }.
			self field: 'Signature du responsable' type: 'signature' section: 'Décision' with: { #level -> 'expert' } }
]

{ #category : 'templates' }
AXPLTemplates class >> ficheClient [
	^ self
		id: 'fiche-client'
		title: 'Fiche client'
		category: 'Commerce'
		description: 'Un client, particulier ou entreprise : identité, NIF, coordonnées, plafond de crédit.'
		fields: {
			self field: 'Nom ou raison sociale' type: 'string' section: 'Client' with: { #required -> true }.
			self field: 'Type de client' type: 'select' section: 'Client' with: { #options -> #( 'Particulier' 'Entreprise' 'Administration' ) }.
			self field: 'NIF' type: 'identifier' section: 'Client' with: { #level -> 'base'. #mask -> self nifMask. #help -> 'Le numéro d''identification fiscale, pour les factures.' }.
			self field: 'Adresse' type: 'longtext' section: 'Coordonnées' with: #().
			self field: 'Téléphone' type: 'phone' section: 'Coordonnées' with: #().
			self field: 'Courriel' type: 'email' section: 'Coordonnées' with: #().
			self field: 'Plafond de crédit' type: 'money' section: 'Conditions' with: { #level -> 'expert'. #currency -> self currency. #min -> 0 } }
]

{ #category : 'templates' }
AXPLTemplates class >> ficheEmploye [
	^ self
		id: 'fiche-employe'
		title: 'Fiche employé'
		category: 'Ressources humaines'
		description: 'Un employé : identité, poste, contrat ; le salaire réservé au niveau expert.'
		fields: {
			self field: 'Matricule' type: 'string' section: 'Employé' with: { #required -> true. #numbering -> 'EMP-{0000}' }.
			self field: 'Nom' type: 'string' section: 'Employé' with: { #required -> true }.
			self field: 'Prénom' type: 'string' section: 'Employé' with: #().
			self field: 'Téléphone' type: 'phone' section: 'Employé' with: #().
			self field: 'Poste' type: 'string' section: 'Poste' with: { #required -> true }.
			self field: 'Service' type: 'string' section: 'Poste' with: #().
			self field: 'Date d''embauche' type: 'date' section: 'Poste' with: { #required -> true }.
			self field: 'Type de contrat' type: 'select' section: 'Poste' with: { #options -> #( 'CDI' 'CDD' 'Stage' 'Prestataire' ) }.
			self field: 'Fin du contrat' type: 'date' section: 'Poste' with: { #condition -> (Dictionary new at: #field put: 'Type de contrat'; at: #op put: 'different'; at: #value put: 'CDI'; at: #effect put: 'visible'; yourself) }.
			self field: 'Salaire de base' type: 'money' section: 'Rémunération' with: { #level -> 'expert'. #currency -> self currency. #min -> 0 } }
]

{ #category : 'templates' }
AXPLTemplates class >> ficheEtudiant [
	^ self
		id: 'fiche-etudiant'
		title: 'Fiche étudiant'
		category: 'Éducation'
		description: 'Un étudiant : matricule, filière, niveau et moyenne (de 0 à 20).'
		fields: {
			self field: 'Matricule' type: 'string' section: 'Étudiant' with: { #required -> true. #numbering -> 'ETU-{AAAA}-{0000}' }.
			self field: 'Nom' type: 'string' section: 'Étudiant' with: { #required -> true }.
			self field: 'Prénom' type: 'string' section: 'Étudiant' with: #().
			self field: 'Date de naissance' type: 'date' section: 'Étudiant' with: #().
			self field: 'Courriel' type: 'email' section: 'Étudiant' with: #().
			self field: 'Filière' type: 'string' section: 'Parcours' with: { #required -> true }.
			self field: 'Niveau' type: 'select' section: 'Parcours' with: { #options -> #( 'L1' 'L2' 'L3' 'M1' 'M2' ) }.
			self field: 'Moyenne générale' type: 'number' section: 'Résultats' with: { #level -> 'base'. #min -> 0. #max -> 20 } }
]

{ #category : 'templates' }
AXPLTemplates class >> ficheStock [
	^ self
		id: 'fiche-stock'
		title: 'Fiche de stock'
		category: 'Commerce'
		description: 'Un article et ses entrées et sorties ; le stock actuel se calcule.'
		fields: {
			self field: 'Article' type: 'string' section: 'Article' with: { #required -> true }.
			self field: 'Référence' type: 'string' section: 'Article' with: { #unique -> true }.
			self field: 'Unité' type: 'select' section: 'Article' with: { #options -> #( 'Pièce' 'Kg' 'Litre' 'Carton' 'Mètre' ) }.
			self field: 'Stock initial' type: 'number' section: 'Stock' with: { #min -> 0 }.
			self field: 'Mouvements' type: 'table' section: 'Stock' with: {
				#columns -> {
					self column: 'Date' type: 'date'.
					self column: 'Motif' type: 'string'.
					self column: 'Entrée' type: 'number'.
					self column: 'Sortie' type: 'number' } }.
			self field: 'Stock actuel' type: 'computed' section: 'Stock' with: { #formula -> '[Stock initial] + somme([Mouvements].[Entrée]) - somme([Mouvements].[Sortie])' }.
			self field: 'Seuil d''alerte' type: 'number' section: 'Stock' with: { #level -> 'base'. #min -> 0. #help -> 'En dessous, il faut commander.' } }
]

{ #category : 'templates' }
AXPLTemplates class >> kindOf: aTemplate [
	"Vierge : une page à composer ; prédéfini : un document courant."
	^ (aTemplate at: #template) = 'vierge' ifTrue: [ 'vierge' ] ifFalse: [ 'prédéfini' ]
]

{ #category : 'templates' }
AXPLTemplates class >> procesVerbal [
	^ self
		id: 'proces-verbal'
		title: 'Procès-verbal de réunion'
		category: 'Administration'
		description: 'Une réunion : participants, ordre du jour, décisions avec responsable et échéance.'
		fields: {
			self field: 'Objet de la réunion' type: 'string' section: 'Réunion' with: { #required -> true }.
			self field: 'Date' type: 'date' section: 'Réunion' with: { #required -> true. #default -> 'today' }.
			self field: 'Lieu' type: 'string' section: 'Réunion' with: #().
			self field: 'Président de séance' type: 'string' section: 'Réunion' with: #().
			self field: 'Participants' type: 'longtext' section: 'Réunion' with: { #help -> 'Un nom par ligne.' }.
			self field: 'Ordre du jour' type: 'longtext' section: 'Déroulement' with: #().
			self field: 'Décisions' type: 'table' section: 'Déroulement' with: {
				#columns -> {
					self column: 'Décision' type: 'string'.
					self column: 'Responsable' type: 'string'.
					self column: 'Échéance' type: 'date' } }.
			self field: 'Signature du président' type: 'signature' section: 'Clôture' with: #() }
]

{ #category : 'templates' }
AXPLTemplates class >> rapport [
	^ self
		id: 'rapport'
		title: 'Rapport'
		category: 'Général'
		description: 'Un rapport d''activité ou de mission : résumé, constats, recommandations, pièce jointe.'
		fields: {
			self field: 'Titre' type: 'string' section: 'Rapport' with: { #required -> true }.
			self field: 'Auteur' type: 'string' section: 'Rapport' with: { #required -> true }.
			self field: 'Date' type: 'date' section: 'Rapport' with: { #required -> true. #default -> 'today' }.
			self field: 'Période couverte' type: 'string' section: 'Rapport' with: #().
			self field: 'Résumé' type: 'longtext' section: 'Contenu' with: { #required -> true. #help -> 'L''essentiel en quelques lignes, pour qui ne lira que cela.' }.
			self field: 'Constats' type: 'longtext' section: 'Contenu' with: { #level -> 'base' }.
			self field: 'Recommandations' type: 'longtext' section: 'Contenu' with: { #level -> 'base' }.
			self field: 'Annexe' type: 'file' section: 'Contenu' with: { #level -> 'expert' } }
]

{ #category : 'templates' }
AXPLTemplates class >> suiviDeProjet [
	^ (self
		id: 'suivi-de-projet'
		title: 'Suivi de projet'
		category: 'Gestion de projet'
		description: 'Un projet : état, avancement, tâches et coûts ; la fin suit le début.'
		fields: {
			self field: 'Projet' type: 'string' section: 'Projet' with: { #required -> true }.
			self field: 'Responsable' type: 'string' section: 'Projet' with: { #required -> true }.
			self field: 'Date de début' type: 'date' section: 'Calendrier' with: { #required -> true }.
			self field: 'Date de fin prévue' type: 'date' section: 'Calendrier' with: #().
			self field: 'État' type: 'select' section: 'Avancement' with: { #options -> #( 'À démarrer' 'En cours' 'En pause' 'Terminé' ) }.
			self field: 'Avancement (%)' type: 'number' section: 'Avancement' with: { #min -> 0. #max -> 100 }.
			self field: 'Tâches' type: 'table' section: 'Tâches' with: {
				#columns -> {
					self column: 'Tâche' type: 'string'.
					self column: 'Responsable' type: 'string'.
					self column: 'Échéance' type: 'date'.
					(self column: 'Coût' type: 'money') at: #currency put: self currency; yourself } }.
			self field: 'Coût total' type: 'computed' section: 'Tâches' with: { #formula -> 'somme([Tâches].[Coût])'. #currency -> self currency } })
		at: #checks put: { Dictionary new
			at: #left put: 'Date de fin prévue';
			at: #op put: '>=';
			at: #right put: 'Date de début';
			at: #message put: 'La fin prévue suit le début du projet.';
			yourself };
		yourself
]

{ #category : 'templates' }
AXPLTemplates class >> vierge [
	^ self
		id: 'vierge'
		title: 'Document vierge'
		category: 'Général'
		description: 'Une page à composer : un premier champ, à renommer, puis les vôtres.'
		fields: {
			self field: 'Titre' type: 'string' section: 'Document' with: { #required -> true } }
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
			at: #kind put: (self kindOf: each);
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
