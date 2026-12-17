## Beheer en Support

### Bewaking

- `/q/health/live` en `/q/health/ready` voor het platform; readiness controleert ook de database.
- Prometheus-metrics op `/q/metrics`, op een aparte managementpoort (9000):

| Metric | Betekenis |
|---|---|
| `nmc.taken.mislukt` | Aantal mislukte taken per soort; deze wachten op beheer |
| `nmc.taken.achterstand` | Achterstand aan taken per soort |
| `nmc.receipts.afgewezen` | Aantal receipts dat bij geen poging hoort |

### Een mislukte taak opnieuw uitvoeren

Een taak met status `MISLUKT` wordt niet vanzelf hervat. Neem eerst de oorzaak weg en zet daarna in de tabel `taak` de status op `OPEN`, `pogingen` op 0 en `due` op het huidige tijdstip. Dat vraagt schrijfrechten op de database; op ZAD heeft de databasegebruiker van het team alleen leesrechten.

### Een dienstverlener aansluiten

Een koppelvlak voor beheer van het Dienstverlenerregister is nog te bouwen. Een dienstverlener aansluiten, een webhook registreren of een quotum wijzigen gebeurt in de tabel `dienstverlener`, op ZAD met een Flyway-migratie. Een webhook levert alleen events van na de eerste ronde van de terugkoppeltaak; oudere events leest de dienstverlener via de feed.

### Herstel uit back-up

Na het terugzetten van een back-up, of na een promotie waarbij de reeks transactie-id's niet doorloopt, kloppen de cursors van dienstverleners niet meer met het eventlog. Verhoog dan `NMC_FEED_CLUSTER_EPOCH`, op alle pods tegelijk. Een dienstverlener met een oudere cursor krijgt 410 en leest de feed opnieuw vanaf het oudste event; de webhook begint uit zichzelf opnieuw bij het oudste event. Dienstverleners ontvangen events daardoor mogelijk dubbel en herkennen die aan het id van het CloudEvent.

Het terugzetten brengt ook sleutels terug die na de back-up zijn gewist. Houd de KEK-versies beschikbaar waaronder de sleutels in de back-up zijn gewrapt; zonder die versies zijn de gegevens niet te lezen.

### Rotatie van de KEK

1. Voeg `NMC_KEK_VERSIE_<n+1>` toe en laat `NMC_KEK_HUIDIGE_VERSIE` ongewijzigd. Rol dit volledig uit.
2. Verhoog `NMC_KEK_HUIDIGE_VERSIE` en rol opnieuw uit. De onderhoudstaak herwrapt daarna de bestaande sleutels.
3. Verwijder de oude versie pas als `SELECT count(*) FROM notificatie WHERE kek_versie = <n>` nul geeft, en nooit tijdens een rollback.

Een versie heeft in alle pods dezelfde waarde en krijgt nooit een andere. Een versie die ontbreekt terwijl er nog lopende notificaties onder staan, houdt het opstarten van de applicatie tegen.

### Rotatie van de sleutel voor de webhook-JWT

1. Publiceer de nieuwe publieke sleutel als extra sleutel (`NMC_WEBHOOK_JWT_EXTRA_PUBLIC_KEY` en `NMC_WEBHOOK_JWT_EXTRA_KEY_ID`) en wacht minstens zo lang als een ontvanger de JWKS mag bewaren (`NMC_WEBHOOK_JWT_JWKS_MAX_AGE`, standaard een uur).
2. Maak de nieuwe sleutel de sleutel waarmee het NMC ondertekent en publiceer de oude als extra sleutel.
3. Verwijder de oude sleutel zodra de laatste daarmee ondertekende tokens zijn verlopen (standaard vijf minuten).

### Vervangen van de pepper

Een nieuwe waarde voor `HASH_PEPPER` geldt direct voor alle pseudoniemen. Het NMC herkent dan een herhaalde aanvraag met een eerder gebruikte `dvRef` niet meer, en nieuwe registraties in het LDV zijn niet te koppelen aan oudere van dezelfde betrokkene.
