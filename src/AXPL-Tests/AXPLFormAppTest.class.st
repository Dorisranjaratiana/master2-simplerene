"
Tests de la fenêtre AXPLFormApp sans l'ouvrir. Couvre ce qui n'avait
aucun test jusqu'ici et où se cachaient de vrais plantages (parsing des
options d'un champ Choix créé par Ψ) : rendu par niveau, accès Ψ réservé
au niveau le plus privilégié, Annuler, validation à l'enregistrement,
explication des champs masqués. Les dialogues (UIManager) ne sont pas
testés ; la logique qu'ils utilisent en est extraite et testée ici.
"
Class {
	#name : 'AXPLFormAppTest',
	#superclass : 'TestCase',
	#instVars : [
		'client',
		'app'
	],
	#category : 'AXPL-Tests',
	#package : 'AXPL-Tests'
}

{ #category : 'running' }
AXPLFormAppTest >> setUp [
    super setUp.
    client := ClientHopital new.
    app := AXPLFormApp new.
    app targetObject: client.
]

{ #category : 'tests' }
AXPLFormAppTest >> testRenduParNiveau [
    "Un widget par champ visible ; Ψ seulement au niveau le plus privilégié."
    | framework |
    framework := AXPLFramework for: client.
    AXPLFormBuilder levels do: [ :lvl |
        app selectLevel: lvl.
        self
            assert: app displayedFieldCount
            equals: (framework visibleFieldsAt: lvl) size.
        self
            assert: app isPsiAvailable
            equals: lvl = AXPLFormBuilder mostPrivilegedLevel ].
]

{ #category : 'tests' }
AXPLFormAppTest >> testAnnulerRepartDUnObjetEtDUnMoteurNeufs [
    | ancienMeta |
    client nom: 'Ranjaratiana'.
    ancienMeta := app metaContainer.
    app psiEngine createField: 'Note interne' type: SRStringDescription level: #expert.
    app resetInterface.
    self deny: app targetObject == client.
    self assert: app targetObject nom equals: ''.
    self deny: app metaContainer == ancienMeta.
    self assert: (app psiEngine readDescription: 'Note interne') isNil.
]

{ #category : 'tests' }
AXPLFormAppTest >> testChampsInvalidesAvantEnregistrement [
    client age: -5.
    self assert: (app invalidFields anySatisfy: [ :d | d label = 'Âge' ]).
    client age: 30.
    self deny: (app invalidFields anySatisfy: [ :d | d label = 'Âge' ]).
]

{ #category : 'tests' }
AXPLFormAppTest >> testParseOptionsDUnChampChoix [
    "Régression : utilisait tokenize:/trimSeparators, absents de Pharo 13
    — créer un champ Choix depuis le menu Ψ plantait."
    self assert: (app parseOptions: ' A, B ,AB,  O ') equals: #('A' 'B' 'AB' 'O').
    self assert: (app parseOptions: 'A, , B') equals: #('A' 'B').
]

{ #category : 'tests' }
AXPLFormAppTest >> testExplicationDesChampsMasquesDonneLeNiveauRequis [
    "② Dire pourquoi un champ est masqué = dire quel niveau le débloque."
    | hidden text |
    app selectLevel: #simple.
    hidden := (AXPLFramework for: client) hiddenFieldsAt: #simple.
    text := app hiddenFieldsExplanationText: hidden.
    self assert: (text includesSubstring: 'Allergies — visible à partir du niveau Expert').
    self assert: (text includesSubstring: 'Médecin Référent — visible à partir du niveau Base').
]


{ #category : 'tests' }
AXPLFormAppTest >> testFenetreJamaisPlusGrandeQueLEcran [
    "Régression : en Expert, la barre des boutons passait sous le bord de
    l'écran. La fenêtre garde la taille de la maquette, plafonnée à l'écran."
    self assert: app windowExtent <= AXPLFormApp designExtent.
    app currentWorld ifNotNil: [ :world |
        self assert: app windowExtent <= world extent ].
]

{ #category : 'tests' }
AXPLFormAppTest >> testLaFenetreOuverteGardeSaTailleAChaqueNiveau [
    "La fenêtre ne change plus de taille d'un niveau à l'autre : le
    formulaire et le panneau de droite défilent. Ce test ouvre une vraie
    fenêtre (celle de la CI est petite) et passe par les trois niveaux."
    | window extent |
    window := app open.
    [ extent := window adapter widget extent.
      self assert: extent <= app maxWindowExtent.
      AXPLFormBuilder levels do: [ :lvl |
            app selectLevel: lvl.
            window adapter widget fullBounds.
            self assert: window adapter widget extent equals: extent ] ]
        ensure: [ window close ].
]

{ #category : 'tests' }
AXPLFormAppTest >> testEtatInitialNeutre [
    "À l'ouverture : aucun niveau choisi, aucun formulaire, aucun bouton."
    self assert: app selectedLevel isNil.
    self assert: app formContainer layout presenters isEmpty.
    self deny: (app bodyContainer layout presenters includes: app actionBar).
]

{ #category : 'tests' }
AXPLFormAppTest >> testChoisirUnNiveauAfficheDirectementLeFormulaire [
    "Plus de bouton Rafraîchir : la sélection suffit."
    app selectLevel: #base.
    self
        assert: app displayedFieldCount
        equals: ((AXPLFramework for: client) visibleFieldsAt: #base) size.
    self assert: (app bodyContainer layout presenters includes: app actionBar).
]

{ #category : 'tests' }
AXPLFormAppTest >> testAnnulerDepuisExpertRevientALEcranNeutre [
    "Régression : depuis Base/Expert, Annuler remettait la liste sur Simple,
    ce qui relançait le rendu de Simple dans une fenêtre réduite."
    app selectLevel: #expert.
    app resetInterface.
    self assert: app selectedLevel isNil.
    self assert: app formContainer layout presenters isEmpty.
    self deny: (app bodyContainer layout presenters includes: app actionBar).
]

{ #category : 'tests' }
AXPLFormAppTest >> testRevenirDExpertASimpleRepartDUnFormulaireNeuf [
    "Régression : le conteneur du formulaire était réutilisé d'un niveau
    à l'autre ; son widget gardait la taille du formulaire Expert, et
    Simple s'affichait avec des barres de défilement inutiles."
    | conteneurExpert |
    app selectLevel: #expert.
    conteneurExpert := app formContainer.
    app selectLevel: #simple.
    self deny: app formContainer == conteneurExpert.
    self
        assert: app displayedFieldCount
        equals: ((AXPLFramework for: client) visibleFieldsAt: #simple) size.
]


{ #category : 'tests' }
AXPLFormAppTest >> testSaisieRefuseeBloqueLEnregistrement [
    "L'écran ne doit pas pouvoir être enregistré tant qu'il affiche une
    valeur que l'objet n'a pas."
    | ageInput |
    app selectLevel: #simple.
    ageInput := app formPresenter widgetFor: 'Âge'.
    ageInput number: -5.
    self assert: (app pendingErrors includesKey: 'Âge').
    self assert: (app statusLabel label includesSubstring: '⚠').
    ageInput number: 30.
    self assert: app pendingErrors isEmpty.
    self assert: app statusLabel label equals: app formTitle.
    self assert: app saveButton isEnabled.
    ageInput number: -5.
    self deny: app saveButton isEnabled.
    self assert: (app validationLabel label includesSubstring: 'Âge').
]

{ #category : 'tests' }
AXPLFormAppTest >> testCiblesDExplication [
    "Ψ → Modifier → l'explication : un niveau précis, ou tous à la fois."
    self
        assert: app explanationTargets
        equals: (AXPLFormBuilder levels collect: [ :each | each asString ]) asArray , #( 'Tous les niveaux' ).
]

{ #category : 'tests' }
AXPLFormAppTest >> testModifierLExplicationDUnNiveauDepuisLaFenetre [
    | desc simpleAvant expert |
    desc := app psiEngine readDescription: 'Nom'.
    simpleAvant := desc commentFor: #simple.
    expert := AXPLFormBuilder levels indexOf: #expert.
    self assert: (app currentExplanationOf: 'Nom' forTarget: expert) equals: (desc commentFor: #expert).
    app applyExplanation: 'Nom de naissance.' to: 'Nom' forTarget: expert.
    self assert: (desc commentFor: #expert) equals: 'Nom de naissance.'.
    self assert: (desc commentFor: #simple) equals: simpleAvant.
    self assert: (app psiEngine traceLog last value includesSubstring: 'Explication').
]

{ #category : 'tests' }
AXPLFormAppTest >> testModifierLExplicationPourTousLesNiveauxDepuisLaFenetre [
    | desc tous |
    desc := app psiEngine readDescription: 'Nom'.
    tous := app explanationTargets size.
    self assert: (app currentExplanationOf: 'Nom' forTarget: tous) equals: (desc commentFor: desc level).
    app applyExplanation: 'Nom de famille.' to: 'Nom' forTarget: tous.
    AXPLFormBuilder levels do: [ :lvl |
        self assert: (desc commentFor: lvl) equals: 'Nom de famille.' ].
]

{ #category : 'tests' }
AXPLFormAppTest >> testAnnulerLaDerniereModificationPsiDepuisLaFenetre [
    "↶ Le formulaire est redessiné : le champ créé par Ψ disparaît."
    | attendu annule |
    app selectLevel: #expert.
    attendu := app displayedFieldCount.
    app psiEngine createField: 'Note interne' type: SRStringDescription level: #simple.
    app updateInterface.
    self assert: app displayedFieldCount equals: attendu + 1.
    annule := app undoLastPsiChange.
    self assert: annule equals: 'Création : Note interne'.
    self assert: app displayedFieldCount equals: attendu.
]

{ #category : 'tests - dossiers' }
AXPLFormAppTest >> testEnregistrerPuisOuvrirUnDossier [
    app dossiersDirectory: FileSystem memory / 'dossiers'.
    client nom: 'Ranjaratiana'.
    app psiEngine createField: 'Note interne' type: SRStringDescription level: #simple.
    app saveDossierAs: 'patient1'.
    self assert: app dossierNames equals: #('patient1').
    app resetInterface.
    self assert: app targetObject nom equals: ''.
    app selectLevel: #simple.
    app openDossier: 'patient1'.
    self assert: app targetObject nom equals: 'Ranjaratiana'.
    self assert: (app psiEngine readDescription: 'Note interne') notNil.
    self assert: app currentDossierName equals: 'patient1'.
    "Le formulaire du niveau courant est redessiné avec le champ Ψ."
    self
        assert: app displayedFieldCount
        equals: (app framework visibleFieldsAt: #simple) size.
    self assert: (app statusLabel label includesSubstring: 'patient1').
]

{ #category : 'tests - dossiers' }
AXPLFormAppTest >> testOuvrirSansNiveauResteSurLEcranNeutre [
    app dossiersDirectory: FileSystem memory / 'dossiers'.
    app saveDossierAs: 'vide'.
    app openDossier: 'vide'.
    self assert: app selectedLevel isNil.
    self assert: app formContainer layout presenters isEmpty.
    self assert: (app statusLabel label includesSubstring: 'vide').
]

{ #category : 'tests - dossiers' }
AXPLFormAppTest >> testNomDeDossierInvalideRefuse [
    "Un nom de dossier n'est jamais un chemin."
    app dossiersDirectory: FileSystem memory / 'dossiers'.
    self should: [ app saveDossierAs: '../ailleurs' ] raise: Error.
    self should: [ app saveDossierAs: '   ' ] raise: Error.
    self assert: app dossierNames isEmpty.
]

{ #category : 'tests' }
AXPLFormAppTest >> testLeFormulaireEstDessineParSpecForm [
	"Le formulaire de la fenêtre est un SFContainerPresenter de Spec-Form
	(pharo-spec/Spec-Form), alimenté par AXΨL au niveau choisi."
	app selectLevel: #base.
	self assert: (app formPresenter isKindOf: SFContainerPresenter).
	self assert: app formPresenter level equals: #base.
	self assert: (app formContainer layout presenters includes: app formPresenter).
	app resetInterface.
	self assert: app formPresenter isNil.
]

{ #category : 'tests' }
AXPLFormAppTest >> testLeFormulaireAfficheToutesSesLignes [
	"Régression, constatée dans une vraie image : le formulaire Spec-Form,
	ajouté sans hauteur, n'avait à l'écran que la hauteur d'une ligne —
	seul « Nom » apparaissait. On mesure ici la hauteur réelle du
	formulaire dans une fenêtre ouverte, à chaque niveau."
	| window |
	window := app open.
	[ AXPLFormBuilder levels do: [ :lvl |
			| visible formMorph |
			app selectLevel: lvl.
			visible := (AXPLFramework for: client) visibleFieldsAt: lvl.
			window adapter widget fullBounds.
			formMorph := app formPresenter adapter widget.
			self
				assert: formMorph height >= (app formPresenter preferredHeight * 9 // 10)
				description: lvl asString , ' : formulaire haut de ' , formMorph height printString
					, ' pixels pour ' , visible size printString , ' champs' ] ]
		ensure: [ window close ]
]

{ #category : 'tests' }
AXPLFormAppTest >> testLInfobulleEstSurLeWidgetMorphicDuLabel [
	"Ce que Morphic affiche au survol : le balloonText du morph du label,
	dans une vraie fenêtre ouverte (pas seulement le help du presenter).
	Morphic coupe les longues explications en plusieurs lignes : on
	compare les mots, pas les retours à la ligne."
	| window nom |
	nom := app psiEngine readDescription: 'Nom'.
	window := app open.
	[ #( #simple #expert ) do: [ :lvl |
			| label morph |
			app selectLevel: lvl.
			window adapter widget fullBounds.
			label := app formPresenter labelFor: 'Nom'.
			morph := label adapter widget.
			self
				assert: morph balloonText asString substrings = (nom commentFor: lvl) substrings
				description: lvl asString , ' : morph ' , morph class name , ' balloonText = '
					, morph balloonText printString ] ]
		ensure: [ window close ]
]

{ #category : 'tests - contextes' }
AXPLFormAppTest >> testCaseObligatoiresSeulement [
	"Objectif 2 dans la fenêtre : la case combine le niveau et le contexte
	« obligatoires seulement »."
	| tous obligatoires |
	app selectLevel: #expert.
	tous := app formPresenter fieldCount.
	app requiredOnlyCheckBox state: true.
	obligatoires := (AXPLFramework for: client) visibleFieldsIn: app currentContext.
	self assert: (obligatoires allSatisfy: [ :d | d isRequired ]).
	self assert: app formPresenter fieldCount equals: obligatoires size.
	self assert: obligatoires size < tous.
	self assert: (app currentContext isKindOf: AXPLCompositeContext).
	app requiredOnlyCheckBox state: false.
	self assert: app formPresenter fieldCount equals: tous.
]

{ #category : 'tests - contextes' }
AXPLFormAppTest >> testLExplicationDesChampsMasquesDonneLaRaisonDuContexte [
	| hidden text |
	app selectLevel: #expert.
	app requiredOnlyCheckBox state: true.
	hidden := (AXPLFramework for: client) hiddenFieldsIn: app currentContext.
	text := app hiddenFieldsExplanationText: hidden.
	self assert: (text includesSubstring: 'Niveau Expert + Champs obligatoires seulement').
	self assert: (text includesSubstring: 'Sexe — champ facultatif').
]

{ #category : 'tests - contextes' }
AXPLFormAppTest >> testAnnulerDecocheObligatoiresSeulement [
	app selectLevel: #base.
	app requiredOnlyCheckBox state: true.
	app resetInterface.
	self deny: app requiredOnlyCheckBox state.
]

{ #category : 'tests - design' }
AXPLFormAppTest >> testLeNiveauSeChoisitParTroisBoutons [
	"Simple / Base / Expert : trois boutons, un seul enfoncé."
	self assert: app levelButtons keys asArray equals: AXPLFormBuilder levels asArray.
	self deny: (app levelButtons anySatisfy: [ :each | each state ]).
	(app levelButtons at: #base) click.
	self assert: app selectedLevel equals: #base.
	self
		assert: (app levelButtons keys select: [ :each | (app levelButtons at: each) state ]) asArray
		equals: #( #base ).
	app selectLevel: #expert.
	self assert: (app levelButtons at: #expert) state.
	self deny: (app levelButtons at: #base) state.
	"Relâcher le niveau courant ne change pas de niveau (le bouton est
	ré-enfoncé par l'interface, de façon différée)."
	(app levelButtons at: #expert) click.
	self assert: app selectedLevel equals: #expert.
	self assert: app displayedFieldCount equals: (app framework visibleFieldsAt: #expert) size.
	app syncLevelButtons.
	self assert: (app levelButtons at: #expert) state.
]

{ #category : 'tests - design' }
AXPLFormAppTest >> testLeFormulaireEstRangeParSections [
	app selectLevel: #expert.
	self
		assert: app formPresenter sectionTitles asArray
		equals: #( 'Identité' 'État clinique & urgence' 'Suivi hospitalier' 'Administratif & contact' ).
	app selectLevel: #simple.
	self assert: ((app formPresenter sections detect: [ :each | each title = 'Suivi hospitalier' ])
		hiddenNotes anySatisfy: [ :each | each includesSubstring: 'visible à partir du niveau Base' ]).
]

{ #category : 'tests - design' }
AXPLFormAppTest >> testLePanneauMontreLeChampSelectionne [
	"② Le panneau de droite : le champ, son explication aux trois
	niveaux, ses commandes (objectif 3)."
	| allergies inspector |
	app selectLevel: #expert.
	self assert: app inspector field label equals: 'Nom'.
	allergies := app psiEngine readDescription: 'Allergies'.
	app formPresenter notifyFieldSelected: allergies.
	inspector := app inspector.
	self assert: inspector field identicalTo: allergies.
	self assert: inspector titleLabel label equals: 'Allergies'.
	self
		assert: (inspector explanationRows collect: [ :each | each value text asString ]) asArray
		equals: (AXPLFormBuilder levels collect: [ :each | allergies commentFor: each ]) asArray.
	self assert: (inspector explanationRows last key label includesSubstring: 'votre niveau').
	self
		assert: (inspector commandButtons collect: [ :each | each label asString ]) asArray
		equals: ((AXPLFieldCommand commandsFor: allergies) collect: [ :each | each name ]) asArray.
	self assert: (inspector commandButtons allSatisfy: [ :each | each isEnabled ]).
	self assert: (inspector badgesText includesSubstring: 'Facultatif').
	self assert: (inspector badgesText includesSubstring: 'Expert').
]

{ #category : 'tests - design' }
AXPLFormAppTest >> testLesCommandesPsiDuPanneauSontGriseesHorsExpert [
	| boutons |
	app selectLevel: #simple.
	boutons := app inspector commandButtons.
	self assert: boutons first isEnabled.
	self deny: (boutons allButFirst anySatisfy: [ :each | each isEnabled ]).
	self deny: app inspector undoButton isEnabled.
]

{ #category : 'tests - design' }
AXPLFormAppTest >> testLeChampSelectionneResteSIlEstEncoreAffiche [
	app selectLevel: #expert.
	app selectField: (app psiEngine readDescription: 'Âge').
	app selectLevel: #base.
	self assert: app inspector field label equals: 'Âge'.
	app selectField: (app psiEngine readDescription: 'Téléphone').
	app selectLevel: #simple.
	self assert: app inspector field label equals: 'Nom'.
]

{ #category : 'tests - design' }
AXPLFormAppTest >> testLHistoriquePsiDuPanneau [
	app selectLevel: #expert.
	self assert: (app inspector historyLabel label includesSubstring: 'Aucune').
	app psiEngine createField: 'Note interne' type: SRStringDescription level: #simple.
	app updateInterface.
	self assert: (app inspector historyLabel label includesSubstring: 'Note interne').
	self assert: app inspector undoButton isEnabled.
]

{ #category : 'tests - design' }
AXPLFormAppTest >> testLaBarreDEtatDitLeContexte [
	app selectLevel: #expert.
	app requiredOnlyCheckBox state: true.
	self assert: (app contextLabel label includesSubstring: 'Niveau Expert + Champs obligatoires seulement').
	self assert: (app contextLabel label includesSubstring: '3 champ(s) affiché(s)').
]
