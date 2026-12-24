# 37. Bewaren en roteren van de secrets van het NMC

Datum: 2026-12-22

## Status

Proposed

## Gerelateerde ADRs

* [ADR 0024 Georkestreerde state machine met eventlog](0024-georkestreerde-state-machine-met-eventlog.md): de KEK en de peppers komen bij het opstarten uit de sleutelvoorziening en staan alleen in het geheugen; de pepper heeft een versie op de rij; de callback van NotifyNL kent twee tegelijk geldige tokens.
* [ADR 0025 Productiegereedheid van MOZa-backendsystemen](0025-productiegereedheid-backendsystemen.md): besluit 4 (het hostingplatform wordt per systeem gekozen) en besluit 14 (secrets in een secretsvoorziening, met een rotatieprocedure per secret). Deze ADR werkt besluit 14 uit voor het NMC.
* [ADR 0027 Koppelingen van het Notificatie Management Component](0027-koppelingen-van-het-nmc.md): de koppelingen waar de secrets bij horen. De rotatieaanpak per secret staat in deze ADR; ADR 0027 verwijst ernaar.
* [ADR 0032 Beheer van TLS-certificaten](0032-acme-voor-certificaatbeheer.md) en [ADR 0034 mTLS tussen het NMC en NotifyNL](0034-mtls-tussen-nmc-en-notifynl.md): uitgifte en vernieuwing van certificaten. Certificaten vallen buiten deze ADR.

## Context

Deze ADR legt vast hoe het Notificatie Management Component (NMC) secrets bewaart en roteert, los van het hostingplatform en van de secretsvoorziening die daar wordt gebruikt.

De secrets van het NMC verschillen in wat er van afhangt:

| Soort | Secrets | Wat hangt ervan af |
|---|---|---|
| Het NMC meldt zich bij een ander systeem | NotifyNL API-key, bearer-token voor de Contactherstelservice (CHS), gebruikers en wachtwoorden van PostgreSQL en de logboekopslag | de andere kant moet de waarde kennen of uitgeven |
| Een ander systeem meldt zich bij het NMC | bearer-token op de callback van NotifyNL en op de callback van de CHS | de andere kant moet de waarde instellen |
| Het NMC ondertekent, een ander controleert | private sleutel van de webhook-JWT | Dienstverleners controleren met de publieke sleutel uit de JWKS |
| Het NMC ondertekent en controleert zelf | sleutel voor de cursor van de eventfeed | cursors die bij Dienstverleners in omloop zijn |
| Opgeslagen gegevens | KEK-versies, hash-pepper | versleutelde sleutels per notificatie; pseudoniemen in het logboek en de HMAC's waaraan de aanname een herhaalde aanvraag herkent |

Drie eigenschappen van het NMC bepalen hoe een rotatie verloopt:

* Het NMC leest secrets bij het opstarten en houdt ze in het geheugen. De secretsvoorziening staat niet op het pad van een verzoek (ADR 0024). Een gewijzigde waarde werkt dus pas na een uitrol.
* Het NMC draait met meer pods. Tijdens een uitrol draaien pods met de oude en de nieuwe configuratie naast elkaar. Een secret dat in één stap wordt vervangen, geeft een periode waarin de pods elkaars uitkomst niet accepteren.
* De hash-pepper is de sleutel van een HMAC waarvan de invoer niet wordt bewaard. Een bestaande HMAC kan niet met een nieuwe pepper opnieuw worden berekend. Een andere pepper geeft voor hetzelfde identificerend nummer een ander pseudoniem.

Het NMC en NotifyNL vormen samen de Notificatiedienst en kunnen op hetzelfde platform dezelfde secretsvoorziening delen. Ze zijn wel twee systemen met elk een eigen beheer en eigen pipelines.

## Decision

### Bewaren

1. **De secrets van het NMC staan in de secretsvoorziening van het platform.** Ze staan niet in de repository, het image of de pipelinedefinitie. Het NMC krijgt ze bij het opstarten en houdt ze alleen in het geheugen.
2. **Het NMC heeft in de secretsvoorziening een eigen afgebakend deel met een eigen toegangsbeleid.** Alleen de workload en de uitrol van het NMC lezen daaruit. Dat geldt ook als het NMC de voorziening deelt met een andere dienst, zoals NotifyNL: de pipelines en workloads van de één kunnen de secrets van de ander niet lezen.
3. **Een secret dat twee partijen kennen, bewaart elke partij in haar eigen deel.** Dat geldt voor de bearer-tokens op de callbacks. Geen van beide leest het uit het deel van de ander. De waarde gaat over via een kanaal dat beide partijen daarvoor hebben afgesproken, niet via e-mail of chat.
4. **Elke omgeving heeft eigen waarden.** Een secret uit de ene omgeving wordt niet in een andere gebruikt.
5. **Wie een secret kan lezen of wijzigen, is op naam vastgelegd.** De secretsvoorziening houdt bij wie een secret leest en wijzigt.

### Roteren

6. **Een geplande rotatie verloopt zonder onderbreking.** Elk secret waar een andere partij of opgeslagen gegevens van afhangen, kent een periode waarin de oude en de nieuwe waarde tegelijk geldig zijn. De rotatie gaat in stappen, elk een gewone uitrol:
   1. de nieuwe waarde toevoegen naast de oude;
   2. wachten tot elke pod en elke betrokken partij de nieuwe waarde kent;
   3. overschakelen op de nieuwe waarde;
   4. de oude waarde verwijderen zodra niets er meer van afhangt.
7. **Een secret waar opgeslagen gegevens van afhangen, heeft een versie.** De versie staat bij de gegevens in het NMC. Een oude versie vervalt pas als geen gegeven haar nog nodig heeft, ook niet in een back-up die nog kan worden teruggezet.
8. **De hash-pepper wordt niet vervangen maar krijgt een nieuwe versie.** Nieuwe pseudoniemen en HMAC's gebruiken de nieuwe versie. Een zoekopdracht en de herkenning van een herhaalde aanvraag toetsen tegen elke versie die nog in gebruik is. De correlatie tussen oude en nieuwe pseudoniemen blijft zo mogelijk voor wie de peppers heeft. Een oude versie blijft in de secretsvoorziening zolang er gegevens met die versie bestaan, in het NMC en in het logboek. Een logregel bevat geen pepperversie; voor het logboek volgt het einde uit de datum van de overschakeling (besluit 13) en de bewaartermijn.

   Tijdens de overschakeling rekenen pods met verschillende huidige versies. Gelijktijdige aanvragen met dezelfde referentie gaan daarom na elkaar door een vergrendeling die op elke pod gelijk is, ongeacht de huidige versie. Zonder die vergrendeling kunnen twee pods dezelfde aanvraag tegelijk aannemen.
9. **De rotatieaanpak per secret staat in de tabel hieronder.** De procedure per secret, met de stappen en de wachttijden per omgeving, staat in het productiegereedheidsdocument van het NMC.

| Secret | Nieuwe waarde door het NMC | Handeling van een ander | Rotatieaanpak | Oude waarde vervalt |
|---|---|---|---|---|
| NotifyNL API-key | nee | NotifyNL geeft de nieuwe key uit en trekt de oude in | Een nieuwe key aanmaken bij NotifyNL naast de bestaande, het NMC daarmee uitrollen, de oude key intrekken bij NotifyNL. | na de uitrol |
| Bearer-token voor de CHS | nee | de CHS geeft het nieuwe token uit en trekt het oude in | Als bij de NotifyNL API-key: de CHS geeft een nieuw token uit terwijl het oude geldig blijft. | na de uitrol |
| Bearer-token op de callback van NotifyNL en van de CHS | ja | NotifyNL of de CHS stelt het nieuwe token in | Het NMC accepteert twee tokens. Het nieuwe token toevoegen en uitrollen, de andere partij stelt het nieuwe token in, daarna het oude token verwijderen. | zodra de andere partij is overgeschakeld |
| Gebruiker en wachtwoord van PostgreSQL en de logboekopslag | open besluit | open besluit | Open besluit: willen we deze gegevens periodiek roteren? Zie [Open besluiten](#open-besluiten). | open besluit |
| KEK-versies | ja | geen | Een nieuwe versie toevoegen en uitrollen, de huidige versie ophogen, de onderhoudstaak verpakt de sleutels per notificatie opnieuw onder de nieuwe versie. | zodra geen rij de oude versie nog draagt en de back-ups van vóór dat moment zijn verlopen |
| Hash-pepper | ja | geen | Een nieuwe versie toevoegen en uitrollen, daarna de huidige versie ophogen (besluit 8). | zodra geen rij in het NMC de oude versie nog draagt en de bewaartermijn van het logboek is verstreken sinds de laatste pod is overgeschakeld |
| Private sleutel van de webhook-JWT | ja | geen, mits de Dienstverlener de JWKS volgt | De nieuwe publieke sleutel als extra sleutel in de JWKS publiceren, wachten tot elke ontvanger de JWKS opnieuw heeft opgehaald, gaan ondertekenen met de nieuwe sleutel, de vorige publieke sleutel als extra sleutel laten staan. Een Dienstverlener die de JWKS volgt, hoeft niets te doen. | na de geldigheidsduur van de JWT plus de bewaartijd van de JWKS |
| Sleutel voor de cursor van de eventfeed | ja | geen | De nieuwe sleutel toevoegen als sleutel waarmee alleen wordt gecontroleerd en uitrollen, daarna met de nieuwe sleutel ondertekenen en met beide controleren. | zodra de events van vóór de overschakeling uit het eventlog zijn opgeruimd |

10. **Bij een gelekt of vermoedelijk gelekt secret gaat intrekken vóór beschikbaarheid.** De oude waarde vervalt direct, zonder overlap. De onderbreking die dat geeft, wordt geaccepteerd. Voor vier secrets geldt daarbij:
    * *KEK.* De nieuwe versie wordt direct de huidige en de onderhoudstaak verpakt alle sleutels opnieuw. Daarna gaat de oude versie uit de configuratie van het NMC. Ze blijft in de secretsvoorziening staan voor herstel uit een back-up, tot de back-ups van vóór dat moment zijn verlopen. Opnieuw verpakken beschermt die back-ups niet: wie de gelekte KEK en zo'n back-up heeft, kan de gegevens daarin ontsleutelen.
    * *Hash-pepper.* De nieuwe versie wordt direct de huidige. De rijen met de oude versie in het NMC worden versneld gewist (ADR 0024). Pseudoniemen in het logboek blijven staan voor de wettelijke bewaartermijn; wie de gelekte pepper en het logboek heeft, kan die herleiden. Dat is een datalek en wordt zo behandeld.
    * *Private sleutel van de webhook-JWT.* Het NMC ondertekent direct met een nieuwe sleutel en haalt de oude publieke sleutel uit de JWKS. Een Dienstverlener die de JWKS nog bewaart, accepteert tot het einde van de bewaartijd JWT's die met de gelekte sleutel zijn ondertekend. De beheerder van het NMC vraagt de Dienstverleners daarom de JWKS direct opnieuw op te halen.
    * *Sleutel voor de cursor.* Het NMC weigert alle eerder uitgegeven cursors als ongeldig, niet als vervallen (410). De beheerder van het NMC laat de Dienstverleners weten dat ze opnieuw moeten beginnen zonder cursor. Een Dienstverlener herkent al ontvangen events aan het `id`.

### Wie en wanneer

11. **De beheerder van het NMC voert een rotatie uit.** Dat is de partij die het NMC in de betreffende omgeving beheert. De andere partij handelt in haar eigen systeem: NotifyNL en de CHS stellen het nieuwe callback-token in en geven een nieuwe key of een nieuw token uit. De beheerder van het NMC plant de rotatie met hen.
12. **Een rotatie heeft een aanleiding of een termijn.** Aanleidingen zijn:
    * een gelekt of vermoedelijk gelekt secret (besluit 10);
    * iemand die het secret kon lezen, verliest die toegang door vertrek of een andere rol;
    * de andere partij vraagt erom;
    * de sterkte van de sleutel of het algoritme voldoet niet meer aan de adviezen van het NCSC.

    Zonder aanleiding geldt een termijn:

    | Secret | Termijn |
    |---|---|
    | NotifyNL API-key, bearer-tokens | jaarlijks |
    | Gebruiker en wachtwoord van PostgreSQL en de logboekopslag | open besluit |
    | KEK | jaarlijks |
    | Private sleutel van de webhook-JWT | jaarlijks |
    | Sleutel voor de cursor van de eventfeed | jaarlijks |
    | Hash-pepper | geen termijn, alleen bij een aanleiding |

    De hash-pepper heeft geen termijn omdat een oude versie blijft bestaan zolang het logboek regels met die versie bewaart. Elke rotatie voegt een versie toe die jaren naast de andere moet worden bewaard, zonder dat de oude pseudoniemen er veiliger van worden.
13. **Elke rotatie wordt vastgelegd.** Vastgelegd wordt welk secret, in welke omgeving, wanneer, door wie en met welke aanleiding. De waarde zelf wordt nergens vastgelegd.
14. **Elke rotatieprocedure wordt uitgevoerd in een omgeving vóór productie voordat ze in productie nodig is.** De jaarlijkse rotatie houdt de procedure daarna geoefend.

## Alternatieven

### Secrets tijdens het draaien ophalen uit de secretsvoorziening

Het NMC zou een secret bij gebruik of periodiek opnieuw kunnen ophalen, zodat een rotatie zonder uitrol doorwerkt.

Niet gekozen. De secretsvoorziening komt daarmee op het pad van een verzoek, en een storing in de voorziening wordt een storing in het NMC (ADR 0024). Het maakt het NMC ook afhankelijk van de API van één voorziening, terwijl het platform per systeem wordt gekozen (ADR 0025, besluit 4). Een uitrol per stap is voor de termijnen in besluit 12 voldoende.

### Een secret in één stap vervangen

De oude waarde wordt overschreven en het NMC wordt opnieuw uitgerold.

Niet gekozen als standaard. Tijdens de uitrol accepteren de pods elkaars uitkomst niet, en de andere partij moet op hetzelfde moment overschakelen. Dit is wel de aanpak bij een gelekt secret (besluit 10).

### De hash-pepper vervangen en de correlatie verbreken

Een nieuwe pepper zonder versie maakt oude en nieuwe pseudoniemen onvergelijkbaar.

Niet gekozen. Een inzageverzoek vraagt alle verwerkingen van één betrokkene, ook die van vóór de rotatie. De aanname zou een herhaalde aanvraag van vóór de rotatie niet meer herkennen en een tweede notificatie versturen.

### De hash-pepper vervangen en de bestaande HMAC's opnieuw berekenen

Niet mogelijk. Het NMC bewaart de invoer van de HMAC niet, en het logboek bevat alleen het pseudoniem.

## Consequences

* Besluit 14 van ADR 0025 is voor het NMC ingevuld. De tabel met de rotatie per secret in ADR 0027 maakt plaats voor een verwijzing naar deze ADR.
* Het NMC moet voor elk secret uit de tabel twee waarden of versies tegelijk kunnen hanteren. Een secret dat dat niet kan, is alleen met een onderbreking te roteren. Voor de sleutel van de cursor zijn dat er meer als de bewaartermijn van het eventlog langer is dan de termijn tussen twee rotaties.
* Een rotatie duurt meer dan één uitrol. De doorlooptijd wordt bepaald door de langste wachttijd: de bewaartermijn van het eventlog, van de back-ups of van het logboek, de bewaartijd van de JWKS of het moment waarop de andere partij is overgeschakeld.
* Oude versies van de hash-pepper blijven in de secretsvoorziening voor de bewaartermijn van het logboek. Het aantal versies groeit alleen bij een aanleiding.
* De herkenning van een herhaalde aanvraag en een zoekopdracht op pseudoniem rekenen per versie van de pepper een HMAC uit. Dat kost per extra versie één berekening.
* Een gelekte hash-pepper is niet te herstellen voor het logboek. De maatregelen zijn het beperken van wie de pepper en het logboek kan lezen (besluit 5) en de afhandeling als datalek.
* Een rotatie van een callback-token, de NotifyNL API-key of het token voor de CHS vraagt een handeling van de andere partij. De planning hangt van hen af.
* Dienstverleners moeten de JWKS volgen en de bewaartijd uit het antwoord respecteren. Een Dienstverlener die een publieke sleutel vast instelt, weigert de webhook na een rotatie.
* Het toegangsbeleid in de secretsvoorziening en het vastleggen van rotaties horen bij de inrichting van elk platform waarop het NMC draait.

### Open besluiten

* Welke partij bij Logius de beheerder van het NMC is in de zin van besluit 11, en wie een rotatie mag starten.
* Of we de gebruiker en het wachtwoord van PostgreSQL en de logboekopslag periodiek willen roteren. Zo ja, dan volgt het NMC het platform als dat deze gegevens roteert. Anders wisselt het NMC tussen twee gebruikers met dezelfde rechten: het wachtwoord van de ongebruikte gebruiker wijzigen en het NMC daarmee uitrollen. Bij een lek geldt besluit 10, ook zonder periodieke rotatie.
* Of de termijnen in besluit 12 passen bij het cryptografiebeleid van Logius.
* Hoe het eigen deel en het toegangsbeleid uit besluit 2 worden ingericht in een secretsvoorziening die het NMC met NotifyNL deelt.
* Via welk kanaal het NMC en NotifyNL, en het NMC en de CHS, een callback-token uitwisselen (besluit 3).

### Buiten deze beslissing

* Welke secretsvoorziening een platform biedt en hoe de secrets daaruit in de pod komen.
* Uitgifte en vernieuwing van certificaten (ADR 0032 en ADR 0034).
* De secrets van andere MOZa-backendsystemen.

## Verwijzingen

* [notificatiedocs §14 Productiegereedheid](../notificatiedocs/14-productiegereedheid.md)
* [Baseline Informatiebeveiliging Overheid 2 (BIO2)](https://github.com/MinBZK/Baseline-Informatiebeveiliging-Overheid): overheidsmaatregelen voor cryptografie en sleutelbeheer
* [RFC 7517 JSON Web Key (JWK)](https://www.rfc-editor.org/rfc/rfc7517): de JWKS met meer dan één sleutel
