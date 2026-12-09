## Beheer en Support

### Gezamenlijke War-Room

Er is momenteel geen fysieke, gezamenlijke "special operation"-room, aangezien we ons nog in de POC-fase bevinden.

### Incidentenprocedure

Er is momenteel nog geen incidentenprocedure opgesteld, aangezien we ons nog in de POC-fase bevinden. Incidenten/bugs worden gemeld bij de Product Owner en komen in de backlog, daar worden ze opgepakt door het DevTeam.

### Hosting Standaard Platform

De omgeving wordt gehost door het Standaard Platform van Logius. Incidenten en wijzigingen kunnen, met de juiste rechten, worden ingeschoten via Topdesk: https://topdesk.sp-cloudservices.nl/tas/public/login/form.

### Nieuwe Medewerker

Nieuwe medewerkers hebben een Standaard Platform account nodig om verbinding te kunnen maken met de VPN en toegang te
krijgen tot de omgevingen. Dit account wordt geregeld via het Standaard Platform.

### Accounts

- VPN
- GitLab

### Vertrek van medewerkers

Wanneer medewerkers het team verlaten, wordt de toegang tot hun account bij het SP ingetrokken op de laatste werkdag. Daarmee kunnen zij niet meer bij de omgevingen.

### Backups Restoren

Voor het terugzetten van backups van bijvoorbeeld Persistant Volume Claims (PVC's) en andere objecten die je niet vanuit de pipelines of eigen MinIO omgeving kunt herstellen, kan men bij het Standaard Platform terecht via het Self-Service portaal, of de Topdesk formulieren. Hiervoor dient men wel de juiste rechten te hebben (Developer en Resource Beheerder).

- Self Service portaal: [https://ssp.cicd.s15m.nl/](https://ssp.cicd.s15m.nl/)
- Topdesk: [https://topdesk.sp-cloudservices.nl/](https://topdesk.sp-cloudservices.nl/https://topdesk.sp-cloudservices.nl/)

### Databases beheren

Er wordt [Code First](https://www.entityframeworktutorial.net/code-first/what-is-code-first.aspx) ontwikkeld, wat betekent dat de database schema's worden gegenereerd op basis van de in de code gedefinieerde modellen. Hierdoor zal het niet nodig zijn, of liever gezegd niet de bedoeling, om aanpassingen in de database definities te maken. Uiteraard kan er nog steeds beheer op databases nodig zijn waarvoor je verbinding met een database moet kunnen maken.

Verbinden met een database op het SP kan via CLI of een IDE (bijvoorbeeld Azure Data Studio of IntelliJ). Om vanaf de ontwikkelwerkplek direct in te loggen op een database of andere service op kubernetes dien je port forwarding in te stellen.

```shell
kubectl port-forward service/postgres-service 5432:5432
```

> Zie ook: [Use Port Forwarding to Access Applications in a Cluster](https://kubernetes.io/docs/tasks/access-application-cluster/port-forward-access-application-cluster/)

### Databases restoren

### Certificaten

MOZa gebruikt twee soorten TLS-certificaten.
De afweging staat in [ADR 0032](../decisions/0032-acme-voor-certificaatbeheer.md).

* **Publiek vertrouwde certificaten** voor de publieke hostnamen van `mijnoverheidzakelijk.nl`.
  Deze worden automatisch aangevraagd en vernieuwd met ACME, via cert-manager en Let's Encrypt.
* **PKIoverheid-certificaten** (private root) voor de eigen FSC-peer van MOZa (Manager, Inway en Outway), en voor mutual TLS naar NotifyNL als die partij dat vereist.
  Deze worden handmatig aangevraagd bij een TSP en als sealed secret geïnstalleerd.

**Publieke certificaten: ACME via cert-manager**

Op acceptatie is dit zo ingericht:

* Een `Issuer` voor Let's Encrypt met de HTTP-01-challenge via een tijdelijke HTTPRoute op de gateway.
  De solver-pods dragen de labels die de netwerkpolicies van het Standaard Platform vereisen.
  De ACME-accountsleutel staat in een eigen secret.
* Eén `Certificate` met alle publieke hostnamen, met als doel het secret waarnaar de listeners van de gateway verwijzen, en vernieuwing na twee derde van de looptijd.

Een hostname toevoegen:

1. Laat de hostname allowlisten bij het Standaard Platform en zet het DNS-record naar de edge van het platform.
2. Zet de hostname in een vaste HTTPRoute op de gateway;
   het platform maakt op basis daarvan de edge-entry aan.
3. Controleer dat de hostname van buiten bereikbaar is, bijvoorbeeld met `curl -si http://<hostname>/.well-known/acme-challenge/test`.
   Een 404 van envoy betekent dat de edge-entry er nog niet is.
4. Valideer de hostname eerst tegen de staging-omgeving van Let's Encrypt en voeg hem daarna toe aan de `Certificate`.
   Let's Encrypt beperkt het aantal mislukte validaties per hostname per uur.

Een vastgelopen aanvraag:

```shell
kubectl get challenges -n <namespace>
kubectl describe challenge -n <namespace> <naam>
```

De `Reason` in de challenge zegt waar het hangt: `no such host` is een ontbrekend DNS-record, `wrong status code '404'` is een edge zonder entry voor de hostname of een solver-route die niet aan de gateway hangt, een timeout is een edge die niet doorstuurt.
Zolang één hostname in de `Certificate` niet valideert, wordt het hele certificaat niet uitgegeven.
cert-manager probeert het vanzelf opnieuw zodra de oorzaak is weggenomen.

Vervangen en intrekken: cert-manager bewerkt geen certificaten en trekt ze niet in.
Een certificaat opnieuw laten uitgeven gebeurt door het secret te verwijderen.
Een intrekking bij Let's Encrypt gebeurt met een losse ACME-client en de accountsleutel.
Een nieuwe accountsleutel ontstaat door het secret met de accountsleutel te verwijderen;
cert-manager registreert dan een nieuw account.

Bewaking: Gatus controleert de leeftijd van de certificaten op de publieke hostnamen en meldt een certificaat dat zijn vervaldatum nadert, zodat een vastgelopen vernieuwing ruim vóór de vervaldatum zichtbaar is.

Openstaand punt:

* Opsplitsen: één `Certificate` per omgeving of per hostname in plaats van één `Certificate` met alle hostnamen, en een aparte `Issuer` voor de staging-omgeving van Let's Encrypt, zodat één onbereikbare hostname de vernieuwing van de andere niet blokkeert.

**PKIoverheid-certificaten: handmatig via de TSP**

De TSP's die PKIoverheid-servercertificaten uitgeven (KPN, Digidentity, DigiCert) doen dat alleen via hun portaal, aan een geregistreerde certificaatbeheerder, op basis van een CSR.
Geen van hen biedt ACME.
De looptijd is een jaar.
Bij vernieuwing eist PKIoverheid een nieuw sleutelpaar.

Per certificaat, bij eerste aanvraag en bij elke vernieuwing:

1. Genereer een nieuw sleutelpaar en een CSR met de hostname en het OIN van MOZa.
   De key moet unencrypted zijn.
2. Dien de CSR in via het portaal van de TSP en download het certificaat met de keten.
3. Installeer certificaat en key als sealed secret, zie "Certificaat als Sealed Secret installeren op OpenShift" hieronder.
   Gebruik dezelfde secretnaam als het bestaande secret, zodat de FSC-component het nieuwe certificaat na een herstart oppakt.
4. Herstart de component die het secret gebruikt en controleer de verbinding.

De vervaldatum van elk PKIoverheid-certificaat valt onder dezelfde Gatus-bewaking als de ACME-certificaten, met een voorlooptijd die de doorlooptijd van de TSP dekt.

### Secrets

In "Secrets" staan de login gegevens van de diverse componenten, denk aan hier aan bijvoorbeeld Databases en externe API's.

**POC omgeving:**

Iedereen die een hierboven genoemd VPN en Openshift account heeft, kan voor deze omgevingen een certificaat/secret neerzetten en verwijderen.

**Certificaat als Sealed Secret installeren op OpenShift**

Voor het installeren van een certificaat in OpenShift is een .key en een .crt bestand nodig. Heb je deze niet, maak deze dan aan. Let op: De key dient unencrypted te zijn.

**Secret maken en sealen**

1. Inloggen op OpenShift
   1. Ga naar de OpenShift webinterface (zie URL in Deployment View)
   2. Log in met sp-oidcdp
   3. Klik op je naam > Copy login command
   4. Nogmaals inloggen
   5. Klik op Display Token
   6. Kopieer het eerste commando
2. Open je terminal/console
3. Plak het commando dat je zojuist hebt gekopieerd: `oc login`
4. Kies de gewenste omgeving: `oc project [naam-omgeving]`
5. Download de public key van het desbetreffende cluster (TEST of PROD) om te kunnen sealen uit https://gitlab.cicd.s15m.nl/sp-docs/publiek/-/wikis/applicatie-uitrollen/ci-cd/Sealed-Secrets.
6. Maak het secret aan en seal deze met het volgende commando (pas [] aan):
   ```
   kubectl create secret generic [secret-naam] -n [namespace]
   --from-file=tls.key=[file-naam]
   --from-file=tls.crt=[file-naam]
   --dry-run -o yaml | kubeseal --cert env_public-key-[test|prod].pem --format yaml - > [bestandsnaam].yaml
   ```
7. Upload het secret naar OpenShift:  
   `kubectl apply -f [kies_filename].yaml`
   1. LET OP: op de productie namespaces kan dit commando alleen worden uitgevoerd onder account van technisch applicatie
      beheer met de toevoeging: `--as logius-moz-tab`

**Certificaten vervangen**

Een bestaand certificaat wordt vervangen door een nieuw sealed secret met dezelfde naam toe te passen en de component die het gebruikt te herstarten.
Certificaten van cert-manager worden niet met de hand vervangen;
zie "Certificaten" hierboven.

### Monitoring

- Kibana & Grafana: bouwstenen van het Standaard Platform.

> Zie [deployment](https://docs.mijnoverheidzakelijk.nl/main/deployment/) voor URL's.

### Logging

Voor de logging strategie maken we een onderscheid in gebruikte standaard services, en onze eigen services / containers. Standaard Services hebben hun eigen, onaangepaste logging. Onze eigen services / containers hebben service specifieke logging en bijbehorende foutmeldingen. Alle logging van de services is inzichtelijk via Kibana en Grafana.

Wanneer er bijzonderheden zijn in de logging van een van onze services, kan dat hier worden beschreven.

> Zie [deployment](https://docs.mijnoverheidzakelijk.nl/main/deployment/) voor URL's.

### Meest voorkomende storingen en oplossingen

- TODO: Meest voorkomende storingen en bijbehorende oplossingen beschrijven.
