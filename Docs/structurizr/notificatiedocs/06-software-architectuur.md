## Software architectuur

### Aanleiding

Een Rijksbrede voorziening voor het notificeren is nodig om te kunnen voldoen aan de [Wet Modernisering Elektronisch Bestuurlijk Verkeer (MEBV)](https://www.digitaleoverheid.nl/overzicht-van-alle-onderwerpen/wetgeving/wet-modernisering-elektronisch-bestuurlijk-verkeer/), waarbij contactherstel een vereiste is. De dienst werkt dit uit in twee regie-modellen: gecentraliseerd en gedecentraliseerd.

### Regie-model: centraal en decentraal

De Notificatiedienst kent twee modellen voor wie de regie over een verzending voert:

- **Decentrale regie:** de dienstverlener houdt de regie. De Vakapplicatie roept de Output Management Component (OMC) aan; de OMC beschikt zelf al over de contactgegevens en initieert daarmee de notificatie bij het Notificatie Management Component (NMC). Het NMC haalt deze gegevens in dit model niet op.
- **Centrale regie:** de dienstverlener geeft de regie uit handen. Met de juiste juridische grondslag stuurt de organisatie op basis van een identificerend nummer (KvK, RSIN of BSN) en een templateverwijzing een verzoek naar het NMC. Het NMC haalt zelf de voorkeur op bij de Profielservice.

![Notificatiedienst Context](embed:NotificatieServiceContext)

De Notificatiedienst bestaat uit het NMC en NotifyNL en verhoudt zich tot de Profielservice en de dienstverleners. MOZa bouwt het NMC en het Notificatieregister; NotifyNL is een bestaande dienst die het NMC aanroept.

![Notificatiedienst Container](embed:NotificatieServiceContainer)

### Componenten van het NMC

![NMC Componenten](embed:NMCComponents)

Het NMC voert de notificatielevenscyclus uit als een georkestreerde state machine in PostgreSQL met een transactioneel eventlog ([ADR 0024](https://docs.mijnoverheidzakelijk.nl/main/decisions/24/)). Er is geen message broker en geen workflow-engine; timers zijn `due`-tijdstippen op taken en "event" betekent een rij in het eventlog, gelezen onder een visibiliteitswatermerk. Bij componenten die nog niet gebouwd zijn, staat dat in de beschrijving in het diagram.

Koppelvlakken naar de dienstverlener:

- de **Toegangscontrole** toetst bij elke aanroep het FSC-toegangstoken in de header `Fsc-Authorization` tegen de publieke sleutels van de FSC Manager en zoekt de dienstverlener op bij het OIN uit het token. Een ongeldig token geeft 401, een OIN dat niet in het register staat 403. Alles wat de aanroeper daarna doet, blijft binnen die dienstverlener;
- de **Centrale-notificatie-controller** (`POST /api/nmc/v1/centraal/notificaties`) neemt verzoeken aan op basis van een identificerend nummer. De aanname is synchroon en antwoordt met 202 nadat notificatie, eerste taak en eerste event in één transactie zijn opgeslagen. Het dagquotum van de dienstverlener wordt hier afgedwongen (429). Geeft de dienstverlener een eigen referentie mee (`dvRef`), dan levert dezelfde aanvraag met dezelfde inhoud de eerder aangemaakte notificatie op;
- de **Decentrale-notificatie-controller** (`POST /api/nmc/v1/decentraal/notificaties`) doet hetzelfde voor verzoeken met een e-mailadres;
- de **Notificatiestatus-feed** (`GET /api/nmc/v1/notificaties/events`) biedt de statusovergangen per dienstverlener als CloudEvents, te lezen met een cursor. De dienstverlener verwerkt per notificatie op volgnummer en bevestigt tot waar hij gelezen heeft (`PUT /api/nmc/v1/notificaties/events/bevestiging`). Een cursor die buiten het eventlog valt, geeft 410; de dienstverlener leest dan opnieuw zonder cursor;
- het **Dienstverlenerregister** koppelt het OIN aan de dienstverlener en houdt per dienstverlener het quotum, de webhook met zijn instellingen en de maximale cursorleeftijd bij;
- de **Notificatiestatus-controller** (nog te bouwen) biedt de status van één notificatie opvragen, zoeken op `dvRef` en annuleren;
- **Contactherstel** (nog te bouwen) staat verderop in dit hoofdstuk.

Inkomende events:

- de **Afleverstatus-callback** (`POST /api/nmc/v1/notifynl-callback`) ontvangt de delivery receipts van NotifyNL, controleert het bearer-token, slaat de receipt zonder het e-mailadres op als taak en antwoordt daarna pas met 204. De `reference` is het id van de poging; een receipt die bij geen poging hoort, wordt geteld en niet opgeslagen.

Levenscyclus:

- het **Statusbeheer** is de enige schrijver van de notificatiestatus: het vergrendelt de notificatierij, toetst de overgang aan de toegestane overgangen, verhoogt de versie en schrijft het event. Een databasetrigger weigert een statuswijziging zonder bijbehorend event; welke overgang is toegestaan, toetst alleen de applicatie;
- de **Verzendverwerker** bestaat uit stateless workers die taken claimen met `SKIP LOCKED`, verdeeld over de dienstverleners met openstaand werk en, voor aanroepen van NotifyNL, binnen het verzendbudget per minuut. Een claim heeft een lease: valt een worker uit, dan neemt een andere de taak na afloop daarvan over;
- de **Afleverstatus-navraag** vraagt bij NotifyNL de status op van een poging waarvan de uitkomst uitblijft: na 1, 6 en 24 uur en daarna dagelijks, tot de bewaartermijn van NotifyNL. Een 404 of het verstrijken van die termijn leidt tot `bezorgstatus-onbekend`;
- de **Notificatiestatus-webhook** levert de events van een dienstverlener met een webhook gebundeld af, vanaf een eigen leverpositie in hetzelfde eventlog. Een 2xx op de webhook is geen bevestiging; die schrijft de dienstverlener zelf via de feed. Na herhaald falen pauzeert de webhook met een oplopende wachttijd; de feed blijft beschikbaar. De publieke sleutel voor de controle van de JWT staat op `GET /api/nmc/v1/.well-known/jwks.json`.

Adapters:

- de **Profielservice-adapter** haalt bij centrale regie het e-mailadres op binnen de verzendtaak; het NMC slaat dat adres niet op. Een e-mailadres ongeldig melden is nog te bouwen;
- de **Verzendadapter** verstuurt via NotifyNL met een template-id en de personalisation, met de poging als `reference`, zoekt na een herclaim eerst op `reference` en vraagt de status van een verzending op;
- het **Sleutelbeheer** versleutelt ontvanger en personalisation met een sleutel per notificatie, gewrapt met een KEK. Het wissen van die sleutel maakt de gegevens onleesbaar.

De Verzendverwerker kent deze taaksoorten:

| Taaksoort | Werk | Stand |
|---|---|---|
| verzenden | e-mailadres ophalen (centrale regie), versturen en herverzenden | gebouwd |
| receipt verwerken | delivery receipt verwerken tot een overgang | gebouwd |
| reconciliëren | Afleverstatus-navraag bij NotifyNL | gebouwd |
| bezorging vaststellen | `bezorgd` na de vaststellingstermijn afsluiten als `definitief-bezorgd` | gebouwd |
| terugkoppelen | events leveren op de webhook | gebouwd |
| wissen | de sleutel per notificatie wissen | gebouwd |
| controle | ontbrekende taken opnieuw plannen, terugkoppeltaken inplannen | gebouwd |
| onderhoud | partities van het eventlog, herwrappen van sleutels, opruimen van rijen | gebouwd |
| ongeldig melden | een onbereikbaar e-mailadres melden bij de Profielservice | nog te bouwen |

Een uitgeputte verzendtaak leidt tot `technisch-mislukt`. De periodieke taken (terugkoppelen, controle en onderhoud) worden na een fout opnieuw gepland; elke andere uitgeputte taak krijgt de status mislukt en wacht op beheer.

De verzending van één notificatie bij centrale regie, met een geslaagde aflevering:

![NMC Verzending](embed:NMCVerzending)

De **notificatiedatabase** (elders het Notificatieregister) is de bron van waarheid voor notificaties, taken, het eventlog en het Dienstverlenerregister. Het eventlog bevat geen contactgegevens, identificerende nummers of referentie van de dienstverlener; het is pseudoniem, herleidbaar door de dienstverlener, en wordt als persoonsgegeven behandeld. Hoofdstuk 8 beschrijft de tabellen en de bewaartermijnen, hoofdstuk 7 de klassen.

De aanname en elke opgevraagde pagina van de feed leveren een registratie op in het Logboek Dataverwerkingen (LDV), als dat per omgeving is ingeschakeld. Het LDV staat in het model als extern systeem.

### Stand van de implementatie

Nog te bouwen zijn:

- contactherstel;
- de status van één notificatie opvragen, zoeken op `dvRef` en annuleren. De status `geannuleerd` bestaat, maar geen enkel koppelvlak zet hem;
- een e-mailadres ongeldig melden bij de Profielservice;
- toegestane berichttypen per dienstverlener: elke aangesloten dienstverlener kan elk berichttype gebruiken;
- LDV-registraties vanuit de taken, zoals het ophalen van het e-mailadres, het verzenden en het leveren op de webhook;
- de KEK en de pepper uit een sleutelvoorziening: het NMC leest ze uit omgevingsvariabelen;
- een koppelvlak voor beheer van het Dienstverlenerregister: een dienstverlener aansluiten gebeurt in de database.

### Verzenden via NotifyNL

NotifyNL is template-gebaseerd: het NMC verstuurt geen kale tekst, maar verwijst naar een vooraf geregistreerde template en levert de waarden voor de personalisation aan. De dienstverlener geeft een berichttype op; het NMC heeft per berichttype een vast template. De templates en het samenstellen van het bericht zitten in NotifyNL; dat modelleren we niet zelf. Authenticatie verloopt per verzoek met een ondertekende bearer-JWT.

NotifyNL bevestigt bij verzending alleen de acceptatie. De uiteindelijke afleverstatus volgt asynchroon: NotifyNL stuurt bij elke statuswijziging een delivery receipt naar de Afleverstatus-callback, die een eigen contract heeft naast de publieke Notificatie-API. Elke overgang die daaruit volgt, komt als event in het eventlog. De dienstverlener leest de events als CloudEvents (NL GOV profiel, pas-toe-of-leg-uit) via de Notificatiestatus-feed. Een dienstverlener met een webhook ontvangt dezelfde events als push, beveiligd met een ondertekende bearer-JWT; dat is optioneel, omdat niet elke afnemer een inkomend endpoint kan bieden.

Een receipt `delivered` is niet definitief: tot zeven dagen erna kan NotifyNL nog een faalreceipt sturen. De notificatie staat daarom eerst op `bezorgd` en wordt na de vaststellingstermijn uit de MEBV `definitief-bezorgd`. Een faalreceipt over een tijdelijke of permanente fout binnen die termijn haalt de notificatie weer uit `bezorgd`; een latere wordt alleen op de poging vastgelegd.

Bij een tijdelijke of technische afleverfout, zoals een volle mailbox, biedt het NMC de notificatie zelf opnieuw aan, standaard eenmaal en na een uur. De wachttijd, het aantal herverzendingen en de geldigheid van de notificatie (standaard zeven dagen) zijn per berichttype in te stellen. Na het verstrijken van de geldigheid start het NMC geen verzending meer en eindigt de notificatie als `verlopen`. Is NotifyNL of de Profielservice niet bereikbaar, dan wacht de verzendtaak zonder dat dit als poging telt.

Het besluit of een mislukte notificatie tot een nieuw bericht moet leiden, blijft businesslogica van de dienstverlener.

### Contactherstel

Contactherstel is kernfunctionaliteit van de Notificatiedienst: bij centrale regie herstelt de dienst het contact wanneer een notificatie niet te bezorgen is. Het NMC heeft die functionaliteit nog niet. Er is een concept-contract voor het starten, opvragen en afronden of intrekken van contactherstel (`/api/nmc/v1/contactherstellen`); elke operatie antwoordt met 501.

Bij een `permanent-failure` koppelt het NMC nu `niet-bezorgbaar` met reden `onbereikbaar` terug; de opvolging ligt zolang bij de dienstverlener.

### De scenario's

![Dienstverlener Container](embed:DVContainer)

De twee regie-modellen vertalen zich naar twee scenario's. Zie ook hoofdstuk 2.

#### Gedecentraliseerde regie

De Vakapplicatie initieert via de OMC een notificatie en levert de contactgegevens zelf aan; het NMC verstuurt deze. De afleverstatus wordt wel asynchroon teruggekoppeld, zodat de dienstverlener weet of de aflevering is geslaagd. Er is geen contactherstel door de dienst: bij een mislukte aflevering ligt de opvolging bij de dienstverlener.

#### Gecentraliseerde regie

De organisatie geeft de regie uit handen en stuurt op basis van een identificerend nummer (KvK, RSIN of BSN) en een templateverwijzing een verzoek naar het NMC, dat zelf de voorkeur ophaalt bij de Profielservice en verstuurt. Bij een mislukte aflevering hoort contactherstel door de dienst; zolang dat niet gebouwd is, koppelt het NMC de uitkomst terug en ligt de opvolging bij de dienstverlener.
