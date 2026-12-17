## Code

De broncode van het NMC staat op GitHub: [MinBZK/moza-notificatiemanagementcomponent](https://github.com/MinBZK/moza-notificatiemanagementcomponent).

### Technologiestack

| Component          | Technologie                                        | Versie |
|--------------------|----------------------------------------------------|--------|
| Runtime            | Java                                               | 25     |
| Framework          | Quarkus                                            | 3.40.1.2 |
| Build tool         | Maven                                              | -      |
| ORM                | Hibernate ORM met Panache (repository pattern)     | -      |
| Databasemigraties  | Flyway                                             | -      |
| Database           | PostgreSQL                                         | 18     |
| API-contracten     | SmallRye OpenAPI                                   | -      |
| Server-interfaces  | OpenAPI Generator (Maven-plugin)                   | 7.28.0 |
| Uitgaande clients  | Quarkus OpenAPI Generator                          | 2.17.0-lts |
| JWT                | SmallRye JWT Build (NotifyNL en webhook), jose4j (controle van het FSC-toegangstoken) | - |
| Foutafhandeling    | Quarkus HTTP Problem (RFC 9457)                    | 3.38.2 |
| Health en metrics  | SmallRye Health, Micrometer met Prometheus         | -      |
| Container image    | Jib                                                | -      |
| Verwerkingslogging | LDV-wrapper (logboekdataverwerking-wrapper)        | 1.1.0  |

Een streepje betekent dat de versie uit het Quarkus-platform of de build volgt.

### Pakketstructuur

De broncode staat onder `nl.rijksoverheid.moz.nmc`:

| Pakket                   | Verantwoordelijkheid                                                                  |
|--------------------------|---------------------------------------------------------------------------------------|
| `controller`             | REST-endpoints voor de dienstverlener, het filter voor het FSC-toegangstoken en de responsefilters |
| `notifynlcallback`       | Inkomende NotifyNL delivery receipts: controller en filter voor het bearer-token       |
| `service`                | De overgangsfunctie, het verzendbeleid en de berichttypen                              |
| `service.aanname`        | Aanname van een notificatie: quotum, herhaalde aanvraag, versleuteling en eerste taak  |
| `service.toegang`        | Controle van het FSC-toegangstoken en de dienstverlener van de aanroep                 |
| `service.taak`           | Claimen van taken, het verzendbudget en het contract van een taakhandler               |
| `service.verzending`     | Verzendtaak en navraagtaak                                                             |
| `service.receipt`        | Opslaan en verwerken van receipts, en het vaststellen van de bezorging                 |
| `service.feed`           | De eventfeed, de bevestiging en de aanroeplimiet                                       |
| `service.webhook`        | Terugkoppeltaak, controle van de webhook-URL en ondertekening                          |
| `service.sleutel`        | Versleuteling per notificatie en de KEK                                                |
| `service.onderhoud`      | Wistaak, controletaak, onderhoudstaak en het beheer van de partities                   |
| `job`                    | De worker die per taaksoort taken ophaalt en uitvoert                                  |
| `domain`                 | De entiteiten, de statussen en de toegestane overgangen                                |
| `repository`             | Toegang tot de database                                                                |
| `client.notifynl`        | Adapter naar NotifyNL, inclusief de JWT-opbouw per aanroep                             |
| `client.profielservice`  | Adapter die het e-mailadres bij de Profielservice ophaalt                              |
| `client.webhook`         | Adapter die CloudEvents aflevert op de webhook van de dienstverlener                   |
| `config`                 | Getypeerde configuratie en de controle daarvan bij het opstarten                       |
| `helper`, `validation`   | Pseudonimisering met keyed HMAC, RFC 9457-responses en validatie van berichtgegevens   |

### Klassen

De componenten uit hoofdstuk 6 bestaan uit deze klassen:

| Component (hoofdstuk 6) | Klassen |
|---|---|
| Toegangscontrole | `FscToegangFilter`, `FscTokenValidator`, `AanroeperDvProvider` |
| Centrale-notificatie-controller, Decentrale-notificatie-controller | `CentraleNotificatieController`, `DecentraleNotificatieController`, `AannameService`, `BerichtType` |
| Dienstverlenerregister | `Dienstverlener`, `DienstverlenerRepository` |
| Notificatiestatus-feed | `EventfeedController`, `Eventfeed`, `Aanroeplimiet`, `Cursor`, `Bevestiging` |
| Afleverstatus-callback | `NotifyNLCallbackController`, `NotifyNLCallbackAuthFilter`, `ReceiptOpslag` |
| Statusbeheer | `Overgangsfunctie`, `Overgangsregels`, `OvergangUitkomst` |
| Verzendverwerker | `TaakWorker`, `TaakClaimer`, `Verzendbudget`, `Verzendbeleid`, `TaakHandler` en zijn acht implementaties, `ReceiptVerwerker`, `EventlogPartitiebeheer` |
| Afleverstatus-navraag | `NotifyNLNavraagTaakHandler`, `NotifyNLNavraagmomenten` |
| Notificatiestatus-webhook | `TerugkoppelTaakHandler`, `WebhookUrlValidator`, `WebhookDispatcher`, `WebhookSleutel`, `WebhookAdapter`, `Webhookpositie`, `SleutelsController` |
| Sleutelbeheer | `Sleutelbeheer`, `KekProvider`, `ConfigKekProvider`, `KekOpstartcontrole` |
| Profielservice-adapter | `ProfielServiceAdapter` |
| Verzendadapter | `NotifyNLVerzendAdapter`, `NotifyNLJwtFactory` |
| Contactherstel (nog te bouwen) | `ContactherstelController`, die op elke operatie 501 antwoordt |
| Notificatiestatus-controller (nog te bouwen) | geen |

#### Domein

De entiteiten volgen de tabellen uit hoofdstuk 8. `Notificatie` draagt de status en een versie die per overgang met één oploopt; het volgnummer van het event is gelijk aan die versie. `Taak.notificatieId` is leeg voor taken per dienstverlener of per systeem. Bij `Bevestiging` en `Webhookpositie` staan de velden van de cursor als losse kolommen in de tabel. De taaksoort `ONGELDIG_MELDEN` heeft nog geen handler en wordt niet gepland.

![NMC klassen: domein](./images/nmc-klassen-domein.png)

<details>
    <summary>Zie Mermaid code</summary>

    ```mermaid
    classDiagram
        direction LR
        namespace domain {
            class Notificatie {
                +UUID id
                +UUID dvId
                +long versie
                +NotificatieStatus status
                +Reden reden
                +OffsetDateTime aangenomenOp
                +OffsetDateTime eindstatusOp
                +OffsetDateTime geldigTot
                +String berichtType
                +String templateId
                +String regie
                +String dienstverlenerNaam
                +String dienst
                +byte[] ontvangerVersleuteld
                +byte[] personalisationVersleuteld
                +byte[] sleutelGewrapt
                +Integer kekVersie
                +byte[] dvRefHmac
                +byte[] payloadHash
                +Integer pepperVersie
            }
            class Poging {
                +UUID id
                +UUID notificatieId
                +int nummer
                +PogingStatus status
                +UUID notifyId
                +List~UUID~ duplicaatIds
                +OffsetDateTime verzondenOp
                +OffsetDateTime receiptTijdstip
                +OffsetDateTime bezorgdOp
                +String laatsteNotifyStatus
            }
            class Taak {
                +UUID id
                +TaakSoort taakSoort
                +UUID dvId
                +UUID notificatieId
                +OffsetDateTime due
                +OffsetDateTime leaseTot
                +long claimEpoch
                +int pogingen
                +String traceId
                +TaakStatus status
                +Map payload
            }
            class Event {
                +Long id
                +Long transactieId
                +UUID cloudEventId
                +OffsetDateTime geregistreerd
                +UUID dvId
                +UUID notificatieId
                +long volgnummer
                +NotificatieStatus van
                +NotificatieStatus naar
                +Reden reden
            }
            class Dienstverlener {
                +UUID id
                +String oin
                +String naam
                +Integer quotumPerDag
                +String webhookUrl
                +Integer webhookMaxMislukkingen
                +Integer webhookBundel
            }
            class Bevestiging {
                +UUID dvId
                +Cursor cursor
                +OffsetDateTime bevestigdOp
            }
            class Webhookpositie {
                +UUID dvId
                +Cursor positie
                +int mislukkingen
                +OffsetDateTime gepauzeerdTot
                +OffsetDateTime bijgewerktOp
                +OffsetDateTime geleverdOp
            }
            class VerzendbudgetTijdvak {
                +OffsetDateTime tijdvak
                +int tokens
                +int verzendTokens
                +int navraagTokens
            }
            class Cursor {
                <<record>>
                +int epoch
                +long transactieId
                +long eventId
            }
            class Reden {
                <<enumeration>>
                ONBEREIKBAAR
                GEEN_CONTACTGEGEVENS
                VERLOPEN
                GEANNULEERD
                TECHNISCH
            }
            class NotificatieStatus {
                <<enumeration>>
                AANGENOMEN
                IN_VERZENDING
                VERZONDEN
                BEZORGD
                DEFINITIEF_BEZORGD
                NIET_BEZORGBAAR
                TECHNISCH_MISLUKT
                BEZORGSTATUS_ONBEKEND
                VERLOPEN
                GEANNULEERD
            }
            class PogingStatus {
                <<enumeration>>
                GEPLAND
                VERZONDEN
                BEZORGD
                TIJDELIJK_MISLUKT
                PERMANENT_MISLUKT
                TECHNISCH_MISLUKT
                ONBEKEND
            }
            class TaakSoort {
                <<enumeration>>
                VERZENDEN
                RECEIPT_VERWERKEN
                RECONCILIEREN
                BEZORGING_VASTSTELLEN
                TERUGKOPPELEN
                ONGELDIG_MELDEN
                WISSEN
                CONTROLE
                ONDERHOUD
            }
            class TaakStatus {
                <<enumeration>>
                OPEN
                MISLUKT
            }
        }
        Notificatie "1" --> "0..*" Poging
        Notificatie "1" --> "*" Taak
        Notificatie "1" --> "1..*" Event
        Notificatie ..> NotificatieStatus
        Notificatie ..> Reden
        Poging ..> PogingStatus
        Taak ..> TaakSoort
        Taak ..> TaakStatus
        Dienstverlener "1" --> "*" Notificatie
        Dienstverlener "1" --> "0..1" Bevestiging
        Dienstverlener "1" --> "0..1" Webhookpositie
        Bevestiging ..> Cursor
        Webhookpositie ..> Cursor
    ```

</details>

#### Statusovergangen

De `Overgangsfunctie` staat alleen de overgangen hieronder toe. Elke andere overgang, bijvoorbeeld door een dubbele of te late receipt, wordt geweigerd zonder de status te wijzigen.

- Bij een herverzending blijft de notificatie `verzonden` en krijgt zij een nieuwe poging; de versie loopt op en er komt een event.
- `bezorgd` is niet terminaal: binnen de vaststellingstermijn kan een `temporary-failure` of `permanent-failure` op de bezorgde poging de status nog wijzigen, tenzij een andere poging ook bezorgd is. Een `technical-failure` wijzigt `bezorgd` niet.
- Terminale statussen zijn absorberend, met als enige uitzondering `bezorgstatus-onbekend`: een late `delivered` of `permanent-failure` brengt de notificatie alsnog naar `bezorgd` of `niet-bezorgbaar`.
- `geldig_tot` geldt voor het starten van een poging. Een poging die al bij NotifyNL ligt, loopt door tot haar uitkomst.
- De overgang naar `geannuleerd` is toegestaan, maar annuleren is nog niet gebouwd.

![NMC statusovergangen](./images/nmc-statusovergangen.png)

<details>
    <summary>Zie Mermaid code</summary>

    ```mermaid
    stateDiagram-v2
        direction LR
        state "niet-bezorgbaar" as niet_bezorgbaar
        state "technisch-mislukt" as technisch_mislukt
        state "bezorgstatus-onbekend" as bezorgstatus_onbekend
        state "in-verzending" as in_verzending
        state "definitief-bezorgd" as definitief_bezorgd
        [*] --> aangenomen : aanname, 202
        aangenomen --> in_verzending : verzendtaak gestart
        aangenomen --> verlopen : geldig_tot verstreken
        aangenomen --> geannuleerd : annulering (nog te bouwen)
        in_verzending --> verzonden : NotifyNL 201, of receipt vóór de verzend-commit
        in_verzending --> technisch_mislukt : verzendtaak uitgeput of gegevens niet te ontsleutelen
        in_verzending --> verlopen : geldig_tot verstreken tijdens uitstel
        in_verzending --> niet_bezorgbaar : geen contactgegevens of adres afgewezen
        verzonden --> verzonden : nieuwe poging
        verzonden --> verlopen : fout of uitstel na geldig_tot
        verzonden --> bezorgd : receipt delivered
        verzonden --> niet_bezorgbaar : permanent-failure, temporary-failure zonder herverzending over, of bij herverzending geen contactgegevens of adres afgewezen
        verzonden --> technisch_mislukt : technical-failure zonder herverzending over, of bij herverzending verzendtaak uitgeput of gegevens niet te ontsleutelen
        verzonden --> bezorgstatus_onbekend : 404 bij NotifyNL of bewaartermijn NotifyNL verstreken
        bezorgstatus_onbekend --> bezorgd : late receipt
        bezorgstatus_onbekend --> niet_bezorgbaar : late receipt
        bezorgd --> definitief_bezorgd : vaststellingstermijn verstreken
        bezorgd --> verzonden : temporary-failure binnen de termijn, herverzending gepland
        bezorgd --> niet_bezorgbaar : permanent-failure binnen de termijn, of temporary-failure zonder herverzending over
        bezorgd --> verlopen : temporary-failure binnen de termijn, na geldig_tot
        definitief_bezorgd --> [*]
        niet_bezorgbaar --> [*]
        technisch_mislukt --> [*]
        verlopen --> [*]
        geannuleerd --> [*]
    ```

</details>

#### Levenscyclus en taken

`Overgangsfunctie` is de enige schrijver van de status. Andere klassen roepen haar aan binnen hun eigen transactie, zodat werk, taakafronding en event samen committen. `Overgangsregels` bevat de toegestane overgangen; de databasetrigger controleert die niet.

`TaakWorker` haalt per taaksoort taken op via `TaakClaimer` en geeft ze aan de bijbehorende `TaakHandler`. De handler geeft met een `TaakUitkomst` terug of de taak af is, wordt uitgesteld of opnieuw wordt gepland. De claim committet vóór de uitvoering, en een aanroep van NotifyNL, de Profielservice of een webhook valt nooit binnen een databasetransactie. `Verzendbudget` begrenst de aanroepen van NotifyNL per minuut, met een gereserveerd deel voor verzenden en voor navraag.

![NMC klassen: levenscyclus en taken](./images/nmc-klassen-levenscyclus.png)

<details>
    <summary>Zie Mermaid code</summary>

    ```mermaid
    classDiagram
        direction TB
        namespace job {
            class TaakWorker {
                ~verwerk(TaakSoort taakSoort) int
            }
        }
        namespace taak {
            class TaakClaimer {
                +claim(TaakSoort taakSoort, int batch) List~Taak~
                +verleng(Taak taak)
                +eisClaim(Taak taak)
                +rondAf(Taak taak)
                +stelUit(Taak taak, OffsetDateTime due, boolean teltAlsPoging)
                +herplanNaSucces(Taak taak, OffsetDateTime due)
                +markeerMislukt(Taak taak)
            }
            class Verzendbudget {
                +neem(BudgetDoel doel, int gevraagd) Genomen
                +geefTerug(Genomen genomen, int aantal)
            }
            class TaakHandler {
                <<interface>>
                +taakSoort() TaakSoort
                +periodiek() boolean
                +handelUitputtingAf(Taak taak) boolean
                +voerUit(Taak taak, Lease lease) TaakUitkomst
            }
            class TaakUitkomst {
                <<sealed interface>>
            }
        }
        namespace verzending {
            class VerzendTaakHandler
            class NotifyNLNavraagTaakHandler
            class NotifyNLNavraagmomenten
        }
        namespace receipt {
            class ReceiptTaakHandler
            class ReceiptVerwerker {
                +verwerk(UUID notifyId, String reference, String status, OffsetDateTime opgetreden)
            }
            class BezorgingVaststellenTaakHandler
            class Vaststellingstermijn
        }
        namespace webhook {
            class TerugkoppelTaakHandler
            class WebhookUrlValidator
            class WebhookDispatcher {
                +lever(String url, List~NotificatieStatusEvent~ events, Cursor cursor)
            }
            class WebhookSleutel
        }
        namespace onderhoud {
            class WisTaakHandler
            class ControleTaakHandler
            class OnderhoudTaakHandler
            class EventlogPartitiebeheer
        }
        namespace feed {
            class Eventfeed {
                +lees(UUID dvId, Cursor cursor, Integer limiet) EventPagina
                +leesVoorWebhook(UUID dvId, Cursor positie, int limiet) EventPagina
                +bevestig(UUID dvId, Cursor cursor) boolean
            }
        }
        namespace aanname {
            class AannameService {
                +neemAan(AannameOpdracht opdracht, String dvRef) UUID
            }
        }
        namespace service {
            class Overgangsfunctie {
                +neemAan(Notificatie notificatie) Event
                +voerUit(UUID notificatieId, NotificatieStatus naar, Reden reden) OvergangUitkomst
                +vergrendel(UUID notificatieId) Notificatie
            }
            class Verzendbeleid
        }
        namespace domain {
            class Overgangsregels {
                +isToegestaan(NotificatieStatus van, NotificatieStatus naar) boolean
                +isRedenToegestaan(NotificatieStatus naar, Reden reden) boolean
            }
        }
        TaakWorker --> TaakClaimer
        TaakWorker --> TaakHandler
        TaakHandler ..> TaakUitkomst
        TaakClaimer --> Verzendbudget
        TaakHandler <|.. VerzendTaakHandler
        TaakHandler <|.. ReceiptTaakHandler
        TaakHandler <|.. NotifyNLNavraagTaakHandler
        TaakHandler <|.. BezorgingVaststellenTaakHandler
        TaakHandler <|.. TerugkoppelTaakHandler
        TaakHandler <|.. WisTaakHandler
        TaakHandler <|.. ControleTaakHandler
        TaakHandler <|.. OnderhoudTaakHandler
        VerzendTaakHandler --> Overgangsfunctie
        VerzendTaakHandler --> Verzendbeleid
        VerzendTaakHandler --> NotifyNLNavraagmomenten
        NotifyNLNavraagTaakHandler --> Overgangsfunctie
        NotifyNLNavraagTaakHandler --> ReceiptVerwerker
        NotifyNLNavraagTaakHandler --> NotifyNLNavraagmomenten
        ReceiptTaakHandler --> ReceiptVerwerker
        ReceiptVerwerker --> Overgangsfunctie
        ReceiptVerwerker --> Vaststellingstermijn
        ReceiptVerwerker --> Verzendbeleid
        BezorgingVaststellenTaakHandler --> Overgangsfunctie
        TerugkoppelTaakHandler --> Eventfeed
        TerugkoppelTaakHandler --> WebhookUrlValidator
        TerugkoppelTaakHandler --> WebhookDispatcher
        WebhookDispatcher --> WebhookSleutel
        WisTaakHandler --> Overgangsfunctie
        ControleTaakHandler --> Overgangsfunctie
        ControleTaakHandler --> Vaststellingstermijn
        ControleTaakHandler --> Verzendbeleid
        OnderhoudTaakHandler --> EventlogPartitiebeheer
        OnderhoudTaakHandler --> Verzendbudget
        AannameService --> Overgangsfunctie
        AannameService --> Verzendbeleid
        Overgangsfunctie --> Overgangsregels
    ```

</details>

#### Randen: controllers, callbacks, adapters en opslag

De controllers implementeren de gegenereerde server-interfaces. `FscToegangFilter` bepaalt voor elke aanroep van een dienstverlener wie de aanroeper is; `DvProvider` geeft die door aan de services, zodat elke lezing en schrijving binnen die dienstverlener blijft. De callback van NotifyNL valt buiten de FSC-controle en heeft een eigen bearer-token.

![NMC klassen: randen](./images/nmc-klassen-randen.png)

<details>
    <summary>Zie Mermaid code</summary>

    ```mermaid
    classDiagram
        direction LR
        namespace controller {
            class FscToegangFilter
            class CentraleNotificatieController {
                +notificatieVersturen(NotificatieAanvraagRequest) Response
            }
            class DecentraleNotificatieController {
                +decentraleNotificatieVersturen(DecentraleNotificatieAanvraagRequest) Response
            }
            class EventfeedController {
                +eventsLezen(String cursor, Integer limiet) Response
                +eventsBevestigen(BevestigingRequest) Response
            }
            class SleutelsController {
                +sleutelsOpvragen() Response
            }
            class ContactherstelController {
                +contactherstelStarten(ContactherstelStartRequest) Response
                +contactherstelOpvragen(UUID) Response
                +contactherstelBijwerken(UUID, ContactherstelWijzigingRequest) Response
            }
        }
        namespace notifynlcallback {
            class NotifyNLCallbackAuthFilter
            class NotifyNLCallbackController {
                +verwerkAfleverstatus(AfleverstatusRequest)
            }
        }
        namespace service {
            class FscTokenValidator {
                +valideer(String token) String
            }
            class DvProvider {
                <<interface>>
                +huidigeDvId() UUID
            }
            class AanroeperDvProvider
            class AannameService
            class Aanroeplimiet
            class Eventfeed
            class ReceiptOpslag {
                +slaOp(UUID notifyId, String reference, String status, OffsetDateTime tijdstip) Uitkomst
            }
            class VerzendTaakHandler
            class NotifyNLNavraagTaakHandler
            class OnderhoudTaakHandler
            class WisTaakHandler
            class WebhookDispatcher
            class WebhookSleutel
            class Overgangsfunctie
            class Sleutelbeheer {
                +versleutel(UUID, Ontvanger, Map) VersleuteldeGegevens
                +ontsleutelOntvanger(UUID, VersleuteldeGegevens) Ontvanger
                +ontsleutelPersonalisation(UUID, VersleuteldeGegevens) Map
                +herwrap(UUID, byte[], int) byte[]
            }
            class KekProvider {
                <<interface>>
            }
            class ConfigKekProvider
        }
        namespace client {
            class NotifyNLVerzendAdapter {
                +verstuurEmail(String emailAdres, String templateId, Map berichtgegevens, String reference) UUID
                +zoekOpReference(String reference) Optional~UUID~
                +vraagStatusOp(UUID notifyId) Optional~NotifyNLAfleverstatus~
            }
            class ProfielServiceAdapter {
                +zoekEmailAdres(PartijIdentificatie identificatie) String
            }
            class WebhookAdapter {
                +lever(String url, String autorisatie, String cursor, String body)
            }
        }
        namespace repository {
            class DienstverlenerRepository
            class NotificatieRepository
            class PogingRepository
            class TaakRepository
            class EventRepository
            class BevestigingRepository
        }
        namespace helper {
            class HashHelper {
                +hmac(String doel, String waarde) byte[]
                +hashIdentifier(String identifier) String
            }
        }
        FscToegangFilter --> FscTokenValidator
        FscToegangFilter --> DienstverlenerRepository
        DvProvider <|.. AanroeperDvProvider
        CentraleNotificatieController --> AannameService
        DecentraleNotificatieController --> AannameService
        EventfeedController --> Eventfeed
        EventfeedController --> Aanroeplimiet
        EventfeedController --> DvProvider
        ContactherstelController --> DvProvider
        SleutelsController --> WebhookSleutel
        NotifyNLCallbackController --> ReceiptOpslag
        ReceiptOpslag --> PogingRepository
        ReceiptOpslag --> TaakRepository
        AannameService --> DvProvider
        AannameService --> DienstverlenerRepository
        AannameService --> HashHelper
        AannameService --> Sleutelbeheer
        AannameService --> Overgangsfunctie
        VerzendTaakHandler --> Sleutelbeheer
        VerzendTaakHandler --> ProfielServiceAdapter
        VerzendTaakHandler --> NotifyNLVerzendAdapter
        NotifyNLNavraagTaakHandler --> NotifyNLVerzendAdapter
        OnderhoudTaakHandler --> Sleutelbeheer
        WisTaakHandler --> NotificatieRepository
        WebhookDispatcher --> WebhookSleutel
        WebhookDispatcher --> WebhookAdapter
        Sleutelbeheer --> KekProvider
        KekProvider <|.. ConfigKekProvider
        Overgangsfunctie --> NotificatieRepository
        Overgangsfunctie --> EventRepository
        Overgangsfunctie --> TaakRepository
        Eventfeed --> EventRepository
        Eventfeed --> BevestigingRepository
    ```

</details>

### Ontwikkelprincipes

#### Contract-first met OpenAPI

De API-specificaties in `src/main/resources` zijn de bron. De server-interfaces worden gegenereerd (jaxrs-spec, interface-only) en de controllers implementeren die interfaces. De NotifyNL-callback heeft bewust een eigen specificatie, los van de business-API, omdat het een inkomende webhook met een eigen contract is. Ook de clients voor NotifyNL en de Profielservice worden gegenereerd uit hun specificaties.

#### Ports & adapters per externe dienst

Elke externe koppeling heeft een eigen adapter in een eigen pakket. De services kennen alleen de adapters, niet de onderliggende REST-clients; externe diensten zijn daardoor vervangbaar zonder de verwerking te raken.

#### Constructor injection

Afhankelijkheden worden via de constructor geïnjecteerd, niet via field injection.

#### Herhalen via taken

Een adapter doet één aanroep en herhaalt niet zelf. Opnieuw proberen gebeurt door de taak uit te stellen, zodat een herhaling een herstart van de applicatie overleeft.

#### Foutafhandeling volgens RFC 9457

Fouten worden geretourneerd als `application/problem+json`, met een consistente structuur over alle endpoints.

### Testen

| Aspect          | Aanpak                                                                 |
|-----------------|------------------------------------------------------------------------|
| Framework       | JUnit 5; `@QuarkusTest` voor integratietests, losse unittests met `@Tag("unit")` |
| Database        | Embedded PostgreSQL 18, gemigreerd met Flyway; aparte tests voor de migraties |
| REST API        | RestAssured                                                            |
| Externe services | Mockito `@InjectMock`                                                 |
| Testdekking     | JaCoCo; de build faalt onder 99,7% instructie- of 99,5% branch-dekking. Bij een pull request moet elke gewijzigde regel door een test geraakt zijn |
| Mutation testing | PIT op de unittests; de uitkomst is advies                            |
| Fuzzing         | Jazzer via ClusterFuzzLite, op pull requests en wekelijks              |
| Statische controle | Spotless (opmaak) en CodeQL                                         |
