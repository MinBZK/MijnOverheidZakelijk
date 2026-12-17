# 35. ReferentieId van de dienstverlener als extern id van een notificatie

Datum: 2026-12-16

## Status

Proposed

## Gerelateerde ADRs

* [ADR 0024 Georkestreerde state machine met eventlog](0024-georkestreerde-state-machine-met-eventlog.md): de aanname, de 202-response en de eventfeed waar de referentieId in komt. Deze ADR wijzigt ADR 0024 op vier punten (zie "Wijziging van ADR 0024" onder Decision).
* [ADR 0020 Standaard afleverstatus-terugkoppeling](0020-standaard-afleverstatus-terugkoppeling.md): `subject` is weer de referentie van de dienstverlener, zoals ADR 0020 bedoelde.

## Context

Bij een aanname maakte het NMC zelf het id van een notificatie aan, en de dienstverlener zag dat id pas in de 202. Gaat dat antwoord verloren door een timeout of een netwerkstoring, dan kent de dienstverlener het id niet. Een retry maakte dan een tweede notificatie en een tweede verzendtaak aan, en de ontvanger kreeg het bericht twee keer. Een verstuurde e-mail is niet terug te draaien. Herhaalde aflevering door een client-retry staat als hoogste risico in de risicotabel van de MOZa-brede teststrategie.

Daarnaast moest de dienstverlener het id van het NMC opslaan om de status te volgen, terwijl hij zelf al een referentie voor de notificatie heeft.

De optionele `dvRef` loste dit maar deels op. Een herhaalde aanvraag met dezelfde `dvRef` en dezelfde inhoud gaf een 202 met het id van de eerste notificatie, maar een dienstverlener die het veld wegliet, hield het risico op een dubbele notificatie. Ook met een `dvRef` bleef het id van het NMC het id naar buiten.

Een eerder voorstel was een `Idempotency-Key`-header met een eigen bewaartermijn (MinBZK/MijnOverheidZakelijk#1174). Een verplichte referentie van de dienstverlener, die ook het externe id is, lost beide problemen op zonder aparte header.

## Decision

1. Elke aanvraag op `/centraal/notificaties` en `/decentraal/notificaties` draagt een verplicht veld `referentieId`, een UUID die de dienstverlener per notificatie aanmaakt. Ontbreekt het veld of is het geen UUID van 36 tekens, dan antwoordt het NMC met 400.
2. De `referentieId` is het id van de notificatie naar buiten: in de 202-response, als `subject` van het CloudEvent in de eventfeed en op de webhook, en in de statusopvraag. Het eigen id van het NMC blijft de primary key, maar alleen intern.
3. Een `referentieId` is uniek per dienstverlener, afgedwongen met een unieke index op `(dv_id, referentie_id)` in dezelfde transactie als de notificatie en de verzendtaak. Een aanvraag met een referentieId die de dienstverlener al gebruikt, krijgt 409, ongeacht de inhoud. Er komt dan geen notificatie, verzendtaak of e-mail, en de aanvraag telt niet mee voor het quotum. Een retry na een timeout krijgt dus 409. Daaraan ziet de dienstverlener dat de eerste aanvraag is aangenomen. De controle gaat vóór die op het quotum, zodat een retry ook bij een bereikt quotum 409 krijgt en geen 429.
4. **Bewaartermijn.** Een `referentieId` is bezet zolang de notificatie in de database van het NMC staat. De onderhoudstaak verwijdert een notificatie na `nmc.afleverbewijs.bewaartermijn` (standaard 365 dagen na de eindstatus). De wistaak telt hier niet mee: die wist alleen de sleutel van de versleutelde ontvangergegevens en laat de rij staan. Het NMC houdt geen apart register van gebruikte referenties bij.
5. **Hergebruik na het opruimen.** Is de notificatie verwijderd, dan weigert het NMC dezelfde `referentieId` niet meer. Hergebruik is niet de bedoeling: de dienstverlener maakt per notificatie een nieuwe UUID aan en stuurt alleen bij een retry dezelfde mee.
6. **`dvRef` vervalt.** De `referentieId` vervangt de optionele `dvRef`, met de bijbehorende HMAC en inhoudshash.

### Wijziging van ADR 0024

* `subject` in de CloudEvents is de `referentieId` in plaats van de notificatie-id. Het event draagt daarvoor een kopie van de `referentieId`, omdat een event langer kan bestaan dan zijn notificatie.
* De 202-response en de statusopvraag gebruiken de `referentieId` in plaats van de notificatie-id.
* De aanname herkent een herhaalde aanvraag. Volgens ADR 0024 was een herhaald verzoek een nieuwe notificatie.
* Het NMC bewaart een door de dienstverlener gekozen waarde, leesbaar op de notificatie en op het event. ADR 0024 sloot dat uit. Het risico is dat een dienstverlener persoonsgegevens in zijn referentie zet. De verplichte UUID-vorm beperkt dat: een BSN, KVK-nummer of dossiernummer past er niet als zodanig in. De dienstverlener kan de referentie wel tot een persoon herleiden, net als voorheen de notificatie-id. Zij blijft dus een pseudoniem persoonsgegeven. De dienstverlener leidt de UUID niet af van persoonsgegevens.

### Waarom 409 en niet opnieuw de 202

Het Idempotency-Key-voorstel en `dvRef` gaven bij een herhaling opnieuw de 202. Met een 409 ziet de dienstverlener het verschil tussen een nieuwe en een al bekende aanvraag. De dienstverlener heeft het eerste antwoord ook niet nodig om de status te volgen, omdat hij de referentie zelf al kent. Het NMC hoeft de inhoud niet te vergelijken en bewaart er geen hash van.

Het nadeel is dat het NMC een retry niet onderscheidt van een referentie die per ongeluk voor een ander bericht is gebruikt. Zie Consequences.

## Consequences

* Het verplichte veld, het andere id in de response en het CloudEvent, en het vervallen van `dvRef` breken het contract. De invoering moet worden afgestemd met de dienstverleners die het NMC aanroepen.
* Twee gelijktijdige aanvragen met dezelfde `referentieId` geven precies één 202 en één 409: de unieke index beslist, en het NMC vertaalt de botsing naar 409 in plaats van 500.
* Gebruikt een dienstverlener per ongeluk een bestaande `referentieId` voor een ander bericht, dan krijgt hij 409 en wordt dat bericht niet verstuurd. Behandelt hij elke 409 als een geslaagde retry, dan merkt hij dat niet. Dit risico is aanvaard: de dienstverlener maakt per notificatie een nieuwe UUID aan en behandelt 409 alleen als geslaagd wanneer hij zelf een retry deed.
* Een retry is alleen veilig binnen de bewaartermijn. Daarna ziet het NMC een herhaalde aanvraag als nieuw. Met de standaard van 365 dagen speelt dat in de praktijk niet. De termijn is per omgeving instelbaar, met `nmc.wissen.termijn` (standaard 7 dagen) als ondergrens, en de wettelijke termijn is nog niet vastgesteld. Wie de termijn verkort, verkort ook de periode waarin een retry veilig is.
* Events kunnen langer bestaan dan hun notificatie: eventpartities worden opgeruimd per bereik van transactie-ids. Gebruikt een dienstverlener een referentie na het opruimen opnieuw, dan kan de feed voor hetzelfde `subject` twee reeksen events bevatten. De `sequence` van de tweede reeks begint opnieuw, terwijl een dienstverlener volgens ADR 0024 een lager volgnummer na een hoger negeert. Hij kan de statussen van de nieuwe notificatie dus missen. Dat is een reden om hergebruik af te raden (punt 5).
* De beschrijving van `referentieId` in de OpenAPI-specificatie van het NMC noemt de bewaartermijn en vraagt per notificatie een nieuwe UUID.

## Verwijzingen

* [MinBZK/MijnOverheidZakelijk#905](https://github.com/MinBZK/MijnOverheidZakelijk/issues/905): verplichte referentieId van de dienstverlener in plaats van een eigen id
* [MinBZK/MijnOverheidZakelijk#1174](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1174): het eerdere Idempotency-Key-voorstel, dat hiermee vervalt
* [MinBZK/moza-notificatiemanagementcomponent#160](https://github.com/MinBZK/moza-notificatiemanagementcomponent/pull/160): de implementatie in het NMC
* [Keuze voor een verplicht veld](https://docs.rijksapp.nl/docs/f4f9c425-4125-4fbe-9069-b72e4fe3d4fb/)
