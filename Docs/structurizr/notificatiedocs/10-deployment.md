## Deployment

### Omgevingen

Productie komt op de Logius Private Cloud (LPC). Wat daarvoor nog nodig is, staat in [Productiegereedheid van de NMC](https://docs.mijnoverheidzakelijk.nl/main/notificatiedienst/sections/productiegereedheid-van-de-nmc/).

Voor ontwikkeling en test wordt ZAD (Rijks ICT Gilde) gebruikt, met component `nmcapi` in twee projecten:

| Project | Deployment | Bijgewerkt door |
|---|---|---|
| `nd-j7s` (ontwikkeling) | `pr-<nummer>` | Elke push naar een pull request; opgeruimd bij het sluiten daarvan |
| `nd-j7s` (ontwikkeling) | `latest` | Elke push naar `main` |
| `nt-8bl` (test) | `latest` | Elke push naar `main` |
| `nt-8bl` (test) | `pentest` | Handmatig, met het laatste image van `main` |

Een deployment verwijst naar een immutable image-digest en geldt pas als geslaagd wanneer `/q/health/ready` beschikbaar is. `latest` is de naam van de deployment en geen image-tag.

### Container image

Het image wordt met Jib gebouwd (basis `eclipse-temurin:25-jre`, non-root) en gepubliceerd naar de GitHub Container Registry: `ghcr.io/minbzk/moza-notificatiemanagementcomponent`. Een commit op `main` krijgt de tag `main-<sha7>`, een pull request de tag `pr-<nummer>`.

Voor de LPC kopieert een pipeline in LPC-GitLab het image van GHCR naar Harbor van de LPC, met dezelfde digest. Die route is met het image van de NMC getest. Gebruik daarvoor een `main-<sha7>`-tag of een releasetag: een `pr-<nummer>`-tag wordt bij elke push overschreven. Zie [Deployment](https://docs.mijnoverheidzakelijk.nl/main/deployment/).

### CI/CD

GitHub Actions:

- `maven.yml`: build en tests, inclusief opmaak en dekkingsnormen.
- `mutation.yml`: mutation testing op de unittests, als advies.
- `cflite_pr.yml`, `cflite_batch.yml` en `cflite_cron.yml`: fuzzing.
- `codeql.yml` en `scorecard.yml`: statische analyse en bewaking van de repository-inrichting.
- `deploy.yml`: image-build en deployment van de previews en `latest`, en het opruimen van een preview.
- `deploy-pentest.yml`: deployment van `pentest`.
- `zad-scheduled-cleanup.yml`: ruimt dagelijks achtergebleven previews op.

Dependabot bewaakt de dependencies.

### Eisen aan de omgeving

- Een eigen PostgreSQL-instantie, versie 17 of hoger. De feed en de webhook lezen tot aan de oudste lopende transactie van de hele instantie; een lange transactie van een andere applicatie zet de terugkoppeling voor alle dienstverleners stil.
- De endpoints voor de dienstverlener zijn alleen via de FSC-inway bereikbaar. Het NMC toetst het FSC-toegangstoken, maar niet of de aanroeper het certificaat heeft waaraan dat token gebonden is; dat doet de inway. Alleen `/api/nmc/v1/notifynl-callback` is publiek. Deze netwerkregels regelt het NMC niet zelf.

### Configuratie

Omgevingsspecifieke configuratie en secrets staan buiten de repository en komen als omgevingsvariabelen in de container. Op ZAD staan ze op de deployment, ingesteld in de Operations Manager; een preview neemt ze over van `latest`.

| Onderdeel | Belangrijkste variabelen |
|---|---|
| Database | `QUARKUS_DATASOURCE_JDBC_URL`, `QUARKUS_DATASOURCE_USERNAME`, `QUARKUS_DATASOURCE_PASSWORD`, `QUARKUS_FLYWAY_MIGRATE_AT_START` |
| NotifyNL | `QUARKUS_REST_CLIENT_NOTIFY_URL`, `NOTIFY_API_KEY`, `NOTIFY_CALLBACK_BEARER_TOKEN` |
| Profielservice | `QUARKUS_REST_CLIENT_PROFIELSERVICE_URL` |
| Versleuteling en pseudonimisering | `NMC_KEK_HUIDIGE_VERSIE`, `NMC_KEK_VERSIE_<n>`, `HASH_PEPPER` |
| FSC-toegangstoken | `NMC_FSC_INGESCHAKELD` (standaard `true`), `NMC_FSC_JWKS_URL`, `NMC_FSC_UITGEVER`, `NMC_FSC_GROEP`, `NMC_FSC_DIENST`, `NMC_FSC_INWAY_ADRES` |
| Feed en webhook | `NMC_FEED_SOURCE`, `NMC_FEED_CLUSTER_EPOCH`, `NMC_WEBHOOK_JWT_PRIVATE_KEY`, `NMC_WEBHOOK_JWT_KEY_ID` |
| LDV | `LOGBOEKDATAVERWERKING_ENABLED` en de variabelen voor ClickHouse |

Ontbreekt een verplichte sleutel of FSC-waarde, dan start de applicatie niet. De volledige lijst staat in [`docs/zad-deploy.md`](https://github.com/MinBZK/moza-notificatiemanagementcomponent/blob/main/docs/zad-deploy.md) bij de code. Een koppeling met de sleutelvoorziening van het platform voor de KEK en de pepper is nog te bouwen.

### Broncode

[MinBZK/moza-notificatiemanagementcomponent](https://github.com/MinBZK/moza-notificatiemanagementcomponent)
