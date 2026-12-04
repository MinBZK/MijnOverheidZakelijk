# 26. Naamgevingsconventie voor domeinen en hostnamen van overheidsbrede diensten waar MOZa aan werkt

Datum: 2026-10-29

## Status

Proposed

## Gerelateerde ADRs

* [ADR 0016 Centrale beveiligingsconfiguratie domein en webtoegang](0016-centrale-beveiligingsconfiguratie-domein-en-webtoegang.md): SPF, DMARC, CAA en de centrale security headers. Dezelfde regels gelden voor de namen die volgens deze conventie worden uitgegeven.
* [ADR 0017 Inrichting testen MOZa](0017-Inrichting-testen-MOZa.md): minimaal een acceptatieomgeving vóór productie. Deze ADR geeft die omgevingen een adres.
* [ADR 0025 Productiegereedheid van MOZa-backendsystemen](0025-productiegereedheid-backendsystemen.md): of een domein bij Min AZ gemeld moet worden is daar een open besluit.

## Context

### Aanleiding

MOZa werkt mee aan overheidsbrede diensten, zoals de Notificatiedienst die samen met Logius binnen het programma OBIS wordt neergezet. Partijen die op zo'n dienst aansluiten leggen de adressen vast in hun eigen configuratie. Die adressen moeten daarom van de overheid zijn, blijven bestaan en de dienst herkenbaar benoemen. De Notificatiedienst is de eerste van deze diensten die richting productie gaat en heeft nog geen domeinnaam. MOZa heeft nog niet vastgelegd hoe wij de domeinen en hostnamen van deze diensten opbouwen. Deze ADR beschrijft onze zienswijze daarop, die wij toepassen op de diensten waar wij aan werken.

Een domein of subdomein aanvragen kost doorlooptijd en hangt af van andere partijen. Met een conventie staat vooraf vast welke namen nodig zijn: het subdomein wordt één keer aangevraagd en elke volgende dienst krijgt daaronder een eigen label, zonder nieuwe aanvraag.

### Domeinbeleid

Het [Internetdomeinbeleid Rijksoverheid](https://digitaleoverheid.nl/html/internetdomeinbeleid-rijksoverheid.html) wil het aantal domeinnamen beperken en vraagt om waar mogelijk een bestaand overheidsbreed domein te hergebruiken. Een eigen domein per dienst past daar niet in. De diensten komen daarom onder één gedeeld subdomein, dat zelf onder een bestaand overheidsdomein hangt.

Voor één herkenbare overheidsextensie ligt een principebesluit voor `.gov.nl` ([Verzamelbrief Digitalisering, 22 december 2023](https://zoek.officielebekendmakingen.nl/kst-26643-1112.html)). Een definitief besluit en een ingangsdatum zijn er nog niet: de [Kamerbrief van 16 juni 2026](https://zoek.officielebekendmakingen.nl/kst-26643-1521.html) kondigt eerst een programmavoorstel aan. De [impactanalyse](https://www.tweedekamer.nl/downloads/document?id=2026D29992) bij die brief adviseert vast te houden aan `.gov.nl` en noemt delegatie van subdomeinen (zoals `digid.gov.nl`). Onder `.gov.nl` worden nu nog geen namen uitgegeven.

De naam van het gedeelde subdomein wordt nog gekozen; `overheidsapps` en `obis` zijn de eerste kandidaten. In deze ADR staat `<subdomein>` voor die naam en `<dienst>` voor het label van een dienst.

### Opties in volgorde van voorkeur

| Optie | Hoofdnaam van een dienst | Beoordeling |
| :---- | :----------------------- | :---------- |
| 1. Subdomein onder `.gov.nl` | `<dienst>.<subdomein>.gov.nl` | Sluit aan op het principebesluit. Nu nog niet te krijgen, zonder bekende datum. |
| 2. Subdomein onder `overheid.nl` | `<dienst>.<subdomein>.overheid.nl` | Mogelijk: bestaand overheidsbreed domein van Logius. Niet wenselijk, omdat het afwijkt van het principebesluit voor `.gov.nl`. |
| 3. Subdomein onder `rijksapps.nl` | `<dienst>.<subdomein>.rijksapps.nl` | Ook hergebruik van een bestaand overheidsdomein. Alleen als optie 2 afvalt. |
| 4. Eigen `.nl`-domein | `<dienst>.<eigen domein>` | Voegt een domein toe, terwijl het beleid het aantal wil beperken. Alleen als optie 3 afvalt, en dan voor meer dan één dienst. |

## Besluit

Voorgesteld wordt dat MOZa één naamgevingsconventie hanteert voor de overheidsbrede diensten waar wij aan werken, te beginnen met de Notificatiedienst.

1. **Domein.** De opties worden in volgorde van voorkeur afgewerkt; de eerste haalbare optie wordt het domein. Eerst wordt uitgezocht of en wanneer `<subdomein>.gov.nl` mogelijk is. Kan dat niet op tijd, dan volgt `<subdomein>.overheid.nl` (aanvraag bij Logius), daarna `<subdomein>.rijksapps.nl` en als laatste één eigen `.nl`-domein via de Dienst Publiek en Communicatie (DPC). Er wordt geen domein voor één dienst alleen geregistreerd.

2. **Naamschema.** Voor elke dienst geldt:

   `[<omgeving>.]<dienst>.<subdomein>.<domein>`

   * `<dienst>` is de naam van de dienst, in kleine letters en zonder spaties.
   * Productie heeft geen omgevingslabel. De andere omgevingen krijgen `tst`, `acc` of `preprod` ervoor.
   * Het schema blijft hetzelfde, welke optie het domein ook wordt.

3. **Toepassing per dienst.** Voor elke dienst waar wij aan werken leggen wij in de documentatie van die dienst vast welke hostnamen zij volgens deze conventie krijgt, met een verwijzing naar deze ADR. Daarvoor is geen nieuw besluit nodig. De Notificatiedienst is de eerste.

4. **Overstap naar `.gov.nl`.** Wordt eerst een andere optie gekozen en komt `.gov.nl` later beschikbaar, dan wordt `<dienst>.<subdomein>.gov.nl` de hoofdnaam. De oude naam blijft als alias bestaan zolang aansluitende partijen ernaar verwijzen.

## Gevolgen

* Bij optie 1, 2 of 3 komt er geen nieuwe domeinnaam bij; latere diensten krijgen een label onder hetzelfde subdomein.
* Aansluitende partijen zien per dienst één naam, opgebouwd volgens hetzelfde schema.
* Tot de naam van het subdomein is gekozen en het domein is toegekend, worden geen adressen bij aansluitende partijen vastgelegd.
* Bij optie 2 of 3 wordt met de houder van het domein afgesproken wie de records onder het subdomein beheert en of de zone wordt gedelegeerd.
* Bij optie 4 komt er een nieuw domein bij, met eigen registratie, DNS-zone, DNSSEC, SPF, DMARC en CAA, en een plek in de periodieke internet.nl-controle uit ADR 0016.
* Labels als `preprod` worden in hostnamen altijd zo gespeld, omdat ze letterlijk in de configuratie van aansluitende partijen terugkomen.

### Buiten deze beslissing

* Hoe de bestaande adressen onder `mijnoverheidzakelijk.nl` zich tot deze conventie verhouden.
* De adressen van de ontwikkel- en previewomgevingen op ZAD; die volgen het patroon van het platform (zie [Deployment](../docs/10-deployment.md)).
* Op welk platform de omgevingen draaien, certificaten en toegangsbeperkingen per omgeving.
* Of de naam bij Min AZ gemeld moet worden: het open besluit uit ADR 0025 geldt ook hier.

## Verwijzingen

* [Verzamelbrief Digitalisering, 22 december 2023 (Kamerstuk 26 643, nr. 1112)](https://zoek.officielebekendmakingen.nl/kst-26643-1112.html): principebesluit voor `.gov.nl`
* [Kamerbrief uniforme domeinnaamextensie, 16 juni 2026 (Kamerstuk 26 643, nr. 1521)](https://zoek.officielebekendmakingen.nl/kst-26643-1521.html): stand van zaken en vervolgstappen
* [Rapport impactanalyse uniforme domeinnaamextensie (bijlage bij de Kamerbrief van 16 juni 2026)](https://www.tweedekamer.nl/downloads/document?id=2026D29992): advies `.gov.nl`, delegatie van subdomeinen
* [Internetdomeinbeleid Rijksoverheid](https://digitaleoverheid.nl/html/internetdomeinbeleid-rijksoverheid.html): hergebruik van een bestaand overheidsbreed domein gaat vóór een nieuw domein
* [Register Internetdomeinen Overheid: `overheid.nl`](https://organisaties.overheid.nl/domeinen/71428/Logius/domeinnaamregistratie/29606579/overheid.nl): Logius als houder van `overheid.nl`
* [Dienst Publiek en Communicatie](https://organisaties.overheid.nl/domeinen/94546/Dienst_Publiek_en_Communicatie): registrar van domeinnamen van de Rijksoverheid
