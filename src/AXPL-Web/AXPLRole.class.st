"
M10 — les rôles et ce qu'ils permettent. Les permissions sont celles du
cahier des charges : lecture, création, modification, suppression,
validation, publication, exportation, administration. Elles sont
vérifiées par le serveur à chaque requête (AXPLWebServer >>
authorizationOf:user:) ; la page ne fait que masquer ce qui serait refusé.

« publication » couvre la conception : créer ou modifier un document, son
en-tête, un domaine d'activité, et la réflexivité Ψ. Le niveau d'affichage
(Simple, Base, Expert) ne la donne pas : l'adaptation ne contourne jamais
un contrôle d'accès.
"
Class {
	#name : 'AXPLRole',
	#superclass : 'Object',
	#category : 'AXPL-Web',
	#package : 'AXPL-Web'
}

{ #category : 'accessing' }
AXPLRole class >> all [
	"Pour la page Utilisateurs : chaque rôle, ce qu'il permet, et pourquoi."
	^ self table collect: [ :entry | self jsonFor: (entry at: 1) ]
]

{ #category : 'accessing' }
AXPLRole class >> default [
	^ 'agent'
]

{ #category : 'accessing' }
AXPLRole class >> descriptionOf: aRoleId [
	^ (self entryFor: aRoleId) at: 3
]

{ #category : 'private' }
AXPLRole class >> entryFor: aRoleId [
	^ self table
		detect: [ :entry | (entry at: 1) = aRoleId ]
		ifNone: [ Error signal: 'Rôle inconnu : ' , aRoleId asString , '.' ]
]

{ #category : 'accessing' }
AXPLRole class >> ids [
	^ self table collect: [ :entry | entry at: 1 ]
]

{ #category : 'testing' }
AXPLRole class >> isKnown: aRoleId [
	^ self ids includes: aRoleId
]

{ #category : 'accessing' }
AXPLRole class >> jsonFor: aRoleId [
	^ Dictionary new
		at: #id put: aRoleId;
		at: #title put: (self titleOf: aRoleId);
		at: #description put: (self descriptionOf: aRoleId);
		at: #permissions put: (self permissionsOf: aRoleId);
		yourself
]

{ #category : 'accessing' }
AXPLRole class >> permissionTitles [
	"Chaque permission, dite comme ce qu'elle laisse faire."
	^ OrderedDictionary new
		at: 'lecture' put: 'consulter les dossiers';
		at: 'creation' put: 'créer des dossiers';
		at: 'modification' put: 'modifier les dossiers';
		at: 'suppression' put: 'supprimer des dossiers';
		at: 'validation' put: 'valider des dossiers';
		at: 'publication' put: 'concevoir et publier les documents';
		at: 'exportation' put: 'imprimer et exporter';
		at: 'administration' put: 'gérer les utilisateurs';
		yourself
]

{ #category : 'accessing' }
AXPLRole class >> permissions [
	^ self permissionTitles keys asArray
]

{ #category : 'accessing' }
AXPLRole class >> permissionsOf: aRoleId [
	^ ((self entryFor: aRoleId) at: 4) asArray
]

{ #category : 'private' }
AXPLRole class >> table [
	"Identifiant, nom, description, permissions."
	^ {
		{ 'administrateur'. 'Administrateur'.
			'Tout, y compris les comptes, les rôles et les sessions.'.
			self permissions }.
		{ 'concepteur'. 'Concepteur'.
			'Conçoit les documents (Studio, Ψ) et remplit les dossiers.'.
			#( 'lecture' 'creation' 'modification' 'suppression' 'publication' 'exportation' ) }.
		{ 'valideur'. 'Valideur'.
			'Relit, modifie et valide les dossiers.'.
			#( 'lecture' 'modification' 'validation' 'exportation' ) }.
		{ 'agent'. 'Agent de saisie'.
			'Crée et remplit les dossiers.'.
			#( 'lecture' 'creation' 'modification' 'exportation' ) }.
		{ 'lecteur'. 'Lecteur'.
			'Consulte les dossiers, sans rien modifier.'.
			#( 'lecture' ) } }
]

{ #category : 'accessing' }
AXPLRole class >> titleOf: aRoleId [
	^ (self entryFor: aRoleId) at: 2
]

{ #category : 'accessing' }
AXPLRole class >> titleOfPermission: aPermission [
	^ self permissionTitles at: aPermission asString ifAbsent: [ aPermission asString ]
]
