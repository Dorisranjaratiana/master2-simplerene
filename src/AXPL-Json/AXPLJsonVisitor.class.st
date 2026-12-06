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
	^ self jsonFor: aDescription type: 'number'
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
		yourself
]
