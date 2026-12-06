"
Un champ « Référence à une autre fiche » : la facture cite le patient,
le bon de livraison cite la commande. La valeur est le nom (identifiant)
d'un dossier d'un autre document, la cible (target : une classe décrite
ou un document créé sur le web).

- display : les champs de la fiche citée qui la nomment (« Nom »,
  « Prénom ») ;
- copies : ce qui est recopié de la fiche citée quand on la choisit, une
  suite de dictionnaires #from (champ de la fiche citée) -> #to (champ de
  ce document) ;
- link (M07) : 'copie' (par défaut) — les valeurs recopiées sont une copie
  historique, figée au moment du choix : la facture garde l'adresse du
  jour où elle a été faite ; 'dynamique' — elles suivent la fiche citée :
  relues à chaque ouverture, elles ne se saisissent pas ici ;
- multiple (M07) : la relation. Faux (par défaut) : une seule fiche (la
  consultation cite un patient). Vrai : plusieurs fiches (la commande cite
  des produits) ; la valeur est alors la liste de leurs noms, et rien
  n'est recopié.

Le serveur (AXPLWebServer) vérifie que la fiche existe, recopie les
valeurs et retrouve les fiches qui citent un dossier (« Lié à »). Sous-
classe de SRStringDescription : la fenêtre Pharo l'affiche comme un texte.
"
Class {
	#name : 'AXPLReferenceDescription',
	#superclass : 'SRStringDescription',
	#instVars : [
		'target',
		'display',
		'copies',
		'link',
		'multiple'
	],
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'visiting' }
AXPLReferenceDescription >> acceptAXPLVisitor: aVisitor [
	^ aVisitor visitReferenceDescription: self
]

{ #category : 'accessing' }
AXPLReferenceDescription >> copies [
	^ copies ifNil: [ #() ]
]

{ #category : 'accessing' }
AXPLReferenceDescription >> copies: anArray [
	copies := anArray asArray
]

{ #category : 'accessing' }
AXPLReferenceDescription >> display [
	^ display ifNil: [ #() ]
]

{ #category : 'accessing' }
AXPLReferenceDescription >> display: anArray [
	display := anArray asArray
]

{ #category : 'testing' }
AXPLReferenceDescription >> isDynamic [
	^ self link = 'dynamique'
]

{ #category : 'testing' }
AXPLReferenceDescription >> isMultiple [
	^ multiple = true
]

{ #category : 'accessing' }
AXPLReferenceDescription >> link [
	^ link ifNil: [ 'copie' ]
]

{ #category : 'accessing' }
AXPLReferenceDescription >> link: aString [
	link := aString
]

{ #category : 'accessing' }
AXPLReferenceDescription >> multiple: aBoolean [
	multiple := aBoolean = true
]

{ #category : 'accessing' }
AXPLReferenceDescription >> target [
	^ target
]

{ #category : 'accessing' }
AXPLReferenceDescription >> target: aModelName [
	target := aModelName
]

{ #category : 'validating' }
AXPLReferenceDescription >> validationMessageFor: aValue [
	"Requis ou non ; l'existence de la fiche citée est vérifiée par le
	serveur, qui connaît les dossiers."
	| empty |
	empty := aValue isNil or: [ aValue isEmpty ].
	(empty and: [ self isRequired ]) ifTrue: [
		^ self isMultiple ifTrue: [ 'Choisissez au moins une fiche.' ] ifFalse: [ 'Choisissez une fiche.' ] ].
	aValue isNil ifTrue: [ ^ nil ].
	self isMultiple ifTrue: [
		((aValue isCollection and: [ aValue isString not ]) and: [ aValue allSatisfy: [ :each | each isString ] ])
			ifFalse: [ ^ 'Une liste de fiches est attendue.' ].
		aValue size > 200 ifTrue: [ ^ 'Au plus 200 fiches.' ].
		^ nil ].
	aValue isString ifFalse: [ ^ 'Une fiche est attendue.' ].
	^ nil
]
