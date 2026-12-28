# 38. Open standaarden voor de notificatiedienst volgens de beslisboom van Forum Standaardisatie

Datum: 2026-12-28

> Concept. Dit document is gemaakt met ondersteuning van AI.

## Status

Proposed

## Gerelateerde ADR

* [ADR 0025 Productiegereedheid van MOZa-backendsystemen](0025-productiegereedheid-backendsystemen.md): besluit 17 vraagt om de beslisboom handmatig te doorlopen.

## Context

Op de lijst van Forum Standaardisatie staan open standaarden die voor de overheid verplicht zijn volgens 'pas toe of leg uit'.
De beslisboom van het Forum helpt bepalen welke daarvan waarschijnlijk gelden voor een voorziening.
Voor de notificatiedienst (NMC, NotifyNL en de koppelingen daartussen) was de beslisboom nog niet doorlopen.
Alleen de API van het NMC was getoetst, aan drie vooraf gekozen standaarden ([#1206](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1206)).

Twee collega's hebben de beslisboom los van elkaar ingevuld.
De een heeft de beslisboom automatisch laten doorlopen, met de regels uit het script van de beslisboom (17-12-2026).
De ander heeft de beslisboom zelf doorgeklikt op de website (23-12-2026).

### Gegeven antwoorden

| Stap | Antwoord |
|---|---|
| 1. Organisatie | Rijksoverheid |
| 2. Kanalen | Website of SaaS-applicatie; e-mail; tussen systemen |
| 3. Soort gegevens | Basisregistraties / overheidsgegevens; andere gegevens (aanname) |
| 4. Type gegevens | Gestructureerde berichten; documenten |
| 5. Beveiliging en privacy | Speelt een rol |

De antwoorden op de specifieke vragen staan in de [volledige uitwerking](https://toon.rijks.app/notificatiedienst/open-standaarden/) (inlog Rijk nodig).

### Verschillen tussen de twee toetsingen

Twintig standaarden stonden op beide lijsten. Zes standaarden verschilden. Die zijn samen als volgt beoordeeld:

| Standaard | Geldt? | Reden |
|---|---|---|
| NL GOV profile for CloudEvents | Ja | Het NMC meldt statuswijzigingen aan dienstverleners. |
| StUF | Nee | Uitwisseling met gemeenten gaat via REST en JSON over FSC. |
| SKOS | Nee | De dienst publiceert geen begrippenlijst. |
| NL-SBB | Nee | De begrippen van MOZa zijn documentatie, geen functie van de dienst. |
| ODF | Nee | Brieven gaan als pdf en e-mails komen uit vaste sjablonen. |
| AdES Baseline Profiles | Nee | Het NMC ondertekent een bericht (JWT), geen document. |

## Decision

**1. Deze 21 standaarden gelden als uitgangspunt voor de notificatiedienst.**
Voor OAuth 2.0 en SAML staat nog open hoe we ze toepassen, zie "Nog te besluiten".

| Groep | Standaarden |
|---|---|
| API en koppelingen | REST-API Design Rules, OpenAPI Specification, NL GOV Assurance profile for OAuth 2.0, NL GOV profile for CloudEvents, Digikoppeling |
| E-mail | DKIM, DMARC, SPF, STARTTLS en DANE |
| Web en internet | HTTPS en HSTS, TLS, ACME, DNSSEC, IPv6, RPKI, security.txt |
| Beveiliging | NEN-ISO/IEC 27001, NEN-ISO/IEC 27002, SAML |
| Documenten en toegankelijkheid | PDF (NEN-ISO), Digitoegankelijk (EN 301 549 met WCAG 2.1) |

**2. Berichtformaat: het NL GOV profile for CloudEvents.**
De beslisboom bevestigt de keuze uit ADR 0020 en de toets in #1206.

**3. Voldoet de dienst niet aan een standaard, dan leggen we vast waarom, of maken we een ticket om het op te lossen.**

### Nog te besluiten

Over authenticatie neemt deze ADR geen besluit.
De beslisboom wijst wel standaarden aan, maar daarmee is nog niet gekozen hoe we ze toepassen.

| Onderwerp | Wat zegt de beslisboom? | Wat is nog open? |
|---|---|---|
| Authenticatie van systemen | Digikoppeling en het NL GOV Assurance profile for OAuth 2.0 zijn waarschijnlijk relevant. FSC staat niet apart op de lijst, maar is verplicht binnen het REST-API-profiel van Digikoppeling. | ADR 0024 vraagt een OAuth2-token naast het FSC-token. Het NMC controleert nu alleen het FSC-token. Is het OAuth2-token ook nodig? |
| Inloggen van gebruikers | SAML is waarschijnlijk relevant. OpenID.NLGov komt niet uit de beslisboom, omdat er geen specifieke vraag bij hoort. Dat lijkt een fout in de beslisboom. | Wordt het SAML of OpenID.NLGov voor het NMC-portaal en de beheerwebsite van NotifyNL? ADR 0006 gaat uit van OpenID Connect. |

## Consequences

* De lijst is breder dan de drie standaarden uit #1206. Ook e-mail, inloggen, beveiliging en documenten moeten worden getoetst.
* De contactherstelservice (CHS) is nog niet getoetst op deze standaarden.
* Verandert de dienst, bijvoorbeeld door een nieuw kanaal, of verandert de lijst van het Forum? Dan moet de beslisboom opnieuw worden doorlopen.

### Stand op 23-12-2026

Dit is een eerste toets door AI. Dev en Logius moeten de uitkomst nog controleren.

| Voldoen we? | Standaarden |
|---|---|
| Voldoet (5) | OpenAPI Specification, NL GOV profile for CloudEvents, HTTPS en HSTS, ACME, RPKI |
| Deels (11) | REST-API Design Rules, Digikoppeling, SPF, DMARC, TLS, DNSSEC, IPv6, security.txt, NEN-ISO/IEC 27001, NEN-ISO/IEC 27002, Digitoegankelijk |
| Nog niet (3) | NL GOV Assurance profile for OAuth 2.0, STARTTLS en DANE, SAML |
| Uitzoeken (2) | DKIM, PDF (NEN-ISO) |

NotifyNL is daarbij gemeten op `notifynl.nl`. Dat is de versie van Worth. Ook de code van NotifyNL is bij Worth bekeken.
Het NMC gebruikt NotifyNL van Logius op de LPC. Daar kunnen de instellingen anders zijn.

Per standaard staat in de [volledige uitwerking](https://toon.rijks.app/notificatiedienst/open-standaarden/) wat er ontbreekt en welk ticket erbij hoort.

## Verwijzingen

* [Beslisboom Open Standaarden, Forum Standaardisatie](https://www.forumstandaardisatie.nl/beslisboom/beslisboom-open-standaarden) (gegevens opgehaald op 17-12-2026)
* [Lijst met verplichte open standaarden](https://www.forumstandaardisatie.nl/open-standaarden/verplicht)
* [Volledige uitwerking en vergelijking](https://toon.rijks.app/notificatiedienst/open-standaarden/)
* [#1208 Doorlopen beslisboom open standaarden](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1208)
* [#1206 Toets van de NMC-API](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1206)
