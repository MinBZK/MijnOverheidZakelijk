# 34. mTLS tussen het NMC en NotifyNL

Datum: 2026-11-16

## Status

Proposed

## Gerelateerde ADRs

* [ADR 0002 Notify Onderzoek](0002-notify-onderzoek.md): NotifyNL als verzendkanaal.
* [ADR 0024 Georkestreerde state machine met eventlog](0024-georkestreerde-state-machine-met-eventlog.md): de twee koppelingen met NotifyNL en hun authenticatie met een JWT en een bearer-token. Deze ADR vervangt de zin "De authenticatie richting NotifyNL is een JWT, geen mTLS" uit de Consequences van ADR 0024.
* [ADR 0025 Productiegereedheid van MOZa-backendsystemen](0025-productiegereedheid-backendsystemen.md): besluit 5 (naast de inway geen eigen publiek bereikbaar endpoint), besluit 10 (BIO-toetsing als formele toets). Volgens besluit 5 is FSC binnen één dienst niet nodig zolang de onderdelen in hetzelfde cluster draaien; draaien ze in verschillende clusters, dan wordt dat opnieuw bekeken. Deze ADR doet dat voor het NMC en NotifyNL.
* [ADR 0027 Koppelingen van het Notificatie Management Component](0027-koppelingen-van-het-nmc.md): de koppelingen 2 en 3 met NotifyNL.
* [ADR 0029 FSC-ontsluiting van het NMC via internet](0029-fsc-ontsluiting-nmc-via-internet.md): het netwerk telt niet als beveiligingsmaatregel.
* [ADR 0032 Beheer van TLS-certificaten](0032-acme-voor-certificaatbeheer.md): cert-manager voor uitgifte en vernieuwing van certificaten, en de bewaking van vervaldata.

## Context

Het Notificatie Management Component (NMC) heeft twee koppelingen met NotifyNL (ADR 0024):

* **Uitgaand.** Het NMC roept de REST-API van NotifyNL aan om een e-mail te versturen, op `reference` te zoeken en de afleverstatus op te vragen. Elke aanroep draagt een JWT die het NMC ondertekent met het secret uit de API-key van de NotifyNL-service.
* **Inkomend.** NotifyNL meldt elke statuswijziging als delivery receipt op de Afleverstatus-callback van het NMC, met een bearer-token dat bij NotifyNL is geregistreerd.

Over beide koppelingen lopen persoonsgegevens. Bij het verzenden zijn dat het e-mailadres van de ontvanger en de waarden voor de personalisation, die vrije inhoud van de dienstverlener zijn. De delivery receipt bevat het e-mailadres. Een identificerend nummer zoals het BSN stuurt het NMC niet als eigen veld naar NotifyNL.

Zonder mTLS blijkt alleen uit de JWT en het bearer-token wie de aanroeper is. Een gelekt secret is dan genoeg om zich als het NMC of als NotifyNL voor te doen.
Voor de landing in productie is het uitgangspunt dat verbindingen waarover persoonsgegevens lopen met mTLS zijn beveiligd: beide kanten tonen in de TLS-handshake een certificaat. De BIO-toetsing uit ADR 0025 is daarop de formele toets. Op de API van NotifyNL kan mTLS voor inkomend verkeer worden ingeschakeld.

NotifyNL draait op het platform van Logius, het NMC daarbuiten. Het verkeer tussen beide loopt over internet: het NMC roept het publieke adres van NotifyNL aan, en de Afleverstatus-callback is een pad van het NMC dat vanaf internet bereikbaar is.

De koppelingen met NotifyNL zijn geen Digikoppeling-koppelvlak; NotifyNL biedt de GOV.UK Notify API. Het voorschrift van Digikoppeling om PKIoverheid-certificaten te gebruiken (TLS001, PKI005) geldt hier dus niet. De BIO schrijft voor verkeer tussen systemen geen soort certificaat voor. De BIO vraagt wel dat het sleutelbeheer is belegd, dat beide partijen hun afspraken over cryptografie vastleggen en dat de sterkte van de cryptografie de adviezen van het NCSC volgt.

De callback van NotifyNL kent twee instellingen: een URL en een bearer-token. Een clientcertificaat op de callback hoort niet bij de standaardfunctionaliteit van GOV.UK Notify. Het beheerteam van NotifyNL kan het meesturen van dat certificaat voor het NMC inschakelen.

## Decision

Het NMC en NotifyNL communiceren in beide richtingen over mTLS.

1. **Uitgaand toont het NMC een clientcertificaat.** Het NMC valideert het bestaande servercertificaat van NotifyNL op keten en hostname.
2. **Inkomend eist het NMC een clientcertificaat van NotifyNL.** Een verzoek op het callback-pad zonder geldig clientcertificaat van NotifyNL wordt geweigerd.3. **Het clientcertificaat van het NMC komt van een eigen CA die cert-manager in het cluster van het NMC beheert.** De CA geeft alleen het clientcertificaat van het NMC uit. De certificaten van NotifyNL komen van NotifyNL zelf. cert-manager vernieuwt het clientcertificaat automatisch, met een korte looptijd. Het NMC deelt alleen het CA-certificaat met NotifyNL.
4. **Het NMC controleert de keten en het subject.** Het clientcertificaat op de callback moet teruggaan op het CA-certificaat dat het NMC van NotifyNL heeft ontvangen en het subject van NotifyNL dragen. Alleen de keten controleren is onvoldoende, omdat dan elk certificaat onder dat CA-certificaat wordt geaccepteerd.
5. **mTLS komt bovenop de bestaande authenticatie.** De JWT op de uitgaande aanroepen en het bearer-token op de callback blijven. De JWT bepaalt bij NotifyNL namens welke service en met welke API-key wordt verzonden; mTLS stelt vast welk systeem de verbinding opzet.
6. **Het verkeer loopt rechtstreeks tussen het NMC en NotifyNL**, zonder FSC.

### Technische oplossingen

| Onderdeel | Oplossing |
|---|---|
| Clientcertificaat van het NMC | De REST-client naar NotifyNL gebruikt de benoemde TLS-configuratie `notify` van Quarkus. Die krijgt een key store met het clientcertificaat en de private sleutel, en een trust store waartegen het servercertificaat van NotifyNL wordt gevalideerd. |
| Eigen CA | Een `Issuer` van cert-manager in het cluster van het NMC, met een eigen CA-certificaat. De private sleutel van de CA is een secret. Het CA-certificaat heeft een lange, vast ingestelde looptijd en wordt niet automatisch vervangen. |
| Certificaten en sleutels van het NMC | cert-manager schrijft het clientcertificaat en de private sleutel als secret weg; het NMC leest ze daaruit. Het servercertificaat op de hostname van het NMC is het certificaat uit ADR 0032. |
| Uitwisseling van CA-certificaten | Het NMC levert het CA-certificaat van de eigen CA aan NotifyNL en neemt het CA-certificaat van NotifyNL op in de trust store voor de callback. Dat gebeurt eenmalig, en opnieuw als een CA wordt vervangen. Private sleutels verlaten het eigen cluster niet. |
| Clientcertificaat op de callback | De component die TLS voor het NMC beëindigt, vraagt een clientcertificaat, valideert de keten tegen het CA-certificaat dat het NMC van NotifyNL heeft ontvangen, controleert het subject en stuurt een verzoek op het callback-pad alleen dan door naar het NMC. Het callback-pad van het NMC is alleen via die component bereikbaar. |
| Adres van de callback | De callback staat op dezelfde hostname als de overige paden van het NMC, op een eigen pad. Het clientcertificaat wordt in de TLS-handshake gevraagd, voordat het pad van het verzoek bekend is; de eis dat het er is, geldt alleen op het callback-pad. |
| Vernieuwing | cert-manager vernieuwt de certificaten automatisch vóór de vervaldatum, met een nieuw sleutelpaar. Het NMC laadt een vernieuwd certificaat zonder herstart (`reload-period` van de TLS-configuratie). De controle op het subject in plaats van op één vast certificaat maakt dat een vernieuwd certificaat zonder wijziging aan de andere kant wordt geaccepteerd. |

## Alternatieven

### FSC in beide richtingen

NotifyNL zou als service op een FSC-inway staan en het NMC zou via een outway aanroepen; voor de delivery receipts andersom. FSC levert mTLS met PKIoverheid-certificaten en sluit aan op besluit 5 uit ADR 0025.

Niet gekozen. FSC is de ontsluiting naar afnemers van een backendsysteem. Het NMC en NotifyNL vormen samen de Notificatiedienst; aan elke kant van deze koppeling staat precies één systeem. FSC vraagt hier per richting een inway, een outway en een contract, en maakt NotifyNL afhankelijk van een eigen outway om delivery receipts te kunnen afleveren, terwijl de callback van NotifyNL alleen een URL en een bearer-token kent. Daar staat geen autorisatie tegenover die het clientcertificaat met de subjectcontrole niet al geeft.

## Consequences

* De authenticatie van beide koppelingen steunt op twee factoren: het certificaat op de verbinding en het secret in het verzoek. Een gelekte API-key of een gelekt callback-token is zonder de private sleutel niet bruikbaar.
* Het verkeer tussen het NMC en NotifyNL loopt niet over FSC, ook nu ze in verschillende clusters draaien (ADR 0025, besluit 5).
* Er komt een eigen CA bij. Wie de private sleutel van die CA beheert, wordt vastgelegd in het cryptografiebeleid, zoals de BIO vraagt. De vervaldata van de CA en van de certificaten vallen onder de bewaking uit ADR 0032.
* De koppeling hangt af van cert-manager op het platform en van de uitwisseling van CA-certificaten met het beheerteam van NotifyNL.
* Een verlopen of geweigerd certificaat stopt het verzenden en de delivery receipts tegelijk. Het NMC behandelt dat als een storing bij NotifyNL: de verzendtaken wachten en worden hervat, en de Afleverstatus-navraag haalt de statussen op van pogingen waarvoor geen receipt is binnengekomen.
* Een verzoek dat om het clientcertificaat wordt geweigerd, bereikt het NMC niet en telt dus niet mee in de metriek voor afgewezen receipts. De component die TLS beëindigt, levert die signalering.
* Wordt de CA vervangen of verandert een subject, dan moet de andere kant haar controle aanpassen voordat het nieuwe certificaat in gebruik gaat.
### Buiten deze beslissing

* Welke certificaten de omgevingen buiten productie gebruiken.
* Welke component TLS voor het NMC beëindigt.
* mTLS op de overige koppelingen van het NMC.

## Verwijzingen

* [notificatiedocs §06 Software architectuur](../notificatiedocs/06-software-architectuur.md)
* [notificatiedocs §14 Productiegereedheid](../notificatiedocs/14-productiegereedheid.md)
* [Digikoppeling Beveiligingstandaarden en voorschriften 3.0.1](https://gitdocumentatie.logius.nl/publicatie/dk/beveilig/3.0.1/): TLS001 en PKI005
* [Baseline Informatiebeveiliging Overheid 2 (BIO2)](https://github.com/MinBZK/Baseline-Informatiebeveiliging-Overheid): overheidsmaatregelen voor cryptografie
* [cert-manager CA issuer](https://cert-manager.io/docs/configuration/ca/): certificaten uit een eigen CA
* [GOV.UK Notify REST API](https://docs.notifications.service.gov.uk/rest-api.html): authenticatie en callbacks
* [Quarkus TLS registry](https://quarkus.io/guides/tls-registry-reference): benoemde TLS-configuraties met key store en trust store
* [FSC, Federated Service Connectivity](https://fsc-standaard.nl/): inway, outway en contracten
