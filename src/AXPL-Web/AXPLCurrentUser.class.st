"
M10 — l'utilisateur de la requête en cours, posé par AXPLWebServer >>
guarded:do: le temps de la traiter (Zinc sert chaque requête dans son
propre processus). nil hors d'une requête authentifiée : tests unitaires,
fenêtre Pharo, serveur sans authentification — tout est alors visible.
"
Class {
	#name : 'AXPLCurrentUser',
	#superclass : 'DynamicVariable',
	#category : 'AXPL-Web',
	#package : 'AXPL-Web'
}
