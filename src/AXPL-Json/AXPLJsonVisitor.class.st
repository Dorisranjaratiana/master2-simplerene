"
""Implémentation concrète d'AXPLVisitor qui produit une structure de
données pure (Dictionary/Array/String/Number/Boolean, pas d'objet Spec)
au lieu de widgets desktop. Ne dépend que d'AXPL-Core — aucune trace de
Spec2. C'est la preuve que le portage web (Seaside, ou un frontend
JS séparé consommant cette structure) n'a pas besoin de dupliquer la
logique d'adaptation (①), d'explicabilité (②) ou de réflexivité (Ψ).

Le résultat de visit:/acceptAXPLVisitor: est directement sérialisable en
JSON par n'importe quel writer (NeoJSON, STON, etc.) — AXPL-Json ne
prend pas parti sur lequel utiliser.""
"
Class {
	#name : 'AXPLJsonVisitor',
	#superclass : 'AXPLVisitor',
	#category : 'AXPL-Json',
	#package : 'AXPL-Json'
}

{ #category : 'building' }
AXPLJsonVisitor >> assembleContainer: aCollectionOfItems [
	^ Dictionary new
		at: #type put: 'group';
		at: #fields put: aCollectionOfItems asArray;
		yourself
]

{ #category : 'private' }
AXPLJsonVisitor >> jsonFor: aDescription type: aTypeString [
	^ Dictionary new
		at: #label put: aDescription label;
		at: #type put: aTypeString;
		at: #level put: aDescription level asString;
		at: #help put: (aDescription commentFor: level);
		at: #value put: (aDescription read: self targetObject);
		at: #required put: aDescription isRequired;
		at: #section put: aDescription section;
		at: #requiredLevel put: (AXPLFormBuilder requiredLevelFor: aDescription) asString;
		at: #explanations put: (self explanationsOf: aDescription);
		at: #psiCreated put: (aDescription axplExplanation notNil and: [ aDescription axplExplanation isPsiCreated ]);
		at: #locked put: (aDescription propertyAt: #axplLocked ifAbsent: [ false ]);
		at: #numbering put: (aDescription propertyAt: #axplNumbering ifAbsent: [ nil ]);
		at: #rules put: (aDescription propertyAt: #axplRules ifAbsent: [ nil ]);
		at: #condition put: (aDescription propertyAt: #axplCondition ifAbsent: [ nil ]);
		at: #description put: (aDescription propertyAt: #axplDescription ifAbsent: [ nil ]);
		at: #width put: (aDescription propertyAt: #axplWidth ifAbsent: [ 'normal' ]);
		yourself
]

{ #category : 'private' }
AXPLJsonVisitor >> explanationsOf: aDescription [
	"② L'explication du champ à CHAQUE niveau (« Pourquoi ce champ ? »),
	pas seulement à celui de l'utilisateur."
	| explanations |
	explanations := Dictionary new.
	AXPLFormBuilder levels do: [ :each |
		explanations at: each asString put: (aDescription commentFor: each) ].
	^ explanations
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitBooleanDescription: aDescription [
	^ self jsonFor: aDescription type: 'boolean'
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitDateDescription: aDescription [
	| json |
	json := self jsonFor: aDescription type: 'date'.
	"ISO 8601 (AAAA-MM-JJ) : le format de <input type=date>, celui que
	POST /field sait relire (Date >> asString donnait « 2 December 2026 »)."
	json at: #value put: ((json at: #value) ifNotNil: [ :d | d yyyymmdd ]).
	^ json
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitNumberDescription: aDescription [
	"M04 : un nombre entier se saisit sans décimales."
	^ self jsonFor: aDescription type: ((aDescription propertyAt: #axplInteger ifAbsent: [ false ])
		ifTrue: [ 'integer' ] ifFalse: [ 'number' ])
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitDateTimeDescription: aDescription [
	^ self jsonFor: aDescription type: 'datetime'
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitMultipleChoiceDescription: aDescription [
	| json |
	json := self jsonFor: aDescription type: 'multiselect'.
	json at: #options put: aDescription options asArray.
	^ json
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitPasswordDescription: aDescription [
	"Le mot de passe stocké n'est jamais renvoyé au client : un champ
	password s'écrit (POST /field), il ne se relit pas."
	| json |
	json := self jsonFor: aDescription type: 'password'.
	json at: #value put: nil.
	^ json
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitSingleOptionDescription: aDescription [
	| json |
	json := self jsonFor: aDescription type: 'select'.
	json at: #options put: aDescription options asArray.
	^ json
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitStringDescription: aDescription [
	^ self jsonFor: aDescription type: 'string'
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitComputedDescription: aDescription [
	"Un champ calculé : sa valeur (arrondie au centime) et sa formule."
	| json |
	json := self jsonFor: aDescription type: 'computed'.
	json
		at: #value put: (AXPLFormula jsonNumber: (json at: #value));
		at: #formula put: (aDescription formula ifNotNil: [ :formula | formula source ]).
	"Étape D : un calcul peut s'afficher comme un montant (Total TTC en Ariary)."
	(aDescription propertyAt: #axplCurrency ifAbsent: [ nil ]) ifNotNil: [ :code |
		json at: #currency put: (AXPLCurrency jsonFor: code) ].
	^ json
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitTableDescription: aDescription [
	"Un tableau : ses colonnes et ses lignes, colonnes calculées comprises."
	| json |
	json := self jsonFor: aDescription type: 'table'.
	json
		at: #value put: (aDescription rowsJsonOf: self targetObject);
		at: #columns put: (aDescription columns collect: [ :column |
			Dictionary new
				at: #label put: (column at: #label);
				at: #type put: ((column at: #formula ifAbsent: [ nil ]) ifNil: [ column at: #type ] ifNotNil: [ 'computed' ]);
				at: #options put: (column at: #options ifAbsent: [ #() ]);
				at: #formula put: ((column at: #formula ifAbsent: [ nil ]) ifNotNil: [ :formula | formula source ]);
				at: #currency put: ((column at: #currency ifAbsent: [ nil ]) ifNotNil: [ :code | AXPLCurrency jsonFor: code ]);
				yourself ]) asArray.
	^ json
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitReferenceDescription: aDescription [
	"Une référence : le nom de la fiche citée, le document cible et les
	champs qui la nomment. Le serveur ajoute la liste des fiches (#choices)."
	^ (self jsonFor: aDescription type: 'reference')
		at: #target put: aDescription target;
		at: #display put: aDescription display;
		at: #link put: aDescription link;
		at: #multiple put: aDescription isMultiple;
		yourself
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitAttachmentDescription: aDescription [
	"Une pièce jointe, une image ou une signature : son nom, son type et
	sa taille, jamais son contenu (il se télécharge à part)."
	| json |
	json := self jsonFor: aDescription type: aDescription attachmentKind.
	json at: #value put: ((json at: #value) ifNotNil: [ :attachment |
		(attachment isKindOf: AXPLAttachment) ifTrue: [ attachment asJson ] ifFalse: [ nil ] ]).
	json
		at: #accept put: (AXPLAttachment typesFor: aDescription attachmentKind);
		at: #maxSize put: (AXPLAttachment maximumSizeFor: aDescription attachmentKind);
		at: #maxSizeText put: (AXPLAttachment sizeText: (AXPLAttachment maximumSizeFor: aDescription attachmentKind)).
	^ json
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitEmailDescription: aDescription [
	^ self jsonFor: aDescription type: 'email'
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitIdentifierDescription: aDescription [
	"Un identifiant : son masque (« 00000 00 0000 0 00000 ») et ce qu'il
	demande, en mots (« 17 chiffres »)."
	^ (self jsonFor: aDescription type: 'identifier')
		at: #mask put: aDescription mask;
		at: #maskHint put: aDescription formatHint;
		yourself
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitMemoDescription: aDescription [
	^ self jsonFor: aDescription type: 'longtext'
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitMoneyDescription: aDescription [
	"Un montant : sa devise (code, symbole, décimales) pour l'afficher
	« 12 500 Ar »."
	^ (self jsonFor: aDescription type: 'money')
		at: #currency put: (AXPLCurrency jsonFor: aDescription currency);
		yourself
]

{ #category : 'visiting' }
AXPLJsonVisitor >> visitPhoneDescription: aDescription [
	^ self jsonFor: aDescription type: 'phone'
]
