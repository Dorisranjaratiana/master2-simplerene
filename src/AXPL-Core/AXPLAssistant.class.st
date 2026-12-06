"
M15 — l'assistant de conception. Il propose un formulaire à partir d'une
description en quelques mots (champs, explications, règles, contrôles) et
relève les incohérences d'une description de document.

Il ne publie jamais rien : sa proposition est vérifiée comme toute
description (AXPLDomain fromDictionary:), montrée dans le studio, puis
enregistrée seulement si une personne l'approuve (le serveur refuse une
proposition non approuvée).

Par défaut, il applique des règles (des mots de la description, chacun
proposant un champ). Un autre moteur, par exemple un modèle de langage,
se branche avec AXPLAssistant engine: [ :description | un Dictionary ] :
sa réponse passe exactement par la même vérification.
"
Class {
	#name : 'AXPLAssistant',
	#superclass : 'Object',
	#classInstVars : [
		'engine'
	],
	#category : 'AXPL-Core',
	#package : 'AXPL-Core'
}

{ #category : 'accessing' }
AXPLAssistant class >> engine [
	^ engine
]

{ #category : 'accessing' }
AXPLAssistant class >> engine: aBlockOrNil [
	"Un bloc description -> proposition (un Dictionary title/fields/checks),
	ou nil pour les règles."
	engine := aBlockOrNil
]

{ #category : 'rules' }
AXPLAssistant class >> field: aLabel type: aType section: aSection with: anArray [
	^ AXPLTemplates field: aLabel type: aType section: aSection with: anArray
]

{ #category : 'rules' }
AXPLAssistant class >> rules [
	"{ mots. champ } dans l'ordre du formulaire. Les mots sont sans accents,
	en minuscules ; une expression de plusieurs mots passe avant ses mots."
	^ {
		{ #( 'prenom' 'prenoms' ). self field: 'Prénom' type: 'string' section: 'Identité' with: { #help -> 'Le prénom, tel qu''il figure sur la pièce d''identité.' } }.
		{ #( 'nom' 'noms' 'nom complet' ). self field: 'Nom' type: 'string' section: 'Identité' with: { #required -> true. #help -> 'Le nom de la personne ou de l''organisation concernée.' } }.
		{ #( 'date de naissance' 'naissance' 'ne le' 'nee le' ). self field: 'Date de naissance' type: 'date' section: 'Identité' with: { #help -> 'Pour calculer l''âge et distinguer deux homonymes.' } }.
		{ #( 'age' ). self field: 'Âge' type: 'integer' section: 'Identité' with: { #min -> 0. #max -> 150. #help -> 'En années révolues.' } }.
		{ #( 'sexe' 'genre' ). self field: 'Sexe' type: 'select' section: 'Identité' with: { #options -> #( 'Féminin' 'Masculin' ) } }.
		{ #( 'cin' 'carte d identite' ). self field: 'CIN' type: 'identifier' section: 'Identité' with: { #mask -> '000 000 000 000'. #help -> 'Carte d''identité nationale : 12 chiffres.' } }.
		{ #( 'nif' ). self field: 'NIF' type: 'identifier' section: 'Identité' with: { #mask -> AXPLTemplates nifMask. #help -> 'Numéro d''identification fiscale : 10 chiffres.' } }.
		{ #( 'telephone' 'tel' 'portable' 'mobile' ). self field: 'Téléphone' type: 'phone' section: 'Coordonnées' with: { #help -> 'Pour joindre la personne rapidement.' } }.
		{ #( 'courriel' 'email' 'mail' 'e mail' ). self field: 'Courriel' type: 'email' section: 'Coordonnées' with: { #help -> 'Pour envoyer une confirmation ou un document.' } }.
		{ #( 'adresse' ). self field: 'Adresse' type: 'longtext' section: 'Coordonnées' with: #() }.
		{ #( 'ville' 'commune' ). self field: 'Ville' type: 'string' section: 'Coordonnées' with: #() }.
		{ #( 'date de debut' 'debut' 'commence' ). self field: 'Date de début' type: 'date' section: 'Détails' with: { #required -> true } }.
		{ #( 'date de fin' 'fin' 'termine' 'jusqu au' ). self field: 'Date de fin' type: 'date' section: 'Détails' with: #() }.
		{ #( 'date et heure' 'heure' 'horaire' 'rendez vous' 'rdv' ). self field: 'Date et heure' type: 'datetime' section: 'Détails' with: #() }.
		{ #( 'date' 'dates' ). self field: 'Date' type: 'date' section: 'Détails' with: { #required -> true. #default -> 'today' } }.
		{ #( 'statut' 'etat' 'avancement' ). self field: 'Statut' type: 'select' section: 'Détails' with: { #options -> #( 'À traiter' 'En cours' 'Terminé' ). #default -> 'À traiter' } }.
		{ #( 'priorite' 'urgence' 'urgent' ). self field: 'Priorité' type: 'select' section: 'Détails' with: { #options -> #( 'Normale' 'Haute' 'Urgente' ). #default -> 'Normale' } }.
		{ #( 'langue' 'langues' ). self field: 'Langues' type: 'multiselect' section: 'Détails' with: { #options -> #( 'Malagasy' 'Français' 'Anglais' ) } }.
		{ #( 'articles' 'produits' 'lignes' 'prestations' ). AXPLTemplates lines: 'Articles' section: 'Articles' price: 'Prix unitaire' total: 'Total' }.
		{ #( 'quantite' 'nombre' 'nombre de' ). self field: 'Quantité' type: 'integer' section: 'Détails' with: { #min -> 0 } }.
		{ #( 'prix' 'montant' 'tarif' 'cout' 'somme' 'total' ). self field: 'Montant' type: 'money' section: 'Détails' with: { #min -> 0. #currency -> AXPLTemplates currency. #help -> 'Le montant, dans la devise du document.' } }.
		{ #( 'motif' 'objet' 'raison' ). self field: 'Motif' type: 'longtext' section: 'Détails' with: { #maxLength -> 500 } }.
		{ #( 'photo' 'image' ). self field: 'Photo' type: 'image' section: 'Pièces' with: #() }.
		{ #( 'piece jointe' 'pieces jointes' 'justificatif' 'justificatifs' 'fichier' ). self field: 'Pièce jointe' type: 'file' section: 'Pièces' with: #() }.
		{ #( 'remarque' 'remarques' 'commentaire' 'commentaires' 'observation' 'observations' ). self field: 'Remarques' type: 'longtext' section: 'Pièces' with: #() }.
		{ #( 'signature' 'signe' 'signer' ). self field: 'Signature' type: 'signature' section: 'Pièces' with: #() } }
]

{ #category : 'normalizing' }
AXPLAssistant class >> words: aString [
	"Le texte en minuscules, sans accents ni ponctuation, entouré
	d'espaces : ' le nom et l age '."
	^ ' ' , ((AXPLDomain withoutAccents: aString asLowercase) collect: [ :char |
		char isLetter ifTrue: [ char ] ifFalse: [ Character space ] ]) , ' '
]

{ #category : 'proposing' }
AXPLAssistant >> propose: aDescription [
	"La proposition, vérifiée : { proposal (la description normalisée).
	notes (pourquoi chaque champ). warnings (incohérences relevées) }.
	Signale une erreur claire si la description manque ou si la
	proposition n'est pas une description valide."
	| text raw domain proposal |
	text := (aDescription ifNil: [ '' ]) asString trimBoth.
	text isEmpty ifTrue: [ Error signal: 'Décrivez le formulaire en quelques mots.' ].
	text size > 2000 ifTrue: [ Error signal: 'La description dépasse 2000 caractères.' ].
	raw := self class engine
		ifNil: [ self ruleProposalFor: text ]
		ifNotNil: [ :block | block value: text ].
	raw isDictionary ifFalse: [ Error signal: 'La proposition de l''assistant n''est pas une description.' ].
	domain := [ AXPLDomain fromDictionary: (raw copy removeKey: #id ifAbsent: [ nil ]; yourself) ]
		on: Error
		do: [ :err | Error signal: 'La proposition de l''assistant est invalide : ' , err messageText ].
	proposal := domain asDictionary.
	proposal removeKey: #id ifAbsent: [ ].
	^ Dictionary new
		at: #proposal put: proposal;
		at: #notes put: ((raw at: #notes ifAbsent: [ #() ]) collect: [ :each | each asString ]) asArray;
		at: #warnings put: (self reviewDomain: domain);
		yourself
]

{ #category : 'proposing' }
AXPLAssistant >> ruleProposalFor: aText [
	"Chaque règle dont un mot figure dans le texte propose son champ ; le
	mot reconnu est retiré, pour qu'une expression (« date de naissance »)
	ne propose pas aussi un mot plus court (« date »)."
	| text fields notes checks table |
	text := self class words: aText.
	fields := OrderedCollection new.
	notes := OrderedCollection new.
	self class rules do: [ :rule |
		| found |
		found := (rule first asSortedCollection: [ :a :b | a size >= b size ])
			detect: [ :word | text includesSubstring: ' ' , word , ' ' ] ifNone: [ nil ].
		found ifNotNil: [
			rule first do: [ :word | text := text copyReplaceAll: ' ' , word , ' ' with: '  ' ].
			fields add: rule second copy.
			notes add: '« ' , (rule second at: #label) , ' » : vous avez écrit « ' , found , ' ».' ] ].
	"Un tableau d'articles calcule son propre total : pas de montant ni de quantité à part."
	table := fields anySatisfy: [ :each | (each at: #type) = 'table' ].
	table ifTrue: [
		fields := fields reject: [ :each | #( 'Montant' 'Quantité' ) includes: (each at: #label) ].
		fields add: (self class field: 'Total' type: 'computed' section: 'Articles' with: {
			#formula -> 'somme([Articles].[Total])'. #currency -> AXPLTemplates currency }) ].
	fields isEmpty ifTrue: [
		notes add: 'Aucun champ précis reconnu : un nom et des remarques, à compléter dans le studio.'.
		fields
			add: (self class field: 'Nom' type: 'string' section: nil with: { #required -> true });
			add: (self class field: 'Remarques' type: 'longtext' section: nil with: #()) ].
	checks := OrderedCollection new.
	((fields anySatisfy: [ :each | (each at: #label) = 'Date de début' ])
		and: [ fields anySatisfy: [ :each | (each at: #label) = 'Date de fin' ] ]) ifTrue: [
			checks add: (Dictionary new
				at: #left put: 'Date de fin';
				at: #op put: '>=';
				at: #right put: 'Date de début';
				at: #message put: 'La fin ne peut pas précéder le début.';
				yourself).
			notes add: 'Contrôle ajouté : la date de fin suit la date de début.' ].
	^ Dictionary new
		at: #title put: (self titleFrom: aText);
		at: #fields put: fields asArray;
		at: #checks put: checks asArray;
		at: #notes put: notes asArray;
		yourself
]

{ #category : 'proposing' }
AXPLAssistant >> titleFrom: aText [
	"La première phrase, si elle est courte ; sinon un titre à changer."
	| first |
	first := ((aText copyUpTo: Character cr) copyUpTo: Character lf) trimBoth.
	#( $: $. $, $; ) do: [ :sep | first := (first copyUpTo: sep) trimBoth ].
	(first isEmpty or: [ first size > 60 ]) ifTrue: [ ^ 'Nouveau formulaire' ].
	^ first first asUppercase asString , first allButFirst
]

{ #category : 'reviewing' }
AXPLAssistant >> review: aDictionary [
	"Les incohérences d'une description de document (une liste de phrases).
	Une description invalide donne la raison du refus."
	| domain |
	domain := [ AXPLDomain fromDictionary: (aDictionary copy removeKey: #id ifAbsent: [ nil ]; yourself) ]
		on: Error
		do: [ :err | ^ { err messageText } ].
	^ self reviewDomain: domain
]

{ #category : 'reviewing' }
AXPLAssistant >> reviewDomain: anAXPLDomain [
	| warnings fields shown unseen labels normalized dates |
	warnings := OrderedCollection new.
	fields := anAXPLDomain fields.
	shown := [ :field |
		(field at: #active ifAbsent: [ true ]) ~= false
			and: [ (anAXPLDomain hiddenSections includes: (field at: #section)) not ] ].
	unseen := (fields reject: [ :each | shown value: each ]) collect: [ :each | each at: #label ].
	fields do: [ :field |
		| label |
		label := field at: #label.
		((field at: #required ifAbsent: [ false ]) = true and: [ (shown value: field) not ]) ifTrue: [
			warnings add: '« ' , label , ' » est obligatoire mais jamais montré (inactif ou section masquée) : il ne sera jamais demandé.' ].
		(field at: #condition ifAbsent: [ nil ]) ifNotNil: [ :condition |
			(unseen includes: (condition at: #field ifAbsent: [ nil ])) ifTrue: [
				warnings add: '« ' , label , ' » dépend de « ' , (condition at: #field) , ' », qui n''est jamais montré.' ] ].
		(field at: #formula ifAbsent: [ nil ]) ifNotNil: [ :formula |
			unseen do: [ :other |
				(formula includesSubstring: '[' , other , ']') ifTrue: [
					warnings add: '« ' , label , ' » calcule avec « ' , other , ' », qui n''est jamais montré.' ] ] ].
		((#( 'select' 'multiselect' ) includes: (field at: #type))
			and: [ (field at: #options ifAbsent: [ #() ]) size = 1 ]) ifTrue: [
				warnings add: '« ' , label , ' » ne propose qu''un seul choix.' ].
		((field at: #type) = 'money' and: [ (field at: #min ifAbsent: [ nil ]) isNil ]) ifTrue: [
			warnings add: '« ' , label , ' » accepte un montant négatif : donnez-lui un minimum de 0 si ce n''est pas voulu.' ].
		(field at: #default ifAbsent: [ nil ]) ifNotNil: [ :default |
			default isNumber ifTrue: [
				| min max |
				min := field at: #min ifAbsent: [ nil ].
				max := field at: #max ifAbsent: [ nil ].
				(((min isNumber and: [ default < min ]) or: [ max isNumber and: [ default > max ] ])) ifTrue: [
					warnings add: '« ' , label , ' » : la valeur par défaut sort des bornes.' ] ] ] ].
	"Deux libellés qui ne diffèrent que par les accents ou les majuscules."
	labels := Dictionary new.
	fields do: [ :field |
		normalized := (self class words: (field at: #label)) trimBoth.
		labels at: normalized ifPresent: [ :other |
			warnings add: '« ' , other , ' » et « ' , (field at: #label) , ' » se ressemblent : un seul champ suffit-il ?' ]
			ifAbsent: [ labels at: normalized put: (field at: #label) ] ].
	"Une date de début et une date de fin sans contrôle entre elles."
	dates := fields select: [ :each | (each at: #type) = 'date' ].
	(dates detect: [ :each | (self class words: (each at: #label)) includesSubstring: ' debut ' ] ifNone: [ nil ]) ifNotNil: [ :start |
		(dates detect: [ :each | (self class words: (each at: #label)) includesSubstring: ' fin ' ] ifNone: [ nil ]) ifNotNil: [ :end |
			(anAXPLDomain checks anySatisfy: [ :check |
				({ check at: #left. check at: #right } includes: (start at: #label))
					and: [ { check at: #left. check at: #right } includes: (end at: #label) ] ]) ifFalse: [
						warnings add: '« ' , (end at: #label) , ' » et « ' , (start at: #label) , ' » : ajoutez un contrôle (la fin après le début).' ] ] ].
	(fields noneSatisfy: [ :each | (each at: #required ifAbsent: [ false ]) = true and: [ shown value: each ] ]) ifTrue: [
		warnings add: 'Aucun champ montré n''est obligatoire : un dossier vide pourrait être enregistré.' ].
	^ warnings asArray
]
