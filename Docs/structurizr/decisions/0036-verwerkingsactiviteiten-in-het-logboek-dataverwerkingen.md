# 36. Verwerkingsactiviteiten in het Logboek Dataverwerkingen

Datum: 2026-12-21

## Status

Proposed

## Gerelateerde ADRs

* [ADR 0007 Logboek dataverwerking](0007-logboek-dataverwer.md) en [ADR 0010 Logboek dataverwerking implementeren](0010-ldv-implementatie.md): MOZa legt verwerkingen vast volgens de standaard Logboek Dataverwerkingen, met de eigen LDV-wrapper.
* [ADR 0025 Productiegereedheid van MOZa-backendsystemen](0025-productiegereedheid-backendsystemen.md): het verwerkingsregister volgens AVG artikel 30 ligt op het niveau van de dienst. Deze ADR is dat register voor de Profielservice en het NMC.
* [ADR 0028 PostgreSQL als opslag voor het Logboek Dataverwerkingen](0028-ldv-opslag-in-postgresql.md): waar de logregels van het NMC staan.

## Context

Elke logregel in het Logboek Dataverwerkingen draagt het veld `dpl.core.processing_activity_id`. De standaard Logboek Dataverwerkingen 1.0.0 zegt daarover:

* Het veld is van het type URI en is een "verwijzing naar een Register met meer informatie over de Verwerkingsactiviteit" (§3.2.2.9).
* Bij persoonsgegevens moet de applicatie verwijzen naar de juiste verwerkingsactiviteit in het Register van Verwerkingsactiviteiten (§3.3.1.1).
* Een Register hoeft niet digitaal te bestaan. Het kan een applicatie of een document zijn, zolang vanuit een logregel de relatie met het Register te leggen is (§2.1, §2.2.3). De standaard specificeert nog geen API waarmee een Register wordt ontsloten.
* Het Register slaat elke relevante wijziging van een verwerkingsactiviteit op als een nieuwe versie met tijdstip, zodat de URI samen met het tijdstip van de logregel naar één versie verwijst (§3.4.1).

De standaard legt niet vast hoe verwerkingsactiviteiten zich verhouden tot operaties. Een verwerkingsactiviteit is een activiteit die de organisatie onderkent en waarbinnen dataverwerkingen plaatsvinden. De operatie zelf staat in het veld `name` van de logregel.

De Profielservice en het Notificatie Management Component (NMC) verwerken persoonsgegevens. AVG artikel 30 verplicht de verwerkingsverantwoordelijke een register van de verwerkingsactiviteiten bij te houden, met de gegevens uit het eerste lid van dat artikel. De standaard noemt dat register als voorbeeld van een Register (§1.3) en gaat er bij verwerkingen van persoonsgegevens van uit dat de verwerkingsactiviteit daarin staat (§2.2.3, §3.3.1.1).

## Decision

1. **Deze ADR is het Register voor de Profielservice en het NMC.** Zij is het Register in de zin van de standaard Logboek Dataverwerkingen en het register van de verwerkingsactiviteiten volgens AVG artikel 30 voor deze twee systemen. De tabellen hieronder beschrijven de verwerkingsactiviteiten waar de logregels naar verwijzen. De paragraaf *Gegevens volgens AVG artikel 30* bevat per verwerkingsactiviteit de gegevens uit artikel 30, eerste lid. Logius is de verwerkingsverantwoordelijke.
2. **Een verwerkingsactiviteit beschrijft een doel.** Dat is het doel van de verwerking door het systeem zelf, zoals het leveren van een profiel aan een dienst. Het doel waarvoor een dienstverlener de gegevens opvraagt, staat in zijn FSC-contract ([addendum Logging en toegang](addendum/profiel-service-logging-en-toegang.md)) en hoort bij de verwerkingsactiviteit van die dienstverlener in zijn eigen Register. Dat doel verschilt per dienstverlener en is geen onderdeel van de URN. Operaties die hetzelfde doel dienen, loggen onder dezelfde verwerkingsactiviteit. Het veld `name` onderscheidt de operaties. Een operatie die meer dan één doel kan dienen, logt onder de verwerkingsactiviteit van het doel waarvoor zij wordt uitgevoerd en staat in de tabel bij elk van die activiteiten.
3. **De waarde van `dpl.core.processing_activity_id` is een URN van de vorm `urn:nld:oin:<OIN>:systeem:<systeem>:verwerkingsactiviteit:<activiteit>`.** Het OIN is dat van de verwerkingsverantwoordelijke, Logius: `00000001822477348000`. Het NL GOV-profiel voor CloudEvents gebruikt dezelfde vorm voor `source`, en het NMC volgt dat profiel al. Het systeem is `profielservice` of `nmc`. De activiteit is een korte naam in kleine letters, met koppeltekens tussen de woorden. Een URN is een geldige absolute URI.
4. **De URN is een vaste identificatie en geen adres.** De relatie tussen een logregel en het Register loopt via de tabellen in deze ADR.
5. **Een URN verandert niet van betekenis en wordt niet hergebruikt.** Verandert het doel van een verwerkingsactiviteit, dan krijgt zij een nieuwe URN en blijft de oude in de tabel staan als vervallen. Een aanvulling op de omschrijving of op de lijst met operaties is een wijziging van deze ADR. De Git-historie van dit bestand legt elke wijziging met tijdstip vast en is daarmee de versiehistorie van het Register. Een nieuwe of gewijzigde URN gaat pas naar een omgeving nadat de wijziging van deze ADR is gemerged.
6. **Elke operatie die een logregel schrijft, staat in de tabel.** Een nieuwe operatie komt bij een bestaande verwerkingsactiviteit of krijgt een nieuwe.

### Profielservice

De URN's beginnen met `urn:nld:oin:00000001822477348000:systeem:profielservice:verwerkingsactiviteit:`.

| Activiteit | Verwerkingsactiviteit | Omschrijving | Operaties (`name`) |
|---|---|---|---|
| `profiel-inzien` | Inzien van het eigen profiel | Het tonen van de contactgegevens en communicatievoorkeuren aan de betrokkene zelf in het portaal. | `getPartij` |
| `profiel-opvragen` | Opvragen van het profiel door een dienst | Het opvragen van de contactgegevens en communicatievoorkeuren van een persoon of organisatie door een dienst die de betrokkene wil bereiken. | `getPartij`, `getPartijBulk` |
| `contactgegevens-beheren` | Beheren van contactgegevens | Het toevoegen, wijzigen en verwijderen van een e-mailadres of ander contactgegeven van een partij. Verwijdert de partij haar laatste gegeven, dan wordt ook de partij zelf verwijderd. | `addContactgegeven`, `updateContactgegeven`, `verwijderContactgegeven`, `verwijderPartij` |
| `voorkeuren-beheren` | Beheren van communicatievoorkeuren | Het toevoegen, wijzigen en verwijderen van de voorkeur waarmee een partij aangeeft hoe zij bereikt wil worden. Verwijdert de partij haar laatste gegeven, dan wordt ook de partij zelf verwijderd. | `addVoorkeur`, `updateVoorkeur`, `verwijderVoorkeur`, `verwijderPartij` |
| `emailadres-verifieren` | Verifiëren van een e-mailadres | Het versturen van een verificatiecode naar een e-mailadres en het controleren van de ingevoerde code, om vast te stellen dat de partij het adres zelf beheert. | `vraagEmailVerificatieCodeAan`, `verifieerEmail` |
| `gegevens-verwijderen` | Verwijderen van gegevens na de bewaartermijn | Het verwijderen van contactgegevens en voorkeuren die langer dan de bewaartermijn niet zijn gebruikt, en van een partij waarvan geen contactgegevens of voorkeuren meer over zijn. | `verwijderContactgegevenRetentie`, `verwijderVoorkeurRetentie`, `verwijderPartij` |

### Notificatie Management Component

De URN's beginnen met `urn:nld:oin:00000001822477348000:systeem:nmc:verwerkingsactiviteit:`.

| Activiteit | Verwerkingsactiviteit | Omschrijving | Operaties (`name`) |
|---|---|---|---|
| `notificatie-versturen` | Versturen van een notificatie | Het aannemen van een notificatie van een dienstverlener en het verzenden daarvan naar de ontvanger, op een contactadres uit de Profielservice of op een adres dat de dienstverlener meegeeft. | `notificatieAannemen`, `decentraleNotificatieAannemen` |
| `afleverstatus-terugkoppelen` | Terugkoppelen van de afleverstatus | Het ontvangen van de afleverstatus van een notificatie van NotifyNL en het leveren van die status aan de dienstverlener die de notificatie aanbood. | `afleverstatusOntvangen`, `eventsLezen`, `eventsBevestigen` |
| `contactherstel` | Contactherstel | Het starten, opvragen en afronden of intrekken van een contactherstel voor een ontvanger die niet bereikt is, en het ontvangen van de terugmelding daarover van de Contactherstelservice (CHS). | `contactherstelStarten`, `contactherstelOpvragen`, `contactherstelBijwerken`, `terugmeldingOntvangen` |

### Gegevens volgens AVG artikel 30

Het doel van elke verwerkingsactiviteit staat in de kolom Omschrijving van de tabellen hierboven.

**Verwerkingsverantwoordelijke.** Logius, Wilhelmina van Pruisenweg 52, 2595 AN Den Haag. Postadres: Postbus 96810, 2509 JE Den Haag.

**Functionaris voor gegevensbescherming.** TODO: wie is dit voor ons?

**Doorgifte aan een derde land of een internationale organisatie.** Geen.

**DPIA.** TODO: de uitkomsten van de DPIA hier publiceren ([#1204](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1204) voor het NMC, [#173](https://github.com/MinBZK/MijnOverheidZakelijk/issues/173) voor de Profielservice).

#### Profielservice

De betrokkenen zijn burgers, ondernemers en personen die namens een onderneming handelen.

| Activiteit | Persoonsgegevens | Ontvangers | Bewaartermijn |
|---|---|---|---|
| `profiel-inzien` | Identificerend nummer (BSN, KVK-nummer of RSIN), contactgegevens (e-mailadres, telefoonnummer, applicatie-id) en communicatievoorkeuren. | De betrokkene zelf, via het portaal. | De activiteit slaat geen gegevens op. |
| `profiel-opvragen` | Identificerend nummer, contactgegevens en communicatievoorkeuren. | De dienstverlener die het profiel opvraagt, en het NMC. | De activiteit slaat geen gegevens op. |
| `contactgegevens-beheren` | Identificerend nummer en contactgegevens. | Geen. | Tot de partij het contactgegeven verwijdert, en anders 7 jaar nadat het voor het laatst is gebruikt. |
| `voorkeuren-beheren` | Identificerend nummer en communicatievoorkeuren. | Geen. | Tot de partij de voorkeur verwijdert, en anders 7 jaar nadat zij voor het laatst is gebruikt. |
| `emailadres-verifieren` | E-mailadres en verificatiecode. | De Verificatieservice, die de code naar het e-mailadres verstuurt. | De Profielservice bewaart de code niet. De uitkomst van de verificatie hoort bij het contactgegeven en volgt die bewaartermijn. TODO: deze rij bijwerken zodra er weer aan de Profielservice wordt gewerkt. |
| `gegevens-verwijderen` | Identificerend nummer, contactgegevens en communicatievoorkeuren. | Geen. | De activiteit verwijdert de gegevens. |

#### Notificatie Management Component

De betrokkenen zijn de burgers en ondernemers aan wie een notificatie is gericht.

| Activiteit | Persoonsgegevens | Ontvangers | Bewaartermijn |
|---|---|---|---|
| `notificatie-versturen` | Identificerend nummer (BSN, KVK-nummer of RSIN), contactadres en de inhoud van het bericht. | NotifyNL, dat het bericht verzendt. De Profielservice, waar het NMC met het identificerend nummer het contactadres opvraagt. | De sleutel waarmee deze gegevens zijn versleuteld, wordt de wistermijn (`nmc.wissen.termijn`) na de eindstatus van de notificatie gewist. Daarna is de notificatie pseudoniem. NotifyNL bewaart het adres en het bericht gedurende zijn eigen bewaartermijn. |
| `afleverstatus-terugkoppelen` | De afleverstatus van een notificatie, onder een pseudoniem van de ontvanger. | De dienstverlener die de notificatie aanbood. | De bewaartermijn van het afleverbewijs (`nmc.afleverbewijs.bewaartermijn`). Daarna worden de notificatie, de verzendpogingen en de events verwijderd. |
| `contactherstel` | Identificerend nummer en e-mailadres van de ontvanger die niet bereikt is, met de afleverstatus en het soort bericht. | De Contactherstelservice (CHS), die een postadres opzoekt en de ontvanger per brief laat weten dat het e-mailadres niet werkt. De dienstverlener die de notificatie aanbood, krijgt de stand van het contactherstel. | Gelijk aan `notificatie-versturen`. |

#### Beveiliging

* Identificerende nummers en contactgegevens staan versleuteld in de database. De Profielservice pseudonimiseert een BSN voordat zij het opslaat. Het NMC versleutelt de gegevens van elke notificatie met een eigen sleutel.
* In het Logboek Dataverwerkingen staat de betrokkene onder een pseudoniem. De applicatielogs bevatten geen persoonsgegevens.
* Afnemers bereiken de systemen alleen via FSC, met mTLS en PKIoverheid-certificaten. Elk systeem authenticeert en autoriseert daarnaast elke aanroep zelf, en een afnemer ziet alleen zijn eigen gegevens (ADR 0025).
* Het wissen na de bewaartermijn gebeurt door een taak en niet met de hand.
* De sleutels staan in de sleutelvoorziening van het hostingplatform.

## Alternatieven

### Een URL in het domein van MOZa

De waarde is een adres als `https://mijnoverheidzakelijk.nl/verwerkingsactiviteiten/<activiteit>`, waar de omschrijving van de verwerkingsactiviteit te lezen is.

Niet gekozen. Een logregel wordt na het schrijven niet meer gewijzigd, dus het adres moet blijven bestaan zolang de logregels bewaard worden. Het NMC blijft niet blijvend onderdeel van MOZa, en daarmee is `mijnoverheidzakelijk.nl` geen plek waar het Register van het NMC op de lange termijn staat. Een URL die niets oplevert, wekt bovendien de indruk van een kapotte verwijzing. De standaard vraagt een URI en geen adres dat te openen is.

### Een URN met de naam van de verwerkingsverantwoordelijke

De waarde is `urn:nl:logius:<systeem>:verwerkingsactiviteit:<activiteit>`.

Niet gekozen. Een naam is voor een lezer van een logregel herkenbaarder dan een OIN, maar minder stabiel, en de namespace `urn:nl` is niet bij IANA geregistreerd.

## Consequences

* Elke logregel van de Profielservice en het NMC is via de URN te herleiden naar een omschreven verwerkingsactiviteit.
* De Profielservice en het NMC gebruiken dezelfde opbouw voor hun verwerkingsactiviteiten.
* Logregels die vóór deze beslissing zijn geschreven, behouden hun eerdere waarde.
* Een URN is niet te openen. Wie een logregel leest, zoekt de verwerkingsactiviteit op in deze ADR.
* De URN's houden het OIN van Logius, ook als een andere organisatie later de verwerkingsverantwoordelijke wordt.
* Een lezer van een logregel herkent de verwerkingsverantwoordelijke niet aan de URN zonder het OIN op te zoeken.
* Het Register is een document. Een wijziging in de verwerkingsactiviteiten vraagt een wijziging van deze ADR.
* Het Register is ook het register volgens AVG artikel 30. Een wijziging in de betrokkenen, de persoonsgegevens, de ontvangers, een bewaartermijn of de beveiliging van een verwerkingsactiviteit vraagt een wijziging van deze ADR.

### Buiten deze beslissing

* Welke verwerkingen een logregel schrijven.

## Verwijzingen

* [Logboek Dataverwerkingen 1.0.0](https://gitdocumentatie.logius.nl/publicatie/logboek/dataverwerkingen/1.0.0/), Logius
