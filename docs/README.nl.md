<p align="center">
  <img src="logo.svg" alt="OptimCE-logo" width="160">
</p>

# OptimCE

[![Website](https://img.shields.io/badge/Website-optimce.be-2e7d32.svg)](https://www.optimce.be/nl/)
[![Licentie](https://img.shields.io/badge/Licentie-Apache%202.0-blue.svg)](../LICENSE)
[![Vertaalstatus](https://hosted.weblate.org/widgets/optimce/-/svg-badge.svg)](https://hosted.weblate.org/engage/optimce/)
[![en](https://img.shields.io/badge/lang-en-lightgrey.svg)](../README.md)
[![fr](https://img.shields.io/badge/lang-fr-lightgrey.svg)](README.fr.md)
[![de](https://img.shields.io/badge/lang-de-lightgrey.svg)](README.de.md)
[![nl](https://img.shields.io/badge/lang-nl-43a047.svg)](README.nl.md)

OptimCE is een opensourceplatform voor het beheer van
hernieuwbare-energiegemeenschappen, gebouwd voor de Belgische context van
energiedelen. Het combineert een leden-CRM, verdeelsleutels en simulaties voor
energiedelen, facturatie, documentgeneratie en een communitynieuwsbord, achter
één geauthenticeerde webapplicatie. Meer informatie over het project vind je
op [www.optimce.be](https://www.optimce.be/nl/).

Deze repository is de **ontwikkelingsmonorepo**: ze bundelt alle
OptimCE-services als git-submodules en levert de Docker Compose-omgeving om
het volledige platform lokaal te draaien. Een voorbeeld van een
productiedeployment vind je in
[OptimCE/production](https://github.com/OptimCE/production).

## Repositorystructuur

De servicecode bevindt zich in de afzonderlijke repositories, hier opgenomen
als submodules:

| Pad | Repository | Beschrijving |
|---|---|---|
| `crm-backend/` | [OptimCE/crm-backend](https://github.com/OptimCE/crm-backend) | CRM-backend-API (Node.js / TypeScript) |
| `crm-frontend/` | [OptimCE/crm-frontend](https://github.com/OptimCE/crm-frontend) | Webinterface (Angular) |
| `allocation-key-generation/` | [OptimCE/allocation-key-generation](https://github.com/OptimCE/allocation-key-generation) | Service voor het genereren van verdeelsleutels voor energiedelen (Python) |
| `simulation-key/` | [OptimCE/allocation-key-simulation](https://github.com/OptimCE/allocation-key-simulation) | Simulatieservice voor verdeelsleutels (Python) |
| `administrative-document/` | [OptimCE/administrative-document](https://github.com/OptimCE/administrative-document) | Service voor regelgevingsdossiers en het genereren van CWaPE-formulieren (Python) |
| `billing/` | [OptimCE/billing](https://github.com/OptimCE/billing) | Facturatieservice (Python) |
| `document-generation/` | [OptimCE/document-generation](https://github.com/OptimCE/document-generation) | Documentgeneratieservice (Python) |
| `news-board/` | [OptimCE/news-board](https://github.com/OptimCE/news-board) | Communitynieuwsbord (Python) |
| `notification-dispatch/` | [OptimCE/notification-dispatch](https://github.com/OptimCE/notification-dispatch) | Worker voor het versturen van uitgaande e-mail (Python) |
| `live-data/` | [OptimCE/live-data](https://github.com/OptimCE/live-data) | Telemetrieservice voor slimme meters via MQTT (Python) |
| `signature/` | [OptimCE/signature](https://github.com/OptimCE/signature) | Service voor elektronische handtekeningen (Python) |
| `dso-lookup/` | [OptimCE/dso-lookup](https://github.com/OptimCE/dso-lookup) | Opzoeking van de distributienetbeheerder van een Belgisch adres (Python, intern) |
| `keycloak/kc-groupid-mapper/` | [OptimCE/kc-groupid-mapper](https://github.com/OptimCE/kc-groupid-mapper) | Keycloak-mapper die groepsinformatie aan tokens toevoegt |
| `keycloak/optimce-keycloak-theme/` | [OptimCE/optimce-keycloak-theme](https://github.com/OptimCE/optimce-keycloak-theme) | Keycloak-loginthema (Keycloakify) |
| `krakend/swagger2krakend/` | [OptimCE/swagger2krakend](https://github.com/OptimCE/swagger2krakend) | OpenAPI → KrakenD-configuratiegenerator (Python) |

De overige mappen bevatten de orkestratie- en infrastructuurconfiguratie van
deze repository:

| Pad | Beschrijving |
|---|---|
| `krakend/` | Configuratie van de API-gateway (gegenereerde `krakend.json` en OpenAPI-bronnen) |
| `keycloak/` | Keycloak-image, realmconfiguratie en providers |
| `nginx/` | Reverse-proxyconfiguratie en certificaten |
| `contracts/` | Het contract van de gegevensexport: schema's van berichten en bestanden, voorbeelden en de Python-kit waarvan elke service een kopie bevat |
| `postgres/` | Provisioning en verificatie van de gebundelde database-instantie — rollen, databases, rechten ([README](../postgres/README.md)) |
| `mosquitto/` | Configuratie van de MQTT-broker voor Live Data (`mosquitto.conf`) |
| `minio/` | De opslag van de gegevensexport: levenscyclus van de bucket en rechten van de accounts |
| `nats/` | Configuratie van de NATS-server |
| `crm-frontend-config/` | Gegenereerde runtimeconfiguratie van de frontend |
| `reference/` | Gedeelde referentiegegevens (`regulators.json`, `key-rules.json`) |
| `scripts/` | End-to-endcontroles tegen de draaiende ontwikkelstack, bv. `verify-live-ingest.sh` voor Live Data en `verify-export-contract.sh` voor de gegevensexport, en `check-export-parity.sh`, dat de kopieën van de exportkit vergelijkt |

## Architectuur

De ontwikkelingsstack (`docker-compose.dev.yml`) draait de volgende services:

**Applicaties**
- **crm-frontend**: Angular-gebruikersinterface
- **crm-backend**: CRM-backend-API
- **crm-outbox-relay**: publiceert de outboxgebeurtenissen van het CRM op NATS
- **crm-export-worker**: stelt de gegevensexports (AVG) samen tot ZIP-archieven
- **allocation-key-generation** (+ worker): berekening van verdeelsleutels
- **simulation-key** (+ worker): simulaties van energiedelen
- **administrative-document** (+ worker): regelgevingsdossiers, CWaPE-termijnen
  en het genereren van formulieren
- **billing** (+ worker): facturatie
- **live-data** (+ worker, + scheduler): telemetrie van slimme meters via
  MQTT — aanmelding van toestellen, ingestie, uur- en dagaggregaten
- **signature** (+ worker, + test-pki): elektronische handtekeningen, met een
  wegwerp-certificaat- en tijdstempelautoriteit voor ontwikkeling
- **dso-lookup**: distributienetbeheerder van een Belgisch adres, alleen
  aangeroepen door crm-backend
- **document-generation**: worker voor documentgeneratie
- **notification-dispatch**: worker voor het versturen van uitgaande e-mail
- **optimce-news-board**: communitynieuwsbord

**Databases** (PostgreSQL)
- **postgres**: één instantie, acht logische databases — `crm_db`,
  `allocation_key_local`, `simulation_key_local`, `news_board_local`,
  `billing_local`, `administrative_document_local`, `live_data_local`,
  `signature_local` — elk eigendom van een eigen loginrol. Zie
  [postgres/README.md](../postgres/README.md).
- **keycloak-db**: een aparte instantie; Keycloak beheert zijn eigen schema.

**Platform**
- **keycloak**: authenticatieserver
- **krakend**: API-gateway
- **reverse-proxy**: Nginx-reverse-proxy, centraal toegangspunt van de applicatie
- **minio**: S3-compatibele objectopslag
- **nats**: messaging tussen de services en hun workers
- **mosquitto** (+ mosquitto-init, mosquitto-roles): MQTT-broker voor de
  Live Data-telemetrie, met de dynamic-security-plug-in; de twee eenmalig
  draaiende containers maken vóór de start zijn beveiligingsbestand aan en
  daarna zijn rollen
- **redis**: realtime gebeurtenissen tussen de services en de applicatie
- **best-address**: opzoeking van Belgische adressen (BeST)
- **mailpit**, **greenmail**: e-mail in ontwikkeling — catcher voor uitgaande
  e-mail en testmailbox (IMAP + SMTP)
- **jaeger**: gedistribueerde tracing (OpenTelemetry)

**Configuratiegeneratie** (profiel `init`, eenmalig draaiende containers)
- **swagger-doc-gen**, **generation-doc-gen**, **simulation-doc-gen**,
  **news-doc-gen**, **billing-doc-gen**, **administrative-document-doc-gen**,
  **live-data-doc-gen**, **signature-doc-gen**: verzamelen de OpenAPI-specificatie
  van elke service
- **krakend-config**, **keycloak-config**, **nginx-config**,
  **crm-frontend-config**: genereren de configuratie van gateway,
  authenticatie, proxy en frontend op basis van sjablonen

## Aan de slag

### Vereisten

- Docker
- Docker Compose
- Git

### Klonen

De services zijn git-submodules, kloon dus recursief:

```bash
git clone --recurse-submodules https://github.com/OptimCE/monorepo.git
cd monorepo
```

Als je al zonder submodules hebt gekloond:

```bash
git submodule update --init --recursive
```

### Omgevingsvariabelen

Configureer vóór het starten van de applicatie het bestand `.env.dev` met de
juiste omgevingsvariabelen, in het bijzonder de wachtwoorden:

```bash
# Wachtwoorden aanpassen in .env.dev
CRM_DB_PASSWORD=changeme_db_password
KEYCLOAK_DB_PASSWORD=changeme_keycloak_db_password
KEYCLOAK_BOOTSTRAP_ADMIN_PASSWORD=admin
```

`.env.dev` staat in git: zet er nooit een echt geheim in. Waarden die alleen van
u zijn (de inloggegevens voor sociale login hieronder) horen in
`.env.dev.local`, dat git negeert.

### Sociale login (optioneel)

De inlogpagina kan **Google**, **Microsoft** en **Facebook** aanbieden naast het
formulier met e-mail en wachtwoord. Elke provider blijft uit tot u hem
inloggegevens geeft, en de pagina toont alleen de geconfigureerde providers.

1. Maak bij de provider een OAuth-applicatie aan en registreer deze
   redirect-URI:

   ```text
   http://localhost:8087/keycloak/realms/optimce-realm/broker/<alias>/endpoint
   ```

   met `<alias>` = `google`, `microsoft` of `facebook`.
   - Google aanvaardt `http://localhost` als redirect-URI.
   - Microsoft: de standaardtenant `common` (persoonlijke en werkaccounts)
     vereist een app die openstaat voor elke directory en voor persoonlijke
     accounts; een single-tenant-app vraagt `AUTH_IDP_MICROSOFT_TENANT_ID`.
   - Facebook aanvaardt `http://localhost` alleen zolang de app in
     ontwikkelmodus staat.
2. Kopieer het sjabloon en vul de client-id en het geheim in van elke gewenste
   provider:

   ```bash
   cp .env.dev.local.example .env.dev.local
   ```

3. Pas het toe op de draaiende realm (zonder herstart):

   ```bash
   ./docker-stack.sh sync-realm
   ```

Beide waarden van een provider leegmaken en `sync-realm` opnieuw uitvoeren zet
hem uit: de provider wordt uitgeschakeld, niet verwijderd, zodat accounts die er
al aan gekoppeld zijn behouden blijven. Slechts één van de twee invullen laat de
synchronisatie mislukken, met de naam van de ontbrekende variabele.

Een sociale login waarvan het e-mailadres overeenkomt met een bestaand account
wordt niet stilzwijgend samengevoegd: Keycloak vraagt de gebruiker te bevestigen
en daarna een link te volgen die naar dat adres is gestuurd (of, zonder
SMTP-server, het wachtwoord van dat account in te voeren). Google-adressen gelden als
geverifieerd; die van Microsoft en Facebook niet.

Een document ondertekenen en gegevens exporteren vragen om een recente login.
Voor een sociaal account loopt die login opnieuw via de provider:

- Microsoft vraagt bij het ondertekenen opnieuw zijn wachtwoord (Keycloak geeft
  `prompt=login` door); voor de export volstaat één klik zolang de gebruiker
  daar nog aangemeld is.
- Google toont zijn accountkiezer: één klik zolang de gebruiker daar nog
  aangemeld is. Google weigert `prompt=login` en negeert `max_age`: de
  synchronisatie zet `select_account` op de Google-provider, en elke
  Google-login toont die kiezer.
- Facebook ondersteunt geen van beide: zolang de gebruiker daar nog aangemeld
  is, volstaat één klik.

### Database-initialisatie

Alle applicatiedatabases draaien in **één** PostgreSQL-instantie (de service
`postgres`, hostpoort 8080), met één logische database per service, elk eigendom
van een eigen loginrol. De sidecar `postgres-init` voorziet bij **elke** start in
rollen, databases, schema's, seeddata en rechten — zie
[postgres/README.md](../postgres/README.md) voor het volledige beeld, inclusief
de least-privilege-rechtenmatrix die bepaalt wat elke service in `crm_db` mag
doen.

Het bestaande schemabestand van elke service wordt ongewijzigd hergebruikt:

| Database | Toegepast schema |
|---|---|
| `crm_db` | `crm-backend/tests/sql/init.sql` (DDL + seeddata voor ontwikkeling) |
| `allocation_key_local` | `allocation-key-generation/scripts/sql/schema.sql` |
| `simulation_key_local` | `simulation-key/scripts/sql/schema.sql` |
| `news_board_local` | `news-board/scripts/sql/schema.sql` |
| `billing_local` | `billing/scripts/sql/schema.sql` |
| `administrative_document_local` | `administrative-document/scripts/sql/schema.sql` + de bijbehorende seeds |
| `live_data_local` | `live-data/scripts/sql/schema.sql` |

`crm-backend/database_script/init.sql` is de zuivere DDL-tegenhanger voor
productie; de ontwikkelstack past dat bestand niet toe.

Live Data staat in de seeddata uit voor Test Community: zolang het niet is
ingeschakeld, is de Live Data-pagina verborgen en antwoordt de API met 403.
Schakel het als ADMIN in via de pagina Annexdiensten, of voer
`./scripts/verify-live-ingest.sh` uit, dat Test Community abonneert en
geabonneerd laat.

Keycloak houdt zijn **eigen** instantie (`keycloak-db`, poort 8081) en
initialiseert een basisrealm uit `keycloak/realm/dev-config.template.json`
(gerenderd door `keycloak-config`). Een import raakt een bestaande realm nooit
aan: de instellingen die ook een bestaande realm nodig heeft, worden na elke
start toegepast door de one-shot `keycloak-realm-sync` (zie
`keycloak/realm-sync/sync-realm.sh`).

⚠️ **Belangrijk**: de databases **zijn niet persistent**. De gegevens gaan
verloren telkens wanneer de containers herstarten. Deze configuratie is
geschikt voor ontwikkeling en tests.

Wil je het databaseschema wijzigen, bewerk dan de bijbehorende SQL-bestanden
voordat je de services start.

### Configuratiegeneratie

Sommige configuraties worden automatisch gegenereerd via de services van het
profiel `init` (zie [Architectuur](#architectuur)), bijvoorbeeld:

- `swagger-doc-gen`: genereert `./krakend/config/swagger.yaml`
- `live-data-doc-gen`: genereert `./krakend/config/live.json` en
  `./krakend/config/live-public.json` — twee specificaties uit één service,
  omdat de gateway JWT-validatie per service-entry inschakelt en de publieke
  aanmeldroute een entry zonder validatie nodig heeft
- `krakend-config`: genereert `./krakend/config/krakend.json`
- `crm-frontend-config`: genereert `./crm-frontend-config/config.json`

Om alleen de configuratiegeneratie uit te voeren:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile init up --build
```

Wanneer de containers van het profiel `init` klaar zijn, kun je ze stoppen met:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile init down
```

Start daarna de volledige stack zoals gewoonlijk.

## Uitvoeren

### Aanbevolen wrapper

Er is een wrapper beschikbaar om de volledige stack te beheren met de Docker
Compose-profielen `init` en `dev`: `./docker-stack.sh` (of `docker-stack.bat`
op Windows).

Maak hem indien nodig uitvoerbaar:

```bash
chmod +x ./docker-stack.sh
```

Belangrijkste commando's:

```bash
./docker-stack.sh start
./docker-stack.sh stop
./docker-stack.sh restart
./docker-stack.sh sync-realm
./docker-stack.sh verify
```

`sync-realm` past opnieuw de Keycloak-realminstellingen toe die een import niet
kan bereiken: de scope `kc-admin-api` die de backend nodig heeft voor zijn
beheeraanroepen, de providers voor sociale login uit `.env.dev.local`, en de
weergavenaam van de realm (OptimCE) als die er nog geen heeft.
`start` voert het zelf uit. Het geeft Keycloak ook de SMTP-server voor zijn
eigen e-mails ("wachtwoord vergeten"), uit `KEYCLOAK_SMTP_*`: in dev is dat
Mailpit, te lezen op http://localhost:8007.

`verify` bewijst de isolatie van de databases: dat geen enkele service de database van
een andere kan bereiken, en dat elke schrijfactie in het CRM die hem *wel* is
toegekend, echt aankomt. Dat tweede deel telt omdat de annexen hun eigen audit- en
meldingsfouten inslikken — een ontbrekend recht geeft HTTP 200 en verliest de rij
stilletjes. Zie [postgres/README.md](../postgres/README.md).

De flow voert automatisch uit:

1. het profiel `init` om de configuraties te genereren
2. het stoppen van het profiel `init`
3. het starten van het profiel `dev` in detached modus
4. de synchronisatie van de Keycloak-realm (`keycloak-realm-sync`)

Met `--skip-init` slaat het script de `init`-stappen over en start het direct
het profiel `dev`.

Beschikbare opties voor `start` en `restart`:

```bash
./docker-stack.sh start --no-pull
./docker-stack.sh start --no-build
./docker-stack.sh start --build
./docker-stack.sh start --skip-init
```

Beschikbare opties voor `start`, `stop` en `restart`:

```bash
./docker-stack.sh start -s swagger-doc-gen
./docker-stack.sh stop --service krakend
./docker-stack.sh restart -s keycloak
```

Met `-s` / `--service` richt de wrapper zich alleen op de gevraagde service in
plaats van op de volledige stack. Bij `stop` wordt een
`docker compose stop <service>` uitgevoerd.

Gedrag van de wrapper:

- Detecteert automatisch `docker-compose` of `docker compose`
- Controleert of de Docker-service draait
- Voert het profiel `init` uit (configuratiegeneratie) en stopt het daarna,
  tenzij `--skip-init` wordt gebruikt
- Voert het profiel `dev` uit in detached modus
- Gebruikt `.env.dev` en `docker-compose.dev.yml`

Dit script is de aanbevolen methode voor standaard
start-/stop-/herstartbewerkingen.

### Services handmatig starten

Gebruik het volgende commando om alle services te starten:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev up
```

Om in detached modus (achtergrond) te draaien:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev up -d
```

Om de images opnieuw te bouwen vóór het starten:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev up --build
```

### Services handmatig stoppen

Om alle services te stoppen:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev down
```

Om de databases volledig te resetten, stop en verwijder de containers:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev down
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev up
```

De initialisatiescripts worden bij de volgende start automatisch opnieuw
uitgevoerd.

## Toegang tot de services

| Service | Hostpoort | Containerpoort | Protocol | Gebruik |
|---|---:|---:|---|---|
| `mosquitto` | `127.0.0.1:1883` | `1883` | `tcp` | MQTT-broker (Live Data), onversleuteld — alleen loopback |
| `greenmail` | `3025` | `3025` | `tcp` | Testmailbox voor ontwikkeling (SMTP) |
| `allocation-key-generation` | `8002` | `8000` | `tcp` | API voor verdeelsleutels |
| `simulation-key` | `8003` | `8000` | `tcp` | Simulatie-API |
| `optimce-news-board` | `8004` | `8000` | `tcp` | Nieuwsbord-API |
| `billing` | `8005` | `8000` | `tcp` | Facturatie-API |
| `administrative-document` | `8006` | `8000` | `tcp` | API voor administratieve documenten |
| `mailpit` | `8007` | `8025` | `tcp` | E-mailcatcher voor ontwikkeling (webinterface) |
| `live-data` | `8008` | `8000` | `tcp` | Live Data-API |
| `signature` | `8009` | `8000` | `tcp` | Signature-API |
| `postgres` | `8080` | `5432` | `tcp` | PostgreSQL — acht logische databases (crm_db, billing_local, …) |
| `keycloak-db` | `8081` | `5432` | `tcp` | PostgreSQL Keycloak |
| `keycloak` | `8082` | `8080` | `tcp` | Keycloak-authenticatie |
| `jaeger` | `8084` | `6831` | `udp` | Jaeger-collector |
| `jaeger` | `8085` | `16686` | `tcp` | Jaeger-UI |
| `krakend` | `8086` | `8080` | `tcp` | API-gateway |
| `reverse-proxy` | `8087` | `80` | `tcp` | HTTP-reverse-proxy |
| `reverse-proxy` | `8088` | `443` | `tcp` | HTTPS-reverse-proxy |
| `crm-backend` | `127.0.0.1:8089` | `80` | `tcp` | Backend-API — alleen loopback |
| `crm-frontend` | `8090` | `80` | `tcp` | Frontendinterface |
| `minio` | `8091` | `9000` | `tcp` | MinIO-API |
| `minio` | `8092` | `9001` | `tcp` | MinIO-console |
| `redis` | `127.0.0.1:8093` | `6379` | `tcp` | Redis (realtime) — alleen loopback |
| `nats` | `8094` | `4222` | `tcp` | NATS-client |
| `nats` | `8095` | `8222` | `tcp` | NATS-monitoring |
| `best-address` | `127.0.0.1:8096` | `8080` | `tcp` | BeST-adres-API — alleen loopback |
| `dso-lookup` | `127.0.0.1:8097` | `8000` | `tcp` | DNB-opzoek-API — alleen loopback |

`mosquitto` is op de host **alleen via loopback** gepubliceerd
(`127.0.0.1:1883`): de ontwikkel-listener is onversleuteld, en een kale
`1883:1883` zou op alle interfaces luisteren en de broker op je lokale netwerk
zetten. Hij is er voor tools die op de host draaien, zoals de connectorsimulator;
in productie gebruiken toestellen poort 8883 met TLS, die de ontwikkelbroker niet
heeft. `live-data-worker` en `live-data-scheduler` publiceren geen poort.

## Vertalingen

OptimCE is beschikbaar in het **Frans, Engels, Nederlands en Duits**. Elke
service houdt zijn eigen berichtencatalogus bij in zijn eigen repository — de
interfaceteksten van de frontend en de API-foutmeldingen van de backend en de
Python-services — allemaal als geneste JSON.

Deze catalogi worden vertaald op [Weblate](https://weblate.org/), een vrij
webgebaseerd platform voor continue lokalisatie, dat OptimCE gratis host binnen
zijn Libre-plan voor vrije software. Het project `optimce` bevat daar één
component per repository, en Weblate commit goedgekeurde vertalingen
rechtstreeks terug naar de repository van elke service.

**[OptimCE vertalen op Weblate →](https://hosted.weblate.org/engage/optimce/)**

De vertaalde versies van deze README (`docs/README.fr.md`, `docs/README.de.md`,
`docs/README.nl.md`) worden handmatig bijgehouden en maken geen deel uit van het
Weblate-project.

## Bijdragen

Bijdragen zijn welkom! Lees de [bijdragerichtlijnen](../CONTRIBUTING.md) en
onze [gedragscode](../CODE_OF_CONDUCT.md) (in het Engels) voordat je een issue
of pull request opent.

## Beveiliging

Volg het [beveiligingsbeleid](../SECURITY.md) om een kwetsbaarheid te melden —
open geen publieke issue.

## Licentie

Dit project is gelicentieerd onder de [Apache-licentie 2.0](../LICENSE).
