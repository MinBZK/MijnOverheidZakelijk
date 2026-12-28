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
De een berekende de uitkomst met de regels uit het script van de beslisboom (17-12-2026), de ander klikte de beslisboom door op de website (23-12-2026).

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

| Groep | Standaarden |
|---|---|
| API en koppelingen | REST-API Design Rules, OpenAPI Specification, NL GOV Assurance profile for OAuth 2.0, NL GOV profile for CloudEvents, Digikoppeling |
| E-mail | DKIM, DMARC, SPF, STARTTLS en DANE |
| Web en internet | HTTPS en HSTS, TLS, ACME, DNSSEC, IPv6, RPKI, security.txt |
| Beveiliging | NEN-ISO/IEC 27001, NEN-ISO/IEC 27002, SAML |
| Documenten en toegankelijkheid | PDF (NEN-ISO), Digitoegankelijk (EN 301 549 met WCAG 2.1) |

**2. Berichtformaat: het NL GOV profile for CloudEvents.**
De beslisboom bevestigt de keuze uit ADR 0020 en de toets in #1206.

**3. Authenticatie van systemen: Digikoppeling (via FSC) en het NL GOV Assurance profile for OAuth 2.0 gelden allebei.**
De beslisboom bevestigt de standaarden uit ADR 0024. FSC staat niet apart op de lijst, maar is verplicht binnen het REST-API-profiel van Digikoppeling.

**4. Inloggen van gebruikers: de beslisboom wijst SAML aan, maar deze ADR kiest nog niet.**
De standaard 'Authenticatie-standaarden (OpenID.NLGov en SAML)' komt niet uit de beslisboom, omdat er geen specifieke vraag bij hoort.
Dat lijkt een fout in de beslisboom. OpenID.NLGov blijft daarom een optie, ook omdat ADR 0006 uitgaat van OpenID Connect.

**5. Voldoet de dienst niet aan een standaard, dan leggen we vast waarom, of maken we een ticket om het op te lossen.**

### Nog te besluiten

* Is het OAuth2-token uit ADR 0024 nodig naast het FSC-token? Het NMC controleert nu alleen het FSC-token.
* Wordt het SAML of OpenID.NLGov voor inloggen in het NMC-portaal en de beheerwebsite van NotifyNL?

## Consequences

* De lijst is breder dan de drie standaarden uit #1206. Ook e-mail, inloggen, beveiliging en documenten moeten worden getoetst.
* Een eerste toets (23-12-2026, door AI) geeft: 5 voldoet, 11 deels, 3 nog niet en 2 uitzoeken. Dev en Logius moeten die uitkomst nog controleren.
* NotifyNL is daarbij gemeten op `notifynl.nl`. Dat is de versie van Worth. Ook de code van NotifyNL is bij Worth bekeken.
  Het NMC gebruikt NotifyNL van Logius op de LPC. Daar kunnen de instellingen anders zijn.
* De contactherstelservice (CHS) is nog niet getoetst op deze standaarden.
* Verandert de dienst, bijvoorbeeld door een nieuw kanaal, of verandert de lijst van het Forum? Dan moet de beslisboom opnieuw worden doorlopen.

## Verwijzingen

* [Beslisboom Open Standaarden, Forum Standaardisatie](https://www.forumstandaardisatie.nl/beslisboom/beslisboom-open-standaarden) (gegevens opgehaald op 17-12-2026)
* [Lijst met verplichte open standaarden](https://www.forumstandaardisatie.nl/open-standaarden/verplicht)
* [Volledige uitwerking en vergelijking](https://toon.rijks.app/notificatiedienst/open-standaarden/)
* [#1208 Doorlopen beslisboom open standaarden](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1208)
* [#1206 Toets van de NMC-API](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1206)
