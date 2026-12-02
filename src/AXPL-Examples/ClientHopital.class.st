"
""Objet métier exemple démontrant la généricité du framework.
Contient 13 variables d'instance couvrant un dossier médical complet.
descriptionForAXPL : méthode de classe qui déclare les descriptions graduelles
avec une explication #simple/#base/#expert pour chaque champ (explanation:).
Peut être remplacé par n'importe quel objet métier (Etudiant, Produit, etc.)
sans modifier une seule ligne du framework.""
"
Class {
	#name : 'ClientHopital',
	#superclass : 'Object',
	#instVars : [
		'nom',
		'prenom',
		'sexe',
		'age',
		'isUrgent',
		'dateAdmission',
		'numeroChambre',
		'telephone',
		'assurance',
		'allergies',
		'antecedents',
		'diagnostic',
		'traitement',
		'medecinReferent',
		'statutSortie',
		'contactUrgence',
		'properties'
	],
	#category : 'AXPL-Examples',
	#package : 'AXPL-Examples'
}

{ #category : 'description' }
ClientHopital class >> descriptionForAXPL [
	| container |
	container := SRPriorityContainer new label: 'Dossier Médical Unifié AXPL'.
	
	"=== SECTION 1 : IDENTITÉ DU PATIENT (Niveau Simple) ==="
	
	container add: (SRStringDescription new
		label: 'Nom';
		section: 'Identité';
		accessor: #nom;
		priority: 10;
		level: #simple;
		beRequired;
		explanation: (Dictionary new
			at: #simple put: 'Votre nom de famille officiel.';
			at: #base   put: 'Identifiant pivot pour la corrélation du dossier civil.';
			at: #expert put: 'Clé primaire d''indexation pour l''unicité du dossier patient (RGPD).';
			yourself)).

	container add: (SRStringDescription new
		label: 'Prénom';
		section: 'Identité';
		accessor: #prenom;
		priority: 20;
		level: #simple;
		beRequired;
		explanation: (Dictionary new
			at: #simple put: 'Votre prénom usuel.';
			at: #base   put: 'Attribut d''unicité pour minimiser les risques d''homonymie.';
			at: #expert put: 'Variable de désambiguïsation dans les protocoles d''identification.';
			yourself)).

	container add: (SRNumberDescription new
		label: 'Âge';
		section: 'Identité';
		accessor: #age;
		priority: 30;
		level: #simple; "Passé en simple car essentiel à l'identité"
		beRequired;
		bePositive;
		explanation: (Dictionary new 
			at: #simple put: 'Votre âge actuel.';
			at: #base   put: 'Indicateur pour déclencher des alertes spécifiques (pédiatrie/gériatrie).';
			at: #expert put: 'Facteur de risque démographique utilisé pour l''analyse prédictive.';
			yourself)).

	container add: (SRSingleOptionDescription new
		label: 'Sexe';
		section: 'Identité';
		accessor: #sexe;
		options: #('Masculin' 'Féminin' 'Autre');
		priority: 40;
		level: #simple;
		explanation: (Dictionary new 
			at: #simple put: 'Information biologique pour votre suivi.';
			at: #base   put: 'Paramètre requis pour l''ajustement des dosages physiologiques.';
			at: #expert put: 'Indicateur métabolique pilotant les algorithmes de pharmacocinétique.';
			yourself)).

	"=== SECTION 2 : ÉTAT CLINIQUE & URGENCE (Niveau Expert/Base) ==="

	container add: (SRBooleanDescription new
		label: 'Urgent';
		section: 'État clinique & urgence';
		accessor: #isUrgent;
		priority: 50;
		level: #simple;
		explanation: (Dictionary new 
			at: #simple put: 'Indique si vous avez besoin d''une attention immédiate.';
			at: #base   put: 'Alerte pour le personnel de garde et la gestion des flux.';
			at: #expert put: 'Variable prioritaire pilotant l''ordonnancement de la file d''attente.';
			yourself)).

	container add: (SRStringDescription new
		label: 'Allergies';
		section: 'État clinique & urgence';
		accessor: #allergies;
		priority: 60;
		level: #expert;
		explanation: (Dictionary new 
			at: #simple put: 'Substances qui vous rendent malade.';
			at: #base   put: 'Sécurité alimentaire et médicamenteuse de premier niveau.';
			at: #expert put: 'Donnée critique : Analyse des risques d''anaphylaxie (Sécurité Patient).';
			yourself)).

	container add: (SRStringDescription new
		label: 'Diagnostic';
		section: 'État clinique & urgence';
		accessor: #diagnostic;
		priority: 70;
		level: #expert;
		explanation: (Dictionary new 
			at: #base   put: 'La conclusion médicale sur votre état.';
			at: #expert put: 'Interprétation clinique protégée par le secret professionnel.';
			yourself)).

	container add: (SRStringDescription new
		label: 'Traitement';
		section: 'État clinique & urgence';
		accessor: #traitement;
		priority: 80;
		level: #expert;
		explanation: (Dictionary new 
			at: #simple put: 'Les médicaments que vous devez prendre.';
			at: #base   put: 'Plan de soins pour la dispensation infirmière.';
			at: #expert put: 'Instructions pharmacologiques actives soumises à prescription.';
			yourself)).

	container add: (SRStringDescription new
		label: 'Antécédents';
		section: 'État clinique & urgence';
		accessor: #antecedents;
		priority: 90;
		level: #expert;
		explanation: (Dictionary new 
			at: #base   put: 'Vos anciennes maladies ou opérations.';
			at: #expert put: 'Historique clinique utilisé pour l''interprétation des symptômes actuels.';
			yourself)).

	"=== SECTION 3 : SUIVI HOSPITALIER (Niveau Base) ==="

	container add: (SRSingleOptionDescription new
		label: 'Médecin Référent';
		section: 'Suivi hospitalier';
		accessor: #medecinReferent;
		options: #('Dr. Martin' 'Dr. Lefebvre' 'Dr. Traoré');
		priority: 100;
		level: #base;
		explanation: (Dictionary new 
			at: #simple put: 'Le nom de votre docteur.';
			at: #base   put: 'Praticien hospitalier responsable de votre suivi.';
			at: #expert put: 'Responsable légal du protocole thérapeutique et de la validation clinique.';
			yourself)).

	container add: (SRDateDescription new
		label: 'Date d''Admission';
		section: 'Suivi hospitalier';
		accessor: #dateAdmission;
		priority: 110;
		level: #base;
		explanation: (Dictionary new 
			at: #base   put: 'Jour et heure de votre arrivée à l''hôpital.';
			at: #expert put: 'Horodatage système pour le calcul de la durée moyenne de séjour (DMS).';
			yourself)).

	container add: (SRStringDescription new
		label: 'N° Chambre';
		section: 'Suivi hospitalier';
		accessor: #numeroChambre;
		priority: 120;
		level: #base;
		explanation: (Dictionary new 
			at: #base   put: 'Votre lieu d''hébergement actuel.';
			at: #expert put: 'Donnée de localisation pour la traçabilité des soins de proximité.';
			yourself)).

	"=== SECTION 4 : ADMINISTRATIF & CONTACT (Niveau Base/Expert) ==="

	container add: (SRStringDescription new
		label: 'Téléphone';
		section: 'Administratif & contact';
		accessor: #telephone;
		priority: 130;
		level: #base;
		explanation: (Dictionary new 
			at: #base   put: 'Numéro pour vous joindre ou joindre vos proches.';
			at: #expert put: 'Canal de communication primaire pour la coordination post-hospitalière.';
			yourself)).

	container add: (SRStringDescription new
		label: 'Contact d''Urgence';
		section: 'Administratif & contact';
		accessor: #contactUrgence;
		priority: 140;
		level: #base;
		explanation: (Dictionary new 
			at: #simple put: 'La personne à appeler si besoin.';
			at: #base   put: 'Coordonnées de la personne ressource (proche ou famille).';
			at: #expert put: 'Désignation du tiers de confiance selon le cadre légal (Loi Kouchner).';
			yourself)).

	container add: (SRStringDescription new
		label: 'Assurance';
		section: 'Administratif & contact';
		accessor: #assurance;
		priority: 150;
		level: #base;
		explanation: (Dictionary new 
			at: #base   put: 'Votre couverture santé (Mutuelle/Sécu).';
			at: #expert put: 'Vérification des droits pour la validation du circuit de facturation.';
			yourself)).

	container add: (SRSingleOptionDescription new
		label: 'Statut de Sortie';
		section: 'Administratif & contact';
		accessor: #statutSortie;
		options: #('En cours' 'Sortie autorisée' 'Transfert' 'Décès');
		priority: 160;
		level: #expert;
		explanation: (Dictionary new 
			at: #simple put: 'Votre état de présence à l''hôpital.';
			at: #base   put: 'Situation administrative du séjour.';
			at: #expert put: 'Indicateur de flux patient pour la gestion de la capacité litière.';
			yourself)).

	^ container
]

{ #category : 'accessing' }
ClientHopital >> age [

	^ age
]

{ #category : 'accessing' }
ClientHopital >> age: anObject [

	age := anObject
]

{ #category : 'accessing' }
ClientHopital >> allergies [

	^ allergies
]

{ #category : 'accessing' }
ClientHopital >> allergies: anObject [

	allergies := anObject
]

{ #category : 'accessing' }
ClientHopital >> antecedents [

	^ antecedents
]

{ #category : 'accessing' }
ClientHopital >> antecedents: anObject [

	antecedents := anObject
]

{ #category : 'accessing' }
ClientHopital >> assurance [

	^ assurance
]

{ #category : 'accessing' }
ClientHopital >> assurance: anObject [

	assurance := anObject
]

{ #category : 'accessing' }
ClientHopital >> contactUrgence [

	^ contactUrgence
]

{ #category : 'accessing' }
ClientHopital >> contactUrgence: anObject [

	contactUrgence := anObject
]

{ #category : 'accessing' }
ClientHopital >> dateAdmission [

	^ dateAdmission
]

{ #category : 'accessing' }
ClientHopital >> dateAdmission: anObject [

	dateAdmission := anObject
]

{ #category : 'accessing' }
ClientHopital >> diagnostic [

	^ diagnostic
]

{ #category : 'accessing' }
ClientHopital >> diagnostic: anObject [

	diagnostic := anObject
]

{ #category : 'initialization' }
ClientHopital >> initialize [
	super initialize.
	nom := ''.
	prenom := ''.
	isUrgent := false.
	age := 0.
	allergies := 'Aucune connue'.
	dateAdmission := Date today.
	numeroChambre := ''.
   telephone := ''.
   assurance := ''.
   antecedents := ''.
   diagnostic := ''.
   traitement := ''.
]

{ #category : 'accessing' }
ClientHopital >> isUrgent [

	^ isUrgent
]

{ #category : 'accessing' }
ClientHopital >> isUrgent: anObject [

	isUrgent := anObject
]

{ #category : 'accessing' }
ClientHopital >> medecinReferent [

	^ medecinReferent
]

{ #category : 'accessing' }
ClientHopital >> medecinReferent: anObject [

	medecinReferent := anObject
]

{ #category : 'accessing' }
ClientHopital >> nom [

	^ nom
]

{ #category : 'accessing' }
ClientHopital >> nom: anObject [

	nom := anObject
]

{ #category : 'accessing' }
ClientHopital >> numeroChambre [

	^ numeroChambre
]

{ #category : 'accessing' }
ClientHopital >> numeroChambre: anObject [

	numeroChambre := anObject
]

{ #category : 'accessing' }
ClientHopital >> properties [
	"Dictionnaire des champs créés dynamiquement par Ψ (⑥) : ne porte
	aucune variable d'instance dédiée, contrairement aux champs déclarés
	dans descriptionForAXPL."
	^ properties ifNil: [ properties := Dictionary new ]
]

{ #category : 'accessing' }
ClientHopital >> prenom [

	^ prenom
]

{ #category : 'accessing' }
ClientHopital >> prenom: anObject [

	prenom := anObject
]

{ #category : 'accessing' }
ClientHopital >> sexe [

	^ sexe
]

{ #category : 'accessing' }
ClientHopital >> sexe: anObject [

	sexe := anObject
]

{ #category : 'accessing' }
ClientHopital >> statutSortie [

	^ statutSortie
]

{ #category : 'accessing' }
ClientHopital >> statutSortie: anObject [

	statutSortie := anObject
]

{ #category : 'accessing' }
ClientHopital >> telephone [

	^ telephone
]

{ #category : 'accessing' }
ClientHopital >> telephone: anObject [

	telephone := anObject
]

{ #category : 'accessing' }
ClientHopital >> traitement [

	^ traitement
]

{ #category : 'accessing' }
ClientHopital >> traitement: anObject [

	traitement := anObject
]
