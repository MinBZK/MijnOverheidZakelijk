# 35. ReferentieId van de dienstverlener als extern id van een notificatie

Datum: 2026-12-16

## Status

Proposed

## Gerelateerde ADRs

* [ADR 0024 Georkestreerde state machine met eventlog](0024-georkestreerde-state-machine-met-eventlog.md): de aanname, de 202-response en de eventfeed waar de referentieId in komt.

## Context

Bij een aanname maakte het NMC zelf het id van een notificatie aan, en de dienstverlener zag dat id pas in de 202. Gaat dat antwoord verloren door een timeout of een netwerkstoring, dan kent de dienstverlener het id niet. Een retry maakte dan een tweede notificatie en een tweede verzendtaak aan, en de ontvanger kreeg het bericht twee keer. Een verstuurde e-mail is niet terug te draaien. Herhaalde aflevering door een client-retry staat als hoogste risico in de risicotabel van de MOZa-brede teststrategie.

Daarnaast moest de dienstverlener het id van het NMC opslaan om de status te volgen, terwijl hij zelf al een referentie voor de notificatie heeft.

Een eerder voorstel was een `Idempotency-Key`-header met een eigen bewaartermijn (MinBZK/MijnOverheidZakelijk#1174). Een verplichte referentie van de dienstverlener, die ook het externe id is, lost beide problemen op zonder aparte header.

## Decision

1. Elke aanvraag op `/centraal/notificaties` en `/decentraal/notificaties` draagt een verplicht veld `referentieId`, een UUID die de dienstverlener per notificatie aanmaakt. Ontbreekt het veld of is het geen UUID van 36 tekens, dan antwoordt het NMC met 400.
2. De `referentieId` is het id van de notificatie naar buiten: in de 202-response, als `subject` van het CloudEvent in de eventfeed en op de webhook, en straks in de statusopvraag. Het eigen id van het NMC blijft de primary key, maar alleen intern.
3. Een `referentieId` is uniek per dienstverlener, afgedwongen met een unieke index op `(dv_id, referentie_id)` in dezelfde transactie als de notificatie en de verzendtaak. Een aanvraag met een referentieId die de dienstverlener al gebruikt, krijgt 409, ongeacht de inhoud. Er komt dan geen notificatie, verzendtaak of e-mail, en de aanvraag telt niet mee voor het quotum. Een retry na een timeout krijgt dus 409. Daaraan ziet de dienstverlener dat de eerste aanvraag is aangekomen.
4. **Bewaartermijn.** Een `referentieId` is bezet zolang de notificatie in de database van het NMC staat. De onderhoudstaak verwijdert een notificatie na `nmc.afleverbewijs.bewaartermijn` (standaard 365 dagen na de eindstatus). De wistaak telt hier niet mee: die wist alleen de sleutel van de versleutelde ontvangergegevens en laat de rij staan. Het NMC houdt geen apart register van gebruikte referenties bij.
5. **Hergebruik na het opruimen.** Is de notificatie verwijderd, dan weigert het NMC dezelfde `referentieId` niet meer. Hergebruik is niet de bedoeling: de dienstverlener maakt per notificatie een nieuwe UUID aan en stuurt alleen bij een retry dezelfde mee.

## Consequences

* Het verplichte veld en het andere id in de response en het CloudEvent breken het contract (0.3.0 naar 0.4.0). De invoering moet worden afgestemd met de dienstverleners die het NMC aanroepen.
* Twee gelijktijdige aanvragen met dezelfde `referentieId` geven precies één 202 en één 409: de unieke index beslist, en het NMC vertaalt de botsing naar 409 in plaats van 500.
* Een retry is alleen veilig binnen de bewaartermijn. Daarna ziet het NMC een herhaalde aanvraag als nieuw. Bij de huidige termijn van een jaar speelt dat in de praktijk niet.
* Events kunnen langer bestaan dan hun notificatie: eventpartities worden opgeruimd per bereik van transactie-ids. Gebruikt een dienstverlener een referentie na het opruimen opnieuw, dan kan de feed voor dezelfde `subject` twee reeksen events bevatten. Dat is een reden om hergebruik af te raden (punt 5).
* De beschrijving van `referentieId` in de OpenAPI-specificatie van het NMC noemt de bewaartermijn en vraagt per notificatie een nieuwe UUID.

## Verwijzingen

* [MinBZK/MijnOverheidZakelijk#905](https://github.com/MinBZK/MijnOverheidZakelijk/issues/905): verplichte referentieId van de dienstverlener in plaats van een eigen id
* [MinBZK/MijnOverheidZakelijk#1174](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1174): het eerdere Idempotency-Key-voorstel, dat hiermee vervalt
* [MinBZK/moza-notificatiemanagementcomponent#160](https://github.com/MinBZK/moza-notificatiemanagementcomponent/pull/160): de implementatie in het NMC
* [Keuze voor een verplicht veld](https://docs.rijksapp.nl/docs/f4f9c425-4125-4fbe-9069-b72e4fe3d4fb/)
