## Data

### Datastore typen

De Notificatiedienst gebruikt twee datastores:

- **PostgreSQL**
  Relationele datastore voor het Notificatieregister: de bron van waarheid voor notificaties, taken en het eventlog.

- **ClickHouse**
  Kolom-georiënteerde datastore voor het Logboek Dataverwerking (LDV), gevuld via de LDV-wrapper conform [ADR 0005](https://docs.mijnoverheidzakelijk.nl/main/decisions/5/) en [ADR 0010](https://docs.mijnoverheidzakelijk.nl/main/decisions/10/). Het schrijven naar het LDV is per omgeving aan te zetten en staat standaard uit.

### Datamodel

Het Notificatieregister volgt [ADR 0024](https://docs.mijnoverheidzakelijk.nl/main/decisions/24/) in hoofdlijnen. Het datamodel wijkt onder meer op deze punten af:

- Volgens de ADR bewaart het NMC geen door de dienstverlener gekozen waarde; het register bevat de HMAC van `dvRef` en van de inhoud.
- De toegestane berichttypen, de bevestigingstermijn en het beheerkanaal per dienstverlener staan nog niet in `dienstverlener`.
- De ADR beschrijft een verzendbudget per Notify-service; `verzendbudget` heeft één budget per tijdvak voor het hele NMC.

Hoofdstuk 7 toont de bijbehorende entiteiten.

| Tabel | Inhoud | Persoonsgegevens |
|---|---|---|
| `dienstverlener` | id, OIN, naam, quotum per dag, webhook-URL, instellingen van de webhook (maximaal aantal mislukkingen, aantal events per aanroep), maximale cursorleeftijd | Geen; organisatiegegevens |
| `notificatie` | id, dienstverlener (`dv_id`), status, reden, versie, aannametijdstip, tijdstip van de eindstatus, `geldig_tot`, berichttype, template-id, regie-model, dienstverlenernaam en dienst voor de Profielservice, versleutelde ontvanger, versleutelde personalisation, gewrapte sleutel met KEK-versie, HMAC van `dvRef` en van de inhoud met pepperversie | Ontvanger en personalisation, uitsluitend versleuteld met de sleutel per notificatie |
| `poging` | id, notificatie, nummer, status, NotifyNL-id, NotifyNL-id's van duplicaten, verzendtijdstip, tijdstip uit de laatste receipt, bezorgtijdstip, laatste status van NotifyNL | Geen; het NotifyNL-id is een verwijzing |
| `taak` | id, soort, dienstverlener, notificatie (leeg voor taken per dienstverlener of per systeem), `due`, lease, oplopend claim-epoch, pogingenteller, trace-id, status (`OPEN` of `MISLUKT`), payload; gepartitioneerd op soort | Geen; de payload bevat geen contactgegevens, nummers of berichtinhoud |
| `verzendbudget` | tijdvak van een minuut, resterende tokens in totaal en per reservering (verzenden en navraag) | Geen |
| `event` | id, transactie-id (`xid8`), id van het CloudEvent, tijdstip, dienstverlener, notificatie, volgnummer, van, naar, reden; gepartitioneerd op bereiken van transactie-id | Pseudoniem: herleidbaar door de dienstverlener via de notificatie-id, en daarom behandeld als persoonsgegeven |
| `bevestiging` | dienstverlener, cursor (epoch, transactie-id, event-id), tijdstip; de bevestiging die de dienstverlener zelf schrijft | Geen |
| `webhookpositie` | dienstverlener, leverpositie (epoch, transactie-id, event-id), aantal mislukkingen, gepauzeerd tot, tijdstip van de laatste levering | Geen |

Het register bevat geen referentie van de dienstverlener in platte tekst en geen samengesteld bericht. Het e-mailadres uit de Profielservice wordt bij centrale regie binnen de verzendtaak opgehaald en niet opgeslagen.

Geeft een dienstverlener een `dvRef` mee, dan herkent het NMC een herhaalde aanvraag aan de combinatie van de HMAC van die referentie en de HMAC van de inhoud. Dezelfde referentie met een andere inhoud geeft een nieuwe notificatie.

### Statusmodel

De statussen staan hier zoals de API ze toont; in de database staan ze in hoofdletters met een liggend streepje.

`notificatie.status`: `aangenomen`, `in-verzending`, `verzonden`, `bezorgd`, en terminaal `definitief-bezorgd`, `niet-bezorgbaar`, `technisch-mislukt`, `bezorgstatus-onbekend`, `verlopen` en `geannuleerd`. `bezorgd` is niet terminaal: binnen de vaststellingstermijn uit de MEBV kan een `temporary-failure` of `permanent-failure` de notificatie nog naar `verzonden`, `niet-bezorgbaar` of `verlopen` brengen; daarna wordt zij `definitief-bezorgd`. Terminale statussen zijn absorberend, met als enige uitzondering `bezorgstatus-onbekend`, dat door een late receipt nog naar `bezorgd` of `niet-bezorgbaar` mag. Geen enkel koppelvlak zet `geannuleerd`; annuleren is nog te bouwen.

| Reden | Bij status |
|---|---|
| `onbereikbaar` | `niet-bezorgbaar` |
| `geen-contactgegevens` | `niet-bezorgbaar` |
| `technisch` | `technisch-mislukt` |
| `verlopen` | `verlopen` |
| `geannuleerd` | `geannuleerd` |

`poging.status`: `gepland`, `verzonden`, `bezorgd`, `tijdelijk-mislukt`, `permanent-mislukt`, `technisch-mislukt` en `onbekend`. De uitkomsten volgen uit de afleverstatussen van NotifyNL (`delivered`, `temporary-failure`, `permanent-failure`, `technical-failure`); `onbekend` betekent dat de navraag geen uitkomst gaf.

Elke overgang van de notificatie verhoogt de versie en schrijft een event met hetzelfde volgnummer. Een databasetrigger weigert een statuswijziging zonder bijbehorend event; welke overgangen zijn toegestaan, bewaakt de applicatie. De feed garandeert geen volgorde binnen één notificatie; de dienstverlener verwerkt per notificatie op volgnummer. Het toestandsdiagram staat in hoofdstuk 7.

### Schema-beheer

Het schema staat in Flyway-migraties in `src/main/resources/db/migration` (`V1` tot en met `V16`). Een herhaalbare migratie zet de dienstverleners voor de pentest in het register, op elke database. Hibernate valideert het schema bij het opstarten en wijzigt het niet.

| Omgeving     | Migraties |
|--------------|-----------|
| Ontwikkeling en test | Bij het opstarten van de applicatie |
| Productieprofiel | Alleen als dat per omgeving is aangezet (`QUARKUS_FLYWAY_MIGRATE_AT_START=true`); op ZAD staat het aan |

De onderhoudstaak maakt en verwijdert tijdens het draaien partities van `event`. De databaserol van de applicatie moet daarom eigenaar van die tabel zijn.

### Dataretentie en privacy

- **Persoonsgegevens**: contactgegevens, identificerende nummers en de waarden voor de personalisation staan uitsluitend versleuteld op de notificatierij. Het eventlog is pseudoniem en wordt als persoonsgegeven behandeld; de applicatielogs bevatten geen persoonsgegevens. Identificerende nummers worden gepseudonimiseerd via HMAC-SHA256 voordat ze naar het LDV geschreven worden.
- **Sleutels**: elke notificatie heeft een eigen sleutel (AES-256-GCM), gewrapt met een KEK. Een KEK heeft een versie, die op de rij staat; na een rotatie herwrapt de onderhoudstaak de sleutels zonder de gegevens opnieuw te versleutelen. Er is één pepper, waaruit voor `dvRef` en de inhoud per doel een sleutel wordt afgeleid. De KEK en de pepper komen uit omgevingsvariabelen; een koppeling met de sleutelvoorziening van het platform is nog te bouwen. Hoofdstuk 12 beschrijft de rotatie.
- **LDV**: de aanname en elke opgevraagde pagina van de feed leveren een registratie op. Registraties vanuit de taken (e-mailadres ophalen, verzenden, navragen en terugkoppelen) zijn nog te bouwen.

| Gegeven | Termijn | Instelling (standaardwaarde) |
|---|---|---|
| Sleutel per notificatie | Gewist na de eindstatus; daarna is de rij pseudoniem | `nmc.wissen.termijn` (7 dagen) |
| `notificatie` en `poging` | Verwijderd na de bewaartermijn van het afleverbewijs, gerekend vanaf de eindstatus | `nmc.afleverbewijs.bewaartermijn` (365 dagen) |
| `event` | Per partitie verwijderd als het jongste event ouder is dan dezelfde bewaartermijn en geen bevestiging of leverpositie er nog naar wijst | `nmc.afleverbewijs.bewaartermijn` (365 dagen) |
| Bevestiging of leverpositie | Houdt het opruimen van het eventlog niet meer tegen zodra zij ouder is dan de maximale cursorleeftijd, per dienstverlener in te stellen | `nmc.feed.max-cursorleeftijd` (30 dagen) |
| `taak` | Verwijderd na afronding; een mislukte taak blijft staan voor beheer | geen |

De wettelijke bewaartermijn van het afleverbewijs is nog niet vastgesteld; de waarde is daarom per omgeving in te stellen. Een gewiste sleutel bestaat nog in back-ups van vóór het wissen: de bewaartermijn van de back-ups bepaalt wanneer de gegevens ook daar onleesbaar zijn. NotifyNL bewaart het adres en het samengestelde bericht gedurende zijn eigen bewaartermijn.
