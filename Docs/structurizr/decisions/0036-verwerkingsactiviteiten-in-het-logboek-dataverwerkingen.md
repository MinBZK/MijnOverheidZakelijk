# 36. Verwerkingsactiviteiten in het Logboek Dataverwerkingen

Datum: 2026-12-21

## Status

Proposed

## Gerelateerde ADRs

* [ADR 0007 Logboek dataverwerking](0007-logboek-dataverwer.md) en [ADR 0010 Logboek dataverwerking implementeren](0010-ldv-implementatie.md): MOZa legt verwerkingen vast volgens de standaard Logboek Dataverwerkingen, met de eigen LDV-wrapper.
* [ADR 0025 Productiegereedheid van MOZa-backendsystemen](0025-productiegereedheid-backendsystemen.md): het verwerkingsregister volgens AVG artikel 30 ligt op het niveau van de dienst.
* [ADR 0028 PostgreSQL als opslag voor het Logboek Dataverwerkingen](0028-ldv-opslag-in-postgresql.md): waar de logregels van het NMC staan.

## Context

Elke logregel in het Logboek Dataverwerkingen draagt het veld `dpl.core.processing_activity_id`. De standaard Logboek Dataverwerkingen 1.0.0 zegt daarover:

* Het veld is van het type URI en is een "verwijzing naar een Register met meer informatie over de Verwerkingsactiviteit" (§3.2.2.9).
* Bij persoonsgegevens moet de applicatie verwijzen naar de juiste verwerkingsactiviteit in het Register van Verwerkingsactiviteiten (§3.3.1.1).
* Een Register hoeft niet digitaal te bestaan. Het kan een applicatie of een document zijn, zolang vanuit een logregel de relatie met het Register te leggen is (§2.1, §2.2.3). De standaard specificeert nog geen API waarmee een Register wordt ontsloten.
* Het Register slaat elke relevante wijziging van een verwerkingsactiviteit op als een nieuwe versie met tijdstip, zodat de URI samen met het tijdstip van de logregel naar één versie verwijst (§3.4.1).

De standaard legt niet vast hoe verwerkingsactiviteiten zich verhouden tot operaties. Een verwerkingsactiviteit is een activiteit die de organisatie onderkent en waarbinnen dataverwerkingen plaatsvinden. De operatie zelf staat in het veld `name` van de logregel.

De Profielservice en het Notificatie Management Component (NMC) vullen het veld met een `processingActivityId` in de LDV-wrapper. De waarden zijn nu tijdelijk: URL's onder `https://mijnoverheidzakelijk.nl/verwerkingsactiviteiten/` die niets opleveren. De Profielservice gebruikt per operatie een eigen nummer zonder betekenis (`PS-028`, `PS-142`, `PS-824`), het NMC gebruikt voor alle operaties `TODO-NMC`. Een logregel is daardoor niet te herleiden naar een beschreven verwerkingsactiviteit.

Het berichtenmagazijn en de berichtenuitvraag van het Federatief Berichtenstelsel (FBS) gebruiken een URN, bijvoorbeeld `urn:nl:moz:fbs:verwerkingsactiviteit:berichtenmagazijn:ophalen`. Een URN is een geldige absolute URI.

Voor de Profielservice en het NMC is nog geen verwerkingsregister volgens AVG artikel 30 gepubliceerd waar de logregels naar kunnen verwijzen.

## Decision

1. **Deze ADR is het Register voor de Profielservice en het NMC.** De tabellen hieronder beschrijven de verwerkingsactiviteiten waar de logregels naar verwijzen.
2. **Een verwerkingsactiviteit beschrijft een doel.** Operaties die hetzelfde doel dienen, loggen onder dezelfde verwerkingsactiviteit. Het veld `name` onderscheidt de operaties.
3. **De waarde van `dpl.core.processing_activity_id` is een URN van de vorm `urn:nl:moz:<systeem>:verwerkingsactiviteit:<activiteit>`.** Het systeem is `profielservice` of `nmc`. De activiteit is een korte naam in kleine letters, met koppeltekens tussen de woorden. Het berichtenmagazijn en de berichtenuitvraag gebruiken dezelfde opbouw onder `urn:nl:moz:fbs`.
4. **De URN is een vaste identificatie en geen adres.** De relatie tussen een logregel en het Register loopt via de tabellen in deze ADR.
5. **Een URN verandert niet van betekenis en wordt niet hergebruikt.** Verandert het doel van een verwerkingsactiviteit, dan krijgt zij een nieuwe URN en blijft de oude in de tabel staan als vervallen. Een aanvulling op de omschrijving of op de lijst met operaties is een wijziging van deze ADR. De Git-historie van dit bestand legt elke wijziging met tijdstip vast en is daarmee de versiehistorie van het Register.
6. **Elke operatie die een logregel schrijft, staat in de tabel.** Een nieuwe operatie komt bij een bestaande verwerkingsactiviteit of krijgt een nieuwe.

### Profielservice

De URN's beginnen met `urn:nl:moz:profielservice:verwerkingsactiviteit:`.

| Activiteit | Verwerkingsactiviteit | Omschrijving | Operaties (`name`) |
|---|---|---|---|
| `profiel-raadplegen` | Raadplegen van het profiel van een partij | Het opvragen van de contactgegevens en communicatievoorkeuren van een persoon of organisatie, door de betrokkene zelf in het portaal of door een dienst die de betrokkene wil bereiken. | `getPartij`, `getPartijBulk` |
| `contactgegevens-beheren` | Beheren van contactgegevens | Het toevoegen, wijzigen en verwijderen van een e-mailadres of ander contactgegeven van een partij. | `addContactgegeven`, `updateContactgegeven`, `verwijderContactgegeven` |
| `voorkeuren-beheren` | Beheren van communicatievoorkeuren | Het toevoegen, wijzigen en verwijderen van de voorkeur waarmee een partij aangeeft hoe zij bereikt wil worden. | `addVoorkeur`, `updateVoorkeur`, `verwijderVoorkeur` |
| `emailadres-verifieren` | Verifiëren van een e-mailadres | Het versturen van een verificatiecode naar een e-mailadres en het controleren van de ingevoerde code, om vast te stellen dat de partij het adres zelf beheert. | `vraagEmailVerificatieCodeAan`, `verifieerEmail` |
| `gegevens-verwijderen` | Verwijderen van gegevens na de bewaartermijn | Het verwijderen van contactgegevens en voorkeuren die langer dan de bewaartermijn niet zijn gebruikt, en van een partij waarvan geen contactgegevens of voorkeuren meer over zijn. | `verwijderContactgegevenRetentie`, `verwijderVoorkeurRetentie`, `verwijderPartij` |

### Notificatie Management Component

De URN's beginnen met `urn:nl:moz:nmc:verwerkingsactiviteit:`.

| Activiteit | Verwerkingsactiviteit | Omschrijving | Operaties (`name`) |
|---|---|---|---|
| `notificatie-versturen` | Versturen van een notificatie | Het aannemen van een notificatie van een dienstverlener en het verzenden daarvan naar de ontvanger, op een contactadres uit de Profielservice of op een adres dat de dienstverlener meegeeft. | `notificatieAannemen`, `decentraleNotificatieAannemen` |
| `afleverstatus-terugkoppelen` | Terugkoppelen van de afleverstatus | Het ontvangen van de afleverstatus van een notificatie van NotifyNL en het leveren van die status aan de dienstverlener die de notificatie aanbood. | `afleverstatusOntvangen`, `eventsLezen`, `eventsBevestigen` |
| `contactherstel` | Contactherstel | Het starten, opvragen en afronden of intrekken van een contactherstel voor een ontvanger die niet bereikt is. | `contactherstelStarten`, `contactherstelOpvragen`, `contactherstelBijwerken` |

## Alternatieven

### Eén verwerkingsactiviteit per operatie

Elke operatie krijgt een eigen waarde, zoals de tijdelijke waarden van de Profielservice nu doen.

Niet gekozen. Het Register beschrijft waarvoor gegevens worden verwerkt. Toevoegen, wijzigen en verwijderen van een contactgegeven dienen hetzelfde doel, en de operatie staat al in het veld `name`. Een waarde per operatie verdubbelt die informatie en geeft een Register met evenveel regels als de API operaties heeft.

### Een URL in het domein van MOZa

De waarde is een adres als `https://mijnoverheidzakelijk.nl/verwerkingsactiviteiten/<activiteit>`, waar de omschrijving van de verwerkingsactiviteit te lezen is.

Niet gekozen. Een logregel wordt na het schrijven niet meer gewijzigd, dus het adres moet blijven bestaan zolang de logregels bewaard worden. Het NMC blijft niet blijvend onderdeel van MOZa, en daarmee is `mijnoverheidzakelijk.nl` geen plek waar het Register van het NMC op de lange termijn staat. Een URL die niets oplevert, wekt bovendien de indruk van een kapotte verwijzing. De standaard vraagt een URI en geen adres dat te openen is.

### De URL van deze ADR als waarde

De waarde is het adres van deze ADR op de documentatiesite, met een anker per verwerkingsactiviteit.

Niet gekozen, om dezelfde reden: de waarde hangt dan af van de indeling van de documentatiesite en van het nummer van een ADR.

## Consequences

* Elke logregel van de Profielservice en het NMC is via de URN te herleiden naar een omschreven verwerkingsactiviteit.
* De Profielservice, het NMC, het berichtenmagazijn en de berichtenuitvraag gebruiken dezelfde opbouw voor hun verwerkingsactiviteiten.
* De tijdelijke waarden in de Profielservice en het NMC worden vervangen door de waarden uit deze ADR. Logregels die al met een tijdelijke waarde zijn geschreven, behouden die.
* Een URN is niet te openen. Wie een logregel leest, zoekt de verwerkingsactiviteit op in deze ADR.
* De URN's houden `moz` in de naam, ook als een systeem later buiten MOZa wordt beheerd.
* Het Register is een document. Een wijziging in de verwerkingsactiviteiten vraagt een wijziging van deze ADR.
* Deze ADR beschrijft de verwerkingsactiviteiten vanuit de systemen. De grondslag, de categorieën van gegevens en betrokkenen en de bewaartermijn per activiteit staan er niet in. Die horen in het verwerkingsregister volgens AVG artikel 30 van de verwerkingsverantwoordelijke.

### Buiten deze beslissing

* De opname van deze verwerkingsactiviteiten in het verwerkingsregister volgens AVG artikel 30.
* De verwerkingsactiviteiten van het berichtenmagazijn en de berichtenuitvraag.
* Welke verwerkingen een logregel schrijven.

## Verwijzingen

* [Logboek Dataverwerkingen 1.0.0](https://gitdocumentatie.logius.nl/publicatie/logboek/dataverwerkingen/1.0.0/), Logius
