# Productiegereedheid van de NMC

Stand per 2026-12-01. Dit document wordt bijgewerkt zolang de stories lopen.

Dit document past [ADR 0025 Productiegereedheid van MOZa-backendsystemen](https://docs.mijnoverheidzakelijk.nl/main/decisions/25/) toe op de Notificatie Management Component (NMC). Per besluit uit die ADR staat hier wat de NMC ermee doet, in welke story en met welke status. De NMC gaat naar productie, maar voorlopig niet op de LPC: productie op de LPC ligt stil. Punten die alleen voor de LPC gelden, staan daarom op *Geparkeerd (LPC)*. Tot nu toe draait de NMC alleen op ZAD, als preview per pull request en als `stable`-omgeving op `main`.

Het ontwerp van de NMC zelf staat in [ADR 0024](https://docs.mijnoverheidzakelijk.nl/main/decisions/24/).

## Functionele scope voor de eerste productierelease

Bij **decentrale regie** levert de DV het contactadres zelf mee; bij **centrale regie** levert de DV een identificatie (KVK-nummer of BSN) en zoekt de NMC het contactadres op bij de Profielservice.

| Onderdeel | In de eerste release? | Toelichting | Story |
| --- | --- | --- | --- |
| Decentrale regie | Ja | De OMC van een DV levert de notificatie met contactgegevens aan bij de NMC (ADR 0021) | |
| Centrale regie | Nee | Hangt af van Contactherstel en de Templating Service | |
| Aanname, verzending en receiptverwerking | Ja | Volgens ADR 0024 | [#1150](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1150) |
| Herverzending | Ja | Eén herverzending na een `temporary-failure` of `technical-failure` (ADR 0024) | [#1160](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1160) |
| Cursorfeed | Ja | DV's zonder webhook volgen de status via de feed (ADR 0024 §5) | [#1161](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1161) |
| Webhook | Ja | Optioneel per DV, geregistreerd bij onboarding (ADR 0024 §5) | [#1162](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1162) |
| Status-query | Ja | Aanvulling op de feed om één notificatie direct op te vragen | [#904](https://github.com/MinBZK/MijnOverheidZakelijk/issues/904) |
| Contactherstel | Nee | | |
| Koppeling Templating Service | Nee | De NMC gebruikt vaste NotifyNL-template-ID's | |

## Open besluiten voor de NMC

| Besluit | Waarom open | Story |
| --- | --- | --- |
| Domeinnaam | Volgt de naamgevingsconventie uit [ADR 0026](../decisions/0026-naamgevingsconventie-domeinen-en-hostnamen.md). Open tot de naam van het gedeelde subdomein is gekozen en het domein is toegekend; eerst wordt uitgezocht of `.gov.nl` mogelijk is. De hostnamen staan onder "Hostnamen" | [#1148](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1148) |
| Valt de NMC onder de Cyberbeveiligingswet? | Vraagt juridische/compliance-input (besluit 13) | [#1202](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1202) |
| Wie besluit tot rollback | ADR 0022 legt de mechaniek vast, niet wie besluit en binnen welke termijn (besluit 24) | [#1249](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1249) |
| RTO en RPO | Bepalen de back-upfrequentie en de herstelvoorzieningen (besluit 10) | [#1170](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1170) |

## Hostnamen

Volgens [ADR 0026](../decisions/0026-naamgevingsconventie-domeinen-en-hostnamen.md) krijgt de NMC het label `notificatiedienst`. Dit zijn de adressen waaronder de Inway de NMC ontsluit ([ADR 0025](../decisions/0025-productiegereedheid-backendsystemen.md), besluit 5). `<subdomein>` en `<domein>` liggen nog niet vast. Of de testomgeving ook onder dit domein draait, is nog open.

| Omgeving | Hostnaam |
| --- | --- |
| test | `tst.notificatiedienst.<subdomein>.<domein>` |
| acceptatie | `acc.notificatiedienst.<subdomein>.<domein>` |
| pre-productie | `preprod.notificatiedienst.<subdomein>.<domein>` |
| productie | `notificatiedienst.<subdomein>.<domein>` |

## Uitwerking per besluit

**Legenda**

- **Aanwezig**: bestaande CI-checks, code of documentatie dekken dit al
- **Actie nodig**: moet nog gebeuren of belegd worden vóór productie
- **Besluit nodig**: vraagt een keuze, zie *Open besluiten*
- **Bij Logius**: wordt door Logius opgepakt; de NMC levert input
- **Geparkeerd (LPC)**: geldt alleen voor de LPC en wacht tot productie op de LPC weer doorgaat
- **Niet van toepassing**: vervalt op grond van het besluit; de story kan in refinement worden afgesloten

### Toepasbaarheid

| Besluit | Item | Status | Toelichting | Story |
| --- | --- | --- | --- | --- |
| 1 | Eisen voor een browser-UI | Niet van toepassing | Swagger UI staat aan in alle deployments in de ZAD-projecten van de NMC (`-Dquarkus.swagger-ui.always-include=true`) | |
| 3 | DPIA | Bij Logius | Op niveau van de Notificatiedienst | [#1204](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1204) |
| 3 | Verwerkersovereenkomsten, verwerkingsregister, betrokkenenrechten | Bij Logius | Wacht op de DPIA van de Notificatiedienst | [#1205](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1205) |
| 3 | Operational readiness / incident-runbook | Besluit nodig | Wie dit levert (en of het al voor pre-productie nodig is), is een open besluit in ADR 0025 | [#844](https://github.com/MinBZK/MijnOverheidZakelijk/issues/844) |

### Hosting en ontsluiting

| Besluit | Item | Status | Toelichting | Story |
| --- | --- | --- | --- | --- |
| 4 | Hostingplatform | Aanwezig | Productie op de LPC ligt voorlopig stil; dat geldt niet voor de productie-uitrol van de NMC zelf | |
| 4 | LPC-onboarding | Geparkeerd (LPC) | Gitlab-project, Harbor, namespace, Vault-tenant, managed Postgres. Eerste teamlid heeft toegang tot GitLab en Harbor, Vault nog te verifiëren; overige teamleden zijn bezig | [#961](https://github.com/MinBZK/MijnOverheidZakelijk/issues/961) |
| 4, 5 | Opname in LPC-loadbalancer & hosting-allowlist | Geparkeerd (LPC) | In refinement: wat blijft nodig nu de NMC alleen via de FSC-Inway bereikbaar is? | [#1165](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1165) |
| 5 | Verkeer met NotifyNL | Actie nodig | De NMC en NotifyNL zijn onderdelen van de Notificatiedienst, maar draaien in verschillende clusters. Het verkeer loopt daarom rechtstreeks over internet, zonder FSC, met mTLS in beide richtingen bovenop de JWT en het bearer-token ([ADR 0034](https://docs.mijnoverheidzakelijk.nl/main/decisions/34/)). De receipt-callback is daardoor een publiek endpoint naast de Inway | [#1583](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1583) |
| 5 | Domein melden bij Min AZ | Besluit nodig | Te onderzoeken (BA); open besluit in ADR 0025 | [#1149](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1149) |
| 6 | DV/OV-certificaat | Niet van toepassing | | [#1167](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1167) |
| 6 | internet.nl-test | Actie nodig | Op het Inway-adres van de NMC (productie onder Hostnamen), zodra dat er is (#1148) | [#866](https://github.com/MinBZK/MijnOverheidZakelijk/issues/866) |
| 6 | SSL Labs-test | Actie nodig | Op het Inway-adres van de NMC (productie onder Hostnamen), zodra dat er is (#1148) | [#1168](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1168) |
| 6 | `security.txt` | Niet van toepassing | Melden loopt via de `SECURITY.md` van MinBZK. Het bestand staat nu nog in de code (`.well-known/security.txt`) | |
| 7 | Response headers | Actie nodig | Headers uit de API Design Rules, in de applicatie. HSTS ook: via FSC zetten de outway en de inway hem niet. De JWKS wijkt bewust af van `no-store` | [#1172](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1172) |
| 8 | Herleidbaarheid aanroeper | Actie nodig | Nagaan wat Inway en LPC-gateways doorgeven. LDV staat in de ZAD-projecten van de NMC nog uit (`LOGBOEKDATAVERWERKING_ENABLED=false`) | [#1169](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1169) |

### Beveiliging

| Besluit | Item | Status | Toelichting | Story |
| --- | --- | --- | --- | --- |
| 9 | SAST, Dependabot, Scorecard | Aanwezig | CodeQL op elke PR/push; daarnaast ClusterFuzzLite | |
| 9 | DAST | Actie nodig | Nachtelijke ZAP API-scan. Een geslaagde POST verstuurt een echte e-mail via NotifyNL; de scan moet dat voorkomen | [#1171](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1171) |
| 10 | BIO-toetsing, pentest en continuïteit | Actie nodig | Inclusief back-up en geteste restore van de managed Postgres | [#1170](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1170) |
| 11 | Idempotency-Key | Actie nodig | Op `POST /centraal/notificaties` en `/decentraal/notificaties` | [#1174](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1174) |
| 12 | SSRF-bescherming webhook | Actie nodig | De webhook wordt per DV bij onboarding geregistreerd (ADR 0024 §5); een aanroep bevat geen URL meer. `WebhookUrlValidator` weigert interne adressen op vorm; de controle op het moment van verbinden ontbreekt nog | [#1049](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1049) |
| 13 | Cyberbeveiligingswet | Besluit nodig | | [#1202](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1202) |
| 14 | Secretsbeheer & rotatie | Actie nodig | `notify.api-key`, `notify.callback.bearer-token`, `hash.pepper`, KEK-versies en de webhook-JWT-sleutel staan nu handmatig in ZAD Operations Manager. De KEK-rotatie (#1155) dient als model | [#1209](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1209) |

### Privacy

| Besluit | Item | Status | Toelichting | Story |
| --- | --- | --- | --- | --- |
| 15 | Retentie en wissen | Aanwezig | De retentiejob uit #757 is vervangen door de wistaak en onderhoudstaak uit ADR 0024: wissen van de sleutel per notificatie, en opruimen van het eventlog na de bewaartermijn van het afleverbewijs | [#1163](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1163) |
| 16 | Verwerkingslogging (LDV) | Actie nodig | Taakhandlers buiten een REST-request loggen nog niet naar LDV (ADR 0024 §10) | [#962](https://github.com/MinBZK/MijnOverheidZakelijk/issues/962) |

### Open standaarden en authenticatie

| Besluit | Item | Status | Toelichting | Story |
| --- | --- | --- | --- | --- |
| 17 | Pas-toe-of-leg-uit-toets | Actie nodig | Inclusief het NL GOV CloudEvents-profiel; ADR 0024 zet `subject` op de notificatie-id | [#1206](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1206) |
| 17 | Beslisboom open standaarden | Actie nodig | | [#1208](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1208) |
| 18 | Authenticatie en autorisatie van DV's | Actie nodig | Besloten in ADR 0024 §9: OAuth2-toegangstoken volgens het NL GOV Assurance profile, uitgegeven door de IAM-gateway van MOZa, met het OIN van de DV als claim. Nog niet geïmplementeerd | [#880](https://github.com/MinBZK/MijnOverheidZakelijk/issues/880) |
| 19 | OpenAPI op `/openapi.json` | Actie nodig | Nu nog op `/q/openapi` | [#1207](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1207) |

### Operationele gereedheid

| Besluit | Item | Status | Toelichting | Story |
| --- | --- | --- | --- | --- |
| 20 | Rate limiting | Actie nodig | Dagquotum per DV en feedlimiet bestaan al, nog zonder `Retry-After` | [#1247](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1247) |
| 21 | Load-/performancetest | Actie nodig | Workloadmodel: piek van 2,2 miljoen notificaties van één DV per maand, af te voeren binnen vijf werkdagen, met eerlijke verdeling over DV's. Of het platform de performancetest overneemt, is nog open | [#1248](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1248) |
| 22 | Observability / alerting | Actie nodig | Grafana is beschikbaar op de LPC, niet op ZAD | [#837](https://github.com/MinBZK/MijnOverheidZakelijk/issues/837) |
| 23 | Migratieveiligheid | Actie nodig | De breuk in de rollback bij de release van de 1150-stack is op 2026-09-28 geaccepteerd, tot de eerste release met echte notificaties | [#1246](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1246) |
| 24 | Rollback-besluit en escalatiepad | Besluit nodig | | [#1249](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1249) |
| 24 | Release-automatisering (pilot) | Actie nodig | De NMC is de pilotrepository voor ADR 0022 | [#1187](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1187) |
| 25 | Pipeline naar de LPC | Geparkeerd (LPC) | Route getest: kopieert het image op digest van GHCR naar Harbor van de LPC, zonder opnieuw te bouwen; beantwoordt ADR 0022 O1. Inrichting voor releases volgt | [#1199](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1199) |
