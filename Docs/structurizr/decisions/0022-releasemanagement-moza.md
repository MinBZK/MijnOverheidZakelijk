# 22. Releasemanagement MOZa

Datum: 2026-10-06

## Status

Proposed

Deze ADR legt vast hoe binnen MOZa releases tot stand komen, worden genummerd, gepubliceerd en teruggevonden. De besluiten zijn vastgesteld in drie teamsessies tussen 27 augustus en 24 september 2026.

Open punt O1 — hoe een release op de Logius Private Cloud landt en of de digest die route overleeft — blokkeerde de overgang naar Accepted. Het is beantwoord in [#1280](https://github.com/MinBZK/MijnOverheidZakelijk/pull/1280): het image wordt van GHCR naar Harbor van de LPC gekopieerd, met dezelfde digest en zonder opnieuw te bouwen (zie paragraaf 5). De ADR blijft Proposed tot het team hem heeft goedgekeurd.

## Gerelateerde ADRs

- [ADR 0012 Repositories op GitHub](0012-moza-repositories-github.md): alle repositories publiek onder MinBZK met prefix `moza-`. Deze ADR bouwt daarop voort met wat er per repository wordt uitgebracht.
- [ADR 0017 Inrichting testen MOZa](0017-Inrichting-testen-MOZa.md): het testproces tot en met merge en post-deploy validatie. Deze ADR sluit daarop aan vanaf de merge naar de hoofdbranch.
- [ADR 0025 Productiegereedheid van MOZa-backendsystemen](0025-productiegereedheid-backendsystemen.md): legt per systeem vast wie tot een rollback besluit (besluit 24). Deze ADR legt de mechaniek vast.

## Context

Bij MOZa is niet vast te stellen welke versie van welke component waar draait. Er is geen versienummer om naar te verwijzen. Daardoor is een bevinding op een testomgeving niet te koppelen aan een specifieke build, is er geen afgebakende set wijzigingen om aan beheer of afnemers te melden, betekent terugrollen "de vorige commit opzoeken" in plaats van "terug naar 1.3.2", en kan een afnemer van een gepubliceerde library niet zien of een upgrade breekt.

De uitgangssituatie, vastgesteld in augustus 2026 door inspectie van alle repositories: geen enkele git-tag, geen enkele changelog, uitsluitend `main` als langlevende branch, vijf verschillende versieschema's naast repositories zonder versie, en één repository die daadwerkelijk een versie publiceert. [Conventional Commits](https://www.conventionalcommits.org/nl/v1.0.0/) — een vaste vorm voor commitberichten, waarin een prefix als `feat:` of `fix:` aangeeft wat voor wijziging het is — worden gedeeltelijk gevolgd maar nergens afgedwongen. De deploymentdocumentatie beschreef toen een GitFlow-model dat nooit is toegepast.

Er is dus geen bestaande praktijk om op voort te bouwen; wat hieronder staat wordt overal nieuw ingericht.

### Randvoorwaarden

De [NL GOV API Design Rules 2.1.0](https://gitdocumentatie.logius.nl/publicatie/api/adr/2.1.0/) leggen voor API's al vast wat er kan: `/core/semver` verplicht Semantic Versioning, `/core/uri-version` de major-versie in de URI met `v`-prefix, `/core/version-header` een `API-Version`-header in elke response, `/core/transition-period` een vaste overgangstermijn met maximaal twee major-versies naast elkaar, `/core/changelog` een openbare changelog, en `/core/deprecation-schedule` een uitfaseringsschema wanneer een versie of onderdeel wordt uitgefaseerd. Voor de API-versie is er dus geen keuze; de vrijheid zit in de versionering van het artefact en in het proces eromheen.

## Decision

### 1. Twee regimes

Er gelden twee regimes. Welk regime voor een repository geldt, wordt in die repository zelf vastgelegd — niet in deze ADR.

**Vol regime** — voor een repository met een deploybaar of herbruikbaar artefact dat buiten het bouwende team wordt gebruikt. Semantic Versioning, een git-tag per release, een GitHub Release met release notes, en een SBOM met herkomstattestatie.

**Licht regime** — voor een ondersteunende repository zonder externe afnemer van een artefact. Een tag en een GitHub Release bij een betekenisvolle wijziging, en in elk geval zodra een wijziging op `stable` te zien moet zijn (paragraaf 7); geen eisen aan de release notes, geen SBOM.

**Het criterium is de levenscyclusstatus**, niet een oordeel per geval: een repository valt onder het lichte regime zolang `developmentStatus` in zijn `publiccode.yml` op `development` staat, en gaat naar het volle regime zodra die status verder komt. Daarmee is geen apart besluit nodig wanneer een proof of concept volwassen wordt. Voorwaarde is wel dat dat veld in elke repository klopt; waar het ontbreekt of achterloopt, wordt het bij de invoering rechtgezet.

Binnen een regime gelden de regels uniform. Een afwijking is toegestaan, maar staat expliciet en met reden in de `README.md` van de betreffende repository — niet stilzwijgend.

Een repository kan ook buiten deze ADR vallen. Dat is een expliciete keuze die in die repository wordt vastgelegd, met de reden erbij.

### 2. Rollen en cadans

Elk teamlid mag een release uitbrengen; er komt geen aparte release-managerrol. Wat in een release zit, is via pull requests op `main` gekomen en voldoet dus al aan de eisen uit ADR 0017 (review-approval en geslaagde CI/CD vóór merge). Loopt een release via een release-pull-request (paragraaf 4), dan gelden die eisen daar ook.

Elke merge naar `main` wordt gebouwd en gecontroleerd, maar niet uitgerold (paragraaf 5). Een *versie* wordt uitgebracht wanneer er iets te melden valt aan afnemers of beheer, of wanneer iets op `stable` te zien moet zijn; niet op een vast ritme.

Een hotfix volgt dezelfde weg: een pull request, een review en een release. Het verschil zit in de urgentie en in de branch: een hotfix landt altijd op een `release/x.y`-branch (paragraaf 3).

### 3. Branching en merge

`main` is de enige langlevende ontwikkelbranch. Ontwikkeling gebeurt in feature-branches die via een pull request naar `main` worden gemerged. Een release is een tag op een commit in `main`, of bij een hotfix op een commit in een `release/x.y`-branch.

Een hotfix gaat **altijd** via een `release/x.y`-branch, ook als `main` nog op de productieversie staat. Of `main` al verder is, kan tijdens een hotfix veranderen; via een vaste branch komt er nooit ongemerkt ander werk mee in de hotfix-release. De branch wordt afgetakt van de tag van de productieversie en is genoemd naar de major en minor daarvan: draait productie `1.3.0`, dan wordt het `release/1.3`. De fix wordt **op die branch gemaakt en gereviewd**, en levert een patch-release op, hier `1.3.1`. Daarna gaat dezelfde fix naar `main`, via cherry-pick of, als de code daar al is veranderd, via een eigen pull request.

Die volgorde houdt de weg naar productie kort en voorspelbaar, en dat weegt in een hotfixsituatie het zwaarst. Het risico is dat de fix op `main` wordt vergeten en de fout bij de volgende release terugkeert. Daarom is de hotfix pas af wanneer ook de pull request naar `main` is gemerged.

De branch blijft staan zolang die lijn in productie draait, zodat een tweede of derde fix (`1.3.2`, `1.3.3`) op dezelfde branch landt. Draait productie een nieuwere lijn, dan mag de branch weg; de tags bewaren de historie.

Merges gebeuren met squash. Merge commits en rebase worden in de repository-instellingen uitgezet. Omdat de titel van de pull request bij squash het commitonderwerp wordt, is die titel de plaats waar de aard van de wijziging wordt vastgelegd.

Deze paragraaf is de branchingstrategie van MOZa. Andere documentatie, zoals `Docs/structurizr/docs/10-deployment.md`, verwijst hiernaar en herhaalt haar niet.

### 4. Versienummering

**Schema.** Semantic Versioning, voor alles: applicaties, API-contracten en herbruikbare libraries. Er komt geen tweede schema naast.

**Waar de versie leeft.** Een release heeft één versienummer, en dat is overal hetzelfde: in de git-tag, in de tag van het container-image, en in wat de draaiende service over zichzelf meldt via zijn versie-endpoint (paragraaf 7). Dat is een URL waarop de service zijn versie, commit en buildtijdstip teruggeeft. Bij een library staat het ook in het versiebestand van het project: de `pom.xml`, `package.json` of `pyproject.toml`. Bij een service staat het daar niet; zie *Tussen twee releases*.

**Van commit tot tag.** Vast ligt de uitkomst, niet de route:

- De git-tag is de identiteit van een release. Image-tag, versie-endpoint, SBOM, attestatie en GitHub Release verwijzen ernaar.
- De versie is overal gelijk.
- De release-tooling stelt het nummer voor uit de pull-request-titels sinds de laatste gepubliceerde release, en een mens kan het bijstellen voordat de tag wordt gezet.

De route hangt af van het artefacttype:

1. **Services: via een concept-release.** Pull requests landen op `main` zonder dat er een versienummer in een bestand verandert. Een release verloopt zo:
   1. Een mens start de releaseworkflow. De tooling stelt het nummer voor; de mens stelt het zo nodig bij. De workflow zet de tag op een commit in `main`, of bij een hotfix in de `release/x.y`-branch.
   2. De releasebuild draait met de versie als parameter (bij Maven `-Drevision=1.3.0`). De tooling maakt daarnaast een concept-release (draft GitHub Release) met de voorgestelde release notes.
   3. De releasebuild gaat naar `stable` en wordt daar gevalideerd (paragraaf 7).
   4. Na een geslaagde validatie publiceert een mens de concept-release. Pas dan gaat de release verder naar productie.

   Een tag die een workflow met het standaard-`GITHUB_TOKEN` pusht, start zelf geen nieuwe workflow. Een repository kiest daarom een van twee werkwijzen om de releasebuild te starten:

   - De releasebuild draait als latere job in dezelfde workflow, na de job die de tag zet (`needs:`).
   - De workflow zet de tag met een token van een GitHub App, bijvoorbeeld via `actions/create-github-app-token`. Zo'n tag start wél een workflow op `push: tags`, die de build uitvoert.

   Faalt de validatie, dan blijft de tag staan: een tag-ruleset op `v*` verbiedt het wijzigen en verwijderen van versietags. De concept-release wordt verwijderd en de volgende release krijgt een nieuw nummer, bijvoorbeeld `1.3.1`. Een versienummer kan dus verloren gaan zonder productie te halen. De release notes en de bump van `1.3.1` worden berekend vanaf de laatste gepubliceerde release, niet vanaf de mislukte tag; bij GitHub kan dat met `previous_tag_name`. Zo verdwijnt wat in `1.3.0` zat niet uit de notes. Er komt geen extra pull request per release.

2. **Libraries: via een release-pull-request.** De tooling opent een pull request die het versiebestand bijwerkt; bij de merge zet zij de tag op die commit. Voor een library die naar Maven Central gaat is dit de logische route, omdat daar de pom zelf het gepubliceerde artefact is.

In beide routes bepalen de Conventional Commits *welk* nummer het wordt, en legt de tag vast *dat* het dat nummer is. De image-tag staat niet in een bestand; CI leidt hem af uit de git-tag. Wijkt een repository af van de route voor haar artefacttype, dan staat dat met reden in haar `README.md`, zoals paragraaf 1 voorschrijft.

In het lichte regime geldt dezelfde route; alleen de release notes zijn vrij.

**Tussen twee releases.** Wat er tussen twee releases in het versiebestand staat, verschilt per artefacttype:

- **Service:** geen releasenummer. Bij Maven staat er `${revision}` met als standaardwaarde `0.0.0`; waar het formaat een vast versieveld eist, zoals `package.json` of `pyproject.toml`, staat er `0.0.0`. Alleen de releasebuild krijgt een echt nummer, uit de tag. Een previewbuild meldt `0.0.0` en is te herkennen aan zijn commit-sha, die het versie-endpoint ook toont. Zo meldt het versie-endpoint nooit een releaseversie voor een build die die release niet is.
- **Library:** de volgende `-SNAPSHOT`-versie, zodat er tussen releases een snapshot te publiceren is. De tooling zet die na elke release klaar, via een pull request zoals elke andere wijziging op `main`. Dat is een tweede pull request per release.

Bij services vervalt daarmee de permanente `-SNAPSHOT`-versie die nu op meerdere hoofdbranches staat.

**Bepaling van de bump.** Elke pull request krijgt een Conventional Commit-prefix in de titel: `fix:` en `perf:` geven een patch, `feat:` een minor, en een `!` in de titel (bijvoorbeeld `feat!:`) een major. Een `BREAKING CHANGE:`-footer volstaat niet, omdat de tooling alleen de titel leest. Een prefix is op élke pull request verplicht — de CI-controle laat geen titel zonder geldige prefix door — maar niet elke prefix leidt tot een bump. Andere prefixes, zoals `chore:`, `docs:`, `refactor:`, `test:`, `build:`, `ci:` en `style:`, tellen niet mee; Dependabot gebruikt bijvoorbeeld `build(deps):`. Zonder die controle verwatert de conventie, en daarmee de release notes.

**Tagformaat.** `vMAJOR.MINOR.PATCH`, bijvoorbeeld `v1.2.0`.

**Startversie.** Een repository met een gepubliceerd, stabiel contract begint op `1.0.0`. Een repository waarvan `publiccode.yml` de status `development` meldt, begint op `0.y.z`; daarmee is expliciet dat er nog geen compatibiliteitsbelofte is. Dat is dezelfde regel die de regime-indeling stuurt. De toepassing per repository hoort bij de invoering daar.

**API-versie versus artefactversie.** Deze blijven gescheiden. Het OpenAPI-contract is leidend voor de API-versie, de git-tag voor de versie van het artefact. Een bugfix in een service is geen nieuwe API-versie.

**Snapshots.** Libraries publiceren `-SNAPSHOT`-versies naar de snapshot-repository, zodat een consumerende component kan meelopen met nog-niet-vastgelegd werk. Services krijgen geen snapshot-artefact; daarvoor zijn de previews per pull request bedoeld. Een snapshot is ook geen release candidate: wat je dan test is niet noodzakelijk wat je uitlevert, en daarvoor is een onveranderlijke pre-releaseversie het middel.

Daaruit volgt één regel: **een release bevat geen snapshot-afhankelijkheden.** Staat er een snapshot in de afhankelijkheidsboom, dan verwijst de SBOM uit paragraaf 5 naar iets wat meerdere builds kan zijn en breekt de herkomstketen precies daar. Af te dwingen met de enforcer-regel `requireReleaseDeps` in het `release`-profiel.

**Multi-module repositories.** Eén versie voor de hele repository, zolang geen partij buiten die repository de afzonderlijke modules inbindt. Zodra een module daarbuiten wordt gebruikt, krijgt die een eigen versie en eigen publicatie. Het omslagpunt wordt nu vastgelegd om later een migratie van repo-brede naar per-module-versies te voorkomen.

### 5. Publiceren en distributie

Per artefacttype geldt een kanaal:

- **GitHub Releases** — voor elke repository in het volle regime, met tag en release notes; in het lichte regime bij een betekenisvolle wijziging en zodra iets op `stable` te zien moet zijn. Dit is het fundament: zonder tag is er geen versie om over te praten.
- **GitHub Container Registry** — voor container-images, met een semver-tag naast de immutable digest.
- **Maven Central** — voor herbruikbare libraries, onder de namespace `nl.mijnoverheidzakelijk`.
- **Harbor van de LPC** — de registry waaruit de Logius Private Cloud images haalt. De LPC kan GitHub niet benaderen, maar GHCR wel. Een pipeline in LPC-GitLab haalt het image via een proxy op digest uit GHCR en zet het in Harbor van de LPC onder dezelfde semver-tag, zonder het opnieuw te bouwen. De digest blijft daarbij gelijk; de kopie gebeurt met skopeo `--preserve-digests`. Dat is getest in [#1280](https://github.com/MinBZK/MijnOverheidZakelijk/pull/1280). Zonder semver-tag valt het image buiten het bewaarbeleid voor releases (O3b).
- **Harbor en Nexus van het Standaard Platform** — de keten van de PoC-omgeving. De pipeline daar bouwt het image nu zelf opnieuw uit de broncode. Dat valt buiten de promotieregel uit paragraaf 7 zolang die omgeving geen deel is van de route naar productie.

**Onveranderlijkheid.** Een gepubliceerde versie ligt vast. Een versie-tag wordt niet verplaatst en niet overschreven; een fout in een release leidt tot een nieuwe patch-versie. Uitrollen gebeurt op digest, niet op tag. De pipeline geeft de digest van een eigen image door. Die digest wordt niet in een bestand in de bronrepository vastgelegd, want dan levert elke release een extra pull request op om hem vast te pinnen.

Wijzigbare tags vervallen. Een tag als `:latest`, die telkens naar een ander artefact wijst, maakt onmogelijk wat deze ADR juist wil bereiken: kunnen zeggen wat er draait. Versietags blijven bestaan en blijven naar dezelfde digest verwijzen. Uitzondering is de previewtag `pr-<nummer>`, die bij elke push wordt overschreven. Die gaat nooit naar `stable` of productie, en ook een preview wordt op digest uitgerold.

**Moment van publiceren.** Een merge naar `main` bouwt en scant het image als controle, maar publiceert het niet. Zo blijkt vóór de release of het image te bouwen is en of er nieuwe kwetsbaarheden in het basis-image zitten, en kost een mislukte build geen versienummer. Gepubliceerde images ontstaan alleen bij een preview (`pr-<nummer>`) en bij een release-tag. Alleen een release-tag levert een onveranderlijke versie met release notes op.

**Herkomst.** Bij elke release in het volle regime wordt een CycloneDX-SBOM als asset meegeleverd, samen met een build provenance attestation. Dat sluit aan op de OpenSSF Scorecard-workflows die al in een deel van de repositories draaien, en weegt zwaar bij publieke code en binnen het BIO-kader.

### 6. Release-documentatie

De release notes worden gegenereerd uit de pull-request-titels en landen in de GitHub Release. De tekst kan vóór publicatie worden bijgesteld: in de concept-release, of in de release-pull-request.

Release notes zijn gericht op de Product Owner en de technische beheerders. Ze bestaan uit één document met twee lagen: een functionele samenvatting die beschrijft wat van de wijziging gemerkt wordt, boven de gegenereerde technische lijst. De functionele kop is verplicht bij minor- en major-releases en optioneel bij patches.

Wat in een nieuwe major-versie verdwijnt of verandert, wordt minimaal één minor-release eerder al als deprecated gemarkeerd. De aankondiging zit dus in de release *vóór* de breaking change, niet in de release die hem doorvoert: een afnemer ziet de waarschuwing terwijl zijn integratie nog werkt. `/core/transition-period` begrenst dit al tot maximaal twee major API-versies naast elkaar; de exacte ondersteuningstermijn volgt uit open punt O3a.

De GitHub Release is de bron van release-informatie. Een `CHANGELOG.md` in de repository is niet verplicht; de lijst met GitHub Releases is de historie, en is daarmee ook de openbare changelog die `/core/changelog` vraagt. De Structurizr-documentatie verwijst daarnaar in plaats van haar te dupliceren.

### 7. Traceerbaarheid en omgevingen

Elke service maakt zijn versie, commit-sha en buildtijdstip zichtbaar via een versie-endpoint en als label op het image. Die drie waarden staan niet in de broncode — op het moment van schrijven bestaan ze nog niet — maar worden bij de build uit de git-tag en de commit afgeleid en in het artefact gebakken.

Voor de labels gelden de sleutels uit de OCI-conventie voor annotaties: `org.opencontainers.image.version`, `.revision` en `.created`. Voor het endpoint ligt het formaat nog niet vast; voor de Quarkus-services ligt de `quarkus-info`-extensie voor de hand, die `/q/info` serveert met onder meer git- en buildgegevens. Dat wordt bij de eerste invoering vastgesteld, zodat elke service hetzelfde oplevert en het overzicht ze op één manier kan uitlezen.

Daarnaast komt er één overzicht dat per omgeving toont welke versie er draait. Zonder dat overzicht blijft het probleem uit de context bestaan, ook met versienummers. Het overzicht wordt afgeleid, niet bijgehouden: het leest per omgeving de versie-endpoints uit. Een bestand dat bij elke uitrol wordt bijgewerkt, loopt achter zodra dat een keer wordt overgeslagen. Voor de uitrol vanuit GitHub Actions leggen GitHub Environments daarnaast al vast welke commit wanneer naar welke omgeving ging.

Elk project dat iets uitrolt, heeft twee soorten omgevingen:

- een preview per pull request, als acceptatieomgeving per wijziging;
- `stable`, die releases draait. Daar wordt elke releasebuild gevalideerd voordat hij verder gaat naar productie.

Er is dus geen omgeving die de laatste stand van `main` draait. Eén wijziging laat je zien in haar preview; de wijzigingen samen laat je zien door een release uit te brengen.

Naast `stable` en de previews mag een project losse deployments hebben, bijvoorbeeld voor een demo. Zo'n deployment draait een gepubliceerd image op digest, staat in het overzicht per omgeving en heeft een eigenaar die hem opruimt wanneer hij niet meer nodig is.

Artefacten worden gepromoveerd tussen omgevingen, niet per omgeving opnieuw gebouwd: dezelfde digest gaat van `stable` naar productie. Opnieuw bouwen per omgeving betekent dat iets anders wordt getest dan wordt uitgerold. Promotie begint bij de releasebuild: die levert de digest die op `stable` wordt gevalideerd en daarna naar productie gaat.

Terugrollen is terugkeren naar de versie die vóór de laatste uitrol op die omgeving draaide, uitgerold op de digest daarvan. Meestal is dat de vorige release, maar niet altijd, bijvoorbeeld na een hotfix op een oudere lijn. Wie tot een rollback besluit, binnen welke termijn en met welk escalatiepad, legt elk systeem vast volgens besluit 24 van ADR 0025.

## Afwegingen

Zes keuzes hadden een reëel alternatief. Hieronder staat waarom het de andere kant op is gevallen.

**Twee regimes in plaats van één beleid.** De repositories dienen sterk uiteenlopende doelen: services, een herbruikbare library, frontends, een website, proofs of concept, een mock-image en een repository met alleen contracten en deployconfiguratie. Eén uniform beleid daaroverheen wordt onvermijdelijk of te zwaar voor een mock, of te licht voor een library die door derden wordt ingebonden. De prijs is dat het onderscheid onderhouden moet worden; dat is beperkt gehouden door het aan één objectief veld te koppelen in plaats van aan een oordeel per geval.

**SemVer in plaats van CalVer.** Voor de applicatieversie is CalVer (`JJJJ.MM.PATCH`) overwogen, omdat je aan zo'n nummer direct afleest hoe oud een versie ongeveer is. Vier dingen gaven de doorslag de andere kant op:

- Paragraaf 7 levert de ouderdom al, en exacter dan een maandnummer. Het belangrijkste argument voor CalVer wordt dus al door een ander besluit ingelost.
- Eén schema is eenvoudiger dan twee. De API-versie ligt via `/core/semver` vast op SemVer en een herbruikbare library heeft een compatibiliteitssignaal nodig; CalVer voor applicaties betekent twee leeswijzen door elkaar, binnen een multi-module repository zelfs binnen één buildbestand.
- Het compatibiliteitssignaal blijft nodig. Vandaag bindt niemand een MOZa-service in als afhankelijkheid, maar dat is niet uitgesloten; onder CalVer draagt de applicatieversie dan geen signaal meer.
- Een hotfix op een oude lijn blijft leesbaar. `1.2.1` naast een `main` die bij `1.4` is, is begrijpelijk. Het CalVer-equivalent `2026.08.4`, uitgebracht in september, noemt de lijn en niet de releasedatum — en breekt daarmee juist de belofte waarvoor CalVer werd overwogen.

Wat deze keuze kost: de ouderdom staat niet in het nummer maar wordt uit het endpoint of het image-label gelezen. Daarmee is paragraaf 7 geen prettige toevoeging maar een dragend onderdeel. Daarnaast vergt elke release een beoordeling of er sprake is van een breaking change — een vraag die onder CalVer niet bestaat.

**Trunk-based in plaats van GitFlow.** De bestaande documentatie beschreef GitFlow met `develop` en `release/x.x.x`. Dat model is nooit toegepast; in de praktijk is er alleen `main`. De keuze is dus niet om iets af te schaffen maar om vast te leggen wat er gebeurt, en de documentatie daarop te corrigeren in plaats van andersom. De complexiteit van een releasebranch wordt alleen betaald bij een hotfix. Overwogen is om die branch alleen te maken wanneer `main` al verder is dan productie. Dat is afgevallen: of `main` verder is, kan tijdens de hotfix omslaan, en dan komt ander werk ongemerkt mee in de hotfix-release. Een vaste werkwijze is in een hotfixsituatie veiliger dan een afweging per geval.

**Voor services de versie bij de build invullen, niet in een release-PR.** Overwogen is één route voor alles: een release-pull-request die het versiebestand bijwerkt. Dat houdt het nummer zichtbaar in de bestanden, maar kost bij elke release een extra pull request die de volledige CI en de merge queue door moet. In een multi-module repository raakt die alle buildbestanden tegelijk. Is er een basis-image op de hash van die bestanden gepind, dan volgt daarna nog een pull request om die pin bij te werken. Voor een service levert dat niets op wat de tag niet al geeft: de versie is aan de tag af te lezen, en image-tag en versie-endpoint worden toch al bij de build uit de tag afgeleid. Voor een library die naar Maven Central gaat ligt dat anders, want daar is de pom zelf het gepubliceerde artefact. Daar is de release-pull-request de route. Omdat de pom dan een vaste versie heeft, is de `flatten-maven-plugin` niet nodig; die is alleen nodig om een pom met `${revision}` kloppend te publiceren.

**`stable` draait releases, niet de laatste stand van `main`.** De releasebuild levert een nieuwe digest, en die moet getest zijn voordat hij naar productie gaat. Twee alternatieven zijn overwogen. Het eerste is bij een release niet opnieuw te bouwen, maar het image van `main` een versietag te geven. Dan is wat op `stable` draaide precies wat wordt uitgerold, maar kan de versie niet in het image zitten en moet zij achteraf via de tag in de registry worden opgezocht. Het tweede is een aparte release-omgeving naast een `stable` die `main` volgt; dat kost per component een omgeving extra. De gekozen werkwijze houdt de versie in het artefact en vraagt geen extra omgeving. De prijs is dat er geen omgeving is met de laatste stand van `main`: een wijziging is vóór de release alleen in haar eigen preview te zien.

**Snapshots alleen voor libraries.** Overwogen is om snapshots overal af te schaffen, omdat ze veranderlijk zijn en daarmee haaks staan op de onveranderlijkheid uit paragraaf 5. Voor libraries is dat te streng: zonder snapshot moet een consumerende component wachten op een formele release of lokaal installeren, wat in CI niet werkt en bij een collega evenmin. Voor services is de afschaffing wel terecht — een service wordt niet als afhankelijkheid opgenomen maar uitgerold, dus niemand haalt hem ooit als Maven-artefact op.

## Consequences

### Wat dit oplevert

- Van elke component in het volle regime is vast te stellen welke versie waar draait en wat er tussen twee versies is veranderd.
- Afnemers zien aan het versienummer of een upgrade breekt; één schema over de hele keten betekent dat niemand twee leeswijzen hoeft te kennen.
- Terugrollen wordt een gerichte handeling in plaats van een zoektocht.
- Release-documentatie ontstaat als bijproduct van het ontwikkelwerk in plaats van als aparte taak.
- De documentatie beschrijft weer wat er werkelijk gebeurt.

### Wat dit kost

- Pull-request-titels moeten gedisciplineerd worden volgens Conventional Commits. Dat is de enige merkbare gedragsverandering, en zij moet in CI sluitend worden gemaakt.
- Bij elke release moet worden beoordeeld of een wijziging breekt. Onder SemVer draagt die beoordeling het versienummer; wordt zij overgeslagen, dan verliest het nummer zijn betekenis.
- In elke repository moet release-automatisering worden ingericht en het versiebestand uit de handmatige sfeer worden gehaald.
- Waar vandaag een wijzigbare tag wordt gepusht, verliezen consumenten die daarop vertrouwen hun referentie en moeten zij worden omgezet.
- Er draait geen omgeving meer met de laatste stand van `main`. Wie nu op `stable` leunt, zoals monitoring of een afnemer die ertegen integreert, moet worden nagelopen.
- Het regime-onderscheid moet worden onderhouden: een nieuwe repository vraagt een expliciete keuze, een statuswijziging in `publiccode.yml` een promotie.

### Risico's

- Een half doorgevoerde commit-conventie levert onbetrouwbare release notes op. Daarom is de CI-controle geen optionele toevoeging maar onderdeel van het besluit.
- De route naar de Logius Private Cloud hangt aan de kopieerpipeline in LPC-GitLab. Kopieert die zonder semver-tag, of komt er een andere digest in Harbor, bijvoorbeeld doordat het image daar opnieuw wordt gebouwd, dan breekt de herkomstketen uit paragraaf 5 op het laatste stuk of ruimt Harbor de release op.
- Omdat het versienummer onder SemVer niets over ouderdom zegt, rust die informatiebehoefte volledig op het versie-endpoint en het image-label. Wordt dat onderdeel uitgesteld, dan levert deze ADR minder op dan bedoeld.
- De regimeregel werkt alleen als `developmentStatus` per repository klopt. Staat dat veld overal op dezelfde waarde, dan maakt de regel geen onderscheid en valt het beleid terug op een oordeel per geval.

### Open punten

Deze punten vergen uitzoekwerk en zijn geen onderdeel van dit besluit. O1 is beantwoord en blijft staan omdat andere documenten ernaar verwijzen.

**O1 — Hoe landt een release op de Logius Private Cloud?** *Beantwoord.* De LPC kan GitHub niet benaderen, maar GHCR wel, via een proxy. Een pipeline in LPC-GitLab kopieert het image met skopeo `--preserve-digests` van GHCR naar Harbor van de LPC, zonder het opnieuw te bouwen. Dat is getest in [#1280](https://github.com/MinBZK/MijnOverheidZakelijk/pull/1280), voor issue [#1199](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1199). Daarmee blijft de digest gelijk tot en met productie, en houden de attestatie uit paragraaf 5 en het promotiemodel uit paragraaf 7 stand. Het bewaarbeleid van Harbor van de LPC staat bij O3b.

**O3a — Ondersteuningstermijn van oude major API-versies.** Hoe lang blijft een major-versie bereikbaar nadat de opvolger uit is, uitgedrukt in maanden? `/core/transition-period` begrenst het al tot twee naast elkaar; de termijn zelf is een productbesluit. *Belegd bij PO en architectuur; hoort bij paragraaf 6.*

**O3b — Bewaartermijn van artefacten.** Hoe lang blijven images en jars in de registries beschikbaar? Dit begrenst hoe ver terug de rollbackprocedure uit paragraaf 7 reikt: je kunt niet terug naar een digest die is opgeruimd. Releases op Maven Central zijn permanent, dus dit betreft alleen images en interne registries.

Voor Harbor van de LPC is het beleid bekend, volgens opgave van LPC-beheer. Per repository blijven bewaard: de drie laatst gepushte artefacten, ongeacht hun tag; de zeven laatst gepushte artefacten met een tag die past op `*.*.*`; en `latest`. Wat onder geen van die regels valt, ruimt Harbor dagelijks op. Terugrollen op de LPC reikt daarmee tot de laatste zeven releases. Een pre-release als `1.3.0-rc.1` past ook op `*.*.*` en neemt dan de plek van een release in.

Open is nog of zeven releases voldoende is, en wat er geldt voor GHCR en de overige registries. *Belegd bij platform- en beheerteam.*

*Buiten scope:* het gebruik van code.overheid.nl is voor nu geparkeerd. Dit was eerder open punt O2.

### Vervolg

- Per repository wordt vastgelegd welk regime geldt, welke startversie daarbij hoort, en of `developmentStatus` klopt.
- Per repository komt een `RELEASING.md` met de gekozen releaseroute en de uitvoerbare stappen.
- `Docs/structurizr/docs/10-deployment.md` wordt per implementatiestory aangevuld op versionering, wanneer die afspraken in de praktijk gelden.
- De kopieerpipeline naar Harbor van de LPC wordt ingericht voor releases ([#1199](https://github.com/MinBZK/MijnOverheidZakelijk/issues/1199)).
- De implementatie wordt uitgewerkt in afzonderlijke stories, in volgorde van afhankelijkheid: commit-conventie in CI, release-automatisering in één pilotrepository, uitfasering van wijzigbare image-tags, `stable` omzetten naar releases, versie-endpoint en image-labels, het versieoverzicht per omgeving, SBOM en attestatie, en daarna uitrol per regime.
