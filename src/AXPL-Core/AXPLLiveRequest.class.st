"
Le canal en direct (AXPLLive) pendant une requête web : posé par
AXPLWebServer >> guarded:do: le temps de la traiter. Une modification
faite pendant la requête (moteur Ψ…) n'est alors pas publiée tout de
suite : c'est le serveur qui la publie une fois, à la fin, avec son
auteur et l'onglet d'où elle vient. nil hors d'une requête (Playground,
tests) : la modification est publiée aussitôt.
"
Class {
	#name : 'AXPLLiveRequest',
	#superclass : 'DynamicVariable',
	#category : 'AXPL-Core',
	#package : 'AXPL-Core'
}
