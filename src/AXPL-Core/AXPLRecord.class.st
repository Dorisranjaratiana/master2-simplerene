"
L'objet d'un dossier dont le domaine est décrit en données (AXPLDomain)
plutôt que par une classe : il n'a pas de variable par champ, toutes ses
valeurs sont dans ses propriétés — comme celles d'un champ créé par Ψ.
Ψ fonctionne donc sur lui exactement comme sur une classe décrite.

	record := AXPLRecord domain: aDomain.
	(AXPLFramework for: record) visibleFieldsAt: #simple.
"
Class {
	#name : 'AXPLRecord',
	#superclass : 'Object',
	#instVars : [
		'domain',
		'properties'
	],
	#category : 'AXPL-Core',
	#package : 'AXPL-Core'
}

{ #category : 'instance creation' }
AXPLRecord class >> domain: anAXPLDomain [
	^ self new setDomain: anAXPLDomain; yourself
]

{ #category : 'accessing' }
AXPLRecord >> axplDomain [
	"Le domaine qui décrit cet objet (AXPLFramework le lit à la place de
	descriptionForAXPL côté classe)."
	^ domain
]

{ #category : 'printing' }
AXPLRecord >> printOn: aStream [
	super printOn: aStream.
	domain ifNotNil: [ aStream nextPutAll: ' ('; nextPutAll: domain title; nextPut: $) ]
]

{ #category : 'accessing' }
AXPLRecord >> properties [
	"Les valeurs : clé tirée du libellé (AXPLDomain) ou clé Ψ -> valeur."
	^ properties ifNil: [ properties := Dictionary new ]
]

{ #category : 'private' }
AXPLRecord >> setDomain: anAXPLDomain [
	domain := anAXPLDomain
]
