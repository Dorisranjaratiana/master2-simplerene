"
EX-08-10 — la matrice de compatibilité des modifications d'un document
(cahier des charges v2.1, modules 07 et 08), seule source du classement.

Chaque ligne dit, pour une sorte de modification, ce qui arrive aux
brouillons et aux dossiers soumis ou clos :
- MA : migration automatique ;
- MA-avert : migration automatique, avec un avertissement ;
- MC : migration avec la confirmation de l'utilisateur ;
- CV : le dossier garde son ancienne version ;
- RP : la publication est refusée.

Les lignes « précision » complètent le cahier pour ce que le Studio
sait modifier et que le cahier ne nomme pas (présentation, calculs…).
Une modification qu'aucune ligne ne couvre est refusée (hors-matrice).

	AXPLCompatibility changesFrom: ancien to: nouveau usage: valeurs.

compare deux versions champ par champ, par identifiant stable (EX-04-03).
usage : identifiant d'un champ -> les valeurs saisies (celles de tous
les dossiers pour une publication, celles d'un dossier pour décider s'il
migre seul : EX-08-06).
"
Class {
	#name : 'AXPLCompatibility',
	#superclass : 'Object',
	#category : 'AXPL-Core',
	#package : 'AXPL-Core'
}

{ #category : 'matrix' }
AXPLCompatibility class >> matrix [
	"Les lignes de la matrice, dans l'ordre du cahier puis les précisions.
	#dependsOnData : un MC qui ne gêne pas un dossier sans valeur touchée
	(EX-08-06 : ce dossier-là migre seul). #justification : la note de
	version est exigée (EX-07-08)."
	^ {
		self row: 'ajout-facultatif' modification: 'Ajouter un champ facultatif' draft: 'MA' condition: 'Aucune'.
		self row: 'ajout-obligatoire' modification: 'Ajouter un champ obligatoire' draft: 'MC' condition: 'L''utilisateur le renseigne avant soumission'.
		self row: 'renommage' modification: 'Renommer un champ (nom technique ou libellé)' draft: 'MA' condition: 'L''identifiant stable ne change pas'.
		self row: 'niveau' modification: 'Changer le niveau d''affichage' draft: 'MA' condition: 'Respecte EX-05-09'.
		(self row: 'rendre-obligatoire' modification: 'Rendre un champ existant obligatoire' draft: 'MC' condition: 'Justification de l''expert')
			at: #justification put: true;
			at: #dependsOnData put: true;
			yourself.
		self row: 'assouplir-regle' modification: 'Assouplir une règle' draft: 'MA' condition: 'Aucune'.
		(self row: 'durcir-regle' modification: 'Durcir une règle' draft: 'MC' condition: 'Valeurs déjà saisies revérifiées, erreurs listées')
			at: #justification put: true;
			at: #dependsOnData put: true;
			yourself.
		self row: 'visibilite' modification: 'Changer une condition de visibilité' draft: 'MA-avert' condition: 'Valeurs masquées conservées mais non transmises (EX-05-05)'.
		(self row: 'desactiver' modification: 'Désactiver un champ' draft: 'MC' condition: 'La valeur est conservée dans l''historique de migration')
			at: #dependsOnData put: true;
			yourself.
		self row: 'retirer-option' modification: 'Retirer une option d''une liste déjà utilisée' draft: 'MC' condition: 'L''utilisateur choisit une autre option'.
		self row: 'type-sans-conversion' modification: 'Changer le type d''un champ' draft: 'RP' condition: 'Aucune conversion définie entre ces deux types'.
		(self row: 'type-avec-conversion' modification: 'Changer le type d''un champ (conversion définie)' draft: 'MC' condition: 'Conversion explicite et testée')
			at: #dependsOnData put: true;
			yourself.
		self row: 'remplacer' modification: 'Remplacer un champ par plusieurs' draft: 'RP' condition: 'Aucune transformation déclarée'.
		self row: 'supprimer-avec-donnees' modification: 'Supprimer un champ d''une version publiée (des données existent)' draft: 'RP' condition: 'Aucune suppression physique de données : désactivez-le'.
		(self row: 'supprimer-sans-donnees' modification: 'Supprimer un champ d''une version publiée (sans données)' draft: 'MC' condition: 'Traité comme une désactivation')
			at: #dependsOnData put: true;
			yourself.
		(self row: 'presentation' modification: 'Changer la présentation (titre, explication, description, section, largeur, ordre)' draft: 'MA' condition: 'Aucune') at: #source put: 'précision'; yourself.
		(self row: 'calcul' modification: 'Changer un calcul ou une recopie (formule, valeur par défaut, numérotation, devise, verrouillage, affichage d''une référence)' draft: 'MA-avert' condition: 'Les valeurs calculées sont recalculées') at: #source put: 'précision'; yourself.
		(self row: 'retirer-option-inutilisee' modification: 'Retirer une option qu''aucun dossier n''utilise' draft: 'MA' condition: 'Aucune valeur touchée') at: #source put: 'précision'; yourself.
		(self row: 'type-sans-donnees' modification: 'Changer le type d''un champ sans aucune donnée' draft: 'MA' condition: 'Aucune valeur à convertir') at: #source put: 'précision'; yourself.
		(self row: 'colonnes' modification: 'Changer les colonnes d''un tableau' draft: 'MC' condition: 'Les lignes déjà saisies sont revérifiées')
			at: #source put: 'précision';
			at: #dependsOnData put: true;
			yourself.
		(self row: 'lien' modification: 'Changer le document cité par une référence, ou le choix multiple' draft: 'MC' condition: 'Les fiches déjà choisies sont revérifiées')
			at: #source put: 'précision';
			at: #dependsOnData put: true;
			yourself.
		(self row: 'hors-matrice' modification: 'Modification absente de la matrice' draft: 'RP' condition: 'Refusée (EX-08-10)') at: #source put: 'précision'; yourself }
]

{ #category : 'matrix' }
AXPLCompatibility class >> row: anId modification: aText draft: aResult condition: aCondition [
	^ Dictionary new
		at: #id put: anId;
		at: #modification put: aText;
		at: #draft put: aResult;
		at: #closed put: 'CV';
		at: #condition put: aCondition;
		at: #source put: 'cahier';
		at: #justification put: false;
		at: #dependsOnData put: false;
		yourself
]

{ #category : 'matrix' }
AXPLCompatibility class >> rowNamed: anId [
	^ self matrix detect: [ :each | (each at: #id) = anId ] ifNone: [ Error signal: 'Ligne de matrice inconnue : ' , anId ]
]

{ #category : 'matrix' }
AXPLCompatibility class >> results [
	"Du plus grave au moins grave."
	^ #( 'RP' 'MC' 'MA-avert' 'MA' )
]

{ #category : 'conversions' }
AXPLCompatibility class >> textualTypes [
	^ #( 'string' 'longtext' 'email' 'phone' 'identifier' )
]

{ #category : 'conversions' }
AXPLCompatibility class >> conversions [
	"Les conversions définies : la valeur passe telle quelle, puis la
	nouvelle version la revérifie (une valeur refusée est mise de côté,
	EX-08-09). Un texte reste un texte ; un choix d'une liste devient un
	texte ; un entier devient un nombre ou un montant."
	| pairs |
	pairs := OrderedCollection new.
	(self textualTypes , #( 'select' )) do: [ :from |
		self textualTypes do: [ :to | from = to ifFalse: [ pairs add: from -> to ] ] ].
	pairs add: 'integer' -> 'number'.
	^ pairs asArray
]

{ #category : 'conversions' }
AXPLCompatibility class >> canConvert: aFromType to: aToType [
	^ self conversions anySatisfy: [ :each | each key = aFromType and: [ each value = aToType ] ]
]

{ #category : 'usage' }
AXPLCompatibility class >> isPresent: aValue [
	aValue ifNil: [ ^ false ].
	aValue isString ifTrue: [ ^ aValue trimBoth notEmpty ].
	(aValue isCollection and: [ (aValue isKindOf: Dictionary) not ]) ifTrue: [ ^ aValue notEmpty ].
	^ true
]

{ #category : 'usage' }
AXPLCompatibility class >> usageIn: aDossierData [
	"Les valeurs saisies d'un dossier (son fichier, ou son snapshot),
	par identifiant de champ : identifiant -> { valeur }."
	| keys saved usage |
	usage := Dictionary new.
	aDossierData ifNil: [ ^ usage ].
	keys := (aDossierData at: #keys ifAbsent: [ nil ]) ifNil: [ Dictionary new ].
	saved := Dictionary new.
	((aDossierData at: #domain ifAbsent: [ nil ]) ifNotNil: [ :domain |
		(AXPLDomain valueOf: #fields in: domain) ] ifNil: [ #() ]) do: [ :field |
			(field isKindOf: Dictionary) ifTrue: [
				saved at: (AXPLDomain labelOf: field) put: ((AXPLDomain keyOf: field) ifNil: [ AXPLDomain labelOf: field ]) ] ].
	((aDossierData at: #values ifAbsent: [ nil ]) ifNil: [ Dictionary new ]) keysAndValuesDo: [ :label :value |
		(self isPresent: value) ifTrue: [
			| key |
			key := keys at: label ifAbsent: [ saved at: label ifAbsent: [ label ] ].
			(usage at: key ifAbsentPut: [ OrderedCollection new ]) add: value ] ].
	^ usage
]

{ #category : 'usage' }
AXPLCompatibility class >> merge: aCollectionOfUsages [
	"Les usages de plusieurs dossiers, réunis."
	| all |
	all := Dictionary new.
	aCollectionOfUsages do: [ :usage |
		usage keysAndValuesDo: [ :key :values | (all at: key ifAbsentPut: [ OrderedCollection new ]) addAll: values ] ].
	^ all
]

{ #category : 'classifying' }
AXPLCompatibility class >> changesFrom: anOldDomain to: aNewDomain usage: aDictionary [
	"EX-08-10 : chaque modification de anOldDomain à aNewDomain, avec sa
	ligne de la matrice et son résultat."
	| changes old new descriptions oldOrder newOrder renames oldChecks |
	changes := OrderedCollection new.
	new := Dictionary new.
	aNewDomain fields do: [ :each | new at: (each at: #key) put: each ].
	"Un renommage réécrit les règles qui citent l'ancien libellé : ce n'est
	pas un changement de règle (EX-04-03)."
	renames := Dictionary new.
	anOldDomain fields do: [ :each |
		new at: (each at: #key) ifPresent: [ :after |
			(after at: #label) = (each at: #label) ifFalse: [ renames at: (each at: #label) put: (after at: #label) ] ] ].
	old := Dictionary new.
	anOldDomain fields do: [ :each | old at: (each at: #key) put: (self renamed: each with: renames) ].
	oldChecks := anOldDomain checks collect: [ :each | self renamedCheck: each with: renames ].
	descriptions := Dictionary new.
	[ aNewDomain descriptionForAXPL children do: [ :each |
		descriptions at: (each propertyAt: #axplKey ifAbsent: [ nil ]) put: each ] ] on: Error do: [ :err | nil ].
	anOldDomain title = aNewDomain title ifFalse: [
		changes add: (self change: 'presentation' key: nil label: aNewDomain title
			detail: 'Titre : « ' , anOldDomain title asString , ' » → « ' , aNewDomain title asString , ' »' touches: false) ].
	anOldDomain hiddenSections asSet = aNewDomain hiddenSections asSet ifFalse: [
		changes add: (self change: 'visibilite' key: nil label: nil detail: 'Sections masquées' touches: false) ].
	(oldChecks reject: [ :each | aNewDomain checks includes: each ]) do: [ :each |
		changes add: (self change: 'assouplir-regle' key: nil label: nil
			detail: 'Contrôle retiré : ' , (self textOfCheck: each) touches: false) ].
	(aNewDomain checks reject: [ :each | oldChecks includes: each ]) do: [ :each |
		changes add: (self change: 'durcir-regle' key: nil label: nil
			detail: 'Contrôle ajouté : ' , (self textOfCheck: each) touches: aDictionary notEmpty) ].
	aNewDomain fields do: [ :field |
		old
			at: (field at: #key)
			ifPresent: [ :before | changes addAll: (self changesOf: before to: field usage: (aDictionary at: (field at: #key) ifAbsent: [ #() ]) description: (descriptions at: (field at: #key) ifAbsent: [ nil ])) ]
			ifAbsent: [
				changes add: (self
					change: (((field at: #required) and: [ field at: #active ifAbsent: [ true ] ]) ifTrue: [ 'ajout-obligatoire' ] ifFalse: [ 'ajout-facultatif' ])
					key: (field at: #key)
					label: (field at: #label)
					detail: 'Champ ajouté'
					touches: true) ] ].
	anOldDomain fields do: [ :field |
		(new includesKey: (field at: #key)) ifFalse: [
			| used |
			used := (aDictionary at: (field at: #key) ifAbsent: [ #() ]) notEmpty.
			changes add: (self
				change: (used ifTrue: [ 'supprimer-avec-donnees' ] ifFalse: [ 'supprimer-sans-donnees' ])
				key: (field at: #key)
				label: (field at: #label)
				detail: (used
					ifTrue: [ 'Champ supprimé alors que des dossiers ont une valeur : désactivez-le plutôt' ]
					ifFalse: [ 'Champ supprimé' ])
				touches: used) ] ].
	oldOrder := (anOldDomain fields collect: [ :each | each at: #key ]) select: [ :each | new includesKey: each ].
	newOrder := (aNewDomain fields collect: [ :each | each at: #key ]) select: [ :each | old includesKey: each ].
	oldOrder asArray = newOrder asArray ifFalse: [
		changes add: (self change: 'presentation' key: nil label: nil detail: 'Ordre des champs' touches: false) ].
	^ changes asArray
]

{ #category : 'classifying' }
AXPLCompatibility class >> changesOf: anOldField to: aNewField usage: aCollectionOfValues description: aDescriptionOrNil [
	"Les modifications d'un même champ (même identifiant)."
	| changes label used differs presentation calcul |
	changes := OrderedCollection new.
	label := aNewField at: #label.
	used := aCollectionOfValues notEmpty.
	differs := [ :key | (anOldField at: key ifAbsent: [ nil ]) ~= (aNewField at: key ifAbsent: [ nil ]) ].
	(differs value: #label) ifTrue: [
		changes add: (self change: 'renommage' key: (aNewField at: #key) label: label
			detail: 'Renommé : « ' , (anOldField at: #label) , ' » → « ' , label , ' »' touches: false) ].
	((anOldField at: #active ifAbsent: [ true ]) ~= (aNewField at: #active ifAbsent: [ true ])) ifTrue: [
		(aNewField at: #active ifAbsent: [ true ])
			ifTrue: [
				changes add: (self
					change: ((aNewField at: #required) ifTrue: [ 'ajout-obligatoire' ] ifFalse: [ 'ajout-facultatif' ])
					key: (aNewField at: #key) label: label detail: 'Champ réactivé' touches: (aNewField at: #required)) ]
			ifFalse: [
				changes add: (self change: 'desactiver' key: (aNewField at: #key) label: label
					detail: 'Champ désactivé' touches: used) ].
		^ changes asArray ].
	(differs value: #type) ifTrue: [
		changes add: ((self canConvert: (anOldField at: #type) to: (aNewField at: #type))
			ifTrue: [
				self change: 'type-avec-conversion' key: (aNewField at: #key) label: label
					detail: 'Type : ' , (anOldField at: #type) , ' → ' , (aNewField at: #type) touches: used ]
			ifFalse: [
				used
					ifTrue: [
						self change: 'type-sans-conversion' key: (aNewField at: #key) label: label
							detail: 'Type : ' , (anOldField at: #type) , ' → ' , (aNewField at: #type) , ', sans conversion définie, alors que des dossiers ont une valeur' touches: true ]
					ifFalse: [
						self change: 'type-sans-donnees' key: (aNewField at: #key) label: label
							detail: 'Type : ' , (anOldField at: #type) , ' → ' , (aNewField at: #type) touches: false ] ]).
		"Ses règles suivent son nouveau type : le changement de type les couvre."
		^ changes asArray ].
	(differs value: #level) ifTrue: [
		changes add: (self change: 'niveau' key: (aNewField at: #key) label: label
			detail: 'Niveau : ' , (anOldField at: #level) asString , ' → ' , (aNewField at: #level) asString touches: false) ].
	(differs value: #required) ifTrue: [
		changes add: ((aNewField at: #required)
			ifTrue: [
				self change: 'rendre-obligatoire' key: (aNewField at: #key) label: label
					detail: 'Devient obligatoire' touches: used not ]
			ifFalse: [
				self change: 'assouplir-regle' key: (aNewField at: #key) label: label
					detail: 'N''est plus obligatoire' touches: false ]) ].
	changes addAll: (self ruleChangesOf: anOldField to: aNewField usage: aCollectionOfValues description: aDescriptionOrNil).
	changes addAll: (self optionChangesOf: anOldField to: aNewField usage: aCollectionOfValues).
	(differs value: #condition) ifTrue: [ changes add: (self conditionChangeOf: anOldField to: aNewField used: used) ].
	(differs value: #columns) ifTrue: [
		changes add: (self change: 'colonnes' key: (aNewField at: #key) label: label detail: 'Colonnes du tableau' touches: used) ].
	((differs value: #reference) or: [ differs value: #multiple ]) ifTrue: [
		changes add: (self change: 'lien' key: (aNewField at: #key) label: label detail: 'Document cité ou choix multiple' touches: used) ].
	presentation := #( #description #explanations #section #width ) select: [ :each | differs value: each ].
	presentation ifNotEmpty: [
		changes add: (self change: 'presentation' key: (aNewField at: #key) label: label
			detail: 'Présentation : ' , (self namesOf: presentation) touches: false) ].
	calcul := #( #formula #default #numbering #currency #locked #display #copies #link ) select: [ :each | differs value: each ].
	calcul ifNotEmpty: [
		changes add: (self change: 'calcul' key: (aNewField at: #key) label: label
			detail: 'Calcul ou recopie : ' , (self namesOf: calcul) touches: false) ].
	"EX-08-10 : une propriété que la matrice ne connaît pas est refusée."
	((anOldField keys asSet addAll: aNewField keys; yourself)
		reject: [ :each | (self knownProperties includes: each asSymbol) or: [ (differs value: each) not ] ]) do: [ :each |
			changes add: (self change: 'hors-matrice' key: (aNewField at: #key) label: label
				detail: 'Propriété « ' , each asString , ' »' touches: true) ].
	^ changes asArray
]

{ #category : 'classifying' }
AXPLCompatibility class >> renamed: aField with: aDictionary [
	"Ce champ, ses règles citant les nouveaux libellés (aDictionary :
	ancien -> nouveau) : sa condition et sa formule."
	| copy |
	aDictionary isEmpty ifTrue: [ ^ aField ].
	copy := aField copy.
	(aField at: #condition ifAbsent: [ nil ]) ifNotNil: [ :condition |
		copy at: #condition put: (condition copy
			at: #field put: (aDictionary at: (condition at: #field) ifAbsent: [ condition at: #field ]);
			yourself) ].
	(aField at: #formula ifAbsent: [ nil ]) ifNotNil: [ :formula |
		| text |
		text := formula.
		aDictionary keysAndValuesDo: [ :before :after |
			text := text copyReplaceAll: '[' , before , ']' with: '[' , after , ']' ].
		copy at: #formula put: text ].
	^ copy
]

{ #category : 'classifying' }
AXPLCompatibility class >> renamedCheck: aCheck with: aDictionary [
	aDictionary isEmpty ifTrue: [ ^ aCheck ].
	^ aCheck copy
		at: #left put: (aDictionary at: (aCheck at: #left) ifAbsent: [ aCheck at: #left ]);
		at: #right put: (aDictionary at: (aCheck at: #right) ifAbsent: [ aCheck at: #right ]);
		yourself
]

{ #category : 'classifying' }
AXPLCompatibility class >> knownProperties [
	"Les propriétés d'un champ que la matrice classe (AXPLDomain >>
	normalizedField:)."
	^ #( #label #key #type #level #required #active #section #options #explanations #columns #formula #default
		#numbering #locked #reference #display #copies #link #multiple #currency #mask #minLength #maxLength
		#min #max #unique #condition #description #width )
]

{ #category : 'classifying' }
AXPLCompatibility class >> ruleChangesOf: anOldField to: aNewField usage: aCollectionOfValues description: aDescriptionOrNil [
	"Longueurs, bornes, masque, unicité : chacune assouplie ou durcie. Une
	règle durcie touche un dossier dont la valeur ne la respecte plus."
	| changes tighter looser refused |
	changes := OrderedCollection new.
	tighter := OrderedCollection new.
	looser := OrderedCollection new.
	#( #minLength #min ) do: [ :key |
		self compare: (anOldField at: key ifAbsent: [ nil ]) with: (aNewField at: key ifAbsent: [ nil ]) lower: true name: key tighter: tighter looser: looser ].
	#( #maxLength #max ) do: [ :key |
		self compare: (anOldField at: key ifAbsent: [ nil ]) with: (aNewField at: key ifAbsent: [ nil ]) lower: false name: key tighter: tighter looser: looser ].
	(anOldField at: #mask ifAbsent: [ nil ]) = (aNewField at: #mask ifAbsent: [ nil ]) ifFalse: [
		(aNewField at: #mask ifAbsent: [ nil ]) ifNil: [ looser add: #mask ] ifNotNil: [ tighter add: #mask ] ].
	(anOldField at: #unique ifAbsent: [ false ]) = (aNewField at: #unique ifAbsent: [ false ]) ifFalse: [
		(aNewField at: #unique ifAbsent: [ false ]) ifTrue: [ tighter add: #unique ] ifFalse: [ looser add: #unique ] ].
	looser ifNotEmpty: [
		changes add: (self change: 'assouplir-regle' key: (aNewField at: #key) label: (aNewField at: #label)
			detail: 'Règle assouplie : ' , (self namesOf: looser) touches: false) ].
	tighter ifNotEmpty: [
		refused := (tighter includes: #unique)
			ifTrue: [ aCollectionOfValues notEmpty ]
			ifFalse: [ self anyOf: aCollectionOfValues refusedBy: aDescriptionOrNil ].
		changes add: (self change: 'durcir-regle' key: (aNewField at: #key) label: (aNewField at: #label)
			detail: 'Règle durcie : ' , (self namesOf: tighter) touches: refused) ].
	^ changes
]

{ #category : 'classifying' }
AXPLCompatibility class >> compare: anOld with: aNew lower: aBoolean name: aKey tighter: tighter looser: looser [
	"Une borne basse (aBoolean) durcit en montant, une borne haute en
	descendant ; ajoutée, elle durcit ; retirée, elle assouplit."
	anOld = aNew ifTrue: [ ^ self ].
	aNew ifNil: [ ^ looser add: aKey ].
	anOld ifNil: [ ^ tighter add: aKey ].
	([ aBoolean ifTrue: [ aNew > anOld ] ifFalse: [ aNew < anOld ] ] on: Error do: [ true ])
		ifTrue: [ tighter add: aKey ]
		ifFalse: [ looser add: aKey ]
]

{ #category : 'classifying' }
AXPLCompatibility class >> anyOf: aCollectionOfValues refusedBy: aDescriptionOrNil [
	"Une valeur saisie que la nouvelle version refuserait (sans description
	pour vérifier : toute valeur saisie compte)."
	aCollectionOfValues isEmpty ifTrue: [ ^ false ].
	aDescriptionOrNil ifNil: [ ^ true ].
	^ aCollectionOfValues anySatisfy: [ :value |
		[ (aDescriptionOrNil validationMessageFor: value) notNil ] on: Error do: [ true ] ]
]

{ #category : 'classifying' }
AXPLCompatibility class >> optionChangesOf: anOldField to: aNewField usage: aCollectionOfValues [
	"Une option ajoutée assouplit ; une option retirée demande une
	confirmation si un dossier l'a choisie (EX-08-06), sinon non."
	| before after removed used changes |
	changes := OrderedCollection new.
	(#( 'select' 'multiselect' ) includes: (aNewField at: #type)) ifFalse: [ ^ changes ].
	before := ((anOldField at: #options ifAbsent: [ #() ]) ifNil: [ #() ]) asArray.
	after := ((aNewField at: #options ifAbsent: [ #() ]) ifNil: [ #() ]) asArray.
	(after reject: [ :each | before includes: each ]) ifNotEmpty: [ :added |
		changes add: (self change: 'assouplir-regle' key: (aNewField at: #key) label: (aNewField at: #label)
			detail: 'Options ajoutées : ' , (self quoted: added) touches: false) ].
	removed := before reject: [ :each | after includes: each ].
	removed ifEmpty: [ ^ changes ].
	used := removed select: [ :option |
		aCollectionOfValues anySatisfy: [ :value |
			(value isString not and: [ value isCollection ])
				ifTrue: [ value includes: option ]
				ifFalse: [ value = option ] ] ].
	changes add: (used
		ifEmpty: [
			self change: 'retirer-option-inutilisee' key: (aNewField at: #key) label: (aNewField at: #label)
				detail: 'Options retirées : ' , (self quoted: removed) touches: false ]
		ifNotEmpty: [
			self change: 'retirer-option' key: (aNewField at: #key) label: (aNewField at: #label)
				detail: 'Options retirées, déjà choisies : ' , (self quoted: used) touches: true ]).
	^ changes
]

{ #category : 'classifying' }
AXPLCompatibility class >> conditionChangeOf: anOldField to: aNewField used: aBoolean [
	"Une condition qui rend le champ obligatoire est une règle ; une
	condition d'affichage, une visibilité."
	| before after |
	before := anOldField at: #condition ifAbsent: [ nil ].
	after := aNewField at: #condition ifAbsent: [ nil ].
	(after notNil and: [ (after at: #effect) = 'required' ]) ifTrue: [
		^ self change: 'durcir-regle' key: (aNewField at: #key) label: (aNewField at: #label)
			detail: 'Obligatoire selon une condition' touches: true ].
	(before notNil and: [ (before at: #effect) = 'required' and: [ after isNil ] ]) ifTrue: [
		^ self change: 'assouplir-regle' key: (aNewField at: #key) label: (aNewField at: #label)
			detail: 'Condition d''obligation retirée' touches: false ].
	^ self change: 'visibilite' key: (aNewField at: #key) label: (aNewField at: #label)
		detail: 'Condition d''affichage' touches: aBoolean
]

{ #category : 'classifying' }
AXPLCompatibility class >> change: aRowId key: aKeyOrNil label: aLabelOrNil detail: aText touches: aBoolean [
	| row |
	row := self rowNamed: aRowId.
	^ Dictionary new
		at: #row put: aRowId;
		at: #modification put: (row at: #modification);
		at: #result put: (row at: #draft);
		at: #closed put: (row at: #closed);
		at: #condition put: (row at: #condition);
		at: #justification put: (row at: #justification);
		at: #dependsOnData put: (row at: #dependsOnData);
		at: #key put: aKeyOrNil;
		at: #label put: aLabelOrNil;
		at: #detail put: aText;
		at: #touches put: aBoolean;
		yourself
]

{ #category : 'deciding' }
AXPLCompatibility class >> worst: aCollectionOfChanges [
	"Le résultat le plus grave (nil : rien ne change)."
	self results do: [ :result |
		(aCollectionOfChanges anySatisfy: [ :each | (each at: #result) = result ]) ifTrue: [ ^ result ] ].
	^ nil
]

{ #category : 'deciding' }
AXPLCompatibility class >> refusals: aCollectionOfChanges [
	^ aCollectionOfChanges select: [ :each | (each at: #result) = 'RP' ]
]

{ #category : 'deciding' }
AXPLCompatibility class >> needsJustification: aCollectionOfChanges [
	^ aCollectionOfChanges anySatisfy: [ :each | each at: #justification ]
]

{ #category : 'deciding' }
AXPLCompatibility class >> confirmationsOf: aCollectionOfChanges [
	"Pour un dossier (usage : ses valeurs) : ce qui demande sa confirmation.
	Un MC qui dépend des données ne compte que s'il touche ce dossier."
	^ aCollectionOfChanges select: [ :each |
		(each at: #result) = 'RP' or: [
			(each at: #result) = 'MC' and: [ (each at: #dependsOnData) not or: [ each at: #touches ] ] ] ]
]

{ #category : 'deciding' }
AXPLCompatibility class >> isAutomatic: aCollectionOfChanges [
	"EX-08-06 : un brouillon passe seul à la nouvelle version si rien ne
	demande sa confirmation."
	^ (self confirmationsOf: aCollectionOfChanges) isEmpty
]

{ #category : 'private' }
AXPLCompatibility class >> namesOf: aCollection [
	| names |
	names := Dictionary new
		at: #minLength put: 'longueur minimale';
		at: #maxLength put: 'longueur maximale';
		at: #min put: 'minimum';
		at: #max put: 'maximum';
		at: #mask put: 'masque';
		at: #unique put: 'unicité';
		at: #description put: 'description';
		at: #explanations put: 'explications';
		at: #section put: 'section';
		at: #width put: 'largeur';
		at: #formula put: 'formule';
		at: #default put: 'valeur par défaut';
		at: #numbering put: 'numérotation';
		at: #currency put: 'devise';
		at: #locked put: 'verrouillage';
		at: #display put: 'affichage';
		at: #copies put: 'recopies';
		at: #link put: 'lien';
		yourself.
	^ self joined: (aCollection collect: [ :each | names at: each asSymbol ifAbsent: [ each asString ] ])
]

{ #category : 'private' }
AXPLCompatibility class >> quoted: aCollection [
	^ self joined: (aCollection collect: [ :each | '« ' , each asString , ' »' ])
]

{ #category : 'private' }
AXPLCompatibility class >> joined: aCollection [
	^ aCollection asArray inject: '' into: [ :text :each | text isEmpty ifTrue: [ each ] ifFalse: [ text , ', ' , each ] ]
]

{ #category : 'private' }
AXPLCompatibility class >> textOfCheck: aCheck [
	^ '« ' , (aCheck at: #left) asString , ' » ' , (aCheck at: #op) asString , ' « ' , (aCheck at: #right) asString , ' »'
]
